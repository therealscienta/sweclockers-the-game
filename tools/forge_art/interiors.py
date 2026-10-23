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
forest; the others are drawn in palette digits. Each area's skin lives in its look module (`look_<area>.py`, collected by `looks.py`),
with its stairs material, doormat and furniture kit; this module holds what they share: the wall autotile, the stairs and the doors.
"""
from forge_art.looks import LOOKS
from forge_art.pix import Canvas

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




# ---------------------------------------------------------------- doors and stairs in the new look (23 Oct)
# A ramp of a stair material from light to dark: nosing, tread, riser, stringer, then the dark a flight goes into. Wood for Stationära,
# metal for Grafikkort and Kylning.
STAIR_RAMPS = {"wood": ("l", "k", BROWN, "j", DUSK, INK), "metal": ("i", "h", STEEL, "g", DUSK, INK)}
Ramp = tuple[str, str, str, str, str, str]


def ramp_of(material: str | Ramp) -> Ramp:
    """A stair material by name ("wood", "metal"), or a look module's own ramp of six palette letters in that order (a town's own steps)."""
    return STAIR_RAMPS[material] if isinstance(material, str) else material


def stairs_up(material: str | Ramp) -> list[str]:
    """`U`, a flight going up against the north wall (the wall tile above it carries `stairs_top`): two stringers with an ink edge,
    four steps, each a broad tread (2 rows), the lit nosing at its front edge and a thin riser in shade under it, the lowest riser on
    the tile's bottom row, standing on the floor. Broad treads and thin risers are what make it stairs seen from above, not a ladder."""
    nose, tread, riser, stringer, _, _ = ramp_of(material)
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


def stairs_top(material: str | Ramp) -> list[str]:
    """The hanging on the wall above `U`: the flight goes on up through an opening in the face under a slate lintel, each step a tone
    darker than the one below it, so the stairs read as climbing out of the room."""
    nose, tread, riser, stringer, dark, ink = ramp_of(material)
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


def stairs_down(material: str | Ramp) -> list[str]:
    """`V`, a stairwell going down against the north wall: two stringers, and treads that step down away from the player, each a tone
    darker, the deepest lost in ink."""
    ramp = ramp_of(material)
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


def door_south(fill: list[str], floor: list[str], mat: tuple[str, str]) -> list[str]:
    """The way out in the bottom wall (`ov_door_link_s`): the floor runs through a gap in the wall, the wall's top on three columns each
    side with an ink jamb, and a doormat in the gap, `mat` its field and its stripes (pick the stripes among the floor's colours, so the
    cell keeps five)."""
    mat, stripe = mat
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
        c.rect(6, y, 9, y, stripe)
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
def doors(key: str) -> dict[int, list[str]]:
    """Slot -> frame for the doors of a set in the new look (the exit door in 26 and 27, the boss door in 37 to 40), empty otherwise."""
    look = LOOKS[key]
    if not look.NEW_LOOK:
        return {}
    out = {26: door_south(look.fill(), look.floor(0), look.DOORMAT), 27: door_south(look.fill(), look.floor(0), look.DOORMAT)}
    for i in range(4):
        out[37 + i] = door_boss(i)
    return out


def skin(key: str) -> tuple[list[list[str]], list[list[str]]]:
    """The 16 wall frames and the 4 floors of one interior set (`hub`, `M`, `D`, `G`, `K`, `O`)."""
    look = LOOKS[key]
    return walls(look.fill(), look.face(), look.LIT, look.INK_LINE, face_lit=not look.NEW_LOOK), [look.floor(v) for v in range(VARIANTS)]
