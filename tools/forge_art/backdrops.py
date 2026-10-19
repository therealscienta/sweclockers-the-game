"""Battle backdrops, 320x180 (docs/ART-BIBLE.md sections 1, 2 and 7).

Sit at steel or lighter, neutral, with one thin accent band; the ink outline
carries the sprites. At most eight colours, and a 2x2 Bayer dither is allowed.
The battle layout covers the bottom 64 px and the two plates, so the picture is
built for the open diagonal: the enemy stands top right (x 224 to 255, y 8 to
39) on its plinth, the player lower left (x 32 to 63, y 64 to 95).
"""
from forge_art.pix import Asset, Canvas

W, H = 320, 180
BAYER = {(0, 0): 0, (1, 0): 2, (0, 1): 3, (1, 1): 1}
INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, SKY = "0", "1", "2", "3", "4", "5", "6", "e"
ORANGE, GOLD, VIOLET = "9", "a", "f"

# positions of the two combatants' plinths (centre x, top y), see the layout in section 7
ENEMY_SPOT = (240, 35)
PLAYER_SPOT = (48, 89)


def dither(c: Canvas, x0, y0, x1, y1, level, col) -> None:
    """2x2 Bayer: `level` 0 (none) to 4 (solid) of the four cells get `col`."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if BAYER[(x & 1, y & 1)] < level:
                c.px(x, y, col)


def fade_right(c: Canvas, x0, y0, x1, y1, col, steps=3) -> None:
    """A horizontal Bayer gradient: solid `col` at the left edge, bare at the right."""
    w = x1 - x0 + 1
    for s in range(steps):
        a, b = x0 + w * s // steps, x0 + w * (s + 1) // steps - 1
        dither(c, a, y0, b, y1, steps - s, col)


def fade_down(c: Canvas, x0, y0, x1, y1, col, steps=4) -> None:
    """A vertical Bayer gradient: the top is bare, the bottom is solid `col`."""
    h = y1 - y0 + 1
    for s in range(steps):
        a, b = y0 + h * s // steps, y0 + h * (s + 1) // steps - 1
        dither(c, x0, a, x1, b, s + 1 if s < 3 else 4, col)


def bezier(c: Canvas, p0, p1, p2, col, steps=90) -> None:
    """A 2 px cable along a quadratic curve, ink on its lower edge."""
    for i in range(steps + 1):
        t = i / steps
        x = round((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0])
        y = round((1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1])
        c.px(x, y + 2, INK)
        c.px(x, y, col)
        c.px(x, y + 1, col)


def plinth(c: Canvas, cx, y, rx, ry, top=MIST, lit=PAPER) -> None:
    """A flat oval stand for a combatant, with a dithered shadow beneath."""
    for yy in range(y + ry + 1, y + ry + 5):
        for x in range(cx - rx - 2, cx + rx + 3):
            nx, ny = (x + 0.5 - cx) / (rx + 2), (yy + 0.5 - (y + ry + 2)) / 3.2
            if nx * nx + ny * ny <= 1 and BAYER[(x & 1, yy & 1)] < 2:
                c.px(x, yy, DUSK)
    c.ellipse(cx, y + ry + 0.5, rx + 1, ry + 1.5, INK)
    c.ellipse(cx, y + ry, rx, ry, top)
    c.ellipse(cx - 2, y + ry - 1, rx - 4, max(1, ry - 2), lit,
              lambda nx, ny: lit if ny < 0.2 and nx < 0.4 else top)


# ----------------------------------------------------------------- battle_forum
BUST = [".333.", "33333", ".333.", "33333", "3...3"]


def post_card(c: Canvas, x, y, w, h, lines, quote=False) -> None:
    """A thread post: ink edge, paper lit corner, steel text lines, avatar slot."""
    c.rect(x, y, x + w - 1, y + h - 1, INK)
    c.rect(x + 1, y + 1, x + w - 2, y + h - 2, MIST)
    c.rect(x + 1, y + 1, x + w - 2, y + 1, PAPER)
    c.rect(x + 1, y + 1, x + 1, y + h - 2, PAPER)
    c.rect(x + 2, y + h - 2, x + w - 2, y + h - 2, STEEL)
    c.rect(x + w - 2, y + 2, x + w - 2, y + h - 2, STEEL)
    ax, ay = x + 5, y + 5                                 # avatar slot
    c.rect(ax, ay, ax + 15, ay + 15, INK)
    c.rect(ax + 1, ay + 1, ax + 14, ay + 14, STEEL)
    bust = Canvas(14, 14)
    bust.ellipse(7, 5.5, 3.0, 3.4, MIST)
    bust.ellipse(7, 15, 6.2, 5.0, MIST)
    c.stamp(bust.rows(), ax + 1, ay + 1)
    c.rect(ax + 1, ay + 15, ax + 14, ay + 15, INK)
    tx = x + 26
    c.rect(tx, y + 6, tx + 22, y + 7, INK)                # user name
    c.rect(x + w - 24, y + 6, x + w - 8, y + 6, STEEL)    # time stamp
    for i, ln in enumerate(lines):
        c.rect(tx, y + 12 + 4 * i, tx + ln, y + 12 + 4 * i, STEEL)
    if quote:
        qy = y + 12 + 4 * len(lines) + 2
        qh = y + h - 6 - qy
        c.rect(tx, qy, x + w - 8, qy + qh, INK)
        c.rect(tx + 1, qy + 1, x + w - 9, qy + qh - 1, PAPER)
        c.rect(tx + 1, qy + 1, tx + 2, qy + qh - 1, STEEL)
        for i in range(max(1, (qh - 3) // 4)):
            c.rect(tx + 5, qy + 3 + 4 * i, x + w - 16 - 5 * (i % 2), qy + 3 + 4 * i, STEEL)


def battle_forum() -> list[str]:
    """The thread seen from inside: post cards behind two plinths, a thin sky band on top."""
    c = Canvas(W, H)
    c.rect(0, 0, W - 1, H - 1, STEEL)
    for x in range(0, W, 8):                              # faint page grid
        for y in range(18, H, 8):
            c.px(x, y, MIST if (x // 8 + y // 8) % 2 == 0 else STEEL)
    c.rect(0, 0, W - 1, 13, MIST)                         # header strip
    c.rect(0, 14, W - 1, 14, INK)
    c.rect(0, 15, W - 1, 16, SKY)                         # the accent band
    c.rect(0, 17, W - 1, 17, INK)
    for i, x in enumerate(range(10, 130, 22)):            # breadcrumb dashes
        c.rect(x, 6, x + 14 - 3 * (i % 2), 7, STEEL)
    c.rect(280, 4, 308, 9, STEEL)
    post_card(c, 6, 21, 142, 40, [60, 84, 48], quote=False)
    post_card(c, 172, 56, 142, 54, [70, 52, 80], quote=True)
    post_card(c, 104, 70, 80, 24, [30], quote=False)
    fade_down(c, 0, 108, W - 1, H - 1, DUSK)
    plinth(c, ENEMY_SPOT[0], ENEMY_SPOT[1], 32, 5)
    plinth(c, PLAYER_SPOT[0], PLAYER_SPOT[1], 36, 6)
    return c.rows()


# ------------------------------------------------------------ battle_stationara
def drive_bay(c: Canvas, x, y, w, h, kind) -> None:
    """A 5.25 inch bay in beige: bezel, an ink slot or drawer, a button and a light."""
    c.rect(x, y, x + w - 1, y + h - 1, INK)
    c.rect(x + 1, y + 1, x + w - 2, y + h - 2, SAND)
    c.rect(x + 1, y + 1, x + w - 2, y + 1, PAPER)
    c.rect(x + 1, y + 1, x + 1, y + h - 2, PAPER)
    c.rect(x + 2, y + h - 2, x + w - 2, y + h - 2, BROWN)
    c.rect(x + w - 2, y + 2, x + w - 2, y + h - 2, BROWN)
    if kind == "drawer":
        c.rect(x + 5, y + 5, x + w - 14, y + h - 6, BROWN)
        c.rect(x + 6, y + 6, x + w - 15, y + 6, INK)
        c.rect(x + w - 11, y + 5, x + w - 6, y + 6, BROWN)
    elif kind == "floppy":
        c.rect(x + 5, y + 6, x + 26, y + 7, INK)
        c.rect(x + 5, y + 8, x + 26, y + 8, BROWN)
        c.rect(x + w - 11, y + 6, x + w - 6, y + 8, BROWN)
    else:                                                 # blank cover plate
        for i in range(3):
            c.rect(x + 5, y + 5 + 3 * i, x + w - 6, y + 5 + 3 * i, BROWN)
    c.pts(INK, (x + w - 9, y + h - 6))


def battle_stationara() -> list[str]:
    """Inside a beige case: a drive cage at the right, a dithered shadow and a thin beige trim on top."""
    c = Canvas(W, H)
    c.rect(0, 0, W - 1, H - 1, STEEL)
    for x in range(6, W, 12):                             # screw heads and vent slots on the back plate
        for y in (30, 64, 98):
            c.pts(MIST, (x, y), (x + 1, y))
            c.pts(INK, (x, y + 1), (x + 1, y + 1))
    for y in (40, 46, 52):                                # vent slots, upper middle
        for x in range(150, 214, 8):
            c.rect(x, y, x + 5, y + 1, INK)
            c.rect(x, y + 2, x + 5, y + 2, MIST)
    c.rect(0, 0, W - 1, 5, SAND)                          # beige trim, the accent band
    c.rect(0, 0, W - 1, 0, PAPER)
    c.rect(0, 5, W - 1, 5, BROWN)
    c.rect(0, 6, W - 1, 6, INK)
    c.rect(0, 7, 7, H - 1, MIST)                          # case wall, left
    c.rect(7, 7, 7, H - 1, INK)
    c.rect(1, 7, 1, H - 1, PAPER)
    c.rect(8, 7, 11, H - 1, STEEL)
    fade_right(c, 8, 7, 60, 107, DUSK, 4)
    bays = (("drawer", 22), ("floppy", 22), ("blank", 14), ("floppy", 22))
    y = 12
    c.rect(262, 8, 319, 100, INK)                         # the cage behind the bays
    for kind, h in bays:
        drive_bay(c, 266, y, 52, h, kind)
        y += h + 2
    c.rect(258, 7, 261, 102, MIST)                        # cage rail
    c.rect(258, 7, 258, 102, PAPER)
    c.rect(261, 7, 261, 102, INK)
    for y0, y1, x1, col in ((56, 106, 196, BROWN), (74, 106, 214, DUSK)):   # cables sagging off the cage
        bezier(c, (261, y0), (222, y0 + 52), (x1, y1), col)
    c.rect(0, 108, W - 1, 112, MIST)                      # case floor
    c.rect(0, 108, W - 1, 108, PAPER)
    c.rect(0, 113, W - 1, 113, INK)
    fade_down(c, 8, 114, W - 1, H - 1, DUSK)
    plinth(c, ENEMY_SPOT[0], ENEMY_SPOT[1], 32, 5)
    plinth(c, PLAYER_SPOT[0], PLAYER_SPOT[1], 36, 6)
    return c.rows()


# ------------------------------------------------------------- battle_hardware
def fin_stack(c, x0, y0, x1, y1, step=6) -> None:
    """A heatsink: horizontal aluminium fins, lit on the top edge, with a dusk gap under each."""
    c.rect(x0, y0, x1, y1, INK)
    for y in range(y0 + 2, y1 - 2, step):
        c.rect(x0 + 2, y, x1 - 2, y, PAPER)
        c.rect(x0 + 2, y + 1, x1 - 2, y + 2, MIST)
        c.rect(x0 + 2, y + 3, x1 - 2, y + 3, STEEL)
        c.rect(x0 + 2, y + 4, x1 - 2, y + 4, DUSK)


def radiator(c, x, y, w, h) -> None:
    """A slim radiator: a tank at each end, a core of vertical fins and three coolant tubes across it."""
    c.rect(x, y, x + w - 1, y + h - 1, INK)
    c.rect(x + 1, y + 1, x + 8, y + h - 2, MIST)                          # the tanks
    c.rect(x + w - 9, y + 1, x + w - 2, y + h - 2, MIST)
    c.rect(x + 1, y + 1, x + 1, y + h - 2, PAPER)
    c.rect(x + w - 9, y + 1, x + w - 9, y + h - 2, PAPER)
    c.rect(x + 7, y + 1, x + 8, y + h - 2, STEEL)
    c.rect(x + w - 3, y + 1, x + w - 2, y + h - 2, STEEL)
    for xx in range(x + 10, x + w - 10, 3):                               # the fin core
        c.rect(xx, y + 1, xx, y + h - 2, DUSK)
        c.rect(xx + 1, y + 1, xx + 2, y + h - 2, STEEL)
    for k, yy in enumerate((y + 8, y + h // 2, y + h - 9)):               # tubes with coolant showing in the middle
        c.rect(x + 9, yy, x + w - 10, yy + 3, INK)
        c.rect(x + 9, yy + 1, x + w - 10, yy + 1, MIST)
        c.rect(x + 9, yy + 2, x + w - 10, yy + 2, SKY if k != 1 else STEEL)


def pipe(c, *pts) -> None:
    """A fat coolant tube along axis-aligned legs: ink edge, mist wall, a sky line of coolant on the lit side."""
    legs = list(zip(pts, pts[1:]))
    for grow, col in ((2, INK), (1, MIST)):
        for (x0, y0), (x1, y1) in legs:
            c.rect(min(x0, x1) - grow, min(y0, y1) - grow, max(x0, x1) + grow, max(y0, y1) + grow, col)
    for (x0, y0), (x1, y1) in legs:
        c.rect(min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1), SKY)
    for (x0, y0), (x1, y1) in legs:                                      # the shaded wall, under or right of the coolant
        if y0 == y1:
            c.rect(min(x0, x1) - 1, y0 + 1, max(x0, x1) + 1, y0 + 1, STEEL)
        else:
            c.rect(x0 + 1, min(y0, y1), x0 + 1, max(y0, y1) + 1, STEEL)


def case_fan(c, cx, cy, r) -> None:
    """A case fan seen from the front: square housing, round opening, a hub and seven curved blades."""
    import math
    c.rect(cx - r - 3, cy - r - 3, cx + r + 3, cy + r + 3, INK)
    c.rect(cx - r - 2, cy - r - 2, cx + r + 2, cy + r + 2, MIST)
    c.rect(cx - r - 2, cy - r - 2, cx + r + 2, cy - r - 2, PAPER)
    c.rect(cx - r - 2, cy + r + 2, cx + r + 2, cy + r + 2, STEEL)
    c.rect(cx + r + 2, cy - r - 2, cx + r + 2, cy + r + 2, STEEL)
    c.ellipse(cx, cy, r + 0.5, r + 0.5, INK)
    c.ellipse(cx, cy, r - 0.5, r - 0.5, DUSK)
    for k in range(7):
        a = k * 2 * math.pi / 7
        for i in range(0, 40):
            rr = 4 + i * (r - 6) / 40
            ang = a + rr * 0.09
            x, y = cx + rr * math.cos(ang), cy + rr * math.sin(ang)
            c.px(round(x), round(y), STEEL)
            c.px(round(x + 1), round(y), MIST if i > 12 else STEEL)
    c.ellipse(cx, cy, 4.5, 4.5, INK)
    c.ellipse(cx, cy, 3.3, 3.3, MIST)
    c.px(cx - 1, cy - 1, PAPER)


def battle_hardware() -> list[str]:
    """Inside a gaming rig: a radiator and its tubes at the top left, a graphics card's heatsink stack at the right,
    a band that runs hot orange on the left and cool sky on the right, and the usual floor and plinths."""
    c = Canvas(W, H)
    c.rect(0, 0, W - 1, H - 1, STEEL)
    for x in range(14, W, 24):                                            # screw heads on the back plate
        for y in (66, 100):
            c.pts(MIST, (x, y), (x + 1, y))
            c.pts(INK, (x, y + 1), (x + 1, y + 1))
    for x in range(W):                                                    # the accent band: orange to sky
        col = ORANGE if x < 150 else SKY if x > 170 else (ORANGE if BAYER[(x & 1, 0)] < 2 else SKY)
        c.rect(x, 1, x, 4, col)
    c.rect(0, 0, W - 1, 0, PAPER)
    c.rect(0, 5, W - 1, 5, DUSK)
    c.rect(0, 6, W - 1, 6, INK)
    radiator(c, 10, 14, 128, 40)
    pipe(c, (139, 26), (154, 26), (154, 60), (258, 60))                  # coolant tubes off the right tank to the card
    pipe(c, (139, 42), (146, 42), (146, 72), (258, 72))
    case_fan(c, 118, 86, 14)
    c.rect(262, 8, 319, 102, INK)                                         # the card's heatsink
    fin_stack(c, 262, 8, 319, 102)
    c.rect(258, 7, 261, 102, MIST)                                        # the card bracket
    c.rect(258, 7, 258, 102, PAPER)
    c.rect(261, 7, 261, 102, INK)
    for y in range(74, 102):                                              # the hot end glows
        for x in range(266, 316):
            if BAYER[(x & 1, y & 1)] < (y - 70) // 8 and c.get(x, y) in (MIST, STEEL):
                c.px(x, y, ORANGE)
    c.rect(0, 108, W - 1, 112, MIST)                                      # case floor
    c.rect(0, 108, W - 1, 108, PAPER)
    c.rect(0, 113, W - 1, 113, INK)
    fade_down(c, 0, 114, W - 1, H - 1, DUSK)
    plinth(c, ENEMY_SPOT[0], ENEMY_SPOT[1], 32, 5)
    plinth(c, PLAYER_SPOT[0], PLAYER_SPOT[1], 36, 6)
    return c.rows()


# -------------------------------------------------------------- battle_ovriga
GLYPH_Q = [".###.", "#...#", "...#.", "..#..", ".....", "..#.."]
GLYPH_X = [".#.", ".#.", ".#.", "...", ".#."]


def bubble(c, x, y, w, h, tail, glyph) -> None:
    """A drifting speech bubble: ink edge, paper fill, mist shade below and to the right, a tail toward `tail` (-1 left,
    1 right) and `glyph`: dots, ? or !."""
    c.rect(x + 2, y, x + w - 3, y + h - 1, INK)
    c.rect(x, y + 2, x + w - 1, y + h - 3, INK)
    c.rect(x + 1, y + 1, x + w - 2, y + h - 2, INK)
    c.rect(x + 2, y + 1, x + w - 3, y + h - 2, PAPER)
    c.rect(x + 1, y + 2, x + w - 2, y + h - 3, PAPER)
    c.rect(x + 2, y + h - 3, x + w - 3, y + h - 2, MIST)
    c.rect(x + w - 3, y + 2, x + w - 2, y + h - 3, MIST)
    tx = x + 5 if tail < 0 else x + w - 9
    for k in range(4):
        c.rect(tx + k, y + h - 1 + k, tx + 5 - k, y + h - 1 + k, INK if k == 3 else PAPER)
        c.px(tx + k - 1, y + h - 1 + k, INK)
        c.px(tx + 6 - k, y + h - 1 + k, INK)
    cx, cy = x + w // 2, y + h // 2
    if glyph == "dots":
        for k in (-6, 0, 6):
            c.rect(cx + k - 1, cy, cx + k, cy + 1, INK)
    else:
        rows = GLYPH_Q if glyph == "?" else GLYPH_X
        gw, gh = len(rows[0]), len(rows)
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch == "#":
                    c.px(cx - gw // 2 + i, cy - gh // 2 + j, INK)


def tilted_post(c, cx, cy, w, h, ang, face, edge) -> None:
    """A derailed thread: a post card knocked askew, as a rotated rectangle with a lit edge."""
    import math
    ca, sa = math.cos(ang), math.sin(ang)
    def corner(dx, dy):
        return (cx + dx * ca - dy * sa, cy + dx * sa + dy * ca)
    pts = [corner(-w / 2, -h / 2), corner(w / 2, -h / 2), corner(w / 2, h / 2), corner(-w / 2, h / 2)]
    grown = [corner(-w / 2 - 1, -h / 2 - 1), corner(w / 2 + 1, -h / 2 - 1), corner(w / 2 + 1, h / 2 + 1), corner(-w / 2 - 1, h / 2 + 1)]
    c.poly(grown, INK)
    c.poly(pts, face)
    top = [corner(-w / 2, -h / 2), corner(w / 2, -h / 2), corner(w / 2, -h / 2 + 2), corner(-w / 2, -h / 2 + 2)]
    c.poly(top, edge)
    for k in range(3):                                                    # text lines
        a, b = corner(-w / 2 + 5, -h / 2 + 7 + 4 * k), corner(w / 2 - 6 - 6 * k, -h / 2 + 7 + 4 * k)
        c.line(round(a[0]), round(a[1]), round(b[0]), round(b[1]), STEEL)


def spark(c, x, y, big=False) -> None:
    """A gold twinkle: a plus of gold with a paper heart."""
    c.pts(GOLD, (x, y - 1), (x - 1, y), (x + 1, y), (x, y + 1))
    c.px(x, y, PAPER)
    if big:
        c.pts(GOLD, (x, y - 2), (x, y + 2), (x - 2, y), (x + 2, y))


def battle_ovriga() -> list[str]:
    """A dim off-topic lair: derailed thread pages in the gloom, speech bubbles that drift up with nothing to say and gold
    sparks, under a thin violet band. Dusk dither closes in from the corners, the middle stays steel."""
    c = Canvas(W, H)
    c.rect(0, 0, W - 1, H - 1, STEEL)
    c.rect(0, 0, W - 1, 0, PAPER)                                         # the accent band
    c.rect(0, 1, W - 1, 4, VIOLET)
    c.rect(0, 5, W - 1, 5, DUSK)
    c.rect(0, 6, W - 1, 6, INK)
    fade_right(c, 0, 7, 56, 107, DUSK, 4)                                 # the gloom closes in on the left,
    for x in range(264, W):                                               # on the right
        for y in range(7, 108):
            if BAYER[(x & 1, y & 1)] < (x - 260) // 14:
                c.px(x, y, DUSK)
    tilted_post(c, 50, 34, 56, 28, -0.14, MIST, PAPER)
    tilted_post(c, 150, 84, 48, 28, 0.2, MIST, PAPER)
    tilted_post(c, 296, 70, 54, 32, 0.1, MIST, PAPER)
    tilted_post(c, 170, 24, 52, 24, -0.09, MIST, PAPER)
    bubble(c, 96, 50, 34, 20, -1, "?")
    bubble(c, 276, 20, 24, 18, -1, "!")
    bubble(c, 192, 56, 30, 18, 1, "dots")
    bubble(c, 184, 88, 30, 16, 1, "dots")
    for x, y, big in ((118, 24, True), (212, 40, False), (240, 76, True), (20, 60, False), (104, 30, False), (300, 100, False), (92, 100, False), (230, 100, True)):
        spark(c, x, y, big)
    c.rect(0, 108, W - 1, 112, MIST)                                      # the floor
    c.rect(0, 108, W - 1, 108, PAPER)
    c.rect(0, 113, W - 1, 113, INK)
    fade_down(c, 0, 114, W - 1, H - 1, DUSK)
    plinth(c, ENEMY_SPOT[0], ENEMY_SPOT[1], 32, 5)
    plinth(c, PLAYER_SPOT[0], PLAYER_SPOT[1], 36, 6)
    return c.rows()


ASSETS = [
    Asset("battle_forum", {"bg": [battle_forum()]}),
    Asset("battle_stationara", {"bg": [battle_stationara()]}),
    Asset("battle_hardware", {"bg": [battle_hardware()]}),
    Asset("battle_ovriga", {"bg": [battle_ovriga()]}),
]
