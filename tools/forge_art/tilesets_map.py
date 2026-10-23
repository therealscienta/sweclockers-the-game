"""The world map's tileset, `ts_ov_map.png` (P-06 run 15 and A4; the tile list is `docs/GDD-levels.md` section 7 and `docs/ART-BIBLE.md` 12.3).

16 slots to a row, 32 rows (24 until the sci-fi map, 16 until A5), the same slot contract as the other overworld sets (`tilesets.py`):

  0-15     wall autotile between the towns, dark server racks (mask N=1 E=2 S=4 W=8; 15 is the quiet fill of the map)
  16-19    floor, the dark grid of the network; 20-40 the pickup base (29-30) and help post (35-36) of `tiles.py`, the rest of the
           contract blank
  41-63    blank since the physical forum (23 Oct): the map does not copy the hub set's props and decor
  64-111   the house kit of S, M, F and D (4x3 tiles, row-major, 16 slots to a row: columns left end, door, middle, right end)
  112-155  the house kit of G, K and O, and between them the single tiles: 124-127 ov_road, 140-141 ov_tangle,
           142 ov_barrier, 143 ov_door_building, 156-157 ov_sign_door
  158-159  free
  160-207  the two landmark halls, 6x3 tiles each, row-major: hall_d (Beigetornet's, 160 to 165 on the first row) and hall_o
           (Stortrollet's, 166 to 171), and between them 172 ov_door_boarded, 173-174 ov_sign_closed, 175 ov_barrier_stub
  208-255  the open lot kit, 3 rows: 208-210 the back fence, 224-227 the side fences and the deck (224 left, 225 the board,
           226 the boxes, 227 right), 240-242 the front fence
  256-311  A5, the town ground (`town_ground.py`): eight tiles for each town, S from 256, M 264, F 272, D 280, G 288, K 296, O 304
  312-339  A5, the sign of each town (`town_signs.py`): four cells for each, two frames of 2x1 tiles, S from 312, M 316, F 320, D 324, G 328,
           K 332, O 336
  340-346  the lantern of each town's street lamp, S M F D G K O (`map_looks.LAMP_SLOTS`), and 356-362 its post, the slot under it;
           the rest of rows 21 to 23 free
  384-495  the walls of each town, 16 frames each in the mask order of slots 0-15: S from 384, M 400, F 416, D 432, G 448, K 464, O 480
           (`map_looks.WALL_SLOTS`); a wall tile wears a town's walls within `map_looks.WALL_REACH` of the town (`RoomData.wall_town_at`)

Since the sci-fi map (23 Oct, docs/ART-BIBLE.md section 12.9, "The outdoor map") every town is a section of the forum in a look of its
own (`map_looks.py`) and what lies between them is the network: dark racks for walls, a data lane for the road, cables for the tangle.
Every tile is drawn in the threads' light and outline: light from the top left, an ink contour, three tones a material. Slot letters
are the Startsidan area's (F dusk, S ink, W steel, R mist, A sky, H navy) because the sheet is baked for S; the map's own tiles use
palette digits. A ground cell (the floor, the road, the tangle, the paving: `forge.MAP_GROUND_SLOTS`) holds five colours at most, ink
counted, and every other cell eight. The walls, the road, the tangle and the fronts are opaque; the barrier, the door step, the lamps
and the signs are overlays with a transparent ground, and the halls and lots keep a transparent ground where they are not walls, so the
town's floor shows through.
"""
import math
import random

from forge_art import fronts, map_looks, tiles, town_ground, town_signs
from forge_art.pix import Asset, Canvas, blank, grid, sub

BLANK = blank(16, 16)
INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"


# ------------------------------------------------------------------- the box hedge (Marknad's walls, at night)
# From the physical forum (23 Oct): a box hedge in the 3/4 view of the threads. Its top, seen from above, is a canopy of leaf clumps
# (forest, lit leaf on the top left of each, pine in the gaps); its front, where the south is open, a wall of leaves in the shade on an
# ink line. Since the sci-fi map Marknad's walls are this hedge at night (`map_looks.WALLS`). Every pattern is a function of the
# pixel's place modulo 16, so a field of hedge has no seams.
PINE, LEAF = "o", "p"
FACE_TOP = 6          # the first row of a hedge's front; the clumps of the top's last row hang over it


# The clumps of the hedge's top, (centre x, centre y, half width, half height), placed by hand so the field does not read as a lattice;
# each wraps round the tile's edges, so the top repeats without a seam. The top rows' clumps of the face are the first two.
CLUMPS = ((3, 3, 4.2, 3.6), (11, 2, 4.0, 3.4), (7, 8, 4.4, 3.8), (15, 9, 4.0, 3.6), (3, 13, 4.0, 3.5), (11, 14, 4.3, 3.6))


def _clump(c: Canvas, cx: float, cy: float, rx: float, ry: float, wrap: bool = True) -> None:
    """One clump of leaves, forest, lit leaf on its top left and a pine rim at its foot, drawn over what is there (a lower clump
    overlaps an upper one). With `wrap` it comes round the tile's edges."""
    span = range(-16, 32) if wrap else range(16)
    for y in span:
        for x in span:
            nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            r = nx * nx + ny * ny
            if r > 1.0:
                continue
            col = FOREST
            if nx + 1.2 * ny < -0.6 and r > 0.2:
                col = LEAF
            if ny > 0.5 and r > 0.6:
                col = PINE
            if wrap:
                c.px(x % 16, y % 16, col)
            elif 0 <= x < 16 and 0 <= y < 16:
                c.px(x, y, col)


def hedge_fill() -> list[str]:
    """The top of the hedge seen from above: the clumps on pine."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, PINE)
    for clump in sorted(CLUMPS, key=lambda k: k[1]):
        _clump(c, *clump)
    return c.rows()


def hedge_face() -> list[str]:
    """The front of the hedge under its top, in the shade: the top's last clumps hang over its first rows, then pine with forest leaf
    clusters in a staggered rhythm and a lit fleck now and then, and an ink line on the ground."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, PINE)
    for cy, off in ((9, 0), (12, 4)):              # the leaf clusters of the face: a small cup of forest, 3 wide, lit on its left
        for x0 in range(off - 8, 16, 8):
            for x, y in ((x0, cy), (x0 + 1, cy + 1), (x0 + 2, cy + 1), (x0 + 3, cy + 1), (x0 + 4, cy), (x0 + 1, cy), (x0 + 2, cy),
                         (x0 + 3, cy)):
                c.px(x % 16, y, FOREST)
            c.px((x0 + 1) % 16, cy, LEAF)
    for cx in (-1, 7, 15):                          # the top's last row of clumps, hanging over the face
        _clump(c, cx + 2, 2.4, 4.4, 3.6)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


# ------------------------------------------------------------------- single tiles: the network between the towns
def _wave(x: int, phase: int, amp: float = 2.0) -> int:
    """A cable's height at column x: whole periods across the tile, so it meets the next tile at the same row."""
    return round(amp * math.sin(2 * math.pi * (x + phase) / 16))


SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM = "g", "h", "i", "j", "k", "l"
AZURE, ICE = "s", "t"
# The bits on the road, (x, y) of each one's left end, a different few on each variant so a long road does not repeat.
BITS = (((3, 4), (10, 11), (6, 13)), ((11, 3), (4, 9)), ((4, 10), (12, 6), (8, 2)), ((7, 7), (12, 13)))


def road(variant: int) -> list[str]:
    """The data lane (the sci-fi map, 23 Oct): dusk plates, darker than the racks it runs between, with a navy joint on the tile's top
    and left, and on each a few bits of data going by, an azure dash with a sky head. Dusk is shaded ink (`check_shadows.gd`). No edges
    (the walls draw them)."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, DUSK)
    c.rect(0, 0, 15, 0, NAVY)
    c.rect(0, 0, 0, 15, NAVY)
    for x, y in BITS[variant]:
        c.rect(x, y, x + 1, y, AZURE)
        c.px(x + 2, y, SKY)
    return c.rows()


ROAD = [road(v) for v in range(4)]
# The cables of the tangle: (along, base row or column, colour), each with an ink side; the ones along stay inside the tile, so a field
# has no seam top to bottom, and every cable meets the tile's sides at its base on both variants.
CABLES = ((True, 4, SKY), (True, 11, LIME), (False, 8, RED))


def _cable(c: Canvas, along: bool, base: int, phase: int, col: str, rows: range | None = None) -> None:
    """A cable through the tangle in `col` with an ink side (its foot when it runs along, its right when it runs across), meandering
    by `_wave`. With `rows`, only the part whose place along the cable is in it."""
    for t in range(16):
        if rows is not None and t not in rows:
            continue
        d = base + _wave(t, phase, 2.4)
        if along:
            c.px(t, d % 16, col)
            c.px(t, (d + 1) % 16, INK)
        else:
            c.px(d % 16, t, col)
            c.px((d + 1) % 16, t, INK)


def tangle(variant: int) -> list[str]:
    """The map's one zone, the cable tangle (the sci-fi map, 23 Oct): a snarl of network cables on ink, sky and lime along and red
    across, each over the others now and then. Each cable meets the tile's edges at its base on both variants
    (the second bends them the other way), so a field of it has no seam. Five colours, ink counted."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, INK)
    phase = 8 * variant
    for along, base, col in CABLES:
        _cable(c, along, base, phase if along else 8 - phase, col)
    _cable(c, True, 4, phase, SKY, range(3 + 6 * variant, 8 + 6 * variant))   # the first one along comes back over the ones across
    return c.rows()


TANGLE = [tangle(0), tangle(1)]


def floor(variant: int) -> list[str]:
    """The map's plain floor (slots 16 to 19), where a field is not a town's paving: the dark grid of the network, dusk with a slate
    line on the tile's foot and right and a slate node where they cross, a navy bit of data on a variant or two; nothing else touches
    the edge, so the tiles meet without a seam."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, DUSK)
    for i in range(16):
        if i % 4 != 1:
            c.px(15, i, SLATE)
            c.px(i, 15, SLATE)
    c.px(15, 15, STEEL)
    for x, y in (((), ((5, 6),), ((10, 3), (3, 10)), ((8, 9),))[variant]):
        c.rect(x, y, x + 1, y, NAVY)
    return c.rows()


FLOOR = [floor(v) for v in range(4)]


def trestle(bar: tuple[str, str], shade: tuple[str, str], lamp: str, top: int) -> Canvas:
    """A road barrier: a striped bar from row `top` (four rows, the lower one in the stripes' shade) on two metal legs that splay out
    to the ground, a lamp on top, all in an ink contour; light from the top left."""
    c = Canvas(16, 16)
    for x, dx in ((3, -1), (11, 1)):                       # the legs, lit pewter with a slate side
        for y in range(top + 4, 16):
            lx = x + dx * (y - top - 4) // 3
            c.px(lx, y, PEWTER)
            c.px(lx + 1, y, SLATE)
    for x in range(1, 15):
        for y in range(top, top + 4):
            k = (x + y) % 6 < 3
            col = bar[0] if k else bar[1]
            if y == top + 3:
                col = shade[0] if k else shade[1]
            c.px(x, y, col)
    c.rect(6, top - 3, 9, top - 1, lamp)                   # the lamp, a paper glint on its top left
    c.px(6, top - 3, PAPER)
    c.outline(INK)
    return c


def barrier() -> list[str]:
    """A closed road (`ov_barrier`): red and paper stripes on metal legs, an orange lamp. Each of the barrier's two tiles is one whole
    trestle, so a pair reads as a barricade across the road whether the road runs along or across the tile pair."""
    return trestle((RED, PAPER), (MAROON, MIST), ORANGE, 6).rows()


def door() -> list[str]:
    """The overlay of a house's door tile (`ov_door_building`). The door itself is drawn in its town's front (every front has its door
    at x 3 to 12 of the door column, to row 46), so this is the light in the ground before it: a sky line with azure under it, over the
    front's ink foot."""
    c = Canvas(16, 16)
    c.rect(2, 14, 13, 14, SKY)
    c.rect(2, 15, 13, 15, AZURE)
    return c.rows()


def signpost(board: Canvas) -> list[str]:
    """A board on a slate pole standing in the road: the pole 2 px wide with a pewter light on its left, the board's picture (`board`,
    12 x 8) over it, an ink contour round the whole."""
    c = Canvas(16, 16)
    c.rect(7, 9, 8, 14, SLATE)
    c.rect(7, 9, 7, 14, PEWTER)
    c.stamp(board.rows(), 2, 2)
    c.outline(INK)
    return c.rows()


def sign_door(frame: int) -> list[str]:
    """The sign beside a house's door (`ov_sign_door`, its text is the thread's title): a holo terminal, an azure frame round a navy
    screen with the title as an ice line and a line of sky print under it. It stands still; both frames are the same."""
    b = Canvas(12, 8)
    b.rect(0, 0, 11, 7, AZURE)
    b.rect(1, 1, 10, 6, NAVY)
    b.rect(2, 2, 8, 2, ICE)
    b.rect(2, 4, 9, 4, SKY)
    b.rect(2, 5, 6, 5, SKY)
    return signpost(b)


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


# ------------------------------------------------------------------- the street lamp of the physical forum (Marknad's lamp)
# Each town has a lamp of its own look (`map_looks.LAMPS`); this lantern on its post is Marknad's. Eight colours a piece (the map's pieces).
OCHRE = "n"


def street_lamp() -> Canvas:
    """A 16x32 street lamp: a lantern of four lit panes (gold, ochre on the right, a paper core) under a slate cap with a finial, on a
    slate post with a steel light on its left, a collar under the lantern and a stepped foot on the ground row."""
    c = Canvas(16, 32)
    c.rect(7, 12, 8, 29, SLATE)                    # the post
    c.rect(7, 12, 7, 29, STEEL)
    c.rect(6, 12, 9, 12, SLATE)                    # the collar under the lantern
    c.rect(5, 29, 10, 30, SLATE)                   # the foot
    c.rect(5, 29, 10, 29, STEEL)
    c.rect(7, 1, 8, 1, SLATE)                      # the finial and the cap
    c.rect(5, 2, 10, 3, SLATE)
    c.rect(4, 3, 11, 3, SLATE)
    c.rect(5, 2, 7, 2, STEEL)
    c.rect(5, 4, 10, 10, SLATE)                    # the lantern's frame and its panes
    c.rect(6, 5, 9, 9, GOLD)
    c.rect(9, 5, 9, 9, OCHRE)
    c.rect(7, 6, 7, 7, PAPER)
    c.rect(5, 11, 10, 11, SLATE)
    c.outline(INK)
    return c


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
    """The 512 cells of the sheet."""
    out = [BLANK] * 512
    out[16:20] = FLOOR
    by_id = {a.id: a for a in tiles.ASSETS}                # the pickup base and the help post, from the shared tiles as every set has them
    for slot, tile_id in ((29, "ov_pickup_base"), (35, "ov_board_help")):
        (frames,) = by_id[tile_id].anims.values()
        out[slot:slot + 2] = frames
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
    for slot, t in map_looks.tiles().items():               # the sci-fi map: the walls between the towns and of each, each town's lamp
        out[slot] = t
    return out


ov_map = Asset("ov_map", {"tiles": sheet()})
ov_sign_crumb = Asset("ov_sign_crumb", {"idle": [sign_crumb(0), sign_crumb(1)]})

ASSETS = [ov_map, ov_sign_crumb]
