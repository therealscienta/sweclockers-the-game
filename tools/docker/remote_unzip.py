#!/usr/bin/env python3
"""Extracts some members of a zip that is behind a URL, fetching only the parts it needs (HTTP Range requests).

Usage: python3 remote_unzip.py <url> <dest folder> <member> [<member> ...]

A member is named by its file name alone (`web_nothreads_release.zip`), wherever it sits in the zip. The Dockerfile
uses this on Godot's export templates file: it is 1.3 GB, and the web build needs about 20 MB of it. Exits 1 when
the server does not do range requests or a member is missing.
"""
import io
import shutil
import sys
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path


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


def main(argv: list[str]) -> int:
    if len(argv) < 4:
        print(__doc__)
        return 1
    url, dest, wanted = argv[1], Path(argv[2]), argv[3:]
    dest.mkdir(parents=True, exist_ok=True)
    src = io.BufferedReader(RangeFile(url), buffer_size=4 * 2**20)
    with zipfile.ZipFile(src) as z:
        by_name = {Path(i.filename).name: i for i in z.infolist() if not i.is_dir()}
        missing = [w for w in wanted if w not in by_name]
        if missing:
            print(f"not in the zip: {', '.join(missing)}\nit holds: {', '.join(sorted(by_name))}", file=sys.stderr)
            return 1
        for name in wanted:
            with z.open(by_name[name]) as member, (dest / name).open("wb") as out:  # zipfile checks the CRC at the end
                shutil.copyfileobj(member, out)
            print(f"{name}: {(dest / name).stat().st_size / 2**20:.1f} MiB")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
