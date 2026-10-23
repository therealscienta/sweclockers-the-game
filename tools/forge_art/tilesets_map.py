"""The world map's tileset, `ts_ov_map.png` (P-06 run 15 and A4; the tile list is `docs/GDD-levels.md` section 7 and `docs/ART-BIBLE.md` 12.3).

16 slots to a row, 24 rows (16 until A5), the same slot contract as the other overworld sets (`tilesets.py`):

  0-15     wall autotile, redrawn as a hedge of server racks (mask N=1 E=2 S=4 W=8; 15 is the quiet fill of the map)
  16-19    floor, 20-40 the hub's pickup base (29-30) and help post (35-36), the rest of the contract blank
  41-63    Startsidan's props and decor, a copy of the hub set (the square and the two posts at G2's doorstep)
  64-111   the house kit of S, M, F and D (4x3 tiles, row-major, 16 slots to a row: columns left end, door, middle, right end)
  112-155  the house kit of G, K and O, and between them the single tiles: 124-127 ov_road, 140-141 ov_tangle,
           142 ov_barrier, 143 ov_door_building, 156-157 ov_sign_door
  158-159  free
  160-207  the two landmark halls, 6x3 tiles each, row-major: hall_d (Beigetornet's, 160 to 165 on the first row) and hall_o
           (Stortrollet's, 166 to 171), and between them 172 ov_door_boarded, 173-174 ov_sign_closed, 175 ov_barrier_stub
  208-255  the open lot kit, 3 rows: 208-210 the back fence, 224-227 the side fences and the ground (224 left, 225 the sign,
           226 the scenery, 227 right), 240-242 the front fence
  256-311  A5, the town ground (`town_ground.py`): eight tiles for each town, S from 256, M 264, F 272, D 280, G 288, K 296, O 304
  312-339  A5, the sign of each town (`town_signs.py`): four cells for each, two frames of 2x1 tiles, S from 312, M 316, F 320, D 324, G 328,
           K 332, O 336
  340-383  A5, free (rows 21 to 23)

Slot letters are the Startsidan area's (F dusk, S ink, W steel, R mist, A sky, H navy) because the sheet is baked for S; the new
tiles use palette digits. A tile cell holds five colours at most, ink counted. The hedge, the road, the tangle and the fronts are
opaque; the barrier, the door and the signs are overlays with a transparent ground, and the halls and lots keep a transparent
ground where they are not walls, so the town's floor shows through.
"""
import math

from forge_art import fronts, tilesets, town_ground, town_signs
from forge_art.pix import Asset, Canvas, blank, grid, sub

BLANK = blank(16, 16)
INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"


# ------------------------------------------------------------------- the hedge (slots 0-15)
_fill = fronts.rack_fill


# One open edge seen from the road, north side, outer row first: a mist rim, a cable tray (steel with ink rungs), a rack
# face with its lamps, and an ink shadow where it meets the fill. The other three sides are this turned.
BAND_N = [
    "3333333333333333",
    "2220222022202220",
    "2e222222e2222222",
    "0000000000000000",
]


def _band(side: str) -> list[list[str]]:
    """A 16x16 layer with the band of one side, transparent elsewhere."""
    layer = [["."] * 16 for _ in range(16)]
    for d, row in enumerate(BAND_N):
        for i, ch in enumerate(row):
            x, y = {"N": (i, d), "S": (i, 15 - d), "W": (d, i), "E": (15 - d, i)}[side]
            layer[y][x] = ch
    return layer


def hedge(mask: int) -> list[str]:
    """One wall tile by mask. Every open side shows its band; where two bands meet, the rim wins so the corner stays lit."""
    c = _fill()
    layers = [_band(s) for s, bit in (("N", 1), ("E", 2), ("S", 4), ("W", 8)) if not mask & bit]
    for y in range(16):
        for x in range(16):
            cells = [layer[y][x] for layer in layers if layer[y][x] != "."]
            if cells:
                c.px(x, y, MIST if MIST in cells else cells[0])
    return c.rows()


HEDGE = [hedge(m) for m in range(16)]


# ------------------------------------------------------------------- single tiles
def _wave(x: int, phase: int, amp: float = 2.0) -> int:
    """A cable's height at column x: whole periods across the tile, so it meets the next tile at the same row."""
    return round(amp * math.sin(2 * math.pi * (x + phase) / 16))


def road(variant: int) -> list[str]:
    """Plain road: steel with mist specks and a few dusk pits, a different scatter on each variant, no edges (the hedge draws them)."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, STEEL)
    specks = (((2, 3), (9, 1), (13, 6), (5, 10), (11, 13), (1, 14)),
              ((6, 2), (14, 4), (3, 7), (9, 9), (12, 12), (0, 11)),
              ((1, 1), (8, 5), (4, 12), (13, 10), (10, 14), (7, 8)),
              ((11, 2), (3, 5), (7, 11), (14, 8), (2, 13), (9, 6)))[variant]
    for i, (x, y) in enumerate(specks):
        c.px(x, y, MIST if i % 3 != 2 else DUSK)
    return c.rows()


ROAD = [road(v) for v in range(4)]


def tangle(variant: int) -> list[str]:
    """A cable tangle on dark ground, the map's one zone: three loose cables along and two across, forest with a lime top light and
    an ink edge, crossing over and under. Every cable meets the tile edge at the same rows and columns on both variants, so a field
    of them reads as one knot."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, INK)
    for x, y in (((3, 2), (11, 6), (6, 13), (14, 11)), ((8, 1), (1, 8), (12, 14), (4, 5)))[variant]:
        c.px(x, y, DUSK)
    rows = (3, 8, 12)
    for n, base in enumerate(rows):
        for x in range(16):
            y = base + _wave(x, 4 * n + 8 * variant)
            c.px(x, y - 1, INK)
            c.px(x, y, FOREST)
            c.px(x, y + 1, FOREST if (x + n) % 4 else LIME)
            c.px(x, y + 2, INK)
    for n, base in enumerate((4, 11)):
        for y in range(16):
            x = base + _wave(y, 6 * n + 4 + 8 * variant)
            under = (y + n + variant) % 8 < 4
            if under:
                continue
            c.px(x - 1, y, INK)
            c.px(x, y, LIME if y % 4 < 2 else FOREST)
            c.px(x + 1, y, FOREST)
            c.px(x + 2, y, INK)
    return c.rows()


TANGLE = [tangle(0), tangle(1)]


def barrier() -> list[str]:
    """A closed road: a hazard-striped bar on two steel trestle legs with an orange lamp on top. Each of the barrier's two tiles is
    one whole trestle, so a pair reads as a barricade across the road whether the road runs along or across the tile pair."""
    c = Canvas(16, 16)
    for x, dx in ((3, -1), (12, 1)):                       # the legs splay outward as they go down
        for y in range(10, 16):
            c.px(x + dx * (y - 10) // 3, y, STEEL)
            c.px(x + dx * (y - 10) // 3 + 1, y, INK if y < 15 else STEEL)
    c.rect(0, 5, 15, 10, INK)
    for x in range(1, 15):
        for y in range(6, 10):
            c.px(x, y, RED if (x + y) % 4 < 2 else PAPER)
    c.rect(6, 1, 9, 4, INK)
    c.rect(7, 2, 8, 3, ORANGE)
    return c.rows()


def door() -> list[str]:
    """A building's front door on the plain wall tile: an ink frame, a brown door with a sand window and a gold handle, a step."""
    c = Canvas(16, 16)
    c.rect(2, 1, 13, 15, INK)
    c.rect(3, 2, 12, 14, BROWN)
    c.rect(4, 3, 11, 7, SAND)
    c.rect(4, 8, 11, 8, INK)
    c.rect(4, 10, 6, 13, SAND)
    c.rect(9, 10, 11, 13, SAND)
    c.px(10, 9, GOLD)
    c.px(11, 9, GOLD)
    c.rect(1, 15, 14, 15, STEEL)
    return c.rows()


def _post_sign(face: list[str], lift: int) -> list[str]:
    """A small signboard on a post, standing in the road; `lift` raises the board 1 px for the bob."""
    c = Canvas(16, 16)
    c.rect(7, 9, 8, 15, BROWN)
    c.rect(6, 15, 9, 15, INK)
    c.rect(2, 2 - lift, 13, 9 - lift, INK)
    c.rect(3, 3 - lift, 12, 8 - lift, PAPER)
    c.stamp(face, 4, 4 - lift)
    return c.rows()


DOOR_FACE = grid("""
.0000...
.0990..9
.0990.99
.0990..9
""")
CRUMB_FACE = grid("""
..a.....
...a....
....a...
...a....
..a.....
""")


def sign_door(frame: int) -> list[str]:
    return _post_sign(DOOR_FACE, frame)


def sign_crumb(frame: int) -> list[str]:
    """The breadcrumb sign by the door of a pinned thread (an interior's object, not the map's): an oak signboard on a post in the look
    of the thread's furniture, a gold chevron on its paper that steps 1 px right in frame 1, pointing the way out. Eight colours at most,
    as the interactables (`forge.py`, OBJECT_BUDGET)."""
    c = Canvas(16, 16)
    c.rect(7, 10, 8, 15, BROWN)
    c.rect(2, 2, 13, 9, "k")
    c.rect(2, 2, 13, 2, "l")
    c.rect(3, 3, 12, 8, PAPER)
    for x, y in ((5, 3), (6, 4), (7, 5), (6, 6), (5, 7)):
        c.rect(x + frame, y, x + frame + 1, y, "a")
    c.outline(INK)
    return c.rows()


# ------------------------------------------------------------------- building fronts (4x3) and the pieces of A4
# The fronts are drawn in `fronts.py` as a kit: column 0 the left end, 1 the door piece, 2 a repeatable middle, 3 the right end. Here
# they are cut into tiles and put in the sheet; the engine assembles the three sizes from them (`RoomData.FRONT_COLUMNS`).
def tiles12(c: Canvas) -> list[list[str]]:
    """A 64x48 front as its twelve tiles, row-major (the next tile is +1, the row below +16 in the sheet)."""
    f = c.rows()
    return [sub(f, x, y, 16, 16) for y in (0, 16, 32) for x in (0, 16, 32, 48)]


def tiles18(c: Canvas) -> list[list[str]]:
    """A 96x48 hall as its eighteen tiles, row-major."""
    f = c.rows()
    return [sub(f, x, y, 16, 16) for y in (0, 16, 32) for x in range(0, 96, 16)]


FRONTS = {"S": (64, fronts.front_s), "M": (68, fronts.front_m), "F": (72, fronts.front_f), "D": (76, fronts.front_d),
          "G": (112, fronts.front_g), "K": (116, fronts.front_k), "O": (120, fronts.front_o)}
HALLS = {"hall_d": (160, fronts.hall_d), "hall_o": (166, fronts.hall_o)}
# A lot is a kit of ten tiles laid out as the lot reads: a back fence of three, the ground and the side fences of four, a front fence of three.
LOT_SLOTS = {"tl": 208, "tm": 209, "tr": 210, "ml": 224, "ma": 225, "mb": 226, "mr": 227, "bl": 240, "bm": 241, "br": 242}


def sheet() -> list[list[str]]:
    """The 384 cells of the sheet."""
    hub = tilesets.ASSETS[0].anims["tiles"]               # Startsidan's 64 slots
    out = [BLANK] * 384
    out[0:16] = HEDGE
    out[16:20] = hub[16:20]
    out[29:31] = hub[29:31]                                # pickup base
    out[35:37] = hub[35:37]                                # help post
    out[41:64] = hub[41:64]                                # props and decor
    for slot, draw in FRONTS.values():
        for i, t in enumerate(tiles12(draw())):
            out[slot + 16 * (i // 4) + i % 4] = t
    for slot, draw in HALLS.values():
        for i, t in enumerate(tiles18(draw())):
            out[slot + 16 * (i // 6) + i % 6] = t
    out[172] = fronts.door_boarded()
    out[173:175] = [fronts.sign_closed(0), fronts.sign_closed(1)]
    out[175] = fronts.barrier_stub()
    for part, slot in LOT_SLOTS.items():
        out[slot] = fronts.LOT[part]
    out[124:128] = ROAD
    out[140:142] = TANGLE
    out[142] = barrier()
    out[143] = door()
    out[156:158] = [sign_door(0), sign_door(1)]
    for slot, t in town_ground.tiles().items():             # A5: the ground of each town
        out[slot] = t
    for slot, t in town_signs.tiles().items():              # A5: the sign of each town
        out[slot] = t
    return out


ov_map = Asset("ov_map", {"tiles": sheet()})
ov_sign_crumb = Asset("ov_sign_crumb", {"idle": [sign_crumb(0), sign_crumb(1)]})

ASSETS = [ov_map, ov_sign_crumb]
