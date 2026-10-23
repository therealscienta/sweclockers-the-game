"""Grafikkort (`ts_ov_grafikkort.png`). Still the A5 skin: heatsink fins over a red board, dusk plates; only the stairs (metal) and the
top of the stairs are in the new look.

The contract every look module keeps (`looks.py` collects them; `interiors.py` and `tilesets.py` read them):

- `fill()`, `face()`, `floor(v)`: the skin, five colours a frame, ink counted (`interiors.py` has the rules of the wall autotile).
- `LIT`, `INK_LINE`: the colours of a wall frame's lit lip and its contour.
- `NEW_LOOK`: True once the set is drawn in the look of the physical forum (docs/ART-BIBLE.md section 12.9): its exit and boss doors
  are drawn from the skin, with `DOORMAT` the field and stripe colours of the mat in the exit, and a face's ends carry no lit lip.
- `STAIRS`: "wood" or "metal" in a set whose houses have a second floor, else None.
- `kit()`: the pieces of the kit rows, slot -> `Canvas` (slots 112 to 175, `furniture.kit` slices them; a piece's slot is its top left
  tile), and `KIT_WHAT`: slot -> the words `props.csv` and `tools/world_rooms.py` use for it. Keep a slot once a row points at it.
"""
import random

from forge_art import furniture as fu
from forge_art.pix import Canvas
from forge_art.town_ground import specks

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"

NEW_LOOK = False
DOORMAT = None
STAIRS = "metal"
LIT, INK_LINE = ORANGE, INK


def _rng(v: int) -> random.Random:
    return random.Random(f"floor:G:{v}")


def fill() -> list[str]:
    """The board: maroon with an ink joint every 8 and an orange via on each panel."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, MAROON)
    for x in (7, 15):
        c.rect(x, 0, x, 15, INK)
    c.pts(ORANGE, (3, 4), (11, 12))
    return c.rows()


def face() -> list[str]:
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


def floor(v: int) -> list[str]:
    """Dusk plates 8 by 8 with ink seams and steel specks, and on one variant three orange vent lights."""
    rng = _rng(v)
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



def kit() -> list[tuple[int, Canvas]]:
    return [(fu.STAIRS_TOP_SLOT, fu.stairs_top_piece(STAIRS))]


KIT_WHAT: dict[int, str] = {fu.STAIRS_TOP_SLOT: "top of the stairs"}
