#!/usr/bin/env python3
"""Packs build/web and build/windows into build/release/ and checks what itch.io checks.

Usage: python3 tools/pack_release.py          (after tools/build.sh; tools/release.sh runs both)

Writes SweClockers_the_Game_web_v<version>_<commit>.zip (index.html at the root, what itch.io plays),
SweClockers_the_Game_windows_v<version>_<commit>.zip (the one exe, the PCK is embedded), SHA256.txt
(verify with `sha256sum -c SHA256.txt`) and BUILD.txt (version, commit, sizes, the exe's own hash).
The zips are reproducible: sorted entries, the commit's time as timestamp. Exits 1 and lists every problem.
"""
import hashlib
import os
import re
import subprocess
import sys
import time
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WEB = ROOT / "build" / "web"
WINDOWS = ROOT / "build" / "windows"
OUT = ROOT / "build" / "release"
EXE = "SweClockers_the_Game.exe"
# itch.io HTML5 limits (https://itch.io/docs/creators/html5): files after extraction, total, one file, path length.
ITCH_MAX_FILES, ITCH_MAX_TOTAL, ITCH_MAX_FILE, ITCH_MAX_PATH = 1000, 500 * 2**20, 200 * 2**20, 240

problems: list[str] = []


def commit_time() -> tuple[int, int, int, int, int, int]:
    """The zip entries' timestamp: the commit's own time, so a repack of one commit gives the same bytes (1980 when there is no git)."""
    try:
        t = time.gmtime(int(subprocess.run(["git", "log", "-1", "--format=%ct"], cwd=ROOT, capture_output=True, text=True, check=True).stdout))
    except (OSError, subprocess.CalledProcessError, ValueError):
        return (1980, 1, 1, 0, 0, 0)
    return (t.tm_year, t.tm_mon, t.tm_mday, t.tm_hour, t.tm_min, t.tm_sec - t.tm_sec % 2)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def project_version() -> str:
    m = re.search(r'^config/version="([^"]+)"', (ROOT / "project.godot").read_text(encoding="utf-8"), re.M)
    return m.group(1) if m else "0.0.0"


def build_info() -> dict[str, str]:
    """The data/build_info.cfg that tools/build.sh wrote before exporting: what the build says it is."""
    path = ROOT / "data" / "build_info.cfg"
    if not path.exists():
        problems.append("data/build_info.cfg is missing: run tools/build.sh first")
        return {"commit": "unknown", "date": "unknown", "dirty": "false"}
    return {k: v.strip('"') for k, v in re.findall(r'^(\w+)=(.+)$', path.read_text(encoding="utf-8"), re.M)}


def contains(path: Path, needle: bytes) -> bool:
    """True when the file holds `needle` (the PCK stores the build info uncompressed, so the stamp is findable)."""
    tail = b""
    with path.open("rb") as f:
        for block in iter(lambda: f.read(8 << 20), b""):
            if needle in tail + block:
                return True
            tail = block[-len(needle):]
    return False


def write_zip(zip_path: Path, files: list[Path], base: Path) -> None:
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for f in sorted(files):
            info = zipfile.ZipInfo(f.relative_to(base).as_posix(), commit_time())
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            z.writestr(info, f.read_bytes(), zipfile.ZIP_DEFLATED, 9)


def check_web(files: list[Path], commit: str) -> None:
    names = {f.relative_to(WEB).as_posix() for f in files}
    for needed in ("index.html", "index.js", "index.wasm", "index.pck"):
        if needed not in names:
            problems.append(f"build/web has no {needed}")
    if len(files) > ITCH_MAX_FILES:
        problems.append(f"web build has {len(files)} files, itch.io takes {ITCH_MAX_FILES}")
    if sum(f.stat().st_size for f in files) > ITCH_MAX_TOTAL:
        problems.append("web build is over the itch.io total of 500 MB")
    for f in files:
        rel = f.relative_to(WEB).as_posix()
        if f.stat().st_size > ITCH_MAX_FILE:
            problems.append(f"{rel} is over the itch.io single-file limit of 200 MB")
        if len(rel) > ITCH_MAX_PATH:
            problems.append(f"{rel} is over the itch.io path limit")
    if (WEB / "index.html").exists():
        html = (WEB / "index.html").read_text(encoding="utf-8")
        if re.search(r'(src|href)="/', html):
            problems.append("index.html has an absolute path (itch.io serves the game from a subfolder)")
    if commit != "unknown" and (WEB / "index.pck").exists() and not contains(WEB / "index.pck", f'commit="{commit}"'.encode()):
        problems.append(f"index.pck was not exported from the commit in data/build_info.cfg ({commit}): run tools/build.sh again")
    if "variant/thread_support=true" in (ROOT / "export_presets.cfg").read_text(encoding="utf-8"):
        problems.append("the Web preset has thread support on: itch.io sends no COOP/COEP headers, so it would not start")


def check_windows(commit: str) -> None:
    exe = WINDOWS / EXE
    if not exe.exists():
        problems.append(f"build/windows/{EXE} is missing")
        return
    with exe.open("rb") as f:
        magic = f.read(2)
    if magic != b"MZ":
        problems.append(f"{EXE} is not a Windows executable")
    if exe.stat().st_size < 60 * 2**20:
        problems.append(f"{EXE} is only {exe.stat().st_size >> 20} MB: the PCK does not look embedded")
    if not contains(exe, b"GDPC"):
        problems.append(f"{EXE} has no PCK header")
    if commit != "unknown" and not contains(exe, f'commit="{commit}"'.encode()):
        problems.append(f"{EXE} was not exported from the commit in data/build_info.cfg ({commit}): run tools/build.sh again")


def exe_has_own_properties() -> bool:
    """True when rcedit stamped the exe: its product name sits in the version resource as UTF-16 (the stock template has Godot's)."""
    return contains(WINDOWS / EXE, "SweClockers: The Game".encode("utf-16-le"))


def main() -> int:
    version, info = project_version(), build_info()
    commit = info["commit"]
    dirty = info.get("dirty") == "true"
    tag = f"v{version}_{commit}{'-dirty' if dirty else ''}"
    if dirty and os.environ.get("ALLOW_DIRTY") != "1":
        problems.append("the tree had uncommitted changes when it was built (dirty): commit first, then build (ALLOW_DIRTY=1 packs it anyway, named -dirty)")
    web_files = [p for p in WEB.rglob("*") if p.is_file()] if WEB.exists() else []
    if not web_files:
        problems.append("build/web is empty: run tools/build.sh first")
    else:
        check_web(web_files, commit)
    check_windows(commit)
    if problems:
        for p in problems:
            print("PACK FAIL:", p, file=sys.stderr)
        return 1

    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*"):
        if old.is_file():
            old.unlink()
    web_zip = OUT / f"SweClockers_the_Game_web_{tag}.zip"
    win_zip = OUT / f"SweClockers_the_Game_windows_{tag}.zip"
    write_zip(web_zip, web_files, WEB)
    write_zip(win_zip, [WINDOWS / EXE], WINDOWS)
    (OUT / "SHA256.txt").write_text("".join(f"{sha256(z)}  {z.name}\n" for z in (web_zip, win_zip)), encoding="utf-8")
    (OUT / "BUILD.txt").write_text(
        f"SweClockers: The Game v{version}\ncommit {commit}, built {info['date']} (UTC), Godot 4.7.2.stable\n"
        f"{web_zip.name}: {web_zip.stat().st_size / 2**20:.1f} MB zipped, {sum(f.stat().st_size for f in web_files) / 2**20:.1f} MB unpacked, {len(web_files)} files\n"
        f"{win_zip.name}: {win_zip.stat().st_size / 2**20:.1f} MB zipped\n"
        f"{EXE} (inside the Windows zip) sha256 {sha256(WINDOWS / EXE)}\n",
        encoding="utf-8",
    )
    stamped = exe_has_own_properties()
    with (OUT / "BUILD.txt").open("a", encoding="utf-8") as f:
        f.write(f"{EXE} icon and file properties: " + ("set (rcedit)\n" if stamped else "Godot's stock ones (rcedit was not set up for the export)\n"))
    if not stamped:
        print("NOTICE: the exe has Godot's stock icon and file properties: set up rcedit for the export (docs/RELEASE.md, Exe icon and file properties).", file=sys.stderr)
    print((OUT / "BUILD.txt").read_text(encoding="utf-8"), end="")
    print("PACK OK:", OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
