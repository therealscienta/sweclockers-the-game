"""The world map's tileset, `ts_ov_map.png` (P-06 run 15 and A4; the tile list is `docs/GDD-levels.md` section 7 and `docs/ART-BIBLE.md` 12.3).

16 slots to a row, 24 rows (16 until A5), the same slot contract as the other overworld sets (`tilesets.py`):

  0-15     wall autotile, a box hedge (mask N=1 E=2 S=4 W=8; 15 is the quiet fill of the map)
  16-19    floor, short grass; 20-40 the pickup base (29-30) and help post (35-36) of `tiles.py`, the rest of the contract blank
  41-63    blank since the physical forum (23 Oct): the map no longer copies the hub set's props and decor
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
  340, 356 the street lamp (23 Oct): the lantern and the post, two hangings on a town's north hedge; 341-355 and 357-383 free

Since the physical forum (23 Oct, docs/ART-BIBLE.md section 12.9, "The outdoor map") every tile is drawn in its look: light from the
top left, an ink contour, three tones a material, the world's mid-tones. Slot letters are the Startsidan area's (F dusk, S ink, W steel,
R mist, A sky, H navy) because the sheet is baked for S; the map's own tiles use palette digits. A ground cell (the hedge, the floor,
the road, the tall grass, the paving: `forge.MAP_GROUND_SLOTS`) holds five colours at most, ink counted, and every other cell eight.
The hedge, the road, the tangle and the fronts are opaque; the barrier, the door step, the lamp and the signs are overlays with a
transparent ground, and the halls and lots keep a transparent ground where they are not walls, so the town's floor shows through.
"""
import math
import random

from forge_art import fronts, tiles, town_ground, town_signs
from forge_art.pix import Asset, Canvas, blank, grid, sub

BLANK = blank(16, 16)
INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"


# ------------------------------------------------------------------- the hedge (slots 0-15)
# The physical forum (23 Oct, docs/ART-BIBLE.md section 12.9): the hedge is a real one, a box hedge in the 3/4 view of the threads. Its
# top, seen from above, is a canopy of leaf clumps (forest, lit leaf on the top left of each, pine in the gaps); where the hedge has the
# town or the road south of it, its front shows below the top as a wall of leaves in the shade, on an ink line where it meets the
# ground (the engine lays the wall shade on the ground under it). The other open sides are a lip: an ink contour, lit on the north and
# west (the light comes from the top left) and in the shade on the east. Five colours a frame, ink counted, and every pattern is a
# function of the pixel's place modulo 16, so a field of hedge has no seams.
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


def hedge(mask: int) -> list[str]:
    """One wall tile by mask (N 1, E 2, S 4, W 8, a set bit for a solid neighbour): the face where the south is open, else the top; an
    ink contour on every other open side, lit leaf inside it on the north and west, pine on the east."""
    c = Canvas(16, 16, hedge_face() if not mask & 4 else hedge_fill())
    if not mask & 1:
        c.rect(0, 0, 15, 0, INK)
        for x in range(16):
            if c.get(x, 1) != INK:
                c.px(x, 1, LEAF if x % 8 not in (6, 7) else FOREST)
    if not mask & 8:
        c.rect(0, 0, 0, 15, INK)
        for y in range(1 if not mask & 1 else 0, 15 if not mask & 4 else 16):
            c.px(1, y, LEAF if mask & 4 or y < FACE_TOP else FOREST)
    if not mask & 2:
        c.rect(15, 0, 15, 15, INK)
        for y in range(1 if not mask & 1 else 0, 15 if not mask & 4 else 16):
            c.px(14, y, PINE)
    return c.rows()


HEDGE = [hedge(m) for m in range(16)]


# ------------------------------------------------------------------- single tiles
def _wave(x: int, phase: int, amp: float = 2.0) -> int:
    """A cable's height at column x: whole periods across the tile, so it meets the next tile at the same row."""
    return round(amp * math.sin(2 * math.pi * (x + phase) / 16))


SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM = "g", "h", "i", "j", "k", "l"
# The road's setts: four courses of three rows and a slate joint row; the x of each course's joints, staggered so no joint lines up
# with the course above it. The same on every variant, so road tiles meet without a seam whichever variant each one is.
COURSE_JOINTS = ((0, 5, 11), (3, 8, 13), (1, 6, 11), (4, 9, 14))


def road(variant: int) -> list[str]:
    """Plain road: grey setts in courses, pewter with a mist glint on the top left and steel on the foot's right, slate joints and rounded
    corners. A variant turns one sett darker, so a long road does not repeat; no edges (the hedge draws them)."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SLATE)
    dark = ((1, 1), (2, 0), (0, 2), (3, 1))[variant]          # (course, sett) drawn in steel
    for k, joints in enumerate(COURSE_JOINTS):
        y0 = 4 * k
        for n in range(3):
            x0, x1 = joints[n] + 1, joints[(n + 1) % 3] - 1 + (16 if n == 2 else 0)
            body = STEEL if (k, n) == dark else PEWTER
            for y in range(y0, y0 + 3):
                for x in range(x0, x1 + 1):
                    c.px(x % 16, y, body)
            c.px((x0 + 1) % 16, y0, MIST if body == PEWTER else PEWTER)
            c.rect(x1 - 1, y0 + 2, x1, y0 + 2, STEEL if body == PEWTER else SLATE)
            for x, y in ((x0, y0), (x1, y0), (x0, y0 + 2), (x1, y0 + 2)):   # rounded corners: the joint shows through
                c.px(x % 16, y, SLATE)
    return c.rows()


ROAD = [road(v) for v in range(4)]


# The tufts of the tall grass, (x, y) of each tuft's top left, placed by hand so a field does not read as a lattice; the same on every
# variant, wrapping at 16.
TUFTS = ((1, 1), (9, 0), (5, 6), (13, 7), (0, 11), (8, 12))
TUFT = (
    "p...p.",
    "b.p.bp",
    "bpb.bb",
    "bbbpbb",
    "obbbbo",
)


def _cable(c: Canvas, along: bool, base: int, phase: int, rows: range | None = None) -> None:
    """A network cable through the grass, sky with an ink side (its foot when it runs along, its right when it runs across), meandering
    by `_wave`. With `rows`, only the part whose place along the cable is in it."""
    for t in range(16):
        if rows is not None and t not in rows:
            continue
        d = base + _wave(t, phase, 2.4)
        if along:
            c.px(t, d % 16, SKY)
            c.px(t, (d + 1) % 16, INK)
        else:
            c.px(d % 16, t, SKY)
            c.px((d + 1) % 16, t, INK)


def tangle(variant: int) -> list[str]:
    """The map's one zone, the cable tangle, as tall grass with cables in it (the physical forum, 23 Oct): six tufts of blades (forest,
    a leaf tip on each) over dark pine, and two blue network cables, one along and one across, that go
    under the tufts and over them now and then. The tufts are the same on both variants and each cable meets the tile's edges at
    the same row or column on both (the variants bend them the other way), so a field of it has no seam. Five colours, ink counted."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, PINE)
    phase = 8 * variant
    _cable(c, True, 7, phase)
    _cable(c, False, 11, phase)
    for tx, ty in TUFTS:
        for j, row in enumerate(TUFT):
            for i, ch in enumerate(row):
                if ch != ".":
                    c.px((tx + i) % 16, (ty + j) % 16, {"p": LEAF, "b": FOREST, "o": PINE}[ch])
    _cable(c, False, 11, phase, range(2 + 8 * variant, 6 + 8 * variant))   # the cable across comes over a tuft
    return c.rows()


TANGLE = [tangle(0), tangle(1)]


def meadow(variant: int) -> list[str]:
    """The map's plain floor (slots 16 to 19), where a field is not a town's paving: short grass, forest with a few blades in leaf and
    a pine speck or two, seeded per variant; nothing touches the edge, so the tiles meet without a seam."""
    rng = random.Random(f"meadow:{variant}")
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, FOREST)
    for _ in range(4):
        x, y = rng.randrange(1, 14), rng.randrange(1, 14)
        c.pts(LEAF, (x, y), (x + 2, y), (x + 1, y + 1))
    for _ in range(3):
        c.px(rng.randrange(1, 15), rng.randrange(1, 15), PINE)
    return c.rows()


MEADOW = [meadow(v) for v in range(4)]


def trestle(bar: tuple[str, str], shade: tuple[str, str], lamp: str, top: int) -> Canvas:
    """A road barrier (the physical forum, 23 Oct): a striped bar from row `top` (four rows, the lower one in the stripes' shade) on two
    oak legs that splay out to the ground, a lamp on top, all in an ink contour; light from the top left."""
    c = Canvas(16, 16)
    for x, dx in ((3, -1), (11, 1)):                       # the legs, lit oak with a brown side
        for y in range(top + 4, 16):
            lx = x + dx * (y - top - 4) // 3
            c.px(lx, y, OAK)
            c.px(lx + 1, y, BROWN)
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
    """A closed road (`ov_barrier`): red and paper stripes on oak legs, an orange lamp. Each of the barrier's two tiles is one whole
    trestle, so a pair reads as a barricade across the road whether the road runs along or across the tile pair."""
    return trestle((RED, PAPER), (MAROON, MIST), ORANGE, 6).rows()


def door() -> list[str]:
    """The overlay of a house's door tile (`ov_door_building`). The door itself is drawn in its town's front (every front has its door
    at x 3 to 12 of the door column, to row 46), so this is the stone step in front of it: a cloud tread with a pewter edge, over the
    front's ink foot."""
    c = Canvas(16, 16)
    c.rect(2, 14, 13, 14, CLOUD)
    c.rect(2, 15, 13, 15, PEWTER)
    c.px(1, 15, INK)
    c.px(14, 15, INK)
    return c.rows()


def signpost(board: Canvas) -> list[str]:
    """A signboard on an oak post standing in the road, in the look of the threads' furniture: the post 2 px wide with its shade on
    the right, the board's picture (`board`, 12 x 8) over it, an ink contour round the whole."""
    c = Canvas(16, 16)
    c.rect(7, 9, 8, 14, OAK)
    c.rect(8, 9, 8, 14, BROWN)
    c.stamp(board.rows(), 2, 2)
    c.outline(INK)
    return c.rows()


def sign_door(frame: int) -> list[str]:
    """The sign beside a house's door (`ov_sign_door`, its text is the thread's title): an oak-framed plate of paper with the title as a
    blue link and two lines of grey print under it. It stands still; both frames are the same."""
    b = Canvas(12, 8)
    b.rect(0, 0, 11, 7, OAK)
    b.rect(0, 0, 11, 0, CREAM)
    b.rect(1, 1, 10, 6, PAPER)
    b.rect(2, 2, 8, 2, "s")
    b.rect(2, 4, 9, 4, STEEL)
    b.rect(2, 5, 6, 5, STEEL)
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


# ------------------------------------------------------------------- street lamps (the physical forum, 23 Oct)
# A lamp stands in front of a town's north hedge, so it takes no tile of the yard: two hangings (props.csv decor on `#` tiles, drawn
# over the hedge in the last pass), the post on the hedge's face (the tile with the yard south of it) and the lantern on the tile
# above. Static: a town's one moving detail is its sign. Eight colours a piece (the map's pieces, `forge.py`).
LAMP_SLOTS = (340, 356)          # the lantern (top) and the post (bottom), one under the other in the sheet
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
    """The 384 cells of the sheet."""
    out = [BLANK] * 384
    out[0:16] = HEDGE
    out[16:20] = MEADOW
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
    lamp = street_lamp().rows()
    out[LAMP_SLOTS[0]], out[LAMP_SLOTS[1]] = sub(lamp, 0, 0, 16, 16), sub(lamp, 0, 16, 16, 16)
    for slot, t in town_ground.tiles().items():             # A5: the ground of each town
        out[slot] = t
    for slot, t in town_signs.tiles().items():              # A5: the sign of each town
        out[slot] = t
    return out


ov_map = Asset("ov_map", {"tiles": sheet()})
ov_sign_crumb = Asset("ov_sign_crumb", {"idle": [sign_crumb(0), sign_crumb(1)]})

ASSETS = [ov_map, ov_sign_crumb]
