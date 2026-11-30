"""The password mini-game (docs/GDD-tech.md section 38, 1.4.0): the art of the admin console of Swec-databasen, drawn here from shapes.

`pw_sprites` is one sheet of 16x16 cells (16 across, 2 down) that the mode's two screens cut their pictures from. Every cell is its own
piece with at most five colours, ink counted, light from the top left, and a cell that is a character or a thing has the 1 px ink outline.
The cells, by index (`PwView.CELL_*` and data/minigames/pw_defences.csv and pw_attackers.csv name them):

   0 Saltkar            1 Hastighetsbegränsare  2 2FA-grind          3 Märkeskontroll   (the four defences)
   4 Brute force-bot    5 Falsk moderator       6 SQL-masken                            (the three attacks)
   7 Crackern, the cracker bot of step 1        8 9 24 25 the database, 2x2 cells (top left, top right, bottom left, bottom right)
  10 a closed padlock  11 an open padlock       12 a lime check      13 a red cross     14 a gold "!"      15 a red "?" (a phished defence)
  16 a hit spark       17 a puff of a kill      18 a cracked 2FA-grind                  19 a bandwidth chip (the credits)

Nothing here is a real company's or a real product's: the cracker is a CRT with a grin, the fake moderator is the hack act's hood and
paper badge, and the database is a stack of steel discs.
"""
from forge_art.pix import Asset, Canvas

DIGITS = {
    "0": ("###", "#.#", "#.#", "#.#", "###"),
    "2": ("###", "..#", "###", "#..", "###"),
    "3": ("###", "..#", "###", "..#", "###"),
}


def _glyph(c: Canvas, ch: str, x: int, y: int, col: str) -> None:
    for j, row in enumerate(DIGITS[ch]):
        for i, v in enumerate(row):
            if v == "#":
                c.px(x + i, y + j, col)


def salt() -> list[str]:
    """Saltkar: a paper shaker with a steel cap full of holes, a mist side and a sky label."""
    c = Canvas(16, 16)
    c.rect(5, 2, 10, 4, "2")
    c.rect(5, 2, 10, 2, "3")
    c.pts("0", (6, 3), (8, 3), (9, 4), (7, 4))
    c.rect(4, 5, 11, 13, "4")
    c.rect(10, 5, 11, 13, "3")
    c.rect(4, 12, 11, 13, "3")
    c.rect(5, 7, 9, 10, "e")
    c.pts("4", (6, 8), (8, 8), (7, 9))
    c.outline("0")
    return c.rows()


def rate() -> list[str]:
    """Hastighetsbegränsare: a speed-limit sign, a red ring round a paper face with a 30 on it."""
    c = Canvas(16, 16)
    c.ellipse(8, 8, 7, 7, "8", shade=lambda nx, ny: "7" if nx + ny > 0.9 else None)
    c.ellipse(8, 8, 5, 5, "4", shade=lambda nx, ny: "3" if nx + ny > 1.0 else None)
    _glyph(c, "3", 4, 5, "0")
    _glyph(c, "0", 8, 5, "0")
    c.outline("0")
    return c.rows()


def gate() -> list[str]:
    """2FA-grind: a navy shield with a sky rim and a paper 2 on it."""
    c = Canvas(16, 16)
    c.poly([(2, 2), (14, 2), (14, 8), (11.5, 12), (8, 15), (4.5, 12), (2, 8)], "d")
    c.rect(2, 2, 13, 2, "e")
    c.rect(2, 2, 2, 8, "e")
    c.rect(13, 3, 13, 8, "0")
    _glyph(c, "2", 6, 5, "4")
    c.outline("0")
    return c.rows()


def gate_cracked() -> list[str]:
    """The shield after the worm and the bots have chewed at it: the same with a crack through it."""
    c = Canvas(16, 16, gate())
    for x, y in ((9, 2), (8, 4), (9, 5), (7, 7), (8, 9), (7, 11), (8, 12)):
        c.px(x, y, "4")
    for x, y in ((6, 4), (10, 7), (6, 9)):
        c.px(x, y, "0")
    return c.rows()


def badge() -> list[str]:
    """Märkeskontroll: a violet moderator badge under a magnifying glass with a sky ring."""
    c = Canvas(16, 16)
    c.rect(1, 6, 11, 14, "f")
    c.rect(1, 6, 11, 6, "e")
    c.rect(3, 9, 9, 10, "4")
    c.rect(3, 12, 6, 12, "4")
    c.outline("0")
    c.ellipse(10, 6, 5, 5, "e", shade=lambda nx, ny: "4" if nx * nx + ny * ny < 0.55 else None)
    c.line(13, 10, 15, 14, "2")
    c.line(14, 10, 15, 13, "2")
    d = Canvas(16, 16, c.rows())
    d.outline("0")
    return d.rows()


def brute() -> list[str]:
    """Brute force-bot: a steel robot head with an antenna, two red eyes, a grille and a gold key in its fist."""
    c = Canvas(16, 16)
    c.rect(3, 4, 12, 12, "2")
    c.rect(3, 4, 12, 4, "3")
    c.rect(3, 4, 3, 12, "3")
    c.rect(4, 6, 6, 7, "8")
    c.rect(9, 6, 11, 7, "8")
    c.rect(5, 10, 10, 10, "0")
    c.pts("0", (6, 9), (8, 9), (10, 9))
    c.line(7, 1, 7, 3, "2")
    c.rect(6, 0, 8, 1, "8")
    c.rect(11, 13, 14, 14, "a")
    c.pts("a", (14, 12), (14, 15))
    c.outline("0")
    return c.rows()


def fake() -> list[str]:
    """Falsk moderator: the hack act's hood and paper badge in miniature: a violet hood, a dark face with two paper eyes and a badge."""
    c = Canvas(16, 16)
    c.poly([(8, 1), (13, 4), (14, 15), (2, 15), (3, 4)], "f")
    c.rect(5, 4, 10, 9, "0")
    c.pts("4", (6, 6), (9, 6))
    c.rect(7, 8, 8, 8, "8")
    c.rect(5, 11, 10, 14, "4")
    c.pts("0", (6, 12), (7, 12), (9, 12), (6, 13), (8, 13), (9, 13))
    c.rect(12, 9, 13, 13, "a")
    c.outline("0")
    return c.rows()


def worm() -> list[str]:
    """SQL-masken: a lime worm in an S with forest shading, two red eyes and a paper quote mark on its back."""
    c = Canvas(16, 16)
    for cx, cy, r in ((4, 12, 3), (8, 11, 3), (11, 8, 3), (8, 5, 3), (5, 3, 3)):
        c.ellipse(cx, cy, r, r, "c", shade=lambda nx, ny: "b" if nx + ny > 0.7 else None)
    c.pts("8", (4, 3), (6, 3))
    c.pts("0", (4, 4), (6, 4))
    c.pts("4", (8, 10), (9, 10), (11, 7), (12, 7))
    c.outline("0")
    return c.rows()


def cracker() -> list[str]:
    """Crackern: a CRT with a lime screen and a toothy grin, steel case, on two stubby legs."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 11, "2")
    c.rect(1, 1, 14, 1, "3")
    c.rect(1, 1, 1, 11, "3")
    c.rect(3, 3, 12, 9, "0")
    c.rect(4, 4, 11, 8, "c")
    c.pts("0", (5, 5), (6, 5), (9, 5), (10, 5))
    c.rect(5, 7, 10, 7, "0")
    c.pts("c", (6, 7), (8, 7), (10, 7))
    c.rect(4, 12, 5, 14, "2")
    c.rect(10, 12, 11, 14, "2")
    c.pts("1", (4, 14), (5, 14), (10, 14), (11, 14))
    c.outline("0")
    return c.rows()


def database() -> list[list[str]]:
    """Swec-databasen: three stacked steel discs with mist tops and ink seams and a lime light on each, 32x32 cut into four cells."""
    c = Canvas(32, 32)
    for top in (3, 12, 21):
        c.rect(3, top + 3, 28, top + 8, "2")
        c.rect(3, top + 3, 4, top + 8, "3")
        c.ellipse(15.5, top + 3, 12.5, 3.5, "3")
        c.rect(23, top + 5, 26, top + 6, "1")
        c.pts("c", (24, top + 5), (25, top + 5))
        c.rect(5, top + 8, 28, top + 8, "1")
    c.outline("0")
    rows = c.rows()
    return [[r[x:x + 16] for r in rows[y:y + 16]] for y, x in ((0, 0), (0, 16), (16, 0), (16, 16))]


def lock(opened: bool) -> list[str]:
    """A gold padlock with a mist shackle, shut or open."""
    c = Canvas(16, 16)
    if opened:
        c.rect(9, 1, 9, 6, "3")
        c.rect(9, 1, 13, 1, "3")
        c.rect(13, 1, 13, 3, "3")
    else:
        c.rect(5, 2, 10, 2, "3")
        c.rect(5, 2, 5, 7, "3")
        c.rect(10, 2, 10, 7, "3")
    c.rect(3, 7, 12, 14, "a")
    c.rect(3, 7, 12, 7, "4")
    c.rect(11, 8, 12, 14, "n")
    c.rect(7, 10, 8, 12, "0")
    c.outline("0")
    return c.rows()


def check() -> list[str]:
    """A lime disc with a paper check mark."""
    c = Canvas(16, 16)
    c.ellipse(8, 8, 7, 7, "c", shade=lambda nx, ny: "b" if nx + ny > 0.8 else None)
    for x, y in ((4, 8), (5, 9), (6, 10), (7, 9), (8, 8), (9, 7), (10, 6), (11, 5)):
        c.px(x, y, "4")
        c.px(x, y + 1, "4")
    c.outline("0")
    return c.rows()


def cross() -> list[str]:
    """A red disc with a paper X."""
    c = Canvas(16, 16)
    c.ellipse(8, 8, 7, 7, "8", shade=lambda nx, ny: "7" if nx + ny > 0.8 else None)
    for i in range(7):
        c.pts("4", (4 + i, 4 + i), (5 + i, 4 + i), (11 - i, 4 + i), (10 - i, 4 + i))
    c.outline("0")
    return c.rows()


def alert() -> list[str]:
    """A gold warning triangle with an ink exclamation mark."""
    c = Canvas(16, 16)
    c.poly([(8, 1), (15, 14), (1, 14)], "a")
    c.rect(1, 14, 14, 14, "n")
    c.rect(7, 5, 8, 10, "0")
    c.rect(7, 12, 8, 12, "0")
    c.outline("0")
    return c.rows()


def phished() -> list[str]:
    """A red speech bubble with a paper question mark: a defence the fake moderator asked for its password."""
    c = Canvas(16, 16)
    c.rect(2, 2, 13, 10, "8")
    c.rect(2, 2, 13, 2, "9")
    c.pts("8", (4, 11), (5, 11), (4, 12), (3, 13))
    c.rect(11, 3, 13, 10, "7")
    c.pts("4", (6, 4), (7, 4), (8, 4), (8, 5), (7, 6), (7, 8))
    c.outline("0")
    return c.rows()


def spark() -> list[str]:
    """A hit: a paper star with sky arms, no outline."""
    c = Canvas(16, 16)
    for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        c.px(7 + dx, 7 + dy, "4")
    for i in range(1, 6):
        col = "4" if i < 3 else "e"
        c.pts(col, (7 - i, 7), (8 + i, 7), (7, 7 - i), (7, 8 + i), (8 + i, 8), (7 - i, 8), (8, 7 - i), (8, 8 + i))
    c.pts("e", (4, 4), (11, 4), (4, 11), (11, 11), (5, 5), (10, 5), (5, 10), (10, 10))
    return c.rows()


def puff() -> list[str]:
    """The end of an attacker: three paper and mist puffs, no outline."""
    c = Canvas(16, 16)
    for cx, cy, r, col in ((6, 9, 4, "3"), (10, 8, 4, "3"), (8, 5, 3, "3"), (6, 9, 2.5, "4"), (10, 8, 2.5, "4"), (8, 5, 1.5, "4")):
        c.ellipse(cx, cy, r, r, col)
    return c.rows()


def chip() -> list[str]:
    """A bandwidth chip, the credits of the defence: a gold square with legs, an ochre side and an ink B."""
    c = Canvas(16, 16)
    c.rect(4, 4, 11, 11, "a")
    c.rect(4, 11, 11, 11, "n")
    c.rect(11, 4, 11, 11, "n")
    for i in (5, 7, 9):
        c.pts("4", (i, 3), (i, 12))
        c.pts("4", (3, i), (12, i))
    c.rect(6, 6, 6, 9, "0")
    c.rect(6, 6, 8, 6, "0")
    c.rect(6, 8, 8, 8, "0")
    c.rect(6, 9, 8, 9, "0")
    c.px(9, 7, "0")
    c.px(9, 9, "0")
    c.outline("0")
    return c.rows()


def blank() -> list[str]:
    return Canvas(16, 16).rows()


def sheet() -> list[list[str]]:
    """The 32 cells in reading order (16 across, 2 down)."""
    db = database()
    cells = [blank() for _ in range(32)]
    for i, f in enumerate((salt(), rate(), gate(), badge(), brute(), fake(), worm(), cracker(), db[0], db[1], lock(False), lock(True), check(), cross(),
                           alert(), phished(), spark(), puff(), gate_cracked(), chip())):
        cells[i] = f
    cells[24], cells[25] = db[2], db[3]
    return cells


ASSETS = [
    Asset("pw_sprites", {"tiles": sheet()}),
]
