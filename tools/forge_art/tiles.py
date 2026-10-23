"""Overworld tile masters (docs/ART-BIBLE.md sections 1, 2 and 5).

Tiles are drawn once in slot letters and baked per area by `forge.py`:
F floor, S speck, W wall, R rim, A accent, H accent shade. Digits are literal
palette colours (0 ink, 4 paper). Budget: five colours per tile, eight for the
interactables (the coffee corner and the boards), which are things in the room.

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


# The interactables of a thread (23 Oct, the physical forum, docs/ART-BIBLE.md section 12.9): things that stand on the floor in the same
# 3/4 view, light and ink outline as the furniture kit, in fixed colours (no slot letters, so they look the same in every area), eight
# colours a frame like a kit cell (`forge.py`, OBJECT_BUDGET). The pickup base and the padlock above are left as they were.

def kaffemaskin(frame: int) -> list[str]:
    """A coffee corner: an oak cabinet with a steel drip machine on it, its glass pot of coffee, a lime ready light, a paper mug and a
    steam curl (no outline) that sways between the two frames."""
    c = Canvas(16, 16)
    c.rect(1, 10, 14, 15, "5")                           # cabinet: oak top, brown front, a door line and two knobs
    c.rect(1, 10, 14, 11, "k")
    c.rect(1, 10, 14, 10, "l")
    c.rect(7, 12, 7, 15, "0")
    c.pts("k", (5, 13), (9, 13))
    c.rect(2, 1, 9, 9, "2")                              # machine: steel, lit top and left edge
    c.rect(2, 1, 9, 2, "i")
    c.rect(2, 3, 2, 9, "i")
    c.rect(4, 4, 8, 4, "0")                              # the brew head
    c.rect(4, 5, 8, 9, "i")                              # the glass pot
    c.rect(4, 7, 8, 9, "5")                              # coffee in it
    c.px(5, 6, "4")
    c.px(3, 6, "c")                                      # ready light
    c.rect(11, 7, 13, 9, "4")                            # a mug
    c.px(14, 8, "4")
    c.outline("0")
    steam = [(12, 5), (11, 4), (12, 3), (13, 2)] if frame == 0 else [(12, 5), (13, 4), (12, 3), (11, 2)]
    c.pts("4", *steam)
    return c.rows()


def board_news(frame: int) -> list[str]:
    """The news board: a notice board on two legs, an oak frame round the paper, a red masthead with a title line, a picture (a sky with
    a cloud) and the lines of two articles, and a new-post dot that blinks (gold, on in frame 0)."""
    c = Canvas(16, 16)
    c.rect(3, 12, 3, 15, "5")                            # legs
    c.rect(12, 12, 12, 15, "5")
    c.rect(1, 1, 14, 12, "k")                            # frame
    c.rect(2, 2, 13, 11, "4")                            # paper
    c.rect(2, 2, 13, 3, "8")                             # masthead
    c.rect(4, 3, 9, 3, "4")
    c.rect(3, 5, 6, 8, "e")                              # picture
    c.pts("4", (4, 6), (5, 6), (5, 5))
    for y in (5, 7, 9):
        c.rect(8, y, 12, y, "2")
    c.rect(3, 10, 7, 10, "2")
    if frame == 0:
        c.px(12, 3, "a")
    c.outline("0")
    return c.rows()


QMARK = grid("""
.ddd.
d...d
....d
..dd.
..d..
.....
..d..
""")


def board_help(frame: int) -> list[str]:
    """The help post: a flip chart on a walnut easel, a big navy question mark on its paper, the sheet's curl in cloud; the mark nudges
    up 1 px in frame 1."""
    c = Canvas(16, 16)
    c.rect(3, 11, 3, 15, "j")                            # easel legs
    c.rect(12, 11, 12, 15, "j")
    c.rect(7, 12, 8, 14, "j")
    c.rect(2, 1, 13, 11, "4")                            # the pad
    c.rect(2, 1, 13, 1, "2")                             # its clip
    c.rect(11, 2, 13, 11, "i")                           # the curl of the sheet
    c.rect(2, 11, 13, 11, "i")
    c.stamp(QMARK, 5, 2 - frame)
    c.outline("0")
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
