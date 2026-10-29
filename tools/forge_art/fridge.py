"""Fridge Doom (docs/GDD-tech.md section 36): the art of the shooter on Kylskåpet's door screen, drawn here from shapes.

`md_walls` is the wall sheet the raycaster cuts its slices from, one 16x16 cell a wall glyph of
data/minigames/doom_walls.csv, in this order: the enamel of the Vitvaror thread (1), brushed steel (2),
freezer frost (3), enamel with a note pinned to it (4), a door (D), the locked door Modkortet opens (L),
the secret wall (S, the enamel with a hairline crack) and the LÖST switch (X). Tiles have no outline and
five colours a cell, light from the top left. `md_cannon` is Isbitskanonen, the ice cube cannon the
player holds at the bottom of the screen (64x48, idle and a fire frame with a frost burst), and the three
16x16 icons are the pickups of the page that the game had no icon for: a kanelbulle, a box of ice
cubes (Isbitar) and Modkortet. Nothing here is from Doom: the walls are a fridge's, the weapon is an
ice dispenser and the pickups are fika and a moderator's keycard.
"""
from forge_art.pix import Asset, Canvas


def _enamel(c: Canvas) -> None:
    """The white panel of a fridge: cloud with a lit top and left, a mist bottom and right, the door seam and a vent."""
    c.rect(0, 0, 15, 15, "i")
    c.rect(0, 0, 15, 0, "4")
    c.rect(0, 0, 0, 15, "4")
    c.rect(1, 15, 15, 15, "3")
    c.rect(15, 1, 15, 15, "3")
    c.rect(1, 7, 14, 7, "h")                             # the seam between two panels
    c.rect(1, 8, 14, 8, "4")
    for x in range(3, 13, 3):                            # the vent at the foot
        c.rect(x, 12, x + 1, 12, "h")


def wall_enamel() -> list[str]:
    c = Canvas(16, 16)
    _enamel(c)
    return c.rows()


def wall_steel() -> list[str]:
    """Brushed steel: pewter with lighter and darker streaks and four rivets."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "h")
    c.rect(0, 0, 15, 0, "3")
    c.rect(0, 0, 0, 15, "3")
    c.rect(1, 15, 15, 15, "g")
    c.rect(15, 1, 15, 15, "g")
    for x, y0, y1, col in ((4, 2, 6, "3"), (4, 9, 12, "3"), (8, 3, 10, "2"), (11, 5, 13, "3"), (6, 11, 13, "2")):
        c.rect(x, y0, x, y1, col)
    c.pts("2", (2, 2), (13, 2), (2, 13), (13, 13))
    return c.rows()


def wall_frost() -> list[str]:
    """The freezer: ice with sky frost lines, two paper sparkles and an azure foot."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "t")
    c.rect(1, 15, 15, 15, "s")
    c.rect(15, 1, 15, 15, "e")
    for x0, y0, x1, y1 in ((1, 4, 5, 0), (6, 9, 12, 3), (2, 13, 7, 8), (10, 14, 14, 10)):
        c.line(x0, y0, x1, y1, "e")
    for x, y in ((4, 6), (12, 8)):                       # sparkles: little crosses
        c.pts("4", (x, y), (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
    return c.rows()


def wall_note() -> list[str]:
    """The enamel with a gold note pinned to it, two lines of ink writing and a red pin: a post on the thread's wall."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "i")
    c.rect(1, 15, 15, 15, "3")
    c.rect(15, 1, 15, 15, "3")
    c.rect(4, 3, 11, 11, "a")
    c.rect(5, 12, 12, 12, "3")                           # its shadow
    c.rect(12, 4, 12, 12, "3")
    for y, x1 in ((6, 10), (8, 9), (10, 10)):
        c.rect(5, y, x1, y, "0")
    c.pts("8", (7, 3), (8, 3), (7, 4))                   # the pin
    return c.rows()


def door() -> list[str]:
    """A steel door with a frame, a vertical handle and the line where it meets the floor."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "h")
    c.rect(0, 0, 15, 1, "2")
    c.rect(0, 0, 1, 15, "2")
    c.rect(14, 0, 15, 15, "2")
    c.rect(2, 5, 13, 5, "g")                             # two panel lines
    c.rect(2, 11, 13, 11, "g")
    c.rect(11, 6, 11, 10, "3")                           # the handle and its shadow
    c.rect(12, 6, 12, 10, "g")
    c.rect(2, 2, 13, 2, "3")
    return c.rows()


def door_locked() -> list[str]:
    """The door with a violet moderator band and a card reader with a gold light: Modkortet opens it."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "h")
    c.rect(0, 0, 15, 1, "2")
    c.rect(0, 0, 1, 15, "2")
    c.rect(14, 0, 15, 15, "2")
    c.rect(2, 5, 13, 7, "f")                             # the band
    c.rect(9, 9, 12, 13, "0")                            # the reader, its slot and its light
    c.rect(10, 11, 11, 11, "2")
    c.px(10, 10, "a")
    return c.rows()


def wall_secret() -> list[str]:
    """The enamel with a hairline crack: the wall that sinks when it is walked into."""
    c = Canvas(16, 16)
    _enamel(c)
    for x, y in ((10, 1), (10, 2), (9, 3), (9, 4), (10, 5), (11, 6)):
        c.px(x, y, "h")
    return c.rows()


def switch() -> list[str]:
    """The LÖST switch: a dusk panel with an ink border and a big lime button with a paper check mark on it."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "1")
    c.rect(0, 0, 15, 0, "0")
    c.rect(0, 15, 15, 15, "0")
    c.rect(0, 0, 0, 15, "0")
    c.rect(15, 0, 15, 15, "0")
    c.ellipse(8, 8, 5, 5, "c", shade=lambda nx, ny: "b" if nx + ny > 0.6 else None)
    for x, y in ((5, 8), (6, 9), (7, 10), (8, 9), (9, 8), (10, 7), (11, 6)):
        c.px(x, y, "4")
    return c.rows()


def cannon(firing: bool) -> list[str]:
    """Isbitskanonen from behind: a paper ice dispenser with a dusk window full of ice cubes, a steel nozzle up the middle and
    Swec-gubben's hands on its sides. Firing, a sky and paper frost burst stands over the nozzle. Colours: 0 ink, 1 dusk, 2 steel,
    3 mist, 4 paper, 5 brown, 6 sand, d navy, e sky."""
    c = Canvas(64, 48)
    c.poly([(19, 24), (45, 24), (53, 48), (11, 48)], "4")   # the body, wider at the bottom
    c.poly([(40, 24), (45, 24), (53, 48), (46, 48)], "3")   # its shaded right side
    c.rect(24, 30, 40, 41, "1")                          # the window
    for x, y in ((26, 36), (31, 33), (35, 37)):          # ice cubes behind it
        c.rect(x, y, x + 3, y + 3, "e")
        c.px(x, y, "4")
    c.rect(28, 10, 36, 24, "2")                          # the nozzle
    c.rect(28, 10, 29, 24, "3")
    c.rect(29, 10, 35, 11, "d")                          # its mouth
    for cx in (12, 52):                                  # the hands
        c.ellipse(cx, 38, 6, 6, "6", shade=lambda nx, ny: "5" if ny > 0.35 else None)
    c.outline("0")
    if firing:
        burst = Canvas(64, 48)
        burst.ellipse(32.5, 5, 8, 5, "e")
        burst.ellipse(32.5, 5, 4, 3, "4")
        burst.pts("4", (22, 2), (43, 2), (25, 8), (40, 8), (32, 0))
        for y, row in enumerate(burst.rows()):
            for x, ch in enumerate(row):
                if ch != "." and c.get(x, y) == ".":
                    c.px(x, y, ch)
    return c.rows()


def kanelbulle() -> list[str]:
    """A cinnamon bun: a sand swirl with a brown spiral and paper pearl sugar."""
    c = Canvas(16, 16)
    c.ellipse(8, 9, 6.5, 5, "6")
    for x, y in ((8, 9), (9, 9), (9, 8), (8, 7), (7, 7), (6, 8), (6, 9), (6, 10), (7, 11), (9, 11), (10, 11), (11, 10), (11, 9),
                 (11, 8), (11, 7)):
        c.px(x, y, "5")
    c.pts("4", (5, 6), (10, 6), (4, 10), (8, 12), (12, 11))
    c.outline("0")
    return c.rows()


def isbitar() -> list[str]:
    """Three ice cubes in a pile: sky with a paper corner and a navy side."""
    c = Canvas(16, 16)
    for x, y in ((2, 8), (8, 8), (5, 3)):
        c.rect(x, y, x + 5, y + 5, "e")
        c.rect(x + 5, y + 1, x + 5, y + 5, "d")
        c.rect(x + 1, y + 5, x + 5, y + 5, "d")
        c.pts("4", (x, y), (x + 1, y), (x, y + 1))
    c.outline("0")
    return c.rows()


def modkortet() -> list[str]:
    """Modkortet: a violet keycard with a paper name strip and a gold chip."""
    c = Canvas(16, 16)
    c.rect(2, 4, 13, 12, "f")
    c.rect(4, 9, 11, 10, "4")
    c.rect(4, 5, 6, 7, "a")
    c.outline("0")
    return c.rows()


ASSETS = [
    Asset("md_walls", {"tiles": [wall_enamel(), wall_steel(), wall_frost(), wall_note(), door(), door_locked(), wall_secret(), switch()]}),
    Asset("md_cannon", {"idle": [cannon(False)], "fire": [cannon(True)]}),
    Asset("md_kanelbulle", {"icon": [kanelbulle()]}),
    Asset("md_isbitar", {"icon": [isbitar()]}),
    Asset("md_modkortet", {"icon": [modkortet()]}),
]
