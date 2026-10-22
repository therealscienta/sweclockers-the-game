#!/usr/bin/env python3
"""Installs the pinned Godot editor and the web export templates, with nothing but Python's standard library.

Usage: python3 fetch_godot.py <engine_pin, e.g. 4.7.2.stable> <editor arch: x86_64 or arm64> <base url> <editor path> [templates]

Downloads the Linux editor from <base url>/<version>-<release>/ (GitHub's releases), checks it against that release's
SHA512-SUMS.txt and installs it at <editor path>. The export templates come out of Godot's export templates
file, which is 1.3 GB and holds a few tens of MB the builds need, so only those members are read, with HTTP Range
requests, into ~/.local/share/godot/export_templates/<engine_pin>/. [templates] is a comma list of `web` (default) and
`windows` (the release templates of the Windows preset, which asks for a console wrapper too). Exits 1 on a bad
checksum, a missing member or a server that does not do range requests. The Dockerfile uses it so that the Godot stage
needs no apt packages, and `.github/workflows/release.yml` uses it for the Windows exe.
"""
import hashlib
import io
import shutil
import stat
import sys
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

TEMPLATE_SETS = {
    'web': ('web_nothreads_release.zip', 'web_release.zip'),  # thread_support off or on in the web preset
    'windows': ('windows_release_x86_64.exe', 'windows_release_x86_64_console.exe'),  # the console wrapper is on in the Windows preset
}


def open_range(url: str, start: int, end: int):
    """One ranged GET, retried a few times; returns (response). The caller reads and closes it."""
    for attempt in range(4):
        try:
            return urllib.request.urlopen(urllib.request.Request(url, headers={"Range": f"bytes={start}-{end}"}), timeout=60)
        except (urllib.error.URLError, TimeoutError) as e:
            if attempt == 3:
                raise SystemExit(f"fetching {url} bytes {start}-{end} failed: {e}")
            time.sleep(2 ** attempt)


class RangeFile(io.RawIOBase):
    """A read-only, seekable file over a URL that supports Range requests."""

    def __init__(self, url: str):
        with open_range(url, 0, 0) as r:
            if r.status != 206:
                raise SystemExit(f"{url} does not support range requests (HTTP {r.status})")
            self.url = r.geturl()  # GitHub release assets redirect to a signed address; keep that one
            self.size = int(r.headers["Content-Range"].rsplit("/", 1)[1])
        self.pos = 0

    def readable(self) -> bool:
        return True

    def seekable(self) -> bool:
        return True

    def tell(self) -> int:
        return self.pos

    def seek(self, offset: int, whence: int = 0) -> int:
        self.pos = (offset, self.pos + offset, self.size + offset)[whence]
        return self.pos

    def readinto(self, buf) -> int:
        if self.pos >= self.size:
            return 0
        end = min(self.pos + len(buf), self.size) - 1
        with open_range(self.url, self.pos, end) as r:
            data = r.read()
        buf[: len(data)] = data
        self.pos += len(data)
        return len(data)


def extract_members(url: str, dest: Path, wanted: tuple[str, ...]) -> None:
    """Writes the named members (by file name, wherever they sit in the zip) of the zip at `url` into `dest`."""
    dest.mkdir(parents=True, exist_ok=True)
    src = io.BufferedReader(RangeFile(url), buffer_size=4 * 2**20)
    with zipfile.ZipFile(src) as z:
        by_name = {Path(i.filename).name: i for i in z.infolist() if not i.is_dir()}
        missing = [w for w in wanted if w not in by_name]
        if missing:
            raise SystemExit(f"not in the zip: {', '.join(missing)}\nit holds: {', '.join(sorted(by_name))}")
        for name in wanted:
            with z.open(by_name[name]) as member, (dest / name).open("wb") as out:  # zipfile checks the CRC at the end
                shutil.copyfileobj(member, out)
            print(f"{name}: {(dest / name).stat().st_size / 2**20:.1f} MiB")


def download(url: str, path: Path) -> None:
    for attempt in range(4):
        try:
            with urllib.request.urlopen(url, timeout=120) as r, path.open("wb") as out:
                shutil.copyfileobj(r, out)
            return
        except (urllib.error.URLError, TimeoutError) as e:
            if attempt == 3:
                raise SystemExit(f"downloading {url} failed: {e}")
            time.sleep(2 ** attempt)


def main(argv: list[str]) -> int:
    if len(argv) not in (5, 6):
        print(__doc__)
        return 1
    pin, arch, base_url, editor = argv[1], argv[2], argv[3].rstrip("/"), Path(argv[4])
    sets = argv[5].split(",") if len(argv) == 6 else ["web"]
    unknown = [t for t in sets if t not in TEMPLATE_SETS]
    if unknown:
        print(f"unknown template set {', '.join(unknown)}; choose from {', '.join(TEMPLATE_SETS)}")
        return 1
    version, release = pin.rsplit(".", 1)  # 4.7.2.stable -> 4.7.2 and stable
    tag = f"{version}-{release}"
    base = f"{base_url}/{tag}"

    name = f"Godot_v{tag}_linux.{arch}.zip"
    zip_path = editor.with_name(name)
    download(f"{base}/{name}", zip_path)
    sums = urllib.request.urlopen(f"{base}/SHA512-SUMS.txt", timeout=60).read().decode()
    want = next((l.split()[0] for l in sums.splitlines() if l.split()[-1:] == [name]), "")
    got = hashlib.sha512(zip_path.read_bytes()).hexdigest()
    if not want or got != want:
        raise SystemExit(f"{name}: SHA-512 is {got}, the release lists {want or 'nothing'}")
    with zipfile.ZipFile(zip_path) as z:
        with z.open(f"Godot_v{tag}_linux.{arch}") as member, editor.open("wb") as out:
            shutil.copyfileobj(member, out)
    editor.chmod(editor.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    zip_path.unlink()
    print(f"{editor}: {editor.stat().st_size / 2**20:.0f} MiB, SHA-512 of the zip matches")

    wanted = ("version.txt",) + tuple(name for t in sets for name in TEMPLATE_SETS[t])
    extract_members(f"{base}/Godot_v{tag}_export_templates.tpz", Path.home() / ".local/share/godot/export_templates" / pin, wanted)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
