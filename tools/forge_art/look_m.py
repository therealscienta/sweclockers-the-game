"""Marknad (`ts_ov_marknad.png`). Still the A5 skin: the front's awning over a plank shelf, brown planks.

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
import random

from forge_art.pix import Canvas
from forge_art.town_ground import specks

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"

NEW_LOOK = False
DOORMAT = None
STAIRS = None
LIT, INK_LINE = ORANGE, INK


def _rng(v: int) -> random.Random:
    return random.Random(f"floor:M:{v}")


def fill() -> list[str]:
    """Vertical planks 8 wide: brown with an ink joint, a maroon grain stroke here and there."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, BROWN)
    for x in (7, 15):
        c.rect(x, 0, x, 15, INK)
    for x, y in ((3, 2), (3, 3), (11, 7), (11, 8), (4, 11), (12, 14)):
        c.px(x, y, MAROON)
    return c.rows()


def face() -> list[str]:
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


def floor(v: int) -> list[str]:
    """Planks 4 tall and 16 long, maroon seams, a joint staggered row by row; an ink knot on some and a sand glint on one."""
    rng = _rng(v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, BROWN)
    for row in range(4):
        c.rect(0, row * 4 + 3, 15, row * 4 + 3, MAROON)
        c.rect((row * 5 + 3 + v * 3) % 16, row * 4, (row * 5 + 3 + v * 3) % 16, row * 4 + 2, MAROON)
    if v == 3:
        specks(c, rng, 1, SAND, BROWN)
    specks(c, rng, v % 2, INK, BROWN)
    return c.rows()



def kit() -> list[tuple[int, Canvas]]:
    return []


KIT_WHAT: dict[int, str] = {}
