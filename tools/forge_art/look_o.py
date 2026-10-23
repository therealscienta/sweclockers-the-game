"""Övriga ämnen (`ts_ov_ovriga.png`). Still the A5 skin: the tent's roof over cardboard, dusk with violet litter.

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

from forge_art.pix import Canvas
from forge_art.town_ground import specks

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"

NEW_LOOK = False
DOORMAT = None
STAIRS = None
LIT, INK_LINE = VIOLET, INK


def _rng(v: int) -> random.Random:
    return random.Random(f"floor:O:{v}")


def fill() -> list[str]:
    """Cardboard: sand with a brown seam every 8 and a thin violet strip of packing tape across."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SAND)
    for x in (7, 15):
        c.rect(x, 0, x, 15, BROWN)
    c.rect(0, 7, 15, 7, VIOLET)
    return c.rows()


def face() -> list[str]:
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


def floor(v: int) -> list[str]:
    """Dusk with ink specks and violet litter, two-pixel scraps; a paper one on some."""
    rng = _rng(v)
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



def kit() -> list[tuple[int, Canvas]]:
    return []


KIT_WHAT: dict[int, str] = {}
