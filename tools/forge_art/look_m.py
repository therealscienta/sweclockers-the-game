"""Marknad (`ts_ov_marknad.png`): the second-hand market as the neon night market (23 Oct, docs/ART-BIBLE.md section 12.9). The inside
of the town's brick market hall at night (`fronts.front_m`): a herringbone of brown brick underfoot like the square outside, the hall's
maroon brick at night on the north wall, the dark shingles of its roof on the wall tops, and the town's neon in the room: the quote, the
like and the reply arrow on ink boards, a string of lights, lit glass and the glowing stripes of used graphics cards.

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
import math

from forge_art import furniture as fu
from forge_art.fronts import _bricks, arrow, bubble, neon, thumb, window as lit_window
from forge_art.furniture import INK, place
from forge_art.pix import Canvas
from forge_art.town_ground import HERRING

STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY = "23456789abcde"
CLOUD, WALNUT, OAK, OCHRE, AZURE, ICE = "ijknst"

NEW_LOOK = True
DOORMAT = (OCHRE, WALNUT)
STAIRS = None
LIT, INK_LINE = BROWN, INK


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above: the hall's roof at night (`fronts.roof` through `map_looks.night`), walnut shingles in
    courses 4 tall with ink joints, staggered by half a shingle."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, WALNUT)
    for k, y in enumerate((1, 5, 9, 13)):
        c.rect(0, y, 15, y, INK)
        for x in ((5, 13) if k % 2 == 0 else (1, 9)):
            c.rect(x, y + 1, x, y + 3, INK)
    return c.rows()


def face() -> list[str]:
    """The north wall from inside: the roof's walnut edge (2 rows and an ink line), the hall's brick at night, maroon with walnut mortar
    in running bond as on its front (rows 3 to 13, where the hangings go), a strip of sky neon along it on row 12, and a walnut skirting
    with a brown lit top."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, WALNUT)
    c.rect(0, 2, 15, 2, INK)
    _bricks(c, 0, 3, 15, 13, MAROON, WALNUT)
    c.rect(0, 12, 15, 12, SKY)
    c.rect(0, 14, 15, 15, WALNUT)
    c.rect(0, 14, 15, 14, BROWN)
    return c.rows()


def floor(v: int) -> list[str]:
    """The square's herringbone brought in (`town_ground.marknad`, quieter): brown bricks of 8 by 4 lying and standing, walnut joints on
    each brick's right and foot. The pattern is the same on every variant so the tiles meet; on variants 1 to 3 one brick is laid as two
    halves, a different brick each, so the four are different pictures with no specks."""
    c = Canvas(16, 16)
    halves = {1: 1, 2: 6, 3: 2}.get(v)             # the index in HERRING of the brick the variant lays as two halves
    for n, cells in enumerate(HERRING):
        for (cx, cy) in cells:
            c.rect(4 * (cx % 4), 4 * (cy % 4), 4 * (cx % 4) + 3, 4 * (cy % 4) + 3, BROWN)
        if n == halves:                              # the joint between the halves, on the first cell's far side
            x, y = 4 * (cells[0][0] % 4), 4 * (cells[0][1] % 4)
            if cells[0][1] == cells[1][1]:
                c.rect(x + 3, y, x + 3, y + 2, WALNUT)
            else:
                c.rect(x, y + 3, x + 2, y + 3, WALNUT)
    for cells in HERRING:
        x0, y0 = 4 * (cells[0][0] % 4), 4 * (cells[0][1] % 4)
        if cells[0][1] == cells[1][1]:               # lying: the joints on the foot and the right end
            x1 = 4 * (cells[1][0] % 4)
            c.rect(x0, y0 + 3, x0 + 3, y0 + 3, WALNUT)
            c.rect(x1, y0 + 3, x1 + 3, y0 + 3, WALNUT)
            c.rect(x1 + 3, y0, x1 + 3, y0 + 3, WALNUT)
        else:                                        # standing: the joints on the right side and the foot
            y1 = 4 * (cells[1][1] % 4)
            c.rect(x0 + 3, y0, x0 + 3, y0 + 3, WALNUT)
            c.rect(x0 + 3, y1, x0 + 3, y1 + 3, WALNUT)
            c.rect(x0, y1 + 3, x0 + 3, y1 + 3, WALNUT)
    return c.rows()


# ------------------------------------------------------------------------------------------------- Marknad's parts
def awning(w: int) -> Canvas:
    """A striped awning `w` wide at night, as on the hall's front: orange and mist stripes 4 wide, a sand lit top, a scalloped hem, an ink
    outline."""
    a = Canvas(w + 2, 9)
    for x in range(1, w + 1):
        col = ORANGE if ((x - 1) // 4) % 2 == 0 else MIST
        a.rect(x, 1, x, 5, col)
        if (x - 1) % 4 in (1, 2):
            a.px(x, 6, col)
    a.rect(1, 1, w, 1, SAND)
    a.outline(INK)
    return a


def lights(c: Canvas, x0: int, x1: int, y: int, every: int = 6) -> None:
    """A string of lights from x0 to x1 along row `y`: an ink wire and a gold bulb with a paper core every `every` px."""
    c.rect(x0, y, x1, y, INK)
    for x in range(x0 + 2, x1 - 1, every):
        c.rect(x, y + 1, x + 1, y + 2, GOLD)
        c.px(x, y + 1, PAPER)


def trestle(w: int = 30) -> Canvas:
    """A trestle table at night: a brown top with a sand lit back edge, a walnut apron and legs."""
    d = Canvas(w + 2, 14)
    d.rect(1, 1, w, 5, BROWN)
    d.rect(1, 1, w, 1, SAND)
    d.rect(1, 6, w, 7, WALNUT)
    d.rect(2, 8, 3, 12, WALNUT)
    d.rect(w - 2, 8, w - 1, 12, WALNUT)
    d.outline(INK)
    return d


def used_gpu(stripe: str = SKY) -> Canvas:
    """A used graphics card lying flat: a steel shroud with two ink fans and its RGB stripe lit."""
    g = Canvas(14, 6)
    g.rect(1, 1, 12, 4, STEEL)
    g.rect(2, 2, 4, 4, INK)
    g.rect(8, 2, 10, 4, INK)
    g.px(3, 3, STEEL)
    g.px(9, 3, STEEL)
    g.rect(1, 1, 12, 1, stripe)
    g.outline(INK)
    return g


def neon_tag() -> Canvas:
    """A price tag at night: an ink card with a red neon stroke."""
    t = Canvas(6, 5)
    t.rect(1, 1, 4, 3, INK)
    t.rect(2, 2, 3, 2, RED)
    t.outline(INK)
    return t


def crate(w: int = 14, h: int = 10) -> Canvas:
    """A slatted crate at night: brown slats with walnut gaps, a sand lit top edge, the right side in walnut shade."""
    b = Canvas(w + 2, h + 2)
    b.rect(1, 1, w, h, BROWN)
    b.rect(1, 1, w, 2, SAND)
    for y in range(4, h + 1, 3):
        b.rect(1, y, w, y, WALNUT)
    b.rect(w - 2, 3, w, h, WALNUT)
    b.outline(INK)
    return b


def counter(w: int = 16) -> Canvas:
    """A stretch of the sell counter at night, 9 rows: a brown top with a sand lit edge, a walnut front with a strip of sky neon under the
    lip. Its ends are cut, so three tiles of it join into one counter."""
    t = Canvas(w, 9)
    t.rect(0, 1, w - 1, 3, BROWN)
    t.rect(0, 1, w - 1, 1, SAND)
    t.rect(0, 4, w - 1, 8, WALNUT)
    t.rect(0, 5, w - 1, 5, SKY)
    t.rect(0, 0, w - 1, 0, INK)
    t.rect(0, 8, w - 1, 8, INK)
    return t


def sign_board(c: Canvas) -> None:
    """The ink board a neon sign hangs on, as on the hall's roof."""
    c.rect(2, 3, 13, 12, INK)


# ------------------------------------------------------------------------------------------------- Marknad's pieces
def stall() -> Canvas:
    """2x2: a night market stall, a striped awning with a string of lights under its hem, on two walnut posts, over a trestle table with
    a used graphics card (its stripe lit), a boxed part and a neon price tag."""
    c = Canvas(32, 32)
    for x in (2, 27):
        c.rect(x, 6, x + 1, 30, WALNUT)
        c.rect(x - 1, 6, x - 1, 30, INK)
        c.rect(x + 2, 6, x + 2, 30, INK)
    place(c, trestle(30), 0, 31)
    place(c, used_gpu(SKY), 3, 22)
    place(c, fu.carton(8, 6), 16, 22)
    place(c, neon_tag(), 25, 22)
    place(c, awning(30), 0, 9)
    lights(c, 4, 27, 11)
    return c


def crates() -> Canvas:
    """2x2: crates of used hardware, a big one at the back with an old monitor glowing azure and a coiled cable sticking out, two in
    front."""
    c = Canvas(32, 32)
    place(c, crate(26, 11), 3, 18)
    m = Canvas(11, 9)                             # the old monitor, its screen still on
    m.rect(1, 1, 9, 7, STEEL)
    m.rect(2, 2, 7, 6, AZURE)
    m.rect(3, 3, 5, 3, SKY)
    m.outline(INK)
    place(c, m, 5, 9)
    c.rect(18, 5, 22, 7, INK)                     # the coiled cable
    c.rect(19, 6, 21, 6, STEEL)
    place(c, crate(14, 10), 0, 31)
    place(c, crate(12, 9), 17, 31)
    return c


def glass_case() -> Canvas:
    """2x2: a lit glass display counter, a walnut frame with a glass top over used CPUs and RAM sticks on navy cloth, the glass's ice
    glint, a brown lip and a walnut front with a sky neon strip."""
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
    g.rect(2, 2, 29, 2, ICE)                      # the glass's glint
    g.pts(ICE, (3, 3), (4, 3), (3, 4))
    g.rect(1, 12, 30, 13, BROWN)
    g.rect(1, 15, 30, 15, SKY)
    g.outline(INK)
    place(c, g, 0, 31)
    return c


def gpu_rack() -> Canvas:
    """2x2: a pegboard stand of used graphics cards at night, a brown board on walnut feet with four cards hung on it, each with its RGB
    stripe lit in its own colour."""
    c = Canvas(32, 32)
    b = Canvas(32, 32)
    b.rect(3, 1, 28, 25, BROWN)
    b.rect(3, 1, 28, 1, SAND)
    for y in range(4, 25, 4):                     # the pegboard's holes
        for x in range(5, 28, 4):
            b.px(x, y, WALNUT)
    b.rect(6, 26, 7, 30, WALNUT)
    b.rect(24, 26, 25, 30, WALNUT)
    b.rect(3, 29, 28, 30, WALNUT)
    for x, y, stripe in ((6, 4, RED), (17, 4, LIME), (6, 14, SKY), (17, 14, ORANGE)):
        b.rect(x, y, x + 8, y + 6, STEEL)
        b.rect(x, y, x + 8, y, MIST)
        b.rect(x + 1, y + 2, x + 3, y + 4, INK)
        b.rect(x + 5, y + 2, x + 7, y + 4, INK)
        b.rect(x, y + 6, x + 8, y + 6, stripe)
    b.outline(INK)
    place(c, b, 0, 31)
    return c


def counter_end(side: str) -> Canvas:
    """1x1: an end of the sell counter on each side of the sell spot (`area_tiles.sell_spot` is its middle): a cash register with a lit
    lime display on the left end, a stack of paper bags on the right; the outer end is closed with ink."""
    c = Canvas(16, 16)
    t = counter()
    edge = 0 if side == "l" else 15
    t.rect(edge, 0, edge, 8, INK)
    place(c, t, 0, 15)
    if side == "l":
        r = Canvas(12, 9)
        r.rect(1, 3, 10, 7, STEEL)
        r.rect(1, 3, 10, 3, MIST)
        r.rect(2, 1, 6, 2, INK)
        r.rect(3, 1, 5, 1, LIME)
        r.pts(MIST, (8, 5), (9, 5), (8, 6))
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


# Marknad's hangings
def string_lights() -> Canvas:
    """A string of lights along the wall, sagging between hooks at the tile's edges, gold bulbs with paper cores; the same every tile,
    so a run of them is one string."""
    s = Canvas(16, 16)
    for x in range(16):
        s.px(x, 4 + round(2 * math.sin(math.pi * x / 16)), INK)
    for x in (3, 11):
        y = 5 + round(2 * math.sin(math.pi * x / 16))
        s.rect(x, y, x + 1, y + 2, GOLD)
        s.px(x, y + 1, PAPER)
    return s


def neon_like() -> Canvas:
    """The like in red neon on an ink board, as on the hall's roof."""
    s = Canvas(16, 16)
    sign_board(s)
    neon(s, thumb(5, 4), RED, MAROON)
    return s


def neon_quote() -> Canvas:
    """The quote, a speech bubble in sky neon on an ink board."""
    s = Canvas(16, 16)
    sign_board(s)
    neon(s, bubble(3, 4), SKY, NAVY)
    return s


def neon_reply() -> Canvas:
    """The reply arrow in lime neon on an ink board."""
    s = Canvas(16, 16)
    sign_board(s)
    neon(s, arrow(4, 5), LIME, FOREST)
    return s


def night_window() -> Canvas:
    """A window out on the square at night: a brown frame round navy glass, the neon of the street glowing azure at its foot."""
    w = Canvas(16, 16)
    lit_window(w, 3, 3, 10, 9, BROWN, NAVY, AZURE, sill=None)
    return w


# ------------------------------------------------------------------------------------------------- the kit rows
def kit() -> list[tuple[int, Canvas]]:
    return [
        (112, stall()), (114, crates()), (116, glass_case()), (118, gpu_rack()), (120, counter_end("l")), (121, counter_end("r")),
        (122, string_lights()), (123, neon_like()), (124, night_window()), (125, neon_quote()), (126, neon_reply()),
        (148, fu.rug(4, 2, edge=INK, field=NAVY, line=SKY, fringe=SAND)),
    ]


KIT_WHAT: dict[int, str] = {
    112: "market stall", 114: "crates of used hardware", 116: "glass case of used parts", 118: "graphics card pegboard",
    120: "counter end (cash register)", 121: "counter end (paper bags)", 122: "string of lights", 123: "neon like", 124: "window",
    125: "neon quote", 126: "neon reply arrow", 148: "rug",
}
