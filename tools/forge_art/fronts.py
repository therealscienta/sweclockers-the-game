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
    """The roof is the case's top with vent slits, the windows are its drive bays, the wall a mesh grille, screws, a badge and
    the power button."""
    c = box(wall=SAND)
    c.rect(1, 12, 62, 14, BROWN)
    c.rect(0, 15, 63, 15, INK)
    c.rect(1, 12, 62, 12, SAND)
    c.rect(1, 44, 62, 46, BROWN)
    c.rect(1, 44, 62, 44, SAND)
    for y in (3, 6, 9):                                # vent slits, two to a column
        for x0 in (L, D, M, R):
            c.rect(x0 + 2, y, x0 + 5, y, BROWN)
            c.rect(x0 + 10, y, x0 + 13, y, BROWN)
    for x0 in (L, D, M, R):                            # case screws
        for x, y in ((x0 + 2, 18), (x0 + 13, 18), (x0 + 2, 29), (x0 + 13, 29)):
            c.px(x, y, BROWN)
    # L: the mesh grille and the power LED
    for y in range(34, 42, 2):
        for x in range(L + 4, L + 14, 2):
            c.px(x + (y // 2) % 2, y, BROWN)
    framed(c, L + 5, 20, L + 12, 24, PAPER)
    c.rect(L + 6, 22, L + 8, 22, BROWN)
    c.px(L + 11, 22, LIME)
    # D: a floppy drive over the door
    framed(c, D + 3, 20, D + 12, 28, BROWN)
    c.rect(D + 5, 23, D + 10, 23, INK)
    c.rect(D + 10, 25, D + 11, 27, SAND)
    # M: the optical drive and a floppy drive
    framed(c, M + 2, 18, M + 13, 24, PAPER)
    c.rect(M + 2, 23, M + 13, 23, BROWN)
    c.rect(M + 4, 21, M + 9, 21, INK)
    c.rect(M + 11, 20, M + 12, 21, LIME)
    framed(c, M + 2, 26, M + 13, 30, BROWN)
    c.rect(M + 5, 28, M + 10, 28, INK)
    c.rect(M + 11, 27, M + 12, 29, SAND)
    framed(c, M + 5, 34, M + 10, 39, INK)              # the power button
    c.rect(M + 6, 35, M + 9, 38, GOLD)
    c.rect(M + 7, 36, M + 8, 37, BROWN)
    # R: the badge and a small LED row
    framed(c, R + 2, 18, R + 9, 27, PAPER)
    dashes(c, R + 3, 21, [5], INK, 0)
    dashes(c, R + 3, 23, [4], MIST, 0)
    dashes(c, R + 3, 25, [3], MIST, 0)
    for x in (R + 4, R + 7, R + 10):
        c.rect(x, 36, x + 1, 37, INK)
        c.px(x, 36, GOLD)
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
    """Beigetornet's hall in Stationära datorer: a beige case seen from the front, lower at the wings, with a tall navy sign over the
    middle (a diskette) that stands above the roof. Over the door the floppy drive that is the boss's face: two angry red LEDs."""
    c = Canvas(96, 48)
    c.rect(0, 8, 95, 47, INK)
    c.rect(1, 9, 94, 46, SAND)
    for x in range(1, 95):                              # the wings' roof: vent slits under the roof line
        if not 32 <= x < 64 and x % 8 in (2, 3, 4, 5):
            c.px(x, 10, BROWN)
    c.rect(1, 12, 94, 14, BROWN)
    c.rect(1, 12, 94, 12, SAND)
    c.rect(0, 15, 95, 15, INK)
    c.rect(1, 44, 94, 46, BROWN)
    c.rect(1, 44, 94, 44, SAND)
    # the sign: a navy board on the two middle columns, from the top of the front down to the eave
    c.rect(32, 0, 63, 14, INK)
    c.rect(33, 1, 62, 13, NAVY)
    c.rect(33, 12, 62, 12, GOLD)
    framed(c, 36, 3, 48, 11, MIST)                      # the diskette: shutter, label
    c.rect(39, 3, 45, 6, INK)
    c.rect(43, 4, 44, 5, MIST)
    c.rect(38, 8, 46, 10, PAPER)
    c.rect(39, 9, 45, 9, MIST)
    dashes(c, 51, 4, [9], PAPER, 0)
    dashes(c, 51, 7, [7], MIST, 0)
    for x in (51, 54, 57):
        c.rect(x, 9, x + 1, 10, GOLD)
    for x0 in range(0, 96, 16):                         # case screws
        for x, y in ((x0 + 2, 18), (x0 + 13, 18), (x0 + 2, 29), (x0 + 13, 29)):
            c.px(x, y, BROWN)
    # H0: grille and LED
    for y in range(34, 42, 2):
        for x in range(4, 14, 2):
            c.px(x + (y // 2) % 2, y, BROWN)
    framed(c, 5, 20, 12, 24, PAPER)
    c.rect(6, 22, 8, 22, BROWN)
    c.px(11, 22, LIME)
    # H1: the optical drive
    framed(c, 18, 18, 29, 24, PAPER)
    c.rect(18, 23, 29, 23, BROWN)
    c.rect(20, 21, 25, 21, INK)
    c.rect(27, 20, 28, 21, LIME)
    framed(c, 18, 26, 29, 30, BROWN)
    c.rect(21, 28, 26, 28, INK)
    c.rect(27, 27, 28, 29, SAND)
    # H2: over the door, the floppy drive with its angry eyes
    framed(c, 35, 24, 44, 30, BROWN)
    c.rect(37, 27, 42, 27, INK)
    c.rect(43, 28, 43, 29, SAND)
    for x, dx in ((36, 1), (42, -1)):
        c.rect(x, 18, x + 2, 20, INK)
        c.rect(x + 1, 19, x + 1, 19, RED)
        c.line(x + (0 if dx > 0 else 2), 17, x + (2 if dx > 0 else 0), 18, INK)
    # H3: the optical drive and the power button
    framed(c, 50, 18, 61, 24, PAPER)
    c.rect(50, 23, 61, 23, BROWN)
    c.rect(52, 21, 57, 21, INK)
    c.rect(59, 20, 60, 21, LIME)
    framed(c, 53, 34, 58, 39, INK)
    c.rect(54, 35, 57, 38, GOLD)
    c.rect(55, 36, 56, 37, BROWN)
    # H4: a drive pair
    framed(c, 66, 18, 77, 22, BROWN)
    c.rect(69, 20, 74, 20, INK)
    framed(c, 66, 24, 77, 28, BROWN)
    c.rect(69, 26, 74, 26, INK)
    for x in (68, 71, 74):
        c.rect(x, 36, x + 1, 37, INK)
        c.px(x, 36, GOLD)
    # H5: the badge
    framed(c, 82, 18, 89, 27, PAPER)
    dashes(c, 83, 21, [5], INK, 0)
    dashes(c, 83, 23, [4], MIST, 0)
    dashes(c, 83, 25, [3], MIST, 0)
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
    """The overlay of a locked house's door tile, in the place of `ov_door_building`: a dark door frame with three planks nailed across
    it, a little past the frame, and a notice hung on them, orange stripes over a line of print."""
    c = Canvas(16, 16)
    c.rect(2, 1, 13, 15, INK)
    for y, x0, x1 in ((3, 1, 14), (7, 2, 14), (11, 1, 13)):
        c.rect(x0, y, x1, y + 1, SAND)
        c.rect(x0, y + 2, x1, y + 2, BROWN)
        c.px(x0 + 1, y, INK)
        c.px(x1 - 1, y, INK)
    framed(c, 5, 4, 10, 11, PAPER)                      # the notice
    c.rect(6, 5, 9, 5, ORANGE)
    c.rect(6, 7, 9, 7, ORANGE)
    c.rect(6, 9, 8, 9, INK)
    return c.rows()


def sign_closed(lift: int) -> list[str]:
    """The sign beside a locked house's door, on the post of `ov_sign_door`: a board of hazard stripes over a line of print."""
    c = Canvas(16, 16)
    c.rect(7, 9, 8, 15, BROWN)
    c.rect(6, 15, 9, 15, INK)
    c.rect(2, 2 - lift, 13, 9 - lift, INK)
    c.rect(3, 3 - lift, 12, 8 - lift, ORANGE)
    for x in range(3, 13):                              # the hazard stripes, slanting
        for y in range(3 - lift, 7 - lift):
            if (x + y) % 4 < 2:
                c.px(x, y, INK)
    c.rect(3, 7 - lift, 12, 8 - lift, PAPER)
    dashes(c, 4, 7 - lift, [3, 2], INK, 1)
    return c.rows()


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
# Three rows by three or four tiles, ground of packed earth inside a sand fence, the town's floor showing outside it. The fence is
# a rail pair with a post every 8 px, drawn so a seam never cuts a post: a middle tile has its post at x 7 to 8.
def _post(c: Canvas, x: int, y0: int, y1: int) -> None:
    c.rect(x, y0, x + 1, y1, SAND)
    c.rect(x + 1, y0, x + 1, y1, BROWN)
    c.rect(x - 1, y0, x - 1, y1, INK)
    c.rect(x + 2, y0, x + 2, y1, INK)
    c.rect(x, y0 - 1, x + 1, y0 - 1, INK)


def _rails(c: Canvas, x0: int, x1: int, y: int) -> None:
    for yy in (y, y + 4):
        c.rect(x0, yy - 1, x1, yy + 2, INK)
        c.rect(x0, yy, x1, yy + 1, SAND)
        c.rect(x0, yy + 1, x1, yy + 1, BROWN)


def _earth(c: Canvas, x0: int, y0: int, x1: int, y1: int, seed: int, light: str = SAND) -> None:
    """Packed earth: brown with a scatter of dark and light specks (`light` is the second colour of the scatter)."""
    c.rect(x0, y0, x1, y1, BROWN)
    for i in range(6):
        h = ((seed + 1) * 2654435761 + i * 40503) & 0xFFFFFF
        x, y = x0 + h % (x1 - x0 + 1), y0 + (h >> 8) % (y1 - y0 + 1)
        c.px(x, y, INK if i % 2 else light)


def _tuft(c: Canvas, x: int, y: int) -> None:
    c.pts(FOREST, (x, y), (x + 2, y), (x + 1, y - 1), (x + 1, y - 2))
    c.pts(LIME, (x + 1, y), (x + 1, y - 3), (x + 2, y - 1))


def lot_top(part: str) -> list[str]:
    """The back fence: part is `l`, `m` or `r`."""
    c = Canvas(16, 16)
    _earth(c, 0, 12, 15, 15, 1)
    x0, x1 = (3, 15) if part == "l" else (0, 12) if part == "r" else (0, 15)
    _rails(c, x0, x1, 5)
    if part == "l":
        _post(c, 1, 3, 15)
    elif part == "r":
        _post(c, 13, 3, 15)
    else:
        _post(c, 7, 4, 13)
    return c.rows()


def lot_mid(part: str, scene: str = "") -> list[str]:
    """The ground between the fences. `l` and `r` are the side fences, `a` (the sign) and `b` (the scenery) the ground."""
    c = Canvas(16, 16)
    if part in "lr":
        _earth(c, 0, 0, 15, 15, 2 if part == "l" else 3)
        x = 1 if part == "l" else 13
        c.rect(x - 1, 0, x + 2, 15, INK)
        c.rect(x, 0, x + 1, 15, SAND)
        c.rect(x + (0 if part == "r" else 1), 0, x + (0 if part == "r" else 1), 15, BROWN)
        for y in (3, 11):
            c.rect(x - 1, y, x + 2, y + 1, INK)
        _tuft(c, 6 if part == "l" else 9, 12)
        return c.rows()
    _earth(c, 0, 0, 15, 15, 4 if part == "a" else 5, SAND if part == "a" else INK)
    if part == "a":                                     # a for-sale board: a house in a paper frame on a post
        c.rect(7, 9, 8, 15, SAND)
        c.rect(8, 9, 8, 15, BROWN)
        framed(c, 2, 2, 13, 9, PAPER)
        c.rect(6, 5, 9, 7, ORANGE)
        c.rect(7, 4, 8, 4, ORANGE)
        c.px(7, 6, INK)
        c.px(2, 8, INK)
    else:
        _tuft(c, 3, 8)
        _tuft(c, 10, 12)
        c.rect(7, 3, 11, 5, MIST)
        c.rect(8, 6, 11, 6, INK)
        c.rect(6, 4, 6, 5, INK)
        c.rect(12, 4, 12, 5, INK)
        c.rect(7, 2, 10, 2, INK)
    return c.rows()


def lot_bottom(part: str) -> list[str]:
    """The front fence: rails across with the ground behind them."""
    c = Canvas(16, 16)
    _earth(c, 0, 0, 15, 4, 6)
    x0, x1 = (3, 15) if part == "l" else (0, 12) if part == "r" else (0, 15)
    _rails(c, x0, x1, 6)
    if part == "l":
        _post(c, 1, 0, 14)
    elif part == "r":
        _post(c, 13, 0, 14)
    else:
        _post(c, 7, 5, 14)
    return c.rows()


LOT = {"tl": lot_top("l"), "tm": lot_top("m"), "tr": lot_top("r"),
       "ml": lot_mid("l"), "ma": lot_mid("a"), "mb": lot_mid("b"), "mr": lot_mid("r"),
       "bl": lot_bottom("l"), "bm": lot_bottom("m"), "br": lot_bottom("r")}
