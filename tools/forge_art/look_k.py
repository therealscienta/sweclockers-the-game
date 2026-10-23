"""Kylning och överklockning (`ts_ov_kylning.png`). Still the A5 skin: a pipe over a radiator, dark plates; only the stairs (metal) and
the top of the stairs are in the new look.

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
from forge_art.pix import Canvas

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"

NEW_LOOK = False
DOORMAT = None
STAIRS = "metal"
LIT, INK_LINE = SKY, INK


def fill() -> list[str]:
    """Radiator fins: steel and dusk strokes 2 wide, a sky bolt on each panel."""
    c = Canvas(16, 16)
    for x in range(16):
        c.rect(x, 0, x, 15, STEEL if x % 4 < 2 else DUSK)
    for x in (7, 15):
        c.rect(x, 0, x, 15, INK)
    c.pts(SKY, (3, 3), (11, 12))
    return c.rows()


def face() -> list[str]:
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


def floor(v: int) -> list[str]:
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



def kit() -> list[tuple[int, Canvas]]:
    return [(fu.STAIRS_TOP_SLOT, fu.stairs_top_piece(STAIRS))]


KIT_WHAT: dict[int, str] = {fu.STAIRS_TOP_SLOT: "top of the stairs"}
