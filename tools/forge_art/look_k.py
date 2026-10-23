"""Kylning och överklockning (`ts_ov_kylning.png`): the ice moon colony of the sci-fi map, inside (23 Oct, docs/ART-BIBLE.md section
12.9). The wall's top is the frosted crater rock of the map's walls round the colony, the north wall's face the habitat's white hull with
its teal band, the floor a pewter deck with the moon's dust tracked in, and the things of the room are cooling hardware in the habitat's
colours: the overclocker's record bench with a pot of liquid nitrogen, a coolant station, a cryo chest, an external radiator, a rack of
cooling parts and Pastamannen's paste console. The two hazards of K2 and K3 (`area_tiles.vent`, `area_tiles.pool`) are things in that deck
too. The rock, the hull and the round window follow the map's drawing (`map_looks.ice_rock_top`, `fronts.habitat`), redrawn here in the
interior's budgets rather than imported.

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
from forge_art import look_d
from forge_art.furniture import INK, place
from forge_art.pix import Canvas

DUSK, STEEL, MIST, PAPER, SAND, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY = "1", "2", "3", "4", "6", "8", "9", "a", "b", "c", "d", "e"
SLATE, PEWTER, CLOUD, CREAM, OCHRE, PINE, TEAL, AQUA, AZURE, ICE = "g", "h", "i", "l", "n", "o", "q", "r", "s", "t"

NEW_LOOK = True
DOORMAT = (TEAL, MIST)
STAIRS = "metal"
LIT, INK_LINE = ICE, INK


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above: the frosted crater rock of the ice moon, the map's walls round the colony
    (`map_looks.ice_rock_top`) in the interior's five colours: steel with two slate craters, each with a dusk floor and a glint of ice on
    its rim, and a few specks of ice, so the lit lip (ice) reads as frost along the edge."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, STEEL)
    for cx, cy, r in ((4, 4, 3.2), (12, 11, 2.6)):
        c.ellipse(cx, cy, r, r * 0.8, SLATE)
        c.ellipse(cx + 0.6, cy + 0.6, r - 1, (r - 1) * 0.8, DUSK)
        c.px(int(cx - r + 1), int(cy - 1), ICE)
    c.pts(ICE, (10, 2), (14, 6), (3, 12), (7, 9))
    return c.rows()


def face() -> list[str]:
    """The north wall from inside: the rock's top (2 rows and an ink line where it meets the face), then the white hull of the habitat as
    its front on the map has it (`fronts.habitat`): cloud panels 8 wide with mist seams under a mist band (rows 3 to 10, where the
    hangings go), the colony's teal band and a mist kick plate along the foot of the wall."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, SLATE)
    c.rect(0, 2, 15, 2, INK)
    c.rect(0, 3, 15, 10, CLOUD)
    c.rect(0, 3, 15, 3, MIST)
    for x in (7, 15):                             # the seams between the panels
        c.rect(x, 4, x, 10, MIST)
    c.rect(0, 11, 15, 12, TEAL)                   # the band
    c.rect(0, 13, 15, 14, MIST)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


def floor(v: int) -> list[str]:
    """The habitat's deck: one pewter plate a cell, the moon's dust colour (`town_ground.kylning`), a mist lip on its top and left edge,
    a steel seam on its right and bottom and a steel rivet in each corner. The variants have moon dust tracked in on them, a few specks
    of mist and ice in one of three places; the first has none (the exit's mat is drawn on it and keeps five colours)."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, PEWTER)
    c.rect(0, 0, 14, 0, MIST)
    c.rect(0, 0, 0, 14, MIST)
    c.rect(15, 0, 15, 15, STEEL)
    c.rect(0, 15, 15, 15, STEEL)
    c.pts(STEEL, (2, 2), (13, 2), (2, 13), (13, 13))
    dust = {1: ((5, 4), (8, 5), (6, 7)), 2: ((10, 9), (12, 11), (9, 11)), 3: ((4, 10), (6, 12), (3, 12))}.get(v, ())
    c.pts(MIST, *dust[1:])
    c.pts(ICE, *dust[:1])
    return c.rows()


# ------------------------------------------------------------------------------------------------- parts
# The things of the colony are drawn in the habitat's own colours (white hull, the teal band, slate fittings, navy screens with aqua
# light), not with furniture.py's wooden office parts.
def console(w: int = 30) -> Canvas:
    """A lab console in 3/4 view, `w` wide inside its outline and as tall as the office desk, so what stands on it stands where it did: a
    cloud top (7 rows) lit paper on its back and left edge, a mist front (6 rows) under a paper lip with the colony's teal band, and a slate
    pedestal set in from both ends (5 rows)."""
    d = Canvas(w + 2, 20)
    d.rect(1, 1, w, 7, CLOUD)
    d.rect(1, 1, w, 1, PAPER)
    d.rect(1, 1, 1, 7, PAPER)
    d.rect(1, 8, w, 13, MIST)
    d.rect(1, 8, w, 8, PAPER)
    d.rect(1, 10, w, 11, TEAL)
    d.rect(4, 14, w - 3, 18, SLATE)
    d.outline(INK)
    return d


def ln2_pot() -> Canvas:
    """A liquid-nitrogen pot clamped on a CPU: a mist cylinder lit cloud on the left and in slate shade on the right, a paper rim round the
    dark nitrogen in its open top and two slate bands of fins."""
    p = Canvas(9, 14)
    p.rect(1, 2, 7, 12, MIST)
    p.rect(1, 2, 2, 12, CLOUD)
    p.rect(6, 2, 7, 12, SLATE)
    p.rect(1, 1, 7, 2, PAPER)                     # the open top, its rim
    p.rect(3, 1, 5, 1, NAVY)                      # the nitrogen inside, dark
    for y in (5, 8):                              # the fins
        p.rect(3, y, 5, y, SLATE)
    p.outline(INK)
    return p


def test_board() -> Canvas:
    """A board lying open on the console, seen steeply: navy with aqua traces and two aqua slots."""
    b = Canvas(16, 6)
    b.rect(1, 1, 14, 4, NAVY)
    b.rect(2, 2, 6, 2, AQUA)
    b.rect(10, 2, 13, 2, AQUA)
    b.rect(9, 3, 13, 3, AQUA)
    b.outline(INK)
    return b


def vapour(c: Canvas, x: int, y: int) -> None:
    """Three cloud wisps over a pot, no outline: they float in the air."""
    c.pts(CLOUD, (x, y + 2), (x + 1, y + 1), (x + 2, y + 1), (x + 3, y), (x - 1, y + 3), (x + 4, y + 2), (x + 5, y + 1))


def screen(graph: bool = True) -> Canvas:
    """A flat screen on a stand, the size of the office CRT: a slate bezel round a navy screen and a slate neck and foot. With `graph`, an
    aqua line climbs across it (the clock going up); without, two aqua lines of text and a cursor."""
    m = Canvas(18, 17)
    m.rect(1, 1, 16, 11, SLATE)
    m.rect(2, 2, 15, 10, NAVY)
    m.rect(7, 12, 10, 13, SLATE)
    m.rect(5, 14, 12, 14, SLATE)
    if graph:
        m.pts(AQUA, (3, 9), (4, 9), (5, 8), (6, 8), (7, 7), (8, 7), (9, 6), (10, 5), (11, 5), (12, 4), (13, 3), (14, 3))
    else:
        m.rect(3, 3, 8, 3, AQUA)
        m.rect(3, 5, 11, 5, AQUA)
        m.px(3, 7, AQUA)
    m.outline(INK)
    return m


def glass_tube(h: int, fluid: str, lit: str, top: str = SLATE) -> Canvas:
    """A cylinder reservoir of glass: a dark cap, coolant to the top with a lit streak on its left and a paper glint, an ink outline."""
    g = Canvas(8, h)
    g.rect(1, 0, 6, 1, top)
    g.rect(1, 2, 6, h - 2, fluid)
    g.rect(2, 2, 2, h - 3, lit)
    g.px(5, 4, PAPER)
    g.rect(1, h - 2, 6, h - 2, top)
    g.outline(INK)
    return g


def cabinet(w: int, h: int) -> Canvas:
    """A low cabinet of the habitat in 3/4 view: a cloud top with a paper back edge, a mist front with the teal band, a slate seam and two
    slate handles, a slate plinth."""
    k = Canvas(w + 2, h + 2)
    k.rect(1, 1, w, 4, CLOUD)
    k.rect(1, 1, w, 1, PAPER)
    k.rect(1, 5, w, h, MIST)
    k.rect(1, 5, w, 5, PAPER)
    k.rect(1, 7, w, 7, TEAL)
    k.rect(w // 2 + 1, 8, w // 2 + 1, h - 1, SLATE)
    k.rect(w // 2 - 2, 9, w // 2 - 1, 10, SLATE)
    k.rect(w // 2 + 3, 9, w // 2 + 4, 10, SLATE)
    k.rect(1, h, w, h, SLATE)
    k.outline(INK)
    return k


def fan_face(c: Canvas, cx: int, cy: int) -> None:
    """A 120 mm fan seen from the front, 11 px: an ink ring, slate inside, four mist blades and a cloud hub."""
    for y in range(cy - 5, cy + 6):
        for x in range(cx - 5, cx + 6):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if d <= 5.5:
                c.px(x, y, INK if d > 4.6 else SLATE)
    for dx, dy in ((-3, -2), (-2, -3), (2, -3), (3, -2), (3, 2), (2, 3), (-2, 3), (-3, 2)):
        c.px(cx + dx, cy + dy, MIST)
    for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        c.px(cx + dx, cy + dy, MIST)
    c.px(cx, cy, CLOUD)


def keyboard() -> Canvas:
    """A flat keyboard: cloud keys on a mist deck."""
    k = Canvas(14, 5)
    k.rect(1, 1, 12, 3, CLOUD)
    k.rect(1, 3, 12, 3, MIST)
    for x in range(2, 12, 2):
        k.px(x, 2, MIST)
    k.outline(INK)
    return k


# ------------------------------------------------------------------------------------------------- Kylning: the colony's cold lab
def k_bench() -> Canvas:
    """2x2: the record bench, a console with a board open on it, a pot of liquid nitrogen steaming on the CPU, and a screen whose graph
    climbs."""
    c = Canvas(32, 32)
    place(c, console(30), 0, 31)
    place(c, test_board(), 0, 19)
    place(c, ln2_pot(), 3, 16)
    vapour(c, 5, 0)
    c.pts(PAPER, (2, 17), (11, 17), (12, 16))     # frost round the pot's foot
    place(c, screen(), 14, 17)
    place(c, keyboard(), 16, 20)
    return c


def k_coolant() -> Canvas:
    """2x2: the coolant station, a low cabinet with two glass reservoirs and a pump on it, an azure tube looping from one to the other."""
    c = Canvas(32, 32)
    place(c, cabinet(28, 14), 1, 31)
    place(c, glass_tube(16, AZURE, SKY), 3, 18)
    place(c, glass_tube(12, AZURE, SKY), 12, 18)
    pump = Canvas(10, 8)                          # the pump: a slate block with a mist top and a sky light
    pump.rect(1, 1, 8, 6, SLATE)
    pump.rect(1, 1, 8, 1, MIST)
    pump.px(6, 4, SKY)
    pump.outline(INK)
    place(c, pump, 20, 18)
    for x, y in ((6, 2), (7, 1), (8, 1), (9, 1), (10, 1), (11, 1), (12, 2), (13, 3), (14, 4), (15, 5)):   # a tube from the tall
        c.px(x, y, AZURE)                                                                                # one over to the short one
    for x, y in ((18, 8), (19, 8), (20, 9), (21, 10), (22, 10), (23, 11)):
        c.px(x, y, AZURE)                         # and on to the pump
    return c


def k_freezer() -> Canvas:
    """2x2: a cryo chest, a white lid seen from above with the habitat's frosted window in it (ice round azure, a paper glint), a mist rim
    over a slate seam, frost hanging from it, a cloud front with the teal band and a snowflake decal, a mist shade on its right end."""
    c = Canvas(32, 32)
    f = Canvas(32, 22)
    f.rect(1, 1, 30, 7, CLOUD)                    # the lid, its back edge lit
    f.rect(2, 1, 29, 1, PAPER)
    f.rect(9, 3, 22, 6, ICE)                      # the window in the lid
    f.rect(10, 4, 21, 6, AZURE)
    f.pts(PAPER, (11, 4), (12, 4))
    f.pts(ICE, (9, 3), (22, 3))
    f.rect(1, 8, 30, 8, MIST)
    f.rect(12, 8, 19, 8, SLATE)                   # the grip in the rim
    f.rect(1, 9, 30, 9, SLATE)                    # the seam under the lid
    f.rect(1, 10, 30, 19, CLOUD)                  # the front, its right end in shade
    f.rect(26, 10, 30, 19, MIST)
    f.rect(1, 15, 30, 16, TEAL)                   # the band
    f.pts(ICE, (3, 10), (4, 10), (4, 11), (9, 10), (22, 10), (23, 10), (23, 11), (28, 10))   # frost hanging from the seam
    f.pts(AZURE, (20, 11), (20, 12), (20, 13), (19, 12), (21, 12), (18, 11), (22, 11), (18, 13), (22, 13))   # a snowflake decal
    f.rect(1, 20, 30, 20, SLATE)
    f.pts(".", (1, 1), (30, 1))                   # the lid's rounded corners
    f.outline(INK)
    place(c, f, 0, 31)
    return c


def k_radiator() -> Canvas:
    """2x2: an external radiator on two feet, a white housing with the teal band and four fans in it, an azure tube from each fitting on
    top down its side."""
    c = Canvas(32, 32)
    r = Canvas(30, 28)
    r.rect(1, 1, 28, 24, CLOUD)
    r.rect(1, 1, 28, 1, PAPER)
    r.rect(1, 1, 1, 24, PAPER)
    r.rect(27, 2, 28, 24, MIST)
    r.rect(1, 14, 28, 14, TEAL)
    fan_face(r, 8, 7)
    fan_face(r, 21, 7)
    fan_face(r, 8, 20)
    fan_face(r, 21, 20)
    r.rect(4, 25, 7, 26, SLATE)                   # the feet
    r.rect(22, 25, 25, 26, SLATE)
    r.outline(INK)
    place(c, r, 1, 31)
    c.rect(26, 2, 28, 3, SLATE)                   # the fittings, and the tubes going down the side to the floor
    c.rect(30, 3, 30, 30, AZURE)
    c.pts(AZURE, (29, 2), (28, 1), (27, 1))
    c.pts(INK, (31, 3), (31, 30), (30, 31))
    return c


def k_shelf() -> Canvas:
    """2x2: a white rack of cooling parts: canisters of coolant, a coil of tubing and a fan, a radiator lying down and a case of
    fittings."""
    c = Canvas(32, 32)
    s = Canvas(32, 31)
    s.rect(1, 1, 2, 29, CLOUD)
    s.rect(1, 1, 1, 29, PAPER)
    s.rect(29, 1, 30, 29, MIST)
    for y in (8, 18, 27):
        s.rect(1, y, 30, y + 1, CLOUD)
        s.rect(1, y + 1, 30, y + 1, MIST)
    for x, col in ((5, AZURE), (10, AQUA), (18, RED)):     # canisters with paper caps and labels
        s.rect(x, 3, x + 3, 7, col)
        s.rect(x + 1, 2, x + 2, 2, PAPER)
        s.rect(x, 5, x + 3, 5, PAPER)
    s.ellipse(9.5, 13.5, 4.0, 3.6, AZURE)                  # a coil of tubing
    s.ellipse(9.5, 13.5, 2.2, 1.8, ".")
    fan = Canvas(12, 12)
    fan_face(fan, 5, 5)
    s.stamp(fan.rows(), 18, 7)
    s.rect(5, 21, 18, 26, SLATE)                           # a radiator lying on its side, its fins
    for x in range(6, 18, 2):
        s.rect(x, 22, x, 25, MIST)
    s.rect(21, 22, 27, 26, CLOUD)                          # a case of fittings
    s.rect(21, 22, 27, 22, PAPER)
    s.rect(21, 24, 27, 24, TEAL)
    s.outline(INK)
    place(c, s, 0, 31)
    return c


def k_paste() -> Canvas:
    """2x2: Pastamannen's console, a tower cooler with its fan, a CPU waiting for paste and the tube of paste."""
    c = Canvas(32, 32)
    place(c, console(30), 0, 31)
    t = Canvas(14, 16)                            # the tower cooler: pewter fins over a slate base, a fan on its front
    t.rect(1, 1, 12, 13, PEWTER)
    for y in range(2, 13, 2):
        t.rect(1, y, 12, y, STEEL)
    t.rect(1, 1, 12, 1, CLOUD)
    t.rect(3, 14, 10, 14, SLATE)
    fan_face(t, 6, 7)
    t.outline(INK)
    place(c, t, 2, 17)
    cpu = Canvas(9, 6)                            # the CPU, its gold lid
    cpu.rect(1, 1, 7, 4, OCHRE)
    cpu.rect(2, 1, 6, 3, GOLD)
    cpu.outline(INK)
    place(c, cpu, 18, 18)
    tube = Canvas(11, 4)                          # the paste: a grey syringe
    tube.rect(1, 1, 7, 2, MIST)
    tube.rect(1, 1, 7, 1, PAPER)
    tube.rect(8, 1, 9, 2, SLATE)
    tube.outline(INK)
    place(c, tube, 18, 21)
    return c


# hangings: one tile each, drawn over the wall's face (rows 3 to 10 are the panels; keep inside them)
def frost_window() -> Canvas:
    """The habitat's round frosted window as its front on the map has it (`fronts.habitat`), seen from inside: an ink ring round ice, the
    azure of the frost behind it and a paper glint."""
    w = Canvas(16, 16)
    w.ellipse(8, 7, 4.0, 4.0, INK)
    w.ellipse(8, 7, 3.0, 3.0, ICE)
    w.ellipse(8.6, 7.6, 2.0, 2.0, AZURE)
    w.px(6, 5, PAPER)
    return w


def records(half: str) -> Canvas:
    """One half of a wall screen of overclocking records (the area's pinned record thread), `l` or `r`: a slate bezel round navy, bars
    that climb from aqua to red across the two halves, and a gold star over the highest."""
    b = Canvas(16, 16)
    x0, x1 = (1, 15) if half == "l" else (0, 14)
    b.rect(x0, 3, x1, 10, SLATE)
    b.rect(x0 + (1 if half == "l" else 0), 4, x1 - (0 if half == "l" else 1), 9, NAVY)
    bars = [(3, 8, AQUA), (6, 7, AQUA), (9, 7, LIME), (12, 6, GOLD)] if half == "l" else [(1, 6, ORANGE), (4, 5, ORANGE), (7, 5, RED)]
    for x, top, col in bars:
        b.rect(x, top, x + 1, 9, col)
    if half == "r":
        b.pts(GOLD, (11, 4), (10, 5), (11, 5), (12, 5), (11, 6))
    else:
        b.rect(3, 5, 8, 5, AQUA)                  # the screen's title, a line
    return b


def gauge() -> Canvas:
    """A round thermometer on the wall: a slate bezel in ink, a paper face with a sky arc for cold and a red one for hot, the needle in the
    cold."""
    g = Canvas(16, 16)
    g.ellipse(8, 7, 4.2, 4.2, INK)
    g.ellipse(8, 7, 3.6, 3.6, SLATE)
    g.ellipse(8, 7, 2.8, 2.8, PAPER)
    g.pts(SKY, (6, 8), (6, 7), (6, 6))
    g.pts(RED, (9, 5), (10, 6), (10, 7))
    g.pts(INK, (8, 7), (7, 7), (7, 8))
    return g


def snow_poster() -> Canvas:
    """The colony's badge: a snowflake of ice on navy in a teal frame, no words."""
    p = Canvas(16, 16)
    p.rect(3, 3, 12, 10, TEAL)
    p.rect(4, 4, 11, 9, NAVY)
    p.rect(7, 4, 8, 9, ICE)
    p.rect(5, 6, 10, 7, ICE)
    p.pts(ICE, (5, 4), (10, 4), (5, 9), (10, 9))
    return p


def wall_fan() -> Canvas:
    """An extract fan set in the hull: a mist housing lit paper on top, the fan behind it."""
    f = Canvas(16, 16)
    f.rect(2, 3, 13, 10, MIST)
    f.rect(2, 3, 13, 3, PAPER)
    blades = Canvas(12, 12)
    fan_face(blades, 5, 5)
    f.stamp([r[1:10] for r in blades.rows()[2:9]], 3, 4)
    f.outline(INK)
    return f


def clock() -> Canvas:
    """A clock of the colony: a slate panel round a navy screen with four aqua digits and the colon between them, blinking in no frame."""
    c = Canvas(16, 16)
    c.rect(1, 4, 14, 10, SLATE)
    c.rect(2, 5, 13, 9, NAVY)
    for x in (3, 5, 9, 11):                        # four digits, a 1x3 stroke and a dot each, the hours and the minutes
        c.rect(x, 6, x, 8, AQUA)
        c.px(x + 1, 6, AQUA)
        c.px(x + 1, 8, AQUA)
    c.pts(AQUA, (7, 6), (7, 8))
    c.outline(INK)
    return c


def warning_sign() -> Canvas:
    """A high-voltage sign by the boss's door: a gold triangle with an ink border and an ink bolt, no words."""
    w = Canvas(16, 16)
    w.poly([(8.0, 2.5), (14.0, 11.5), (2.0, 11.5)], INK)
    w.poly([(8.0, 4.3), (12.4, 10.6), (3.6, 10.6)], GOLD)
    w.pts(INK, (8, 5), (7, 6), (7, 7), (8, 7), (9, 7), (8, 8), (8, 9), (7, 9))
    return w


# floor decor: lies on `.` and `Z` tiles, the player walks over it
def moon_dust(kind: str) -> Canvas:
    """Moon dust tracked in onto the deck, mist with a few ice glints, blown in from one edge of the tile: `a` a long drift, `b` a short
    one. A few lie in K2 and K3, on the hidden zone and off it alike, so the zone tiles carry decor and nothing outlines the zone."""
    c = Canvas(16, 16)
    if kind == "a":
        c.pts(MIST, (0, 4), (1, 5), (2, 4), (3, 6), (4, 5), (5, 7), (6, 6), (7, 8), (2, 7), (5, 9), (8, 10), (1, 8))
        c.pts(ICE, (3, 5), (6, 8))
    else:
        c.pts(MIST, (15, 10), (14, 11), (13, 10), (12, 12), (11, 11), (10, 13), (13, 13))
        c.pts(ICE, (12, 11),)
    return c


def lab_mat(w: int, h: int) -> Canvas:
    """A rubber floor mat of `w` x `h` tiles, a slate field with rows of dusk studs and a dusk rim, 2 px in from the tiles' edges. Drawn and
    placed in no room: Dennis takes the rugs out of every house for now and will put them where they feel right after a playthrough."""
    c = Canvas(w * fu.TILE, h * fu.TILE)
    x0, y0, x1, y1 = 1, 2, w * fu.TILE - 2, h * fu.TILE - 3
    c.rect(x0, y0, x1, y1, DUSK)
    c.rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, SLATE)
    for y in range(y0 + 3, y1 - 1, 3):
        for x in range(x0 + 3 + (y // 3) % 2 * 2, x1 - 1, 4):
            c.px(x, y, DUSK)
    return c


# ------------------------------------------------------------------------------------------------- the kit rows
def kit() -> list[tuple[int, Canvas]]:
    return [
        (112, k_bench()), (114, k_coolant()), (116, k_freezer()), (118, k_radiator()), (120, k_shelf()), (122, k_paste()),
        (124, frost_window()), (125, records("l")), (126, records("r")), (127, gauge()), (140, snow_poster()), (141, wall_fan()),
        (fu.STAIRS_TOP_SLOT, fu.stairs_top_piece(STAIRS)), (143, clock()),
        (144, lab_mat(4, 2)), (153, warning_sign()), (154, moon_dust("a")), (155, moon_dust("b")),
    ]


KIT_WHAT: dict[int, str] = {
    112: "record bench (LN2 pot and screen)", 114: "coolant station", 116: "cryo chest", 118: "external radiator", 120: "cooling shelf",
    122: "paste desk (tower cooler)", 124: "frosted window", 125: "records screen (left)", 126: "records screen (right)",
    127: "thermometer", 140: "colony badge (snowflake)", 141: "wall fan", 142: "top of the stairs", 143: "clock", 144: "lab mat",
    153: "warning sign (high voltage)", 154: "moon dust", 155: "moon dust (short)",
}
