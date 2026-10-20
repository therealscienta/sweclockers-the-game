"""The Moderator (`ov_moderator`, docs/GDD-systems design in /mnt/project-files/moderator/design.md): the optional chaser of
Övriga ämnen's town on the world map. A dark hooded figure with red eyes and a ban hammer, 16x16, four colours: 0 ink (the body),
2 steel (the lit rim of the hood, a ring round the face, belt, hem and the hammer's handle), 3 mist (the hammer head), 8 red (the
eyes). Ink on the dusk and ink grounds of the map would vanish, so the steel is what draws him there.

Frames: `walk_d`, `walk_u`, `walk_r`, `walk_l` (2 each: the robe sits on the ground, then lifts 1 px and the hammer drops 1 px) and
`swing` (the hammer slammed down in front, with the thud). `walk_l` is `walk_r` mirrored, so the build can use it or flip east.
"""
from forge_art.pix import Asset, Canvas, flip_h

INK, STEEL, MIST, RED = "0", "2", "3", "8"


def _hood(c: Canvas, cx: float, cy: float) -> None:
    """An ink hood with a steel crescent on its lit upper left."""
    c.ellipse(cx, cy, 4.4, 5.0, STEEL)
    c.ellipse(cx + 0.55, cy + 0.65, 4.2, 4.8, INK)


def _robe(c: Canvas, top: float, hem: float, cx: float = 8.0, w_top: float = 3.4, w_hem: float = 5.4) -> None:
    c.poly([(cx - w_top, top), (cx + w_top, top), (cx + w_hem, hem + 0.5), (cx - w_hem, hem + 0.5)], INK)


def _hammer(c: Canvas, x: int, drop: int) -> None:
    """An upright ban hammer, `x` the column of its handle: a mist head on a steel handle with an ink shadow."""
    c.rect(x, 6 + drop, x, 13 + drop, STEEL)
    c.rect(x + 1, 6 + drop, x + 1, 13 + drop, INK)
    c.rect(x - 3, 1 + drop, x + 2, 5 + drop, INK)
    c.rect(x - 2, 2 + drop, x + 1, 4 + drop, MIST)
    c.pts(STEEL, (x - 2, 4 + drop), (x + 1, 4 + drop))


def _feet(c: Canvas, lifted: bool, xs=(5, 6, 10, 11)) -> None:
    if not lifted:
        c.pts(INK, *[(x, 15) for x in xs])


def front(lifted: bool) -> list[str]:
    c = Canvas(16, 16)
    b = -1 if lifted else 0
    _robe(c, 9 + b, 14 + b)
    _hood(c, 8.0, 5.2 + b)
    c.ellipse(8.0, 5.7 + b, 2.9, 2.6, STEEL)                   # the face ring
    c.ellipse(8.0, 5.9 + b, 2.1, 1.8, INK)
    c.pts(RED, (7, 5 + b), (9, 5 + b))
    c.rect(5, 9 + b, 6, 9 + b, STEEL)                          # shoulders
    c.rect(10, 9 + b, 11, 9 + b, STEEL)
    c.rect(6, 12 + b, 10, 12 + b, STEEL)                       # belt
    c.px(8, 12 + b, INK)
    c.rect(4, 14 + b, 12, 14 + b, STEEL)                       # hem
    _feet(c, lifted)
    _hammer(c, 2, -b)
    c.px(3, 10 - b, STEEL)                                     # the hand on the handle
    return c.rows()


def back(lifted: bool) -> list[str]:
    c = Canvas(16, 16)
    b = -1 if lifted else 0
    _robe(c, 9 + b, 14 + b)
    _hood(c, 8.0, 5.2 + b)
    c.rect(8, 3 + b, 8, 8 + b, STEEL)                          # the seam down the back of the hood
    c.rect(5, 9 + b, 6, 9 + b, STEEL)
    c.rect(10, 9 + b, 11, 9 + b, STEEL)
    c.rect(6, 12 + b, 10, 12 + b, STEEL)
    c.rect(4, 14 + b, 12, 14 + b, STEEL)
    _feet(c, lifted)
    _hammer(c, 13, -b)
    c.px(12, 10 - b, STEEL)
    return c.rows()


def right(lifted: bool) -> list[str]:
    c = Canvas(16, 16)
    b = -1 if lifted else 0
    _robe(c, 9 + b, 14 + b, 8.5, 3.0, 4.8)
    _hood(c, 8.5, 5.2 + b)
    c.ellipse(10.0, 5.7 + b, 2.4, 2.4, STEEL)                  # the face ring, turned to the right
    c.ellipse(10.4, 5.9 + b, 1.6, 1.6, INK)
    c.px(11, 5 + b, RED)
    c.rect(6, 9 + b, 8, 9 + b, STEEL)
    c.rect(6, 12 + b, 10, 12 + b, STEEL)
    c.rect(5, 14 + b, 12, 14 + b, STEEL)
    _feet(c, lifted, (6, 7, 10, 11))
    _hammer(c, 2, -b)
    c.px(3, 10 - b, STEEL)
    return c.rows()


def swing() -> list[str]:
    """The catch: he leans in, the hammer comes down on the floor beside him and the ground jumps."""
    c = Canvas(16, 16)
    _robe(c, 9, 14, 6.5, 3.4, 5.2)
    _hood(c, 6.5, 5.6)
    c.ellipse(6.5, 6.1, 2.9, 2.6, STEEL)
    c.ellipse(6.5, 6.3, 2.1, 1.8, INK)
    c.pts(RED, (5, 6), (7, 6))
    c.rect(3, 9, 4, 9, STEEL)                                  # shoulders
    c.rect(4, 12, 8, 12, STEEL)                                # belt
    c.rect(2, 14, 10, 14, STEEL)                               # hem
    c.rect(11, 6, 11, 11, STEEL)                               # the handle, held high on the right
    c.rect(12, 6, 12, 11, INK)
    c.pts(STEEL, (10, 9), (9, 10))                             # the arm reaching it
    c.rect(8, 11, 15, 15, INK)                                 # the head, slammed down
    c.rect(9, 12, 14, 14, MIST)
    c.pts(STEEL, (9, 14), (14, 14))
    c.pts(STEEL, (7, 15), (15, 14), (0, 15), (1, 13))          # the thud
    return c.rows()


ov_moderator = Asset("ov_moderator", {
    "walk_d": [front(False), front(True)],
    "walk_u": [back(False), back(True)],
    "walk_r": [right(False), right(True)],
    "walk_l": [flip_h(right(False)), flip_h(right(True))],
    "swing": [swing()],
})

ASSETS = [ov_moderator]
