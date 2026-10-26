#!/usr/bin/env python3
"""thegame-sync: publishes the GitHub releases of SweClockers: The Game to its two sites.

Every INTERVAL seconds it reads the repository's releases:
- the release GitHub marks Latest: its web zip is unpacked into GAME_DIR/<tag>/ and GAME_DIR/current points at it
  (served at GAME_URL/spela/; GAME_URL itself is GAME_DIR/site/index.html, the page around the game);
- the newest patch of each line among the published releases (no drafts, no pre-releases): of v1.2.1 to v1.2.7 only
  v1.2.7, with v1.1.4 beside it for line 1.1. Its Windows zip is copied to DOWNLOAD_DIR/files/<tag>/, and
  DOWNLOAD_DIR/index.html lists them. A release removed on GitHub, or passed by a newer patch of its line, is removed
  here too (it stays on GitHub) and its URL is purged.
Every file is checked against the release's SHA256.txt before it is used. When something changed, the changed
URLs are purged from Cloudflare's cache. Python's standard library only. The pages come from page.html, game.html and
placeholder.html next to this file, with the title screen's
logo and backdrop (title_logo.png, title_backdrop.png: copies of the game's assets that test_site.py keeps equal). docs/HOSTING.md, "The release sites", has the setup; test_site.py tests it.

INDEXING decides what crawlers are told. "blocked" (the default, until the game is announced): robots.txt disallows
everything, every response says X-Robots-Tag: noindex (nginx reads the .noindex marker this script writes) and the
pages carry the same meta tag. "allowed": search engines are welcome, the known AI crawlers are still disallowed and
every response still says noai. Switching purges the whole zone, because cached responses carry the old header.

Settings (environment): GITHUB_REPO (owner/name), GITHUB_TOKEN (read-only: Contents), GAME_URL, DOWNLOAD_URL,
CF_API_TOKEN and CF_ZONE_ID (Cache Purge on that zone; without them nothing is purged), GAME_DIR, DOWNLOAD_DIR,
STATE_DIR, INTERVAL (seconds), KEEP_GAME_VERSIONS, INDEXING. GITHUB_API and CF_API point the script at a test server.

  sync.py            run forever
  sync.py --once     one pass, exit 1 if it failed
  sync.py --health   exit 0 if a pass succeeded within the last three intervals (the container's health check)
"""
import base64
import gzip
import hashlib
import html
import json
import os
import re
import shutil
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path

API = os.environ.get("GITHUB_API", "https://api.github.com").rstrip("/")
REPO = os.environ.get("GITHUB_REPO", "")
TOKEN = os.environ.get("GITHUB_TOKEN", "")
CF_API = os.environ.get("CF_API", "https://api.cloudflare.com/client/v4").rstrip("/")
CF_TOKEN = os.environ.get("CF_API_TOKEN", "")
CF_ZONE = os.environ.get("CF_ZONE_ID", "")
GAME_URL = os.environ.get("GAME_URL", "").rstrip("/") + "/"
DOWNLOAD_URL = os.environ.get("DOWNLOAD_URL", "").rstrip("/") + "/"
PLAY_URL = GAME_URL + "spela/"   # the game itself; GAME_URL is the page around it (game.html)
GAME_DIR = Path(os.environ.get("GAME_DIR", "/srv/game"))
DOWNLOAD_DIR = Path(os.environ.get("DOWNLOAD_DIR", "/srv/downloads"))
STATE_DIR = Path(os.environ.get("STATE_DIR", "/srv/state"))
TEMPLATES = Path(__file__).resolve().parent
INTERVAL = int(os.environ.get("INTERVAL", "300"))
KEEP_GAME_VERSIONS = max(1, int(os.environ.get("KEEP_GAME_VERSIONS", "3")))
INDEXING = os.environ.get("INDEXING", "blocked").strip().lower()   # "blocked" or "allowed"

STATE = STATE_DIR / "state.json"
HEARTBEAT = STATE_DIR / "heartbeat"
MAX_DOWNLOAD = 1 << 30   # one release file
MAX_UNPACKED = 1 << 29   # the unpacked web build (it is about 45 MB)
WEB_FILES = ("index.html", "index.js", "index.wasm", "index.pck")   # what makes a Godot web export
GZIP_SUFFIXES = (".html", ".js", ".wasm", ".pck", ".json", ".svg", ".css")
TAG_RE = re.compile(r"v(\d+)\.(\d+)\.(\d+)")   # used with fullmatch
ROBOTS_TAG = {"blocked": "noindex, nofollow, noarchive, nosnippet, noimageindex, noai, noimageai", "allowed": "noai, noimageai"}
# Crawlers that collect for AI models or answer engines; kept out even when INDEXING is "allowed".
AI_CRAWLERS = ("GPTBot", "ChatGPT-User", "OAI-SearchBot", "ClaudeBot", "Claude-User", "Claude-SearchBot", "anthropic-ai",
               "CCBot", "Google-Extended", "Applebot-Extended", "PerplexityBot", "Perplexity-User", "Bytespider",
               "meta-externalagent", "FacebookBot", "Amazonbot", "cohere-ai", "Diffbot", "Timpibot", "ImagesiftBot")
MONTHS = ("januari", "februari", "mars", "april", "maj", "juni", "juli", "augusti", "september", "oktober", "november", "december")


def log(msg: str) -> None:
    print(datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), msg, flush=True)


# --- HTTP ---------------------------------------------------------------------------------------------------------

class _DropAuthOnOtherHost(urllib.request.HTTPRedirectHandler):
    """GitHub answers an asset download with a redirect to signed storage, which refuses a second credential."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        new = super().redirect_request(req, fp, code, msg, headers, newurl)
        if new is not None and urllib.parse.urlsplit(newurl).netloc != urllib.parse.urlsplit(req.full_url).netloc:
            new.remove_header("Authorization")
        return new


_opener = urllib.request.build_opener(_DropAuthOnOtherHost())


def _github(path: str, accept: str = "application/vnd.github+json"):
    req = urllib.request.Request(API + path, headers={
        "Authorization": "Bearer " + TOKEN,
        "Accept": accept,
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": "thegame-sync",
    })
    return _opener.open(req, timeout=60)


def github_json(path: str):
    with _github(path) as resp:
        return json.load(resp)


def releases() -> list:
    out, page = [], 1
    while True:
        batch = github_json(f"/repos/{REPO}/releases?per_page=100&page={page}")
        out += batch
        if len(batch) < 100:
            return out
        page += 1


def latest_release():
    try:
        return github_json(f"/repos/{REPO}/releases/latest")
    except urllib.error.HTTPError as e:
        if e.code == 404:   # no published release yet
            return None
        raise


def download(asset: dict, dest: Path) -> str:
    """Streams a release asset to dest and returns its SHA-256."""
    if asset["size"] > MAX_DOWNLOAD:
        raise RuntimeError(f"{asset['name']} is {asset['size']} bytes, more than the limit")
    h, n = hashlib.sha256(), 0
    with _github(f"/repos/{REPO}/releases/assets/{asset['id']}", "application/octet-stream") as resp, dest.open("wb") as f:
        while chunk := resp.read(1 << 20):
            n += len(chunk)
            if n > MAX_DOWNLOAD:
                raise RuntimeError(f"{asset['name']} is larger than the limit")
            h.update(chunk)
            f.write(chunk)
    if n != asset["size"]:
        raise RuntimeError(f"{asset['name']}: got {n} bytes, GitHub says {asset['size']}")
    return h.hexdigest()


def read_asset(asset: dict) -> str:
    if asset["size"] > 1 << 20:
        raise RuntimeError(f"{asset['name']} is unexpectedly large")
    with _github(f"/repos/{REPO}/releases/assets/{asset['id']}", "application/octet-stream") as resp:
        return resp.read(1 << 20).decode("utf-8")


def purge_everything() -> None:
    if not (CF_TOKEN and CF_ZONE):
        log("no Cloudflare token or zone: not purging the zone")
        return
    req = urllib.request.Request(
        f"{CF_API}/zones/{CF_ZONE}/purge_cache", method="POST", data=json.dumps({"purge_everything": True}).encode(),
        headers={"Authorization": "Bearer " + CF_TOKEN, "Content-Type": "application/json", "User-Agent": "thegame-sync"})
    with urllib.request.urlopen(req, timeout=60) as resp:
        body = json.load(resp)
    if not body.get("success"):
        raise RuntimeError(f"Cloudflare purge failed: {body.get('errors')}")
    log("purged the whole zone from Cloudflare")


def purge(urls: list) -> None:
    if not urls:
        return
    if not (CF_TOKEN and CF_ZONE):
        log("no Cloudflare token or zone: not purging " + ", ".join(urls))
        return
    for i in range(0, len(urls), 30):
        chunk = urls[i:i + 30]
        req = urllib.request.Request(
            f"{CF_API}/zones/{CF_ZONE}/purge_cache", method="POST",
            data=json.dumps({"files": chunk}).encode(),
            headers={"Authorization": "Bearer " + CF_TOKEN, "Content-Type": "application/json", "User-Agent": "thegame-sync"})
        with urllib.request.urlopen(req, timeout=60) as resp:
            body = json.load(resp)
        if not body.get("success"):
            raise RuntimeError(f"Cloudflare purge failed: {body.get('errors')}")
    log(f"purged {len(urls)} URLs from Cloudflare")


# --- Release files ------------------------------------------------------------------------------------------------

def pick(release: dict, kind: str):
    """The release's web or windows zip, as tools/pack_release.py names them."""
    for a in release.get("assets", []):
        if a["name"].startswith(f"SweClockers_the_Game_{kind}_") and a["name"].endswith(".zip") and "-dirty" not in a["name"]:
            return a
    return None


def sums_of(release: dict) -> dict:
    asset = next((a for a in release.get("assets", []) if a["name"] == "SHA256.txt"), None)
    if asset is None:
        raise RuntimeError(f"{release['tag_name']} has no SHA256.txt")
    sums = {}
    for line in read_asset(asset).splitlines():
        parts = line.split()
        if len(parts) == 2 and re.fullmatch(r"[0-9a-f]{64}", parts[0]):
            sums[parts[1].lstrip("*")] = parts[0]
    return sums


def fetch_checked(release: dict, asset: dict, dest: Path) -> str:
    want = sums_of(release).get(asset["name"])
    if not want:
        raise RuntimeError(f"{release['tag_name']}: SHA256.txt has no line for {asset['name']}")
    got = download(asset, dest)
    if got != want:
        dest.unlink(missing_ok=True)
        raise RuntimeError(f"{release['tag_name']}: {asset['name']} has SHA-256 {got}, SHA256.txt says {want}")
    return got


def is_release(r: dict) -> bool:
    return not r.get("draft") and not r.get("prerelease") and TAG_RE.fullmatch(r.get("tag_name", "")) is not None


def version_key(tag: str) -> tuple:
    return tuple(int(x) for x in TAG_RE.fullmatch(tag).groups())


def newest_patches(published: dict) -> dict:
    """The newest patch of each line (X.Y) among the published releases, by tag."""
    newest: dict = {}
    for tag in published:
        line = version_key(tag)[:2]
        if line not in newest or version_key(tag) > version_key(newest[line]):
            newest[line] = tag
    return {tag: published[tag] for tag in newest.values()}


def safe_name(name: str) -> bool:
    return re.fullmatch(r"[A-Za-z0-9._-]+", name) is not None and not name.startswith(".")


# --- The game -----------------------------------------------------------------------------------------------------

def unpack_web(zip_path: Path, dest: Path) -> list:
    """Unpacks a web zip into dest (which must not exist), refusing anything outside it, and gzips like the Dockerfile."""
    dest.mkdir(parents=True)
    with zipfile.ZipFile(zip_path) as z:
        members = [m for m in z.infolist() if not m.is_dir()]
        if sum(m.file_size for m in members) > MAX_UNPACKED:
            raise RuntimeError("the web zip unpacks to more than the limit")
        for m in members:
            target = (dest / m.filename).resolve()
            if dest.resolve() not in target.parents or m.filename.startswith("/") or "\\" in m.filename:
                raise RuntimeError(f"the web zip has an unsafe path: {m.filename}")
            target.parent.mkdir(parents=True, exist_ok=True)
            with z.open(m) as src, target.open("wb") as out:
                shutil.copyfileobj(src, out, 1 << 20)
    missing = [f for f in WEB_FILES if not (dest / f).is_file() or (dest / f).stat().st_size == 0]
    if missing:
        raise RuntimeError("the web zip is not a Godot web export, it lacks " + ", ".join(missing))
    files = sorted(p for p in dest.rglob("*") if p.is_file())
    for p in files:
        if p.suffix in GZIP_SUFFIXES and p.stat().st_size > 1024:
            gz = p.with_name(p.name + ".gz")
            with p.open("rb") as src, gz.open("wb") as raw, gzip.GzipFile(filename="", mode="wb", compresslevel=9, fileobj=raw, mtime=0) as out:
                shutil.copyfileobj(src, out, 1 << 20)
            if gz.stat().st_size >= p.stat().st_size * 95 // 100:   # not worth a decompress on every request
                gz.unlink()
    return [p.relative_to(dest).as_posix() for p in files]


def point_current(name: str) -> None:
    tmp = GAME_DIR / ".current.tmp"
    tmp.unlink(missing_ok=True)
    os.symlink(name, tmp)
    os.replace(tmp, GAME_DIR / "current")   # atomic: nginx sees the old build or the new one, never neither




def sync_game(latest, state: dict, pending: set) -> None:
    """Puts the Latest release's web build live and adds what changed to pending (URLs to purge)."""
    GAME_DIR.mkdir(parents=True, exist_ok=True)
    if latest is None or pick(latest, "web") is None:
        if (GAME_DIR / "current").exists():
            return
        ph = GAME_DIR / "placeholder"
        ph.mkdir(exist_ok=True)
        (ph / "index.html").write_text(placeholder_html(), encoding="utf-8")
        point_current("placeholder")
        pending.update([PLAY_URL, PLAY_URL + "index.html"])
        log("no Latest release with a web zip yet: the game shows a placeholder")
        return
    tag, asset = latest["tag_name"], pick(latest, "web")
    if not safe_name(tag):
        raise RuntimeError(f"unexpected tag name {tag!r}")
    live = state.get("game", {})
    if live.get("tag") == tag and live.get("asset_id") == asset["id"] and (GAME_DIR / "current").resolve() == (GAME_DIR / tag).resolve():
        return
    log(f"game: publishing {tag} ({asset['name']})")
    work = GAME_DIR / ".download-web.zip"   # on disk: /tmp may be a small tmpfs
    sha = fetch_checked(latest, asset, work)
    staging = GAME_DIR / f".staging-{tag}"
    shutil.rmtree(staging, ignore_errors=True)
    try:
        files = unpack_web(work, staging)
    except Exception:
        shutil.rmtree(staging, ignore_errors=True)
        raise
    finally:
        work.unlink(missing_ok=True)
    final = GAME_DIR / tag
    if final.exists():   # the same tag rebuilt (its files replaced on GitHub): swap in place
        old = GAME_DIR / f".old-{tag}"
        shutil.rmtree(old, ignore_errors=True)
        os.rename(final, old)
        os.rename(staging, final)
        point_current(tag)
        shutil.rmtree(old, ignore_errors=True)
    else:
        os.rename(staging, final)
        point_current(tag)
    pending.update([PLAY_URL] + [PLAY_URL + f for f in files])
    state["game"] = {"tag": tag, "asset_id": asset["id"], "sha256": sha, "published": datetime.now(timezone.utc).isoformat()}
    log(f"game: {tag} is live")
    keep = {tag, "placeholder", "site"}
    versions = sorted((d for d in GAME_DIR.iterdir() if d.is_dir() and not d.name.startswith(".") and d.name not in keep),
                      key=lambda d: d.stat().st_mtime, reverse=True)
    for d in versions[KEEP_GAME_VERSIONS - 1:]:
        shutil.rmtree(d)
        log(f"game: removed old build {d.name}")


# --- Downloads ----------------------------------------------------------------------------------------------------

def sync_downloads(all_releases: list, state: dict, pending: set) -> bool:
    """Mirrors the Windows zip of the newest patch of each line (1.0.3, 1.1.2, 1.2.7). Returns True when the list
    changed; the URLs of the zips it takes away go into pending, to be purged."""
    files_dir = DOWNLOAD_DIR / "files"
    files_dir.mkdir(parents=True, exist_ok=True)
    have = state.setdefault("downloads", {})
    wanted = newest_patches({r["tag_name"]: r for r in all_releases if is_release(r) and pick(r, "windows") is not None})
    changed = False
    for tag, r in wanted.items():
        asset = pick(r, "windows")
        if not safe_name(tag) or not safe_name(asset["name"]):
            log(f"downloads: skipping {tag!r}, unexpected name")
            continue
        entry = have.get(tag)
        if entry and entry["asset_id"] == asset["id"] and (files_dir / tag / asset["name"]).is_file():
            if entry.get("published_at") != r.get("published_at"):
                entry["published_at"] = r.get("published_at")
                changed = True
            continue
        log(f"downloads: adding {tag} ({asset['name']})")
        staging = files_dir / f".staging-{tag}"
        shutil.rmtree(staging, ignore_errors=True)
        staging.mkdir()
        try:
            sha = fetch_checked(r, asset, staging / asset["name"])
        except Exception:
            shutil.rmtree(staging, ignore_errors=True)
            raise
        shutil.rmtree(files_dir / tag, ignore_errors=True)
        os.rename(staging, files_dir / tag)
        have[tag] = {"asset_id": asset["id"], "name": asset["name"], "size": asset["size"], "sha256": sha,
                     "published_at": r.get("published_at")}
        changed = True
    for tag in [t for t in have if t not in wanted]:
        log(f"downloads: removing {tag} (no longer a published release on GitHub, or passed by a newer patch of its line)")
        pending.add(DOWNLOAD_URL + "files/" + urllib.parse.quote(tag) + "/" + urllib.parse.quote(have[tag]["name"]))
        shutil.rmtree(files_dir / tag, ignore_errors=True)
        del have[tag]
        changed = True
    return changed


# --- What crawlers are told -----------------------------------------------------------------------------------------

def robots_txt() -> str:
    if INDEXING == "blocked":
        return "# Not open to search engines or other crawlers yet.\nUser-agent: *\nDisallow: /\n"
    return ("# Search engines are welcome. Crawlers for AI models are not.\n"
            + "".join(f"User-agent: {bot}\n" for bot in AI_CRAWLERS) + "Disallow: /\n\nUser-agent: *\nAllow: /\n")


def placeholder_html() -> str:
    return (TEMPLATES / "placeholder.html").read_text(encoding="utf-8").replace("__ROBOTS__", ROBOTS_TAG[INDEXING])


def game_page() -> str:
    """The page at GAME_URL: a bar with the logo and the link to the downloads, and the game in a 16:9 frame."""
    return ((TEMPLATES / "game.html").read_text(encoding="utf-8").replace("__ROBOTS__", ROBOTS_TAG[INDEXING])
            .replace("__TITLE_LOGO__", png_data_uri("title_logo.png")).replace("__DOWNLOAD_URL__", html.escape(DOWNLOAD_URL)))


def write_if_changed(path: Path, text: str) -> bool:
    try:
        if path.read_text(encoding="utf-8") == text:
            return False
    except FileNotFoundError:
        pass
    tmp = path.with_name("." + path.name + ".tmp")
    tmp.write_text(text, encoding="utf-8")
    os.replace(tmp, path)
    return True


def sync_robots(state: dict, pending: set) -> None:
    """robots.txt of both sites, the .noindex markers nginx turns into X-Robots-Tag, the placeholder's meta tag and the
    page around the game (game.html), which carries the same tag."""
    for site_dir, url in ((GAME_DIR, GAME_URL), (DOWNLOAD_DIR, DOWNLOAD_URL)):
        site_dir.mkdir(parents=True, exist_ok=True)
        if write_if_changed(site_dir / "robots.txt", robots_txt()):
            pending.add(url + "robots.txt")
        marker = site_dir / ".noindex"
        if INDEXING == "blocked":
            marker.touch()
        else:
            marker.unlink(missing_ok=True)
    ph = GAME_DIR / "placeholder" / "index.html"
    if ph.exists() and write_if_changed(ph, placeholder_html()):
        pending.update([PLAY_URL, PLAY_URL + "index.html"])
    (GAME_DIR / "site").mkdir(exist_ok=True)
    if write_if_changed(GAME_DIR / "site" / "index.html", game_page()):
        pending.update([GAME_URL, GAME_URL + "index.html"])
    if state.get("indexing") != INDEXING:
        if "indexing" in state:   # a switch: every response Cloudflare holds carries the old X-Robots-Tag
            state["purge_everything"] = True
        state["indexing"] = INDEXING
        log(f"indexing: {INDEXING}")


def png_data_uri(name: str) -> str:
    """The title screen's images go into the page itself: no extra requests, and nothing more to cache or purge."""
    return "data:image/png;base64," + base64.b64encode((TEMPLATES / name).read_bytes()).decode("ascii")


def swedish_date(iso) -> str:
    if not iso:
        return ""
    d = datetime.fromisoformat(iso.replace("Z", "+00:00"))
    return f"{d.day} {MONTHS[d.month - 1]} {d.year}"


def mb(n: int) -> str:
    return f"{n / 2**20:.1f}".replace(".", ",") + " MB"




def page_source() -> str:
    """What the download page is made of besides the releases, so a new image with a changed page re-renders it."""
    h = hashlib.sha256(GAME_URL.encode())
    for name in ("page.html", "title_logo.png", "title_backdrop.png"):
        h.update((TEMPLATES / name).read_bytes())
    return h.hexdigest()


def download_card(tag: str, e: dict, latest_tag) -> str:
    badge = '<span class="badge">Senaste</span>' if tag == latest_tag else ""
    href = "files/" + urllib.parse.quote(tag) + "/" + urllib.parse.quote(e["name"])
    return ('<section class="card">'
            f'<div class="head"><h3>Version {html.escape(tag.lstrip("v"))}</h3>{badge}'
            f'<span class="meta">{html.escape(swedish_date(e.get("published_at")))}</span></div>'
            f'<a class="btn" href="{html.escape(href)}">Ladda ned zip ({html.escape(mb(e["size"]))})</a>'
            f'<p class="hash">SHA-256: <code>{html.escape(e["sha256"])}</code></p>'
            '</section>')


def render_page(state: dict, latest_tag) -> None:
    """The newest version is shown; the newest patch of each older line is behind the "Äldre versioner" button, a
    <details> that needs no script."""
    have = state.get("downloads", {})
    tags = sorted(have, key=version_key, reverse=True)
    body = download_card(tags[0], have[tags[0]], latest_tag) if tags else (
        '<p class="meta">Ingen version är släppt ännu. Titta in igen snart.</p>')
    if len(tags) > 1:
        body += ('\n<details class="older"><summary class="btn secondary">Äldre versioner</summary>\n'
                 + "\n".join(download_card(t, have[t], latest_tag) for t in tags[1:]) + "\n</details>")
    page = ((TEMPLATES / "page.html").read_text(encoding="utf-8").replace("__RELEASES__", body)
            .replace("__GAME_URL__", html.escape(GAME_URL))
            .replace("__ROBOTS__", ROBOTS_TAG[INDEXING])
            .replace("__TITLE_LOGO__", png_data_uri("title_logo.png"))
            .replace("__TITLE_BACKDROP__", png_data_uri("title_backdrop.png"))
            .replace("__UPDATED__", html.escape(swedish_date(datetime.now(timezone.utc).isoformat()))))
    tmp = DOWNLOAD_DIR / ".index.html.tmp"
    tmp.write_text(page, encoding="utf-8")
    os.replace(tmp, DOWNLOAD_DIR / "index.html")


# --- Main ---------------------------------------------------------------------------------------------------------

def load_state() -> dict:
    try:
        return json.loads(STATE.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {}


def save_state(state: dict) -> None:
    tmp = STATE.with_suffix(".tmp")
    tmp.write_text(json.dumps(state, indent=2, sort_keys=True), encoding="utf-8")
    os.replace(tmp, STATE)


def one_pass() -> None:
    state = load_state()
    all_releases = releases()
    latest = latest_release()
    pending = set(state.get("pending_purge", []))   # a purge that failed last time is retried
    failed = []   # the game and the downloads go on independently; what went live is recorded and purged below
    try:
        sync_robots(state, pending)
    except Exception as e:
        failed.append(f"robots: {type(e).__name__}: {e}")
    try:
        sync_game(latest, state, pending)
    except Exception as e:
        failed.append(f"game: {type(e).__name__}: {e}")
    try:
        page_changed = sync_downloads(all_releases, state, pending)
    except Exception as e:
        failed.append(f"downloads: {type(e).__name__}: {e}")
        page_changed = True   # list what did arrive
    latest_tag = latest["tag_name"] if latest else None
    source = page_source()
    if (page_changed or state.get("page_latest") != latest_tag or state.get("page_indexing") != INDEXING
            or state.get("page_source") != source or not (DOWNLOAD_DIR / "index.html").exists()):
        render_page(state, latest_tag)
        state["page_latest"], state["page_indexing"], state["page_source"] = latest_tag, INDEXING, source
        pending.update([DOWNLOAD_URL, DOWNLOAD_URL + "index.html"])
        log("downloads: page updated (" + (", ".join(sorted(state.get("downloads", {}), key=version_key, reverse=True)) or "no releases") + ")")
    state["pending_purge"] = sorted(pending)
    save_state(state)
    if state.get("purge_everything"):
        purge_everything()
        state["purge_everything"], state["pending_purge"] = False, []
        save_state(state)
    elif pending:
        purge(sorted(pending))
        state["pending_purge"] = []
        save_state(state)
    if failed:
        raise RuntimeError("; ".join(failed))
    HEARTBEAT.write_text(datetime.now(timezone.utc).isoformat(), encoding="utf-8")


def main() -> int:
    os.umask(0o022)   # nginx reads what this writes
    if "--health" in sys.argv:
        try:
            return 0 if time.time() - HEARTBEAT.stat().st_mtime < 3 * INTERVAL else 1
        except FileNotFoundError:
            return 1
    missing = [n for n, v in (("GITHUB_REPO", REPO), ("GITHUB_TOKEN", TOKEN), ("GAME_URL", GAME_URL.strip("/")), ("DOWNLOAD_URL", DOWNLOAD_URL.strip("/"))) if not v]
    if INDEXING not in ROBOTS_TAG:
        missing.append(f"INDEXING (blocked or allowed, not {INDEXING!r})")
    if missing:
        log("missing settings: " + ", ".join(missing))
        return 2
    for d in (GAME_DIR, DOWNLOAD_DIR, STATE_DIR):
        d.mkdir(parents=True, exist_ok=True)
    if "--once" in sys.argv:
        one_pass()
        return 0
    log(f"watching {REPO} every {INTERVAL} s")
    while True:
        try:
            one_pass()
        except Exception as e:   # keep watching; the health check turns red if this goes on
            log(f"pass failed: {type(e).__name__}: {e}")
        time.sleep(INTERVAL)


if __name__ == "__main__":
    sys.exit(main())
