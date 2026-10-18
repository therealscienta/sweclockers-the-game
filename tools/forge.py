#!/usr/bin/env python3
"""P-06 sprite forge for "SweClockers the Game".

Sprites are text grids (one character per pixel) in tools/forge_art/*.py. This script checks them
against docs/ART-BIBLE.md and data/assets.csv, renders the PNGs and writes a contact sheet.
Needs Pillow only.
  python tools/forge.py                 render everything defined, write the contact sheet
  python tools/forge.py --run 1         only rows 1-12 of data/assets.csv (12 rows per run)
  python tools/forge.py --only swec_ov  only the named asset ids
  python tools/forge.py --check         write nothing, fail if a PNG on disk differs from a fresh render

Files (ART-BIBLE section 2): sprites `spr_<type>_<id>_<anim>.png`, one horizontal strip per animation.
Tiles are drawn once in slot letters (F S W R A H) and baked per area; `tile_<id>[_<anim>].png` is the
Startsidan bake. Output folders follow the atlas groups: characters, foes, items, fx, ui, tiles.
Never edit the PNGs: change the grids and re-run.
"""
import argparse
import csv
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))
from forge_art import pix  # noqa: E402

ASSETS_CSV = ROOT / "data" / "assets.csv"
BIBLE = ROOT / "docs" / "ART-BIBLE.md"
OUT = ROOT / "assets"
REVIEW = Path(__file__).resolve().parent / "forge_review"
RUN_SIZE = 12
BUDGET = {16: 4, 32: 6, 48: 8}   # colours per sprite, ink counted, transparent not
TILE_BUDGET = 5                  # colours per tile cell
GROUPS = {"player": "characters", "npc": "characters", "enemy": "foes", "boss": "foes",
          "item": "items", "award": "items", "like": "items", "fx": "fx", "ui": "ui",
          "font": "ui", "tile": "tiles", "tileset": "tiles", "backdrop": "backdrops"}


# ---------------------------------------------------------------- loading
def load_rows():
    with open(ASSETS_CSV, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def parse_frames(spec):
    """'idle_d:1;walk_d:4' -> {'idle_d': 1, 'walk_d': 4}"""
    return {a: int(n) for a, n in (p.split(":") for p in spec.split(";"))}


def load_assets():
    from forge_art import foes, mascot, npcs, tiles
    found = {}
    for mod in (mascot, npcs, foes, tiles):
        for a in mod.ASSETS:
            if a.id in found:
                sys.exit(f"duplicate asset id {a.id}")
            found[a.id] = a
    return found


def check_palette():
    """The palette in pix.py must equal the table in docs/ART-BIBLE.md."""
    text = BIBLE.read_text(encoding="utf-8")
    doc = {m.group(1): m.group(3).lower()
           for m in re.finditer(r"^\| ([0-9a-f]) \| (\w+) \| #([0-9a-fA-F]{6}) \|", text, re.M)}
    if doc != pix.PALETTE:
        sys.exit("palette in tools/forge_art/pix.py differs from docs/ART-BIBLE.md section 1")


# ------------------------------------------------------------ validating
def asset_errors(a, row):
    """Hard errors for one asset, plus notes (silhouette checks)."""
    errs, notes = [], []
    if row is None:
        return [f"{a.id}: not in data/assets.csv"], notes
    w, h = (int(v) for v in row["size"].split("x"))
    want = parse_frames(row["frames"])
    if row["type"] not in ("tile", "player", "npc", "enemy", "boss"):
        errs.append(f"{a.id}: type {row['type']} not handled by this run")
    got = {k: len(v) for k, v in a.anims.items()}
    if got != want:
        errs.append(f"{a.id}: frames {got} but assets.csv says {want}")
    is_tile = row["type"] == "tile"
    allowed = set(".0123456789abcdef") | (set(pix.SLOTS) if is_tile else set())
    used_all = set()
    for anim, frames in a.anims.items():
        for i, f in enumerate(frames):
            if len(f) != h or any(len(r) != w for r in f):
                errs.append(f"{a.id}/{anim}[{i}]: not {w}x{h}")
                continue
            chars = set("".join(f)) - {"."}
            bad = chars - allowed
            if bad:
                errs.append(f"{a.id}/{anim}[{i}]: characters {sorted(bad)} not allowed")
            used_all |= chars
            if is_tile and len(chars) > TILE_BUDGET:
                errs.append(f"{a.id}/{anim}[{i}]: {len(chars)} colours, tile budget is {TILE_BUDGET}")
            if not is_tile and w >= 32:
                bare = sum(1 for y in range(h) for x in range(w)
                           if f[y][x] not in ".0" and any(
                               not (0 <= x + dx < w and 0 <= y + dy < h) or f[y + dy][x + dx] == "."
                               for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))))
                if bare:
                    notes.append(f"{a.id}/{anim}[{i}]: {bare} silhouette pixels without ink outline")
    if not is_tile and w in BUDGET and len(used_all) > BUDGET[w]:
        errs.append(f"{a.id}: {len(used_all)} colours, budget for {w}x{h} is {BUDGET[w]}")
    return errs, notes


# -------------------------------------------------------------- rendering
def hexrgb(c):
    return tuple(int(pix.PALETTE[c][i:i + 2], 16) for i in (0, 2, 4))


def render_frame(frame, area="S"):
    m = pix.slot_map(area)
    img = Image.new("RGBA", (len(frame[0]), len(frame)), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(frame):
        for x, c in enumerate(row):
            if c != ".":
                px[x, y] = hexrgb(m.get(c, c)) + (255,)
    return img


def render_strip(frames, area="S"):
    w, h = len(frames[0][0]), len(frames[0])
    strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        strip.paste(render_frame(f, area), (i * w, 0))
    return strip


def out_name(row, anim, single):
    t, i = row["type"], row["id"]
    if t == "tile":
        return f"tile_{i}.png" if single else f"tile_{i}_{anim}.png"
    return f"spr_{t}_{i}_{anim}.png"


def outputs(a, row):
    """[(path, image)] for one asset."""
    res = []
    for anim, frames in a.anims.items():
        path = OUT / GROUPS[row["type"]] / out_name(row, anim, len(a.anims) == 1)
        res.append((path, render_strip(frames)))
    return res


# ----------------------------------------------------------- contact sheet
def load_font(size=11):
    try:
        f = ImageFont.load_default(size)
    except TypeError:
        f = ImageFont.load_default()
    return f


def text(d, xy, s, font, fill=pix.PALETTE["4"]):
    d.fontmode = "1"
    d.text(xy, s, font=font, fill="#" + fill)


def asset_block(a, row, scale=8, bg="1"):
    """One asset at 8x on the Startsidan floor colour, 8 frames (16 px) or 4 (32 px) per row."""
    font = load_font()
    w, h = len(next(iter(a.anims.values()))[0][0]), len(next(iter(a.anims.values()))[0])
    per_row = max(1, 1100 // (w * scale + 8))
    pad, label_w, head = 8, 96, 18
    rows = []
    for anim, frames in a.anims.items():
        for k in range(0, len(frames), per_row):
            rows.append((anim if k == 0 else "", frames[k:k + per_row]))
    cell = w * scale + pad
    W = label_w + max(len(fr) for _, fr in rows) * cell + pad
    H = head + len(rows) * (h * scale + pad) + pad
    blk = Image.new("RGBA", (W, H), "#" + pix.PALETTE["0"])
    d = ImageDraw.Draw(blk)
    text(d, (4, 2), f"{a.id}  {row['type']} {row['size']}  {row['frames']}", font)
    y = head
    for label, frames in rows:
        text(d, (4, y + 2), label, font, pix.PALETTE["3"])
        for i, f in enumerate(frames):
            tile = Image.new("RGBA", (w * scale, h * scale), "#" + pix.PALETTE[bg])
            sp = render_frame(f).resize((w * scale, h * scale), Image.NEAREST)
            tile.alpha_composite(sp)
            blk.paste(tile, (label_w + i * cell, y))
        y += h * scale + pad
    return blk


def room_preview(a_wall, a_floor, a_pager, a_link, area, sprites, scale=2):
    """A 20x11 room baked in one area's colours: border walls, floor, doors, a few sprites."""
    import random
    cols, rows = 20, 11
    doors = {(19, 5): ("pager", "e"), (0, 5): ("pager", "w"), (6, 0): ("link", "n"), (14, 10): ("link", "s")}
    solid = lambda x, y: not (0 < x < cols - 1 and 0 < y < rows - 1)
    rnd = random.Random(7)
    img = Image.new("RGBA", (cols * 16, rows * 16), (0, 0, 0, 255))
    for y in range(rows):
        for x in range(cols):
            if (x, y) in doors:
                kind, d = doors[(x, y)]
                t = (a_pager if kind == "pager" else a_link).anims[d][0]
            elif solid(x, y):
                m = sum(b for b, (dx, dy) in zip((1, 2, 4, 8), ((0, -1), (1, 0), (0, 1), (-1, 0)))
                        if solid(x + dx, y + dy) or (x + dx, y + dy) in doors)
                t = a_wall.anims["auto"][m]
            else:
                t = a_floor.anims["v"][rnd.randrange(4)]
            img.paste(render_frame(t, area), (x * 16, y * 16))
    for frame, (x, y) in sprites:
        img.alpha_composite(render_frame(frame), (x * 16, y * 16))
    return img.resize((img.width * scale, img.height * scale), Image.NEAREST)


def contact_sheet(selected, rows_by_id, found, path):
    blocks = [asset_block(a, rows_by_id[a.id]) for a in selected]
    font = load_font()
    needed = ("ov_wall", "ov_floor", "ov_door_pager", "ov_door_link")
    if all(n in found for n in needed):
        sprites = []
        if "swec_ov" in found:
            sprites.append((found["swec_ov"].anims["idle_d"][0], (4, 5)))
            sprites.append((found["swec_ov"].anims["walk_r"][0], (8, 3)))
        if "stammisen" in found:
            sprites.append((found["stammisen"].anims["idle"][0], (12, 6)))
        for code, (name, *_rest) in pix.AREAS.items():
            room = room_preview(found["ov_wall"], found["ov_floor"], found["ov_door_pager"],
                                found["ov_door_link"], code, sprites)
            blk = Image.new("RGBA", (room.width, room.height + 18), "#" + pix.PALETTE["0"])
            text(ImageDraw.Draw(blk), (4, 2), f"bake {code} {name}: walls, floor, doors, mascot, Stammisen", font)
            blk.paste(room, (0, 18))
            blocks.append(blk)
    max_w = 2400
    shelves, x, y, shelf_h = [], 0, 0, 0
    for b in blocks:
        if x and x + b.width > max_w:
            x, y, shelf_h = 0, y + shelf_h + 8, 0
        shelves.append((b, x, y))
        x += b.width + 8
        shelf_h = max(shelf_h, b.height)
    W = max(b.width + sx for b, sx, _ in shelves)
    H = max(b.height + sy for b, _, sy in shelves)
    sheet = Image.new("RGBA", (W, H), "#" + pix.PALETTE["0"])
    for b, sx, sy in shelves:
        sheet.paste(b, (sx, sy))
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(path)


# --------------------------------------------------------------------- main
def same_pixels(path, img):
    if not path.exists():
        return False
    with Image.open(path) as old:
        old = old.convert("RGBA")
        return old.size == img.size and old.tobytes() == img.tobytes()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--run", type=int, help="only rows (N-1)*12+1 .. N*12 of data/assets.csv")
    ap.add_argument("--only", nargs="+", metavar="ID", help="only these asset ids")
    ap.add_argument("--check", action="store_true", help="write nothing; fail if files on disk differ")
    args = ap.parse_args()

    check_palette()
    rows = load_rows()
    rows_by_id = {r["id"]: r for r in rows}
    found = load_assets()
    if args.run:
        ids = [r["id"] for r in rows[(args.run - 1) * RUN_SIZE: args.run * RUN_SIZE]]
        selected = [found[i] for i in ids if i in found]
        missing = [i for i in ids if i not in found]
        if missing:
            print("not drawn yet in this run:", ", ".join(missing))
    elif args.only:
        selected = [found[i] for i in args.only]
    else:
        order = {r["id"]: n for n, r in enumerate(rows)}
        selected = sorted(found.values(), key=lambda a: order.get(a.id, 1 << 30))

    failed = False
    for a in selected:
        errs, notes = asset_errors(a, rows_by_id.get(a.id))
        for e in errs:
            print("ERROR", e)
        for n in notes:
            print("note ", n)
        failed |= bool(errs)
    if failed:
        sys.exit(1)

    stale, wrote = [], 0
    for a in selected:
        row = rows_by_id[a.id]
        for path, img in outputs(a, row):
            if args.check:
                if not same_pixels(path, img):
                    stale.append(path.relative_to(ROOT))
            else:
                path.parent.mkdir(parents=True, exist_ok=True)
                img.save(path, optimize=True)
                wrote += 1
        colours = len(set("".join("".join(f) for fs in a.anims.values() for f in fs)) - {"."})
        print(f"{a.id:16} {row['type']:7} {row['size']:6} {row['frames']:44} {colours} colours")
    if args.check:
        if stale:
            print("stale or missing:", *stale, sep="\n  ")
            sys.exit(1)
        print("assets match the grids")
        return
    sheet = REVIEW / (f"contact_run{args.run}.png" if args.run else "contact_sheet.png")
    contact_sheet(selected, rows_by_id, found, sheet)
    print(f"wrote {wrote} PNGs and {sheet.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
