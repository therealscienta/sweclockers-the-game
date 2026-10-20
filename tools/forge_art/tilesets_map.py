"""The world map's tileset, `ts_ov_map.png` (P-06 run 15; the tile list is `docs/GDD-levels.md` section 7).

16 slots to a row, 10 rows, the same slot contract as the other overworld sets (`tilesets.py`):

  0-15    wall autotile, redrawn as a hedge of server racks (mask N=1 E=2 S=4 W=8; 15 is the quiet fill of the map)
  16-19   floor, 20-40 the hub's pickup base (29-30) and help post (35-36), the rest of the contract blank
  41-63   Startsidan's props and decor, a copy of the hub set (the square and the two posts at G2's doorstep)
  64-111  the building fronts of S, M, F and D (4x3 tiles, row-major, 16 slots to a row)
  112-159 the fronts of G, K and O, and between them the single tiles: 124-127 ov_road, 140-141 ov_tangle,
          142 ov_barrier, 143 ov_door_building, 156-157 ov_sign_door

Slot letters are the Startsidan area's (F dusk, S ink, W steel, R mist, A sky, H navy) because the sheet is baked for S; the new
tiles use palette digits. A tile cell holds five colours at most, ink counted. The hedge, the road, the tangle and the fronts are
opaque; the barrier, the door and the signs are overlays with a transparent ground.
"""
import math

from forge_art import tilesets
from forge_art.pix import Asset, Canvas, blank, grid, sub

BLANK = blank(16, 16)
INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"


# ------------------------------------------------------------------- the hedge (slots 0-15)
def _fill(lamps: bool = True) -> Canvas:
    """The interior of the map, mask 15: rack cabinets seen from above, dusk on ink, two to a tile, one lamp each. Quiet on purpose."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, INK)
    for x0 in (1, 9):
        c.rect(x0, 1, x0 + 5, 14, DUSK)
        c.rect(x0, 5, x0 + 5, 5, INK)
        c.rect(x0, 10, x0 + 5, 10, INK)
        if lamps:
            c.px(x0 + 4, 3, STEEL)
            c.px(x0 + 1, 12, STEEL)
    return c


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
    return _post_sign(CRUMB_FACE, frame)


# ------------------------------------------------------------------- building fronts (4x3)
# One design per town, 64x48 px, row 0 the roof, row 1 the windows, row 2 the wall with the door. The engine lays `ov_door_building`
# on the tile at column 1, row 2, so that tile is plain wall; a back door is a tile on the side of D, G or K (column 3 or 0 of
# row 1) and stays free of windows. The outer ring is ink so a front reads on the dark map and on the dusk square.
def tiles12(c: Canvas) -> list[list[str]]:
    """A 64x48 front as its twelve tiles, row-major (the next tile is +1, the row below +16 in the sheet)."""
    f = c.rows()
    return [sub(f, x, y, 16, 16) for y in (0, 16, 32) for x in (0, 16, 32, 48)]


def _box(w: int = 64, h: int = 48, wall: str = MIST) -> Canvas:
    """A front with its ink ring and a plain wall, the base course on the last three rows."""
    c = Canvas(w, h)
    c.rect(0, 0, w - 1, h - 1, INK)
    c.rect(1, 1, w - 2, h - 2, wall)
    return c


def _dashes(c: Canvas, x: int, y: int, widths: list[int], col: str, gap: int = 2) -> None:
    """A line of small print: dashes of the given widths with a gap between."""
    for w in widths:
        c.rect(x, y, x + w - 1, y, col)
        x += w + gap


def _disc(c: Canvas, cx: float, cy: float, r: float, col: str) -> None:
    c.ellipse(cx, cy, r, r, col)


def front_s() -> Canvas:
    """Startsidan: the forum index as a page. The roof is its header bar (navy, a logo and three sky tabs), the windows are a nav
    column and two post cards, the wall carries the page numbers."""
    c = _box()
    c.rect(1, 1, 62, 12, NAVY)
    c.rect(1, 13, 62, 14, SKY)
    c.rect(0, 15, 63, 15, INK)
    c.rect(4, 3, 15, 10, PAPER)                       # the logo
    c.rect(6, 5, 13, 5, INK)
    c.rect(6, 8, 10, 8, INK)
    for x in (20, 33, 46):                            # tabs
        c.rect(x, 4, x + 10, 9, SKY)
        _dashes(c, x + 2, 6, [3, 3], INK, 1)
    c.rect(3, 18, 15, 41, PAPER)                      # the nav column
    for i, y in enumerate((20, 25, 30, 35)):
        c.pts(NAVY, (5, y), (5, y + 1), (6, y), (6, y + 1))
        _dashes(c, 8, y, [5], INK, 0)
        _dashes(c, 8, y + 2, [4], MIST, 0)
    for y0 in (18, 33):                               # two post cards
        h = 11 if y0 == 18 else 8
        c.rect(19, y0, 61, y0 + h, PAPER)
        c.rect(19, y0, 61, y0 + 2, SKY)
        _dashes(c, 21, y0 + 1, [6], PAPER, 0)
        if y0 == 18:
            c.rect(21, y0 + 4, 27, y0 + 9, INK)       # an avatar
            c.rect(23, y0 + 5, 25, y0 + 6, PAPER)
            c.rect(22, y0 + 8, 26, y0 + 9, PAPER)
            _dashes(c, 30, y0 + 5, [12, 8, 6], INK)
            _dashes(c, 30, y0 + 8, [9, 14, 5], MIST)
    c.rect(1, 44, 62, 46, NAVY)
    for x in (36, 43, 50, 57):                        # page numbers
        c.rect(x, 36, x + 4, 41, NAVY)
        c.rect(x + 1, 37, x + 3, 40, PAPER)
        c.rect(x + 2, 38, x + 2, 39, INK)
    c.rect(34, 36, 34, 41, MIST)
    return c


def front_m() -> Canvas:
    """Marknad: a bazaar stall. A striped orange and paper awning with scalloped edge over a brown plank wall, an open counter with
    goods on it and crates beside the door."""
    c = _box(wall=BROWN)
    for x in range(1, 63):
        col = ORANGE if (x - 1) // 4 % 2 == 0 else PAPER
        c.rect(x, 1, x, 11, col)
        k = (x - 1) % 4                                # the scallop under each stripe
        depth = 3 if k in (1, 2) else 2
        c.rect(x, 12, x, 11 + depth, col)
        c.rect(x, 12 + depth, x, 12 + depth, INK)
    c.rect(1, 1, 62, 1, INK)
    c.rect(0, 15, 63, 15, BROWN)
    c.rect(1, 15, 62, 16, INK)                         # the awning's shadow on the planks
    for y in (22, 28, 34, 40):                         # plank seams
        c.rect(1, y, 62, y, INK)
    c.rect(18, 19, 45, 30, INK)                        # the counter opening
    c.rect(16, 29, 47, 31, SAND)                       # the counter
    c.rect(16, 31, 47, 31, INK)
    for x, col in ((21, ORANGE), (27, PAPER), (33, ORANGE), (39, PAPER)):   # goods and a price flag
        c.rect(x, 24, x + 3, 28, col)
        c.rect(x, 24, x + 3, 24, SAND)
    c.rect(30, 20, 30, 23, SAND)
    c.rect(31, 20, 35, 22, ORANGE)
    for x0, y0, w, h in ((3, 31, 11, 12), (50, 35, 11, 8), (52, 27, 8, 8)):  # crates, one stacked
        c.rect(x0, y0, x0 + w - 1, y0 + h - 1, INK)
        c.rect(x0 + 1, y0 + 1, x0 + w - 2, y0 + h - 2, SAND)
        c.rect(x0 + 1, y0 + h // 2, x0 + w - 2, y0 + h // 2, BROWN)
        c.rect(x0 + w // 2, y0 + 1, x0 + w // 2, y0 + h - 2, BROWN)
    c.rect(1, 44, 62, 46, INK)
    return c


def front_f() -> Canvas:
    """Fyndtrådar: a shop under a price-tag banner. A forest roof with a lime banner of three gold price tags, each with a red sale
    stripe, two big display windows with gold tags in them, and a planter of forest hedge along the base."""
    c = _box()
    c.rect(1, 1, 62, 14, FOREST)
    c.rect(0, 15, 63, 15, INK)
    c.rect(3, 3, 60, 11, INK)
    c.rect(4, 4, 59, 10, LIME)
    for x in (8, 28, 48):                              # three hang tags on the banner
        c.rect(x, 4, x + 11, 10, INK)
        c.rect(x + 1, 5, x + 10, 9, GOLD)
        c.line(x + 3, 9, x + 8, 5, RED)
        c.px(x + 1, 5, INK)
        c.px(x + 2, 5, INK)
        c.px(x + 1, 6, INK)
    c.rect(1, 12, 62, 14, FOREST)
    c.rect(1, 12, 62, 12, LIME)
    for x0 in (3, 34):                                 # display windows
        c.rect(x0, 18, x0 + 26, 41, INK)
        c.rect(x0 + 1, 19, x0 + 25, 40, DUSK)
        c.rect(x0 + 1, 19, x0 + 25, 19, PAPER)
        for x, y in ((x0 + 4, 22), (x0 + 12, 22), (x0 + 19, 22), (x0 + 8, 28), (x0 + 16, 28)):
            c.rect(x, y, x + 4, y + 2, GOLD)
            c.px(x, y, INK)
            c.px(x + 5, y + 1, PAPER)
    c.rect(1, 42, 62, 43, MIST)
    c.rect(1, 44, 62, 46, FOREST)
    return c

def front_d() -> Canvas:
    """Stationära datorer: a beige tower case on its side. The roof is the case's top with vent slits, the windows are its drive
    bays (an optical drive and a floppy), the wall has a mesh grille, a badge, and the power button."""
    c = _box(wall=SAND)
    c.rect(1, 1, 62, 11, SAND)
    for y in (3, 6, 9):                                # vent slits
        for x in range(4, 60, 6):
            c.rect(x, y, x + 3, y, BROWN)
    c.rect(1, 12, 62, 14, BROWN)
    c.rect(0, 15, 63, 15, INK)
    c.rect(1, 12, 62, 12, SAND)
    c.rect(18, 18, 45, 24, INK)                        # the optical drive
    c.rect(19, 19, 44, 23, PAPER)
    c.rect(19, 23, 44, 23, BROWN)
    c.rect(21, 21, 36, 21, INK)
    c.rect(39, 20, 40, 21, LIME)
    c.rect(18, 26, 45, 30, INK)                        # the floppy drive
    c.rect(19, 27, 44, 29, BROWN)
    c.rect(24, 28, 39, 28, INK)
    c.rect(41, 27, 43, 29, SAND)
    for x in (3, 12, 51, 60):                          # case screws
        for y in (18, 29):
            c.px(x, y, BROWN)
    for y in range(34, 42, 2):                         # the mesh grille
        for x in range(4, 14, 2):
            c.px(x + (y // 2) % 2, y, BROWN)
    c.rect(52, 36, 59, 41, PAPER)                      # the badge, and the power button
    c.rect(52, 36, 59, 36, INK)
    _dashes(c, 53, 38, [5], INK, 0)
    _dashes(c, 53, 40, [3], MIST, 0)
    c.rect(36, 36, 36, 41, BROWN)
    c.rect(42, 37, 45, 40, INK)
    c.rect(43, 38, 44, 39, GOLD)
    c.rect(1, 44, 62, 46, BROWN)
    c.rect(1, 44, 62, 44, SAND)
    return c


def front_g() -> Canvas:
    """Grafikkort: a graphics card's shroud. Maroon plates with an orange trim, two round fan windows, and a steel PCIe bracket
    along the eave."""
    c = _box(wall=MAROON)
    c.rect(1, 1, 62, 8, MAROON)
    c.rect(1, 3, 62, 4, ORANGE)
    c.rect(1, 6, 40, 6, INK)
    c.rect(1, 9, 62, 14, STEEL)                        # the bracket, notched with mounting slots
    for x in range(3, 62, 8):
        c.rect(x, 10, x + 3, 12, INK)
    c.rect(1, 9, 62, 9, MIST)
    c.rect(0, 15, 63, 15, INK)
    for cx in (24, 40):                                # the fans
        _disc(c, cx, 24, 7.5, INK)
        for k in range(5):
            a = 2 * math.pi * k / 5 + 0.4
            c.line(cx, 24, round(cx + 5.4 * math.cos(a)), round(24 + 5.4 * math.sin(a)), STEEL if k % 2 else MIST)
        c.rect(cx - 1, 23, cx, 24, ORANGE)
    for x in (4, 58):                                  # plate seams and an orange vent on each side
        c.rect(x - 1, 19, x + 1, 19, INK)
        c.rect(x - 1, 22, x + 1, 22, ORANGE)
        c.rect(x - 1, 25, x + 1, 25, INK)
        c.rect(x - 1, 28, x + 1, 28, INK)
    c.rect(1, 33, 62, 33, INK)
    c.rect(1, 34, 62, 34, ORANGE)
    for x in range(4, 60, 12):                         # heat-pipe rivets
        c.px(x, 38, ORANGE)
        c.px(x + 6, 41, ORANGE)
    c.rect(1, 44, 62, 46, STEEL)
    c.rect(1, 44, 62, 44, MIST)
    return c


def front_k() -> Canvas:
    """Kylning och överklockning: a radiator block. Vertical fins in mist and steel, two navy pipes with sky highlights along the
    eave, and two round sight glasses with bubbles."""
    c = _box()
    for x in range(1, 63):                             # the fins
        col = (MIST, MIST, STEEL, INK)[(x - 1) % 4]
        c.rect(x, 16, x, 43, col)
    c.rect(1, 1, 62, 11, NAVY)
    for x in range(3, 62, 10):
        c.px(x, 3, SKY)
        c.px(x + 1, 3, SKY)
        c.px(x + 4, 8, SKY)
    c.rect(1, 12, 62, 14, SKY)
    c.rect(0, 15, 63, 15, INK)
    for y in (9, 13):                                  # the pipes
        c.rect(1, y, 62, y + 1, NAVY)
        c.rect(1, y - 1, 62, y - 1, INK)
        c.rect(1, y, 62, y, SKY)
        c.rect(1, y + 2, 62, y + 2, INK)
    for x in range(8, 62, 16):                         # flanges
        c.rect(x, 7, x + 1, 15, NAVY)
        c.rect(x - 1, 7, x - 1, 15, INK)
        c.rect(x + 2, 7, x + 2, 15, INK)
    for cx in (24, 40):                                # sight glasses
        _disc(c, cx, 24, 7.5, INK)
        _disc(c, cx, 24, 6.4, NAVY)
        _disc(c, cx, 24, 5.0, SKY)
        c.pts(MIST, (cx - 2, 26), (cx + 1, 22), (cx + 2, 27), (cx - 1, 21))
    c.rect(1, 44, 62, 46, NAVY)
    c.rect(1, 44, 62, 44, SKY)
    return c


def front_o() -> Canvas:
    """Övriga ämnen: a crooked tent. A violet canopy with a dusk side and a peak off to the left over a fringe of uneven flaps,
    cardboard walls taped together and hung with forum signs."""
    c = Canvas(64, 48)
    fill = _fill(lamps=False).rows()
    for ty in range(3):
        for tx in range(4):
            c.stamp(fill, tx * 16, ty * 16)
    c.rect(0, 15, 63, 47, INK)
    c.rect(1, 15, 62, 46, SAND)
    c.poly([(0, 12), (22, 0.5), (64, 7), (64, 13), (0, 13)], INK)
    c.poly([(1, 12), (22, 2), (63, 8), (63, 13), (1, 13)], VIOLET)
    c.line(22, 2, 12, 12, DUSK)                                  # the folds of the canvas
    c.line(22, 2, 30, 12, DUSK)
    c.line(23, 3, 46, 12, DUSK)
    c.line(23, 3, 60, 10, DUSK)
    c.pts(GOLD, (22, 0), (23, 0), (24, 1))                       # a flag on the peak
    flaps = (1, 7, 12, 20, 27, 33, 41, 47, 55, 63)               # the fringe, flaps of uneven width and length
    for i in range(len(flaps) - 1):
        x0, x1 = flaps[i], flaps[i + 1]
        col = VIOLET if i % 2 == 0 else DUSK
        depth = 3 if i % 3 else 2
        c.rect(x0, 13, x1 - 1, 13 + depth, INK)
        c.rect(x0 + 1, 13, x1 - 2, 12 + depth, col)
    c.rect(1, 15, 62, 16, BROWN)
    for x in range(3, 62, 12):                                   # tape on the cardboard
        c.rect(x, 17, x + 1, 43, BROWN)
    for x0, y0, w, h in ((4, 20, 11, 9), (19, 18, 10, 7), (35, 20, 12, 8), (51, 18, 10, 9)):   # forum signs
        c.rect(x0, y0, x0 + w - 1, y0 + h - 1, INK)
        c.rect(x0 + 1, y0 + 1, x0 + w - 2, y0 + h - 2, PAPER)
        _dashes(c, x0 + 2, y0 + 2, [w - 5], INK, 0)
        _dashes(c, x0 + 2, y0 + 4, [w - 7], INK, 0)
    c.rect(20, 19, 27, 19, VIOLET)
    c.rect(1, 44, 62, 46, BROWN)
    return c

FRONTS = {"S": (64, front_s), "M": (68, front_m), "F": (72, front_f), "D": (76, front_d),
          "G": (112, front_g), "K": (116, front_k), "O": (120, front_o)}


def sheet() -> list[list[str]]:
    """The 160 cells of the sheet."""
    hub = tilesets.ASSETS[0].anims["tiles"]               # Startsidan's 64 slots
    out = [BLANK] * 160
    out[0:16] = HEDGE
    out[16:20] = hub[16:20]
    out[29:31] = hub[29:31]                                # pickup base
    out[35:37] = hub[35:37]                                # help post
    out[41:64] = hub[41:64]                                # props and decor
    for slot, draw in FRONTS.values():
        for i, t in enumerate(tiles12(draw())):
            out[slot + 16 * (i // 4) + i % 4] = t
    out[124:128] = ROAD
    out[140:142] = TANGLE
    out[142] = barrier()
    out[143] = door()
    out[156:158] = [sign_door(0), sign_door(1)]
    return out


ov_map = Asset("ov_map", {"tiles": sheet()})
ov_sign_crumb = Asset("ov_sign_crumb", {"idle": [sign_crumb(0), sign_crumb(1)]})

ASSETS = [ov_map, ov_sign_crumb]
