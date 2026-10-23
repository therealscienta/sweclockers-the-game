"""Marknad (`ts_ov_marknad.png`): the second-hand market, in the look of the physical forum (23 Oct, docs/ART-BIBLE.md section 12.9).
A market hall of pewter stone slabs, the north wall's face a rust brick wall with bunting, and the things of the room as market
furniture: a striped stall, crates of used hardware, a glass case of used parts, a pegboard of graphics cards and the sell counter.

The contract every look module keeps (`looks.py` collects them; `interiors.py` and `tilesets.py` read them):

- `fill()`, `face()`, `floor(v)`: the skin, five colours a frame, ink counted (`interiors.py` has the rules of the wall autotile).
- `LIT`, `INK_LINE`: the colours of a wall frame's lit lip and its contour.
- `NEW_LOOK`: True once the set is drawn in the look of the physical forum (docs/ART-BIBLE.md section 12.9): its exit and boss doors
  are drawn from the skin, with `DOORMAT` the field and stripe colours of the mat in the exit, and a face's ends carry no lit lip.
- `STAIRS`: "wood", "metal" or the look's own ramp of six palette letters (nosing, tread, riser, stringer, the dark a flight goes
  into, ink; `interiors.ramp_of`) in a set whose houses have a second floor, else None.
- `kit()`: the pieces of the kit rows, slot -> `Canvas` (slots 112 to 175, `furniture.kit` slices them; a piece's slot is its top left
  tile), and `KIT_WHAT`: slot -> the words `props.csv` and `tools/world_rooms.py` use for it. Keep a slot once a row points at it.
"""
from forge_art import furniture as fu
from forge_art.furniture import INK, carton, place, window
from forge_art.pix import Canvas

DUSK, STEEL, PAPER, BROWN, SAND, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY = "1", "2", "4", "5", "6", "8", "9", "a", "b", "c", "d", "e"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, AZURE = "g", "h", "i", "j", "k", "l", "m", "n", "o", "s"

NEW_LOOK = True
DOORMAT = (OCHRE, STEEL)
STAIRS = None
LIT, INK_LINE = STEEL, INK


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above: the slate of every set in the new look, so the buildings read as one."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SLATE)
    c.rect(0, 7, 15, 7, DUSK)
    c.rect(0, 15, 15, 15, DUSK)
    c.rect(0, 0, 0, 6, DUSK)
    c.rect(8, 8, 8, 14, DUSK)
    return c.rows()


def face() -> list[str]:
    """The north wall from inside: the slate top (2 rows and an ink line), rust bricks 8 wide and 3 tall with brown mortar in running
    bond (rows 3 to 13, where the hangings go), a walnut skirting."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, SLATE)
    c.rect(0, 2, 15, 2, INK)
    c.rect(0, 3, 15, 13, RUST)
    for y in (6, 10):
        c.rect(0, y, 15, y, BROWN)
    for i, (y0, y1) in enumerate(((3, 5), (7, 9), (11, 13))):
        for x in ((3, 11) if i % 2 == 0 else (7, 15)):
            c.rect(x, y0, x, y1, BROWN)
    c.rect(0, 14, 15, 15, WALNUT)
    return c.rows()


def floor(v: int) -> list[str]:
    """Pewter stone slabs 8 tall with steel joints, two slabs a course of 10 and 6, the courses staggered and each variant shifted; no
    specks."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, PEWTER)
    for row in range(2):
        y0 = row * 8
        c.rect(0, y0 + 7, 15, y0 + 7, STEEL)
        x0 = (row * 6 + v * 4) % 16
        for x in (x0, (x0 + 10) % 16):
            c.rect(x, y0, x, y0 + 6, STEEL)
    return c.rows()


# ------------------------------------------------------------------------------------------------- Marknad's parts
def awning(w: int) -> Canvas:
    """A striped awning `w` wide: orange and cream stripes 4 wide, a cream lit top, a scalloped hem, an ink outline."""
    a = Canvas(w + 2, 9)
    for x in range(1, w + 1):
        col = ORANGE if ((x - 1) // 4) % 2 == 0 else CREAM
        a.rect(x, 1, x, 5, col)
        if (x - 1) % 4 in (1, 2):
            a.px(x, 6, col)
    a.rect(1, 1, w, 1, CREAM)
    a.outline(INK)
    return a


def trestle(w: int = 30) -> Canvas:
    """A trestle table: an oak top with a cream lit back edge, a brown apron, walnut legs."""
    d = Canvas(w + 2, 14)
    d.rect(1, 1, w, 5, OAK)
    d.rect(1, 1, w, 1, CREAM)
    d.rect(1, 6, w, 7, BROWN)
    d.rect(2, 8, 3, 12, WALNUT)
    d.rect(w - 2, 8, w - 1, 12, WALNUT)
    d.outline(INK)
    return d


def used_gpu() -> Canvas:
    """A used graphics card lying flat: a steel shroud with two ink fans and a red stripe."""
    g = Canvas(14, 6)
    g.rect(1, 1, 12, 4, STEEL)
    g.rect(2, 2, 4, 4, INK)
    g.rect(8, 2, 10, 4, INK)
    g.px(3, 3, STEEL)
    g.px(9, 3, STEEL)
    g.rect(5, 2, 7, 2, RED)
    g.outline(INK)
    return g


def price_tag() -> Canvas:
    """A paper price tag with an orange price stroke."""
    t = Canvas(6, 5)
    t.rect(1, 1, 4, 3, PAPER)
    t.px(1, 2, ORANGE)
    t.px(2, 2, ORANGE)
    t.outline(INK)
    return t


def crate(w: int = 14, h: int = 10) -> Canvas:
    """A slatted wooden crate: oak slats with brown gaps, a cream lit top edge, the right side in shade."""
    b = Canvas(w + 2, h + 2)
    b.rect(1, 1, w, h, OAK)
    b.rect(1, 1, w, 2, CREAM)
    for y in range(4, h + 1, 3):
        b.rect(1, y, w, y, BROWN)
    b.rect(w - 2, 3, w, h, BROWN)
    b.outline(INK)
    return b


def counter(w: int = 16) -> Canvas:
    """A stretch of the sell counter, 9 rows: an oak top with a cream lit edge, a walnut lip and a brown front. Its ends are cut, so
    three tiles of it join into one counter."""
    t = Canvas(w, 9)
    t.rect(0, 1, w - 1, 3, OAK)
    t.rect(0, 1, w - 1, 1, CREAM)
    t.rect(0, 4, w - 1, 8, BROWN)
    t.rect(0, 4, w - 1, 4, WALNUT)
    t.rect(0, 0, w - 1, 0, INK)
    t.rect(0, 8, w - 1, 8, INK)
    return t


# ------------------------------------------------------------------------------------------------- Marknad's pieces
def stall() -> Canvas:
    """2x2: a market stall, a striped awning on two walnut posts over a trestle table with a used graphics card, a boxed part and a
    price tag."""
    c = Canvas(32, 32)
    for x in (2, 27):
        c.rect(x, 6, x + 1, 30, WALNUT)
        c.rect(x - 1, 6, x - 1, 30, INK)
        c.rect(x + 2, 6, x + 2, 30, INK)
    place(c, trestle(30), 0, 31)
    place(c, used_gpu(), 3, 22)
    place(c, carton(8, 6), 16, 22)
    place(c, price_tag(), 25, 22)
    place(c, awning(30), 0, 9)
    return c


def crates() -> Canvas:
    """2x2: crates of used hardware, a big one at the back with a beige case and a coiled cable sticking out, two in front."""
    c = Canvas(32, 32)
    place(c, crate(26, 11), 3, 18)
    c.rect(7, 4, 13, 8, CREAM)                    # the beige case's corner
    c.rect(7, 4, 13, 4, PAPER)
    c.rect(12, 5, 13, 8, SAND)
    c.rect(6, 3, 14, 3, INK)
    c.rect(6, 4, 6, 8, INK)
    c.rect(14, 4, 14, 8, INK)
    c.rect(18, 5, 22, 7, INK)                     # the coiled cable
    c.rect(19, 6, 21, 6, STEEL)
    place(c, crate(14, 10), 0, 31)
    place(c, crate(12, 9), 17, 31)
    return c


def glass_case() -> Canvas:
    """2x2: a glass display counter, a walnut frame with a glass top over used CPUs and RAM sticks on navy cloth, an oak lip and a
    brown front."""
    c = Canvas(32, 32)
    g = Canvas(32, 22)
    g.rect(1, 1, 30, 20, WALNUT)
    g.rect(2, 2, 29, 11, NAVY)                    # the cloth under the glass
    for x in (5, 12):                             # two CPUs
        g.rect(x, 4, x + 4, 8, STEEL)
        g.rect(x + 1, 5, x + 3, 7, CLOUD)
    for x in (20, 23, 26):                        # RAM sticks
        g.rect(x, 3, x + 1, 9, FOREST)
        g.px(x, 3, GOLD)
        g.px(x + 1, 3, GOLD)
    g.rect(2, 2, 29, 2, CLOUD)                    # the glass's glint
    g.pts(CLOUD, (3, 3), (4, 3), (3, 4))
    g.rect(1, 12, 30, 13, OAK)
    g.rect(1, 14, 30, 20, BROWN)
    g.rect(13, 16, 18, 16, OAK)
    g.outline(INK)
    place(c, g, 0, 31)
    return c


def gpu_rack() -> Canvas:
    """2x2: a pegboard stand of used graphics cards, an oak board on walnut feet with four cards hung on it, each with its own stripe."""
    c = Canvas(32, 32)
    b = Canvas(32, 32)
    b.rect(3, 1, 28, 25, OAK)
    b.rect(3, 1, 28, 1, CREAM)
    for y in range(4, 25, 4):                     # the pegboard's holes
        for x in range(5, 28, 4):
            b.px(x, y, BROWN)
    b.rect(6, 26, 7, 30, WALNUT)
    b.rect(24, 26, 25, 30, WALNUT)
    b.rect(3, 29, 28, 30, WALNUT)
    for x, y, stripe in ((6, 4, RED), (17, 4, LIME), (6, 14, SKY), (17, 14, ORANGE)):
        b.rect(x, y, x + 8, y + 6, STEEL)
        b.rect(x, y, x + 8, y, CLOUD)
        b.rect(x + 1, y + 2, x + 3, y + 4, INK)
        b.rect(x + 5, y + 2, x + 7, y + 4, INK)
        b.rect(x, y + 6, x + 8, y + 6, stripe)
    b.outline(INK)
    place(c, b, 0, 31)
    return c


def counter_end(side: str) -> Canvas:
    """1x1: an end of the sell counter on each side of the sell spot (`area_tiles.sell_spot` is its middle): a cash register on the left
    end, a stack of paper bags on the right; the outer end is closed with ink."""
    c = Canvas(16, 16)
    t = counter()
    edge = 0 if side == "l" else 15
    t.rect(edge, 0, edge, 8, INK)
    place(c, t, 0, 15)
    if side == "l":
        r = Canvas(12, 9)
        r.rect(1, 3, 10, 7, STEEL)
        r.rect(1, 3, 10, 3, PAPER)
        r.rect(2, 1, 6, 2, INK)
        r.rect(3, 1, 5, 1, LIME)
        r.pts(PAPER, (8, 5), (9, 5), (8, 6))
        r.outline(INK)
        place(c, r, 2, 8)
    else:
        bags = Canvas(10, 9)
        bags.rect(1, 1, 8, 7, SAND)
        bags.rect(1, 1, 8, 1, PAPER)
        bags.rect(6, 1, 8, 7, OAK)
        bags.outline(INK)
        place(c, bags, 3, 8)
    return c


# Marknad's hangings (a window is the shared one in `furniture.py`)
def bunting() -> Canvas:
    """A string of pennants along the wall, orange, cream and red, the same every tile so a run of them is one string."""
    b = Canvas(16, 16)
    b.rect(0, 4, 15, 4, WALNUT)
    for x, col in ((1, ORANGE), (6, CREAM), (11, RED)):
        b.rect(x, 5, x + 3, 5, col)
        b.rect(x + 1, 6, x + 2, 7, col)
        b.px(x + 1, 8, col)
    return b


def price_board() -> Canvas:
    """A chalkboard of prices in an oak frame: chalk lines and gold price marks, no words."""
    p = Canvas(16, 16)
    p.rect(2, 3, 13, 11, OAK)
    p.rect(3, 4, 12, 10, PINE)
    for y in (5, 7, 9):
        p.rect(4, y, 8, y, CLOUD)
        p.rect(10, y, 11, y, GOLD)
    return p


def gpu_poster() -> Canvas:
    """A framed poster of a graphics card on azure, no words (a round red sign read as the Omstart pickup, so the market's poster is
    square and blue)."""
    p = Canvas(16, 16)
    p.rect(2, 3, 13, 11, DUSK)
    p.rect(3, 4, 12, 10, AZURE)
    p.rect(4, 6, 11, 9, STEEL)
    p.rect(4, 6, 11, 6, CLOUD)
    p.rect(5, 7, 6, 8, INK)
    p.rect(9, 7, 10, 8, INK)
    p.rect(4, 9, 11, 9, ORANGE)
    return p


# ------------------------------------------------------------------------------------------------- the kit rows
def kit() -> list[tuple[int, Canvas]]:
    return [
        (112, stall()), (114, crates()), (116, glass_case()), (118, gpu_rack()), (120, counter_end("l")), (121, counter_end("r")),
        (122, bunting()), (123, price_board()), (124, window()), (125, gpu_poster()),
        (148, fu.rug(4, 2, edge=WALNUT, field=OCHRE, line=RUST, fringe=CREAM)),
    ]


KIT_WHAT: dict[int, str] = {
    112: "market stall", 114: "crates of used hardware", 116: "glass case of used parts", 118: "graphics card pegboard",
    120: "counter end (cash register)", 121: "counter end (paper bags)", 122: "bunting", 123: "price board", 124: "window",
    125: "graphics card poster", 148: "rug",
}
