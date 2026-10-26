#!/usr/bin/env python3
"""Tests sync.py against a fake GitHub releases API and a fake Cloudflare, in a temporary folder.

  python3 tools/site/test_site.py        prints one line per case and "SITE TEST PASS" (exit 0) or the failures

Python's standard library only, no network and no Docker. The fake GitHub answers an asset download with a redirect to
another host name, as GitHub does, and that host refuses a request that still carries the token. The game zips are
tiny stand-ins with the four files a Godot web export has, so no game file is involved.
"""
import hashlib
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import urllib.parse
import zipfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = "owner/game"
TOKEN, CF_TOKEN, ZONE = "test-token", "test-cf-token", "zone1"
FAILURES = []


class Fake:
    """The releases the fake GitHub serves, the asset bytes and the purges Cloudflare got."""

    def __init__(self):
        self.releases, self.blobs, self.purges, self.next_id, self.purged_all = [], {}, [], 100, 0

    def asset(self, name: str, data: bytes) -> dict:
        self.next_id += 1
        self.blobs[self.next_id] = data
        return {"id": self.next_id, "name": name, "size": len(data)}

    def release(self, tag, date, latest=False, prerelease=False, draft=False, marker="", bad_sum=False, evil=False):
        files = {"index.html": f"<html><body>{tag} {marker}</body></html>".encode() + b" " * 2000,
                 "index.js": b"js " * 1000, "index.wasm": b"\0asm" + b"\1" * 5000, "index.pck": b"GDPC" + bytes(range(256)) * 20}
        if evil:
            files["../../escape.txt"] = b"x"
        web = zip_of(files)
        win = zip_of({"SweClockers_the_Game.exe": f"MZ {tag} {marker}".encode() * 100})
        wn, xn = f"SweClockers_the_Game_web_{tag}_abc1234.zip", f"SweClockers_the_Game_windows_{tag}_abc1234.zip"
        sums = f"{hashlib.sha256(web).hexdigest()}  {wn}\n{'0' * 64 if bad_sum else hashlib.sha256(win).hexdigest()}  {xn}\n"
        return {"tag_name": tag, "published_at": date, "draft": draft, "prerelease": prerelease, "latest": latest,
                "assets": [self.asset(wn, web), self.asset(xn, win), self.asset("SHA256.txt", sums.encode()), self.asset("BUILD.txt", b"b")]}


def zip_of(files: dict) -> bytes:
    b = io.BytesIO()
    with zipfile.ZipFile(b, "w", zipfile.ZIP_DEFLATED) as z:
        for name, data in files.items():
            z.writestr(name, data)
    return b.getvalue()


def serve(fake: Fake) -> int:
    class H(BaseHTTPRequestHandler):
        def log_message(self, *a):
            pass

        def send(self, code, body=b"", extra=None):
            self.send_response(code)
            for k, v in (extra or {}).items():
                self.send_header(k, v)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            url = urllib.parse.urlsplit(self.path)
            if url.path.startswith("/storage/"):   # the signed storage GitHub redirects to
                if self.headers.get("Authorization"):
                    return self.send(400, b"Only one auth mechanism allowed")
                return self.send(200, fake.blobs[int(url.path.rsplit("/", 1)[1])])
            if self.headers.get("Authorization") != "Bearer " + TOKEN:
                return self.send(401, b'{"message":"Bad credentials"}')
            base = f"/repos/{REPO}/releases"
            if url.path == base:
                page = int(urllib.parse.parse_qs(url.query)["page"][0])
                return self.send(200, json.dumps(fake.releases[(page - 1) * 100:page * 100]).encode())
            if url.path == base + "/latest":
                latest = [r for r in fake.releases if r["latest"] and not r["draft"] and not r["prerelease"]]
                return self.send(200, json.dumps(latest[0]).encode()) if latest else self.send(404, b"{}")
            if url.path.startswith(base + "/assets/") and self.headers.get("Accept") == "application/octet-stream":
                aid = url.path.rsplit("/", 1)[1]
                return self.send(302, extra={"Location": f"http://localhost:{port}/storage/{aid}"})
            self.send(404, b"{}")

        def do_POST(self):
            body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            if self.path == f"/cf/zones/{ZONE}/purge_cache" and self.headers.get("Authorization") == "Bearer " + CF_TOKEN:
                if body.get("purge_everything") is True:
                    fake.purged_all += 1
                else:
                    fake.purges += body["files"]
                return self.send(200, b'{"success":true,"errors":[]}')
            self.send(403, b'{"success":false,"errors":["denied"]}')

    server = ThreadingHTTPServer(("127.0.0.1", 0), H)
    port = server.server_address[1]
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return port


def run_sync(root: Path, port: int, *args, app: Path = HERE, **extra) -> subprocess.CompletedProcess:
    env = dict(os.environ, **extra, GITHUB_API=f"http://127.0.0.1:{port}", CF_API=f"http://127.0.0.1:{port}/cf",
               GITHUB_REPO=REPO, GITHUB_TOKEN=TOKEN, CF_API_TOKEN=CF_TOKEN, CF_ZONE_ID=ZONE,
               GAME_URL="https://game.test/", DOWNLOAD_URL="https://download.test/",
               GAME_DIR=str(root / "game"), DOWNLOAD_DIR=str(root / "downloads"), STATE_DIR=str(root / "state"))
    return subprocess.run([sys.executable, "-I", str(app / "sync.py"), *args], env=env, capture_output=True, text=True, timeout=120)


def check(ok: bool, what: str, detail: str = "") -> None:
    print(("ok   " if ok else "FAIL ") + what)
    if not ok:
        FAILURES.append(what)
        if detail:
            print("     " + detail.strip().replace("\n", "\n     "))


def main() -> int:
    fake = Fake()
    port = serve(fake)
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        game, dl = root / "game", root / "downloads"

        def page() -> str:
            return (dl / "index.html").read_text(encoding="utf-8")

        def shown() -> str:
            """The page's releases before the "Äldre versioner" button (all of them when there is none)."""
            return page().split('<details class="older">')[0]

        def older() -> str:
            """What the button opens."""
            return page().partition('<details class="older">')[2]

        def live() -> str:
            return (game / "current" / "index.html").read_text(encoding="utf-8")

        r = run_sync(root, port, "--once")
        check(r.returncode == 0, "no release yet: the pass succeeds", r.stdout + r.stderr)
        check("släpps snart" in live(), "no release yet: the game shows the placeholder")
        check("Ingen version" in page(), "no release yet: the download page says so")
        around = (game / "site" / "index.html").read_text(encoding="utf-8")
        check('<iframe id="game" src="spela/"' in around and '<a href="https://download.test/">Ladda ned och kör spelet lokalt</a>' in around
              and "data:image/png;base64," in around and "__" not in around,
              "the page around the game frames spela/ and links to the downloads", around[:300])
        # The touch pad (tools/smoke_touch_web.cjs plays it in a phone's browser): the markup is there, in Swedish, for a phone to find.
        check('id="dpad"' in around and all(f'data-key="{k}"' in around for k in ("up", "down", "left", "right", "a", "b", "map", "pause"))
              and all(f'aria-label="{s}"' in around for s in ("Styrkors", "Karta", "Paus", "Helskärm")) and '(pointer: coarse)' in around,
              "the page around the game carries the touch pad for phones")
        check(run_sync(root, port, "--health").returncode == 0, "a successful pass makes --health pass")
        for site in (game, dl):
            robots = (site / "robots.txt").read_text(encoding="utf-8")
            check("User-agent: *\nDisallow: /" in robots and "Allow" not in robots and (site / ".noindex").exists(),
                  f"closed to crawlers by default: robots.txt disallows all and the .noindex marker is there ({site.name})", robots)
        check('name="robots" content="noindex, nofollow' in page() and 'name="robots" content="noindex, nofollow' in live(),
              "the download page and the placeholder say noindex")

        fake.releases = [fake.release("v0.7.0", "2026-12-03T10:00:00Z", draft=True),
                         fake.release("v0.6.0-rc.1", "2026-12-02T10:00:00Z", prerelease=True),
                         fake.release("v0.5.0", "2026-11-06T09:30:00Z", latest=True, marker="first"),
                         fake.release("v0.4.0", "2026-10-24T12:00:00Z")]
        fake.purges.clear()
        r = run_sync(root, port, "--once")
        check(r.returncode == 0, "first releases: the pass succeeds", r.stdout + r.stderr)
        check(os.readlink(game / "current") == "v0.5.0" and "first" in live(), "the game is the Latest release")
        check((game / "current" / "index.wasm.gz").is_file(), "the game's big files are gzipped next to the originals")
        check(sorted(p.name for p in (dl / "files").iterdir()) == ["v0.4.0", "v0.5.0"], "downloads hold the published releases only")
        check("Version 0.5.0" in page() and "Version 0.4.0" in page() and "0.6.0" not in page() and "0.7.0" not in page(),
              "the page lists them, without the draft and the release candidate")
        check("0.4.0" in page() and page().find("0.5.0") < page().index("0.4.0") and page().count("Senaste") == 1, "newest first, one Latest badge")
        check("Version 0.5.0" in shown() and "Senaste" in shown() and "Version 0.4.0" not in shown()
              and "Äldre versioner</summary>" in page() and "Version 0.4.0" in older() and "Version 0.5.0" not in older(),
              "only the newest version is shown, and the older one is behind the Äldre versioner button")
        check("files/v0.4.0/" in older() and "files/v0.5.0/" in shown(), "the older version's download link is in the button's list")
        check("6 november 2026" in page(), "dates are in Swedish")
        check(page().count("data:image/png;base64,") == 2 and 'alt="SweClockers: The Game"' in page() and "__TITLE" not in page(),
              "the page shows the title screen's logo and backdrop, inlined")
        check("https://game.test/spela/" in fake.purges and "https://game.test/spela/index.pck" in fake.purges
              and "https://download.test/" in fake.purges, "the changed URLs are purged", str(fake.purges))

        fake.purges.clear()
        r = run_sync(root, port, "--once")
        check(r.returncode == 0 and not fake.purges, "a pass with nothing new changes and purges nothing", r.stdout)

        # A new image whose download page differs, on a server whose releases have not changed.
        next_image = root / "next-image"
        shutil.copytree(HERE, next_image, ignore=shutil.ignore_patterns("__pycache__", "test_site.py"))
        (next_image / "page.html").write_text((HERE / "page.html").read_text(encoding="utf-8").replace("</footer>", " Ny sida.</footer>"),
                                              encoding="utf-8")
        r = run_sync(root, port, "--once", app=next_image)
        check(r.returncode == 0 and "Ny sida." in page() and "Version 0.5.0" in page() and "https://download.test/" in fake.purges,
              "a new image with a changed download page writes the page again and purges it", r.stdout + r.stderr)
        fake.purges.clear()
        r = run_sync(root, port, "--once", app=next_image)
        check(r.returncode == 0 and not fake.purges, "and only once", r.stdout)
        r = run_sync(root, port, "--once")
        check(r.returncode == 0 and "Ny sida." not in page(), "going back to the old image writes the old page", r.stdout + r.stderr)

        fake.releases = [fake.release("v0.5.0", "2026-11-06T09:30:00Z", latest=True, marker="rebuilt") if x["tag_name"] == "v0.5.0" else x
                         for x in fake.releases]
        r = run_sync(root, port, "--once")
        check(r.returncode == 0 and "rebuilt" in live(), "a release whose files were replaced on GitHub goes live again", r.stdout + r.stderr)

        fake.releases = [fake.release("v0.6.0", "2026-11-27T08:00:00Z", latest=True, marker="new", bad_sum=True)] + \
                        [dict(x, latest=False) for x in fake.releases]
        r = run_sync(root, port, "--once")
        check(r.returncode == 1 and "SHA256.txt says" in r.stderr + r.stdout, "a zip that does not match SHA256.txt fails the pass", r.stdout + r.stderr)
        check(not (dl / "files" / "v0.6.0").exists() and not any(p.name.startswith(".") for p in (dl / "files").iterdir()),
              "the bad zip is not published and leaves nothing behind")
        check("new" in live(), "the game, whose own zip matched, still went live")
        check(run_sync(root, port, "--health").returncode == 0, "--health still passes right after one failed pass")

        fake.releases = [x for x in fake.releases if x["tag_name"] != "v0.4.0"]
        fake.releases[0] = fake.release("v0.6.0", "2026-11-27T08:00:00Z", latest=True, marker="new")
        r = run_sync(root, port, "--once")
        check(r.returncode == 0, "the fixed release: the pass succeeds", r.stdout + r.stderr)
        check(sorted(p.name for p in (dl / "files").iterdir()) == ["v0.5.0", "v0.6.0"] and "0.4.0" not in page(),
              "a release removed on GitHub is removed from the downloads")

        fake.releases = [fake.release("v0.8.0", "2026-12-01T08:00:00Z", latest=True, evil=True)] + [dict(x, latest=False) for x in fake.releases]
        r = run_sync(root, port, "--once")
        check(r.returncode == 1 and "unsafe path" in r.stderr + r.stdout, "a web zip with a path outside its folder is refused", r.stdout + r.stderr)
        check(os.readlink(game / "current") == "v0.6.0" and not (root / "escape.txt").exists() and not (game.parent / "escape.txt").exists(),
              "the game stays on the last good build and nothing is written outside")
        check(not any(p.name.startswith(".staging") for p in game.iterdir()), "the refused build leaves no staging folder")
        check((game / "site" / "index.html").exists(), "pruning old builds leaves the page around the game alone")

        fake.releases = [dict(x, latest=x["tag_name"] == "v0.6.0") for x in fake.releases if x["tag_name"] != "v0.8.0"]
        check(run_sync(root, port, "--once").returncode == 0, "with the bad release gone the passes succeed again")
        fake.purges.clear()
        r = run_sync(root, port, "--once", INDEXING="allowed")
        robots = (dl / "robots.txt").read_text(encoding="utf-8")
        check(r.returncode == 0 and not (game / ".noindex").exists() and not (dl / ".noindex").exists(),
              "INDEXING=allowed removes the .noindex markers", r.stdout + r.stderr)
        check("User-agent: GPTBot" in robots and "User-agent: ClaudeBot" in robots and "Disallow: /\n\nUser-agent: *\nAllow: /" in robots,
              "then robots.txt lets search engines in and keeps the AI crawlers out", robots)
        check('name="robots" content="noai, noimageai"' in page() and 'content="noai, noimageai"' in (game / "site" / "index.html").read_text(encoding="utf-8"),
              "the download page and the page around the game then say noai only")
        check(fake.purged_all == 1, "switching purges the whole zone, since cached responses carry the old header", str(fake.purged_all))
        r = run_sync(root, port, "--once", INDEXING="allowed")
        check(r.returncode == 0 and fake.purged_all == 1, "the next pass in the same mode purges nothing more")
        r = run_sync(root, port, "--once", INDEXING="maybe")
        check(r.returncode == 2 and "INDEXING" in r.stdout, "an unknown INDEXING value stops it")
        r = run_sync(root, port, "--once")
        check(r.returncode == 0 and (dl / ".noindex").exists() and fake.purged_all == 2, "and back to blocked, with another purge")

        # Patches: of each line only the newest is listed, and what it passes is taken away and purged (it stays on GitHub).
        fake.releases = [fake.release("v0.6.1", "2026-11-28T08:00:00Z", latest=True, marker="patch"),
                         fake.release("v0.5.1", "2026-11-20T08:00:00Z")] + [dict(x, latest=False) for x in fake.releases]
        fake.purges.clear()
        r = run_sync(root, port, "--once")
        check(r.returncode == 0, "patches: the pass succeeds", r.stdout + r.stderr)
        check(sorted(p.name for p in (dl / "files").iterdir()) == ["v0.5.1", "v0.6.1"], "downloads hold the newest patch of each line only")
        check("Version 0.6.1" in page() and "Version 0.5.1" in page() and "Version 0.6.0" not in page() and "Version 0.5.0" not in page()
              and page().count("Senaste") == 1, "the page lists the newest patch of each line, with one Latest badge")
        check("Version 0.6.1" in shown() and "Version 0.5.1" in older() and "Version 0.5.1" not in shown(),
              "the newest patch of the newest line is shown, the older line's is behind the button")
        check(os.readlink(game / "current") == "v0.6.1", "the game is the Latest release, the newest patch")
        check(any(u.startswith("https://download.test/files/v0.6.0/") for u in fake.purges)
              and any(u.startswith("https://download.test/files/v0.5.0/") for u in fake.purges),
              "the zips it took away are purged from Cloudflare", str(fake.purges))
        fake.purges.clear()
        r = run_sync(root, port, "--once")
        check(r.returncode == 0 and not fake.purges, "and a pass with nothing new purges nothing", r.stdout)
        fake.releases = [fake.release("v0.6.2", "2026-11-29T08:00:00Z", latest=True, bad_sum=True)] + [dict(x, latest=False) for x in fake.releases]
        r = run_sync(root, port, "--once")
        check(r.returncode == 1 and "SHA256.txt says" in r.stderr + r.stdout, "a patch whose zip does not match SHA256.txt fails the pass", r.stdout + r.stderr)
        check(sorted(p.name for p in (dl / "files").iterdir()) == ["v0.5.1", "v0.6.1"] and "Version 0.6.1" in page(),
              "and it does not take its predecessor's place on the downloads")

        fake.releases = [dict(x, latest=True) for x in fake.releases if x["tag_name"] == "v0.6.1"]
        r = run_sync(root, port, "--once")
        check(r.returncode == 0 and "Version 0.6.1" in page() and '<details class="older">' not in page() and "Äldre versioner</summary>" not in page(),
              "one release alone: no Äldre versioner button", r.stdout + r.stderr)

        repo = HERE.parent.parent
        for copy, original in (("title_logo.png", "assets/ui/spr_ui_title_logo_logo.png"), ("title_backdrop.png", "assets/backdrops/bg_title_screen.png")):
            if (repo / original).exists():   # not when the test runs from the image's folder alone
                check((HERE / copy).read_bytes() == (repo / original).read_bytes(),
                      f"{copy} is the same file as {original} (copy it again after a re-render)")

        env_less = subprocess.run([sys.executable, "-I", str(HERE / "sync.py"), "--once"], env={"PATH": os.environ.get("PATH", "")},
                                  capture_output=True, text=True, timeout=60)
        check(env_less.returncode == 2 and "missing settings" in env_less.stdout, "without its settings it stops and names them")
        secrets = [p.name for p in HERE.iterdir() if p.is_file() and p.suffix in (".py", ".html", ".conf", "") and p.name != "test_site.py"
                   and any(t in p.read_text(encoding="utf-8", errors="ignore") for t in ("ghp_", "github_pat_", "Bearer ey"))]
        check(not secrets, "no token-shaped string in the image's files", str(secrets))
    print("SITE TEST PASS" if not FAILURES else f"SITE TEST FAIL ({len(FAILURES)})")
    return 0 if not FAILURES else 1


if __name__ == "__main__":
    sys.exit(main())
