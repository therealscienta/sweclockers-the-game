"""Stationära datorer (`ts_ov_stationara.png`): the PC workshop in the data city (23 Oct, docs/ART-BIBLE.md section 12.9). The town
outside is built of beige PC towers on a motherboard and every house is a forum post (`map_looks.towers_top`, `town_ground.stationara`,
`fronts.BEIGE`); inside, the walls are the same towers seen from above, the floor is a quieter board of the same family, the north wall
is the inside of the post (its slate roof, its ochre title bar, its cloud card and an azure light strip at its foot), and the things of
the room are beige computers on slate consoles under holo screens, drawn as furniture, not as icons.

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
from forge_art import map_looks
from forge_art.furniture import INK, place, rug
from forge_art.pix import Canvas

DUSK, STEEL, PAPER, BROWN, SAND, RED, GOLD, FOREST, LIME, NAVY, SKY = "1", "2", "4", "5", "6", "8", "a", "b", "c", "d", "e"
SLATE, PEWTER, CLOUD, CREAM, OCHRE, PINE, LEAF, AZURE, ICE = "g", "h", "i", "l", "n", "o", "p", "s", "t"

NEW_LOOK = True
DOORMAT = (AZURE, PINE)
STAIRS = (CREAM, SAND, BROWN, SLATE, DUSK, INK)      # beige steps, like the tops of the towers
LIT, INK_LINE = CREAM, INK


# ------------------------------------------------------------------------------------------------- the skin
def fill() -> list[str]:
    """The top of a wall seen from above: the data city's beige towers standing row behind row (`map_looks.towers_top`), so the walls
    round a thread are the walls of the town."""
    return map_looks.towers_top()


def face() -> list[str]:
    """The north wall from inside, the inside of the post the house is (`fronts.BEIGE`): its slate roof (2 rows) and an ink line where it
    meets the face, the ochre title bar with a line of cloud print, the cloud card (rows 6 to 11, where the hangings go), the azure
    light strip and a slate foot."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 1, SLATE)
    c.rect(0, 2, 15, 2, INK)
    c.rect(0, 3, 15, 5, OCHRE)
    c.rect(2, 4, 8, 4, CLOUD)
    c.rect(10, 4, 13, 4, CLOUD)
    c.rect(0, 6, 15, 11, CLOUD)
    c.rect(0, 12, 15, 12, AZURE)
    c.rect(0, 13, 15, 14, SLATE)
    c.rect(0, 15, 15, 15, INK)
    return c.rows()


def floor(v: int) -> list[str]:
    """A motherboard, quieter than the town's yard (`town_ground.stationara`): forest with pine traces that run on from tile to tile (one
    bus along, one across, and one that turns off at a slant), and on three of the four variants one thing more, a via, an ochre pad
    with a gold lit corner or a branch to a via; no specks."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, FOREST)
    c.rect(0, 4, 15, 4, PINE)
    c.rect(11, 0, 11, 15, PINE)
    c.rect(12, 12, 15, 12, PINE)
    c.rect(0, 12, 3, 12, PINE)
    c.line(3, 12, 6, 15, PINE)
    c.rect(6, 0, 6, 1, PINE)
    if v == 1:
        c.rect(2, 7, 4, 9, PINE)
        c.px(3, 8, INK)
    elif v == 2:
        c.rect(7, 7, 9, 9, OCHRE)
        c.px(8, 8, INK)
        c.px(7, 7, GOLD)
    elif v == 3:
        c.line(11, 7, 14, 10, PINE)
        c.rect(13, 9, 15, 11, PINE)
        c.px(14, 10, INK)
    return c.rows()


# ------------------------------------------------------------------------------------------------- the parts of the data city
def console(w: int = 30) -> Canvas:
    """A console desk in 3/4 view, `w` wide inside its outline: a pewter top (7 rows) lit cloud on its back and left edges, a slate front
    (6 rows) with an azure light strip, two slate legs."""
    d = Canvas(w + 2, 20)
    d.rect(1, 1, w, 7, PEWTER)
    d.rect(1, 1, w, 1, CLOUD)
    d.rect(1, 1, 1, 7, CLOUD)
    d.rect(1, 8, w, 13, SLATE)
    d.rect(1, 8, w, 8, PEWTER)
    d.rect(3, 11, w - 2, 11, AZURE)
    d.rect(2, 14, 3, 18, SLATE)
    d.rect(w - 2, 14, w - 1, 18, SLATE)
    d.outline(INK)
    return d


def crt() -> Canvas:
    """A beige CRT whose screen is the town's holo light: a cream case with a sand side, bezel and foot, a navy screen with two lines of
    sky print and a sky cursor, a sky power light."""
    m = Canvas(18, 17)
    m.rect(1, 1, 16, 12, CREAM)
    m.rect(14, 2, 16, 12, SAND)
    m.rect(2, 3, 12, 11, SAND)
    m.rect(3, 4, 12, 11, NAVY)
    m.rect(4, 6, 7, 6, SKY)
    m.rect(4, 8, 9, 8, SKY)
    m.px(4, 10, SKY)
    m.rect(5, 13, 11, 14, SAND)
    m.px(15, 11, SKY)
    m.outline(INK)
    return m


def tower(h: int = 17) -> Canvas:
    """A beige tower, the town's wall in small: a cream case with a sand side, two drive bays with their slots, a floppy slot, a power
    button and a sky light."""
    t = Canvas(12, h)
    t.rect(1, 1, 10, h - 2, CREAM)
    t.rect(8, 2, 10, h - 2, SAND)
    for y in (3, 6):
        t.rect(2, y, 7, y + 1, SAND)
        t.rect(3, y + 1, 6, y + 1, INK)
    t.rect(4, 9, 6, 9, INK)
    t.rect(3, h - 5, 4, h - 4, SAND)
    t.px(6, h - 5, SKY)
    t.outline(INK)
    return t


def keyboard() -> Canvas:
    k = Canvas(14, 5)
    k.rect(1, 1, 12, 3, CREAM)
    k.rect(1, 3, 12, 3, SAND)
    for x in range(2, 12, 2):
        k.px(x, 2, SAND)
    k.outline(INK)
    return k


def pod_chair() -> Canvas:
    """A pod chair seen from behind, pulled in to the console north of it: a rounded dusk shell lit slate on its left with an azure
    seam, the seat showing either side, a post and a foot on wheels."""
    c = Canvas(14, 17)
    c.rect(3, 1, 10, 8, DUSK)
    c.rect(4, 0, 9, 0, DUSK)
    c.rect(3, 2, 3, 7, SLATE)
    c.rect(4, 1, 8, 1, SLATE)
    c.rect(6, 3, 7, 7, AZURE)
    c.rect(1, 8, 12, 10, SLATE)
    c.rect(1, 8, 12, 8, PEWTER)
    c.rect(6, 11, 7, 12, SLATE)
    c.rect(2, 13, 11, 13, DUSK)
    c.pts(INK, (2, 14), (6, 14), (11, 14))
    c.outline(INK)
    return c


def cooler() -> Canvas:
    """A floor cooler: a slate frame lit pewter, a dusk grille, four pewter blades round a sky hub that glows."""
    f = Canvas(16, 18)
    f.rect(1, 1, 14, 14, SLATE)
    f.rect(1, 1, 14, 1, PEWTER)
    f.rect(1, 1, 1, 14, PEWTER)
    f.ellipse(7.5, 7.5, 5.5, 5.5, INK)
    f.ellipse(7.5, 7.5, 4.6, 4.6, DUSK)
    f.pts(PEWTER, (7, 4), (8, 4), (7, 5), (4, 7), (4, 8), (5, 8), (10, 7), (11, 7), (10, 8), (8, 10), (8, 11), (7, 11))
    f.rect(7, 7, 8, 8, SKY)
    f.rect(3, 15, 4, 16, SLATE)
    f.rect(11, 15, 12, 16, SLATE)
    f.outline(INK)
    return f


def bin_() -> Canvas:
    """A slate waste bin with a pewter rim and paper balls on top."""
    b = Canvas(12, 12)
    b.rect(1, 2, 10, 10, SLATE)
    b.rect(1, 2, 10, 2, PEWTER)
    b.rect(1, 3, 10, 3, DUSK)
    b.rect(2, 4, 2, 9, PEWTER)
    b.pts(PAPER, (3, 1), (4, 1), (4, 0), (6, 1), (7, 1), (7, 0))
    b.outline(INK)
    return b


def plant() -> Canvas:
    """A small plant in a beige pot: three greens and a cream pot with a sand shade."""
    p = Canvas(12, 16)
    p.ellipse(6, 5, 5, 4.6, FOREST)
    p.ellipse(5, 4, 3.4, 3.2, LEAF)
    p.ellipse(4, 3, 1.6, 1.4, LIME)
    p.rect(3, 9, 8, 13, CREAM)
    p.rect(7, 10, 8, 13, SAND)
    p.outline(INK)
    return p


def open_case() -> Canvas:
    """A beige case lying open on the bench: a cream shell with a sand rim, its open side showing a forest board with leaf traces, a
    red graphics card, gold RAM and the CPU fan."""
    c = Canvas(20, 16)
    c.rect(1, 1, 18, 14, SAND)
    c.rect(1, 1, 18, 1, CREAM)
    c.rect(1, 1, 1, 14, CREAM)
    c.rect(3, 3, 16, 12, FOREST)
    c.rect(4, 3, 15, 3, LEAF)
    c.pts(LEAF, (4, 9), (5, 9), (6, 9), (13, 4), (13, 5), (13, 6))
    c.ellipse(6.5, 5.5, 2.2, 2.2, INK)
    c.ellipse(6.5, 5.5, 1.2, 1.2, CREAM)
    c.rect(10, 4, 11, 6, GOLD)
    c.rect(4, 10, 14, 11, RED)
    c.outline(INK)
    return c


def carton(w: int = 14, h: int = 11, print_: str | None = None) -> Canvas:
    """A beige computer box: a cream top with the tape, a sand front with a brown shade on the right; `print_` puts a small square of that
    colour on the front (the maker's mark, no letters)."""
    b = Canvas(w + 2, h + 2)
    b.rect(1, 1, w, 4, CREAM)
    b.rect(1, 5, w, h, SAND)
    b.rect(w - 3, 5, w, h, BROWN)
    b.rect(w // 2 + 1, 1, w // 2 + 1, 4, SAND)
    if print_:
        b.rect(3, 7, 5, 9, print_)
    b.outline(INK)
    return b


def rack(w: int = 30, h: int = 29) -> Canvas:
    """A slate parts rack with three pewter shelves lit cloud: beige drives, a boxed board, a cooler, a beige case lying down, a red
    boxed graphics card and a carton, and a sky status light on the frame."""
    s = Canvas(w + 2, h + 2)
    s.rect(1, 1, 2, h, SLATE)
    s.rect(1, 1, 1, h, PEWTER)
    s.rect(w - 1, 1, w, h, SLATE)
    for y in (8, 18, h - 2):
        s.rect(1, y, w, y + 1, PEWTER)
        s.rect(1, y, w, y, CLOUD)
    s.rect(4, 3, 11, 7, CREAM)
    s.rect(4, 5, 11, 5, SAND)
    s.rect(14, 4, 21, 7, NAVY)
    s.rect(15, 5, 20, 5, SKY)
    s.ellipse(25.5, 14.5, 3.4, 3.4, INK)
    s.rect(25, 14, 26, 15, PEWTER)
    s.rect(5, 12, 14, 17, CREAM)
    s.rect(12, 12, 14, 17, SAND)
    s.rect(6, 14, 10, 14, SAND)
    s.rect(18, 23, 27, 27, RED)
    s.rect(18, 23, 27, 23, CREAM)
    s.rect(5, 22, 12, 27, SAND)
    s.rect(5, 22, 12, 22, CREAM)
    s.px(w, 3, SKY)
    s.outline(INK)
    return s


# ------------------------------------------------------------------------------------------------- Stationära: the PC workshop
def d_workstation(plant_: bool = False) -> Canvas:
    """2x3: a console with a beige CRT, a keyboard and the tower (or a plant), its pod chair pulled in, and a floor cooler (or a bin)
    beside the chair. The 2x3 blocks of D1."""
    c = Canvas(32, 48)
    place(c, console(30), 0, 31)
    if plant_:
        place(c, plant(), 1, 17)
        place(c, crt(), 14, 17)
        place(c, keyboard(), 16, 20)
        place(c, bin_(), 2, 46)
        place(c, pod_chair(), 15, 47)
    else:
        place(c, crt(), 1, 17)
        place(c, tower(17), 19, 17)
        place(c, keyboard(), 3, 20)
        place(c, pod_chair(), 2, 47)
        place(c, cooler(), 16, 47)
    return c


def d_bench() -> Canvas:
    """2x2: the repair bench, a beige case open on it and a small carton beside it."""
    c = Canvas(32, 32)
    place(c, console(30), 0, 31)
    place(c, open_case(), 1, 18)
    place(c, carton(8, 6), 21, 19)
    return c


def d_shelf() -> Canvas:
    """2x2: a rack of spare parts."""
    c = Canvas(32, 32)
    place(c, rack(30, 29), 0, 31)
    return c


def d_desk() -> Canvas:
    """2x2: a console with a CRT and a tower, no chair (the 2x2 blocks that have no room for one)."""
    c = Canvas(32, 32)
    place(c, console(30), 0, 31)
    place(c, crt(), 1, 17)
    place(c, tower(17), 19, 17)
    place(c, keyboard(), 3, 20)
    return c


def d_cartons() -> Canvas:
    """2x2: a stack of beige computer boxes, a big one at the back, two in front, each with its maker's coloured mark."""
    c = Canvas(32, 32)
    place(c, carton(26, 13, NAVY), 2, 18)
    place(c, carton(14, 11, RED), 0, 31)
    place(c, carton(12, 9, LIME), 17, 31)
    return c


# Hangings: one tile each on the card of the north wall (rows 3 to 12; the title bar runs on behind them)
def holo_screen() -> Canvas:
    """A wall screen in the door sign's family (`tilesets_map.sign_door`): an azure frame round a navy screen, a thread's title as an ice
    line and two lines of sky print under it."""
    w = Canvas(16, 16)
    w.rect(1, 3, 14, 12, AZURE)
    w.rect(2, 4, 13, 11, NAVY)
    w.rect(3, 5, 10, 5, ICE)
    w.rect(3, 7, 12, 7, SKY)
    w.rect(3, 9, 8, 9, SKY)
    w.outline(INK)
    return w


def pinned(half: str) -> Canvas:
    """One half of the board of pinned threads, `l` or `r`: a slate panel lit pewter, small post cards on it (a cloud card with an
    ochre title bar and a red pin)."""
    b = Canvas(16, 16)
    x0, x1 = (1, 15) if half == "l" else (0, 14)
    b.rect(x0, 3, x1, 12, SLATE)
    b.rect(x0, 3, x1, 3, PEWTER)
    cards = [(3, 5), (9, 7)] if half == "l" else [(1, 7), (7, 5)]
    for x, y in cards:
        b.rect(x, y, x + 4, y + 4, CLOUD)
        b.rect(x, y, x + 4, y, OCHRE)
        b.rect(x + 1, y + 2, x + 3, y + 2, PEWTER)
        b.px(x + 2, y, RED)
    b.outline(INK)
    return b


DIGITS = {"9": ["###", "#.#", "###", "..#", "###"], "4": ["#.#", "#.#", "###", "..#", "..#"], "1": [".#", "##", ".#", ".#", ".#"]}


def clock() -> Canvas:
    """A digital clock: a slate case lit pewter round an ink display that shows 9:41 in sky."""
    c = Canvas(16, 16)
    c.rect(0, 4, 15, 11, SLATE)
    c.rect(0, 4, 15, 4, PEWTER)
    c.rect(1, 5, 14, 10, INK)
    x = 2
    for ch in "9:41":
        if ch == ":":
            c.pts(SKY, (x, 6), (x, 8))
            x += 2
            continue
        for dy, row in enumerate(DIGITS[ch]):
            for dx, p in enumerate(row):
                if p == "#":
                    c.px(x + dx, 5 + dy, SKY)
        x += len(DIGITS[ch][0]) + 1
    c.outline(INK)
    return c


def post_frame() -> Canvas:
    """A framed forum post, the house's front in small (`fronts.post_card`): an ochre title bar, a cloud card with a navy avatar and
    steel lines of text, a slate footer with a gold like."""
    p = Canvas(16, 16)
    p.rect(1, 3, 14, 12, CLOUD)
    p.rect(1, 3, 14, 4, OCHRE)
    p.rect(2, 6, 5, 9, NAVY)
    p.rect(3, 7, 4, 9, SKY)
    p.rect(7, 6, 13, 6, STEEL)
    p.rect(7, 8, 12, 8, STEEL)
    p.rect(1, 11, 14, 12, SLATE)
    p.px(12, 11, GOLD)
    p.outline(INK)
    return p


def floppy_shelf() -> Canvas:
    """A wall shelf of slate lit pewter with three boxes of floppies standing on it, navy, red and gold, each with a paper label."""
    s = Canvas(16, 16)
    s.rect(1, 10, 14, 11, SLATE)
    s.rect(1, 10, 14, 10, PEWTER)
    for x, col in ((2, NAVY), (6, RED), (10, GOLD)):
        s.rect(x, 5, x + 3, 9, col)
        s.rect(x, 5, x + 3, 5, PAPER)
    s.outline(INK)
    return s


def stairs_top() -> Canvas:
    """The hanging above the stairs (`interiors.stairs_top`) in the beige steps, its lintel the face's own slate roof and ink line."""
    c = fu.stairs_top_piece(STAIRS)
    c.rect(0, 2, 15, 2, INK)
    return c


# ------------------------------------------------------------------------------------------------- the kit rows
def kit() -> list[tuple[int, Canvas]]:
    return [
        (112, d_workstation()), (114, d_workstation(plant_=True)), (116, d_bench()), (118, d_shelf()), (120, d_desk()),
        (122, d_cartons()),
        (124, holo_screen()), (125, pinned("l")), (126, pinned("r")), (127, clock()), (140, post_frame()), (141, floppy_shelf()),
        (fu.STAIRS_TOP_SLOT, stairs_top()), (143, fu.papers()),
        (148, rug(4, 2)),
    ]


KIT_WHAT: dict[int, str] = {
    112: "workstation (CRT and tower)", 114: "workstation (plant and CRT)", 116: "repair bench (open case)", 118: "parts rack",
    120: "console (CRT and tower)", 122: "computer boxes", 124: "holo screen", 125: "pinned threads (left)", 126: "pinned threads (right)",
    127: "clock", 140: "framed post", 141: "floppy shelf", 142: "top of the stairs", 143: "printouts", 148: "rug",
}
