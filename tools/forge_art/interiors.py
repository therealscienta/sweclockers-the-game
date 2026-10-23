"""The skins of the interiors (A5, docs/ART-BIBLE.md section 12.5, the mock-ups `1-interior-marknad.png` and
`2-interiors-stationara-fyndtradar.png`, option B): every house repeats its front on the inside, so the player who walks through the
door sees the same awning, the same drive bays or the same price banner on the wall in front of them.

A skin is a wall autotile of 16 frames and four floors, put in the town's interior tileset after the stairs: slots 80 to 95 and 96 to 99
(`WALL_SLOT`, `FLOOR_SLOT`). The plain wall (slots 0 to 15) and floor (16 to 19) stay as they were, so a room that does not wear the skin
(the house sizes the engine leaves out, `SKIN_SIZES` in data/constants.csv) looks as before.

Walls follow the old contract, mask N=1 E=2 S=4 W=8 with a set bit for a solid neighbour, so the wall tile of a room's north side (floor
to its south, mask 11) is the FACE: the front's look seen from inside, a tile of it that repeats every 16 px along the wall. Every other
tile is the FILL, the town's wall material (planks, panels, fins, cardboard), with a lip on each open side: an ink contour at the edge
and a lit line inside it. A tile with its south side open takes the face first and the lips over it, so a stub of wall in the middle of
a room is the same as one on its edge. The four floors are the town's ground indoors: the outdoor paving's kin, quieter.

Each wall frame and each floor holds five colours at most, ink counted (`forge.py` checks it). A hub skin is drawn in slot letters (F dusk,
S ink, W steel, R mist, A and H the accent and its shade) so Startsidan and Fyndtrådar bake from one drawing, sky and navy against lime and
forest; the others are drawn in palette digits.
"""
import random

from forge_art.pix import Canvas
from forge_art.town_ground import specks

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
WALL_SLOT = 80
FLOOR_SLOT = 96
VARIANTS = 4


def walls(fill: list[str], face: list[str], lit: str, ink: str = INK, face_lit: bool = True) -> list[list[str]]:
    """The 16 frames of the wall autotile from the town's fill, its face, the colour of the lit lip and the ink of the contour (the hub's is
    its slot letter S, so a frame does not count the same ink twice). With `face_lit` false, the side of a face (the end of a wall stub
    in the room) has the ink contour alone, so a face keeps its own five colours."""
    out = []
    for mask in range(16):
        is_face = not mask & 4
        c = Canvas(16, 16, face if is_face else fill)
        side_lit = lit if face_lit or not is_face else None
        if not mask & 1 and mask & 4:      # the north lip, except where the face has its own top
            c.rect(0, 0, 15, 0, ink)
            c.rect(0, 1, 15, 1, lit)
        if not mask & 2:
            c.rect(15, 0, 15, 15, ink)
            if side_lit:
                c.rect(14, 0, 14, 15, side_lit)
        if not mask & 8:
            c.rect(0, 0, 0, 15, ink)
            if side_lit:
                c.rect(1, 0, 1, 15, side_lit)
        out.append(c.rows())
    return out


def _rng(area: str, v: int) -> random.Random:
    return random.Random(f"floor:{area}:{v}")


# ---------------------------------------------------------------- Startsidan and Fyndtrådar (the hub, slot letters)
def hub_fill() -> list[str]:
    """Steel panels, 8 wide, an ink joint on the right of each and a mist light on its left edge."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "W")
    for x in (7, 15):
        c.rect(x, 0, x, 15, "S")
    for x in (0, 8):
        c.rect(x, 2, x, 13, "R")
    return c.rows()


def hub_face() -> list[str]:
    """A notice wall: the header in the town's shade with a line of its accent under it, steel below with two paper cards a tile, each with a
    header of the accent and two lines of ink text."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 2, "H")
    c.rect(0, 3, 15, 3, "A")
    c.rect(2, 1, 5, 1, "4")                    # the title bar
    c.rect(10, 1, 12, 1, "4")
    c.rect(0, 4, 15, 14, "W")
    for x in (1, 9):
        c.rect(x, 6, x + 5, 6, "A")
        c.rect(x, 7, x + 5, 12, "4")
        c.rect(x + 1, 9, x + 4, 9, "S")
        c.rect(x + 1, 11, x + 3, 11, "S")
    c.rect(0, 15, 15, 15, "S")
    return c.rows()


def hub_floor(v: int) -> list[str]:
    """Dusk slabs with joints of the accent's shade, the outdoor paving's kin; ink specks, and a mist glint on some."""
    rng = _rng("H", v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "F")
    for i in range(16):
        if i % 4 < 2:
            c.px(15, i, "H")
            c.px(i, 15, "H")
    specks(c, rng, 4, "S", "F")
    if v % 2:
        specks(c, rng, 1, "R", "F")
    return c.rows()


# ---------------------------------------------------------------- Marknad: awning, shelf, planks
def m_fill() -> list[str]:
    """Vertical planks 8 wide: brown with an ink joint, a maroon grain stroke here and there."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, BROWN)
    for x in (7, 15):
        c.rect(x, 0, x, 15, INK)
    for x, y in ((3, 2), (3, 3), (11, 7), (11, 8), (4, 11), (12, 14)):
        c.px(x, y, MAROON)
    return c.rows()


def m_face() -> list[str]:
    """The awning of the front, orange and paper stripes 4 wide with a scalloped edge, over a plank wall with a shelf: a crate, a box with an
    orange tag and a sand parcel on the board."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, BROWN)
    for x in range(16):
        stripe = ORANGE if x % 8 < 4 else PAPER
        c.rect(x, 0, x, 5, stripe)
        if x % 4 in (1, 2):                    # the scallop's belly
            c.px(x, 6, stripe)
            c.px(x, 7, INK)
        else:
            c.px(x, 6, INK)
    for x in (7, 15):                          # plank joints
        c.rect(x, 8, x, 10, INK)
        c.rect(x, 13, x, 14, INK)
    c.rect(0, 11, 15, 11, SAND)                # the shelf board
    c.rect(0, 12, 15, 12, INK)
    c.rect(2, 8, 4, 10, SAND)                  # a crate
    c.rect(3, 9, 3, 9, INK)
    c.rect(9, 8, 12, 10, PAPER)                # a box with a tag
    c.px(11, 9, ORANGE)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


def m_floor(v: int) -> list[str]:
    """Planks 4 tall and 16 long, maroon seams, a joint staggered row by row; an ink knot on some and a sand glint on one."""
    rng = _rng("M", v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, BROWN)
    for row in range(4):
        c.rect(0, row * 4 + 3, 15, row * 4 + 3, MAROON)
        c.rect((row * 5 + 3 + v * 3) % 16, row * 4, (row * 5 + 3 + v * 3) % 16, row * 4 + 2, MAROON)
    if v == 3:
        specks(c, rng, 1, SAND, BROWN)
    specks(c, rng, v % 2, INK, BROWN)
    return c.rows()


# ---------------------------------------------------------------- Stationära: the PC workshop (the physical forum, 23 Oct)
# The first set in the look of docs/ART-BIBLE.md section 12.9: a quiet floor, walls seen from above as a slate top with a lit rim,
# the north wall's face as plaster over a wainscot, and the things of the room as furniture (`furniture.py`), not as icons.
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM = "g", "h", "i", "j", "k", "l"


def d_fill() -> list[str]:
    """The top of a wall seen from above: slate with dusk joints, courses 8 tall, the joints staggered."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SLATE)
    c.rect(0, 7, 15, 7, DUSK)
    c.rect(0, 15, 15, 15, DUSK)
    c.rect(0, 0, 0, 6, DUSK)
    c.rect(8, 8, 8, 14, DUSK)
    return c.rows()


def d_face() -> list[str]:
    """The north wall from inside: the slate top (2 rows and an ink line where it meets the face), cream plaster (rows 3 to 11, where the
    hangings go), a brown rail, an oak wainscot with brown panel joints, a brown skirting."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, SLATE)
    c.rect(0, 2, 15, 2, INK)
    c.rect(0, 3, 15, 11, CREAM)
    c.rect(0, 12, 15, 12, BROWN)
    c.rect(0, 13, 15, 14, OAK)
    c.rect(7, 13, 7, 14, BROWN)
    c.rect(15, 13, 15, 14, BROWN)
    c.rect(0, 15, 15, 15, BROWN)
    return c.rows()


def d_floor(v: int) -> list[str]:
    """Oak planks 4 rows tall with a brown seam, one end joint a board, staggered and different on each variant; no specks."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, OAK)
    for row in range(4):
        c.rect(0, row * 4 + 3, 15, row * 4 + 3, BROWN)
        x = (row * 7 + v * 5 + (3 if row % 2 else 11)) % 16
        c.rect(x, row * 4, x, row * 4 + 2, BROWN)
    return c.rows()


# ---------------------------------------------------------------- Grafikkort: heatsink over a red board
def g_fill() -> list[str]:
    """The board: maroon with an ink joint every 8 and an orange via on each panel."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, MAROON)
    for x in (7, 15):
        c.rect(x, 0, x, 15, INK)
    c.pts(ORANGE, (3, 4), (11, 12))
    return c.rows()


def g_face() -> list[str]:
    """Heatsink fins on top, steel and ink strokes under a mist edge, over the red board with an orange trace and two solder points."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 0, MIST)
    for x in range(16):
        c.rect(x, 1, x, 4, STEEL if x % 2 == 0 else INK)
    c.rect(0, 5, 15, 5, INK)
    c.rect(0, 6, 15, 14, MAROON)
    c.pts(ORANGE, (3, 7), (11, 7))
    c.rect(3, 8, 3, 10, ORANGE)
    c.rect(11, 8, 11, 10, ORANGE)
    c.rect(0, 11, 15, 11, ORANGE)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


def g_floor(v: int) -> list[str]:
    """Dusk plates 8 by 8 with ink seams and steel specks, and on one variant three orange vent lights."""
    rng = _rng("G", v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, DUSK)
    for i in range(16):
        c.px(7, i, INK)
        c.px(15, i, INK)
        c.px(i, 7, INK)
        c.px(i, 15, INK)
    specks(c, rng, 4, STEEL, DUSK)
    if v == 3:
        c.pts(ORANGE, (10, 10), (12, 10), (14, 10))
    return c.rows()


# ---------------------------------------------------------------- Kylning: pipes over a radiator
def k_fill() -> list[str]:
    """Radiator fins: steel and dusk strokes 2 wide, a sky bolt on each panel."""
    c = Canvas(16, 16)
    for x in range(16):
        c.rect(x, 0, x, 15, STEEL if x % 4 < 2 else DUSK)
    for x in (7, 15):
        c.rect(x, 0, x, 15, INK)
    c.pts(SKY, (3, 3), (11, 12))
    return c.rows()


def k_face() -> list[str]:
    """A pipe with clamps along the top, navy with a sky light under an ink edge, over a radiator of steel and dusk fins and a navy plinth."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 0, INK)
    c.rect(0, 1, 15, 1, SKY)
    c.rect(0, 2, 15, 3, NAVY)
    c.rect(0, 4, 15, 4, INK)
    for x in (3, 11):
        c.rect(x, 0, x + 1, 4, INK)
    for x in range(16):
        c.rect(x, 5, x, 14, STEEL if x % 4 < 2 else DUSK)
    c.rect(0, 15, 15, 15, NAVY)
    return c.rows()


def k_floor(v: int) -> list[str]:
    """Dark plates with ink grooves every 8 and a sky bolt in a corner of one or two of them, a different pair on each variant."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, DUSK)
    for i in range(16):
        c.px(7, i, INK)
        c.px(15, i, INK)
        c.px(i, 7, INK)
        c.px(i, 15, INK)
    for i, (x0, y0) in enumerate(((0, 0), (8, 0), (0, 8), (8, 8))):
        if (0b0110, 0b1001, 0b0011, 0b1100)[v] >> i & 1:
            c.px(x0 + 1, y0 + 1, SKY)
    return c.rows()


# ---------------------------------------------------------------- Övriga ämnen: a tent over cardboard
def o_fill() -> list[str]:
    """Cardboard: sand with a brown seam every 8 and a thin violet strip of packing tape across."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SAND)
    for x in (7, 15):
        c.rect(x, 0, x, 15, BROWN)
    c.rect(0, 7, 15, 7, VIOLET)
    return c.rows()


def o_face() -> list[str]:
    """The tent's violet roof with ink seams and a dotted fringe over cardboard, with two paper notes."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 2, VIOLET)
    for x in (0, 8):
        c.rect(x, 0, x, 2, INK)
    c.rect(0, 3, 15, 14, SAND)
    for x in range(16):
        if x % 4 in (1, 2):
            c.px(x, 3, VIOLET)
            c.px(x, 4, INK)
    for x in (7, 15):
        c.rect(x, 5, x, 14, BROWN)
    for x, w in ((2, 4), (9, 5)):
        c.rect(x, 7, x + w - 1, 11, PAPER)
        c.rect(x + 1, 9, x + w - 2, 9, INK)
    c.rect(0, 14, 15, 14, BROWN)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


def o_floor(v: int) -> list[str]:
    """Dusk with ink specks and violet litter, two-pixel scraps; a paper one on some."""
    rng = _rng("O", v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, DUSK)
    specks(c, rng, 6, INK, DUSK)
    for _ in range(2 + v % 2):
        x, y = rng.randrange(1, 14), rng.randrange(1, 15)
        if c.get(x, y) == DUSK and c.get(x + 1, y) == DUSK:
            c.px(x, y, VIOLET)
            c.px(x + 1, y, VIOLET)
    if v > 1:
        specks(c, rng, 1, PAPER, DUSK)
    return c.rows()


# ---------------------------------------------------------------- doors and stairs in the new look (23 Oct)
# A ramp of a stair material from light to dark: nosing, tread, riser, stringer, then the dark a flight goes into. Wood for Stationära,
# metal for Grafikkort and Kylning.
STAIR_RAMPS = {"wood": ("l", "k", BROWN, "j", DUSK, INK), "metal": ("i", "h", STEEL, "g", DUSK, INK)}


def stairs_up(material: str) -> list[str]:
    """`U`, a flight going up against the north wall (the wall tile above it carries `stairs_top`): two stringers with an ink edge,
    four steps, each a broad tread (2 rows), the lit nosing at its front edge and a thin riser in shade under it, the lowest riser on
    the tile's bottom row, standing on the floor. Broad treads and thin risers are what make it stairs seen from above, not a ladder."""
    nose, tread, riser, stringer, _, _ = STAIR_RAMPS[material]
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, INK)
    c.rect(1, 0, 2, 15, stringer)
    c.rect(13, 0, 14, 15, stringer)
    for k in range(4):
        y = 12 - 4 * k
        c.rect(3, y, 12, y + 1, tread)
        c.rect(3, y + 2, 12, y + 2, nose)
        c.rect(3, y + 3, 12, y + 3, riser)
    c.rect(1, 0, 1, 15, nose)                   # the lit edge of the left stringer
    return c.rows()


def stairs_top(material: str) -> list[str]:
    """The hanging on the wall above `U`: the flight goes on up through an opening in the face under a slate lintel, each step a tone
    darker than the one below it, so the stairs read as climbing out of the room."""
    nose, tread, riser, stringer, dark, ink = STAIR_RAMPS[material]
    ramp = [nose, tread, riser, stringer, dark, ink]
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, INK)
    c.rect(1, 3, 2, 15, stringer)
    c.rect(13, 3, 14, 15, stringer)
    for k in range(3):
        y = 12 - 4 * k
        c.rect(3, y, 12, y + 1, ramp[k + 1])
        c.rect(3, y + 2, 12, y + 2, ramp[k])
        c.rect(3, y + 3, 12, y + 3, ramp[k + 2])
    c.rect(0, 0, 15, 1, "g")                     # the lintel: the wall's top runs on over the opening
    c.rect(0, 2, 15, 2, DUSK)
    return c.rows()


def stairs_down(material: str) -> list[str]:
    """`V`, a stairwell going down against the north wall: two stringers, and treads that step down away from the player, each a tone
    darker, the deepest lost in ink."""
    ramp = STAIR_RAMPS[material]
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, INK)
    c.rect(1, 0, 2, 15, ramp[3])
    c.rect(13, 0, 14, 15, ramp[3])
    c.rect(1, 0, 1, 15, ramp[1])
    for k in range(4):
        y = 12 - 4 * k
        c.rect(3, y, 12, y, ramp[k])
        c.rect(3, y + 1, 12, y + 2, ramp[min(k + 1, 5)] if k < 3 else INK)
    return c.rows()


def door_south(fill: list[str], floor: list[str], mat: str) -> list[str]:
    """The way out in the bottom wall (`ov_door_link_s`): the floor runs through a gap in the wall, the wall's top on three columns each
    side with an ink jamb, and a doormat in the gap."""
    c = Canvas(16, 16, floor)
    top = fill[3][0]                             # the wall's own colour, without its joints, so the door keeps the cell's five colours
    c.rect(0, 0, 2, 15, top)
    c.rect(13, 0, 15, 15, top)
    c.rect(3, 0, 3, 15, INK)
    c.rect(12, 0, 12, 15, INK)
    c.rect(5, 3, 10, 13, mat)
    c.rect(6, 4, 9, 12, INK)
    c.rect(6, 4, 9, 12, mat)
    for y in range(5, 12, 2):
        c.rect(6, y, 9, y, BROWN)
    return c.rows()


def door_boss(frame: int) -> list[str]:
    """The boss link in the north wall (`ov_boss_link`, four frames): a heavy double door of dusk panels in an ink frame, the wall's slate
    top over it and a red lamp that is lit for two frames and dim for two."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, "g")
    c.rect(0, 2, 15, 2, DUSK)
    c.rect(0, 3, 15, 15, INK)
    c.rect(2, 5, 6, 15, DUSK)
    c.rect(9, 5, 13, 15, DUSK)
    c.rect(2, 5, 2, 15, "g")
    c.rect(9, 5, 9, 15, "g")
    c.pts("g", (5, 10), (10, 10))                # the handles
    c.rect(6, 3, 9, 3, RED if frame < 2 else MAROON)
    return c.rows()


# ---------------------------------------------------------------- the skin of each interior set
# area -> (fill, face, the lit lip, the ink, floor). The hub's drawings are in slot letters and serve both of its areas.
SKINS = {
    "hub": (hub_fill, hub_face, "A", "S", hub_floor),
    "M": (m_fill, m_face, ORANGE, INK, m_floor),
    "D": (d_fill, d_face, STEEL, INK, d_floor),
    "G": (g_fill, g_face, ORANGE, INK, g_floor),
    "K": (k_fill, k_face, SKY, INK, k_floor),
    "O": (o_fill, o_face, VIOLET, INK, o_floor),
}


# The sets drawn in the new look so far, with the colour of their doormat: their exit door and boss door are drawn from their skin.
NEW_LOOK = {"D": "m"}
# The stair material of each set that has a second floor.
STAIR_MATERIAL = {"D": "wood", "G": "metal", "K": "metal"}


def doors(key: str) -> dict[int, list[str]]:
    """Slot -> frame for the doors of a set in the new look (the exit door in 26 and 27, the boss door in 37 to 40), empty otherwise."""
    if key not in NEW_LOOK:
        return {}
    fill, face, lit, ink, floor = SKINS[key]
    out = {26: door_south(fill(), floor(0), NEW_LOOK[key]), 27: door_south(fill(), floor(0), NEW_LOOK[key])}
    for i in range(4):
        out[37 + i] = door_boss(i)
    return out


def skin(key: str) -> tuple[list[list[str]], list[list[str]]]:
    """The 16 wall frames and the 4 floors of one interior set (`hub`, `M`, `D`, `G`, `K`, `O`)."""
    fill, face, lit, ink, floor = SKINS[key]
    return walls(fill(), face(), lit, ink, face_lit=key not in NEW_LOOK), [floor(v) for v in range(VARIANTS)]
