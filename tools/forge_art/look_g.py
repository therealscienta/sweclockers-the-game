"""Grafikkort (`ts_ov_grafikkort.png`): an overheating GPU lab, in the look of the physical forum (docs/ART-BIBLE.md section 12.9).

The floor is a server room's raised floor, pewter panels with steel seams, some of them perforated; the walls are the slate top every
set in the new look shares, and the north wall's face is dark steel panels over a heat-warning stripe and the tops of heatsink fins. The
heat is kept in orange, maroon and red, and only on what is hot: the cards, the graphs on the screens, the warning signs, the vent. The
pieces are lab benches with a card on a test rig, a workstation with a fan aimed at its tower, a rack of cards, a burn-in cabinet and a
stack of card boxes; the hangings are an extinguisher, a heat warning, a thermometer, a temperature screen in two halves, a vent, a
poster of a card and a clock; a temperature log lies beside a bench. The kit's rug, an anti-static mat, is placed in no room for
now: Dennis (23 Oct) wants rugs in some houses, not all, and picks where on a playthrough.

The contract every look module keeps (`looks.py` collects them; `interiors.py` and `tilesets.py` read them):

- `fill()`, `face()`, `floor(v)`: the skin, five colours a frame, ink counted (`interiors.py` has the rules of the wall autotile).
- `LIT`, `INK_LINE`: the colours of a wall frame's lit lip and its contour.
- `NEW_LOOK`: True once the set is drawn in the look of the physical forum (docs/ART-BIBLE.md section 12.9): its exit and boss doors
  are drawn from the skin, with `DOORMAT` the field and stripe colours of the mat in the exit, and a face's ends carry no lit lip.
- `STAIRS`: "wood" or "metal" in a set whose houses have a second floor, else None.
- `kit()`: the pieces of the kit rows, slot -> `Canvas` (slots 112 to 175, `furniture.kit` slices them; a piece's slot is its top left
  tile), and `KIT_WHAT`: slot -> the words `props.csv` and `tools/world_rooms.py` use for it. Keep a slot once a row points at it.
"""
import math

from forge_art import furniture as fu
from forge_art.furniture import INK, TILE, chair_back, clock, keyboard, place
from forge_art.pix import Canvas

DUSK, STEEL, MIST, PAPER, MAROON, RED, ORANGE, GOLD, LIME = "1", "2", "3", "4", "7", "8", "9", "a", "c"
SLATE, PEWTER, CLOUD, RUST, PINE = "g", "h", "i", "m", "o"

NEW_LOOK = True
DOORMAT = (DUSK, STEEL)                         # a rubber mat with steel ribs: the floor's own steel, so the exit keeps five colours
STAIRS = "metal"
LIT, INK_LINE = STEEL, INK


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above: slate with dusk joints, courses 8 tall, the joints staggered (Stationära's, so the building
    reads as one)."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SLATE)
    c.rect(0, 7, 15, 7, DUSK)
    c.rect(0, 15, 15, 15, DUSK)
    c.rect(0, 0, 0, 6, DUSK)
    c.rect(8, 8, 8, 14, DUSK)
    return c.rows()


def face() -> list[str]:
    """The north wall from inside: the slate top (2 rows and an ink line where it meets the face), dark steel panels a tile wide with a
    slate seam (rows 3 to 10, where the hangings go), an ink rule, the heat-warning stripe of orange and ink (rows 12 and 13) and the
    tops of heatsink fins, pewter and slate (rows 14 and 15)."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, SLATE)
    c.rect(0, 2, 15, 2, INK)
    c.rect(0, 3, 15, 10, STEEL)
    c.rect(15, 3, 15, 10, SLATE)
    c.rect(0, 11, 15, 11, INK)
    for x in range(16):
        for y in (12, 13):
            c.px(x, y, ORANGE if (x + y) % 4 < 2 else INK)
        c.rect(x, 14, x, 15, PEWTER if x % 2 == 0 else SLATE)
    return c.rows()


def floor(v: int) -> list[str]:
    """A raised floor of pewter panels, one a tile, with a steel seam on the right and the bottom. The first panel is plain, the second
    has a screw in each corner, the third is perforated (a grid of steel holes) and the fourth has a cable cut-out near its corner. Two
    colours, so the exit door keeps its five."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, PEWTER)
    c.rect(15, 0, 15, 15, STEEL)
    c.rect(0, 15, 15, 15, STEEL)
    if v == 1:
        c.pts(STEEL, (2, 2), (12, 2), (2, 12), (12, 12))
    elif v == 2:
        for y in range(3, 13, 2):
            for x in range(3, 13, 2):
                c.px(x, y, STEEL)
    elif v == 3:
        c.rect(9, 10, 12, 11, STEEL)
    return c.rows()


# ------------------------------------------------------------------------------------------------- parts
def bench(w: int = 30) -> Canvas:
    """A dark steel lab bench `w` wide inside its outline: a steel top (7 rows) with a pewter back and left edge, a slate front with a
    drawer, dusk legs. Five colours, ink counted."""
    d = Canvas(w + 2, 20)
    d.rect(1, 1, w, 7, STEEL)
    d.rect(1, 1, w, 1, PEWTER)
    d.rect(1, 1, 1, 7, PEWTER)
    d.rect(1, 8, w, 13, SLATE)
    d.rect(1, 8, w, 8, PEWTER)
    d.rect(1, 9, w, 9, DUSK)
    d.rect(w - 11, 10, w - 3, 12, DUSK)
    d.rect(w - 8, 11, w - 6, 11, STEEL)
    d.rect(2, 14, 3, 18, DUSK)
    d.rect(w - 2, 14, w - 1, 18, DUSK)
    d.outline(INK)
    return d


def graph(c: Canvas, x0: int, y0: int, w: int, h: int) -> None:
    """A temperature graph on a dark screen, `w` x `h` from (x0, y0): a pine grid line and a line that climbs from gold to red."""
    c.rect(x0, y0, x0 + w - 1, y0 + h - 1, INK)
    c.rect(x0, y0 + h // 2, x0 + w - 1, y0 + h // 2, PINE)
    for i in range(w):
        t = i / max(w - 1, 1)
        c.px(x0 + i, y0 + h - 2 - round((h - 3) * t * t), GOLD if t < 0.5 else RED)


def flat_monitor() -> Canvas:
    """A flat monitor on a foot showing the temperature graph: a slate bezel with a pewter lit top."""
    m = Canvas(18, 16)
    m.rect(1, 1, 16, 11, SLATE)
    m.rect(1, 1, 16, 1, PEWTER)
    graph(m, 2, 3, 14, 8)
    m.rect(7, 12, 10, 13, SLATE)
    m.rect(5, 14, 12, 14, SLATE)
    m.outline(INK)
    return m


def card_top(w: int = 12, fans: int = 1) -> Canvas:
    """A graphics card lying on a test rig, seen from above: a dusk shroud with `fans` fans (slate round a pewter hub) and the orange
    glow of heat along its far edge."""
    h = 11
    g = Canvas(w + 2, h + 2)
    g.rect(1, 1, w, h, DUSK)
    g.rect(1, 1, w, 1, ORANGE)
    pitch = w / fans
    for i in range(fans):
        cx = 1 + pitch * (i + 0.5)
        g.ellipse(cx, 6.5, 4.2, 4.2, INK)
        g.ellipse(cx, 6.5, 3.4, 3.4, SLATE)
        for k in range(3):
            a = 0.6 + k * 2 * math.pi / 3
            g.px(round(cx - 0.5 + 2.2 * math.cos(a)), round(6 + 2.2 * math.sin(a)), STEEL)
        g.ellipse(cx, 6.5, 1.2, 1.2, PEWTER)
    g.outline(INK)
    return g


def card_side(w: int = 24, hot: bool = True) -> Canvas:
    """A graphics card standing on its edge, seen from its fan side: a dusk shroud with two steel fans round pewter hubs, its top edge
    red when it is hot and its power plug glowing orange."""
    h = 9
    g = Canvas(w + 2, h + 2)
    g.rect(1, 1, w, h, DUSK)
    g.rect(1, 1, w, 1, RED if hot else STEEL)
    for cx in (1 + w * 0.27, 1 + w * 0.73):
        g.ellipse(cx, 5.5, 3.4, 3.4, INK)
        g.ellipse(cx, 5.5, 2.6, 2.6, STEEL)
        g.ellipse(cx, 5.5, 1.0, 1.0, PEWTER)
    g.rect(w - 2, 3, w - 1, 7, ORANGE if hot else STEEL)
    g.outline(INK)
    return g


def floor_fan() -> Canvas:
    """A small fan on a short stand, aimed at a tower: a mist cage round slate blades and a pewter hub, on a steel foot."""
    f = Canvas(14, 16)
    f.ellipse(7, 6, 6.0, 6.0, MIST)
    f.ellipse(7, 6, 4.8, 4.8, SLATE)
    f.pts(MIST, (7, 2), (7, 3), (3, 6), (4, 6), (10, 6), (11, 6), (7, 9), (7, 10))
    f.ellipse(7, 6, 1.5, 1.5, PEWTER)
    f.rect(6, 12, 7, 13, STEEL)
    f.rect(3, 14, 10, 14, STEEL)
    f.rect(3, 14, 10, 14, PEWTER)
    f.outline(INK)
    return f


def glass_tower(h: int = 20) -> Canvas:
    """A dark tower with a glass side: a slate case, an ink window with a red fan ring and a card glowing orange inside."""
    t = Canvas(13, h)
    t.rect(1, 1, 11, h - 2, SLATE)
    t.rect(1, 1, 11, 1, PEWTER)
    t.rect(2, 3, 8, h - 4, INK)
    t.ellipse(5.5, 6.5, 2.4, 2.4, RED)
    t.ellipse(5.5, 6.5, 1.2, 1.2, INK)
    t.rect(3, 11, 7, 12, ORANGE)
    t.rect(10, 3, 10, 4, ORANGE)
    t.outline(INK)
    return t


def card_box(w: int, h: int, mark: str) -> Canvas:
    """The box of a graphics card: a slate lid, a dusk front with a fan pictured in slate and a stripe of the maker's colour, no
    letters."""
    b = Canvas(w + 2, h + 2)
    b.rect(1, 1, w, 4, SLATE)
    b.rect(1, 1, w, 1, STEEL)
    b.rect(1, 5, w, h, DUSK)
    b.rect(1, h - 2, w, h - 1, mark)
    b.ellipse(5.5, 5 + (h - 7) / 2, 2.6, 2.6, SLATE)
    b.ellipse(5.5, 5 + (h - 7) / 2, 1.0, 1.0, mark)
    b.outline(INK)
    return b


# ------------------------------------------------------------------------------------------------- the pieces
def workstation() -> Canvas:
    """2x3: a bench with a monitor, a keyboard and a glass tower, the chair pulled in and a fan on the floor aimed at the tower."""
    c = Canvas(32, 48)
    place(c, bench(30), 0, 31)
    place(c, flat_monitor(), 1, 17)
    place(c, glass_tower(20), 18, 18)
    place(c, keyboard(), 3, 20)
    place(c, chair_back(), 2, 47)
    place(c, floor_fan(), 17, 46)
    return c


def test_bench() -> Canvas:
    """2x2: a lab bench with an open test rig, a card standing in the slot of a bare pine board, heat rising off it, and a monitor
    showing its temperature climb."""
    c = Canvas(32, 32)
    place(c, bench(30), 0, 31)
    place(c, flat_monitor(), 1, 16)
    board = Canvas(16, 5)
    board.rect(1, 1, 14, 3, PINE)
    board.rect(1, 1, 14, 1, STEEL)
    board.outline(INK)
    place(c, board, 16, 18)
    place(c, card_side(14, True), 15, 16)
    c.pts(ORANGE, (19, 3), (20, 2), (21, 3), (25, 2), (26, 1), (27, 2))
    return c


def card_rack() -> Canvas:
    """2x2: an open steel rack of three shelves, a card standing on its edge on each, the top two hot."""
    c = Canvas(32, 32)
    c.rect(1, 1, 2, 30, STEEL)
    c.rect(1, 1, 1, 30, PEWTER)
    c.rect(29, 1, 30, 30, SLATE)
    for y in (11, 20, 29):
        c.rect(1, y, 30, y + 1, STEEL)
        c.rect(1, y, 30, y, PEWTER)
    c.rect(3, 1, 28, 1, PEWTER)
    c.outline(INK)
    place(c, card_side(24, True), 3, 10)
    place(c, card_side(24, True), 3, 19)
    place(c, card_side(24, False), 3, 28)
    return c


def burn_cabinet() -> Canvas:
    """2x2: a burn-in cabinet, a slate box with a glass door and the red glow of the cards cooking inside, a red read-out and a
    handle on the side."""
    c = Canvas(32, 32)
    c.rect(1, 1, 30, 30, SLATE)
    c.rect(1, 1, 30, 2, PEWTER)
    c.rect(25, 3, 30, 30, DUSK)
    c.rect(3, 5, 23, 27, INK)
    for y in (9, 15, 21):
        c.rect(4, y, 22, y + 2, MAROON)
        c.rect(4, y, 22, y, RED)
        c.rect(6, y + 1, 9, y + 1, ORANGE)
        c.rect(14, y + 1, 17, y + 1, ORANGE)
    c.rect(4, 6, 4, 26, STEEL)
    c.rect(26, 6, 29, 8, INK)
    c.rect(27, 7, 28, 7, RED)
    c.rect(27, 13, 27, 18, PEWTER)
    c.outline(INK)
    return c


def card_boxes() -> Canvas:
    """2x2: a stack of card boxes, a big one at the back and two in front, each with its maker's stripe."""
    c = Canvas(32, 32)
    place(c, card_box(26, 13, RED), 2, 18)
    place(c, card_box(14, 11, ORANGE), 0, 31)
    place(c, card_box(12, 9, LIME), 17, 31)
    return c


# ------------------------------------------------------------------------------------------------- hangings: one tile on the face, rows 3 to 10
def extinguisher() -> Canvas:
    """A red fire extinguisher on a steel bracket, its ink hose and a pewter valve."""
    e = Canvas(16, 16)
    e.rect(6, 5, 10, 13, RED)
    e.rect(9, 5, 10, 13, MAROON)
    e.rect(6, 5, 6, 12, PAPER)
    e.rect(7, 3, 9, 4, PEWTER)
    e.rect(10, 3, 11, 3, INK)
    e.rect(11, 4, 11, 9, INK)
    e.rect(5, 9, 11, 9, STEEL)
    e.outline(INK)
    return e


def heat_warning() -> Canvas:
    """A heat warning: a gold triangle with an ink rim and an ink flame in it, no words."""
    s = Canvas(16, 16)
    s.poly([(8, 2.5), (14.5, 13.5), (1.5, 13.5)], INK)
    s.poly([(8, 4.6), (12.8, 12.5), (3.2, 12.5)], GOLD)
    s.pts(INK, (8, 7), (7, 8), (8, 8), (7, 9), (8, 9), (9, 9), (7, 10), (8, 10), (9, 10))
    s.px(8, 9, ORANGE)
    return s


def thermometer() -> Canvas:
    """A wall thermometer on a cloud board, its red column almost at the top."""
    t = Canvas(16, 16)
    t.rect(5, 3, 10, 13, CLOUD)
    t.rect(7, 4, 8, 11, PAPER)
    t.rect(7, 5, 8, 11, RED)
    t.ellipse(7.9, 12, 1.8, 1.6, RED)
    for y in (5, 7, 9):
        t.px(9, y, STEEL)
    t.outline(INK)
    return t


def temp_screen(half: str) -> Canvas:
    """One half of a wide wall screen, `l` or `r`, showing the room's temperature: a slate frame round a graph whose line climbs from
    gold through orange to red across both halves, and a red alarm dot."""
    s = Canvas(16, 16)
    x0, x1 = (1, 15) if half == "l" else (0, 14)
    s.rect(x0, 3, x1, 10, SLATE)
    s.rect(x0, 3, x1, 3, PEWTER)
    sx0, sx1 = (2, 15) if half == "l" else (0, 13)
    s.rect(sx0, 4, sx1, 9, INK)
    s.rect(sx0, 6, sx1, 6, PINE)
    for x in range(sx0, sx1 + 1):
        t = (x + (0 if half == "l" else 16) - 2) / 27       # 0 to 1 across the pair
        s.px(x, max(9 - round(5 * t * t), 4), GOLD if t < 0.4 else ORANGE if t < 0.75 else RED)
    if half == "r":
        s.rect(13, 4, 13, 5, RED)
    s.outline(INK)
    return s


def vent() -> Canvas:
    """A vent grille, slate louvres in a steel frame with the orange glow of hot air behind them."""
    v = Canvas(16, 16)
    v.rect(2, 3, 13, 10, STEEL)
    v.rect(2, 3, 13, 3, PEWTER)
    v.rect(3, 4, 12, 9, MAROON)
    for y in (4, 6, 8):
        v.rect(3, y, 12, y, SLATE)
    v.rect(3, 5, 12, 5, ORANGE)
    v.outline(INK)
    return v


def poster_card() -> Canvas:
    """A framed poster of a graphics card on maroon, the glow along its edge and its two fans, no words."""
    p = Canvas(16, 16)
    p.rect(2, 3, 13, 10, INK)
    p.rect(3, 4, 12, 9, MAROON)
    p.rect(4, 5, 11, 8, DUSK)
    p.rect(4, 5, 11, 5, ORANGE)
    for cx in (5, 9):
        p.rect(cx, 7, cx + 1, 7, SLATE)
    return p


# ------------------------------------------------------------------------------------------------- floor decor
def esd_mat(w: int, h: int) -> Canvas:
    """The rug of the lab, an anti-static mat of `w` x `h` tiles with a 2 px margin: a maroon field with an ink edge, a rust line inset
    round it, a row of orange heat dashes across its two short ends and a pewter press stud in each corner."""
    c = Canvas(w * TILE, h * TILE)
    x0, y0, x1, y1 = 1, 3, w * TILE - 2, h * TILE - 4
    c.rect(x0, y0, x1, y1, INK)
    c.rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, MAROON)
    for x in (x0 + 3, x1 - 3):
        c.rect(x, y0 + 3, x, y1 - 3, RUST)
    for y in (y0 + 3, y1 - 3):
        c.rect(x0 + 3, y, x1 - 3, y, RUST)
    for y in (y0 + 5, y1 - 5):
        for x in range(x0 + 6, x1 - 5, 4):
            c.rect(x, y, x + 1, y, ORANGE)
    for x, y in ((x0 + 1, y0 + 1), (x1 - 1, y0 + 1), (x0 + 1, y1 - 1), (x1 - 1, y1 - 1)):
        c.px(x, y, PEWTER)
    return c


def temp_log() -> Canvas:
    """Two sheets of a temperature log dropped beside a bench: paper and cloud, a red line climbing on the top one."""
    c = Canvas(16, 16)
    c.rect(2, 5, 9, 12, CLOUD)
    c.rect(3, 7, 7, 7, STEEL)
    c.rect(3, 9, 8, 9, STEEL)
    c.rect(6, 3, 13, 10, PAPER)
    c.pts(RED, (7, 8), (8, 8), (9, 7), (10, 6), (11, 5), (12, 4))
    c.rect(7, 9, 12, 9, STEEL)
    c.outline(INK)
    return c


# ------------------------------------------------------------------------------------------------- the kit rows
def kit() -> list[tuple[int, Canvas]]:
    return [
        (112, workstation()), (114, test_bench()), (116, card_rack()), (118, burn_cabinet()), (120, card_boxes()),
        (124, extinguisher()), (125, heat_warning()), (126, temp_screen("l")), (127, temp_screen("r")), (138, thermometer()),
        (139, vent()), (140, poster_card()), (141, clock()),
        (fu.STAIRS_TOP_SLOT, fu.stairs_top_piece(STAIRS)), (143, temp_log()),
        (148, esd_mat(4, 2)),
    ]


KIT_WHAT: dict[int, str] = {
    112: "workstation (glass tower and fan)", 114: "test bench (card and monitor)", 116: "card rack", 118: "burn-in cabinet",
    120: "card boxes", 124: "extinguisher", 125: "heat warning", 126: "temperature screen (left)", 127: "temperature screen (right)",
    138: "thermometer", 139: "vent", 140: "poster (card)", 141: "clock", 142: "top of the stairs", 143: "temperature log",
    148: "anti-static mat",
}
