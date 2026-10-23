"""Fyndtrådar inside (`ts_ov_hub_F.png`, the hub tileset's Fyndtrådar sheet): the space station port of the map (23 Oct, Dennis's call
that each section's interiors take their town's sci-fi look; docs/ART-BIBLE.md section 12.9, "Startsidan and Fyndtrådar"). Dagens fynd
is a shop deck on the station: the town's hull plates for walls (`map_looks.hull_top`), a cabin wall of cloud panels with a lime band
over a pewter skirt (the cabins' fronts seen from inside), mist deck plates with cloud rivets underfoot and a hazard-striped plate at the
airlock, portholes on the stars, and the shop's fittings in pewter and steel with lime lights: a display counter of boxed hardware with
gold price tags, shelving units, cargo crates going out, a checkout console with a till screen.

The contract every look module keeps is in `look_s.py`'s docstring (and `looks.py`). Drawn in palette digits only: this sheet is
Fyndtrådar's alone. The two hub sheets keep the same slot for a piece both use (114, 152, 156, 157).
"""
from forge_art.furniture import INK, desk, place, rug
from forge_art.map_looks import hull_top
from forge_art.pix import Canvas

DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "123456789abcdef"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"

NEW_LOOK = True
DOORMAT = (GOLD, INK)        # the airlock's plate: gold striped in ink, the hatch's hazard stripes; with the deck's mist, pewter and cloud, five
STAIRS = None
LIT, INK_LINE = CLOUD, INK

# The end joint of the deck plate, by variant, kept off the tile's edges as in every set of the new look.
JOINTS = (4, 7, 10, 12)


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above: the town's hull plates (`map_looks.hull_top`), pewter in four plates with slate joints, their
    back edges lit cloud and two steel rivets each."""
    return hull_top()


def face() -> list[str]:
    """The north wall from inside, a cabin wall as the town's fronts are: the hull's pewter edge (2 rows) and an ink line where it meets
    the face, cloud panels (rows 3 to 10, where the portholes and screens hang) with a pewter joint every 16 px, a lime band, a pewter
    skirt with a slate line under it and an ink foot."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, PEWTER)
    c.rect(0, 2, 15, 2, INK)
    c.rect(0, 3, 15, 10, CLOUD)
    c.rect(15, 3, 15, 10, PEWTER)
    c.rect(0, 11, 15, 11, LIME)
    c.rect(0, 12, 15, 13, PEWTER)
    c.rect(0, 14, 15, 14, SLATE)
    c.rect(7, 12, 7, 13, SLATE)
    c.rect(15, 12, 15, 13, SLATE)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


def floor(v: int) -> list[str]:
    """Deck plates: mist plates a tile tall, a pewter joint under each and one end joint a tile, in a different place on each variant so
    the plates run in a broken bond, and a cloud rivet on each side of the end joint."""
    c = Canvas(16, 16)
    j = JOINTS[v]
    c.rect(0, 0, 15, 15, MIST)
    c.rect(0, 15, 15, 15, PEWTER)
    c.rect(j, 0, j, 14, PEWTER)
    c.pts(CLOUD, (j - 2, 2), (j + 2, 12))
    return c.rows()


# ------------------------------------------------------------------------------------------------- parts
def deck_desk(w: int = 30) -> Canvas:
    """A station desk: a pewter top lit cloud on its back and left edges, a steel front with a slate drawer and slate legs, a lime light
    strip for the lip of the top."""
    d = desk(w, top=PEWTER, lit=CLOUD, front=STEEL, shade=SLATE, leg=SLATE)
    d.rect(1, 8, w, 8, LIME)
    return d


def console_screen() -> Canvas:
    """A station screen on a slate stand: a steel bezel round a navy screen showing a post in lime (a header, an avatar and two lines)."""
    m = Canvas(16, 15)
    m.rect(1, 1, 14, 11, STEEL)
    m.rect(2, 2, 13, 10, NAVY)
    m.rect(2, 2, 13, 3, LIME)
    m.rect(3, 5, 4, 6, LIME)
    m.rect(6, 5, 12, 5, SKY)
    m.rect(6, 7, 10, 7, SKY)
    m.rect(3, 9, 11, 9, SKY)
    m.rect(7, 12, 8, 12, SLATE)
    m.rect(4, 13, 11, 13, SLATE)
    m.outline(INK)
    return m


def hydro_plant() -> Canvas:
    """A plant grown on the station: three greens in a steel pot with a lime grow light on its rim."""
    p = Canvas(12, 16)
    p.ellipse(6, 5, 5, 4.6, FOREST)
    p.ellipse(5, 4, 3.4, 3.2, LEAF)
    p.ellipse(4, 3, 1.6, 1.4, LIME)
    p.rect(3, 9, 8, 13, STEEL)
    p.rect(7, 10, 8, 13, SLATE)
    p.rect(3, 9, 8, 9, PEWTER)
    p.px(4, 11, LIME)
    p.outline(INK)
    return p


def till() -> Canvas:
    """A till: a pewter body lit cloud on top, a navy screen with a lime sum, rows of ink keys, a paper roll at the back."""
    t = Canvas(16, 13)
    t.rect(9, 1, 13, 3, PAPER)                         # the roll
    t.rect(1, 4, 14, 11, PEWTER)
    t.rect(1, 4, 14, 4, CLOUD)
    t.rect(2, 5, 7, 7, NAVY)                           # the screen
    t.rect(3, 6, 6, 6, LIME)
    for x in range(9, 14, 2):                          # the keys
        t.pts(INK, (x, 6), (x, 9))
    t.rect(2, 9, 7, 9, SLATE)                          # the drawer's slot
    t.outline(INK)
    return t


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


def crate(w: int, h: int, label: bool = True) -> Canvas:
    """A cargo crate in 3/4 view: a cloud top, a pewter front with a slate band and its right side in slate, a lime label."""
    b = Canvas(w + 2, h + 2)
    b.rect(1, 1, w, 3, CLOUD)
    b.rect(1, 4, w, h, PEWTER)
    b.rect(w - 2, 4, w, h, SLATE)
    b.rect(1, h - 2, w, h - 2, SLATE)
    if label:
        b.rect(3, 6, 6, 7, LIME)
    b.outline(INK)
    return b


# ------------------------------------------------------------------------------------------------- the shop deck
def reading_desk(plant: bool = True) -> Canvas:
    """2x2: a station desk with a screen showing a post and a plant in a steel pot beside it (slot 114, the same slot as Startsidan's
    reading desk with a plant)."""
    c = Canvas(32, 32)
    place(c, deck_desk(30), 0, 31)
    place(c, console_screen(), 16, 17)
    place(c, hydro_plant(), 2, 18)
    return c


def display_table() -> Canvas:
    """6x2: a long display counter, a cloud top with a paper edge over a steel skirt with a lime light strip, and boxed hardware on it,
    each box with a gold price tag: a graphics card, a monitor, a processor, a headset, a keyboard and a fan."""
    c = Canvas(96, 32)
    t = Canvas(96, 18)
    t.rect(1, 1, 94, 6, CLOUD)
    t.rect(1, 1, 94, 1, PAPER)
    t.rect(1, 1, 1, 6, PAPER)
    t.rect(1, 7, 94, 7, LIME)
    t.rect(1, 8, 94, 13, STEEL)
    t.rect(1, 13, 94, 13, SLATE)
    t.rect(3, 14, 4, 16, SLATE)
    t.rect(91, 14, 92, 16, SLATE)
    t.rect(47, 14, 48, 16, SLATE)
    t.outline(INK)
    place(c, t, 0, 31)
    place(c, box(12, 10, RED, DUSK), 1, 19)            # a graphics card
    place(c, box(13, 11, AZURE, ICE), 18, 19)          # a monitor
    place(c, box(9, 8, NAVY, PEWTER), 37, 19)          # a processor
    place(c, box(11, 9, VIOLET, LILAC), 51, 19)        # a headset
    place(c, box(14, 5, SLATE, CLOUD), 66, 19)         # a keyboard
    place(c, box(9, 10, ORANGE, SAND), 83, 19)         # a fan
    return c


# The stock of a shelving unit, a shelf at a time: (x, w, front, top) of each box, the left half in one family of colours and the right
# half in another, so a cell of the kit keeps its eight colours.
STOCK = {
    "cards": ((((4, 5, RED, MAROON), (10, 5, MAROON, RED)), ((4, 4, RED, MAROON), (9, 6, RED, MAROON)), ((4, 6, MAROON, RED), (11, 4, RED, MAROON))),
              (((17, 6, AZURE, ICE), (24, 4, NAVY, AZURE)), ((17, 4, NAVY, AZURE), (22, 6, AZURE, ICE)), ((17, 7, AZURE, ICE), (25, 3, NAVY, AZURE)))),
    "gear": ((((4, 6, VIOLET, LILAC), (11, 4, PLUM, VIOLET)), ((4, 4, PLUM, VIOLET), (9, 6, VIOLET, LILAC)), ((4, 5, VIOLET, LILAC), (10, 5, PLUM, VIOLET))),
             (((17, 5, ORANGE, SAND), (23, 5, RUST, ORANGE)), ((17, 7, ORANGE, SAND), (25, 3, RUST, ORANGE)), ((17, 4, RUST, ORANGE), (22, 6, ORANGE, SAND)))),
}


def gondola(stock: str) -> Canvas:
    """2x2: a pewter shelving unit of boxed hardware, three shelves on a slate back, a lime light strip along each with gold price tags
    on it. `cards`: graphics cards in red and monitors in azure; `gear`: headsets in violet and fans in orange."""
    c = Canvas(32, 32)
    c.rect(1, 1, 30, 30, PEWTER)
    c.rect(3, 3, 28, 28, SLATE)
    left, right = STOCK[stock]
    for k, y in enumerate((3, 12, 21)):
        for boxes, lift in ((left[k], k % 2), (right[k], (k + 1) % 2)):
            for x, w, front, top in boxes:
                c.rect(x, y + 2 + lift, x + w - 1, y + 3 + lift, top)
                c.rect(x, y + 4 + lift, x + w - 1, y + 7, front)
        c.rect(1, y + 8, 30, y + 8, LIME)              # the light strip
        for x in (6, 12, 19, 25):
            c.rect(x, y + 8, x + 1, y + 8, GOLD)
    c.rect(1, 30, 30, 30, SLATE)
    c.outline(INK)
    return c


def parcels() -> Canvas:
    """2x2: cargo crates waiting to go out, a big one at the back and two in front, each with a lime label."""
    c = Canvas(32, 32)
    place(c, crate(26, 13), 2, 18)
    place(c, crate(14, 11), 0, 31)
    place(c, crate(12, 9, label=False), 17, 31)
    return c


def checkout() -> Canvas:
    """2x2: a checkout console, a station desk with a till on it, its receipt running over the edge and down the front to the deck."""
    c = Canvas(32, 32)
    place(c, deck_desk(30), 0, 31)
    place(c, till(), 2, 18)
    for y in range(18, 31):                            # the receipt, a paper strip with dusk lines, curling on the deck
        c.rect(22, y, 25, y, PAPER)
        if y % 2:
            c.rect(23, y, 24, y, DUSK)
    c.rect(22, 30, 28, 31, PAPER)
    c.rect(24, 31, 27, 31, DUSK)
    return c


# ------------------------------------------------------------------------------------------------- hangings (rows 3 to 10 of the face)
def porthole() -> Canvas:
    """A porthole on the stars: a pewter ring in an ink rim round navy glass, three stars in it and a cloud glint."""
    w = Canvas(16, 16)
    w.ellipse(7.5, 7, 5.0, 4.6, INK)
    w.ellipse(7.5, 7, 4.0, 3.6, PEWTER)
    w.ellipse(7.5, 7, 2.9, 2.6, NAVY)
    w.pts(PAPER, (6, 6), (9, 8))
    w.px(8, 5, ICE)
    w.pts(CLOUD, (5, 5), (6, 4))
    return w


def clock() -> Canvas:
    """A station clock: an ink panel in a steel frame showing 12:0 in lime segments."""
    c = Canvas(16, 16)
    c.rect(1, 4, 14, 10, STEEL)
    c.rect(2, 5, 13, 9, INK)
    c.rect(3, 5, 3, 9, LIME)                           # 1
    c.rect(5, 5, 7, 5, LIME)                           # 2
    c.px(7, 6, LIME)
    c.rect(5, 7, 7, 7, LIME)
    c.px(5, 8, LIME)
    c.rect(5, 9, 7, 9, LIME)
    c.pts(LIME, (9, 6), (9, 8))                        # the colon
    c.rect(11, 5, 13, 9, LIME)                         # 0
    c.rect(12, 6, 12, 8, INK)
    return c


def sale_poster() -> Canvas:
    """A deal screen: a steel frame round a navy screen with a big gold price tag and its hole, lime glow lines under it, no words."""
    p = Canvas(16, 16)
    p.rect(2, 3, 13, 11, STEEL)
    p.rect(3, 4, 12, 10, NAVY)
    p.poly([(4, 7), (6.5, 4.5), (10, 4.5), (10, 9.5), (6.5, 9.5)], GOLD)
    p.px(6, 6, INK)
    p.px(6, 7, INK)
    p.rect(8, 6, 9, 6, ORANGE)
    p.rect(8, 8, 9, 8, ORANGE)
    p.rect(11, 6, 11, 9, LIME)
    p.rect(2, 3, 13, 3, INK)
    return p


# ------------------------------------------------------------------------------------------------- floor decor
def basket() -> Canvas:
    """A lime shopping basket left on the deck, a box in it, its steel handle up."""
    c = Canvas(16, 16)
    c.rect(3, 4, 12, 4, STEEL)                         # the handle
    c.rect(3, 4, 3, 7, STEEL)
    c.rect(12, 4, 12, 7, STEEL)
    c.rect(5, 6, 10, 8, AZURE)                         # a box in it
    c.rect(2, 8, 13, 13, LIME)
    c.rect(2, 8, 13, 8, PAPER)
    for x in (4, 7, 10):
        c.rect(x, 10, x + 1, 11, FOREST)
    c.outline(INK)
    return c


# ------------------------------------------------------------------------------------------------- the kit rows
def kit() -> list[tuple[int, Canvas]]:
    return [
        (114, reading_desk()), (120, display_table()),
        (144, gondola("cards")), (146, parcels()), (148, checkout()), (150, gondola("gear")),
        (152, rug(4, 2, edge=SLATE, field=STEEL, line=LIME, fringe=GOLD)),
        (156, porthole()), (157, clock()), (173, sale_poster()),
        (174, basket()),
    ]


KIT_WHAT: dict[int, str] = {
    114: "reading desk (plant and screen)", 120: "display table of boxed hardware", 144: "shop shelf (cards and monitors)", 146: "parcels",
    148: "checkout counter", 150: "shop shelf (headsets and fans)", 152: "rug", 156: "window", 157: "clock", 173: "deal poster",
    174: "shopping basket",
}
