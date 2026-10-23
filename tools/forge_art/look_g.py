"""Grafikkort (`ts_ov_grafikkort.png`): an overheating GPU lab in a dark industrial station, the town's sci-fi look (Dennis, 23 Oct:
each area's interiors take their town's look; docs/ART-BIBLE.md section 12.9).

The floor is the station's deck, steel plates with slate seams, some riveted, some a grating; the walls are the hull, slate plates with
dusk seams and steel rivets, and the north wall's face is gunmetal panels over a hot pipe that runs the length of the room and a hazard
stripe of orange and ink along the floor. The stairs are steel with a gold hazard nosing. The heat is kept in orange, maroon and red,
and only on what is hot or lit: the cards, the graphs, the pipe, the warning signs, the vent, the lamps. The pieces are console benches
with hazard kick plates, a card on a test rig, a workstation with a fan aimed at its tower, a rack of cards with status lights, a burn-in
cabinet and a stack of card boxes; the hangings are an extinguisher, a heat warning, a pressure gauge on a riser off the pipe, a
temperature screen in two halves, a vent, an orange tube light and a station clock; a temperature log lies beside a bench. The kit's rug,
an anti-static mat, is placed in no room for now: Dennis (23 Oct) wants rugs in some houses, not all, and picks where on a playthrough.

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
from forge_art.furniture import INK, TILE, chair_back, keyboard, place
from forge_art.pix import Canvas

DUSK, STEEL, MIST, PAPER, MAROON, RED, ORANGE, GOLD, LIME = "1", "2", "3", "4", "7", "8", "9", "a", "c"
SLATE, PEWTER, CLOUD, RUST, PINE = "g", "h", "i", "m", "o"

NEW_LOOK = True
DOORMAT = (DUSK, SLATE)                         # a rubber mat with slate ribs: the deck's own shade, so the exit keeps five colours
STAIRS = (GOLD, PEWTER, STEEL, SLATE, DUSK, INK)   # steel steps with a gold hazard nosing
LIT, INK_LINE = STEEL, INK
HAZARD = GOLD                                   # hazard stripes are gold and ink, as on the town's fronts; orange is kept for heat and light


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above: the town's iron hull (`map_looks.iron_top`), slate plates 8 square with ink seams and a steel
    rivet in each plate's corner. The map's hull has a hot pipe across every tile; indoors the pipe runs along the face instead."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SLATE)
    for k in (0, 8):
        c.rect(k + 7, 0, k + 7, 15, INK)
        c.rect(0, k + 7, 15, k + 7, INK)
        c.px(k + 1, 1, STEEL)
        c.px(k + 1, 9, STEEL)
    return c.rows()


def face() -> list[str]:
    """The north wall from inside, the town's works seen from within (`map_looks.iron_face`, `fronts.works`): the hull's slate top (2
    rows and an ink line where it meets the face), slate panels 8 wide with ink seams (rows 3 to 9, where the hangings go), a hot pipe
    the length of the wall (its lit top orange, its body rust, its underside in ink, a slate clamp a tile), the town's hazard stripe of
    gold and ink and an ink foot."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, SLATE)
    c.rect(0, 2, 15, 2, INK)
    c.rect(0, 3, 15, 9, SLATE)
    for x in (7, 15):
        c.rect(x, 3, x, 9, INK)
    c.rect(0, 10, 15, 10, ORANGE)
    c.rect(0, 11, 15, 11, RUST)
    c.rect(0, 12, 15, 12, INK)
    c.rect(3, 10, 4, 12, SLATE)
    for x in range(16):
        c.px(x, 13, HAZARD if x % 4 < 2 else INK)
        c.px(x, 14, HAZARD if (x + 1) % 4 < 2 else INK)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


def _diamond(c: Canvas) -> None:
    """The town's diamond plate (`town_ground.grafikkort`) one step lighter, so Swec's dusk jacket reads on it: a pewter ridge and its
    slate shade every 4 px on steel, the rows staggered."""
    c.rect(0, 0, 15, 15, STEEL)
    for y in range(0, 16, 4):
        for x in range(0, 16, 4):
            o = 2 if (y // 4) % 2 else 0
            c.px((x + o) % 16, y + 1, PEWTER)
            c.px((x + o + 1) % 16, y + 2, SLATE)


def floor(v: int) -> list[str]:
    """The works' deck, steel diamond plate. The first tile is plain, the second has the seam of a plate on its right and bottom, the
    third a drain grate (slate slots in a slate frame) and the fourth a weld line across its middle. Three colours, so the exit door keeps
    its five."""
    c = Canvas(16, 16)
    _diamond(c)
    if v == 1:
        c.rect(15, 0, 15, 15, SLATE)
        c.rect(0, 15, 15, 15, SLATE)
    elif v == 2:
        c.rect(4, 5, 11, 10, SLATE)
        c.rect(5, 6, 10, 9, STEEL)
        for y in (6, 8):
            c.rect(5, y, 10, y, SLATE)
    elif v == 3:
        c.rect(2, 8, 13, 8, SLATE)
        c.rect(2, 7, 13, 7, PEWTER)
    return c.rows()


# ------------------------------------------------------------------------------------------------- parts
def bench(w: int = 30) -> Canvas:
    """A gunmetal console bench `w` wide inside its outline: a pewter top (7 rows) with a cloud back and left edge, a slate front with a
    dusk panel of status lights, a gold and ink hazard stripe along its kick plate and dusk legs."""
    d = Canvas(w + 2, 20)
    d.rect(1, 1, w, 7, PEWTER)
    d.rect(1, 1, w, 1, CLOUD)
    d.rect(1, 1, 1, 7, CLOUD)
    d.rect(1, 8, w, 13, SLATE)
    d.rect(1, 8, w, 8, STEEL)
    d.rect(1, 9, w, 9, DUSK)
    d.rect(w - 11, 10, w - 3, 11, DUSK)
    d.pts(ORANGE, (w - 10, 10), (w - 7, 10), (w - 4, 10))
    for x in range(1, w + 1):
        d.px(x, 13, HAZARD if x % 4 < 2 else INK)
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
    """2x2: an open gunmetal rack of three shelves, a card standing on its edge on each, the top two hot, and an orange status light on
    the upright beside each hot one."""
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
    c.pts(ORANGE, (29, 5), (29, 14))
    c.px(29, 23, LIME)
    return c


def burn_cabinet() -> Canvas:
    """2x2: a burn-in cabinet, a slate box with a glass door and the red glow of the cards cooking inside, a red read-out and a
    handle on the side, a hazard stripe along its foot."""
    c = Canvas(32, 32)
    c.rect(1, 1, 30, 30, SLATE)
    c.rect(1, 1, 30, 2, PEWTER)
    c.rect(25, 3, 30, 27, DUSK)
    c.rect(3, 5, 23, 26, INK)
    for y in (8, 14, 20):
        c.rect(4, y, 22, y + 2, MAROON)
        c.rect(4, y, 22, y, RED)
        c.rect(6, y + 1, 9, y + 1, ORANGE)
        c.rect(14, y + 1, 17, y + 1, ORANGE)
    c.rect(4, 6, 4, 25, STEEL)
    c.rect(26, 6, 29, 8, INK)
    c.rect(27, 7, 28, 7, RED)
    c.rect(27, 13, 27, 18, PEWTER)
    for x in range(1, 31):
        c.px(x, 28, HAZARD if x % 4 < 2 else INK)
        c.px(x, 29, HAZARD if (x + 1) % 4 < 2 else INK)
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


def gauge() -> Canvas:
    """A pressure gauge on a riser off the hot pipe along the wall: a pewter rim round a paper dial, its red needle past the top, the
    riser rust with an orange lit side running down into the pipe."""
    g = Canvas(16, 16)
    g.rect(7, 8, 8, 10, RUST)
    g.rect(7, 8, 7, 10, ORANGE)
    g.ellipse(7.5, 5.5, 3.6, 3.6, PEWTER)
    g.ellipse(7.5, 5.5, 2.6, 2.6, PAPER)
    g.pts(INK, (7, 5), (8, 5))
    g.pts(RED, (9, 4), (10, 3))
    g.outline(INK)
    return g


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


def wall_lamp() -> Canvas:
    """The town's orange work light (`map_looks.lamp_cage`) on the wall: orange glass with a gold glint in an ink cage, on a slate
    bracket."""
    l = Canvas(16, 16)
    l.rect(7, 2, 8, 3, SLATE)
    l.rect(4, 4, 11, 10, INK)
    l.rect(5, 5, 10, 9, ORANGE)
    l.rect(5, 7, 10, 7, INK)
    l.rect(7, 5, 7, 9, INK)
    l.rect(5, 5, 6, 5, GOLD)
    l.outline(INK)
    return l


def station_clock() -> Canvas:
    """A station clock: a pewter rim round an ink face with orange hands and a red mark at twelve."""
    k = Canvas(16, 16)
    k.ellipse(8, 7.5, 4.0, 4.0, PEWTER)
    k.ellipse(8, 7.5, 3.0, 3.0, INK)
    k.pts(ORANGE, (8, 5), (8, 6), (8, 7), (9, 7), (10, 7))
    k.px(8, 4, RED)
    k.outline(INK)
    return k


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
        (124, extinguisher()), (125, heat_warning()), (126, temp_screen("l")), (127, temp_screen("r")), (138, gauge()),
        (139, vent()), (140, wall_lamp()), (141, station_clock()),
        (fu.STAIRS_TOP_SLOT, fu.stairs_top_piece(STAIRS)), (143, temp_log()),
        (148, esd_mat(4, 2)),
    ]


KIT_WHAT: dict[int, str] = {
    112: "workstation (glass tower and fan)", 114: "test bench (card and monitor)", 116: "card rack", 118: "burn-in cabinet",
    120: "card boxes", 124: "extinguisher", 125: "heat warning", 126: "temperature screen (left)", 127: "temperature screen (right)",
    138: "pressure gauge", 139: "vent", 140: "wall lamp", 141: "clock", 142: "top of the stairs", 143: "temperature log",
    148: "anti-static mat",
}
