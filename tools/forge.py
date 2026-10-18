#!/usr/bin/env python3
"""P-06 sprite forge for "SweClockers the Game".

Sprites are text grids (one character per pixel) in tools/forge_art/*.py. This script checks them
against docs/ART-BIBLE.md and data/assets.csv, renders the PNGs and writes a contact sheet.
Needs Pillow only.
  python tools/forge.py                 render everything defined, write the contact sheet
  python tools/forge.py --run 1         only rows 1-12 of data/assets.csv (12 rows per run)
  python tools/forge.py --only swec_ov  only the named asset ids
  python tools/forge.py --check         write nothing, fail if a PNG on disk differs from a fresh render
  python tools/forge.py --legs          add the mascot trouser options to the contact sheet (always on for --run 2)

Files (ART-BIBLE section 2): sprites `spr_<type>_<id>_<anim>.png`, one horizontal strip per animation.
Tiles are drawn once in slot letters (F S W R A H) and baked per area; `tile_<id>[_<anim>].png` is the
Startsidan bake. A tileset is 64 cells in a 256x64 sheet baked per area (`ts_<id>[_<area>].png`) and a
backdrop is one 320x180 image (`bg_<id>.png`). Output folders follow the atlas groups: characters, foes,
items, fx, ui, tiles, backdrops.
Never edit the PNGs: change the grids and re-run.
"""
import argparse
import csv
import re
import sys
import unicodedata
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
BACKDROP_BUDGET = 8              # colours per backdrop, ink counted
HANDLED = ("tile", "tileset", "backdrop", "award", "player", "npc", "enemy", "boss")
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
    from forge_art import awards, backdrops, foes, mascot, npcs, tiles, tilesets
    found = {}
    for mod in (mascot, npcs, foes, awards, tiles, tilesets, backdrops):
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
    kind = row["type"]
    w, h = (int(v) for v in row["size"].split("x"))
    want = parse_frames(row["frames"])
    if kind not in HANDLED:
        errs.append(f"{a.id}: type {kind} not handled by this run")
    got = {k: len(v) for k, v in a.anims.items()}
    if got != want:
        errs.append(f"{a.id}: frames {got} but assets.csv says {want}")
    is_tile = kind in ("tile", "tileset")
    cw, ch = (16, 16) if kind == "tileset" else (w, h)       # a tileset is a sheet of 16x16 cells
    if kind == "tileset" and sum(want.values()) != (w // 16) * (h // 16):
        errs.append(f"{a.id}: {sum(want.values())} cells do not fill {w}x{h}")
    allowed = set(".0123456789abcdef") | (set(pix.SLOTS) if is_tile else set())
    used_all = set()
    for anim, frames in a.anims.items():
        for i, f in enumerate(frames):
            if len(f) != ch or any(len(r) != cw for r in f):
                errs.append(f"{a.id}/{anim}[{i}]: not {cw}x{ch}")
                continue
            chars = set("".join(f)) - {"."}
            bad = chars - allowed
            if bad:
                errs.append(f"{a.id}/{anim}[{i}]: characters {sorted(bad)} not allowed")
            used_all |= chars
            if is_tile and len(chars) > TILE_BUDGET:
                errs.append(f"{a.id}/{anim}[{i}]: {len(chars)} colours, tile budget is {TILE_BUDGET}")
            if kind in ("player", "npc", "enemy", "boss") and w >= 32:
                bare = sum(1 for y in range(h) for x in range(w)
                           if f[y][x] not in ".0" and any(
                               not (0 <= x + dx < w and 0 <= y + dy < h) or f[y + dy][x + dx] == "."
                               for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))))
                if bare:
                    notes.append(f"{a.id}/{anim}[{i}]: {bare} silhouette pixels without ink outline")
    if kind == "backdrop" and len(used_all) > BACKDROP_BUDGET:
        errs.append(f"{a.id}: {len(used_all)} colours, backdrop budget is {BACKDROP_BUDGET}")
    if not is_tile and kind != "backdrop" and w in BUDGET and len(used_all) > BUDGET[w]:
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


def render_sheet(frames, cols, area="S"):
    """Frames as a grid of cells, `cols` per row (tilesets)."""
    w, h = len(frames[0][0]), len(frames[0])
    rows = -(-len(frames) // cols)
    sheet = Image.new("RGBA", (w * cols, h * rows), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(render_frame(f, area), ((i % cols) * w, (i // cols) * h))
    return sheet


def outputs(a, row):
    """[(path, image)] for one asset."""
    t = row["type"]
    if t == "tileset":
        (frames,) = a.anims.values()
        areas = row["area"].split("+")
        cols = int(row["size"].split("x")[0]) // 16
        return [(OUT / GROUPS[t] / (f"ts_{a.id}.png" if len(areas) == 1 else f"ts_{a.id}_{ar}.png"),
                 render_sheet(frames, cols, ar)) for ar in areas]
    if t == "backdrop":
        (frames,) = a.anims.values()
        return [(OUT / GROUPS[t] / f"bg_{a.id}.png", render_frame(frames[0]))]
    res = []
    for anim, frames in a.anims.items():
        path = OUT / GROUPS[t] / out_name(row, anim, len(a.anims) == 1)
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
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode()   # the preview font has no å ä ö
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


SLOT_LEGEND = ["slots  0-15 wall (mask N1 E2 S4 W8)   16-19 floor   20-27 doors e e w w n n s s   28 lock   29-30 pickup base",
               "31-32 Kaffemaskin   33-34 news board   35-36 help board   37-40 boss link (a later run)   41-52 props   53-63 decor"]

ROOMS = {
    "S1": """####################
#.K............A...#
#..................#
#...##........##...#
#...##...N....##...#
#..................D
#...##........##...#
#...##........##...#
#.................I#
#..P...............#
####################""",
    "D1": """####################
#.K..............A.#
#..................#
#...##....N...##...#
#...##........##...#
#...##........##...D
#..................#
#...##........##...#
#...##........##...#
#................I.#
##########D#########""",
}
UI_BOXES = ((8, 8, 151, 39), (168, 64, 311, 103), (8, 112, 167, 175), (168, 112, 311, 175))


def tileset_block(a, row, area, scale=3):
    """One baked tileset on its floor colour, 16 slots to a row, with the slot legend under it."""
    font = load_font()
    (frames,) = a.anims.values()
    floor = pix.PALETTE[pix.slot_map(area)["F"]]
    sheet = Image.new("RGBA", (256, 64), "#" + floor)
    sheet.alpha_composite(render_sheet(frames, 16, area))
    sheet = sheet.resize((256 * scale, 64 * scale), Image.NEAREST)
    blk = Image.new("RGBA", (256 * scale, 64 * scale + 18 + 12 * len(SLOT_LEGEND)), "#" + pix.PALETTE["0"])
    d = ImageDraw.Draw(blk)
    name = f"ts_{a.id}.png" if len(row["area"].split("+")) == 1 else f"ts_{a.id}_{area}.png"
    text(d, (4, 2), f"{name}  {row['size']}  area {area}", font)
    blk.paste(sheet, (0, 18))
    for i, line in enumerate(SLOT_LEGEND):
        text(d, (4, 18 + 64 * scale + 12 * i), line, font, pix.PALETTE["3"])
    return blk


def room_from_tileset(frames, layout, area, sprites, lock_door=True, scale=2):
    """A GDD room (S1 or D1) built from a baked tileset: border walls, doors, floor, the two
    2x2 blocks as props, Kaffemaskin, news board, a pickup base, and sprites on top."""
    import random
    rows = layout.split("\n")
    nr, nc = len(rows), len(rows[0])
    border = lambda x, y: x in (0, nc - 1) or y in (0, nr - 1)
    solid = lambda x, y: not (0 <= x < nc and 0 <= y < nr) or rows[y][x] == "D" or (rows[y][x] == "#" and border(x, y))
    rnd = random.Random(3)
    img = Image.new("RGBA", (nc * 16, nr * 16), (0, 0, 0, 255))

    def put(slot, x, y):
        img.alpha_composite(render_frame(frames[slot], area), (x * 16, y * 16))

    for y in range(nr):
        for x in range(nc):
            put(16 + rnd.randrange(4), x, y)
    used, blocks = set(), 0
    for y in range(nr):
        for x in range(nc):
            ch = rows[y][x]
            if ch == "D":
                put(20 if x == nc - 1 else 22 if x == 0 else 24 if y == 0 else 26, x, y)
                if lock_door and x == nc - 1:
                    put(28, x, y)
            elif ch == "#" and border(x, y):
                put(sum(b for b, (dx, dy) in zip((1, 2, 4, 8), ((0, -1), (1, 0), (0, 1), (-1, 0)))
                        if solid(x + dx, y + dy)), x, y)
            elif ch == "#" and (x, y) not in used:
                base = 41 if blocks % 2 == 0 else 45
                blocks += 1
                for k, (dx, dy) in enumerate(((0, 0), (1, 0), (0, 1), (1, 1))):
                    used.add((x + dx, y + dy))
                    put(base + k, x + dx, y + dy)
            elif ch == "K":
                put(31, x, y)
            elif ch == "A":
                put(33, x, y)
            elif ch == "I":
                put(29, x, y)
    for frame, (x, y) in sprites:
        img.alpha_composite(render_frame(frame), (x * 16, y * 16))
    return img.resize((img.width * scale, img.height * scale), Image.NEAREST)


def backdrop_block(a, found, scale=2):
    """A backdrop with the mascot portrait, a foe, and the battle UI footprints (preview only)."""
    font = load_font()
    img = render_frame(a.anims["bg"][0]).convert("RGBA")
    if "swec_battle" in found:
        img.alpha_composite(render_frame(found["swec_battle"].anims["idle"][0]), (32, 64))
    if "fan_intal" in found:
        img.alpha_composite(render_frame(found["fan_intal"].anims["idle"][0]), (224, 8))
    img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    d = ImageDraw.Draw(img)
    for x0, y0, x1, y1 in UI_BOXES:
        d.rectangle((x0 * scale, y0 * scale, (x1 + 1) * scale - 1, (y1 + 1) * scale - 1), outline="#" + pix.PALETTE["a"])
    blk = Image.new("RGBA", (img.width, img.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), f"bg_{a.id}.png  320x180  with portraits and UI footprints (gold boxes, preview only)", font)
    blk.paste(img, (0, 18))
    return blk


def legs_block(scale=6):
    """The mascot's trouser options, run 2 style review: each style on a dusk, ink and brown floor."""
    from forge_art import mascot
    font = load_font()
    cols = []
    for st in mascot.LEG_STYLES:
        fr = mascot.overworld(st)
        cols.append((st, [fr["idle_d"][0]] + fr["walk_d"] + [fr["idle_r"][0]] + fr["walk_r"][:2]))
    floors = (("1", "Startsidan, Fyndtrådar"), ("5", "Marknad, Stationära"), ("0", "Grafikkort, Kylning, Övriga"))
    cell = 16 * scale + 4
    label_w, head = 150, 18
    blk = Image.new("RGBA", (label_w + len(cols[0][1]) * cell + 4, head + len(floors) * len(cols) * cell + 4), "#" + pix.PALETTE["0"])
    d = ImageDraw.Draw(blk)
    text(d, (4, 2), f"mascot trousers: dusk (Art Bible) / steel (tie and trousers) / rim (lit paper edge); ships: {mascot.STYLE}; idle_d, walk_d, idle_r, walk_r", font)
    y = head
    for fl, where in floors:
        for st, frames in cols:
            text(d, (4, y + 4), f"{st}  on {where}", font, pix.PALETTE["3"])
            for i, f in enumerate(frames):
                t = Image.new("RGBA", (16, 16), "#" + pix.PALETTE[fl])
                t.alpha_composite(render_frame(f))
                blk.paste(t.resize((16 * scale, 16 * scale), Image.NEAREST), (label_w + i * cell, y))
            y += cell
    return blk


def contact_sheet(selected, rows_by_id, found, path, legs=False):
    ids = {a.id for a in selected}
    blocks = []
    for a in selected:
        row = rows_by_id[a.id]
        if row["type"] == "tileset":
            blocks += [tileset_block(a, row, ar) for ar in row["area"].split("+")]
        elif row["type"] == "backdrop":
            blocks.append(backdrop_block(a, found))
        else:
            blocks.append(asset_block(a, row))
    font = load_font()
    if legs:
        blocks.append(legs_block())
    sprites = [(found["swec_ov"].anims["idle_d"][0], (3, 9)), (found["stammisen"].anims["idle"][0], (9, 4))]
    for tsid, room, area, note in (("ov_hub", "S1", "S", "Startsidan S1"), ("ov_hub", "S1", "F", "the hub tileset baked for Fyndtrådar, in the S1 layout"),
                                   ("ov_stationara", "D1", "D", "Stationära datorer D1")):
        if tsid in ids and tsid in found:
            (frames,) = found[tsid].anims.values()
            pic = room_from_tileset(frames, ROOMS[room], area, sprites)
            blk = Image.new("RGBA", (pic.width, pic.height + 18), "#" + pix.PALETTE["0"])
            text(ImageDraw.Draw(blk), (4, 2), f"{note}: GDD layout, doors, lock on the east door, props, Kaffemaskin, news board", font)
            blk.paste(pic, (0, 18))
            blocks.append(blk)
    needed = ("ov_wall", "ov_floor", "ov_door_pager", "ov_door_link")
    if "ov_wall" in ids and all(n in found for n in needed):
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
    ap.add_argument("--legs", action="store_true", help="add the mascot trouser options to the contact sheet (always on for run 2)")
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
    contact_sheet(selected, rows_by_id, found, sheet, legs=args.legs or args.run == 2)
    print(f"wrote {wrote} PNGs and {sheet.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
