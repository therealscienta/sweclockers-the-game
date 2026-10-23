"""Övriga ämnen (`ts_ov_ovriga.png`): the off-topic den, in the look of the physical forum (23 Oct, docs/ART-BIBLE.md section 12.9).
An ochre carpet, the same slate wall top as Stationära so the building reads as one, plum wallpaper with violet stripes over a walnut
wainscot on the north wall, and the things of a lounge where people talk about anything: a teal sofa with a coffee table and the
pizza boxes, a TV with a console and two beanbags in front of it, an arcade cabinet and a chess table, and in Stortrollet's hall the
gaming-chair throne, the battlestation he posts from, an RGB tower and a drinks cooler.

The contract every look module keeps (`looks.py` collects them; `interiors.py` and `tilesets.py` read them):

- `fill()`, `face()`, `floor(v)`: the skin, five colours a frame, ink counted (`interiors.py` has the rules of the wall autotile).
- `LIT`, `INK_LINE`: the colours of a wall frame's lit lip and its contour.
- `NEW_LOOK`: True once the set is drawn in the look of the physical forum (docs/ART-BIBLE.md section 12.9): its exit and boss doors
  are drawn from the skin, with `DOORMAT` the field and stripe colours of the mat in the exit, and a face's ends carry no lit lip.
- `STAIRS`: "wood" or "metal" in a set whose houses have a second floor, else None.
- `kit()`: the pieces of the kit rows, slot -> `Canvas` (slots 112 to 175, `furniture.kit` slices them; a piece's slot is its top left
  tile), and `KIT_WHAT`: slot -> the words `props.csv` and `tools/world_rooms.py` use for it. Keep a slot once a row points at it.
"""
from forge_art.furniture import INK, clock, place, rug, window
from forge_art.pix import Canvas

DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD = "123456789a"
FOREST, LIME, NAVY, SKY, VIOLET = "bcdef"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"

NEW_LOOK = True
DOORMAT = (PLUM, OAK)
STAIRS = None
LIT, INK_LINE = STEEL, INK


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above, as Stationära's (the building is one): slate with dusk joints, courses 8 tall, staggered."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SLATE)
    c.rect(0, 7, 15, 7, DUSK)
    c.rect(0, 15, 15, 15, DUSK)
    c.rect(0, 0, 0, 6, DUSK)
    c.rect(8, 8, 8, 14, DUSK)
    return c.rows()


def face() -> list[str]:
    """The north wall from inside: the slate top (2 rows and an ink line), plum wallpaper with a violet stripe every 8 (rows 3 to 11,
    where the hangings go), a violet rail, a walnut wainscot with ink panel joints and an ink skirting."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, SLATE)
    c.rect(0, 2, 15, 2, INK)
    c.rect(0, 3, 15, 11, PLUM)
    for x in (3, 11):
        c.rect(x, 3, x, 11, VIOLET)
    c.rect(0, 12, 15, 12, VIOLET)
    c.rect(0, 13, 15, 14, WALNUT)
    for x in (7, 15):
        c.rect(x, 13, x, 14, INK)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


def floor(v: int) -> list[str]:
    """An ochre carpet with a fine diamond lattice of oak loops, 4 apart, which repeats every 8 px so the four variants tile without a
    seam; a variant leaves one loop out or turns one sand where the pile is worn, too small a change to read as a speck."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, OCHRE)
    for y in range(16):
        for x in range(0, 16, 4):
            if (x - y) % 8 == 0:
                c.px(x, y, OAK)
    if v == 1:
        c.px(8, 8, OCHRE)
    elif v == 2:
        c.px(4, 12, SAND)
    elif v == 3:
        c.px(12, 4, OCHRE)
        c.px(0, 8, SAND)
    return c.rows()


# ------------------------------------------------------------------------------------------------- the den's furniture
def sofa() -> Canvas:
    """3x2: a teal three-seat sofa facing the room: a backrest of three cushions, round arms, three seat cushions, a lilac throw
    pillow in the left corner and walnut feet."""
    c = Canvas(48, 32)
    c.rect(4, 7, 43, 19, TEAL)                     # the backrest
    c.rect(4, 7, 43, 7, AQUA)
    for x in (17, 30):                              # the seams between its cushions
        c.rect(x, 8, x, 19, PINE)
    c.rect(4, 8, 43, 8, TEAL)
    c.rect(4, 19, 43, 19, PINE)
    for x0 in (1, 39):                              # the arms
        c.rect(x0, 13, x0 + 7, 27, TEAL)
        c.rect(x0, 13, x0 + 7, 13, AQUA)
        c.rect(x0 + 1, 12, x0 + 6, 12, AQUA)
        c.rect(x0, 14, x0, 27, AQUA)
        c.rect(x0 + 7, 14, x0 + 7, 27, PINE)
    c.rect(9, 20, 38, 23, TEAL)                     # the seat cushions, their lit front edge, then their front
    c.rect(9, 20, 38, 20, AQUA)
    c.rect(9, 24, 38, 27, PINE)
    for x in (18, 29):
        c.rect(x, 20, x, 27, INK)
    c.rect(1, 28, 46, 28, PINE)                     # the base
    c.rect(10, 12, 17, 18, LILAC)                   # the pillow, a square leaning on the backrest with its corners pinched
    c.rect(16, 13, 17, 18, PLUM)
    c.rect(10, 18, 17, 18, PLUM)
    c.pts(TEAL, (10, 12), (17, 12))
    c.pts(PINE, (10, 18), (17, 18))
    c.px(13, 15, PLUM)
    for x in (3, 43):
        c.rect(x, 29, x + 1, 30, WALNUT)
    c.outline(INK)
    return c


def coffee_table() -> Canvas:
    """3x1: a low walnut table in front of the sofa with the den's one stack of pizza boxes and a can of soda."""
    c = Canvas(48, 16)
    c.rect(2, 8, 45, 11, BROWN)                     # the top, lit at its back edge
    c.rect(2, 8, 45, 8, OAK)
    c.rect(2, 12, 45, 12, WALNUT)
    for x in (4, 42):
        c.rect(x, 13, x + 1, 14, WALNUT)
    c.outline(INK)
    for y0, x0 in ((6, 9), (3, 10)):                 # two boxes, the top one a little askew
        box = Canvas(18, 6)
        box.rect(1, 1, 16, 3, CREAM)
        box.rect(1, 4, 16, 4, SAND)
        box.rect(10, 2, 12, 2, RED)
        box.outline(INK)
        c.stamp(box.rows(), x0, y0)
    can = Canvas(5, 8)
    can.rect(1, 1, 3, 6, RED)
    can.rect(1, 1, 3, 1, MIST)
    can.rect(1, 4, 3, 4, PAPER)
    can.outline(INK)
    c.stamp(can.rows(), 33, 2)
    return c


def tv_bench() -> Canvas:
    """3x2: a walnut TV bench with a big slate CRT showing a game (a sky, a hill and a little red figure), the console beside it
    with its pad, and game boxes on the open shelf."""
    c = Canvas(48, 32)
    c.rect(1, 19, 46, 21, BROWN)                    # the bench: a top lit at its back edge, a front with an open shelf and a door
    c.rect(1, 19, 46, 19, OAK)
    c.rect(1, 22, 46, 28, WALNUT)
    c.rect(3, 23, 22, 27, INK)
    for x, col in ((4, RED), (7, NAVY), (10, GOLD), (13, RED)):
        c.rect(x, 24, x + 2, 27, col)
    c.rect(25, 23, 44, 27, BROWN)
    c.rect(25, 23, 44, 23, OAK)
    c.px(27, 25, OAK)
    for x in (2, 44):
        c.rect(x, 29, x + 1, 29, WALNUT)
    tv = Canvas(28, 20)
    tv.rect(1, 1, 26, 18, SLATE)
    tv.rect(1, 1, 26, 1, STEEL)
    tv.rect(1, 1, 1, 14, STEEL)
    tv.rect(23, 2, 26, 18, DUSK)
    tv.rect(3, 3, 20, 13, INK)
    tv.rect(4, 4, 19, 12, AZURE)                    # the screen: a sky, a hill, a figure on it
    tv.rect(4, 11, 19, 12, LEAF)
    tv.rect(12, 10, 19, 10, LEAF)
    tv.rect(14, 9, 18, 9, LEAF)
    tv.rect(7, 9, 8, 10, RED)
    tv.px(5, 5, ICE)
    tv.pts(STEEL, (24, 15), (25, 15))
    tv.outline(INK)
    place(c, tv, 3, 19)
    con = Canvas(14, 8)                             # the console: a pale box with a lime light, its pad in front
    con.rect(1, 1, 12, 3, CLOUD)
    con.rect(1, 4, 12, 6, MIST)
    con.rect(9, 1, 12, 6, STEEL)
    con.px(3, 5, LIME)
    con.outline(INK)
    place(c, con, 31, 19)
    c.rect(33, 19, 39, 19, DUSK)
    c.pts(INK, (32, 19), (40, 19))
    return c


def beanbags() -> Canvas:
    """2x1: two beanbags in front of the TV, a lilac one and a red one, slumped where somebody sat."""
    c = Canvas(32, 16)
    for x0, lit, base, shade in ((0, LILAC, VIOLET, PLUM), (16, ORANGE, RED, MAROON)):
        bag = Canvas(16, 16)
        bag.ellipse(8.0, 10.5, 7.2, 4.6, base)      # a squat sack with a softer lump on top
        bag.ellipse(7.0, 7.5, 5.0, 3.6, base)
        bag.ellipse(5.5, 6.5, 3.0, 2.0, lit)
        bag.rect(6, 9, 9, 9, shade)                 # the dent where somebody sat
        bag.ellipse(12.5, 11.5, 2.4, 2.8, shade)
        bag.rect(3, 14, 12, 14, shade)
        bag.outline(INK)
        c.stamp(bag.rows(), x0, 0)
    return c


def arcade() -> Canvas:
    """2x2: an arcade cabinet in violet with a lilac lit edge and a plum side: a gold marquee with red stars and no words, a navy screen
    of a shooter (a row of red foes, a lime ship), a control panel with a red joystick and two buttons, and a coin door."""
    c = Canvas(32, 32)
    cab = Canvas(28, 31)
    cab.rect(1, 1, 22, 29, VIOLET)
    cab.rect(23, 2, 26, 29, PLUM)                  # the side, in shade
    cab.rect(1, 1, 1, 29, LILAC)
    cab.rect(2, 1, 21, 5, GOLD)                    # the marquee
    cab.pts(RED, (5, 3), (11, 3), (17, 3))
    cab.pts(RED, (4, 3), (6, 3), (5, 2), (5, 4), (10, 3), (12, 3), (11, 2), (11, 4), (16, 3), (18, 3), (17, 2), (17, 4))
    cab.rect(2, 6, 21, 6, INK)
    cab.rect(3, 7, 20, 16, INK)                    # the screen in its bezel
    cab.rect(4, 8, 19, 15, NAVY)
    for x in (6, 9, 12, 15):
        cab.rect(x, 9, x + 1, 9, RED)
    cab.rect(10, 14, 12, 14, LIME)
    cab.px(11, 13, LIME)
    cab.px(17, 11, PAPER)
    cab.rect(2, 17, 21, 19, MIST)                  # the control panel
    cab.rect(6, 15, 6, 17, INK)
    cab.rect(5, 15, 7, 15, RED)
    cab.pts(GOLD, (13, 18), (14, 18))
    cab.pts(SKY, (16, 18), (17, 18))
    cab.rect(2, 20, 21, 20, INK)
    cab.rect(8, 22, 15, 27, PLUM)                  # the coin door
    cab.pts(GOLD, (10, 24), (13, 24))
    cab.outline(INK)
    place(c, cab, 2, 31)
    return c


def chess_table() -> Canvas:
    """2x2: a small walnut table with a game of chess under way, a teal stool on each side."""
    c = Canvas(32, 32)
    t = Canvas(22, 22)
    t.rect(1, 1, 20, 9, BROWN)                     # the top, lit at its back edge, then the apron and four legs
    t.rect(1, 1, 20, 1, OAK)
    t.rect(1, 10, 20, 12, WALNUT)
    for x in (2, 18):
        t.rect(x, 13, x + 1, 19, WALNUT)
    t.outline(INK)
    for row in range(3):                            # the board, its squares 2x2
        for col in range(6):
            t.rect(5 + col * 2, 3 + row * 2, 6 + col * 2, 4 + row * 2, CREAM if (row + col) % 2 == 0 else WALNUT)
    t.rect(7, 1, 7, 3, PAPER)                      # a few pieces standing on it
    t.rect(11, 2, 11, 4, INK)
    t.rect(14, 4, 14, 6, PAPER)
    t.pts(INK, (9, 6), (9, 7))
    place(c, t, 5, 29)
    for x0 in (0, 26):                              # the stools
        st = Canvas(7, 12)
        st.ellipse(3.5, 2.0, 3.0, 1.5, TEAL)
        st.rect(1, 1, 5, 1, AQUA)
        st.rect(3, 4, 3, 10, WALNUT)
        st.rect(1, 10, 5, 10, WALNUT)
        st.outline(INK)
        place(c, st, x0 - (1 if x0 else 0), 31)
    return c


def throne() -> Canvas:
    """2x2: Stortrollet's throne, a racing-style gaming chair facing the room on a plum dais with a gold edge: red wings and bolsters
    round an ink panel with a maroon stripe, ink arms, a red seat, a five-star base on wheels, and a gold crown left on the headrest."""
    c = Canvas(32, 32)
    c.rect(1, 25, 30, 29, PLUM)                     # the dais
    c.rect(1, 25, 30, 25, VIOLET)
    c.rect(1, 28, 30, 28, GOLD)
    c.rect(8, 5, 23, 8, RED)                        # the wings of the headrest, then the back
    c.rect(10, 9, 21, 17, RED)
    c.rect(8, 5, 23, 5, ORANGE)
    c.rect(8, 5, 8, 8, ORANGE)
    c.rect(12, 7, 19, 16, INK)
    c.rect(15, 7, 16, 16, MAROON)
    c.pts(DUSK, (12, 6), (13, 6), (18, 6), (19, 6))  # the belt slots
    c.rect(5, 14, 8, 15, DUSK)                      # the arms
    c.rect(23, 14, 26, 15, DUSK)
    c.rect(6, 16, 7, 19, INK)
    c.rect(24, 16, 25, 19, INK)
    c.rect(9, 18, 22, 19, RED)                      # the seat
    c.rect(9, 18, 22, 18, ORANGE)
    c.rect(9, 20, 22, 21, MAROON)
    c.rect(15, 22, 16, 22, DUSK)                    # the lift and the base, its wheels on the dais
    c.rect(8, 23, 23, 23, DUSK)
    c.pts(INK, (7, 24), (12, 24), (19, 24), (24, 24))
    c.rect(12, 2, 19, 3, GOLD)                      # the crown
    c.pts(GOLD, (12, 1), (15, 1), (16, 1), (19, 1))
    c.px(15, 2, RED)
    c.outline(INK)
    return c


def battlestation() -> Canvas:
    """2x2: the troll's battlestation, a dark desk with three monitors full of red posts, a keyboard lit violet, a lime can of energy
    drink and an RGB strip along its front."""
    c = Canvas(32, 32)
    d = Canvas(32, 15)
    d.rect(1, 1, 30, 5, DUSK)                        # the top, lit at its back edge, the front with its strip, the legs
    d.rect(1, 1, 30, 1, SLATE)
    d.rect(1, 6, 30, 8, INK)
    d.rect(3, 7, 28, 7, VIOLET)
    d.rect(2, 9, 3, 13, DUSK)
    d.rect(28, 9, 29, 13, DUSK)
    d.outline(INK)
    d.rect(9, 3, 22, 4, INK)                        # the keyboard, its keys lit
    for x in range(10, 22, 2):
        d.px(x, 3, VIOLET)
    place(c, d, 0, 31)
    for x0, w, top in ((0, 10, 6), (10, 12, 3), (22, 10, 6)):   # three monitors, the middle one bigger
        m = Canvas(w, 18 - top)
        m.rect(1, 1, w - 2, 14 - top - 1, SLATE)
        m.rect(2, 2, w - 3, 14 - top - 2, NAVY)
        for k, y in enumerate(range(3, 14 - top - 2, 2)):
            m.rect(3, y, 3 + (w - 7 - (k % 2) * 2), y, RED)
        m.rect(w // 2 - 1, 14 - top, w // 2, 16 - top, INK)
        m.outline(INK)
        place(c, m, x0, 18)
    can = Canvas(5, 8)
    can.rect(1, 1, 3, 6, LIME)
    can.rect(1, 1, 3, 1, MIST)
    can.rect(3, 2, 3, 6, FOREST)
    can.outline(INK)
    place(c, can, 25, 21)
    return c


def rgb_tower() -> Canvas:
    """1x2: a big black gaming PC on the floor, three RGB fans glowing through its mesh front, a glass side with the red card inside."""
    c = Canvas(16, 32)
    c.rect(1, 3, 14, 29, INK)
    c.rect(1, 3, 14, 3, SLATE)
    c.rect(2, 4, 10, 28, DUSK)
    for cy, ring in ((8.5, LIME), (16.5, VIOLET), (24.5, AQUA)):
        c.ellipse(6.0, cy, 3.4, 3.4, ring)
        c.ellipse(6.0, cy, 2.2, 2.2, INK)
        c.rect(5, int(cy) - 1, 6, int(cy), SLATE)
    c.rect(11, 4, 13, 28, PINE)                    # the glass side, the card inside
    c.rect(11, 12, 13, 13, RED)
    c.px(11, 5, AQUA)
    c.pts(DUSK, (2, 30), (12, 30))
    c.outline(INK)
    return c


def fridge() -> Canvas:
    """2x2: a drinks cooler with a glass door: three shelves of cans in lime, red and teal, a mist case with a steel side and a grille."""
    c = Canvas(32, 32)
    f = Canvas(26, 31)
    f.rect(1, 1, 20, 28, MIST)
    f.rect(21, 2, 24, 28, STEEL)
    f.rect(1, 1, 20, 1, CLOUD)
    f.rect(3, 3, 18, 23, INK)                      # the door: a glass front over three shelves
    f.rect(4, 4, 17, 22, ICE)
    for y in (9, 15, 21):
        f.rect(4, y, 17, y, STEEL)
        for k, x in enumerate(range(5, 17, 3)):
            f.rect(x, y - 4, x + 1, y - 1, (LIME, RED, TEAL)[(k + y) % 3])
    f.rect(19, 8, 19, 16, INK)                     # the handle
    f.rect(3, 25, 18, 27, INK)                     # the grille
    for x in range(5, 18, 3):
        f.rect(x, 26, x + 1, 26, STEEL)
    f.outline(INK)
    place(c, f, 3, 31)
    return c


# hangings: one tile each, drawn over the wallpaper (rows 3 to 11; keep inside them)
def cat_poster() -> Canvas:
    """A framed photo of a ginger cat on aqua, the off-topic forum's oldest subject, no words."""
    p = Canvas(16, 16)
    p.rect(3, 3, 12, 11, OAK)
    p.rect(4, 4, 11, 10, AQUA)
    p.rect(5, 6, 10, 9, ORANGE)
    p.pts(ORANGE, (5, 5), (10, 5), (6, 10), (7, 10), (8, 10), (9, 10))
    p.pts(INK, (6, 7), (9, 7))
    p.pts(CREAM, (7, 8), (8, 8), (7, 9), (8, 9))
    p.px(7, 8, RED)
    return p


def dartboard() -> Canvas:
    """A dartboard on the wall: ink, cream and red rings, a gold dart in it."""
    d = Canvas(16, 16)
    d.ellipse(8, 7.5, 4.5, 4.5, INK)
    d.ellipse(8, 7.5, 3.6, 3.6, CREAM)
    d.ellipse(8, 7.5, 2.6, 2.6, RED)
    d.ellipse(8, 7.5, 1.6, 1.6, CREAM)
    d.ellipse(8, 7.5, 0.8, 0.8, RED)
    d.pts(GOLD, (9, 6), (10, 5), (11, 4))
    return d


def film_poster() -> Canvas:
    """A framed film poster of a rocket on a starry navy sky, no words."""
    p = Canvas(16, 16)
    p.rect(3, 3, 12, 11, OAK)
    p.rect(4, 4, 11, 10, NAVY)
    p.pts(PAPER, (5, 5), (10, 9), (9, 5))
    p.rect(7, 5, 8, 8, PAPER)                       # the rocket, its nose and fins red, a gold flame
    p.px(7, 4, RED)
    p.px(8, 4, RED)
    p.pts(RED, (6, 8), (9, 8))
    p.pts(GOLD, (7, 9), (8, 9), (7, 10))
    return p


def banner() -> Canvas:
    """Stortrollet's banner, as over the door of his hall: dusk cloth on a gold rod with a gold crown on it, cut to a point at the
    bottom."""
    b = Canvas(16, 16)
    b.rect(3, 3, 12, 3, GOLD)
    b.poly([(4, 4), (12, 4), (12, 12), (8, 14.5), (4, 12)], DUSK)
    b.pts(GOLD, (5, 6), (8, 6), (10, 6))
    b.rect(5, 7, 10, 9, GOLD)
    b.px(7, 8, RED)
    b.px(8, 8, RED)
    return b


# ------------------------------------------------------------------------------------------------- the kit rows
def kit() -> list[tuple[int, Canvas]]:
    return [
        (112, sofa()), (115, tv_bench()), (118, arcade()), (120, chess_table()), (122, throne()), (124, battlestation()),
        (126, window()), (127, cat_poster()), (143, dartboard()),
        (144, rug(4, 2, VIOLET, PLUM, VIOLET, CREAM)), (148, rug(4, 2, INK, MAROON, GOLD, GOLD)), (152, fridge()), (154, rgb_tower()),
        (155, clock()), (156, banner()), (157, film_poster()),
        (171, coffee_table()), (174, beanbags()),
    ]


KIT_WHAT: dict[int, str] = {
    112: "sofa", 115: "TV bench (TV and console)", 118: "arcade cabinet", 120: "chess table", 122: "throne (gaming chair)",
    124: "battlestation", 126: "window", 127: "cat poster", 143: "dartboard", 144: "rug", 148: "rug (throne room)", 152: "drinks cooler",
    154: "RGB tower", 155: "clock", 156: "banner", 157: "film poster", 171: "coffee table (pizza boxes)", 174: "beanbags",
}
