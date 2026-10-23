"""The sci-fi map (23 Oct, docs/ART-BIBLE.md section 12.9, "The outdoor map"): every section of the forum is a town in a look of its own,
and the map between them is the network they all hang on.

Dennis's call after the physical town: it did not feel like being inside an internet forum, so the map went sci-fi, and of the seven
takes he saw (`docs/screenshots/physical-forum/map-scifi-takes.png`) he liked them all and asked for one a section:

  S  Startsidan    the white hologram city: white blocks with teal light seams, white post cards, holo pads in the floor
  M  Marknad       the neon night market: the brick hall at night, lit windows, neon likes, quotes and reply arrows
  F  Fyndtrådar    the space station port: hull plating, a window strip of stars, deck plates, cabins with portholes
  D  Stationära    the data city: beige PC towers for walls, a motherboard for a yard, every house a forum post
  G  Grafikkort    the dark industrial station: gunmetal, hot pipes, orange warning lights, hazard stripes
  K  Kylning       the ice moon colony: frosted crater ridges, moon dust, habitat modules with solar panels
  O  Övriga ämnen  the neon grid: black blocks with violet light, glowing posts, the troll's big top in neon

Between the towns the walls are dark server racks and the roads one data lane, so the map reads as one forum. This module holds what is
not a front, a paving or a sign: the wall autotile of the map and of each town (`WALL_SLOTS`), the street lamp of each town (`LAMP_SLOTS`),
and the shared builder of a wall autotile. A wall frame holds eight colours, ink counted, like the map's other pieces (`forge.py`).
"""
import random

from forge_art.pix import Canvas

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"
TOWNS = "SMFDGKO"
# How far round a town's rectangle (map_regions.csv) its walls reach; `RoomData.WALL_REACH` is the same number.
WALL_REACH = 2
# The first slot of each town's 16 wall frames in `ts_ov_map.png` (rows 24 to 30 of the sheet); slots 0 to 15 are the walls between towns.
WALL_SLOTS = {t: 384 + 16 * i for i, t in enumerate(TOWNS)}
# The lantern's slot of each town's lamp (row 21 of the sheet); the post is the slot under it, 16 more.
LAMP_SLOTS = {t: 340 + i for i, t in enumerate(TOWNS)}


def autotile(top: list[str], face: list[str], lit: str, dark: str) -> list[list[str]]:
    """The 16 frames of a wall autotile (mask N=1 E=2 S=4 W=8, a set bit for a solid neighbour) from its top seen from above and its
    face, the side that shows where the south is open: an ink contour on every other open side, `lit` inside it on the north and west
    (the light comes from the top left) and `dark` on the east."""
    out = []
    for mask in range(16):
        c = Canvas(16, 16, face if not mask & 4 else top)
        y0, y1 = (1 if not mask & 1 else 0), (14 if not mask & 4 else 15)
        if not mask & 1:
            c.rect(0, 0, 15, 0, INK)
            c.rect(0, 1, 15, 1, lit)
        if not mask & 8:
            c.rect(0, 0, 0, 15, INK)
            c.rect(1, y0, 1, y1, lit)
        if not mask & 2:
            c.rect(15, 0, 15, 15, INK)
            c.rect(14, y0, 14, y1, dark)
        out.append(c.rows())
    return out


# ------------------------------------------------------------------- between the towns: dark server racks
def racks_top() -> list[str]:
    """Rows of server racks seen from above: slate tops 7 wide between ink aisles, a vent on each and one status LED a rack."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SLATE)
    for x in (7, 15):
        c.rect(x, 0, x, 15, INK)
    c.rect(0, 15, 15, 15, DUSK)
    for x0 in (0, 8):
        c.rect(x0 + 2, 5, x0 + 4, 5, DUSK)
        c.rect(x0 + 2, 7, x0 + 4, 7, DUSK)
    c.px(5, 11, LIME)
    c.px(13, 3, SKY)
    return c.rows()


def racks_face() -> list[str]:
    """The fronts of the racks: the top's edge with a lit lip, then dusk panels of drive slots with green and blue LEDs, an ink foot."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 2, SLATE)
    c.rect(0, 3, 15, 3, PEWTER)
    c.rect(0, 4, 15, 14, DUSK)
    for x0 in (0, 8):
        c.rect(x0 + 7, 4, x0 + 7, 14, INK)
        for y in (5, 7, 9, 11, 13):
            c.rect(x0 + 1, y, x0 + 4, y, SLATE)
        c.px(x0 + 6, 5, LIME)
        c.px(x0 + 6, 9, SKY if x0 else LIME)
        c.px(x0 + 6, 13, LIME if x0 else SKY)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


# ------------------------------------------------------------------- S: white blocks with teal light seams
def white_top() -> list[str]:
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, CLOUD)
    c.rect(0, 15, 15, 15, MIST)
    c.rect(15, 0, 15, 15, MIST)
    c.rect(0, 0, 14, 0, PAPER)
    c.rect(4, 7, 11, 7, AQUA)
    return c.rows()


def white_face() -> list[str]:
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, CLOUD)
    c.rect(0, 0, 15, 1, PAPER)
    c.rect(0, 6, 15, 6, AQUA)
    c.rect(0, 7, 15, 7, TEAL)
    c.rect(0, 10, 15, 14, MIST)
    c.rect(15, 2, 15, 14, MIST)
    c.rect(0, 15, 15, 15, PEWTER)
    return c.rows()


# ------------------------------------------------------------------- M: the night market's hedge
def night_hedge_top() -> list[str]:
    """The box hedge of the physical town at night: its clumps one step darker."""
    from forge_art import tilesets_map
    return night(tilesets_map.hedge_fill())


def night_hedge_face() -> list[str]:
    from forge_art import tilesets_map
    return night(tilesets_map.hedge_face())


# The night's ramp (Marknad, the neon night market): each colour one step into the dark, the lit glass of a window turned warm.
NIGHT = {DUSK: INK, STEEL: SLATE, MIST: PEWTER, PAPER: MIST, BROWN: WALNUT, SAND: OAK, FOREST: PINE, LEAF: FOREST, PINE: INK,
         SLATE: DUSK, PEWTER: STEEL, CLOUD: MIST, WALNUT: INK, OAK: BROWN, CREAM: SAND, RUST: MAROON, ICE: GOLD, AZURE: ORANGE,
         NAVY: DUSK, SKY: AZURE, MAROON: WALNUT, OCHRE: OAK}


def night(rows: list[str], keep: str = "") -> list[str]:
    """A picture at night (`NIGHT`), the colours in `keep` left lit."""
    return ["".join(ch if ch in keep else NIGHT.get(ch, ch) for ch in r) for r in rows]


# ------------------------------------------------------------------- F: the station's hull and bulkhead
def hull_top() -> list[str]:
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, PEWTER)
    for x0 in (0, 8):
        for y0 in (0, 8):
            c.rect(x0 + 7, y0, x0 + 7, y0 + 7, SLATE)
            c.rect(x0, y0 + 7, x0 + 7, y0 + 7, SLATE)
            c.rect(x0, y0, x0 + 6, y0, CLOUD)
            c.pts(STEEL, (x0 + 1, y0 + 2), (x0 + 5, y0 + 5))
    return c.rows()


def bulkhead() -> list[str]:
    """A bulkhead: the hull's edge, steel panels, a window strip of stars and a band of hazard stripes, an ink foot."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, PEWTER)
    c.rect(0, 2, 15, 2, SLATE)
    c.rect(0, 3, 15, 14, STEEL)
    c.rect(7, 3, 7, 14, SLATE)
    c.rect(15, 3, 15, 14, SLATE)
    c.rect(0, 5, 15, 9, INK)
    c.rect(0, 4, 15, 4, PEWTER)
    c.rect(0, 10, 15, 10, PEWTER)
    c.pts(PAPER, (3, 6), (11, 8), (14, 6))
    c.pts(LIME, (7, 7))
    for x in range(16):
        c.px(x, 12, GOLD if x % 4 < 2 else INK)
        c.px(x, 13, GOLD if (x + 1) % 4 < 2 else INK)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


# ------------------------------------------------------------------- D: a wall of beige PC towers
def towers_top() -> list[str]:
    """Beige towers standing side by side and row behind row, seen from above: sand tops 7 by 15 lit cream on their back and left
    edge, a vent of brown slits on each, ink gaps between them."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SAND)
    for x0 in (0, 8):
        c.rect(x0, 0, x0 + 6, 0, CREAM)
        c.rect(x0, 0, x0, 14, CREAM)
        c.rect(x0 + 7, 0, x0 + 7, 15, INK)
        for y in (4, 6, 8):
            c.rect(x0 + 2, y, x0 + 4, y, BROWN)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


def towers_face() -> list[str]:
    """The towers' fronts: a 5.25" bay with its slot, a floppy drive, a power LED that is lit on one, an ink foot."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, CREAM)
    c.rect(0, 2, 15, 2, PAPER)
    c.rect(0, 3, 15, 14, CREAM)
    for x0 in (0, 8):
        c.rect(x0 + 6, 3, x0 + 6, 14, SAND)
        c.rect(x0 + 7, 3, x0 + 7, 14, INK)
        c.rect(x0 + 1, 4, x0 + 5, 5, SAND)
        c.rect(x0 + 1, 5, x0 + 5, 5, INK)
        c.rect(x0 + 2, 8, x0 + 4, 8, INK)
        c.px(x0 + 4, 11, LIME if x0 == 0 else FOREST)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


# ------------------------------------------------------------------- G: the dark industrial hull
def iron_top() -> list[str]:
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SLATE)
    for k in (0, 8):
        c.rect(k + 7, 0, k + 7, 15, INK)
        c.rect(0, k + 7, 15, k + 7, INK)
        c.px(k + 1, 1, STEEL)
        c.px(k + 1, 9, STEEL)
    c.rect(0, 3, 15, 4, RUST)                             # a hot pipe across
    c.rect(0, 3, 15, 3, ORANGE)
    c.rect(0, 5, 15, 5, MAROON)
    return c.rows()


def iron_face() -> list[str]:
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, SLATE)
    c.rect(0, 2, 15, 2, STEEL)
    c.rect(0, 3, 15, 14, SLATE)
    for x in (0, 8):
        c.rect(x + 7, 3, x + 7, 11, INK)
        c.pts(STEEL, (x + 1, 4), (x + 5, 4))
        c.rect(x + 2, 6, x + 4, 6, ORANGE)
        c.rect(x + 2, 7, x + 4, 7, MAROON)
    for x in range(16):
        c.px(x, 12, GOLD if x % 4 < 2 else INK)
        c.px(x, 13, GOLD if (x + 1) % 4 < 2 else INK)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


# ------------------------------------------------------------------- K: frosted crater ridges of an ice moon
def ice_rock_top() -> list[str]:
    rng = random.Random("ice-rock")
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, STEEL)
    for cx, cy, r in ((4, 4, 3.2), (12, 11, 2.6)):
        c.ellipse(cx, cy, r, r * 0.8, SLATE)
        c.ellipse(cx + 0.6, cy + 0.6, r - 1, (r - 1) * 0.8, DUSK)
        c.px(int(cx - r + 1), int(cy - 1), ICE)
    for _ in range(6):
        c.px(rng.randrange(16), rng.randrange(16), PEWTER)
    for _ in range(3):
        c.px(rng.randrange(16), rng.randrange(16), ICE)
    return c.rows()


def ice_cliff() -> list[str]:
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, STEEL)
    c.rect(0, 0, 15, 1, ICE)
    for y, off in ((5, 0), (9, 5), (12, 2)):
        for x in range(16):
            if (x + off) % 7 < 5:
                c.px(x, y, SLATE)
    c.pts(PEWTER, (3, 4), (11, 8), (6, 11))
    c.pts(ICE, (2, 2), (9, 2), (13, 3))
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


# ------------------------------------------------------------------- O: black blocks with violet light
def grid_top() -> list[str]:
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, INK)
    for k in (0, 8):
        c.rect(k + 1, 1, k + 6, 6, DUSK)
        c.rect(k + 1, 9, k + 6, 14, DUSK)
    c.pts(PLUM, (3, 3), (12, 11))
    return c.rows()


def grid_face() -> list[str]:
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, INK)
    c.rect(0, 2, 15, 2, VIOLET)
    for x in (3, 11):
        c.rect(x, 5, x, 12, PLUM)
        c.rect(x, 7, x, 9, LILAC)
    c.rect(0, 14, 15, 14, PLUM)
    return c.rows()


WALLS = {
    "": (racks_top, racks_face, PEWTER, DUSK),
    "S": (white_top, white_face, PAPER, MIST),
    "M": (night_hedge_top, night_hedge_face, FOREST, PINE),
    "F": (hull_top, bulkhead, CLOUD, STEEL),
    "D": (towers_top, towers_face, CREAM, BROWN),
    "G": (iron_top, iron_face, STEEL, DUSK),
    "K": (ice_rock_top, ice_cliff, ICE, SLATE),
    "O": (grid_top, grid_face, VIOLET, PLUM),
}


def walls(town: str) -> list[list[str]]:
    """The 16 frames of the walls of a town ("" for the walls between the towns)."""
    top, face, lit, dark = WALLS[town]
    return autotile(top(), face(), lit, dark)


# ------------------------------------------------------------------- the street lamp of each town (16x32: the lantern, then the post)
def lamp_white() -> Canvas:
    """Startsidan: a white post with a teal ring of light floating over it."""
    c = Canvas(16, 32)
    c.rect(7, 8, 8, 28, PAPER)
    c.rect(8, 8, 8, 28, CLOUD)
    c.rect(5, 28, 10, 30, CLOUD)
    c.ellipse(7.5, 5, 4.0, 1.8, AQUA)
    c.ellipse(7.5, 5, 2.4, 0.9, PAPER)
    c.outline(INK)
    return c


def lamp_lantern() -> Canvas:
    """Marknad: the street lamp of the physical town, its lantern lit."""
    from forge_art import tilesets_map
    return tilesets_map.street_lamp()


def lamp_panel() -> Canvas:
    """Fyndtrådar: a steel post with a white light panel."""
    c = Canvas(16, 32)
    c.rect(7, 10, 8, 29, STEEL)
    c.rect(7, 10, 7, 29, PEWTER)
    c.rect(5, 29, 10, 30, SLATE)
    c.rect(4, 4, 11, 9, SLATE)
    c.rect(5, 6, 10, 8, PAPER)
    c.rect(5, 8, 10, 8, ICE)
    c.outline(INK)
    return c


def lamp_orb() -> Canvas:
    """Stationära: a holo orb over an emitter ring on a slate pole."""
    c = Canvas(16, 32)
    c.rect(7, 13, 8, 28, SLATE)
    c.rect(7, 13, 7, 28, PEWTER)
    c.rect(5, 28, 10, 30, SLATE)
    c.rect(5, 29, 10, 29, AZURE)
    c.rect(5, 12, 10, 12, AZURE)
    c.ellipse(7.5, 7, 3.6, 3.6, SKY)
    c.ellipse(7.5, 7, 2.1, 2.1, ICE)
    c.px(6, 5, PAPER)
    c.outline(INK)
    return c


def lamp_cage() -> Canvas:
    """Grafikkort: an orange work light in an ink cage on a slate post."""
    c = Canvas(16, 32)
    c.rect(7, 10, 8, 29, SLATE)
    c.rect(7, 10, 7, 29, STEEL)
    c.rect(5, 29, 10, 30, DUSK)
    c.rect(4, 3, 11, 9, INK)
    c.rect(5, 4, 10, 8, ORANGE)
    c.rect(5, 6, 10, 6, INK)
    c.rect(7, 4, 7, 8, INK)
    c.rect(5, 4, 6, 4, GOLD)
    c.outline(INK)
    return c


def lamp_beacon() -> Canvas:
    """Kylning: a lattice mast with a red beacon on top."""
    c = Canvas(16, 32)
    c.rect(7, 5, 8, 29, PEWTER)
    c.rect(8, 5, 8, 29, STEEL)
    for y in range(8, 28, 4):
        c.line(7, y, 8, y + 2, SLATE)
    c.rect(5, 29, 10, 30, STEEL)
    c.rect(6, 2, 9, 4, INK)
    c.rect(7, 2, 8, 3, RED)
    c.px(7, 2, PAPER)
    c.outline(INK)
    return c


def lamp_rod() -> Canvas:
    """Övriga ämnen: a rod of violet light on a dusk foot."""
    c = Canvas(16, 32)
    c.rect(7, 4, 8, 28, INK)
    c.rect(7, 4, 7, 28, VIOLET)
    c.rect(8, 6, 8, 26, LILAC)
    c.rect(5, 28, 10, 30, DUSK)
    c.rect(5, 29, 10, 29, VIOLET)
    c.rect(6, 2, 9, 3, LILAC)
    c.rect(7, 1, 8, 1, PAPER)
    c.outline(INK)
    return c


LAMPS = {"S": lamp_white, "M": lamp_lantern, "F": lamp_panel, "D": lamp_orb, "G": lamp_cage, "K": lamp_beacon, "O": lamp_rod}


def tiles() -> dict[int, list[str]]:
    """Slot -> cell: the walls between the towns (0 to 15), each town's walls and each town's lamp."""
    out = {}
    for i, frame in enumerate(walls("")):
        out[i] = frame
    for town in TOWNS:
        for i, frame in enumerate(walls(town)):
            out[WALL_SLOTS[town] + i] = frame
        rows = LAMPS[town]().rows()
        out[LAMP_SLOTS[town]] = [r[:16] for r in rows[:16]]
        out[LAMP_SLOTS[town] + 16] = [r[:16] for r in rows[16:]]
    return out
