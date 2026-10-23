"""Kylning och överklockning (`ts_ov_kylning.png`): the cold lab, in the look of the physical forum (23 Oct, docs/ART-BIBLE.md section
12.9). A floor of aqua tiles with teal grout, the north wall's face as white tiles over a teal coolant pipe, the wall's top the same slate
as Stationära's so the building reads as one, and the things of the room as cooling hardware that stands on it: the overclocker's record
bench with a pot of liquid nitrogen, a coolant station, a chest freezer, an external radiator, a shelf of cooling parts and Pastamannen's
paste desk. The two hazards of K2 and K3 (`area_tiles.vent`, `area_tiles.pool`) are things on that floor too.

The contract every look module keeps (`looks.py` collects them; `interiors.py` and `tilesets.py` read them):

- `fill()`, `face()`, `floor(v)`: the skin, five colours a frame, ink counted (`interiors.py` has the rules of the wall autotile).
- `LIT`, `INK_LINE`: the colours of a wall frame's lit lip and its contour.
- `NEW_LOOK`: True once the set is drawn in the look of the physical forum (docs/ART-BIBLE.md section 12.9): its exit and boss doors
  are drawn from the skin, with `DOORMAT` the field and stripe colours of the mat in the exit, and a face's ends carry no lit lip.
- `STAIRS`: "wood" or "metal" in a set whose houses have a second floor, else None.
- `kit()`: the pieces of the kit rows, slot -> `Canvas` (slots 112 to 175, `furniture.kit` slices them; a piece's slot is its top left
  tile), and `KIT_WHAT`: slot -> the words `props.csv` and `tools/world_rooms.py` use for it. Keep a slot once a row points at it.
"""
from forge_art import furniture as fu
from forge_art import look_d
from forge_art.furniture import INK, clock, crt, desk, keyboard, place
from forge_art.pix import Canvas

DUSK, STEEL, MIST, PAPER, SAND, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY = "1", "2", "3", "4", "6", "8", "9", "a", "b", "c", "d", "e"
SLATE, PEWTER, CLOUD, CREAM, OCHRE, PINE, TEAL, AQUA, AZURE, ICE = "g", "h", "i", "l", "n", "o", "q", "r", "s", "t"

NEW_LOOK = True
DOORMAT = (DUSK, TEAL)
STAIRS = "metal"
LIT, INK_LINE = STEEL, INK


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above: Stationära's slate with dusk joints, so the forum's walls are one building."""
    return look_d.fill()


def face() -> list[str]:
    """The north wall from inside: the slate top (2 rows and an ink line where it meets the face), white tiles 8 wide and 4 tall in
    aqua grout, the lower course staggered (rows 3 to 10, where the hangings go), and a teal coolant pipe along the foot of the wall,
    lit aqua on top, with an ink clamp on each tile."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, SLATE)
    c.rect(0, 2, 15, 2, INK)
    c.rect(0, 3, 15, 10, CLOUD)
    c.rect(0, 7, 15, 7, AQUA)
    for x in (7, 15):
        c.rect(x, 3, x, 6, AQUA)
    for x in (3, 11):
        c.rect(x, 8, x, 10, AQUA)
    c.rect(0, 11, 15, 11, INK)
    c.rect(0, 12, 15, 12, AQUA)
    c.rect(0, 13, 15, 14, TEAL)
    c.rect(0, 15, 15, 15, INK)
    c.rect(9, 11, 10, 15, INK)                    # the clamp
    return c.rows()


def floor(v: int) -> list[str]:
    """Aqua tiles, one a cell, glazed: an ice lip on the top and left edge, teal grout on the right and bottom; no specks. A variant
    shows a glint on its glaze, two pixels of ice, in one of three places, or none."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, AQUA)
    c.rect(0, 0, 14, 0, ICE)
    c.rect(0, 0, 0, 14, ICE)
    c.rect(15, 0, 15, 15, TEAL)
    c.rect(0, 15, 15, 15, TEAL)
    glint = {1: ((4, 3), (5, 3)), 2: ((10, 9), (11, 9)), 3: ((3, 11), (4, 11))}.get(v, ())
    c.pts(ICE, *glint)
    return c.rows()


# ------------------------------------------------------------------------------------------------- parts
def ln2_pot() -> Canvas:
    """A liquid-nitrogen pot clamped on a CPU: a pewter cylinder with a cloud rim, a lit left side and two steel bands of fins."""
    p = Canvas(9, 14)
    p.rect(1, 2, 7, 12, PEWTER)
    p.rect(1, 2, 2, 12, CLOUD)
    p.rect(6, 2, 7, 12, STEEL)
    p.rect(1, 1, 7, 2, CLOUD)                     # the open top, its rim
    p.rect(3, 1, 5, 1, SLATE)                     # the nitrogen inside, dark
    for y in (5, 8):                              # the fins
        p.rect(3, y, 5, y, STEEL)
    p.outline(INK)
    return p


def test_board() -> Canvas:
    """A motherboard lying open on a bench, seen steeply: pine with a lime trace and two lime slots."""
    b = Canvas(16, 6)
    b.rect(1, 1, 14, 4, PINE)
    b.rect(2, 2, 6, 2, LIME)
    b.rect(10, 2, 13, 2, LIME)
    b.rect(9, 3, 13, 3, LIME)
    b.outline(INK)
    return b


def vapour(c: Canvas, x: int, y: int) -> None:
    """Three cloud wisps over a pot, no outline: they float in the air."""
    c.pts(CLOUD, (x, y + 2), (x + 1, y + 1), (x + 2, y + 1), (x + 3, y), (x - 1, y + 3), (x + 4, y + 2), (x + 5, y + 1))


def graph_crt() -> Canvas:
    """The shared beige CRT with a rising lime graph on its pine screen instead of a prompt: the clock climbing."""
    m = crt()
    m.rect(3, 4, 12, 11, PINE)
    for x, y in ((4, 10), (5, 10), (6, 9), (7, 9), (8, 8), (9, 7), (10, 6), (11, 5)):
        m.px(x, y, LIME)
    return m


def glass_tube(h: int, fluid: str, lit: str, top: str = SLATE) -> Canvas:
    """A cylinder reservoir of glass: a dark cap, coolant to the top with a lit streak on its left and an ice glint, an ink outline."""
    g = Canvas(8, h)
    g.rect(1, 0, 6, 1, top)
    g.rect(1, 2, 6, h - 2, fluid)
    g.rect(2, 2, 2, h - 3, lit)
    g.px(5, 4, ICE)
    g.rect(1, h - 2, 6, h - 2, top)
    g.outline(INK)
    return g


def cabinet(w: int, h: int) -> Canvas:
    """A low steel cabinet in 3/4 view: a cloud top with a lit back edge, a pewter front with a seam, a handle and a dark plinth."""
    k = Canvas(w + 2, h + 2)
    k.rect(1, 1, w, 4, MIST)
    k.rect(1, 1, w, 1, CLOUD)
    k.rect(1, 5, w, h, PEWTER)
    k.rect(1, 5, w, 5, CLOUD)
    k.rect(w // 2 + 1, 6, w // 2 + 1, h - 1, STEEL)
    k.rect(w // 2 - 2, 8, w // 2 - 1, 9, SLATE)
    k.rect(w // 2 + 3, 8, w // 2 + 4, 9, SLATE)
    k.rect(1, h, w, h, SLATE)
    k.outline(INK)
    return k


def fan_face(c: Canvas, cx: int, cy: int) -> None:
    """A 120 mm fan seen from the front, 11 px: an ink ring, dusk inside, four pewter blades and a slate hub."""
    for y in range(cy - 5, cy + 6):
        for x in range(cx - 5, cx + 6):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if d <= 5.5:
                c.px(x, y, INK if d > 4.6 else DUSK)
    for dx, dy in ((-3, -2), (-2, -3), (2, -3), (3, -2), (3, 2), (2, 3), (-2, 3), (-3, 2)):
        c.px(cx + dx, cy + dy, PEWTER)
    for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        c.px(cx + dx, cy + dy, STEEL)
    c.px(cx, cy, SLATE)


# ------------------------------------------------------------------------------------------------- Kylning: the cold lab
def k_bench() -> Canvas:
    """2x2: the record bench, a desk with a board open on it, a pot of liquid nitrogen steaming on the CPU, and a CRT whose graph climbs."""
    c = Canvas(32, 32)
    place(c, desk(30), 0, 31)
    place(c, test_board(), 0, 19)
    place(c, ln2_pot(), 3, 16)
    vapour(c, 5, 0)
    c.pts(CLOUD, (2, 17), (11, 17), (12, 16))     # frost round the pot's foot
    place(c, graph_crt(), 14, 17)
    place(c, keyboard(), 16, 20)
    return c


def k_coolant() -> Canvas:
    """2x2: the coolant station, a low cabinet with two glass reservoirs and a pump on it, an azure tube looping from one to the other."""
    c = Canvas(32, 32)
    place(c, cabinet(28, 14), 1, 31)
    place(c, glass_tube(16, AZURE, SKY), 3, 18)
    place(c, glass_tube(12, AZURE, SKY), 12, 18)
    pump = Canvas(10, 8)                          # the pump: a slate block with a sky light
    pump.rect(1, 1, 8, 6, SLATE)
    pump.rect(1, 1, 8, 1, STEEL)
    pump.px(6, 4, SKY)
    pump.outline(INK)
    place(c, pump, 20, 18)
    for x, y in ((6, 2), (7, 1), (8, 1), (9, 1), (10, 1), (11, 1), (12, 2), (13, 3), (14, 4), (15, 5)):   # a tube from the tall
        c.px(x, y, AZURE)                                                                                # one over to the short one
    for x, y in ((18, 8), (19, 8), (20, 9), (21, 10), (22, 10), (23, 11)):
        c.px(x, y, AZURE)                         # and on to the pump
    return c


def k_freezer() -> Canvas:
    """2x2: a chest freezer, a white lid seen from above over a dark seam, frost along its edge, a cloud front with a snowflake decal,
    a teal display and a grille at the foot."""
    c = Canvas(32, 32)
    f = Canvas(32, 22)
    f.rect(1, 1, 30, 7, PAPER)                    # the lid, its back edge lit and its front rim
    f.rect(2, 1, 29, 1, ICE)
    f.rect(1, 8, 30, 8, MIST)
    f.rect(12, 8, 19, 8, SLATE)                   # the grip in the rim
    f.rect(1, 9, 30, 9, SLATE)                    # the seam under the lid
    f.rect(1, 10, 30, 19, CLOUD)                  # the front, its right end in shade
    f.rect(26, 10, 30, 19, MIST)
    f.pts(ICE, (3, 10), (4, 10), (4, 11), (9, 10), (22, 10), (23, 10), (23, 11), (28, 10))   # frost hanging from the seam
    f.pts(AZURE, (6, 12), (6, 13), (6, 14), (6, 15), (6, 16), (4, 14), (5, 14), (7, 14), (8, 14),
          (4, 12), (8, 12), (4, 16), (8, 16))     # a snowflake decal
    f.rect(19, 12, 23, 14, TEAL)                  # the display
    f.pts(AQUA, (20, 13), (22, 13))
    for x in range(12, 19, 2):                    # the grille at the foot
        f.rect(x, 17, x, 18, MIST)
    f.rect(1, 20, 30, 20, SLATE)
    f.pts(".", (1, 1), (30, 1))                   # the lid's rounded corners
    f.outline(INK)
    place(c, f, 0, 31)
    return c


def k_radiator() -> Canvas:
    """2x2: an external radiator on two feet, four fans behind a slate frame, an azure tube from each fitting on top down its side."""
    c = Canvas(32, 32)
    r = Canvas(30, 28)
    r.rect(1, 1, 28, 24, SLATE)
    for y in range(3, 24, 2):                     # the core's fins, seen between the fans
        r.rect(2, y, 27, y, STEEL)
    r.rect(1, 1, 28, 1, PEWTER)
    r.rect(1, 1, 1, 24, PEWTER)
    fan_face(r, 8, 8)
    fan_face(r, 21, 8)
    fan_face(r, 8, 19)
    fan_face(r, 21, 19)
    r.rect(4, 25, 7, 26, SLATE)                   # the feet
    r.rect(22, 25, 25, 26, SLATE)
    r.outline(INK)
    place(c, r, 1, 31)
    c.rect(26, 2, 28, 3, PEWTER)                  # the fittings, and the tubes going down the side to the floor
    c.rect(30, 3, 30, 30, AZURE)
    c.pts(AZURE, (29, 2), (28, 1), (27, 1))
    c.pts(INK, (31, 3), (31, 30), (30, 31))
    return c


def k_shelf() -> Canvas:
    """2x2: a steel shelf of cooling parts: bottles of coolant, a coil of tubing and a fan, a radiator lying down and a box of fittings."""
    c = Canvas(32, 32)
    s = Canvas(32, 31)
    s.rect(1, 1, 1, 29, STEEL)
    s.rect(2, 1, 2, 29, PEWTER)
    s.rect(30, 1, 30, 29, SLATE)
    s.rect(29, 1, 29, 29, STEEL)
    for y in (8, 18, 27):
        s.rect(1, y, 30, y + 1, PEWTER)
        s.rect(1, y + 1, 30, y + 1, STEEL)
    for x, col in ((5, AZURE), (10, LIME), (18, RED)):     # coolant bottles with paper caps and labels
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
        s.rect(x, 22, x, 25, STEEL)
    s.rect(21, 22, 27, 26, CREAM)                          # a box of fittings
    s.rect(21, 22, 27, 22, PAPER)
    s.rect(23, 24, 25, 24, AZURE)
    s.outline(INK)
    place(c, s, 0, 31)
    return c


def k_paste() -> Canvas:
    """2x2: Pastamannen's desk, a tower cooler with its fan, a CPU waiting for paste and the tube of paste."""
    c = Canvas(32, 32)
    place(c, desk(30), 0, 31)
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
    cpu.rect(1, 1, 7, 4, FOREST)
    cpu.rect(2, 1, 6, 3, OCHRE)
    cpu.rect(2, 1, 6, 1, GOLD)
    cpu.outline(INK)
    place(c, cpu, 18, 18)
    tube = Canvas(11, 4)                          # the paste: a grey syringe
    tube.rect(1, 1, 7, 2, MIST)
    tube.rect(1, 1, 7, 1, PAPER)
    tube.rect(8, 1, 9, 2, SLATE)
    tube.outline(INK)
    place(c, tube, 18, 21)
    return c


# hangings: one tile each, drawn over the wall's face (rows 3 to 10 are the tiles; keep inside them)
def frost_window() -> Canvas:
    """A lab window, steel frame round two ice panes with a sky reflection and frost in the lower corners."""
    w = Canvas(16, 16)
    w.rect(1, 3, 14, 10, STEEL)
    w.rect(2, 4, 7, 9, ICE)
    w.rect(9, 4, 13, 9, ICE)
    w.rect(2, 4, 7, 5, SKY)
    w.rect(9, 4, 13, 5, SKY)
    w.pts(PAPER, (2, 9), (3, 9), (2, 8), (12, 9), (13, 9), (13, 8), (4, 7))
    w.rect(0, 10, 15, 10, PEWTER)                 # the sill
    return w


def records(half: str) -> Canvas:
    """One half of a whiteboard of overclocking records (the area's pinned record thread), `l` or `r`: a steel frame, bars that climb
    from lime to red across the two halves, and a gold star over the highest."""
    b = Canvas(16, 16)
    x0, x1 = (1, 15) if half == "l" else (0, 14)
    b.rect(x0, 3, x1, 10, STEEL)
    b.rect(x0 + (1 if half == "l" else 0), 4, x1 - (0 if half == "l" else 1), 9, PAPER)
    bars = [(3, 8, LIME), (6, 7, LIME), (9, 7, GOLD), (12, 6, GOLD)] if half == "l" else [(1, 6, ORANGE), (4, 5, ORANGE), (7, 5, RED)]
    for x, top, col in bars:
        b.rect(x, top, x + 1, 9, col)
    if half == "r":
        b.pts(GOLD, (11, 4), (10, 5), (11, 5), (12, 5), (11, 6))
    else:
        b.rect(3, 5, 8, 5, NAVY)                  # the board's title, a line
    return b


def gauge() -> Canvas:
    """A round thermometer on the wall: an ink rim, a paper face with a sky arc for cold and a red one for hot, the needle in the cold."""
    g = Canvas(16, 16)
    g.ellipse(8, 7, 4.2, 4.2, INK)
    g.ellipse(8, 7, 3.2, 3.2, PAPER)
    g.pts(SKY, (5, 8), (5, 7), (6, 5))
    g.pts(RED, (10, 5), (11, 7), (11, 8))
    g.pts(INK, (8, 7), (7, 7), (6, 8))
    return g


def snow_poster() -> Canvas:
    """A framed poster of a snowflake, ice on navy, no words."""
    p = Canvas(16, 16)
    p.rect(3, 3, 12, 10, STEEL)
    p.rect(4, 4, 11, 9, NAVY)
    p.rect(7, 4, 8, 9, ICE)
    p.rect(5, 6, 10, 7, ICE)
    p.pts(ICE, (5, 4), (10, 4), (5, 9), (10, 9))
    return p


def wall_fan() -> Canvas:
    """An extract fan set in the wall: a steel housing, the fan behind it."""
    f = Canvas(16, 16)
    f.rect(2, 3, 13, 10, STEEL)
    f.rect(2, 3, 13, 3, PEWTER)
    blades = Canvas(12, 12)
    fan_face(blades, 5, 5)
    f.stamp([r[1:10] for r in blades.rows()[2:9]], 3, 4)
    f.outline(INK)
    return f


def warning_sign() -> Canvas:
    """A high-voltage sign by the boss's door: a gold triangle with an ink border and an ink bolt, no words."""
    w = Canvas(16, 16)
    w.poly([(8.0, 2.5), (14.0, 11.5), (2.0, 11.5)], INK)
    w.poly([(8.0, 4.3), (12.4, 10.6), (3.6, 10.6)], GOLD)
    w.pts(INK, (8, 5), (7, 6), (7, 7), (8, 7), (9, 7), (8, 8), (8, 9), (7, 9))
    return w


# floor decor: lies on `.` and `Z` tiles, the player walks over it
def cracked_tile(kind: str) -> Canvas:
    """A floor tile with a hairline crack in teal, the grout's colour, run in from one of its edges: `a` long with a branch, `b` short.
    A few lie in K2 and K3, on the hidden zone and off it alike, so the zone tiles carry decor and nothing outlines the zone."""
    c = Canvas(16, 16)
    if kind == "a":
        c.pts(TEAL, (0, 4), (1, 4), (2, 5), (3, 5), (4, 6), (5, 7), (6, 7), (7, 8), (8, 9), (5, 8), (5, 9), (4, 10))
    else:
        c.pts(TEAL, (14, 10), (13, 10), (12, 11), (11, 11), (10, 12), (9, 13))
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
        (144, lab_mat(4, 2)), (153, warning_sign()), (154, cracked_tile("a")), (155, cracked_tile("b")),
    ]


KIT_WHAT: dict[int, str] = {
    112: "record bench (LN2 pot and CRT)", 114: "coolant station", 116: "chest freezer", 118: "external radiator", 120: "cooling shelf",
    122: "paste desk (tower cooler)", 124: "frosted window", 125: "records board (left)", 126: "records board (right)", 127: "thermometer",
    140: "poster (snowflake)", 141: "wall fan", 142: "top of the stairs", 143: "clock", 144: "lab mat",
    153: "warning sign (high voltage)", 154: "cracked tile", 155: "cracked tile (short)",
}
