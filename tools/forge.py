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
Startsidan bake. The bitmap font is 112 glyph cells (`.` clear, `#` white) written as one 128x64 sheet,
`assets/ui/font_main.png`. A tileset is 64 cells in a 256x64 sheet baked per area (`ts_<id>[_<area>].png`) and a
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
from forge_art import furniture, painted, pix  # noqa: E402
MASK_BITS = (1, 2, 4, 8)   # a ground tile's neighbour bits N, E, S, W (stage_tiles.py)

ASSETS_CSV = ROOT / "data" / "assets.csv"
BIBLE = ROOT / "docs" / "ART-BIBLE.md"
OUT = ROOT / "assets"
REVIEW = Path(__file__).resolve().parent / "forge_review"
RUN_SIZE = 12
# Runs 1 to 5 took 12 rows each in file order (the 52 first-priority rows). From run 6 the rows are picked by what the
# merged modules need first, so a run is listed by id (still 12 at most). `--run N` reads this table before it slices the file.
RUNS = {
    17: ["swec_ride", "key_turbostol"],   # the Turbostolen (V8): the Swec on the chair, 16x24, and its bag icon
    18: ["key_kylskap", "cool_vapokyl"],   # the Doom quest: Kylskåpet, its icon in the bag and on the ground, and the reward
    19: ["chip_guld"],   # Kisellotteriet, Pastamannen's quest: its reward, the delidded golden sample
    20: ["key_gem", "psu_platina"],   # Gemtestet, Chassifrågaren's quest: the paperclip and the reward
    21: ["md_walls", "md_cannon", "md_kanelbulle", "md_isbitar", "md_modkortet"],   # fridge Doom (docs/GDD-tech.md section 36): its walls, weapon and pickups
    22: ["ov_moderator", "ov_fake_mod", "grindskarm", "mod_fake", "boss_gate_battle"],   # the hack act (1.4.0)
    23: ["pw_sprites"],   # the password mini-game (docs/GDD-tech.md section 38): the defences, the attacks, the cracker, the database and the marks
    15: ["ov_map", "ov_sign_crumb"],   # the world map's tileset (runs 11 to 13 are the item, UI and effects redraw, 14 the mascot jacket)
    16: ["ov_moderator"],   # the Moderator (runs 11 to 13: item, UI and effects; 14: mascot jacket; 15: map tileset)
    6: ["swec_side", "grindvakten", "troll_whiner", "bot_scalper", "fan_nvidja", "troll_bait_st", "troll_pedant_st",
        "troll_whiner_st", "bot_spam_st", "bot_scalper_st", "battle_hardware", "battle_ovriga"],
    7: ["ov_marknad", "ov_grafikkort", "ov_kylning", "ov_ovriga", "ov_boss_link", "ov_shop_annons", "ov_shop_sell",
        "ov_vent", "ov_pool", "overklockaren", "unet", "webhallon"],
    8: ["boss_beige", "boss_gpu", "boss_psu", "st_ground", "st_oneway", "st_spike", "st_checkpoint", "st_exit",
        "st_beige", "st_gpu", "st_psu", "st_troll"],
    9: ["boss_troll", "st_steam_jet", "st_moving_platform", "st_undvik_coin", "st_floppy", "st_spam_wall", "st_ruler",
        "st_capacitor", "st_lane", "fire", "heat_shimmer", "life"],
    10: ["boss_pips", "heat_meter", "eljatten", "inkomplett", "netoffnet", "ov_board_fynd", "ov_shop_deal_unet",
         "ov_shop_deal_webhallon", "ov_shop_deal_eljatten", "ov_shop_deal_inkomplett", "ov_shop_deal_netoffnet", "con_voltpryl"],
    # Runs 11 to 13 are the items, UI and effects redraw of 20 Oct (docs/ART-BIBLE.md sections 4 and 7): every row of data/assets.csv
    # that was still undrawn but the two title pieces, which the backdrops job takes.
    11: ["con_pizza", "con_ignorelista", "con_omstart", "con_energi", "chip_dualcore", "chip_quadcore", "chip_karnkraft", "chip_intal",
         "chip_amdo", "chip_nvidja", "cool_orkan", "psu_stabil"],
    12: ["key_monsterkort", "key_kabel", "key_garantibevis", "key_returkvitto", "col_flakt", "col_kylpasta", "col_bannhammare",
         "junk_guldkabel", "status_icons", "stars", "market_panel", "button"],
    13: ["market_row", "avatar_member", "explosion", "toppklass_big", "utmarkt_big", "bra_produkt_big", "missar_malet_big", "undvik_big"],
    14: ["swec_ov", "swec_side"],   # the mascot in a suit jacket
}
BUDGET = {16: 4, 32: 6, 48: 8, 64: 10}   # colours per sprite, ink counted, transparent not
TALL_BUDGET = 6                  # a 16x24 character (docs/ART-BIBLE.md section 12.2): the 16 px rule is for 16x16
TALL_BUDGETS = {"swec_ride": 7}  # the Swec's six colours and the lime of the chair's RGB strip (V8, docs/GDD-tech.md section 31)
TILE_BUDGET = 5                  # colours per tile cell
KIT_BUDGET = 8                   # a cell of an interior set's kit rows (furniture, hangings, rugs: docs/ART-BIBLE.md section 12.9)
KIT_SETS = ("ov_hub", "ov_stationara", "ov_marknad", "ov_grafikkort", "ov_kylning", "ov_ovriga")
OBJECT_BUDGET = KIT_BUDGET       # an interactable that stands in a thread among the furniture, and its cells in every tileset (slots 31-36)
OBJECT_TILES = (
    "ov_kaffemaskin", "ov_board_news", "ov_board_help", "ov_sign_crumb",                     # every area (redrawn 23 Oct)
    "ov_board_fynd", "ov_shop_deal_unet", "ov_shop_deal_webhallon", "ov_shop_deal_eljatten",  # Fyndtrådar
    "ov_shop_deal_inkomplett", "ov_shop_deal_netoffnet",
    "ov_shop_annons", "ov_shop_sell",                                                          # Marknad
    "ov_vent", "ov_pool",                                                                      # Kylning's hazards
)
OBJECT_SLOTS = range(31, 37)
# The world map (`ov_map`): the ground (floor, road, tangle and the towns' paving) keeps the tile budget, and every other cell (the walls,
# house fronts and halls, the door step, the signs, the lots, the barriers, the town signs) is a piece in the kit's eight (section 12.9).
MAP_GROUND_SLOTS = set(range(16, 20)) | set(range(124, 128)) | {140, 141} | set(range(256, 312))
BACKDROP_BUDGET = 8              # colours per backdrop, ink counted
HANDLED = ("tile", "tileset", "backdrop", "award", "like", "item", "ui", "font", "fx", "player", "npc", "enemy", "boss")
UI_BUDGET = 5                    # colours per UI part, ink counted
GROUPS = {"player": "characters", "npc": "characters", "enemy": "foes", "boss": "foes",
          "item": "items", "award": "items", "like": "items", "fx": "fx", "ui": "ui",
          "font": "ui", "tile": "tiles", "tileset": "tiles", "backdrop": "backdrops"}


PAINTED_PROBLEMS: dict[str, list[str]] = {}   # what is wrong with the PNG of a painted asset (forge_art/painted.py)


# ---------------------------------------------------------------- loading
def load_rows():
    with open(ASSETS_CSV, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def parse_frames(spec):
    """'idle_d:1;walk_d:4' -> {'idle_d': 1, 'walk_d': 4}"""
    return {a: int(n) for a, n in (p.split(":") for p in spec.split(";"))}


def area_sheet(a, area):
    """The frames of a tileset baked for `area`: a set shared by two areas that look different (the hub since the sci-fi towns, 23 Oct)
    has one sheet an area, its animation named by the area; any other set has its one sheet."""
    return a.anims[area] if area in a.anims else next(iter(a.anims.values()))


def load_assets():
    from forge_art import area_tiles, awards, bosses, font, fridge, fx, hackers, items, mascot, moderator, npcs, pwgame, ride, stage_foes, stage_hazards, stage_tiles, tiles, tilesets, tilesets_areas, tilesets_map, title_logo, ui
    found = {}
    for mod in (mascot, moderator, hackers, npcs, ride, stage_foes, bosses, stage_tiles, stage_hazards, awards, items, ui, fx, font, tiles, area_tiles, tilesets, tilesets_areas, tilesets_map, title_logo, fridge, pwgame):
        for a in mod.ASSETS:
            if a.id in found:
                sys.exit(f"duplicate asset id {a.id}")
            found[a.id] = a
    rows = {r["id"]: r for r in load_rows()}
    for i in painted.IDS:                                       # art that is its own source: read the PNGs back as frames
        if i in found:
            sys.exit(f"duplicate asset id {i} (painted, and drawn in forge_art)")
        if i not in rows:
            sys.exit(f"painted asset {i} is not in data/assets.csv")
        w, h = (int(v) for v in rows[i]["size"].split("x"))
        anims, single = {}, len(parse_frames(rows[i]["frames"])) == 1
        for anim, n in parse_frames(rows[i]["frames"]).items():
            path = OUT / "backdrops" / f"bg_{i}.png" if rows[i]["type"] == "backdrop" else OUT / GROUPS[rows[i]["type"]] / out_name(rows[i], anim, single)
            anims[anim], problems = painted.read_strip(path, w, h, n)
            PAINTED_PROBLEMS.setdefault(i, []).extend(problems)
        found[i] = pix.Asset(i, anims)
    return found


def check_palette():
    """The palette in pix.py must equal the table in docs/ART-BIBLE.md."""
    text = BIBLE.read_text(encoding="utf-8")
    doc = {m.group(1): m.group(3).lower()
           for m in re.finditer(r"^\| ([0-9a-v]) \| (\w+) \| #([0-9a-fA-F]{6}) \|", text, re.M)}
    if doc != pix.PALETTE:
        sys.exit("palette in tools/forge_art/pix.py differs from docs/ART-BIBLE.md section 1")


# ------------------------------------------------------------ validating
def asset_errors(a, row):
    """Hard errors for one asset, plus notes (silhouette checks)."""
    errs, notes = list(PAINTED_PROBLEMS.get(a.id, [])), []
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
    cw, ch = (16, 16) if kind == "tileset" else (8, 8) if kind == "font" else (w, h)   # sheets of 16x16 or 8x8 cells
    per_area = kind == "tileset" and len(want) > 1 and set(want) == set(row["area"].split("+"))   # one sheet an area
    if kind == "tileset" and any(n != (w // 16) * (h // 16) for n in (want.values() if per_area else [sum(want.values())])):
        errs.append(f"{a.id}: {want} cells do not fill {w}x{h}")
    allowed = set(".#") if kind == "font" else set("." + pix.BASE) | (set(pix.SLOTS + pix.WORLD_ONLY) if is_tile else set())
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
            cell_budget = (KIT_BUDGET if (a.id in KIT_SETS and i >= furniture.FIRST_KIT_SLOT) or (a.id == "ov_map" and i not in MAP_GROUND_SLOTS)
                           else OBJECT_BUDGET if a.id in OBJECT_TILES or (kind == "tileset" and i in OBJECT_SLOTS) else TILE_BUDGET)
            if is_tile and len(chars) > cell_budget:
                errs.append(f"{a.id}/{anim}[{i}]: {len(chars)} colours, {'kit or object' if cell_budget == KIT_BUDGET else 'tile'} budget is {cell_budget}")
            if kind == "ui" and len(chars) > UI_BUDGET:      # every UI frame is its own part, so each one gets the budget
                errs.append(f"{a.id}/{anim}[{i}]: {len(chars)} colours, UI budget is {UI_BUDGET}")
            if kind in ("player", "npc", "enemy", "boss") and w >= 32:
                bare = sum(1 for y in range(h) for x in range(w)
                           if f[y][x] not in ".0" and any(
                               not (0 <= x + dx < w and 0 <= y + dy < h) or f[y + dy][x + dx] == "."
                               for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))))
                if bare:
                    notes.append(f"{a.id}/{anim}[{i}]: {bare} silhouette pixels without ink outline")
    if kind == "backdrop" and len(used_all) > BACKDROP_BUDGET:
        errs.append(f"{a.id}: {len(used_all)} colours, backdrop budget is {BACKDROP_BUDGET}")
    if kind == "font" and sum(want.values()) > (w // 8) * (h // 8):
        errs.append(f"{a.id}: {sum(want.values())} glyphs do not fit {w}x{h}")
    budget = TALL_BUDGETS.get(a.id, TALL_BUDGET) if (w, h) == (16, 24) else BUDGET.get(w)
    if not is_tile and kind not in ("backdrop", "ui", "font") and budget is not None and len(used_all) > budget:
        errs.append(f"{a.id}: {len(used_all)} colours, budget for {w}x{h} is {budget}")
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
            if c == "#":                                       # font glyphs are pure white
                px[x, y] = (255, 255, 255, 255)
            elif c != ".":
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
    if t == "enemy" and i.endswith("_battle"):      # a boss's battle sprite: spr_enemy_boss_<x>_<anim> (the stage row keeps spr_boss_)
        i = i[:-len("_battle")]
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
        areas = row["area"].split("+")
        cols = int(row["size"].split("x")[0]) // 16
        return [(OUT / GROUPS[t] / (f"ts_{a.id}.png" if len(areas) == 1 else f"ts_{a.id}_{ar}.png"),
                 render_sheet(area_sheet(a, ar), cols, ar)) for ar in areas]
    if t == "backdrop":
        (frames,) = a.anims.values()
        return [(OUT / GROUPS[t] / f"bg_{a.id}.png", render_frame(frames[0]))]
    if t == "font":
        (frames,) = a.anims.values()
        w, h = (int(v) for v in row["size"].split("x"))
        cells = (w // 8) * (h // 8)
        blank = ["." * 8] * 8
        return [(OUT / GROUPS[t] / f"font_{a.id}.png", render_sheet(frames + [blank] * (cells - len(frames)), w // 8))]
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
               "31-32 Kaffemaskin   33-34 news board   35-36 help board   37-40 boss link (D, G, K, O)   41-52 props   53-63 decor"]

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


STAGE_LEGEND = ["slots  0-15 ground (mask N1 E2 S4 W8)   16-18 one-way plate l m r   19 spike   20-21 checkpoint idle   22-23 checkpoint active",
                "24 exit shut   25 exit open   26-47 left blank: nothing reads the area hazards or the decor in a stage"]


def tileset_block(a, row, area, scale=3):
    """One baked tileset on its floor colour (a stage set on the stage's steel), 16 slots to a row, with the slot legend under it."""
    font = load_font()
    frames = area_sheet(a, area)
    stage = a.id.startswith("st_")
    legend = STAGE_LEGEND if stage else SLOT_LEGEND
    h = -(-len(frames) // 16) * 16   # a set of fewer than 16 cells (fridge Doom's walls) still gets its row
    floor = pix.PALETTE["2" if stage else pix.slot_map(area)["F"]]
    sheet = Image.new("RGBA", (256, h), "#" + floor)
    sheet.alpha_composite(render_sheet(frames, 16, area))
    sheet = sheet.resize((256 * scale, h * scale), Image.NEAREST)
    blk = Image.new("RGBA", (256 * scale, h * scale + 18 + 12 * len(legend)), "#" + pix.PALETTE["0"])
    d = ImageDraw.Draw(blk)
    name = f"ts_{a.id}.png" if len(row["area"].split("+")) == 1 else f"ts_{a.id}_{area}.png"
    text(d, (4, 2), f"{name}  {row['size']}  area {area}", font)
    blk.paste(sheet, (0, 18))
    for i, line in enumerate(legend):
        text(d, (4, 18 + h * scale + 12 * i), line, font, pix.PALETTE["3"])
    return blk


def room_from_tileset(frames, layout, area, sprites, lock_door=True, scale=2, objects=None, scatter=()):
    """A GDD room built from a baked tileset: border walls, doors, floor, the 2x2 blocks as props, Kaffemaskin, news
    board, a pickup base, and sprites on top. `objects` maps a glyph (S, ~, ...) to a frame, or to a function of (x, y)
    returning one, `scatter` lists (slot, x, y) of props and decor to drop on the floor."""
    import random
    rows = layout.split("\n")
    nr, nc = len(rows), len(rows[0])
    border = lambda x, y: x in (0, nc - 1) or y in (0, nr - 1)
    solid = lambda x, y: not (0 <= x < nc and 0 <= y < nr) or rows[y][x] in "DB" or (rows[y][x] == "#" and border(x, y))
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
            elif ch == "B":
                put(37, x, y)
            elif ch == "#" and (x, y) not in used and not all(
                    0 < x + dx < nc - 1 and 0 < y + dy < nr - 1 and rows[y + dy][x + dx] == "#" and (x + dx, y + dy) not in used
                    for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1))):   # a single interior wall piece: autotile by its neighbours
                put(sum(b for b, (dx, dy) in zip((1, 2, 4, 8), ((0, -1), (1, 0), (0, 1), (-1, 0)))
                        if solid(x + dx, y + dy) or rows[y + dy][x + dx] == "#"), x, y)
            elif ch == "#" and (x, y) not in used:
                base = 41 if blocks % 2 == 0 else 45
                blocks += 1
                for k, (dx, dy) in enumerate(((0, 0), (1, 0), (0, 1), (1, 1))):
                    used.add((x + dx, y + dy))
                    put(base + k, x + dx, y + dy)
            elif ch == "K":
                put(31, x, y)
            elif ch == "A" and not (objects and "A" in objects):
                put(33, x, y)
            elif ch == "I":
                put(29, x, y)
            elif objects and ch in objects:
                obj = objects[ch]
                img.alpha_composite(render_frame(obj(x, y) if callable(obj) else obj, area), (x * 16, y * 16))
    for slot, x, y in scatter:
        put(slot, x, y)
    for frame, (x, y) in sprites:
        img.alpha_composite(render_frame(frame), (x * 16, y * 16))
    return img.resize((img.width * scale, img.height * scale), Image.NEAREST)


def put_cell(img, frame, x, y):
    """A frame with its top left at (x, y), which may be above or left of the image: the enemy's 64x64 cell starts at
    y -3 in the battle screen (scripts/modes/battle.gd ENEMY_POS), its feet on row 60."""
    cell = render_frame(frame)
    img.alpha_composite(cell, (max(x, 0), max(y, 0)), (max(-x, 0), max(-y, 0)))


def backdrop_block(a, found, scale=2):
    """A backdrop with the mascot portrait, a foe, and the battle UI footprints (preview only)."""
    font = load_font()
    img = render_frame(a.anims["bg"][0]).convert("RGBA")
    if "swec_battle" in found:
        put_cell(img, found["swec_battle"].anims["idle"][0], 32, 37)
    if "fan_intal" in found:
        put_cell(img, found["fan_intal"].anims["idle"][0], 216, -3)
    img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    d = ImageDraw.Draw(img)
    for x0, y0, x1, y1 in UI_BOXES:
        d.rectangle((x0 * scale, y0 * scale, (x1 + 1) * scale - 1, (y1 + 1) * scale - 1), outline="#" + pix.PALETTE["a"])
    blk = Image.new("RGBA", (img.width, img.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), f"bg_{a.id}.png  320x180  with portraits and UI footprints (gold boxes, preview only)", font)
    blk.paste(img, (0, 18))
    return blk


def mascot_block(found, scale=4):
    """The 16x16 mascot in his suit jacket on every floor he stands on: all 15 overworld frames, then the 9 of the profile."""
    font = load_font()
    ov, side = found["swec_ov"].anims, found["swec_side"].anims
    sets = (ov["idle_d"] + ov["walk_d"] + ov["idle_u"] + ov["walk_u"] + ov["idle_r"] + ov["walk_r"],
            side["idle"] + side["run"] + side["jump"] + side["fall"] + side["stomp"] + side["hurt"])
    floors = (("1", "Startsidan, Fyndtrådar"), ("5", "Marknad, Stationära"), ("0", "Grafikkort, Kylning, Övriga"),
              ("2", "steel: stage wall, road"))
    cell = 16 * scale + 4
    label_w, head = 190, 18
    blk = Image.new("RGBA", (label_w + len(sets[0]) * cell + 4, head + len(floors) * len(sets) * cell + 4), "#" + pix.PALETTE["0"])
    d = ImageDraw.Draw(blk)
    text(d, (4, 2), "mascot in the suit jacket: swec_ov (idle_d, walk_d, idle_u, walk_u, idle_r, walk_r) and swec_side (idle, run, jump, fall, stomp, hurt)", font)
    y = head
    for fl, where in floors:
        for name, frames in zip(("ov", "side"), sets):
            text(d, (4, y + 4), f"{name} on {where}", font, pix.PALETTE["3"])
            for i, f in enumerate(frames):
                t = Image.new("RGBA", (16, 16), "#" + pix.PALETTE[fl])
                t.alpha_composite(render_frame(f))
                blk.paste(t.resize((16 * scale, 16 * scale), Image.NEAREST), (label_w + i * cell, y))
            y += cell
    return blk


def ride_block(found, scale=4):
    """The Swec on the Turbostolen (V8) beside his own walk frames, on the floors he rides over: the idle and the first roll frame of each
    side, and the second roll frame, which turns the casters and runs the strip."""
    ov, ride = found["swec_ov"].anims, found["swec_ride"].anims
    sets = (("on foot", [ov["idle_d"][0], ov["idle_u"][0], ov["idle_r"][0]]),
            ("rolling", [ride["idle_d"][0], ride["roll_d"][1], ride["idle_u"][0], ride["roll_u"][1], ride["idle_r"][0], ride["roll_r"][1]]))
    floors = (("2", "road, steel"), ("1", "Startsidan, Fyndtrådar"), ("5", "Marknad, Stationära"), ("0", "Grafikkort, Kylning, Övriga"))
    font = load_font()
    cell_w, cell_h = 16 * scale + 4, 24 * scale + 4
    label_w, head = 190, 18
    blk = Image.new("RGBA", (label_w + 6 * cell_w + 4, head + len(floors) * len(sets) * cell_h + 4), "#" + pix.PALETTE["0"])
    d = ImageDraw.Draw(blk)
    text(d, (4, 2), "the Swec on the Turbostolen: swec_ride (idle_d, roll_d 2, idle_u, roll_u 2, idle_r, roll_r 2) against his walk frames", font)
    y = head
    for fl, where in floors:
        for name, frames in sets:
            text(d, (4, y + 4), f"{name} on {where}", font, pix.PALETTE["3"])
            for i, f in enumerate(frames):
                t = Image.new("RGBA", (16, 24), "#" + pix.PALETTE[fl])
                t.alpha_composite(render_frame(f))
                blk.paste(t.resize((16 * scale, 24 * scale), Image.NEAREST), (label_w + i * cell_w, y))
            y += cell_h
    return blk


def glyph_masks(found):
    """{char: 8x8 alpha mask} of the font, in the sheet's glyph order."""
    from forge_art import font
    return {ch: render_frame(f).split()[3] for ch, f in zip(font.ORDER, found["main"].anims["glyphs"])}


def draw_text(img, xy, s, rgb, masks, shadow="#" + pix.PALETTE["0"]):
    """The way the game sets text: advance 8, a 1 px ink shadow below (theme_main.tres)."""
    x, y = xy
    for ch in s:
        m = masks.get(ch, masks["?"])
        if shadow:
            img.paste(Image.new("RGBA", (8, 8), shadow), (x, y + 1), m)
        img.paste(Image.new("RGBA", (8, 8), rgb), (x, y), m)
        x += 8


def nine_slice(frame, w, h, edge=8):
    """Stretch a nine-slice part to w x h: corners kept, edges and middle tiled from the middle 8 px."""
    sw, sh = len(frame[0]), len(frame)
    def src(v, size, total):
        if v < edge:
            return v
        if v >= total - edge:
            return size - (total - v)
        return edge + (v - edge) % (size - 2 * edge)
    return ["".join(frame[src(y, sh, h)][src(x, sw, w)] for x in range(w)) for y in range(h)]


SAMPLE_LINES = ("ABCDEFGHIJKLMNOPQRSTUVWXYZ", "abcdefghijklmnopqrstuvwxyz", "0123456789 .,:;!?'\"()[]{}<>",
                "=+-*/\\%&#@$^_`|~ \u00e5\u00e4\u00f6\u00c5\u00c4\u00d6\u00e9\u00c9 \u2191\u2193\u2190\u2192 \u2026\u00bb\u00ab\u2013\u00d7")
PROSE = ("Hej och v\u00e4lkommen till Sajten, swec-gubben!", "Gillar du att \u00f6verklocka? Fr\u00e5ga \u00c5sa i tr\u00e5den.",
         "Fynd: 4,2 GHz f\u00f6r 199 kr \u2192 Utm\u00e4rkt.")


def font_block(a, found, scale=5):
    """The 128x64 sheet at 5x on dusk, then sample lines at 3x, 2x and 1x on dusk."""
    font = load_font()
    masks = glyph_masks(found)
    sheet = Image.new("RGBA", (128, 64), "#" + pix.PALETTE["1"])
    sheet.alpha_composite(render_sheet(a.anims["glyphs"] + [["." * 8] * 8] * 16, 16))
    sheet = sheet.resize((128 * scale, 64 * scale), Image.NEAREST)
    d = ImageDraw.Draw(sheet)
    for i in range(1, 16):
        d.line((i * 8 * scale, 0, i * 8 * scale, 64 * scale), fill="#" + pix.PALETTE["2"])
    for i in range(1, 8):
        d.line((0, i * 8 * scale, 128 * scale, i * 8 * scale), fill="#" + pix.PALETTE["2"])
    W = max(128 * scale, 46 * 8 * 2 + 8)
    blk = Image.new("RGBA", (W, 18 + 64 * scale + 8 + len(SAMPLE_LINES) * 34 + len(PROSE) * 20 + 40), "#" + pix.PALETTE["1"])
    text(ImageDraw.Draw(blk), (4, 2), "font_main.png  128x64  112 glyphs, 8x8 cells (white on transparent), shown below paper on dusk with the game's 1 px ink shadow", font)
    blk.paste(sheet, (0, 18))
    paper = "#" + pix.PALETTE["4"]
    y = 18 + 64 * scale + 8
    for line in SAMPLE_LINES:
        big = Image.new("RGBA", (len(line) * 8 + 2, 10), (0, 0, 0, 0))
        draw_text(big, (0, 0), line, paper, masks)
        blk.alpha_composite(big.resize((big.width * 3, big.height * 3), Image.NEAREST), (4, y))
        y += 34
    for line in PROSE:
        big = Image.new("RGBA", (len(line) * 8 + 2, 10), (0, 0, 0, 0))
        draw_text(big, (0, 0), line, paper, masks)
        blk.alpha_composite(big.resize((big.width * 2, big.height * 2), Image.NEAREST), (4, y))
        y += 22
    for line in PROSE:                                       # and at 1x, the size the game uses
        draw_text(blk, (4, y), line, paper, masks)
        y += 10
    return blk


def dialogue_mock(found, scale=3):
    """The dialogue box, speaker tab, arrow, choices and cursor assembled at 1x from the new parts on a
    Startsidan floor, with the font. Layout from Art Bible section 7 (preview only)."""
    font = load_font()
    masks = glyph_masks(found)
    img = Image.new("RGBA", (320, 180), "#" + pix.PALETTE["1"])
    def put(frame, x, y):
        img.alpha_composite(render_frame(frame), (x, y))
    for key, pos in (("swec_ov", (120, 96)), ("stammisen", (150, 96))):
        if key in found:
            put(found[key].anims["idle_d" if key == "swec_ov" else "idle"][0], *pos)
    put(nine_slice(found["dialogue_box"].anims["nine"][0], 304, 48), 8, 130)
    put(nine_slice(found["nameplate"].anims["tab"][0], 96, 16), 8, 130 - 13)       # TAB_OVERLAP 3
    put(nine_slice(found["dialogue_box"].anims["nine"][0], 80, 40), 232, 80)
    paper = "#" + pix.PALETTE["4"]
    draw_text(img, (16, 120), "Stammisen", paper, masks)
    for i, ln in enumerate(("Hej, swec-gubben! V\u00e4lkommen hit.",
                            "H\u00e4r b\u00f6rjar allt. Tr\u00e5den \u00e4r klistrad,",
                            "s\u00e5 du kan inte g\u00e5 vilse. \u00c5k \u00f6sterut.")):
        assert len(ln) <= 36, "the dialogue box fits 36 columns"
        draw_text(img, (16, 138 + 10 * i), ln, paper, masks)
    put(found["dialogue_arrow"].anims["blink"][0], 296, 166)
    for i, ln in enumerate(("Saklig", "Syrlig", "Sn\u00e4ll")):
        draw_text(img, (248, 88 + 10 * i), ln, paper, masks)
    put(found["cursor"].anims["idle"][0], 238, 88)
    img = img.resize((320 * scale, 180 * scale), Image.NEAREST)
    blk = Image.new("RGBA", (img.width, img.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), "dialogue box, tab (TAB_OVERLAP 3), arrow, choices and cursor assembled from the run 3 parts, 1x scaled 3x", font)
    blk.paste(img, (0, 18))
    return blk


def hp_bar(img, found, x, y, frac, cells=6):
    """HP[===] from the run 4 parts: the left bracket piece at x (its steel column is its last), `cells` 8 px
    cells (a fill clipped to any width, then the empty tray), the right bracket piece. The frame is 2 + 8 * cells
    wide, the 50 px of the code-drawn HUD bar for six cells."""
    parts = found["hp_bar"].anims
    cell = lambda k: render_frame(parts[k][0])
    img.alpha_composite(cell("cap_l"), (x, y))
    inner = cells * 8
    fill = round(inner * frac) if frac > 0 else 0
    kind = "fill_hi" if frac > 0.5 else "fill_mid" if frac > 0.25 else "fill_lo"
    for px in range(inner):
        src = cell(kind if px < fill else "empty")
        img.alpha_composite(src.crop((px % 8, 0, px % 8 + 1, 8)), (x + 8 + px, y))
    img.alpha_composite(cell("cap_r"), (x + 8 + inner, y))
    return 2 + inner


def hud_mock(found, scale=4):
    """The overworld HUD band (Art Bible section 7) assembled from the run 4 pieces at 1x: three HP states, then
    the same band at the bottom of a room (panel flipped, content one row lower). Dusk floor, the font; layout
    from hud.gd (preview only)."""
    font = load_font()
    masks = glyph_masks(found)
    paper, gold = "#" + pix.PALETTE["4"], "#" + pix.PALETTE["a"]
    panel = found["hud_panel"].anims
    def band(frac, hp, flip=False):
        back = Image.new("RGBA", (160, 16), (0, 0, 0, 0))
        for i, part in enumerate(["cap_l"] + ["mid"] * 18 + ["cap_r"]):
            back.alpha_composite(render_frame(panel[part][0]), (i * 8, 0))
        front = Image.new("RGBA", (160, 16), (0, 0, 0, 0))
        draw_text(front, (2, 0), "HP", paper, masks)
        hp_bar(front, found, 13, 0, frac)
        draw_text(front, (13 + 8 + 48 + 8 + 4, 0), hp, paper, masks)
        front.alpha_composite(render_frame(found["hud_like"].anims["icon"][0]), (2, 8))
        draw_text(front, (12, 8), "128", gold, masks)
        draw_text(front, (48, 8), "540 po\u00e4ng", paper, masks)
        if flip:
            back = back.transpose(Image.FLIP_TOP_BOTTOM)
            moved = Image.new("RGBA", (160, 16), (0, 0, 0, 0))
            moved.alpha_composite(front, (0, 1))
            front = moved
        back.alpha_composite(front)
        return back
    shown = [band(1.0, "30/30"), band(0.4, "12/30"), band(0.1, "3/30"), band(1.0, "30/30", flip=True)]
    img = Image.new("RGBA", (160, len(shown) * 22 + 2), "#" + pix.PALETTE["1"])
    for i, b in enumerate(shown):
        img.alpha_composite(b, (0, 2 + i * 22))
    img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    blk = Image.new("RGBA", (img.width, img.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), "HUD band from hud_panel, hp_bar, hud_like: HP full, 40%, 10%, and a bottom band (panel flipped), 1x scaled 4x", font)
    blk.paste(img, (0, 18))
    return blk


def battle_mock(found, scale=3):
    """The battle screen assembled at 1x from the run 4 parts on the forum backdrop: enemy plate, portrait with
    the intent marker, player plate with HP and FOCUS pips, message box, menu with the run 3 cursor, and the fx
    strips. Footprints from Art Bible section 7; the five menu labels are the ones in locale/sections/battle.csv
    (preview only)."""
    font = load_font()
    masks = glyph_masks(found)
    paper = "#" + pix.PALETTE["4"]
    img = render_frame(found["battle_forum"].anims["bg"][0]).convert("RGBA")
    def put(frame, x, y):
        img.alpha_composite(render_frame(frame), (x, y))
    def box(kind, x, y, w, h):
        put(nine_slice(found[kind].anims["nine"][0], w, h), x, y)
    put_cell(img, found["fan_intal"].anims["idle"][0], 216, -3)
    put(found["intent_marker"].anims["idle"][0], 258, 0)
    put_cell(img, found["swec_battle"].anims["idle"][0], 32, 37)
    box("battle_plate", 8, 8, 144, 32)
    draw_text(img, (16, 12), "Intal-fanboy", paper, masks)
    draw_text(img, (16, 22), "HP", paper, masks)
    hp_bar(img, found, 27, 22, 0.8, cells=8)
    box("battle_plate", 168, 64, 144, 40)
    draw_text(img, (176, 70), "Swec-gubben", paper, masks)
    draw_text(img, (176, 80), "HP", paper, masks)
    hp_bar(img, found, 187, 80, 0.35)
    draw_text(img, (176 + 18 + 50 + 6, 80), "11/30", paper, masks)
    draw_text(img, (176, 90), "Fokus", paper, masks)
    for i in range(5):
        put(found["focus_pips"].anims["full" if i < 3 else "empty"][0], 220 + 9 * i, 90)
    box("dialogue_box", 8, 112, 160, 64)
    for i, ln in enumerate(("Intal-fanboy vill", "diskutera!", "", "Vad svarar du?")):
        draw_text(img, (16, 121 + 10 * i), ln, paper, masks)
    box("battle_menu", 168, 112, 144, 64)
    for i, ln in enumerate(("Argumentera", "H\u00e5ll god ton", "K\u00e4llh\u00e4nvisning", "Prylar", "L\u00e4mna tr\u00e5den")):
        draw_text(img, (186, 121 + 10 * i), ln, paper, masks)
    put(found["cursor"].anims["idle"][0], 176, 121)
    put(found["hit_spark"].anims["burst"][2], 240, 20)
    put(found["like_plus"].anims["pop"][1], 56, 40)
    img = img.resize((320 * scale, 180 * scale), Image.NEAREST)
    blk = Image.new("RGBA", (img.width, img.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), "battle screen: battle_plate and battle_menu nine-slices, hp_bar, focus_pips, intent_marker, hit_spark, like_plus on the forum backdrop (1x scaled 3x)", font)
    blk.paste(img, (0, 18))
    return blk


def fx_mock(found, scale=3):
    """The run 5 effects in context at 1x, scaled 3x: the door ripple on a link door in the wall row, the rank-up
    ring and the cheat flash around the mascot on three area floors, and the Missar malet popup over a foe on the
    battle backdrop (preview only)."""
    font = load_font()
    floor, wall, door = found["ov_floor"].anims["v"], found["ov_wall"].anims["auto"], found["ov_door_link"].anims["n"][0]
    mascot = found["swec_ov"].anims["idle_d"][0]
    def fxf(name, anim, i):
        return found[name].anims[anim][i]
    def room(area, ripple, extra):
        img = Image.new("RGBA", (96, 64), (0, 0, 0, 255))
        for y in range(4):
            for x in range(6):
                img.alpha_composite(render_frame(floor[(x * 3 + y * 5) % len(floor)], area), (x * 16, y * 16))
        for x in range(6):
            img.alpha_composite(render_frame(door if x == 3 else wall[2 if x == 0 else 8 if x == 5 else 10], area), (x * 16, 0))
        img.alpha_composite(render_frame(mascot), (40, 32))
        if ripple is not None:
            img.alpha_composite(render_frame(fxf("door", "ripple", ripple)), (48, 0))
        for name, anim, i in extra:
            img.alpha_composite(render_frame(fxf(name, anim, i)), (32, 24))
        return img
    bd = render_frame(found["battle_forum"].anims["bg"][0]).convert("RGBA")
    bd.alpha_composite(render_frame(found["fan_intal"].anims["idle"][0]), (224, 8))
    bd.alpha_composite(render_frame(fxf("miss_popup", "miss", 3)), (190, 20))
    bd.alpha_composite(render_frame(found["missar_malet"].anims["icon"][0]), (240, 40))
    panels = [("door ripple 3 + rank-up peak, Startsidan", room("S", 2, [("rankup", "burst", 2)])),
              ("door ripple 2 + rank-up 4, Marknad", room("M", 1, [("rankup", "burst", 4)])),
              ("door ripple 4 + rank-up 2, Grafikkort", room("G", 3, [("rankup", "burst", 1)])),
              ("cheat flash 3, Startsidan", room("S", None, [("cheat_flash", "burst", 2)])),
              ("cheat flash 2, Grafikkort", room("G", None, [("cheat_flash", "burst", 1)])),
              ("miss popup 4 + Missar malet icon, battle", bd.crop((176, 0, 320, 96)))]
    cell_w = max(p.width for _, p in panels) * scale + 8
    cell_h = max(p.height for _, p in panels) * scale + 18
    blk = Image.new("RGBA", (cell_w * 3, cell_h * 2 + 18), "#" + pix.PALETTE["0"])
    d = ImageDraw.Draw(blk)
    text(d, (4, 2), "run 5 effects in context at 1x, scaled 3x: door ripple, rank-up ring, cheat flash, Missar malet popup", font)
    for i, (label, pic) in enumerate(panels):
        x, y = (i % 3) * cell_w, 18 + (i // 3) * cell_h
        text(d, (x + 4, y + 2), label, font, pix.PALETTE["3"])
        blk.paste(pic.resize((pic.width * scale, pic.height * scale), Image.NEAREST), (x + 4, y + 18))
    return blk


def stage_mock(found, scale=4):
    """The run 6 stage sprites in context at 1x, scaled 4x: the mascot's side frames and the five stage enemies on the
    stage's steel wall and dusk ground, drawn like `StageArt.draw_backdrop` and `draw_ground` (preview only). The stage
    flips every enemy to face the player, so the enemies are mirrored here too."""
    from PIL import ImageOps
    font = load_font()
    W, H, floor = 232, 96, 80
    img = Image.new("RGBA", (W, H), "#" + pix.PALETTE["2"])
    d = ImageDraw.Draw(img)
    dusk, ink, mist, steel = (hexrgb(k) for k in "1032")
    for x in range(0, W, 64):
        d.rectangle((x, 0, x, H), fill=dusk)
        d.rectangle((x + 32, 40, x + 32, 76), fill=dusk)
    d.rectangle((0, 28, W, 31), fill=hexrgb("e"))
    d.rectangle((0, 32, W, 32), fill=dusk)
    d.rectangle((0, floor, W, H), fill=dusk)                                    # ground, lit on top
    d.rectangle((0, floor, W, floor), fill=ink)
    d.rectangle((0, floor + 1, W, floor + 2), fill=mist)
    d.rectangle((0, floor + 3, W, floor + 3), fill=steel)
    d.rectangle((0, H - 2, W, H), fill=ink)
    d.rectangle((120, 56, 135, 61), fill=ink)                                   # a one-way plate
    d.rectangle((120, 57, 135, 59), fill=mist)
    def put(frame, x, y, flip=False):
        pic = render_frame(frame)
        img.alpha_composite(ImageOps.mirror(pic) if flip else pic, (x, y))
    side = found["swec_side"].anims
    for frame, x, y in ((side["idle"][0], 6, floor - 16), (side["run"][0], 24, floor - 16), (side["run"][1], 42, floor - 16),
                        (side["jump"][0], 62, 46), (side["fall"][0], 80, 40), (side["stomp"][0], 98, 52), (side["hurt"][0], 118, floor - 16)):
        put(frame, x, y)
    put(found["troll_bait_st"].anims["walk"][0], 98, floor - 16, True)
    put(found["troll_pedant_st"].anims["act"][0], 136, floor - 16, True)
    d.rectangle((148, 66, 157, 69), fill=ink)                                   # the thrown ruler
    d.rectangle((149, 67, 156, 68), fill=hexrgb("a"))
    put(found["troll_whiner_st"].anims["walk"][1], 164, floor - 16, True)
    put(found["bot_scalper_st"].anims["act"][0], 184, floor - 16, True)
    put(found["bot_scalper_st"].anims["walk"][0], 202, floor - 16, True)
    put(found["bot_spam_st"].anims["walk"][0], 176, 36, True)
    put(found["bot_spam_st"].anims["walk"][2], 204, 48, True)
    img = img.resize((W * scale, H * scale), Image.NEAREST)
    blk = Image.new("RGBA", (img.width, img.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), "run 6 stage actors in context at 1x, scaled 4x: swec_side frames, Betestrollet, Pedanten, Gnallspiken, Skalpbotten (tell and walk), Spambotten", font)
    blk.paste(img, (0, 18))
    return blk


STAGE_ACCENTS = {"st_beige": "6", "st_gpu": "9", "st_psu": "a", "st_troll": "f"}


def stage_level_block(found, tsid, area, boss_id, scale=3):
    """A 20x11 tile window of a stage drawn the way StageArt draws it (steel wall with dusk ribs and the accent band, ground
    by mask, a pit, a raised block, a one-way plate, a spike strip, a checkpoint, the exit, the mascot and the boss), cut
    from the baked tileset by slot. Preview only; the tile placement is not a GDD layout."""
    font = load_font()
    (frames,) = found[tsid].anims.values()
    cols, rows, floor = 20, 11, 9
    img = Image.new("RGBA", (cols * 16, rows * 16), "#" + pix.PALETTE["2"])
    d = ImageDraw.Draw(img)
    dusk = hexrgb("1")
    for x in range(0, cols * 16, 64):
        d.rectangle((x, 0, x, rows * 16), fill=dusk)
        d.rectangle((x + 32, 40, x + 32, 88), fill=dusk)
    d.rectangle((0, 28, cols * 16, 31), fill=hexrgb(STAGE_ACCENTS[tsid]))
    d.rectangle((0, 32, cols * 16, 32), fill=dusk)
    solid = {(x, y) for x in range(cols) for y in range(floor, rows)} - {(x, y) for x in (6, 7, 8) for y in range(floor, rows)}
    solid |= {(12, 8), (13, 8), (13, 7)}
    def mask(x, y):
        m = 0
        for bit, (dx, dy) in zip(MASK_BITS, ((0, -1), (1, 0), (0, 1), (-1, 0))):
            nx, ny = x + dx, y + dy
            if (nx, ny) in solid or nx < 0 or nx >= cols or ny >= rows:
                m |= bit
        return m
    def put(slot, x, y):
        img.alpha_composite(render_frame(frames[slot], area), (x * 16, y * 16))
    for x, y in sorted(solid):
        put(mask(x, y), x, y)
    for i, x in enumerate((2, 3, 4)):                                            # a one-way plate, left end, middle, right end
        put(16 + i, x, 6)
    for x in (10, 11):
        put(19, x, floor - 1)                                                    # spikes
    put(22, 1, floor - 1)                                                        # a checkpoint that is on
    put(20, 5, floor - 1)                                                         # one that is not (idle)
    put(24, 17, floor - 1)                                                       # the exit, shut
    put(25, 18, floor - 1)                                                       # and open
    side = found["swec_side"].anims
    img.alpha_composite(render_frame(side["idle"][0]), (3 * 16 + 1, floor * 16 - 16))
    if boss_id in found:
        boss = found[boss_id].anims["idle"][0]
        img.alpha_composite(render_frame(boss), (15 * 16 + 8 - len(boss[0]) // 2, floor * 16 - len(boss)))
    img = img.resize((cols * 16 * scale, rows * 16 * scale), Image.NEAREST)
    blk = Image.new("RGBA", (img.width, img.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), f"{tsid} in a stage window: ground by mask, pit, block, one-way plate, spikes, checkpoint on and idle, exit shut and open, mascot, boss (idle)", font)
    blk.paste(img, (0, 18))
    return blk


def stage_things_block(found, scale=3):
    """The things of the boss stages from run 9 in a 20x9 tile window at 1x, scaled up, on the steel wall and the ground the way
    the stage draws them: the steam jet shut, warning and blowing with a code plume like `StageArt.draw_steam`, a moving
    platform of l, m, r, the lane burning, sparking and quiet, the floppy's four turns, the spam wall in two phases, the
    capacitor on a plate (shaking, then popped), the Undvik coin next to the Likes coin, the ruler, a flame, the heat
    shimmer and the stage HUD's lives. Preview only."""
    font = load_font()
    cols, rows, floor = 20, 9, 7
    img = Image.new("RGBA", (cols * 16, rows * 16), "#" + pix.PALETTE["2"])
    d = ImageDraw.Draw(img)
    dusk, mist, paper = hexrgb("1"), hexrgb("3"), hexrgb("4")
    for x in range(0, cols * 16, 64):
        d.rectangle((x, 0, x, rows * 16), fill=dusk)
        d.rectangle((x + 32, 40, x + 32, 88), fill=dusk)
    d.rectangle((0, 28, cols * 16, 31), fill=hexrgb("9"))
    d.rectangle((0, 32, cols * 16, 32), fill=dusk)
    def put(frame, x, y):
        img.alpha_composite(render_frame(frame), (round(x * 16), round(y * 16)))
    ground = found["st_ground"].anims["auto"]
    jets = {1: found["st_steam_jet"].anims["off"][0], 3: found["st_steam_jet"].anims["warn"][1], 5: found["st_steam_jet"].anims["on"][1]}
    for x in range(cols):
        put(jets.get(x, ground[14]), x, floor)
        put(ground[15], x, floor + 1)
    for k in range(12):                                                          # the plume over the blowing jet: 4 px segments
        width = 8 + (k % 3) * 2
        y = floor * 16 - 4 * (k + 1)
        d.rectangle((5 * 16 + 8 - width // 2, y, 5 * 16 + 8 + width // 2 - 1, y + 3), fill=paper if k % 2 == 0 else mist)
    plat = found["st_moving_platform"].anims
    for x, part in ((1, "l"), (2, "m"), (3, "r")):
        put(plat[part][0], x, 3)
    lane = found["st_lane"].anims
    for x, frame in ((7, lane["burn"][0]), (8, lane["burn"][1]), (9, lane["burn"][0]), (10, lane["spark"][0]), (11, lane["spark"][1]),
                     (12, lane["idle"][0]), (13, lane["idle"][0])):
        put(frame, x, floor - 1)
    for i, frame in enumerate(found["st_floppy"].anims["roll"]):
        put(frame, 2 * i, floor - 1)
    one = found["st_oneway"].anims
    for x, part in ((12, "l"), (13, "m"), (14, "r")):
        put(one[part][0], x, 4)
    put(found["st_capacitor"].anims["idle"][0], 12, 3)
    put(found["st_capacitor"].anims["idle"][1], 13, 3)
    put(found["st_capacitor"].anims["popped"][0], 14, 3)
    for i in range(4):
        put(found["st_undvik_coin"].anims["spin"][i], 7 + i, 2)
        put(found["likes_coin"].anims["spin"][i], 12 + i, 1)
    for i in range(2):
        put(found["st_ruler"].anims["fly"][i], 1 + i, 1)
    put(found["fire"].anims["flame"][0], 19, floor - 1)
    for x in (15, 16, 17):
        put(found["heat_shimmer"].anims["wave"][0], x, 4)
    wall = found["st_spam_wall"].anims["scroll"]
    put(wall[0], 17, floor - 2)
    put(wall[1], 17, floor - 1)
    put(wall[2], 18, floor - 2)
    put(wall[3], 18, floor - 1)
    d.rectangle((0, 0, cols * 16, 15), fill=hexrgb("0"))                         # the stage HUD band with the lives
    for i in range(4):
        img.alpha_composite(render_frame(found["life"].anims["full" if i < 3 else "empty"][0]), (128 + i * 8, 0))
    img = img.resize((cols * 16 * scale, rows * 16 * scale), Image.NEAREST)
    blk = Image.new("RGBA", (img.width, img.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), "run 9 stage things at 1x, scaled up: steam jet off, warn, on, platform, lane, floppy, spam wall, capacitor, Undvik coin over the Likes coin, ruler, fire, shimmer, lives", font)
    blk.paste(img, (0, 18))
    return blk


def stage_hud_block(found, scale=3):
    """The two places the run-10 HUD parts sit in a boss stage, at 1x and scaled up: the ink band with the lives and the
    boss's pips (6 left of 6, 3 left, 1 left) and the dark ground strip in the bottom right corner with GrillForce's heat
    gauge (a cap and four cells, the fill clipped over them) cool, hot, full and throttled, as `StageHud` draws it. Preview only."""
    font = load_font()
    img = Image.new("RGBA", (320, 16 + 8 + 16), "#" + pix.PALETTE["0"])
    d = ImageDraw.Draw(img)
    d.rectangle((0, 16, 319, 23), fill=hexrgb("1"))
    def part(name, anim):
        return render_frame(found[name].anims[anim][0])
    for i in range(4):
        img.alpha_composite(part("life", "full" if i < 3 else "empty"), (128 + i * 8, 0))
    for x0, left in ((0, 6), (64, 3), (128, 1)):
        for i in range(6):
            img.alpha_composite(part("boss_pips", "full" if i < left else "empty"), (x0 + i * 8, 8))
    for i, (amount, kind) in enumerate(((0.3, "cool"), (0.6, "hot"), (1.0, "hot"), (0.45, "throttle"))):
        x0, y0 = 4 + i * 78, 24
        img.alpha_composite(part("heat_meter", "cap"), (x0, y0))
        for k in range(4):
            img.alpha_composite(part("heat_meter", "empty"), (x0 + 8 + k * 8, y0))
        width, x = round(32 * amount), 0
        while x < width:
            cell = part("heat_meter", kind).crop((0, 0, min(8, width - x), 8))
            img.alpha_composite(cell, (x0 + 8 + x, y0))
            x += 8
    img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    blk = Image.new("RGBA", (img.width, img.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), "run 10 stage HUD parts: lives, boss pips (full, hollow), heat gauge cool, hot, full, throttled", font)
    blk.paste(img, (0, 18))
    return blk


def map_block(found, font):
    """The whole world map drawn from the map tileset with the layout in data/ (a preview, not a design)."""
    from forge_art import map_preview
    (frames,) = found["ov_map"].anims.values()
    sprites = [(found["swec_ov"].anims["idle_d"][0], (44, 58)), (found["swec_ov"].anims["walk_r"][0], (60, 56))]
    pic = map_preview.render(frames, lambda f: render_frame(f, "S"), ROOT, sprites)
    blk = Image.new("RGBA", (pic.width, pic.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), "MAP from data/rooms/MAP.txt, houses.csv, props.csv, doors.csv and objects.csv at 1x: hedge, roads, 28 houses in three sizes, two halls, boarded doors, open lots, the tangle fields, barriers, stub gates, door signs", font)
    blk.paste(pic, (0, 18))
    return blk


def fynd_room_block(found, font):
    """F1, the safe thread of the Fyndtrådar, from the hub tileset baked for the F area: the Dagens fynd board where the
    layout's A is, the five deal posts a row in from the north wall (x 4, 7, 10, 13, 16 as in data/objects.csv) each with its
    clerk behind it (data/clerks.csv; the game shows them from the waist up), and the Kaffemaskin."""
    layout = (ROOT / "data" / "rooms" / "F1.txt").read_text(encoding="utf-8").strip("\n")
    frames = area_sheet(found["ov_hub"], "F")
    posts = {4: "unet", 7: "webhallon", 10: "eljatten", 13: "inkomplett", 16: "netoffnet"}
    objects = {"A": found["ov_board_fynd"].anims["idle"][0],
               "S": lambda x, y: found["ov_shop_deal_" + posts[x]].anims["idle"][0]}
    sprites = [(found[who].anims["idle"][0], (x, 1)) for x, who in posts.items()]
    sprites.append((found["swec_ov"].anims["idle_d"][0], (9, 7)))
    pic = room_from_tileset(frames, layout, "F", sprites, lock_door=False, objects=objects)
    blk = Image.new("RGBA", (pic.width, pic.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), "F1 from the hub tileset (F): the Dagens fynd board, the five deal posts with their clerks, the Kaffemaskin, the mascot", font)
    blk.paste(pic, (0, 18))
    return blk


def items_block(found, items, font, scale=5):
    """The item icons of a run as pickups: on the dusk floor of Startsidan, the brown floor of Marknad and the ink floor of
    Grafikkort, over the pickup shadow, 2 px up like the game draws them (preview only)."""
    floors = (("S", "Startsidan"), ("M", "Marknad"), ("G", "Grafikkort"))
    cell, per_row = 16 * scale, 8
    rows = -(-len(items) // per_row)
    head, label = 18, 12
    blk = Image.new("RGBA", (per_row * (cell + 4) * len(floors) // 2 + 4, 18 + rows * len(floors) * (cell + label)), "#" + pix.PALETTE["0"])
    # one strip per floor, the items side by side
    blk = Image.new("RGBA", (per_row * (cell + 4) + 4, head + rows * len(floors) * (cell + label + 4)), "#" + pix.PALETTE["0"])
    d = ImageDraw.Draw(blk)
    text(d, (4, 2), "item icons as pickups (5x): the room floors of Startsidan, Marknad and Grafikkort, over the pickup shadow", font)
    y = head
    for r in range(rows):
        for area, name in floors:
            for k, a in enumerate(items[r * per_row:(r + 1) * per_row]):
                x = 4 + k * (cell + 4)
                tile = render_frame(found["ov_floor"].anims["v"][0], area).convert("RGBA")
                tile.alpha_composite(render_frame(found["ov_pickup_base"].anims["bob"][0], area))
                icon = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
                icon.alpha_composite(render_frame(a.anims["icon"][0]), (0, -2))
                tile.alpha_composite(icon)
                blk.paste(tile.resize((cell, cell), Image.NEAREST), (x, y + label))
                if area == "S":
                    text(d, (x, y), a.id, font, pix.PALETTE["3"])
            y += cell + label + 4
    return blk


def market_mock(found, scale=3):
    """The run 12 UI parts in the market screen at 1x, scaled 3x: the Marknad panel for the list and the card, an item icon and
    the seller's stars on the card, the three button states, and a battle plate with the five status icons beside it
    (preview only; the game draws the card and the plate itself; it shows the buttons as the answers of the Marknad's questions and the status icons on the battle plates)."""
    font = load_font()
    masks = glyph_masks(found)
    paper, mist, steel = ("#" + pix.PALETTE[k] for k in "432")
    img = Image.new("RGBA", (320, 180), "#" + pix.PALETTE["0"])
    def put(frame, x, y):
        img.alpha_composite(render_frame(frame), (x, y))
    def box(kind, x, y, w, h):
        put(nine_slice(found[kind].anims["nine"][0], w, h), x, y)
    box("market_panel", 4, 14, 312, 50)
    draw_text(img, (8, 2), "Marknad", paper, masks)
    for i, (label, price) in enumerate((("LAN-pizza, o\u00f6ppnad", "27"), ("Kylpasta, tom tub", "6"), ("Monsterkortet", "55"))):
        draw_text(img, (22 if i == 0 else 22, 22 + 10 * i), label, paper if i == 0 else mist, masks)
        draw_text(img, (284, 22 + 10 * i), price, paper if i == 0 else mist, masks)
    put(found["cursor"].anims["idle"][0], 12, 22)
    box("market_panel", 4, 66, 312, 64)
    put(found["con_pizza"].anims["icon"][0], 12, 70)
    draw_text(img, (32, 74), "LAN-pizza, o\u00f6ppnad", paper, masks)
    draw_text(img, (12, 90), "S\u00e4ljare: Fl\u00e4ktfia", paper, masks)
    draw_text(img, (12, 100), "St\u00e4rnor:", paper, masks)
    for i in range(5):
        put(found["stars"].anims["full" if i < 3 else "empty"][0], 84 + 9 * i, 100)
    draw_text(img, (12, 110), "34 aff\u00e4rer", paper, masks)
    def button(state, label, x, y, w, color):
        frame = found["button"].anims[state][0]
        cols = [x_ if x_ < 8 else 24 - (w - x_) if x_ >= w - 8 else 8 + (x_ - 8) % 8 for x_ in range(w)]
        put(["".join(r[c] for c in cols) for r in frame], x, y)
        draw_text(img, (x + (w - 8 * len(label)) // 2, y + 4 + (1 if state == "down" else 0)), label, color, masks)
    button("up", "K\u00f6p", 4, 134, 56, paper)
    button("down", "Pruta", 64, 134, 56, paper)
    button("up", "Tillbaka", 124, 134, 72, paper)
    button("disabled", "K\u00f6p", 200, 134, 56, steel)
    box("battle_plate", 168, 150, 148, 28)
    draw_text(img, (176, 154), "Swec-gubben", paper, masks)
    for i, k in enumerate(("tilt", "lagg", "overclocked", "reflect", "blocked")):
        put(found["status_icons"].anims[k][0], 176 + 10 * i, 164)
    img = img.resize((320 * scale, 180 * scale), Image.NEAREST)
    blk = Image.new("RGBA", (img.width, img.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), "market panel, stars, item icon, buttons (up, down, up, disabled) and the five status icons on a battle plate (1x scaled 3x)", font)
    blk.paste(img, (0, 18))
    return blk


def rows_mock(found, scale=3):
    """The run 13 UI parts at 1x, scaled 3x (preview only; the game draws the rows without the shown award, which does not fit beside a long
    title and a three digit price, so this is how the strip is meant to be used): the Marknad panel with four listing rows (the well of `market_row` and its body repeated to the width, the item icon
    in the well, the title, the shown award and the price), the selected one on `row_sel`, then the six member avatars and the
    five 32 px awards."""
    font = load_font()
    masks = glyph_masks(found)
    paper, mist = ("#" + pix.PALETTE[k] for k in "43")
    img = Image.new("RGBA", (320, 130), "#" + pix.PALETTE["0"])
    def put(frame, x, y):
        img.alpha_composite(render_frame(frame), (x, y))
    put(nine_slice(found["market_panel"].anims["nine"][0], 312, 76), 4, 2)
    rows = (("LAN-pizza, o\u00f6ppnad", "con_pizza", "bra_produkt", "27"), ("Luftkylare Orkan, ny", "cool_orkan", "utmarkt", "29"),
            ("Intal K\u00e4rna 9, felfri", "chip_intal", "toppklass", "61"), ("GrillForce Spis 60", "chip_nvidja", "missar_malet", "99"))
    for i, (title, item, award, price) in enumerate(rows):
        strip = found["market_row"].anims["row_sel" if i == 1 else "row"][0]
        wide = [r[:18] + "".join(r[18 + (x % 6)] for x in range(284 - 18)) for r in strip]
        put(wide, 12, 8 + 16 * i)
        put(found[item].anims["icon"][0], 13, 8 + 16 * i)
        draw_text(img, (36, 12 + 16 * i), title, paper if i == 1 else mist, masks)
        put(found[award].anims["icon"][0], 262, 8 + 16 * i)
        draw_text(img, (286, 12 + 16 * i), price, paper if i == 1 else mist, masks)
    for i in range(6):
        put(found["avatar_member"].anims["a%d" % (i + 1)][0], 6 + 20 * i, 84)
    for i, k in enumerate(("toppklass", "utmarkt", "bra_produkt", "missar_malet", "undvik")):
        put(found[k + "_big"].anims["icon"][0], 134 + 36 * i, 90)
    img = img.resize((320 * scale, 130 * scale), Image.NEAREST)
    blk = Image.new("RGBA", (img.width, img.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), "market rows on the panel, the six member avatars and the five 32 px awards (1x scaled 3x)", font)
    blk.paste(img, (0, 18))
    return blk


def foes_mock(found, scale=2):
    """The three run 6 battle foes on their battle backdrops with the mascot, at 1x scaled 2x (preview only): Gnällspiken
    and Skalpbotten in the hardware rig, the Nvidja-fanboy and Gnällspiken in the off-topic lair."""
    font = load_font()
    pairs = (("battle_hardware", "troll_whiner"), ("battle_hardware", "bot_scalper"),
             ("battle_ovriga", "fan_nvidja"), ("battle_ovriga", "troll_whiner"))
    w, h = 320 * scale, 180 * scale
    blk = Image.new("RGBA", (w * 2 + 8, h * 2 + 8 + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), "run 6 battle foes on the new backdrops with the mascot, 1x scaled 2x (the bottom 64 px belong to the UI)", font)
    for i, (bg, foe) in enumerate(pairs):
        img = render_frame(found[bg].anims["bg"][0]).convert("RGBA")
        put_cell(img, found["swec_battle"].anims["idle"][0], 32, 37)
        put_cell(img, found[foe].anims["idle"][0], 216, -3)
        img = img.resize((w, h), Image.NEAREST)
        blk.paste(img, ((i % 2) * (w + 8), 18 + (i // 2) * (h + 8)))
    return blk


def area_room_block(found, tsid, area, room, npc, font):
    """A real room of an area (data/rooms) drawn from its baked tileset, with the shop and hazard tiles, the room's
    NPC, and a scatter of props and decor on the floor to judge them in place."""
    import random
    layout = (ROOT / "data" / "rooms" / f"{room}.txt").read_text(encoding="utf-8").strip("\n")
    rows = layout.split("\n")
    (frames,) = found[tsid].anims.values()
    hazard = {"K2": "ov_vent", "K3": "ov_pool"}.get(room)
    objects = {"S": lambda x, y: found["ov_shop_sell" if x == 9 else "ov_shop_annons"].anims["idle"][0]}
    if hazard:
        objects["~"] = found[hazard].anims["idle"][0]
    rnd = random.Random(7)
    floor = [(x, y) for y, r in enumerate(rows) for x, ch in enumerate(r)
             if ch == "." and 2 <= x <= len(r) - 3 and 2 <= y <= len(rows) - 3]
    rnd.shuffle(floor)
    scatter = [(rnd.choice((49, 50, 51, 52)), *floor[i]) for i in range(3)]
    scatter += [(53 + i % 11, *floor[3 + i]) for i in range(11)]
    sprites = []
    if npc:
        glyph = next(((x, y) for y, r in enumerate(rows) for x, ch in enumerate(r) if ch == "N"), None)
        if glyph is not None:                           # a room of the new world may have its NPC elsewhere
            sprites.append((found[npc].anims["idle"][0], glyph))
    pic = room_from_tileset(frames, layout, area, sprites, lock_door=False, objects=objects, scatter=scatter)
    blk = Image.new("RGBA", (pic.width, pic.height + 18), "#" + pix.PALETTE["0"])
    text(ImageDraw.Draw(blk), (4, 2), f"{room} from {tsid}: GDD layout, walls, doors, boss link, boards, shop tiles, hazards, NPC, props and decor", font)
    blk.paste(pic, (0, 18))
    return blk


def contact_sheet(selected, rows_by_id, found, path):
    ids = {a.id for a in selected}
    blocks = []
    for a in selected:
        row = rows_by_id[a.id]
        if row["type"] == "tileset":
            blocks += [tileset_block(a, row, ar) for ar in row["area"].split("+")]
        elif row["type"] == "backdrop":
            blocks.append(backdrop_block(a, found))
        elif row["type"] == "font":
            blocks.append(font_block(a, found))
        else:
            blocks.append(asset_block(a, row))
    font = load_font()
    if {"swec_ov", "swec_side"} <= ids:
        blocks.append(mascot_block(found))
    if "swec_ride" in ids and "swec_ov" in found:
        blocks.append(ride_block(found))
    if {"main", "dialogue_box", "nameplate", "dialogue_arrow", "cursor"} <= ids:
        blocks.append(dialogue_mock(found))
    if {"hud_panel", "hp_bar", "hud_like"} <= ids:
        blocks.append(hud_mock(found))
    if {"hp_bar", "focus_pips", "battle_menu", "battle_plate", "intent_marker"} <= ids:
        blocks.append(battle_mock(found))
    if {"door", "rankup", "cheat_flash", "miss_popup"} <= ids:
        blocks.append(fx_mock(found))
    if {"swec_side", "troll_bait_st", "troll_pedant_st", "troll_whiner_st", "bot_spam_st", "bot_scalper_st"} <= ids:
        blocks.append(stage_mock(found))
    if {"troll_whiner", "bot_scalper", "fan_nvidja", "battle_hardware", "battle_ovriga"} <= ids:
        blocks.append(foes_mock(found))
    if {"status_icons", "stars", "market_panel", "button"} <= ids and {"con_pizza", "battle_plate", "cursor"} <= set(found):
        blocks.append(market_mock(found))
    if {"market_row", "avatar_member", "explosion", "toppklass_big", "utmarkt_big", "bra_produkt_big", "missar_malet_big", "undvik_big"} <= ids \
            and {"con_pizza", "cool_orkan", "chip_intal", "chip_nvidja", "market_panel", "toppklass"} <= set(found):
        blocks.append(rows_mock(found))
    drawn_items = [a for a in selected if rows_by_id[a.id]["type"] == "item"]
    if drawn_items and {"ov_floor", "ov_pickup_base"} <= set(found):
        blocks.append(items_block(found, drawn_items, font))
    if {"st_steam_jet", "st_moving_platform", "st_undvik_coin", "st_floppy", "st_spam_wall", "st_ruler", "st_capacitor",
        "st_lane", "fire", "heat_shimmer", "life"} <= ids:
        blocks.append(stage_things_block(found))
    if {"boss_pips", "heat_meter"} <= ids and "life" in found:
        blocks.append(stage_hud_block(found))
    if "ov_map" in ids and "swec_ov" in found:
        blocks.append(map_block(found, font))
    if {"ov_board_fynd", "ov_shop_deal_unet", "eljatten", "inkomplett", "netoffnet"} <= ids and "ov_hub" in found:
        blocks.append(fynd_room_block(found, font))
    for tsid, area, boss in (("st_beige", "D", "boss_beige"), ("st_gpu", "G", "boss_gpu"), ("st_psu", "K", "boss_psu"),
                             ("st_troll", "O", "boss_troll")):
        if tsid in ids and tsid in found and "swec_side" in found:
            blocks.append(stage_level_block(found, tsid, area, boss))
    for tsid, area, room, npc in (("ov_marknad", "M", "M1", None), ("ov_grafikkort", "G", "G1", "grindvakten"),
                                  ("ov_grafikkort", "G", "G3", None), ("ov_kylning", "K", "K1", "overklockaren"),
                                  ("ov_kylning", "K", "K2", None), ("ov_kylning", "K", "K3", None),
                                  ("ov_ovriga", "O", "O1", "stammisen"), ("ov_ovriga", "O", "O3", None)):
        if tsid in ids and tsid in found:
            blocks.append(area_room_block(found, tsid, area, room, npc, font))
    sprites = [(found["swec_ov"].anims["idle_d"][0], (3, 9)), (found["stammisen"].anims["idle"][0], (9, 4))]
    for tsid, room, area, note in (("ov_hub", "S1", "S", "Startsidan S1"), ("ov_hub", "S1", "F", "Fyndtrådar's sheet of the hub tileset, in the S1 layout"),
                                   ("ov_stationara", "D1", "D", "Stationära datorer D1")):
        if tsid in ids and tsid in found:
            frames = area_sheet(found[tsid], area)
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
    ap.add_argument("--run", type=int, help="only the rows of run N: rows (N-1)*12+1 .. N*12 of data/assets.csv for runs 1 to 5, the listed ids from run 6")
    ap.add_argument("--only", nargs="+", metavar="ID", help="only these asset ids")
    ap.add_argument("--check", action="store_true", help="write nothing; fail if files on disk differ")
    args = ap.parse_args()

    check_palette()
    rows = load_rows()
    rows_by_id = {r["id"]: r for r in rows}
    found = load_assets()
    if args.run:
        ids = RUNS.get(args.run) or [r["id"] for r in rows[(args.run - 1) * RUN_SIZE: args.run * RUN_SIZE]]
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
        for path, img in ([] if a.id in painted.IDS else outputs(a, row)):   # a painted PNG is the source: checked above, never written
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
