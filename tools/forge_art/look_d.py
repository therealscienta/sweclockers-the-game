"""Stationära datorer (`ts_ov_stationara.png`): the PC workshop, the first set in the look of the physical forum (23 Oct,
docs/ART-BIBLE.md section 12.9). A quiet oak floor, walls seen from above as a slate top with a lit rim, the north wall's face as cream
plaster over an oak wainscot, and the things of the room as furniture, not as icons.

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
from forge_art.furniture import (INK, carton, chair_back, clock, crt, desk, floor_fan, keyboard, metal_shelf, open_case, papers, pinboard,
                                 place, potted_plant, rug, tower, waste_bin, window)
from forge_art.pix import Canvas

DUSK, STEEL, BROWN = "1", "2", "5"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM = "g", "h", "i", "j", "k", "l"

NEW_LOOK = True
DOORMAT = ("m", BROWN)
STAIRS = "wood"
LIT, INK_LINE = STEEL, INK


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above: slate with dusk joints, courses 8 tall, the joints staggered."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SLATE)
    c.rect(0, 7, 15, 7, DUSK)
    c.rect(0, 15, 15, 15, DUSK)
    c.rect(0, 0, 0, 6, DUSK)
    c.rect(8, 8, 8, 14, DUSK)
    return c.rows()


def face() -> list[str]:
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


def floor(v: int) -> list[str]:
    """Oak planks 4 rows tall with a brown seam, one end joint a board, staggered and different on each variant; no specks."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, OAK)
    for row in range(4):
        c.rect(0, row * 4 + 3, 15, row * 4 + 3, BROWN)
        x = (row * 7 + v * 5 + (3 if row % 2 else 11)) % 16
        c.rect(x, row * 4, x, row * 4 + 2, BROWN)
    return c.rows()



# ------------------------------------------------------------------------------------------------- Stationära: the PC workshop
def d_workstation(plant: bool = False) -> Canvas:
    """2x3: a desk with a beige CRT, a keyboard and the tower (or a plant), its chair pulled in, and a box fan (or a bin) beside the
    chair. The 2x3 blocks of D1."""
    c = Canvas(32, 48)
    place(c, desk(30), 0, 31)
    if plant:
        place(c, potted_plant(), 1, 17)
        place(c, crt(), 14, 17)
        place(c, keyboard(), 16, 20)
        place(c, waste_bin(), 2, 46)
        place(c, chair_back(), 15, 47)
    else:
        place(c, crt(), 1, 17)
        place(c, tower(17), 19, 17)
        place(c, keyboard(), 3, 20)
        place(c, chair_back(), 2, 47)
        place(c, floor_fan(), 16, 47)
    return c


def d_bench() -> Canvas:
    """2x2: the repair bench, a PC case open on it and a small carton beside it."""
    c = Canvas(32, 32)
    place(c, desk(30), 0, 31)
    place(c, open_case(), 1, 18)
    place(c, carton(8, 6), 21, 19)
    return c


def d_shelf() -> Canvas:
    """2x2: a shelf of spare parts."""
    c = Canvas(32, 32)
    place(c, metal_shelf(30, 29), 0, 31)
    return c


def d_desk() -> Canvas:
    """2x2: a desk with a CRT and a tower, no chair (the 2x2 blocks that have no room for one)."""
    c = Canvas(32, 32)
    place(c, desk(30), 0, 31)
    place(c, crt(), 1, 17)
    place(c, tower(17), 19, 17)
    place(c, keyboard(), 3, 20)
    return c


def d_cartons() -> Canvas:
    """2x2: a stack of computer boxes, a big one at the back, two in front, each with its maker's coloured mark."""
    c = Canvas(32, 32)
    place(c, carton(26, 13, "d"), 2, 18)
    place(c, carton(14, 11, "8"), 0, 31)
    place(c, carton(12, 9, "c"), 17, 31)
    return c


# Stationära's own hangings (the shared ones, a window, a pinboard and a clock, are in `furniture.py`)
def poster_tower() -> Canvas:
    """A framed poster of a beige tower on azure, no words."""
    p = Canvas(16, 16)
    p.rect(3, 3, 12, 11, "1")
    p.rect(4, 4, 11, 10, "s")
    p.rect(6, 5, 9, 10, "l")
    p.rect(8, 5, 9, 10, "6")
    p.px(7, 8, "c")
    p.rect(6, 6, 7, 6, "k")
    return p


def floppy_shelf() -> Canvas:
    """A wall shelf with three boxes of floppies standing on it, navy, red and gold."""
    s = Canvas(16, 16)
    s.rect(1, 10, 14, 11, "k")
    s.rect(1, 11, 14, 11, "5")
    for x, col in ((2, "d"), (6, "8"), (10, "a")):
        s.rect(x, 5, x + 3, 9, col)
        s.rect(x, 5, x + 3, 5, "4")
    s.outline(INK)
    return s


# ------------------------------------------------------------------------------------------------- the kit rows
def kit() -> list[tuple[int, Canvas]]:
    return [
        (112, d_workstation()), (114, d_workstation(plant=True)), (116, d_bench()), (118, d_shelf()), (120, d_desk()),
        (122, d_cartons()),
        (124, window()), (125, pinboard("l")), (126, pinboard("r")), (127, clock()), (140, poster_tower()), (141, floppy_shelf()),
        (fu.STAIRS_TOP_SLOT, fu.stairs_top_piece(STAIRS)), (143, papers()),
        (148, rug(4, 2)),
    ]


KIT_WHAT: dict[int, str] = {
    112: "workstation (CRT and tower)", 114: "workstation (plant and CRT)", 116: "repair bench (open case)", 118: "parts shelf",
    120: "desk (CRT and tower)", 122: "computer boxes", 124: "window", 125: "pinboard (left)", 126: "pinboard (right)", 127: "clock",
    140: "poster (tower)", 141: "floppy shelf", 142: "top of the stairs", 143: "printouts", 148: "rug",
}
