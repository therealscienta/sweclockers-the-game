"""The house kit of the 1.0.0 world (A4, docs/ART-BIBLE.md section 12.3): a front per town as four columns that assemble into three sizes.

A town's front is a 64x48 canvas of four 16x48 columns, read as 4x3 tiles of `ts_ov_map.png`:

  column 0   L, the left end      column 1   D, the door piece (the engine lays `ov_door_building` over its bottom tile)
  column 2   M, the repeatable middle      column 3   R, the right end

and `RoomData.FRONT_COLUMNS` builds the sizes from them: small L D R (3 wide), medium L D M R (4) and large L M D M M R (6). So every
column is drawn to meet every other: the roof, the wall and the base are bands that run the whole width at a period that divides 16,
and what a column holds (a window, a drive bay, a crate) is inset from its edges, so a seam is always a plain stretch of wall and a
motif is never cut. The ink ring of the front is on the outer edge of L and R and on the top and bottom row of all four.

The two halls (`hall_d`, `hall_o`) are 96x48, six tiles, drawn whole: the door is the third tile.
The locked front (a boarded door), the open lot and the closed road's gate come after the fronts. Slots in `tilesets_map.py`.
"""
import math

from forge_art.pix import Canvas

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
L, D, M, R = 0, 16, 32, 48   # the x of each column of a front
# The columns of a front that a house of each size is assembled from, left to right (the same lists as `RoomData.FRONT_COLUMNS`).
SIZE_COLUMNS = {"S": [0, 1, 3], "M": [0, 1, 2, 3], "L": [0, 2, 1, 2, 2, 3]}


def box(w: int = 64, h: int = 48, wall: str = MIST) -> Canvas:
    """A front with its ink ring and a plain wall."""
    c = Canvas(w, h)
    c.rect(0, 0, w - 1, h - 1, INK)
    c.rect(1, 1, w - 2, h - 2, wall)
    return c


def dashes(c: Canvas, x: int, y: int, widths: list[int], col: str, gap: int = 2) -> None:
    """A line of small print: dashes of the given widths with a gap between."""
    for w in widths:
        c.rect(x, y, x + w - 1, y, col)
        x += w + gap


def framed(c: Canvas, x0: int, y0: int, x1: int, y1: int, fill: str, edge: str = INK) -> None:
    c.rect(x0, y0, x1, y1, edge)
    c.rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, fill)


# ------------------------------------------------------------------- the physical forum (23 Oct): the parts of a building in 3/4 view
# The fronts are houses now, in the light, outline and palette of the threads (docs/ART-BIBLE.md section 12.9): a roof seen from the
# south over the wall's face, light from the top left, a 1 px ink contour, three tones a material. The roof runs the full width at
# periods that divide 16 and its ends are hipped (the corner cut, so the town's paving shows), the wall's bands (plaster, rail,
# wainscot, plinth) run the full width, and what a column holds (a window, the door) is inset from its edges, so a size assembled from
# the columns never cuts a motif. A cell holds eight colours at most, ink counted (`forge.py`, the map's front slots).
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"
EAVE = 15          # the last row of the roof; the wall starts under it


def roof(c: Canvas, w: int, top: int, tiles: str, joint: str, lit: str, hip: int = 6, course: int = 3, eave: int = EAVE,
         lit_eave: bool = True) -> None:
    """A roof seen from the south: an ink ridge on row `top`, a lit ridge cap, tiles in courses `course` rows tall with staggered
    joints, a lit eave on the row over the ink line at `eave` (unless `lit_eave` is false). Each end is hipped: the roof narrows by one
    pixel a row over `hip` rows."""
    for y in range(top, eave + 1):
        cut = max(0, hip - (y - top))
        x0, x1 = cut, w - 1 - cut
        c.rect(x0, y, x1, y, INK)
        if y in (top, eave):
            continue
        k = (y - top - 1) // course
        for x in range(x0 + 1, x1):
            col = tiles
            if y == top + 1 or (y == eave - 1 and lit_eave):
                col = lit
            elif (y - top - 1) % course == course - 1:
                col = joint
            elif (x + 4 * (k % 2)) % 8 == 0:
                col = joint
            c.px(x, y, col)


def chimney(c: Canvas, x: int, top: int, h: int = 8, brick: str = RUST, joint: str = MAROON, cap: str = STEEL) -> None:
    """A brick chimney standing on the roof from row `top`, 5 wide inside its ink contour: courses of brick with a joint every 2 rows,
    a cap on top."""
    c.rect(x, top, x + 6, top + h, INK)
    c.rect(x + 1, top + 2, x + 5, top + h - 1, brick)
    for y in range(top + 3, top + h, 2):
        c.rect(x + 1, y, x + 5, y, joint)
    c.rect(x + 5, top + 2, x + 5, top + h - 1, joint)
    c.rect(x + 1, top + 1, x + 5, top + 1, cap)


def plaster(c: Canvas, x0: int, x1: int, y0: int, y1: int, base: str, shade: str) -> None:
    """A wall's face from `y0` to `y1`: the shade the eave throws on its first two rows, then the base."""
    c.rect(x0, y0, x1, y1, base)
    c.rect(x0, y0, x1, y0 + 1, shade)


def window(c: Canvas, x0: int, y0: int, w: int = 10, h: int = 11, frame: str = PAPER, glass: str = ICE, glint: str = AZURE,
           sill: str | None = PAPER) -> None:
    """A window in an ink frame: a light frame round two panes of glass split by a mullion, the glass darker at the foot (the room
    behind it), a sill under it."""
    c.rect(x0, y0, x0 + w - 1, y0 + h - 1, INK)
    c.rect(x0 + 1, y0 + 1, x0 + w - 2, y0 + h - 2, frame)
    c.rect(x0 + 2, y0 + 2, x0 + w - 3, y0 + h - 3, glass)
    c.rect(x0 + 2, y0 + h - 5, x0 + w - 3, y0 + h - 3, glint)
    c.rect(x0 + w // 2, y0 + 1, x0 + w // 2, y0 + h - 2, frame)
    if sill:
        c.rect(x0 - 1, y0 + h, x0 + w, y0 + h, sill)
        c.rect(x0 - 1, y0 + h + 1, x0 + w, y0 + h + 1, INK)


def front_door(c: Canvas, x0: int, y0: int, wood: str, panel: str, lit: str, glass: str = ICE, knob: str = GOLD, w: int = 10) -> None:
    """A front door to the bottom of the front: an ink frame, a wooden leaf with a lit left edge, a glass pane at the top and a panel
    below it, a knob on the right."""
    y1 = 46
    c.rect(x0, y0, x0 + w - 1, y1, INK)
    c.rect(x0 + 1, y0 + 1, x0 + w - 2, y1, wood)
    c.rect(x0 + 1, y0 + 1, x0 + 1, y1, lit)
    c.rect(x0 + 3, y0 + 3, x0 + w - 4, y0 + 7, INK)
    c.rect(x0 + 4, y0 + 4, x0 + w - 5, y0 + 6, glass)
    c.rect(x0 + 3, y0 + 10, x0 + w - 4, y1 - 3, panel)
    c.rect(x0 + 4, y0 + 11, x0 + w - 4, y1 - 3, wood)
    c.px(x0 + w - 3, y0 + 9 + (y1 - y0 - 9) // 2, knob)


def lantern(c: Canvas, x: int, y: int, light: str = GOLD, metal: str = INK) -> None:
    """A wall lantern on a bracket, its glass lit: 5 wide and 7 tall from (x, y), the bracket on its left."""
    c.rect(x, y + 1, x + 1, y + 1, metal)
    c.rect(x + 1, y, x + 4, y, metal)
    c.rect(x + 1, y + 1, x + 4, y + 5, metal)
    c.rect(x + 2, y + 2, x + 3, y + 4, light)
    c.rect(x + 2, y + 6, x + 3, y + 6, metal)


# ------------------------------------------------------------------- Startsidan: the forum's town hall
def front_s() -> Canvas:
    """Startsidan, the forum index: a civic house of cloud plaster under a navy tiled roof, a navy wainscot under a sky rail (the hub's
    walls), tall windows, a navy door, and over it a round sky plaque with a speech bubble, the forum's mark (no words)."""
    c = Canvas(64, 48)
    roof(c, 64, 0, NAVY, DUSK, AZURE)
    c.rect(0, 16, 63, 47, INK)
    plaster(c, 1, 62, 16, 37, CLOUD, MIST)
    c.rect(1, 38, 62, 38, SKY)                         # the rail, the navy wainscot with its panel joints, a slate plinth
    c.rect(1, 39, 62, 44, NAVY)
    for x in range(3, 62, 8):
        c.rect(x, 39, x, 44, DUSK)
    c.rect(1, 45, 62, 46, SLATE)
    c.rect(62, 18, 62, 37, MIST)
    for x0 in (L, M, R):
        window(c, x0 + 3, 18, 10, 15)
    front_door(c, D + 3, 25, NAVY, DUSK, AZURE)
    c.rect(D + 4, 17, D + 11, 23, INK)                 # the plaque: a sky disc with a paper speech bubble
    c.rect(D + 5, 18, D + 10, 22, SKY)
    c.pts(INK, (D + 4, 17), (D + 11, 17), (D + 4, 23), (D + 11, 23))
    c.rect(D + 6, 19, D + 9, 20, PAPER)
    c.px(D + 7, 21, PAPER)
    return c


# ------------------------------------------------------------------- Marknad: a brick market hall with an awning
def _bricks(c: Canvas, x0: int, y0: int, x1: int, y1: int, brick: str, mortar: str) -> None:
    """Running-bond brick, 8 wide and 3 tall with a mortar row under each course, the courses moved by half a brick."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            k = (y - y0) // 4
            if (y - y0) % 4 == 3 or (x + 4 * (k % 2)) % 8 == 0:
                c.px(x, y, mortar)
            else:
                c.px(x, y, brick)


def front_m() -> Canvas:
    """Marknad, the second-hand market: a hall of rust brick under brown wooden shingles, an orange and paper awning with a scalloped
    edge over the shop windows, used goods behind the glass, a crate stacked at the left end and an oak door."""
    c = Canvas(64, 48)
    roof(c, 64, 0, BROWN, WALNUT, OAK)
    c.rect(0, 16, 63, 47, INK)
    _bricks(c, 1, 16, 62, 44, RUST, MAROON)
    c.rect(1, 45, 62, 46, SLATE)
    for x in range(1, 63):                             # the awning: stripes 4 wide, a scallop under each
        col = ORANGE if (x - 1) // 4 % 2 == 0 else PAPER
        c.rect(x, 16, x, 20, col)
        deep = (x - 1) % 4 in (1, 2)
        c.px(x, 21, col if deep else INK)
        c.px(x, 22, INK if deep else MAROON)
    c.rect(1, 16, 62, 16, MAROON)
    for x0 in (L, M, R):                               # shop windows with used parts on a shelf behind the glass
        window(c, x0 + 3, 25, 10, 9, OAK, ICE, AZURE, sill=None)
        c.rect(x0 + 4, 31, x0 + 11, 31, OAK)
        c.rect(x0 + 5, 29, x0 + 7, 30, PAPER)
        c.rect(x0 + 9, 28, x0 + 10, 30, ORANGE)
    k = Canvas(9, 7)                                   # a crate at the left end's foot
    k.rect(1, 1, 7, 5, OAK)
    k.rect(1, 1, 7, 1, CREAM)
    k.rect(7, 2, 7, 5, BROWN)
    k.rect(2, 3, 6, 3, BROWN)
    k.outline(INK)
    c.stamp(k.rows(), L + 3, 39)
    front_door(c, D + 3, 26, OAK, WALNUT, CREAM, knob=CREAM)
    return c


# ------------------------------------------------------------------- Fyndtrådar: a row of shops under their fascia
def front_f() -> Canvas:
    """Fyndtrådar, the deal arcade: a shop with a flat roof (a slate parapet), a forest fascia board with a lime trim and gold price tags
    hung on it (no words), a lime and paper awning, wide display windows with boxed goods and gold tags, a pine stall riser, a glass door."""
    c = Canvas(64, 48)
    c.rect(0, 0, 63, 47, INK)
    c.rect(1, 1, 62, 3, SLATE)                         # the parapet, seen from above
    c.rect(1, 1, 62, 1, PAPER)
    c.rect(1, 5, 62, 13, FOREST)                       # the fascia
    c.rect(1, 5, 62, 5, LEAF)
    c.rect(1, 13, 62, 13, LIME)
    for x0 in (L, D, M, R):                            # a gold price tag hung on the fascia, a column each
        c.rect(x0 + 6, 7, x0 + 10, 10, GOLD)
        c.rect(x0 + 7, 11, x0 + 10, 11, INK)
        c.px(x0 + 7, 8, INK)
    for x in range(1, 63):                             # the awning
        col = LIME if (x - 1) // 4 % 2 == 0 else PAPER
        c.rect(x, 15, x, 19, col)
        deep = (x - 1) % 4 in (1, 2)
        c.px(x, 20, col if deep else INK)
        c.px(x, 21, INK if deep else PINE)
    c.rect(1, 22, 62, 46, PINE)
    c.rect(1, 22, 62, 23, "o")
    for x0 in (L, M, R):                               # the display windows: boxes and a tag behind the glass
        c.rect(x0 + 1, 24, x0 + 14, 37, INK)
        c.rect(x0 + 2, 25, x0 + 13, 36, ICE)
        c.rect(x0 + 2, 33, x0 + 13, 36, AZURE)
        c.rect(x0 + 3, 31, x0 + 7, 35, CREAM)
        c.rect(x0 + 3, 31, x0 + 7, 31, PAPER)
        c.rect(x0 + 9, 33, x0 + 12, 35, SAND)
        c.rect(x0 + 10, 29, x0 + 11, 30, GOLD)
    c.rect(1, 38, 62, 38, LEAF)                        # the stall riser with its panels
    c.rect(1, 39, 62, 46, FOREST)
    for x in range(3, 62, 8):
        c.rect(x, 40, x, 45, PINE)
    front_door(c, D + 3, 25, PAPER, ICE, PAPER, glass=ICE)
    return c


# ------------------------------------------------------------------- Stationära datorer: a beige tower case on its side
def front_d() -> Canvas:
    """Stationära datorer, the PC workshop: the thread's own walls outside, a slate roof over cream plaster with an oak wainscot under a
    brown rail. A shop window at each end and in the middle, a beige CRT behind the glass of the end ones, an oak door with a lantern."""
    c = Canvas(64, 48)
    roof(c, 64, 0, SLATE, DUSK, STEEL)
    chimney(c, R + 3, 1)
    c.rect(0, 16, 63, 47, INK)
    plaster(c, 1, 62, 16, 37, CREAM, SAND)
    c.rect(1, 38, 62, 38, BROWN)                       # the rail, the wainscot with its panel joints, the plinth
    c.rect(1, 39, 62, 44, OAK)
    for x in range(3, 62, 8):
        c.rect(x, 39, x, 44, BROWN)
    c.rect(1, 45, 62, 46, WALNUT)
    c.rect(62, 18, 62, 37, SAND)                       # the right end in the shade
    for x0, crt in ((L, True), (M, False), (R, True)):
        window(c, x0 + 3, 18, 10, 11)
        if crt:                                        # a beige CRT on the shop's desk, its screen to the street
            c.rect(x0 + 5, 23, x0 + 10, 27, INK)
            c.rect(x0 + 6, 24, x0 + 9, 26, CREAM)
            c.rect(x0 + 7, 24, x0 + 8, 25, PINE)
    front_door(c, D + 3, 25, OAK, WALNUT, CREAM)
    lantern(c, D + 11, 22)
    return c


# ------------------------------------------------------------------- Grafikkort: a hot lab with fans on the roof
def _fan(c: Canvas, cx: int, cy: int) -> None:
    """A roof fan seen from above: a pewter housing round an ink well, two steel blades across and a hub."""
    c.ellipse(cx, cy, 6.0, 5.0, INK)
    c.ellipse(cx, cy, 5.0, 4.0, PEWTER)
    c.ellipse(cx, cy, 4.0, 3.0, INK)
    c.line(int(cx) - 3, int(cy) - 2, int(cx) + 2, int(cy) + 1, STEEL)
    c.line(int(cx) - 3, int(cy) + 1, int(cx) + 2, int(cy) - 2, STEEL)
    c.rect(int(cx) - 1, int(cy) - 1, int(cx), int(cy), ORANGE)


def front_g() -> Canvas:
    """Grafikkort, the overheating GPU lab: a flat slate roof with a fan unit on each column but the door's (which has a red warning
    lamp), walls of steel cladding with pewter ribs, a heat-warning stripe under the eave, small windows glowing orange from the heat
    inside, a steel door with a hazard foot."""
    c = Canvas(64, 48)
    c.rect(0, 0, 63, 47, INK)
    c.rect(1, 1, 62, 14, SLATE)                        # the roof deck, its lit back edge
    c.rect(1, 1, 62, 1, STEEL)
    for x0 in (L, M, R):
        _fan(c, x0 + 8, 8)
    c.rect(D + 6, 6, D + 9, 9, INK)                    # the warning lamp over the door
    c.rect(D + 7, 7, D + 8, 8, RED)
    c.rect(D + 7, 7, D + 7, 7, ORANGE)
    c.rect(1, 15, 62, 15, INK)
    for x in range(1, 63):                             # the heat-warning stripe
        for y in range(16, 19):
            c.px(x, y, ORANGE if (x + y) % 6 < 3 else INK)
    c.rect(1, 19, 62, 44, STEEL)                       # the cladding: ribs every 4 px, lit on their left
    for x in range(2, 63, 4):
        c.rect(x, 19, x, 44, PEWTER)
        c.rect(x + 2, 19, x + 2, 44, SLATE)
    c.rect(1, 45, 62, 46, DUSK)
    for x0 in (L, M, R):                               # the small windows, glowing
        c.rect(x0 + 3, 22, x0 + 12, 30, INK)
        c.rect(x0 + 4, 23, x0 + 11, 29, ORANGE)
        c.rect(x0 + 4, 27, x0 + 11, 29, MAROON)
        c.rect(x0 + 4, 23, x0 + 6, 23, GOLD)
        c.rect(x0 + 7, 23, x0 + 7, 29, INK)
    front_door(c, D + 3, 25, PEWTER, STEEL, CLOUD, glass=ORANGE)
    for x in range(D + 4, D + 12):                     # the hazard foot of the door
        c.px(x, 44, ORANGE if x % 4 < 2 else INK)
        c.px(x, 45, ORANGE if (x + 1) % 4 < 2 else INK)
    return c


# ------------------------------------------------------------------- Kylning och överklockning: a cold lab of white tiles
def front_k() -> Canvas:
    """Kylning, the cold lab: a flat slate roof with a finned cooling unit on each column but the door's and a teal pipe along its edge, a wall of white
    tiles (cloud with mist grout), a teal pipe with clamps along the wall, frosted windows of ice and aqua, a white door with a pane."""
    c = Canvas(64, 48)
    c.rect(0, 0, 63, 47, INK)
    c.rect(1, 1, 62, 14, SLATE)
    c.rect(1, 1, 62, 1, PEWTER)
    for x0 in (L, M, R):                               # a cooling unit: a box of fins
        c.rect(x0 + 2, 2, x0 + 13, 11, INK)
        c.rect(x0 + 3, 3, x0 + 12, 10, CLOUD)
        for x in range(x0 + 4, x0 + 12, 2):
            c.rect(x, 4, x, 9, PEWTER)
    c.rect(1, 12, 62, 13, TEAL)                        # the pipe along the roof's edge
    c.rect(1, 12, 62, 12, AQUA)
    c.rect(1, 15, 62, 15, INK)
    c.rect(1, 16, 62, 44, CLOUD)                       # the tiles: 4 by 4 with mist grout
    for y in range(19, 45, 4):
        c.rect(1, y, 62, y, MIST)
    for x in range(4, 63, 4):
        c.rect(x, 16, x, 44, MIST)
    c.rect(1, 16, 62, 17, MIST)
    c.rect(1, 45, 62, 46, TEAL)
    c.rect(1, 20, 62, 22, INK)                         # the pipe along the wall, its clamps
    c.rect(1, 21, 62, 21, TEAL)
    c.rect(1, 20, 62, 20, AQUA)
    for x in range(6, 63, 16):
        c.rect(x, 19, x + 1, 23, STEEL)
    for x0 in (L, M, R):                               # frosted windows
        c.rect(x0 + 3, 25, x0 + 12, 34, INK)
        c.rect(x0 + 4, 26, x0 + 11, 33, ICE)
        c.rect(x0 + 4, 31, x0 + 11, 33, AQUA)
        c.rect(x0 + 4, 26, x0 + 6, 26, PAPER)
        c.rect(x0 + 7, 26, x0 + 8, 33, CLOUD)
    front_door(c, D + 3, 25, PAPER, CLOUD, PAPER, glass=AQUA)
    return c


# ------------------------------------------------------------------- Övriga ämnen: a crooked den
def front_o() -> Canvas:
    """Övriga ämnen, the off-topic den: plum shingles over violet clapboard (lilac lit edges, plum laps), warm windows lit gold from the
    sofa inside, a walnut wainscot, a walnut door, and over it a lilac question mark on a little board, the den's sign (no words)."""
    c = Canvas(64, 48)
    roof(c, 64, 0, PLUM, INK, VIOLET)
    c.rect(0, 16, 63, 47, INK)
    for y in range(16, 39):                            # the clapboard: boards 4 tall, a lit top and a plum lap under each
        k = (y - 16) % 4
        c.rect(1, y, 62, y, LILAC if k == 0 else PLUM if k == 3 else VIOLET)
    c.rect(1, 16, 62, 17, PLUM)
    c.rect(1, 39, 62, 44, WALNUT)
    for x in range(3, 62, 8):
        c.rect(x, 40, x, 44, INK)
    c.rect(1, 45, 62, 46, INK)
    for x0 in (L, M, R):
        window(c, x0 + 3, 20, 10, 11, CREAM, GOLD, OCHRE, sill=None)
    c.rect(D + 4, 17, D + 11, 23, INK)                 # the question mark's board
    c.rect(D + 5, 18, D + 10, 22, PLUM)
    c.pts(LILAC, (D + 6, 18), (D + 7, 18), (D + 8, 18), (D + 9, 19), (D + 8, 20), (D + 7, 21), (D + 7, 22))
    c.rect(D + 7, 22, D + 7, 22, PLUM)
    front_door(c, D + 3, 26, WALNUT, INK, BROWN, glass=GOLD)
    return c


# ------------------------------------------------------------------- the two landmark halls (96x48, six tiles, the door is the third)
def hall_d() -> Canvas:
    """Beigetornet's hall in Stationära datorer: two wings in the town's look (a slate roof over cream plaster and an oak wainscot, a
    window a column) on either side of the boss himself, a beige tower case that stands to the top of the front. The tower's drive bays
    are its upper windows, its floppy drive over the door is the angry face (two red LEDs under ink brows), the power button and a
    grille are on its right half. The door is the third column's, as on every front."""
    c = Canvas(96, 48)
    for x0, x1 in ((0, 32), (64, 96)):                  # the wings: roof, wall, rail, wainscot, plinth, windows
        w = Canvas(x1 - x0, 48)
        roof(w, x1 - x0, 5, SLATE, DUSK, STEEL, hip=6 if x0 == 0 else 0, eave=19, lit_eave=False)
        if x0 == 64:                                    # the right wing's roof is hipped at its right end only
            for y in range(5, 11):
                for x in range(32 - (11 - y), 32):
                    w.px(x, y, ".")
                w.px(32 - (11 - y) - 1, y, INK)
        c.stamp(w.rows(), x0, 0)
    c.rect(0, 20, 95, 47, INK)
    plaster(c, 1, 94, 20, 37, CREAM, SAND)
    c.rect(1, 38, 94, 38, BROWN)
    c.rect(1, 39, 94, 44, OAK)
    for x in range(3, 95, 8):
        c.rect(x, 39, x, 44, BROWN)
    c.rect(1, 45, 94, 46, WALNUT)
    c.rect(94, 22, 94, 37, SAND)
    for x in (3, 19, 67, 83):
        window(c, x, 22, 10, 11)
    # the tower: a beige case from the top of the front to the ground
    c.rect(32, 0, 63, 47, INK)
    c.rect(33, 1, 62, 46, CREAM)
    c.rect(33, 1, 62, 1, PAPER)
    c.rect(60, 2, 62, 46, SAND)
    for y in (4, 9):                                    # two 5.25" bays: a sand bezel round an ink slot, an eject button
        c.rect(35, y, 58, y + 3, SAND)
        c.rect(36, y + 1, 57, y + 2, INK)
        c.rect(54, y + 1, 56, y + 1, STEEL)
    c.rect(37, 16, 47, 21, SAND)                        # the floppy drive over the door: its slot is the mouth
    c.rect(38, 19, 46, 19, INK)
    for x, brow in ((38, ((37, 13), (38, 13), (39, 14))), (44, ((47, 13), (46, 13), (45, 14)))):
        c.rect(x, 15, x + 1, 16, RED)                   # the LEDs, angry
        for bx, by in brow:
            c.px(bx, by, INK)
    c.rect(52, 26, 56, 30, INK)                         # the power button
    c.rect(53, 27, 55, 29, GOLD)
    c.px(54, 28, OCHRE)
    for y in range(34, 44, 2):                          # the grille
        for x in range(51, 59, 2):
            c.px(x + (y // 2) % 2, y, BROWN)
    front_door(c, 35, 25, OAK, WALNUT, CREAM)
    return c


def hall_o() -> Canvas:
    """Stortrollet's hall in Övriga ämnen: a big top whose canvas, violet and plum in stripes that fan out from the peak (lilac where the
    light falls on the slope), rises to a gold crown on a pole over the door; a scalloped fringe under a gold trim; walls of the same
    canvas in panels with the troll's notes pinned to them (paper, no words); a walnut stage under it; and over the door a plum banner
    with the gold crown."""
    c = Canvas(96, 48)
    peak = (40, 3)
    left, right = (0, 9), (96, 10)
    c.rect(0, 15, 95, 47, INK)
    c.poly([(left[0], left[1] - 1), (peak[0], peak[1] - 1), (right[0], right[1] - 1), (right[0], 13), (left[0], 13)], INK)
    roof = Canvas(96, 48)
    roof.poly([left, peak, right, (right[0], 13), (left[0], 13)], VIOLET)
    for y in range(48):                                 # the stripes fan out from the peak, eight a side
        for x in range(96):
            if roof.get(x, y) == ".":
                continue
            a = math.atan2(y + 0.5 - peak[1], x + 0.5 - peak[0])
            band = int(a / math.pi * 16)
            roof.px(x, y, VIOLET if band % 2 == 0 else PLUM)
            if roof.get(x, y - 1) == "." and x < peak[0]:
                roof.px(x, y, LILAC)                    # the lit edge of the left slope
    c.stamp(roof.rows(), 0, 0)
    for x in range(1, 95):                              # a gold trim where the canvas meets the fringe
        c.px(x, 12, GOLD)
    c.rect(40, 0, 40, 3, INK)                           # the pole and the crown on it
    c.rect(38, 1, 42, 2, GOLD)
    c.pts(GOLD, (38, 0), (40, 0), (42, 0))
    for x0 in range(0, 96, 8):                          # the fringe: a scallop every 8 px
        col = VIOLET if x0 // 8 % 2 == 0 else PLUM
        c.rect(x0, 13, x0 + 7, 15, INK)
        c.rect(x0 + 1, 13, x0 + 6, 14, col)
        c.rect(x0 + 2, 15, x0 + 5, 15, col)
        c.rect(x0 + 3, 16, x0 + 4, 16, INK)
    c.rect(1, 16, 94, 42, VIOLET)                       # the walls: canvas panels with plum seams, in shade under the fringe
    for x in range(8, 95, 8):
        c.rect(x, 16, x, 42, PLUM)
    c.rect(1, 16, 94, 17, PLUM)
    for x0 in range(0, 96, 8):
        c.rect(x0 + 3, 16, x0 + 4, 16, INK)
        c.rect(x0 + 1, 18, x0 + 1, 42, LILAC)
    c.rect(1, 43, 94, 43, INK)                          # the stage: walnut boards on an ink edge
    c.rect(1, 44, 94, 46, WALNUT)
    for x in range(5, 95, 12):
        c.rect(x, 44, x, 46, INK)
    for x0, y0, w, h in ((4, 22, 9, 9), (19, 25, 10, 8), (52, 21, 10, 9), (68, 25, 9, 8), (82, 21, 10, 9)):   # the troll's notes
        c.rect(x0, y0, x0 + w - 1, y0 + h - 1, INK)
        c.rect(x0 + 1, y0 + 1, x0 + w - 2, y0 + h - 2, PAPER)
        dashes(c, x0 + 2, y0 + 3, [w - 5], INK, 0)
        dashes(c, x0 + 2, y0 + 5, [w - 6], INK, 0)
        c.px(x0 + w // 2, y0, GOLD)
    c.rect(34, 17, 45, 24, INK)                         # the banner over the door, the crown on it
    c.rect(35, 18, 44, 23, PLUM)
    c.rect(37, 21, 42, 22, GOLD)
    c.pts(GOLD, (37, 19), (37, 20), (39, 20), (40, 20), (42, 19), (42, 20))
    front_door(c, 35, 26, WALNUT, INK, BROWN, glass=GOLD)
    return c


# ------------------------------------------------------------------- the locked front: a boarded door and a closed sign
def door_boarded() -> list[str]:
    """The overlay of a locked house's door tile, in the place of `ov_door_building`: three oak planks nailed across the door (which every
    front draws at x 3 to 12), a little past its frame, and a notice pinned on them, orange stripes over a line of print."""
    c = Canvas(16, 16)
    for y in (1, 6, 11):
        p = Canvas(14, 3)
        p.rect(0, 0, 13, 2, OAK)
        p.rect(0, 0, 13, 0, CREAM)
        p.rect(0, 2, 13, 2, BROWN)
        c.stamp(p.rows(), 1, y)
        c.px(2, y + 1, STEEL)
        c.px(13, y + 1, STEEL)
    n = Canvas(6, 7)                                    # the notice
    n.rect(0, 0, 5, 6, PAPER)
    n.rect(1, 1, 4, 1, ORANGE)
    n.rect(1, 3, 4, 3, ORANGE)
    n.rect(1, 5, 3, 5, STEEL)
    c.stamp(n.rows(), 5, 4)
    c.outline(INK)
    return c.rows()


def sign_closed(lift: int) -> list[str]:
    """The sign beside a locked house's door (`ov_sign_closed`), on the post of `ov_sign_door`: a board of hazard stripes over a line of
    print, Under uppbyggnad. It stands still; both frames are the same."""
    from forge_art.tilesets_map import signpost
    b = Canvas(12, 8)
    b.rect(0, 0, 11, 7, OAK)
    b.rect(1, 1, 10, 4, ORANGE)
    for x in range(1, 11):                              # the hazard stripes, slanting
        for y in range(1, 5):
            if (x + y) % 4 < 2:
                b.px(x, y, INK)
    b.rect(1, 5, 10, 6, PAPER)
    b.rect(2, 5, 4, 5, STEEL)
    b.rect(6, 5, 8, 5, STEEL)
    return signpost(b)


def barrier_stub() -> list[str]:
    """A stub road's closed gate (`locked_road`): the trestle of `ov_barrier` in orange and ink hazard stripes with a red lamp, and a
    notice hung under the bar."""
    from forge_art import tilesets_map                  # here, as `sign_closed` does: tilesets_map imports this module
    c = tilesets_map.trestle((ORANGE, INK), (BROWN, INK), RED, 4)
    framed(c, 4, 9, 11, 14, PAPER)
    dashes(c, 5, 11, [5], INK, 0)
    dashes(c, 5, 13, [3], INK, 0)
    return c.rows()


# ------------------------------------------------------------------- the open lot: a fenced plot with a sign and a bit of scenery
# Three rows by three or four tiles: a plot of bare earth inside an oak post-and-rail fence, the town's paving showing outside it (the
# pieces are transparent there). The fence stands in the 3/4 view of the houses: the back fence's posts stand on the earth's far edge,
# the front fence's on the near edge, and the side fences are a line of posts with their rails running north; a post is every 8 px
# and a middle tile has its post at x 7 to 8, so a seam never cuts one. The mid row holds a for-sale board and, on a four-wide lot,
# a stack of two crates. Eight colours a piece at most (`forge.py`, the map's pieces).
def _fence_post(c: Canvas, x: int, y0: int, y1: int) -> None:
    """A post 2 wide from `y0` to `y1` in its ink contour: oak with its shade on the right and a cream cap."""
    p = Canvas(4, y1 - y0 + 3)
    p.rect(1, 1, 2, y1 - y0 + 1, OAK)
    p.rect(2, 2, 2, y1 - y0 + 1, BROWN)
    p.rect(1, 1, 2, 1, CREAM)
    p.outline(INK)
    c.stamp(p.rows(), x - 1, y0 - 1)


def _fence_rails(c: Canvas, x0: int, x1: int, y: int) -> None:
    """Two rails across, at `y` and 4 rows under it, in their ink contour: oak with a brown underside."""
    for yy in (y, y + 4):
        c.rect(x0, yy - 1, x1, yy + 2, INK)
        c.rect(x0, yy, x1, yy, OAK)
        c.rect(x0, yy + 1, x1, yy + 1, BROWN)


def _dirt(c: Canvas, x0: int, y0: int, x1: int, y1: int, seed: int) -> None:
    """Bare earth: brown with a few walnut and oak specks."""
    c.rect(x0, y0, x1, y1, BROWN)
    for i in range(5):
        h = ((seed + 1) * 2654435761 + i * 40503) & 0xFFFFFF
        x, y = x0 + h % (x1 - x0 + 1), y0 + (h >> 8) % (y1 - y0 + 1)
        c.px(x, y, WALNUT if i % 2 else OAK)


def _tuft(c: Canvas, x: int, y: int) -> None:
    c.pts(FOREST, (x, y), (x + 2, y), (x + 1, y - 1))
    c.pts(LEAF, (x + 1, y), (x + 1, y - 2))


def _crate(w: int, h: int) -> Canvas:
    """A wooden crate in 3/4 view: a cream lid, oak sides with a brown slat across and the right side in the shade, in its ink contour."""
    k = Canvas(w + 2, h + 2)
    k.rect(1, 1, w, h, OAK)
    k.rect(1, 1, w, 2, CREAM)
    k.rect(w, 3, w, h, BROWN)
    k.rect(2, 3 + (h - 3) // 2, w - 1, 3 + (h - 3) // 2, BROWN)
    k.outline(INK)
    return k


def _lot_cell(part: str) -> Canvas:
    """One piece by its row (`t`, `m`, `b`) and place (`l`, `m`, `r`, and `a` the board, `b` the crates in the mid row)."""
    row, place = part[0], part[1]
    c = Canvas(16, 16)
    left, right = place == "l", place == "r"
    ex0, ex1 = (3, 15) if left else (0, 12) if right else (0, 15)     # the earth inside the side fences
    if row == "t":
        _dirt(c, ex0, 9, ex1, 15, {"l": 1, "m": 2, "r": 3}[place])
        _fence_rails(c, ex0 - (1 if left else 0), ex1 + (1 if right else 0), 4)
        if left or right:                                   # the corner post, and the side fence running on south from it
            _fence_post(c, 2 if left else 12, 2, 15)
        else:
            _fence_post(c, 7, 2, 11)
    elif row == "m":
        _dirt(c, ex0, 0, ex1, 15, {"l": 4, "a": 5, "b": 6, "r": 7}[place])
        if left or right:
            x = 2 if left else 12
            _fence_post(c, x, 0, 15)
            _tuft(c, 6 if left else 7, 12)
        elif place == "a":                                  # the for-sale board: a house on paper, on a post
            b = Canvas(14, 15)
            b.rect(6, 8, 7, 13, OAK)
            b.rect(7, 8, 7, 13, BROWN)
            b.rect(1, 1, 12, 8, OAK)
            b.rect(2, 2, 11, 7, PAPER)
            b.rect(5, 4, 8, 6, ORANGE)
            b.pts(ORANGE, (6, 3), (7, 3))
            b.px(6, 6, BROWN)
            b.outline(INK)
            c.stamp(b.rows(), 1, 0)
        else:                                               # two crates, one on the other
            c.stamp(_crate(11, 7).rows(), 1, 7)
            c.stamp(_crate(7, 5).rows(), 3, 1)
    else:
        _dirt(c, ex0, 0, ex1, 6, {"l": 8, "m": 9, "r": 10}[place])
        _fence_rails(c, ex0 - (1 if left else 0), ex1 + (1 if right else 0), 6)
        if left or right:
            _fence_post(c, 2 if left else 12, 0, 13)
        else:
            _fence_post(c, 7, 4, 13)
    return c


def lot_top(part: str) -> list[str]:
    """The back fence: part is `l`, `m` or `r`."""
    return _lot_cell("t" + part).rows()


def lot_mid(part: str) -> list[str]:
    """The ground between the fences. `l` and `r` are the side fences, `a` (the sign) and `b` (the crates) the ground."""
    return _lot_cell("m" + part).rows()


def lot_bottom(part: str) -> list[str]:
    """The front fence: rails across with the earth behind them."""
    return _lot_cell("b" + part).rows()


LOT = {"tl": lot_top("l"), "tm": lot_top("m"), "tr": lot_top("r"),
       "ml": lot_mid("l"), "ma": lot_mid("a"), "mb": lot_mid("b"), "mr": lot_mid("r"),
       "bl": lot_bottom("l"), "bm": lot_bottom("m"), "br": lot_bottom("r")}
