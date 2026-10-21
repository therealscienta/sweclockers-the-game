#!/usr/bin/env python3
"""Makes a folder that `npx wrangler deploy` can publish as a Cloudflare Worker with static assets.

Usage: python3 tools/pack_cloudflare.py <web zip or folder with index.html> [--out build/cloudflare]

Cloudflare's static assets hold at most 25 MiB a file and the web export's index.wasm is about 38 MiB, so
the wasm goes into the folder gzipped as index.wasm.gz (about 10 MiB) and tools/cloudflare/worker.js serves
it as /index.wasm with Content-Encoding: gzip. Every other file is copied as it is. Exits 1 and lists
every problem. The deploy itself is the owner's step (a Cloudflare account); see docs/PLAYTEST-DEV.md.
"""
import argparse
import gzip
import shutil
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CF_MAX_FILE = 25 * 2**20  # one static asset, Free and Paid plans (Cloudflare Workers limits)
WASM = "index.wasm"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("source", type=Path, help="the web zip from tools/release.sh, or an unpacked folder")
    ap.add_argument("--out", type=Path, default=ROOT / "build" / "cloudflare")
    args = ap.parse_args()

    site = args.out / "site"
    if args.out.exists():
        shutil.rmtree(args.out)
    site.mkdir(parents=True)
    if args.source.is_dir():
        shutil.copytree(args.source, site, dirs_exist_ok=True)
    else:
        with zipfile.ZipFile(args.source) as z:
            for name in z.namelist():
                if Path(name).is_absolute() or ".." in Path(name).parts:
                    print("PROBLEM: unsafe path in the zip:", name)
                    return 1
            z.extractall(site)

    problems: list[str] = []
    if not (site / "index.html").is_file():
        problems.append("no index.html at the root of the web build")
    wasm = site / WASM
    if not wasm.is_file():
        problems.append(f"no {WASM} in the web build")
    else:
        with wasm.open("rb") as src, gzip.GzipFile(site / (WASM + ".gz"), "wb", compresslevel=9, mtime=0) as dst:
            shutil.copyfileobj(src, dst)
        wasm.unlink()
    for f in sorted(site.rglob("*")):
        if f.is_file() and f.stat().st_size > CF_MAX_FILE:
            problems.append(f"{f.relative_to(site)} is {f.stat().st_size / 2**20:.1f} MiB, over Cloudflare's 25 MiB a file")
    for name in ("worker.js", "wrangler.jsonc"):
        shutil.copy(ROOT / "tools" / "cloudflare" / name, args.out / name)

    if problems:
        print("\n".join("PROBLEM: " + p for p in problems))
        return 1
    files = [f for f in site.rglob("*") if f.is_file()]
    print(f"Wrote {args.out} ({len(files)} files, {sum(f.stat().st_size for f in files) / 2**20:.1f} MiB, "
          f"{WASM}.gz {(site / (WASM + '.gz')).stat().st_size / 2**20:.1f} MiB).")
    print(f"Next: cd {args.out} && npx wrangler login && npx wrangler deploy")
    return 0


if __name__ == "__main__":
    sys.exit(main())
