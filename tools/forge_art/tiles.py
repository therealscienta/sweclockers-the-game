"""Overworld tile masters (docs/ART-BIBLE.md sections 1, 2 and 5).

Tiles are drawn once in slot letters and baked per area by `forge.py`:
F floor, S speck, W wall, R rim, A accent, H accent shade. Digits are literal
palette colours (0 ink, 4 paper). Budget: five colours per tile.

Wall autotile index = N*1 + E*2 + S*4 + W*8, where a bit is set when that
neighbour is solid (wall, door, or outside the room). Slot order in the
overworld tileset: 0-15 wall, 16-19 floor, 20-27 doors.
"""
from forge_art.pix import Asset, Canvas, grid, paste

N, E, S, W = 1, 2, 4, 8


def wall(mask: int) -> list[str]:
    """One wall tile: lit rim (R) on the N and W edges, a 2 px ink shadow on
    the S and E edges, an accent pinstripe (A) 3 px inside every open edge."""
    open_n, open_e = not mask & N, not mask & E
    open_s, open_w = not mask & S, not mask & W
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "W")
    if open_n: c.rect(0, 2, 15, 2, "A")
    if open_w: c.rect(2, 0, 2, 15, "A")
    if open_s: c.rect(0, 13, 15, 13, "A")
    if open_e: c.rect(13, 0, 13, 15, "A")
    if open_n: c.rect(0, 1, 15, 1, "R")
    if open_w: c.rect(1, 0, 1, 15, "R")
    if open_s: c.rect(0, 14, 15, 15, "0")
    if open_e: c.rect(14, 0, 15, 15, "0")
    if open_n: c.rect(0, 0, 15, 0, "0")
    if open_w: c.rect(0, 0, 0, 15, "0")
    # every tile is a post card: lit top and left, ink bottom and right
    for i in range(3, 13):
        if c.get(i, 3) == "W": c.px(i, 3, "R")
        if c.get(3, i) == "W": c.px(3, i, "R")
        if c.get(i, 12) == "W" and i > 3: c.px(i, 12, "0")
        if c.get(12, i) == "W" and i > 3: c.px(12, i, "0")
    return c.rows()


WALL = [wall(m) for m in range(16)]


def floor(specks: list[tuple[int, int]]) -> list[str]:
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "F")
    for x, y in specks:
        c.px(x, y, "S")
    return c.rows()


# Sparse specks, a few of them two pixels wide, different on every variant.
FLOOR = [
    floor([(2, 3), (10, 1), (6, 8), (13, 11), (3, 13)]),
    floor([(5, 2), (12, 5), (1, 9), (8, 12), (9, 13), (14, 14)]),
    floor([(1, 1), (2, 1), (9, 6), (4, 11), (13, 9)]),
    floor([(7, 4), (14, 2), (3, 7), (4, 7), (10, 13)]),
]

ARROW_R = grid("""
....4..
444444.
4444444
444444.
....4..
""")
ARROW_U = grid("""
..4..
.444.
44444
..4..
""")
TEXT = grid("""
44.4.44
4..4.4.
4..4.44
""")


def _flip_h(g): return [r[::-1] for r in g]
def _flip_v(g): return g[::-1]


def pager(direction: str, frame: int) -> list[str]:
    """Pager-button door in a side wall. An ink button with a rim border that
    flashes to the accent colour, and a chunky arrow that nudges 1 px toward
    the exit. direction e: east wall, w: west wall (the open edge faces the floor)."""
    east = direction == "e"
    c = Canvas(16, 16, wall(N | E | S) if east else wall(N | S | W))
    x0 = 4 if east else 1
    c.rect(x0, 3, x0 + 10, 12, "R" if frame == 0 else "A")
    c.rect(x0 + 1, 4, x0 + 9, 11, "0")
    arrow = ARROW_R if east else _flip_h(ARROW_R)
    c.stamp(arrow, x0 + 2 + (frame if east else -frame), 6)
    return c.rows()


def link(direction: str, frame: int) -> list[str]:
    """Section-link door in a top or bottom wall: an ink button holding an
    underlined link and an arrow toward the exit. n: top wall, s: bottom wall."""
    north = direction == "n"
    c = Canvas(16, 16, wall(N | E | W) if north else wall(E | S | W))
    y0 = 1 if north else 3
    c.rect(2, y0, 13, y0 + 11, "R" if frame == 0 else "A")
    c.rect(3, y0 + 1, 12, y0 + 10, "0")
    if north:
        c.stamp(ARROW_U, 5, y0 + 2 - frame)          # arrow on top, nudges up
        ty = y0 + 7
    else:
        c.stamp(_flip_v(ARROW_U), 5, y0 + 6 + frame)  # arrow below, nudges down
        ty = y0 + 2
    c.stamp(TEXT, 4, ty)
    c.rect(4, ty + 3, 11, ty + 3, "A")                # the underline
    return c.rows()


# ------------------------------------------------- props shared by every area
# Overlays and objects keep a transparent background, so the floor shows through.
# Light fills carry them over the dark floors; slot letters recolour per area.

def lock() -> list[str]:
    """Padlock with a chain across the whole tile, drawn over a closed door."""
    c = Canvas(16, 16)
    for x in range(16):                                  # chain: two rows of links
        c.px(x, 7, "0")
        c.px(x, 10, "0")
        c.px(x, 8, "3" if x % 4 < 3 else "2")
        c.px(x, 9, "2" if x % 4 < 3 else "3")
    c.ellipse(8, 6.5, 3.6, 4.4, "3")                     # shackle
    c.ellipse(8, 7.2, 1.7, 2.8, ".")
    c.outline("0")
    c.rect(4, 8, 11, 14, "0")                            # body, ink edge then gold
    c.rect(5, 9, 10, 13, "a")
    c.rect(9, 10, 10, 13, "9")
    c.rect(5, 13, 9, 13, "9")
    c.rect(7, 10, 8, 11, "0")                            # keyhole
    c.rect(7, 12, 8, 12, "0")
    return c.rows()


def pickup_base(frame: int) -> list[str]:
    """Oval shadow under a floating pickup. When the icon bobs up the shadow
    shrinks and softens: frame 0 icon high, frame 1 icon low."""
    c = Canvas(16, 16)
    if frame == 0:
        c.ellipse(8, 12.5, 4.5, 1.7, "S")
    else:
        c.ellipse(8, 12.5, 5.6, 2.2, "S")
        c.ellipse(8, 12.5, 3.2, 1.0, "H")
    return c.rows()


def kaffemaskin(frame: int) -> list[str]:
    """Drip coffee maker: mist tower and head, a glass pot of coffee on the
    base with a lime ready light, and a steam curl that sways between frames."""
    c = Canvas(16, 16)
    c.rect(2, 2, 10, 4, "3")                             # head
    c.rect(2, 2, 10, 2, "4")
    c.rect(2, 5, 5, 12, "3")                             # tower
    c.rect(2, 3, 2, 12, "4")
    c.rect(8, 5, 9, 5, "0")                              # nozzle
    c.rect(2, 13, 14, 14, "0")                           # base
    c.rect(2, 13, 14, 13, "3")
    c.pts("c", (4, 14), (5, 14))                         # ready light
    c.rect(8, 7, 13, 12, "0")                            # pot
    c.rect(9, 8, 12, 9, "4")
    c.rect(9, 10, 12, 11, "5")
    c.pts("0", (14, 8), (14, 9), (14, 10))               # handle
    steam = [(11, 5), (12, 4), (11, 3), (12, 2), (11, 1)] if frame == 0 else \
            [(12, 5), (11, 4), (12, 3), (11, 2), (12, 1)]
    c.pts("4", *steam)
    return c.rows()


def board_news(frame: int) -> list[str]:
    """News board: a framed article card with a picture, headline bars and a
    new-post dot that blinks (red, on in frame 0)."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 14, "R")
    c.rect(2, 2, 14, 14, "A")
    c.rect(3, 3, 13, 13, "4")
    c.rect(4, 4, 7, 7, "0")                              # picture
    c.pts("4", (5, 5))
    c.rect(9, 4, 12, 4, "0")                             # headline
    c.rect(9, 6, 12, 6, "0")
    c.rect(4, 9, 12, 9, "0")                             # body copy
    c.rect(4, 11, 10, 11, "0")
    if frame == 0:
        c.rect(11, 11, 12, 12, "8")
    return c.rows()


QMARK = grid("""
000
..0
.0.
...
.0.
""")


def board_help(frame: int) -> list[str]:
    """Help post: a post card with a gold question bubble that bobs 1 px."""
    c = Canvas(16, 16)
    c.rect(1, 9, 14, 15, "R")
    c.rect(2, 10, 14, 15, "A")
    c.rect(3, 11, 13, 14, "4")
    c.rect(4, 12, 12, 12, "0")
    c.rect(4, 14, 9, 14, "0")
    y = frame
    c.rect(4, 0 + y, 10, 8 + y, "0")                     # bubble
    c.rect(5, 1 + y, 9, 7 + y, "a")
    c.pts("0", (6, 9 + y), (7, 9 + y))                   # tail
    c.stamp(QMARK, 6, 2 + y)
    return c.rows()


ASSETS = [
    Asset("ov_wall", {"auto": WALL}),
    Asset("ov_floor", {"v": FLOOR}),
    Asset("ov_door_pager", {"e": [pager("e", 0), pager("e", 1)], "w": [pager("w", 0), pager("w", 1)]}),
    Asset("ov_door_link", {"n": [link("n", 0), link("n", 1)], "s": [link("s", 0), link("s", 1)]}),
    Asset("ov_lock", {"idle": [lock()]}),
    Asset("ov_pickup_base", {"bob": [pickup_base(0), pickup_base(1)]}),
    Asset("ov_kaffemaskin", {"idle": [kaffemaskin(0), kaffemaskin(1)]}),
    Asset("ov_board_news", {"idle": [board_news(0), board_news(1)]}),
    Asset("ov_board_help", {"idle": [board_help(0), board_help(1)]}),
]
