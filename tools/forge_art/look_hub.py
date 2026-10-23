"""Startsidan and Fyndtrådar (the hub set, `ts_ov_hub_S.png` and `ts_ov_hub_F.png`): one drawing in slot letters (F dusk, S ink, W steel,
R mist, A and H the accent and its shade), baked twice, sky and navy for Startsidan against lime and forest for Fyndtrådar. Still the
A5 skin: a notice wall over steel panels and dusk slabs.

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
LIT, INK_LINE = "A", "S"     # the hub's contour is its slot letter S, so a frame does not count the same ink twice


def _rng(v: int) -> random.Random:
    return random.Random(f"floor:H:{v}")


def fill() -> list[str]:
    """Steel panels, 8 wide, an ink joint on the right of each and a mist light on its left edge."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "W")
    for x in (7, 15):
        c.rect(x, 0, x, 15, "S")
    for x in (0, 8):
        c.rect(x, 2, x, 13, "R")
    return c.rows()


def face() -> list[str]:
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


def floor(v: int) -> list[str]:
    """Dusk slabs with joints of the accent's shade, the outdoor paving's kin; ink specks, and a mist glint on some."""
    rng = _rng(v)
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



def kit() -> list[tuple[int, Canvas]]:
    return []


KIT_WHAT: dict[int, str] = {}
