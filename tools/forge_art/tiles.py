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
# Since the sci-fi towns (23 Oct, Dennis: each area's interiors take their town's look) they are drawn in a neutral sci-fi look that
# stands in every town: slate housings lit pewter, with the azure frame, navy screen and sky and ice light of the map's door sign
# (`tilesets_map.sign_door`), so a terminal in a thread and the sign at its door are one family.

def kaffemaskin(frame: int) -> list[str]:
    """The coffee station: a steel dispenser pod lit cloud on its top and left and shaded slate on its right, an azure light strip under
    its crown, a lime ready light, an ink niche with a paper mug of coffee on the drip grate and a curl of steam (no outline) that
    sways in the niche between the two frames."""
    c = Canvas(16, 16)
    c.rect(2, 1, 13, 15, "2")                            # the pod: steel, lit top and left, a slate side on the right
    c.rect(2, 1, 13, 2, "i")
    c.rect(2, 1, 2, 15, "i")
    c.rect(12, 3, 13, 15, "g")
    c.rect(3, 4, 11, 4, "s")                             # the light strip
    c.px(11, 6, "c")                                     # ready light
    c.rect(4, 6, 10, 13, "0")                            # the niche
    c.rect(4, 13, 10, 13, "g")                           # its drip grate
    c.rect(5, 9, 8, 12, "4")                             # the mug, the coffee in it, its handle
    c.rect(6, 9, 7, 9, "5")
    c.pts("4", (9, 10), (9, 11))
    c.rect(3, 15, 13, 15, "g")                           # the foot
    c.outline("0")
    steam = [(6, 8), (7, 7), (6, 6)] if frame == 0 else [(7, 8), (6, 7), (7, 6)]
    c.pts("4", *steam)
    return c.rows()


def board_news(frame: int) -> list[str]:
    """The news board: a holo screen on a slate stand, an azure frame round a navy screen with a red masthead and its paper title, a
    picture (a sky panel with a paper cloud) and the lines of two articles in sky, and a new-post dot that blinks (gold, on in
    frame 0)."""
    c = Canvas(16, 16)
    c.rect(7, 12, 8, 14, "g")                            # the stand and its foot
    c.rect(5, 14, 10, 15, "g")
    c.rect(1, 1, 14, 11, "s")                            # frame
    c.rect(2, 2, 13, 10, "d")                            # screen
    c.rect(2, 2, 13, 3, "8")                             # masthead
    c.rect(3, 3, 8, 3, "4")
    c.rect(3, 5, 6, 8, "e")                              # picture
    c.pts("4", (4, 6), (5, 6), (5, 5))
    for y in (5, 7, 9):
        c.rect(8, y, 12, y, "e")
    c.rect(3, 10, 7, 10, "e")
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
    """The help post: a holo speech bubble over a slate post, an azure rim round a navy screen with a big paper question mark that
    nudges up 1 px in frame 1, the bubble's tail pointing down to the post."""
    c = Canvas(16, 16)
    c.rect(7, 12, 8, 14, "g")                            # the post and its foot
    c.rect(5, 14, 10, 15, "g")
    c.rect(7, 12, 7, 14, "h")
    c.rect(2, 1, 13, 10, "s")                            # the bubble
    c.rect(3, 2, 12, 9, "d")
    c.pts("s", (5, 11), (6, 11), (5, 12))                # its tail
    c.stamp([r.replace("d", "4") for r in QMARK], 5, 2 - frame)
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
