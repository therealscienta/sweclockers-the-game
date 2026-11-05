"""The Moderator (`ov_moderator`, docs/GDD-systems design in /mnt/project-files/moderator/design.md): the optional chaser of
Övriga ämnen's town on the world map. A dark hooded figure with red eyes and a ban hammer, 16x24 like every other overworld
character since the cohesion pass of 23 Oct (he was the last 16x16 one), four colours: 0 ink (the cowl and robe), 2 steel (the
lit rim, the ring round the face, the cord belt and the hammer's handle), 3 mist (the hammer head), 8 red (the eyes). Ink on the
dusk and ink grounds of the map would vanish, so the steel rim is what draws him there: every ink pixel of his body whose left
or upper neighbour is empty turns steel, the light from the top left of docs/ART-BIBLE.md section 1.

He stands on the 16x24 skeleton of docs/ART-BIBLE.md section 12.2: the cowl on rows 0 to 11, the robe on rows 11 to 22, the feet
on row 23. Frames: `walk_d`, `walk_u`, `walk_r`, `walk_l` (2 each: the robe sits on the ground, then lifts 1 px and the hammer
drops 1 px) and `swing` (the hammer slammed down in front, with the thud). `walk_l` is `walk_r` mirrored, so the build can use it
or flip east. `idle` (the front and a blink) is his stand as a person in a thread (`Art.npc`), where the hack act of 1.4.0 hides him.
The fake moderators of that act are these frames in other colours (hackers.py).
"""
from forge_art.pix import Asset, Canvas, flip_h

INK, STEEL, MIST, RED = "0", "2", "3", "8"
H = 24


def _rim(c: Canvas) -> None:
    """Steel on every ink pixel whose left or upper neighbour is empty: his lit edge."""
    edge = [(x, y) for y in range(c.h) for x in range(c.w)
            if c.get(x, y) == INK and (c.get(x - 1, y) == "." or c.get(x, y - 1) == ".")]
    c.pts(STEEL, *edge)


def _body(c: Canvas, cx: float, b: int, turn: float = 0.0) -> None:
    """The cowl (a pointed hood, rows 0 to 11, its tip moved by `turn` when he faces east) and the robe (rows 11 to 22), in ink."""
    c.poly([(cx - 0.6 + turn, 0.0 + b), (cx + 1.4 + turn, 0.0 + b), (cx + 5.6, 5.0 + b), (cx + 5.8, 11.5 + b),
            (cx - 5.6, 11.5 + b), (cx - 5.4, 5.0 + b)], INK)
    c.ellipse(cx, 6.2 + b, 5.6, 5.6, INK)
    c.poly([(cx - 4.4, 11.0 + b), (cx + 4.4, 11.0 + b), (cx + 6.2, 23.0 + b), (cx - 6.2, 23.0 + b)], INK)


def _face(c: Canvas, fx: float, b: int, eyes: tuple[int, ...]) -> None:
    """The steel ring of the face opening, dark inside, and the red eyes (two rows tall, at the columns `eyes`)."""
    c.ellipse(fx, 7.4 + b, 3.3, 3.0, STEEL)
    c.ellipse(fx + 0.3, 7.7 + b, 2.6, 2.3, INK)
    c.pts(RED, *[(x, y + b) for x in eyes for y in (7, 8)])


def _hammer(c: Canvas, x: int, drop: int) -> None:
    """An upright ban hammer, `x` the column of its handle: a mist head on a steel handle with an ink shadow."""
    c.rect(x, 9 + drop, x, 20 + drop, STEEL)
    c.rect(x + 1, 9 + drop, x + 1, 20 + drop, INK)
    c.rect(x - 2, 3 + drop, x + 2, 9 + drop, INK)
    c.rect(x - 1, 4 + drop, x + 1, 8 + drop, MIST)


def _feet(c: Canvas, lifted: bool, xs: tuple[int, ...]) -> None:
    if not lifted:
        c.pts(INK, *[(x, 23) for x in xs])


def front(lifted: bool) -> list[str]:
    c = Canvas(16, H)
    b = -1 if lifted else 0
    _body(c, 7.5, b)
    _rim(c)
    _face(c, 7.5, b, (6, 9))
    c.rect(4, 16 + b, 11, 16 + b, STEEL)                      # the cord belt and its knot
    c.px(8, 17 + b, STEEL)
    _feet(c, lifted, (5, 6, 9, 10))
    _hammer(c, 14, -b)
    c.pts(STEEL, (12, 15 - b), (13, 15 - b))                  # the hand on the handle
    return c.rows()


def back(lifted: bool) -> list[str]:
    c = Canvas(16, H)
    b = -1 if lifted else 0
    _body(c, 7.5, b)
    _rim(c)
    c.rect(7, 2 + b, 7, 11 + b, STEEL)                        # the seam down the back of the cowl
    c.rect(4, 16 + b, 11, 16 + b, STEEL)
    _feet(c, lifted, (5, 6, 9, 10))
    _hammer(c, 1, -b)
    c.pts(STEEL, (2, 15 - b), (3, 15 - b))
    return c.rows()


def right(lifted: bool) -> list[str]:
    c = Canvas(16, H)
    b = -1 if lifted else 0
    _body(c, 7.0, b, turn=1.0)
    _rim(c)
    _face(c, 9.6, b, (11,))
    c.rect(4, 16 + b, 10, 16 + b, STEEL)
    _feet(c, lifted, (4, 5, 9, 10))
    _hammer(c, 14, -b)
    c.pts(STEEL, (12, 15 - b), (13, 15 - b))
    return c.rows()


def swing() -> list[str]:
    """The catch: he leans in, the hammer comes down on the floor in front of him and the ground jumps."""
    c = Canvas(16, H)
    _body(c, 6.0, 1)
    _rim(c)
    _face(c, 6.6, 1, (5, 8))
    c.rect(2, 17, 9, 17, STEEL)
    c.line(10, 14, 12, 16, STEEL)                             # the arm and the handle, swung down to the right
    c.line(12, 16, 13, 18, STEEL)
    c.rect(11, 18, 15, 23, INK)                               # the head, slammed down
    c.rect(12, 19, 14, 22, MIST)
    c.pts(STEEL, (10, 23), (15, 17), (0, 23))                 # the thud
    return c.rows()


def blink() -> list[str]:
    """The front frame with the eyes shut, the second frame of his idle (1.4.0: he stands in S1 as a person of the hack act)."""
    return [row.replace("8", "0") for row in front(False)]


ov_moderator = Asset("ov_moderator", {
    "idle": [front(False), blink()],
    "walk_d": [front(False), front(True)],
    "walk_u": [back(False), back(True)],
    "walk_r": [right(False), right(True)],
    "walk_l": [flip_h(right(False)), flip_h(right(True))],
    "swing": [swing()],
})

ASSETS = [ov_moderator]
