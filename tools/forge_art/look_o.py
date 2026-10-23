"""Övriga ämnen (`ts_ov_ovriga.png`): the off-topic den in the town's neon grid (23 Oct, docs/ART-BIBLE.md section 12.9). Dennis's call
after the sci-fi map: each section's threads wear their town's look, so the den is the neon grid inside as well as out: the walls are the
town's black blocks with violet light (`map_looks.grid_top` and `grid_face` on the map), the floor is the town's grid lit up, violet
panels between ink seams, and the furniture is black and dusk with violet neon: a violet sofa with a coffee table and the pizza boxes, a
flat screen with a console and two beanbags in front of it, an arcade cabinet and a holo chess table, and in Stortrollet's hall the red
gaming-chair throne on a neon dais, the battlestation he posts from, an RGB tower and a drinks cooler. The pieces stand where they stood
in the physical den; only their art changed.

The floor is lit, not black like the town's ground: Swec's jacket is dusk and his outline ink, so on a black floor he and the cast
shadows (ink on plum here) would be lost.

The contract every look module keeps (`looks.py` collects them; `interiors.py` and `tilesets.py` read them):

- `fill()`, `face()`, `floor(v)`: the skin, five colours a frame, ink counted (`interiors.py` has the rules of the wall autotile).
- `LIT`, `INK_LINE`: the colours of a wall frame's lit lip and its contour.
- `NEW_LOOK`: True once the set is drawn in the look of the physical forum (docs/ART-BIBLE.md section 12.9): its exit and boss doors
  are drawn from the skin, with `DOORMAT` the field and stripe colours of the mat in the exit, and a face's ends carry no lit lip.
- `STAIRS`: "wood" or "metal" in a set whose houses have a second floor, else None.
- `kit()`: the pieces of the kit rows, slot -> `Canvas` (slots 112 to 175, `furniture.kit` slices them; a piece's slot is its top left
  tile), and `KIT_WHAT`: slot -> the words `props.csv` and `tools/world_rooms.py` use for it. Keep a slot once a row points at it.
"""
from forge_art.furniture import INK, place, rug
from forge_art.pix import Canvas

DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD = "123456789a"
FOREST, LIME, NAVY, SKY, VIOLET = "bcdef"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"

NEW_LOOK = True
DOORMAT = (VIOLET, PLUM)
STAIRS = None
LIT, INK_LINE = VIOLET, INK


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above, the town's black blocks (`map_looks.grid_top`): ink, a dusk square in each quarter and a
    plum glint on two of them. The lit lip `interiors.walls` draws on an open side is violet, the town's light."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, INK)
    for k in (0, 8):
        c.rect(k + 1, 1, k + 6, 6, DUSK)
        c.rect(k + 1, 9, k + 6, 14, DUSK)
    c.pts(PLUM, (3, 3), (12, 11))
    return c.rows()


def face() -> list[str]:
    """The north wall from inside, the town's wall face (`map_looks.grid_face`): the near edge of the blocks on top, a violet light
    along the top of the face, black panels with two plum light rods with lilac cores (rows 3 to 11, where the hangings go; a hanging
    hides most of a rod), and a plum and violet light strip at the foot over an ink skirting."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, INK)
    c.rect(1, 0, 6, 0, DUSK)
    c.rect(9, 0, 14, 0, DUSK)
    c.rect(0, 2, 15, 2, VIOLET)
    for x in (3, 11):
        c.rect(x, 5, x, 11, PLUM)
        c.rect(x, 7, x, 9, LILAC)
    c.rect(0, 13, 15, 13, PLUM)
    c.rect(0, 14, 15, 14, VIOLET)
    return c.rows()


def floor(v: int) -> list[str]:
    """The town's grid with the light on: plum panels a tile each between ink seams, a violet node where the seams cross. A variant
    lights a stretch of one seam, or a node half way along two; no specks."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, PLUM)
    c.rect(0, 0, 15, 0, INK)
    c.rect(0, 0, 0, 15, INK)
    c.px(0, 0, VIOLET)
    if v == 1:
        c.rect(6, 0, 9, 0, VIOLET)
    elif v == 2:
        c.rect(0, 6, 0, 9, VIOLET)
    elif v == 3:
        c.pts(VIOLET, (8, 0), (0, 8))
    return c.rows()


# ------------------------------------------------------------------------------------------------- the den's furniture
def sofa() -> Canvas:
    """3x2: a three-seat lounge sofa facing the room, a moulded dusk shell lit slate along its top with a lilac light line on each arm,
    violet cushions in it (three in the back, three on the seat), a neon strip under the seat's front, an azure throw pillow in the left
    corner and dusk feet."""
    c = Canvas(48, 32)
    c.rect(4, 7, 43, 19, DUSK)                      # the shell's back, lit along its top
    c.rect(4, 7, 43, 7, SLATE)
    c.rect(6, 10, 41, 19, VIOLET)                   # the back cushions
    c.rect(6, 10, 41, 10, LILAC)
    for x in (17, 30):                              # the seams between them
        c.rect(x, 11, x, 19, PLUM)
    c.rect(6, 19, 41, 19, PLUM)
    for x0 in (1, 39):                              # the arms
        c.rect(x0, 12, x0 + 7, 27, DUSK)
        c.rect(x0, 12, x0 + 7, 13, SLATE)
        c.rect(x0, 14, x0, 27, SLATE)
        c.rect(x0 + 2, 20, x0 + 6, 20, LILAC)
    c.rect(9, 20, 38, 23, VIOLET)                   # the seat cushions, their lit front edge, then their front
    c.rect(9, 20, 38, 20, LILAC)
    c.rect(9, 24, 38, 27, PLUM)
    for x in (18, 29):
        c.rect(x, 20, x, 27, INK)
    c.rect(1, 28, 46, 28, DUSK)                     # the base and its neon strip
    c.rect(9, 28, 38, 28, LILAC)
    c.rect(10, 13, 17, 19, AZURE)                   # the pillow, a square leaning on the backrest with its corners pinched
    c.rect(10, 13, 16, 13, SKY)
    c.rect(10, 13, 10, 18, SKY)
    c.pts(VIOLET, (10, 13), (17, 13))
    c.pts(PLUM, (10, 19), (17, 19))
    c.px(13, 16, SKY)
    for x in (3, 43):
        c.rect(x, 29, x + 1, 30, DUSK)
    c.outline(INK)
    return c


def coffee_table() -> Canvas:
    """3x1: a low dusk table in front of the sofa, a neon edge along its front, with the den's one stack of pizza boxes and a can of
    soda."""
    c = Canvas(48, 16)
    c.rect(2, 8, 45, 11, DUSK)                      # the top, lit at its back edge, its neon front, two pedestals
    c.rect(2, 8, 45, 8, SLATE)
    c.rect(2, 12, 45, 12, VIOLET)
    for x in (5, 39):
        c.rect(x, 13, x + 3, 14, DUSK)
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
    """3x2: a low dusk media bench with a neon strip, a flat screen on a stand showing a game (a sky, a hill and a little red figure),
    the console beside it with its pad, and game boxes on the open shelf."""
    c = Canvas(48, 32)
    c.rect(1, 19, 46, 21, DUSK)                     # the bench: a top lit at its back edge, a front with an open shelf and a door
    c.rect(1, 19, 46, 19, SLATE)
    c.rect(1, 22, 46, 27, DUSK)
    c.rect(3, 23, 22, 27, INK)
    for x, col in ((4, RED), (7, NAVY), (10, GOLD), (13, RED)):
        c.rect(x, 24, x + 2, 27, col)
    c.rect(25, 23, 44, 26, SLATE)
    c.rect(25, 23, 44, 23, STEEL)
    c.px(27, 25, LILAC)
    c.rect(1, 28, 46, 28, VIOLET)
    for x in (2, 44):
        c.rect(x, 29, x + 1, 29, DUSK)
    tv = Canvas(28, 20)
    tv.rect(1, 1, 26, 14, SLATE)                    # the panel: a thin bezel lit at its top, the screen, a stand and its foot
    tv.rect(1, 1, 26, 1, STEEL)
    tv.rect(3, 3, 24, 12, AZURE)
    tv.rect(3, 11, 24, 12, LEAF)
    tv.rect(14, 10, 24, 10, LEAF)
    tv.rect(17, 9, 23, 9, LEAF)
    tv.rect(7, 9, 8, 10, RED)
    tv.pts(ICE, (4, 4), (5, 4), (4, 5))
    tv.rect(12, 15, 15, 16, SLATE)
    tv.rect(8, 17, 19, 18, DUSK)
    tv.outline(INK)
    place(c, tv, 2, 19)
    con = Canvas(14, 8)                             # the console: a black box lit at its top with a violet light, its pad in front
    con.rect(1, 1, 12, 3, SLATE)
    con.rect(1, 4, 12, 6, DUSK)
    con.rect(3, 5, 6, 5, VIOLET)
    con.outline(INK)
    place(c, con, 31, 19)
    c.rect(33, 19, 39, 19, DUSK)
    c.pts(INK, (32, 19), (40, 19))
    return c


def beanbags() -> Canvas:
    """2x1: two beanbags in front of the screen, a lilac one and a red one, slumped where somebody sat."""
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
    """2x2: a black arcade cabinet with violet neon on its edges: a gold marquee with red stars and no words, a navy screen of a shooter
    (a row of red foes, a lime ship), a slate control panel with a red joystick and two buttons, and a plum coin door."""
    c = Canvas(32, 32)
    cab = Canvas(28, 31)
    cab.rect(1, 1, 22, 29, DUSK)
    cab.rect(23, 2, 26, 29, INK)                   # the side, in shade, behind a neon edge
    cab.rect(22, 1, 22, 29, VIOLET)
    cab.rect(1, 1, 1, 29, VIOLET)
    cab.rect(2, 1, 21, 5, GOLD)                    # the marquee
    cab.pts(RED, (4, 3), (5, 3), (6, 3), (5, 2), (5, 4), (10, 3), (11, 3), (12, 3), (11, 2), (11, 4),
            (16, 3), (17, 3), (18, 3), (17, 2), (17, 4))
    cab.rect(2, 6, 21, 6, INK)
    cab.rect(3, 7, 20, 16, INK)                    # the screen in its bezel
    cab.rect(4, 8, 19, 15, NAVY)
    for x in (6, 9, 12, 15):
        cab.rect(x, 9, x + 1, 9, RED)
    cab.rect(10, 14, 12, 14, LIME)
    cab.px(11, 13, LIME)
    cab.px(17, 11, PAPER)
    cab.rect(2, 17, 21, 19, SLATE)                 # the control panel
    cab.rect(6, 15, 6, 17, INK)
    cab.rect(5, 15, 7, 15, RED)
    cab.pts(GOLD, (13, 18), (14, 18))
    cab.pts(SKY, (16, 18), (17, 18))
    cab.rect(2, 20, 21, 20, INK)
    cab.rect(8, 22, 15, 27, PLUM)                  # the coin door
    cab.pts(GOLD, (10, 24), (13, 24))
    cab.rect(2, 29, 21, 29, VIOLET)
    cab.outline(INK)
    place(c, cab, 2, 31)
    return c


def chess_table() -> Canvas:
    """2x2: a small dusk table with a game of chess on a board of light, violet and plum squares, a neon edge under its top, and a
    violet stool on each side."""
    c = Canvas(32, 32)
    t = Canvas(22, 22)
    t.rect(1, 1, 20, 9, DUSK)                      # the top, lit at its back edge, then the apron with its neon and four legs
    t.rect(1, 1, 20, 1, SLATE)
    t.rect(1, 10, 20, 12, DUSK)
    t.rect(1, 10, 20, 10, VIOLET)
    for x in (2, 18):
        t.rect(x, 13, x + 1, 19, DUSK)
    t.outline(INK)
    for row in range(3):                            # the board, its squares 2x2
        for col in range(6):
            t.rect(5 + col * 2, 3 + row * 2, 6 + col * 2, 4 + row * 2, LILAC if (row + col) % 2 == 0 else PLUM)
    t.rect(7, 1, 7, 3, PAPER)                      # a few pieces standing on it
    t.rect(11, 2, 11, 4, INK)
    t.rect(14, 4, 14, 6, PAPER)
    t.pts(INK, (9, 6), (9, 7))
    place(c, t, 5, 29)
    for x0 in (0, 26):                              # the stools
        st = Canvas(7, 12)
        st.ellipse(3.5, 2.0, 3.0, 1.5, VIOLET)
        st.rect(1, 1, 5, 1, LILAC)
        st.rect(3, 4, 3, 10, SLATE)
        st.rect(1, 10, 5, 10, DUSK)
        st.outline(INK)
        place(c, st, x0 - (1 if x0 else 0), 31)
    return c


def throne() -> Canvas:
    """2x2: Stortrollet's throne, a racing-style gaming chair facing the room on a dusk dais with a violet neon edge and a gold trim: red
    wings and bolsters round an ink panel with a maroon stripe, ink arms, a red seat, a five-star base on wheels, and a gold crown left
    on the headrest."""
    c = Canvas(32, 32)
    c.rect(1, 25, 30, 29, DUSK)                     # the dais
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
    drink and a violet strip along its front."""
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
    """2x2: a drinks cooler, a slate case with a dusk side and a lit glass door: three shelves of cans in lime, red and violet, and a
    grille."""
    c = Canvas(32, 32)
    f = Canvas(26, 31)
    f.rect(1, 1, 20, 28, SLATE)
    f.rect(21, 2, 24, 28, DUSK)
    f.rect(1, 1, 20, 1, STEEL)
    f.rect(1, 2, 1, 28, STEEL)
    f.rect(3, 3, 18, 23, INK)                      # the door: a glass front over three shelves
    f.rect(4, 4, 17, 22, ICE)
    for y in (9, 15, 21):
        f.rect(4, y, 17, y, STEEL)
        for k, x in enumerate(range(5, 17, 3)):
            f.rect(x, y - 4, x + 1, y - 1, (LIME, RED, VIOLET)[(k + y) % 3])
    f.rect(19, 8, 19, 16, INK)                     # the handle
    f.rect(3, 25, 18, 27, INK)                     # the grille
    for x in range(5, 18, 3):
        f.rect(x, 26, x + 1, 26, VIOLET)
    f.outline(INK)
    place(c, f, 3, 31)
    return c


# hangings: one tile each, drawn over the face (rows 3 to 11; keep inside them)
def viewport() -> Canvas:
    """A window onto the grid at night: a slate frame, a black sky with two stars, a setting sun of gold and orange over a plum plain
    with violet grid lines running to the horizon."""
    w = Canvas(16, 16)
    w.rect(1, 3, 14, 11, SLATE)
    w.rect(1, 3, 14, 3, STEEL)
    w.rect(2, 4, 13, 10, INK)
    w.pts(PAPER, (3, 5), (12, 4))
    w.rect(7, 5, 8, 5, GOLD)
    w.rect(6, 6, 9, 6, GOLD)
    w.rect(5, 7, 10, 7, ORANGE)
    w.rect(2, 8, 13, 10, PLUM)
    w.rect(2, 8, 13, 8, VIOLET)
    w.pts(VIOLET, (7, 9), (8, 9), (7, 10), (8, 10), (5, 9), (4, 10), (10, 9), (11, 10))
    return w


def neon_clock() -> Canvas:
    """A wall clock in a ring of violet light, a black face, paper hands and a red mark at twelve."""
    c = Canvas(16, 16)
    c.ellipse(8, 7.5, 4.5, 4.5, VIOLET)
    c.ellipse(8, 7.5, 3.5, 3.5, INK)
    c.pts(LILAC, (5, 4), (6, 3), (4, 5))
    c.pts(PAPER, (8, 5), (8, 6), (8, 7), (9, 7), (10, 7))
    c.px(8, 4, RED)
    return c


def cat_poster() -> Canvas:
    """A photo of a ginger cat on aqua in a violet light frame, the off-topic forum's oldest subject, no words."""
    p = Canvas(16, 16)
    p.rect(3, 3, 12, 11, VIOLET)
    p.rect(4, 4, 11, 10, AQUA)
    p.rect(5, 6, 10, 9, ORANGE)
    p.pts(ORANGE, (5, 5), (10, 5), (6, 10), (7, 10), (8, 10), (9, 10))
    p.pts(INK, (6, 7), (9, 7))
    p.pts(CREAM, (7, 8), (8, 8), (7, 9), (8, 9))
    p.px(7, 8, RED)
    return p


def dartboard() -> Canvas:
    """A dartboard in a ring of violet light: ink, cream and red rings, a gold dart in it."""
    d = Canvas(16, 16)
    d.ellipse(8, 7.5, 4.6, 4.6, VIOLET)
    d.ellipse(8, 7.5, 3.7, 3.7, INK)
    d.ellipse(8, 7.5, 2.9, 2.9, CREAM)
    d.ellipse(8, 7.5, 2.0, 2.0, RED)
    d.ellipse(8, 7.5, 1.2, 1.2, CREAM)
    d.ellipse(8, 7.5, 0.6, 0.6, RED)
    d.pts(GOLD, (9, 6), (10, 5), (11, 4))
    return d


def film_poster() -> Canvas:
    """A film poster of a rocket on a starry navy sky in a violet light frame, no words."""
    p = Canvas(16, 16)
    p.rect(3, 3, 12, 11, VIOLET)
    p.rect(4, 4, 11, 10, NAVY)
    p.pts(PAPER, (5, 5), (10, 9), (9, 5))
    p.rect(7, 5, 8, 8, PAPER)                       # the rocket, its nose and fins red, a gold flame
    p.px(7, 4, RED)
    p.px(8, 4, RED)
    p.pts(RED, (6, 8), (9, 8))
    p.pts(GOLD, (7, 9), (8, 9), (7, 10))
    return p


def banner() -> Canvas:
    """Stortrollet's banner, as on his big top in the town: plum cloth with a violet hem on a gold rod, a gold crown on it, cut to a
    point at the bottom."""
    b = Canvas(16, 16)
    b.rect(3, 3, 12, 3, GOLD)
    b.poly([(4, 4), (12, 4), (12, 12), (8, 14.5), (4, 12)], VIOLET)
    b.poly([(5, 4), (11, 4), (11, 11.5), (8, 13.5), (5, 11.5)], PLUM)
    b.pts(GOLD, (5, 6), (8, 6), (10, 6))
    b.rect(5, 7, 10, 9, GOLD)
    b.px(7, 8, RED)
    b.px(8, 8, RED)
    return b


# ------------------------------------------------------------------------------------------------- the kit rows
def kit() -> list[tuple[int, Canvas]]:
    return [
        (112, sofa()), (115, tv_bench()), (118, arcade()), (120, chess_table()), (122, throne()), (124, battlestation()),
        (126, viewport()), (127, cat_poster()), (143, dartboard()),
        (144, rug(4, 2, VIOLET, INK, PLUM, LILAC)), (148, rug(4, 2, GOLD, MAROON, RED, GOLD)), (152, fridge()), (154, rgb_tower()),
        (155, neon_clock()), (156, banner()), (157, film_poster()),
        (171, coffee_table()), (174, beanbags()),
    ]


KIT_WHAT: dict[int, str] = {
    112: "sofa", 115: "TV bench (TV and console)", 118: "arcade cabinet", 120: "chess table", 122: "throne (gaming chair)",
    124: "battlestation", 126: "window", 127: "cat poster", 143: "dartboard", 144: "rug", 148: "rug (throne room)", 152: "drinks cooler",
    154: "RGB tower", 155: "clock", 156: "banner", 157: "film poster", 171: "coffee table (pizza boxes)", 174: "beanbags",
}
