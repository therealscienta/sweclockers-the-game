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


# ------------------------------------------------------------------- Startsidan: the forum index as a page
def front_s() -> Canvas:
    """The roof is the page's header bar (navy, a logo at the left end, a sky tab per column), the windows are a nav column at the
    left end and a post card per column, the wall carries page numbers, the right end a scroll bar."""
    c = box()
    c.rect(1, 1, 62, 12, NAVY)
    c.rect(1, 13, 62, 14, SKY)
    c.rect(0, 15, 63, 15, INK)
    c.rect(1, 44, 62, 46, NAVY)
    # L: the logo and the nav column
    framed(c, L + 3, 3, L + 13, 11, PAPER)
    c.rect(L + 5, 5, L + 11, 5, INK)
    c.rect(L + 5, 8, L + 9, 8, INK)
    framed(c, L + 3, 18, L + 13, 42, PAPER)
    for y in (21, 26, 31, 36):
        c.rect(L + 5, y, L + 6, y + 1, NAVY)
        dashes(c, L + 8, y, [4], INK, 0)
        dashes(c, L + 8, y + 2, [3], MIST, 0)
    # D, M, R: a tab in the header, a post card, page numbers (the door covers the lower half of D)
    for x0, last in ((D, False), (M, False), (R, True)):
        w = 8 if last else 11
        framed(c, x0 + 2, 4, x0 + 2 + w, 9, SKY)
        dashes(c, x0 + 4, 6, [3 if last else 4], INK, 0)
        right = x0 + (11 if last else 14)
        c.rect(x0 + 1, 18, right, 30, INK)
        c.rect(x0 + 2, 19, right - 1, 29, PAPER)
        c.rect(x0 + 2, 19, right - 1, 21, SKY)
        dashes(c, x0 + 4, 20, [5], PAPER, 0)
        dashes(c, x0 + 3, 24, [right - x0 - 4], INK, 0)
        dashes(c, x0 + 3, 27, [right - x0 - 6], MIST, 0)
    for x0 in (M, R):                                  # page numbers
        for dx in (2, 8) if x0 == M else (2,):
            c.rect(x0 + dx, 36, x0 + dx + 4, 41, NAVY)
            c.rect(x0 + dx + 1, 37, x0 + dx + 3, 40, PAPER)
            c.rect(x0 + dx + 2, 38, x0 + dx + 2, 39, INK)
    for y in range(18, 43):                            # the scroll bar at the right end
        c.rect(R + 13, y, R + 14, y, STEEL)
    c.rect(R + 13, 24, R + 14, 33, INK)
    return c


# ------------------------------------------------------------------- Marknad: a bazaar stall
def front_m() -> Canvas:
    """A striped awning with a scalloped edge over a brown plank wall: crates at the left end, an open counter with goods in the
    middle column, a lamp over the door, a crate and a sack at the right end."""
    c = box(wall=BROWN)
    for x in range(1, 63):
        col = ORANGE if (x - 1) // 4 % 2 == 0 else PAPER
        c.rect(x, 1, x, 11, col)
        k = (x - 1) % 4                                # the scallop under each stripe
        depth = 3 if k in (1, 2) else 2
        c.rect(x, 12, x, 11 + depth, col)
        c.rect(x, 12 + depth, x, 12 + depth, INK)
    c.rect(1, 1, 62, 1, INK)
    c.rect(1, 16, 62, 16, INK)                         # the awning's shadow on the planks
    for y in (22, 28, 34, 40):                         # plank seams
        c.rect(1, y, 62, y, INK)
    c.rect(1, 44, 62, 46, INK)

    def crate(x0: int, y0: int, w: int, h: int) -> None:
        framed(c, x0, y0, x0 + w - 1, y0 + h - 1, SAND)
        c.rect(x0 + 1, y0 + h // 2, x0 + w - 2, y0 + h // 2, BROWN)
        c.rect(x0 + w // 2, y0 + 1, x0 + w // 2, y0 + h - 2, BROWN)

    crate(L + 3, 31, 11, 12)                           # L: two crates, one stacked
    crate(L + 6, 22, 8, 8)
    c.rect(D + 7, 19, D + 8, 21, INK)                  # D: a lamp on a bracket over the door
    c.rect(D + 6, 21, D + 9, 24, INK)
    c.rect(D + 7, 22, D + 8, 23, GOLD)
    c.rect(M + 1, 19, M + 14, 30, INK)                 # M: the counter opening with goods and a price flag
    c.rect(M + 1, 29, M + 14, 31, SAND)
    c.rect(M + 1, 31, M + 14, 31, INK)
    for x, col in ((M + 3, ORANGE), (M + 8, PAPER)):
        c.rect(x, 24, x + 3, 28, col)
        c.rect(x, 24, x + 3, 24, SAND)
    c.rect(M + 12, 20, M + 12, 23, SAND)
    c.rect(M + 13, 20, M + 14, 22, ORANGE)
    crate(R + 2, 35, 8, 8)                             # R: a crate and a sack
    c.ellipse(R + 12.5, 39.0, 3.2, 4.2, SAND)
    c.rect(R + 11, 35, R + 13, 35, BROWN)
    for y in range(35, 44):
        for x in (R + 9, R + 10, R + 14, R + 15):
            if c.get(x, y) == SAND:
                c.px(x, y, INK)
    return c


# ------------------------------------------------------------------- Fyndtrådar: a shop under a price-tag banner
def front_f() -> Canvas:
    """A forest roof with a lime banner and a gold price tag over each column, a display window per column with gold tags in it,
    a planter along the base."""
    c = box()
    c.rect(1, 1, 62, 14, FOREST)
    c.rect(0, 15, 63, 15, INK)
    c.rect(1, 12, 62, 12, LIME)
    c.rect(1, 3, 62, 11, INK)
    c.rect(1, 4, 62, 10, LIME)
    c.rect(1, 42, 62, 43, MIST)
    c.rect(1, 44, 62, 46, FOREST)
    c.rect(1, 44, 62, 44, LIME)
    for x0 in (L, D, M, R):
        tx = x0 + (4 if x0 == L else 2)                # a hang tag on the banner
        c.rect(tx, 4, tx + 9, 10, INK)
        c.rect(tx + 1, 5, tx + 8, 9, GOLD)
        c.line(tx + 2, 9, tx + 7, 5, RED)
        c.pts(INK, (tx + 1, 5), (tx + 2, 5), (tx + 1, 6))
    for x0, h in ((L, 41), (D, 31), (M, 41), (R, 41)):  # display windows (the door covers the lower half of D)
        w0 = x0 + (3 if x0 == L else 2)
        w1 = x0 + (13 if x0 != R else 12)
        c.rect(w0, 18, w1, h, INK)
        c.rect(w0 + 1, 19, w1 - 1, h - 1, DUSK)
        c.rect(w0 + 1, 19, w1 - 1, 19, PAPER)
        for dx, dy in ((2, 3), (7, 3), (4, 9)):
            if w0 + dx + 4 <= w1 - 1 and 22 + dy + 2 < h - 1:
                tx = w0 + dx
                c.rect(tx, 22 + dy - 3, tx + 3, 22 + dy - 1, GOLD)
                c.px(tx, 22 + dy - 3, INK)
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


# ------------------------------------------------------------------- Grafikkort: a graphics card's shroud
def front_g() -> Canvas:
    """Maroon plates with an orange trim, a steel PCIe bracket along the eave with mounting slots, a round fan window over the
    door and in the middle column, and a plate with vents at each end."""
    c = box(wall=MAROON)
    c.rect(1, 3, 62, 4, ORANGE)
    for x0 in (L, D, M, R):
        c.rect(x0 + 1, 6, x0 + 9, 6, INK)
    c.rect(1, 9, 62, 14, STEEL)                        # the bracket, notched with mounting slots
    for x in range(3, 62, 8):
        c.rect(x, 10, x + 3, 12, INK)
    c.rect(1, 9, 62, 9, MIST)
    c.rect(0, 15, 63, 15, INK)
    c.rect(1, 33, 62, 33, INK)
    c.rect(1, 34, 62, 34, ORANGE)
    c.rect(1, 44, 62, 46, STEEL)
    c.rect(1, 44, 62, 44, MIST)
    for x0 in (L, D, M, R):                            # heat-pipe rivets
        c.px(x0 + 4, 38, ORANGE)
        c.px(x0 + 11, 41, ORANGE)
    for x0, side in ((D, 0), (M, 0)):                  # the fans, one to a column
        cx = x0 + 8
        c.ellipse(cx, 24, 7.5, 7.5, INK)
        for k in range(5):
            a = 2 * math.pi * k / 5 + 0.4
            c.line(cx, 24, round(cx + 5.4 * math.cos(a)), round(24 + 5.4 * math.sin(a)), STEEL if k % 2 else MIST)
        c.rect(cx - 1, 23, cx, 24, ORANGE)
    for x in (L + 5, R + 10):                          # plate seams and an orange vent at each end
        c.rect(x - 1, 19, x + 1, 19, INK)
        c.rect(x - 1, 22, x + 1, 22, ORANGE)
        c.rect(x - 1, 25, x + 1, 25, INK)
        c.rect(x - 1, 28, x + 1, 28, INK)
    framed(c, L + 8, 18, L + 13, 22, INK)              # L: the 8-pin power socket
    for x in (L + 9, L + 11, L + 13)[:2]:
        c.rect(x, 19, x, 21, GOLD)
    for x in (R + 3, R + 5, R + 7):                    # R: a row of status LEDs
        c.rect(x, 26, x, 27, LIME if x != R + 5 else ORANGE)
    return c


# ------------------------------------------------------------------- Kylning och överklockning: a radiator block
def front_k() -> Canvas:
    """Vertical fins in mist and steel, two navy pipes with sky highlights along the eave, a round sight glass with bubbles over the
    door and in the middle column, a pressure gauge at the left end and a hose coupling at the right."""
    c = box()
    for x in range(1, 63):                             # the fins
        col = (MIST, MIST, STEEL, INK)[(x - 1) % 4]
        c.rect(x, 16, x, 43, col)
    c.rect(1, 1, 62, 11, NAVY)
    c.rect(1, 12, 62, 14, SKY)
    c.rect(0, 15, 63, 15, INK)
    for x0 in (L, D, M, R):
        c.rect(x0 + 3, 3, x0 + 4, 3, SKY)
        c.px(x0 + 12, 6, SKY)
    for y in (9, 13):                                  # the pipes
        c.rect(1, y, 62, y + 1, NAVY)
        c.rect(1, y - 1, 62, y - 1, INK)
        c.rect(1, y, 62, y, SKY)
        c.rect(1, y + 2, 62, y + 2, INK)
    for x in range(8, 62, 16):                         # flanges
        c.rect(x, 7, x + 1, 15, NAVY)
        c.rect(x - 1, 7, x - 1, 15, INK)
        c.rect(x + 2, 7, x + 2, 15, INK)
    c.rect(1, 44, 62, 46, NAVY)
    c.rect(1, 44, 62, 44, SKY)
    for x0 in (D, M):                                  # sight glasses
        cx = x0 + 8
        c.ellipse(cx, 24, 7.5, 7.5, INK)
        c.ellipse(cx, 24, 6.4, 6.4, NAVY)
        c.ellipse(cx, 24, 5.0, 5.0, SKY)
        c.pts(MIST, (cx - 2, 26), (cx + 1, 22), (cx + 2, 27), (cx - 1, 21))
    cx = L + 8                                         # L: a pressure gauge
    c.ellipse(cx, 24, 6.5, 6.5, INK)
    c.ellipse(cx, 24, 5.5, 5.5, PAPER)
    c.line(cx, 24, cx + 3, 21, RED)
    c.pts(INK, (cx, 24), (cx - 3, 24), (cx + 3, 24), (cx, 20))
    c.rect(R + 3, 22, R + 12, 27, INK)                 # R: a hose coupling
    c.rect(R + 3, 23, R + 12, 26, NAVY)
    c.rect(R + 3, 23, R + 12, 23, SKY)
    c.rect(R + 6, 20, R + 8, 29, INK)
    c.rect(R + 7, 21, R + 7, 28, SKY)
    return c


# ------------------------------------------------------------------- Övriga ämnen: a crooked tent
def rack_fill(lamps: bool = True) -> Canvas:
    """The interior of the map's hedge, mask 15: rack cabinets seen from above, dusk on ink, two to a tile, one lamp each. Quiet on purpose."""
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


# The canopy's top edge at the left edge of each column, in rows from the top of the front: it climbs to a peak over the door and
# comes down to the right, so a small tent, a medium one and a large one all have the peak over their door.
TENT = {L: (11, 5), D: (5, 5), M: (5, 5), R: (5, 11)}


def front_o() -> Canvas:
    """A violet canopy with a dusk side and a peak over the door, a fringe of uneven flaps, cardboard walls taped together and hung
    with forum signs."""
    c = Canvas(64, 48)
    fill = rack_fill(lamps=False).rows()
    for ty in range(3):
        for tx in range(4):
            c.stamp(fill, tx * 16, ty * 16)
    c.rect(0, 15, 63, 47, INK)
    c.rect(1, 15, 62, 46, SAND)
    for x0 in (L, D, M, R):
        left, right = TENT[x0]
        if x0 == D:                                    # the peak
            pts = [(x0, left), (x0 + 8, 0.5), (x0 + 16, right), (x0 + 16, 13), (x0, 13)]
        else:
            pts = [(x0, left), (x0 + 16, right), (x0 + 16, 13), (x0, 13)]
        c.poly([(x, y - 1.0) for x, y in pts], INK)
        c.poly([(x, y) for x, y in pts], VIOLET)
    # the folds of the canvas
    c.line(D + 8, 1, D + 1, 12, DUSK)
    c.line(D + 8, 1, D + 8, 12, DUSK)
    c.line(D + 9, 2, D + 15, 12, DUSK)
    c.rect(M + 5, 6, M + 5, 12, DUSK)
    c.rect(M + 11, 6, M + 11, 12, DUSK)
    c.line(L + 4, 12, L + 6, 8, DUSK)
    c.line(L + 11, 12, L + 12, 6, DUSK)
    c.line(R + 3, 6, R + 5, 12, DUSK)
    c.line(R + 10, 8, R + 12, 12, DUSK)
    c.pts(GOLD, (D + 8, 0), (D + 9, 0), (D + 9, 1))     # a flag on the peak
    for x0 in (L, D, M, R):                            # the fringe: flaps of uneven width and length
        for a, b, depth in ((0, 4, 3), (5, 8, 2), (9, 15, 3)):
            col = VIOLET if (a // 5) % 2 == 0 else DUSK
            c.rect(x0 + a, 13, x0 + b, 13 + depth, INK)
            c.rect(x0 + a + 1, 13, x0 + b - 1, 12 + depth, col)
    c.rect(1, 15, 62, 16, BROWN)
    for x0 in (L, D, M, R):                            # tape on the cardboard
        for dx in (3, 11):
            c.rect(x0 + dx, 17, x0 + dx, 43, BROWN)
    for x0, y0, w, h in ((L + 4, 20, 8, 8), (D + 3, 18, 10, 6), (M + 2, 20, 12, 8), (R + 4, 18, 9, 9)):   # forum signs
        c.rect(x0, y0, x0 + w - 1, y0 + h - 1, INK)
        c.rect(x0 + 1, y0 + 1, x0 + w - 2, y0 + h - 2, PAPER)
        dashes(c, x0 + 2, y0 + 2, [w - 5], INK, 0)
        if h > 6:
            dashes(c, x0 + 2, y0 + 4, [w - 7], INK, 0)
    c.rect(1, 44, 62, 46, BROWN)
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
    """Stortrollet's hall in Övriga ämnen: a big top whose peak stands over the door and whose canvas runs down to the right, a gold
    crown on a pole, cardboard walls with forum signs, and over the door a dusk banner with a gold crown on it."""
    c = Canvas(96, 48)
    peak = (40, 3)
    left, right = (0, 9), (96, 10)
    c.rect(0, 15, 95, 47, INK)
    c.rect(1, 15, 94, 46, SAND)
    c.poly([(left[0], left[1] - 1), (peak[0], peak[1] - 1), (right[0], right[1] - 1), (right[0], 13), (left[0], 13)], INK)
    c.poly([left, peak, right, (right[0], 13), (left[0], 13)], VIOLET)
    for x in (12, 26):                                  # the folds run from the peak down the slopes
        c.line(peak[0], peak[1] + 1, x, 11, DUSK)
    for x in (56, 72, 88):
        c.line(peak[0], peak[1] + 1, x, 11, DUSK)
    for x in range(1, 95):                              # a gold trim where the canvas meets the fringe
        c.px(x, 12, GOLD if x % 4 < 3 else BROWN)
    c.rect(40, 0, 40, 3, INK)                           # the pole and the crown on it
    c.rect(38, 1, 42, 2, GOLD)
    c.pts(GOLD, (38, 0), (40, 0), (42, 0))
    for x0 in range(0, 96, 16):                         # the fringe
        for a, b, depth in ((0, 4, 3), (5, 8, 2), (9, 15, 3)):
            col = VIOLET if (a // 5) % 2 == 0 else DUSK
            c.rect(x0 + a, 13, x0 + b, 13 + depth, INK)
            c.rect(x0 + a + 1, 13, x0 + b - 1, 12 + depth, col)
    c.rect(1, 15, 94, 16, BROWN)
    c.rect(1, 44, 94, 46, BROWN)
    for x0 in range(0, 96, 16):                         # tape on the cardboard, but not over the banner
        if x0 != 32:
            for dx in (3, 11):
                c.rect(x0 + dx, 17, x0 + dx, 43, BROWN)
    for x0, y0, w, h in ((4, 20, 8, 8), (18, 22, 12, 8), (52, 20, 10, 8), (68, 22, 12, 8), (84, 18, 9, 9)):   # forum signs
        c.rect(x0, y0, x0 + w - 1, y0 + h - 1, INK)
        c.rect(x0 + 1, y0 + 1, x0 + w - 2, y0 + h - 2, PAPER)
        dashes(c, x0 + 2, y0 + 2, [w - 5], INK, 0)
        dashes(c, x0 + 2, y0 + 4, [w - 7], INK, 0)
    framed(c, 34, 18, 45, 31, DUSK)                     # the banner over the door, a crown on it
    c.rect(36, 24, 43, 28, GOLD)                        # a crown: three points over a band
    c.pts(GOLD, (36, 21), (36, 22), (36, 23), (39, 22), (39, 23), (40, 22), (40, 23), (43, 21), (43, 22), (43, 23))
    c.rect(36, 29, 43, 29, INK)
    c.pts(INK, (38, 26), (41, 26))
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
    """A stub road's closed gate (`locked_road`): the trestle of `ov_barrier` in hazard stripes with a notice hung under the bar."""
    c = Canvas(16, 16)
    for x, dx in ((3, -1), (12, 1)):
        for y in range(10, 16):
            c.px(x + dx * (y - 10) // 3, y, STEEL)
            c.px(x + dx * (y - 10) // 3 + 1, y, INK if y < 15 else STEEL)
    c.rect(0, 3, 15, 8, INK)
    for x in range(1, 15):
        for y in range(4, 8):
            c.px(x, y, ORANGE if (x + y) % 4 < 2 else INK)
    c.rect(6, 0, 9, 2, INK)
    c.rect(7, 1, 8, 1, ORANGE)
    framed(c, 4, 9, 11, 13, PAPER)
    dashes(c, 5, 10, [5], INK, 0)
    dashes(c, 5, 12, [3], INK, 0)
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
