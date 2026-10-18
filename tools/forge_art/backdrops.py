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


ASSETS = [
    Asset("battle_forum", {"bg": [battle_forum()]}),
    Asset("battle_stationara", {"bg": [battle_stationara()]}),
]
