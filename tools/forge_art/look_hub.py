"""Startsidan and Fyndtrådar (the hub set, `ts_ov_hub_S.png` and `ts_ov_hub_F.png`) in the look of the physical forum (23 Oct,
docs/ART-BIBLE.md section 12.9): the forum index as a bright reading room of light stone, plaster and oak, and Dagens fynd as a deal
arcade in the same building. One drawing, baked twice: the slot letters A and H are the accent and its shade, sky and navy for
Startsidan, lime and forest for Fyndtrådar, so the rail, the wainscot, the rug, the sofa's cushions and the screens' headers carry the
area. Everything else is drawn in palette digits, never in the other slot letters, so a cell does not count one colour twice (`S` and
`0` are both ink to the eye but two characters to the budget).

The contract every look module keeps (`looks.py` collects them; `interiors.py` and `tilesets.py` read them):

- `fill()`, `face()`, `floor(v)`: the skin, five colours a frame, ink counted (`interiors.py` has the rules of the wall autotile).
- `LIT`, `INK_LINE`: the colours of a wall frame's lit lip and its contour.
- `NEW_LOOK`: True once the set is drawn in the look of the physical forum (docs/ART-BIBLE.md section 12.9): its exit and boss doors
  are drawn from the skin, with `DOORMAT` the field and stripe colours of the mat in the exit, and a face's ends carry no lit lip.
- `STAIRS`: "wood" or "metal" in a set whose houses have a second floor, else None.
- `kit()`: the pieces of the kit rows, slot -> `Canvas` (slots 112 to 175, `furniture.kit` slices them; a piece's slot is its top left
  tile), and `KIT_WHAT`: slot -> the words `props.csv` and `tools/world_rooms.py` use for it. Keep a slot once a row points at it.

Slots 16 to 19, 29 and 30, 35 and 36 and 41 to 63 of this set stay as they were (`tilesets.py`): the outdoor map still copies them.
"""
from forge_art.furniture import INK, carton, clock, desk, place, potted_plant, rug
from forge_art.pix import Canvas

DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD = "1", "2", "3", "4", "5", "6", "7", "8", "9", "a"
NAVY, SKY, VIOLET = "d", "e", "f"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"
ACCENT, SHADE = "A", "H"     # sky and navy in Startsidan, lime and forest in Fyndtrådar

NEW_LOOK = True
DOORMAT = (SHADE, PEWTER)    # the mat in the area's shade, striped in the floor's joint colour, so the exit cell keeps five
STAIRS = None
LIT, INK_LINE = STEEL, INK

# The end joint of the floor's slab, by variant: kept off the tile's edges, so two neighbours never make a sliver of a slab (a slab is
# 8 to 24 px long).
JOINTS = (4, 7, 10, 12)


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above, as Stationära's (`look_d.fill`), so the building reads as one: slate with dusk joints,
    courses 8 tall, the joints staggered."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SLATE)
    c.rect(0, 7, 15, 7, DUSK)
    c.rect(0, 15, 15, 15, DUSK)
    c.rect(0, 0, 0, 6, DUSK)
    c.rect(8, 8, 8, 14, DUSK)
    return c.rows()


def face() -> list[str]:
    """The north wall from inside: the slate top (2 rows and an ink line where it meets the face), cloud plaster (rows 3 to 11, where
    the hangings go), a rail in the accent and a wainscot in its shade with ink panel joints, an ink skirting."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, SLATE)
    c.rect(0, 2, 15, 2, INK)
    c.rect(0, 3, 15, 11, CLOUD)
    c.rect(0, 12, 15, 12, ACCENT)
    c.rect(0, 13, 15, 14, SHADE)
    c.rect(7, 13, 7, 14, INK)
    c.rect(15, 13, 15, 14, INK)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


def floor(v: int) -> list[str]:
    """Light stone: mist flagstones in courses a tile tall, a pewter joint under each course and one end joint a tile, in a different
    place on each variant, so the slabs run in a broken bond of many lengths; no specks."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, MIST)
    c.rect(0, 15, 15, 15, PEWTER)
    c.rect(JOINTS[v], 0, JOINTS[v], 14, PEWTER)
    return c.rows()


# ------------------------------------------------------------------------------------------------- parts
def oak_desk(w: int = 30) -> Canvas:
    """A reading desk: the shared desk in oak, its top lit in cream, a brown front with a walnut drawer and walnut legs."""
    return desk(w, top=OAK, lit=CREAM, front=BROWN, shade=WALNUT, leg=WALNUT)


def monitor() -> Canvas:
    """A flat screen on a foot showing a forum page: a header in the accent, two posts, each an avatar in the accent's shade and two
    lines of text."""
    m = Canvas(16, 15)
    m.rect(1, 1, 14, 11, DUSK)                         # the bezel
    m.rect(2, 2, 13, 10, CLOUD)                        # the page
    m.rect(2, 2, 13, 3, ACCENT)
    for y in (5, 8):
        m.rect(3, y, 4, y + 1, SHADE)                  # an avatar
        m.rect(6, y, 12, y, DUSK)
        m.rect(6, y + 1, 10, y + 1, DUSK)
    m.rect(7, 12, 8, 12, DUSK)                         # the neck and the foot
    m.rect(4, 13, 11, 13, DUSK)
    m.outline(INK)
    return m


def binders(cols: tuple[str, ...]) -> Canvas:
    """Thread binders standing in a row, one colour each, a cream label on every spine."""
    b = Canvas(len(cols) * 4 + 1, 12)
    for i, col in enumerate(cols):
        x = 1 + i * 4
        b.rect(x, 1, x + 2, 10, col)
        b.rect(x + 1, 3, x + 1, 4, CREAM)
    b.outline(INK)
    return b


def till() -> Canvas:
    """A cash register: a mist body with a lit top, a display in the accent, rows of ink keys and a paper roll at the back."""
    t = Canvas(16, 13)
    t.rect(9, 1, 13, 3, PAPER)                         # the roll
    t.rect(1, 4, 14, 11, MIST)
    t.rect(1, 4, 14, 4, CLOUD)
    t.rect(2, 5, 7, 7, ACCENT)                         # the display
    t.rect(3, 6, 5, 6, SHADE)
    for x in range(9, 14, 2):                          # the keys
        t.pts(INK, (x, 6), (x, 9))
    t.rect(2, 9, 7, 9, STEEL)                          # the drawer's slot
    t.outline(INK)
    return t


# ------------------------------------------------------------------------------------------------- Startsidan: the reading room
def reading_desk(plant: bool = False) -> Canvas:
    """2x2: an oak reading desk with a screen showing a forum page, and a row of thread binders (or a plant) beside it."""
    c = Canvas(32, 32)
    place(c, oak_desk(30), 0, 31)
    if plant:
        place(c, monitor(), 16, 17)
        place(c, potted_plant(), 2, 18)
    else:
        place(c, monitor(), 0, 17)
        place(c, binders((ACCENT, RED, SHADE)), 17, 18)
    return c


def bookcase() -> Canvas:
    """2x2: an oak bookcase of thread binders, three shelves on a walnut back, its top and left edge lit in cream, its right side in
    brown shade, a brown plinth."""
    c = Canvas(32, 32)
    c.rect(1, 1, 30, 30, OAK)
    c.rect(1, 1, 30, 2, CREAM)                         # the top, seen from above
    c.rect(1, 3, 1, 28, CREAM)                         # the lit left side
    c.rect(28, 3, 30, 28, BROWN)                       # the right side in shade
    c.rect(1, 29, 30, 30, BROWN)                       # the plinth
    spines = (ACCENT, SHADE, RED, SHADE, ACCENT, RED, ACCENT, SHADE)
    for k, y in enumerate((4, 12, 20)):
        c.rect(3, y, 26, y + 6, WALNUT)               # the back of a shelf
        x, n = 4, k
        while x + 2 <= 25:
            h = 5 if (n % 3) else 6
            col = spines[n % len(spines)]
            c.rect(x, y + 7 - h, x + 1, y + 6, col)
            c.px(x, y + 9 - h, CREAM)                  # the label
            x += 3 if n % 4 != 3 else 4               # a gap now and then
            n += 1
        c.rect(3, y + 7, 26, y + 7, CREAM)             # the shelf's lit edge
    c.outline(INK)
    return c


def sofa() -> Canvas:
    """2x2: a rust leather sofa seen from the front, a lit edge on the back and the arms in orange, maroon shade, two cushions in the
    accent and its shade, walnut feet."""
    s = Canvas(32, 22)
    s.rect(4, 1, 27, 9, RUST)                          # the back
    s.rect(5, 1, 26, 1, ORANGE)
    s.rect(4, 8, 27, 9, MAROON)
    for x0, x1 in ((1, 5), (26, 30)):                  # the arms
        s.rect(x0, 5, x1, 17, RUST)
        s.rect(x0 + 1, 5, x1 - 1, 5, ORANGE)
        s.rect(x0, 16, x1, 17, MAROON)
    s.rect(6, 10, 25, 13, RUST)                        # the seat, two cushions
    s.rect(6, 10, 25, 10, ORANGE)
    s.rect(15, 10, 15, 13, MAROON)
    s.rect(6, 14, 25, 17, MAROON)                      # the front of the seat
    s.rect(7, 4, 11, 8, ACCENT)                        # the cushions
    s.rect(10, 5, 11, 8, SHADE)
    s.rect(21, 4, 24, 8, SHADE)
    s.rect(2, 18, 3, 19, WALNUT)                       # the feet
    s.rect(28, 18, 29, 19, WALNUT)
    s.outline(INK)
    c = Canvas(32, 32)
    place(c, s, 0, 31)
    return c


def paper_rack() -> Canvas:
    """1x1: a steel newspaper rack, two pockets of folded papers, each with a masthead in the accent."""
    c = Canvas(16, 16)
    c.rect(2, 14, 3, 15, STEEL)                        # the feet
    c.rect(12, 14, 13, 15, STEEL)
    c.rect(2, 3, 13, 13, STEEL)
    c.rect(3, 4, 12, 5, PAPER)                         # the back pocket's papers
    c.rect(3, 4, 12, 4, ACCENT)
    c.rect(2, 7, 13, 7, PEWTER)                        # the rail between the pockets
    c.rect(3, 9, 12, 12, PAPER)                        # the front pocket's papers
    c.rect(3, 9, 12, 9, ACCENT)
    c.rect(4, 11, 10, 11, DUSK)
    c.rect(2, 13, 13, 13, PEWTER)
    c.outline(INK)
    return c


def plant() -> Canvas:
    """1x1: a plant in a terracotta pot (the shared one)."""
    c = Canvas(16, 16)
    place(c, potted_plant(), 2, 15)
    return c


# ------------------------------------------------------------------------------------------------- Fyndtrådar: the deal arcade
def box(w: int, h: int, front: str, top: str, tag: bool = True) -> Canvas:
    """A product box in 3/4 view: a lit top of 3 rows over its printed front, a gold price tag hung on its front corner."""
    b = Canvas(w + 2, h + 2)
    b.rect(1, 1, w, 3, top)
    b.rect(1, 4, w, h, front)
    if tag:
        b.rect(w - 3, h - 3, w, h - 1, GOLD)
        b.px(w - 3, h - 3, INK)
    b.outline(INK)
    return b


def display_table() -> Canvas:
    """6x2: a long display table, a cloud top with a paper edge over a skirt in the area's shade with a rail of its accent, and boxed
    hardware on it, each box with a gold price tag: a graphics card, a monitor, a processor, a headset and a keyboard."""
    c = Canvas(96, 32)
    t = Canvas(96, 18)
    t.rect(1, 1, 94, 6, CLOUD)
    t.rect(1, 1, 94, 1, PAPER)
    t.rect(1, 1, 1, 6, PAPER)
    t.rect(1, 7, 94, 7, ACCENT)
    t.rect(1, 8, 94, 13, SHADE)
    t.rect(3, 14, 4, 16, SLATE)
    t.rect(91, 14, 92, 16, SLATE)
    t.rect(47, 14, 48, 16, SLATE)
    t.outline(INK)
    place(c, t, 0, 31)
    place(c, box(12, 10, RED, DUSK), 1, 19)            # a graphics card
    place(c, box(13, 11, AZURE, ICE), 18, 19)          # a monitor
    place(c, box(9, 8, NAVY, PEWTER), 37, 19)          # a processor
    place(c, box(11, 9, VIOLET, LILAC), 51, 19)        # a headset
    place(c, box(14, 5, STEEL, CLOUD), 66, 19)         # a keyboard
    place(c, box(9, 10, ORANGE, SAND), 83, 19)         # a fan
    return c


# The stock of a shop shelf, a shelf at a time: (x, w, front, top) of each box, the left half in one family of colours and the right half
# in another, so a cell of the kit keeps its eight colours.
STOCK = {
    "cards": ((((4, 5, RED, MAROON), (10, 5, MAROON, RED)), ((4, 4, RED, MAROON), (9, 6, RED, MAROON)), ((4, 6, MAROON, RED), (11, 4, RED, MAROON))),
              (((17, 6, AZURE, ICE), (24, 4, NAVY, AZURE)), ((17, 4, NAVY, AZURE), (22, 6, AZURE, ICE)), ((17, 7, AZURE, ICE), (25, 3, NAVY, AZURE)))),
    "gear": ((((4, 6, VIOLET, LILAC), (11, 4, PLUM, VIOLET)), ((4, 4, PLUM, VIOLET), (9, 6, VIOLET, LILAC)), ((4, 5, VIOLET, LILAC), (10, 5, PLUM, VIOLET))),
             (((17, 5, ORANGE, SAND), (23, 5, RUST, ORANGE)), ((17, 7, ORANGE, SAND), (25, 3, RUST, ORANGE)), ((17, 4, RUST, ORANGE), (22, 6, ORANGE, SAND)))),
}


def gondola(stock: str) -> Canvas:
    """2x2: a shop's steel shelf of boxed hardware, three shelves on a slate back, a price strip in the accent along each with gold
    tags on it. `cards`: graphics cards in red and monitors in azure; `gear`: headsets in violet and fans in orange."""
    c = Canvas(32, 32)
    c.rect(1, 1, 30, 30, STEEL)
    c.rect(3, 3, 28, 28, SLATE)
    left, right = STOCK[stock]
    for k, y in enumerate((3, 12, 21)):
        for boxes, lift in ((left[k], k % 2), (right[k], (k + 1) % 2)):
            for x, w, front, top in boxes:
                c.rect(x, y + 2 + lift, x + w - 1, y + 3 + lift, top)
                c.rect(x, y + 4 + lift, x + w - 1, y + 7, front)
        c.rect(1, y + 8, 30, y + 8, ACCENT)            # the price strip
        for x in (6, 12, 19, 25):
            c.rect(x, y + 8, x + 1, y + 8, GOLD)
    c.rect(1, 30, 30, 30, SLATE)
    c.outline(INK)
    return c


def parcels() -> Canvas:
    """2x2: parcels waiting to go out, a big one at the back and two in front, each with a paper address label."""
    c = Canvas(32, 32)
    place(c, carton(26, 13, PAPER), 2, 18)
    place(c, carton(14, 11, PAPER), 0, 31)
    place(c, carton(12, 9, PAPER), 17, 31)
    return c


def checkout() -> Canvas:
    """2x2: a checkout counter of oak with a till on it, its receipt running over the edge and down the front to the floor."""
    c = Canvas(32, 32)
    place(c, oak_desk(30), 0, 31)
    place(c, till(), 2, 18)
    for y in range(18, 31):                            # the receipt, a paper strip with dusk lines, curling on the floor
        c.rect(22, y, 25, y, PAPER)
        if y % 2:
            c.rect(23, y, 24, y, DUSK)
    c.rect(22, 30, 28, 31, PAPER)
    c.rect(24, 31, 27, 31, DUSK)
    return c


# ------------------------------------------------------------------------------------------------- hangings (rows 3 to 11 of the face)
def tall_window() -> Canvas:
    """A window: a pewter frame round two ice panes with a sky reflection and a paper glint, a pewter sill."""
    w = Canvas(16, 16)
    w.rect(2, 3, 13, 11, PEWTER)
    w.rect(3, 4, 7, 10, ICE)
    w.rect(9, 4, 12, 10, ICE)
    w.rect(3, 4, 7, 5, SKY)
    w.rect(9, 4, 12, 5, SKY)
    w.pts(PAPER, (4, 7), (5, 6), (10, 7), (11, 6))
    w.rect(1, 11, 14, 11, STEEL)
    return w


def index_board(half: str) -> Canvas:
    """One half of the forum index on the wall, `l` or `r`: a walnut frame round paper, a bar for each section in its colour (Startsidan
    sky, Marknad orange, Fyndtrådar lime, Stationära sand, Grafikkort red, Kylning navy, Övriga violet), each with a dusk line of
    threads after it. No words."""
    b = Canvas(16, 16)
    x0, x1 = (1, 15) if half == "l" else (0, 14)
    b.rect(x0, 3, x1, 11, WALNUT)
    b.rect(x0 + (1 if half == "l" else 0), 4, x1 - (0 if half == "l" else 1), 10, PAPER)
    bars = (SKY, ORANGE, "c", SAND) if half == "l" else (RED, NAVY, VIOLET)
    for i, col in enumerate(bars):
        y = 5 + i * 2 if half == "l" else 5 + i * 2
        x = 3 if half == "l" else 1
        b.rect(x, y, x + 2, y, col)
        b.rect(x + 4, y, x + (9 if i % 2 else 11), y, DUSK)
    return b


def like_poster() -> Canvas:
    """A framed poster of the Like: a gold thumb up on the accent."""
    p = Canvas(16, 16)
    p.rect(3, 3, 12, 11, DUSK)
    p.rect(4, 4, 11, 10, ACCENT)
    thumb = ["..0...", ".0a0..", ".0a0..", "00aa00", "0aaaa0", "0aaaa0", "000000"]
    for y, row in enumerate(thumb):
        for x, ch in enumerate(row):
            if ch != ".":
                p.px(5 + x, 4 + y, INK if ch == "0" else GOLD)
    return p


def sale_poster() -> Canvas:
    """A framed deal poster: a big gold price tag with its hole on red, no words."""
    p = Canvas(16, 16)
    p.rect(3, 3, 12, 11, DUSK)
    p.rect(4, 4, 11, 10, RED)
    p.poly([(5, 7.5), (7.5, 5), (11, 5), (11, 10), (7.5, 10)], GOLD)
    p.px(7, 7, INK)
    p.px(7, 8, INK)
    p.rect(9, 7, 10, 7, ORANGE)
    p.rect(9, 9, 10, 9, ORANGE)
    return p


# ------------------------------------------------------------------------------------------------- floor decor
def basket() -> Canvas:
    """A red shopping basket left on the floor, a box in it, its steel handle up."""
    c = Canvas(16, 16)
    c.rect(3, 4, 12, 4, STEEL)                         # the handle
    c.rect(3, 4, 3, 7, STEEL)
    c.rect(12, 4, 12, 7, STEEL)
    c.rect(5, 6, 10, 8, AZURE)                         # a box in it
    c.rect(2, 8, 13, 13, RED)
    c.rect(2, 8, 13, 8, ORANGE)
    for x in (4, 7, 10):
        c.rect(x, 10, x + 1, 11, MAROON)
    c.outline(INK)
    return c


# ------------------------------------------------------------------------------------------------- the kit rows
def kit() -> list[tuple[int, Canvas]]:
    return [
        (112, reading_desk()), (114, reading_desk(plant=True)), (116, bookcase()), (118, sofa()), (120, display_table()),
        (126, paper_rack()), (127, plant()),
        (144, gondola("cards")), (146, parcels()), (148, checkout()), (150, gondola("gear")),
        (152, rug(4, 2, edge=DUSK, field=SHADE, line=ACCENT, fringe=CLOUD)),
        (156, tall_window()), (157, clock()), (158, index_board("l")), (159, index_board("r")), (172, like_poster()), (173, sale_poster()),
        (174, basket()),
    ]


KIT_WHAT: dict[int, str] = {
    112: "reading desk (screen and binders)", 114: "reading desk (plant and screen)", 116: "bookcase of binders", 118: "sofa",
    120: "display table of boxed hardware", 126: "newspaper rack", 127: "plant", 144: "shop shelf (cards and monitors)", 146: "parcels",
    148: "checkout counter", 150: "shop shelf (headsets and fans)", 152: "rug", 156: "window", 157: "clock", 158: "forum index (left)",
    159: "forum index (right)", 172: "Like poster", 173: "deal poster", 174: "shopping basket",
}
