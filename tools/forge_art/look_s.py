"""Startsidan inside (`ts_ov_hub_S.png`, the hub tileset's Startsidan sheet): the white hologram city of the map (23 Oct, Dennis's call
that each section's interiors take their town's sci-fi look; docs/ART-BIBLE.md section 12.9, "Startsidan and Fyndtrådar"). The forum
index is a white reading room: the town's white blocks for walls (`map_looks.white_top`), a white panel wall with a light seam of aqua
over teal, white slabs underfoot with an aqua light node now and then, and white furniture that glows: holo screens showing a post,
archive shelves of thread binders with aqua shelf lights, a white lounge sofa with teal cushions, a holo news stand.

The contract every look module keeps (`looks.py` collects them; `interiors.py` and `tilesets.py` read them):

- `fill()`, `face()`, `floor(v)`: the skin, five colours a frame, ink counted (`interiors.py` has the rules of the wall autotile).
- `LIT`, `INK_LINE`: the colours of a wall frame's lit lip and its contour.
- `NEW_LOOK`: True once the set is drawn in the new look: its exit and boss doors are drawn from the skin, with `DOORMAT` the field and
  stripe colours of the mat in the exit, and a face's ends carry no lit lip.
- `STAIRS`: "wood" or "metal" (or a ramp of six colours) in a set whose houses have a second floor, else None.
- `kit()`: the pieces of the kit rows, slot -> `Canvas` (slots 112 to 175, `furniture.kit` slices them; a piece's slot is its top left
  tile), and `KIT_WHAT`: slot -> the words `props.csv` and `tools/world_rooms.py` use for it. Keep a slot once a row points at it.

Drawn in palette digits only: this sheet is Startsidan's alone (`tilesets.py` gives the hub one sheet an area), so the slot letters are
not needed. Fyndtrådar's sheet is `look_f.py`; the two keep the same slot for a piece both use (114, 152, 156, 157).
"""
from forge_art.furniture import INK, desk, place, rug
from forge_art.map_looks import white_top
from forge_art.pix import Canvas

DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "123456789abcdef"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"

NEW_LOOK = True
DOORMAT = (TEAL, AQUA)       # a teal mat striped in the aqua of the light seams: with the floor's paper and cloud and the ink, five
STAIRS = None
LIT, INK_LINE = PAPER, INK

# The end joint of the floor's slab, by variant, kept off the tile's edges (as in every set of the new look), and the variants that
# carry an aqua light node in their joint.
JOINTS = (4, 7, 10, 12)
NODES = (1, 3)


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above: the town's white block (`map_looks.white_top`), cloud lit paper on its back edge, a mist joint
    on its south and east sides and an aqua light seam across it."""
    return white_top()


def face() -> list[str]:
    """The north wall from inside: the block's cloud top (2 rows) and an ink line where it meets the face, a white paper panel (rows 3 to
    10, where the hangings go) with a cloud joint every 16 px, a light seam of aqua over teal, a cloud base and an ink skirting."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, CLOUD)
    c.rect(0, 2, 15, 2, INK)
    c.rect(0, 3, 15, 10, PAPER)
    c.rect(15, 3, 15, 10, CLOUD)
    c.rect(0, 11, 15, 11, AQUA)
    c.rect(0, 12, 15, 12, TEAL)
    c.rect(0, 13, 15, 14, CLOUD)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


def floor(v: int) -> list[str]:
    """White slabs: paper in courses a tile tall, a cloud joint under each course and one end joint a tile, in a different place on each
    variant so the slabs run in a broken bond; two variants of four carry an aqua light node where the end joint meets the course's."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, PAPER)
    c.rect(0, 15, 15, 15, CLOUD)
    c.rect(JOINTS[v], 0, JOINTS[v], 14, CLOUD)
    if v in NODES:
        c.rect(JOINTS[v] - 1, 15, JOINTS[v] + 1, 15, AQUA)
    return c.rows()


# ------------------------------------------------------------------------------------------------- parts
def white_desk(w: int = 30) -> Canvas:
    """A white desk: a cloud top lit paper on its back and left edges, a mist front with a pewter drawer and pewter legs, and an aqua
    light strip for the lip of the top."""
    d = desk(w, top=CLOUD, lit=PAPER, front=MIST, shade=PEWTER, leg=PEWTER)
    d.rect(1, 8, w, 8, AQUA)
    return d


def holo_screen() -> Canvas:
    """A holo screen on a white stand, showing a post as the town's post cards do: a teal title bar and edge round a pale ice page, a teal
    avatar and pewter lines of text, the stand's paper post and its cloud foot."""
    m = Canvas(16, 15)
    m.rect(1, 1, 14, 10, TEAL)
    m.rect(2, 2, 13, 9, ICE)
    m.rect(2, 2, 13, 3, TEAL)
    m.rect(3, 5, 4, 6, TEAL)                           # the avatar
    m.rect(6, 5, 12, 5, PEWTER)
    m.rect(6, 6, 10, 6, PEWTER)
    m.rect(3, 8, 11, 8, PEWTER)
    m.rect(7, 11, 8, 12, PAPER)                        # the stand
    m.rect(4, 13, 11, 13, CLOUD)
    m.outline(INK)
    return m


def binders(cols: tuple[str, ...]) -> Canvas:
    """Thread binders standing in a row, white cases with a coloured spine light each."""
    b = Canvas(len(cols) * 4 + 1, 12)
    for i, col in enumerate(cols):
        x = 1 + i * 4
        b.rect(x, 1, x + 2, 10, CLOUD)
        b.rect(x, 1, x, 10, PAPER)
        b.rect(x + 1, 3, x + 1, 8, col)
    b.outline(INK)
    return b


def white_pot_plant() -> Canvas:
    """A small plant in a white pot: three greens (the shared plant's leaves) over a paper pot with a cloud shade."""
    p = Canvas(12, 16)
    p.ellipse(6, 5, 5, 4.6, FOREST)
    p.ellipse(5, 4, 3.4, 3.2, LEAF)
    p.ellipse(4, 3, 1.6, 1.4, LIME)
    p.rect(3, 9, 8, 13, PAPER)
    p.rect(7, 10, 8, 13, CLOUD)
    p.rect(3, 9, 8, 9, AQUA)                           # the pot's lit rim
    p.outline(INK)
    return p


# ------------------------------------------------------------------------------------------------- the reading room
def reading_desk(plant: bool = False) -> Canvas:
    """2x2: a white reading desk with a holo screen showing a post, and a row of thread binders (or a plant) beside it."""
    c = Canvas(32, 32)
    place(c, white_desk(30), 0, 31)
    if plant:
        place(c, holo_screen(), 16, 17)
        place(c, white_pot_plant(), 2, 18)
    else:
        place(c, holo_screen(), 0, 17)
        place(c, binders((TEAL, AQUA, TEAL)), 17, 18)
    return c


def bookcase() -> Canvas:
    """2x2: a white archive shelf of thread binders, three shelves on a pewter back, its top and left edge lit paper, its right side in
    mist shade, an aqua light under each shelf's lip."""
    c = Canvas(32, 32)
    c.rect(1, 1, 30, 30, CLOUD)
    c.rect(1, 1, 30, 2, PAPER)                         # the top, seen from above
    c.rect(1, 3, 1, 28, PAPER)                         # the lit left side
    c.rect(28, 3, 30, 28, MIST)                        # the right side in shade
    c.rect(1, 29, 30, 30, MIST)                        # the plinth
    spines = (TEAL, ICE, AQUA, TEAL, PAPER, AQUA, TEAL, ICE)
    for k, y in enumerate((4, 12, 20)):
        c.rect(3, y, 26, y + 6, PEWTER)               # the back of a shelf
        x, n = 4, k
        while x + 2 <= 25:
            h = 5 if (n % 3) else 6
            c.rect(x, y + 7 - h, x + 1, y + 6, spines[n % len(spines)])
            x += 3 if n % 4 != 3 else 4               # a gap now and then
            n += 1
        c.rect(3, y + 7, 26, y + 7, AQUA)              # the shelf's light
    c.outline(INK)
    return c


def sofa() -> Canvas:
    """2x2: a white lounge sofa seen from the front, cloud lit paper on the back and the arms, mist shade, two teal cushions lit aqua,
    an aqua glow under its seat for feet."""
    s = Canvas(32, 22)
    s.rect(4, 1, 27, 9, CLOUD)                         # the back
    s.rect(5, 1, 26, 1, PAPER)
    s.rect(4, 8, 27, 9, MIST)
    for x0, x1 in ((1, 5), (26, 30)):                  # the arms
        s.rect(x0, 5, x1, 17, CLOUD)
        s.rect(x0 + 1, 5, x1 - 1, 5, PAPER)
        s.rect(x0, 16, x1, 17, MIST)
    s.rect(6, 10, 25, 13, CLOUD)                       # the seat, two cushions
    s.rect(6, 10, 25, 10, PAPER)
    s.rect(15, 10, 15, 13, MIST)
    s.rect(6, 14, 25, 17, MIST)                        # the front of the seat
    s.rect(7, 4, 11, 8, TEAL)                          # the cushions
    s.rect(7, 4, 11, 4, AQUA)
    s.rect(20, 4, 24, 8, TEAL)
    s.rect(20, 4, 24, 4, AQUA)
    s.rect(3, 18, 28, 18, AQUA)                        # the glow under it
    s.outline(INK)
    c = Canvas(32, 32)
    place(c, s, 0, 31)
    return c


def paper_rack() -> Canvas:
    """1x1: a holo news stand: a white post on a cloud foot under a floating ice page, its masthead teal and its lines pewter, an aqua
    glow at the post's top."""
    c = Canvas(16, 16)
    c.rect(3, 1, 12, 8, ICE)                           # the page
    c.rect(3, 1, 12, 2, TEAL)
    c.rect(4, 4, 11, 4, PEWTER)
    c.rect(4, 6, 9, 6, PEWTER)
    c.outline(INK)
    p = Canvas(16, 16)
    p.rect(7, 10, 8, 13, PAPER)                        # the post
    p.rect(8, 10, 8, 13, CLOUD)
    p.rect(5, 14, 10, 14, CLOUD)                       # the foot
    p.outline(INK)
    for y in range(16):
        for x in range(16):
            if c.get(x, y) != ".":
                p.px(x, y, c.get(x, y))
    p.rect(6, 10, 9, 10, AQUA)                         # the emitter
    return p


def plant() -> Canvas:
    """1x1: a plant in a white pot."""
    c = Canvas(16, 16)
    place(c, white_pot_plant(), 2, 15)
    return c


# ------------------------------------------------------------------------------------------------- hangings (rows 3 to 10 of the face)
def tall_window() -> Canvas:
    """A window on the white city: a cloud frame round two ice panes, white towers in them with an aqua light on one, a mist sill."""
    w = Canvas(16, 16)
    w.rect(2, 3, 13, 11, CLOUD)
    w.rect(3, 4, 7, 10, ICE)
    w.rect(9, 4, 12, 10, ICE)
    w.rect(4, 7, 5, 10, PAPER)                         # the towers
    w.rect(6, 8, 7, 10, PAPER)
    w.rect(10, 6, 11, 10, PAPER)
    w.px(10, 7, AQUA)
    w.px(5, 8, AQUA)
    w.rect(1, 11, 14, 11, MIST)
    w.rect(2, 3, 13, 3, INK)
    w.rect(2, 3, 2, 10, INK)
    w.rect(13, 3, 13, 10, INK)
    return w


def clock() -> Canvas:
    """A white wall clock in an aqua ring of light, teal hands."""
    c = Canvas(16, 16)
    c.ellipse(8, 7.5, 4.0, 4.0, AQUA)
    c.ellipse(8, 7.5, 3.0, 3.0, PAPER)
    c.pts(TEAL, (8, 5), (8, 6), (8, 7), (9, 7), (10, 7))
    c.px(8, 4, INK)
    return c


def index_board(half: str) -> Canvas:
    """One half of the forum index as a big post card on the wall, `l` or `r`: a teal title bar and edge round an ice card, a bar for
    each section in its colour (Startsidan sky, Marknad orange, Fyndtrådar lime, Stationära sand, Grafikkort red, Kylning navy, Övriga
    violet), each with a pewter line of threads after it. No words."""
    b = Canvas(16, 16)
    x0, x1 = (1, 15) if half == "l" else (0, 14)
    b.rect(x0, 3, x1, 11, TEAL)
    b.rect(x0 + (1 if half == "l" else 0), 5, x1 - (0 if half == "l" else 1), 10, ICE)
    bars = (SKY, ORANGE, LIME, SAND) if half == "l" else (RED, NAVY, VIOLET)
    for i, col in enumerate(bars):
        y = 6 + i
        x = 3 if half == "l" else 1
        b.rect(x, y, x + 2, y, col)
        b.rect(x + 4, y, x + (9 if i % 2 else 11), y, PEWTER)
    return b


def like_poster() -> Canvas:
    """A holo panel of the Like: a gold thumb up on teal, in an aqua frame of light."""
    p = Canvas(16, 16)
    p.rect(3, 3, 12, 11, AQUA)
    p.rect(4, 4, 11, 10, TEAL)
    thumb = ["..0...", ".0a0..", ".0a0..", "00aa00", "0aaaa0", "0aaaa0", "000000"]
    for y, row in enumerate(thumb):
        for x, ch in enumerate(row):
            if ch != ".":
                p.px(5 + x, 4 + y, INK if ch == "0" else GOLD)
    return p


# ------------------------------------------------------------------------------------------------- the kit rows
def kit() -> list[tuple[int, Canvas]]:
    return [
        (112, reading_desk()), (114, reading_desk(plant=True)), (116, bookcase()), (118, sofa()),
        (126, paper_rack()), (127, plant()),
        (152, rug(4, 2, edge=TEAL, field=ICE, line=AQUA, fringe=PAPER)),
        (156, tall_window()), (157, clock()), (158, index_board("l")), (159, index_board("r")), (172, like_poster()),
    ]


KIT_WHAT: dict[int, str] = {
    112: "reading desk (screen and binders)", 114: "reading desk (plant and screen)", 116: "bookcase of binders", 118: "sofa",
    126: "newspaper rack", 127: "plant", 152: "rug", 156: "window", 157: "clock", 158: "forum index (left)", 159: "forum index (right)",
    172: "Like poster",
}
