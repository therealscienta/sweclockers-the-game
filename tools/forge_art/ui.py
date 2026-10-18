"""UI parts, run 3 (docs/ART-BIBLE.md section 7): the dialogue box nine-slice, the speaker tab,
the continue arrow and the menu cursor. Five colours at most. Ink, mist, steel and dusk make the
frame, paper the arrow and cursor, so the parts sit on every area without a colour shift.

Frame look: a forum post card seen from inside. Lit mist rim on the top and left edges, a steel
inner line on the others, a 2 px ink drop shadow to the right and below (the same shadow the wall
tiles throw). Dusk fill is the paper text colour's ground (Art Bible section 1, contrast 11.6).
"""
from forge_art.pix import Asset, Canvas

INK, DUSK, STEEL, MIST, PAPER = "0", "1", "2", "3", "4"


def frame(w: int, h: int, bottom: bool = True) -> Canvas:
    """A framed panel of w x h pixels. The frame itself is w-2 by h-2; the last two columns and rows
    hold the shadow. With `bottom` off (the tab) there is no bottom edge and no shadow below."""
    c = Canvas(w, h)
    xr = w - 3                                           # last column of the frame
    yb = h - 3 if bottom else 10 * h                     # last row of the frame (far off the sprite for the tab)
    for y in range(h):
        for x in range(w):
            if x <= xr and y <= yb:                      # inside the frame
                if x in (0, xr) or y == 0 or y == yb:
                    col = INK
                elif x == 1 or y == 1:
                    col = MIST
                elif x == 2 or y == 2 or x == xr - 1 or y == yb - 1:
                    col = STEEL
                else:
                    col = DUSK
                c.px(x, y, col)
            elif x >= w - 2 and 2 <= y <= (h - 1 if bottom else h - 4):
                c.px(x, y, INK)                          # shadow to the right
            elif bottom and y >= h - 2 and x >= 2:
                c.px(x, y, INK)                          # shadow below
    c.px(0, 0, ".")                                      # knock out three outer corners: slightly rounded
    c.px(xr, 0, ".")
    if bottom:
        c.px(0, yb, ".")
    return c


def dialogue_box() -> list[str]:
    return frame(24, 24).rows()


def nameplate() -> list[str]:
    """24x16: left cap, 8 px middle, right cap. The bottom three rows are plain dusk with the side
    lines running on, so the tab covers the box's top edge (TAB_OVERLAP 3) and the two join up."""
    return frame(24, 16, bottom=False).rows()


ARROW = [
    "........",
    "........",
    "........",
    ".######.",
    "..####..",
    "...##...",
    "........",
    "........",
]
BLANK8 = ["." * 8] * 8


def cursor(x: int) -> list[str]:
    c = Canvas(8, 8)
    for i in range(4):
        c.rect(x + i, i, x + i, 7 - i, PAPER)
    return c.rows()


def arrow() -> list[list[str]]:
    return [[r.replace("#", PAPER) for r in ARROW], BLANK8]


ASSETS = [
    Asset("dialogue_box", {"nine": [dialogue_box()]}),
    Asset("nameplate", {"tab": [nameplate()]}),
    Asset("dialogue_arrow", {"blink": arrow()}),
    Asset("cursor", {"idle": [cursor(1), cursor(2)]}),
]
