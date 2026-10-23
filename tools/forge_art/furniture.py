"""The furniture of the physical forum (23 Oct, docs/ART-BIBLE.md section 12.9): the things that stand in a thread, drawn at the
characters' scale in the same 3/4 view, so the forum reads as a place with desks, screens and shelves instead of icons on a floor.

A piece is a picture of whole tiles that stands on a block of `#` tiles of the room's grid (a desk on a 2x2 block, a workstation with
its chair on a 2x3); `props.csv` places it as a rectangle (`w`, `h`) whose top left slot is the piece's, and the engine reads the
tiles row by row (`RoomData._place_prop`). A hanging is one tile drawn over the face of a wall (a window, a pinboard, the top of a
flight of stairs); a rug is a rectangle of decor on floor tiles. All of them live in the rows under the skin of an interior set,
from slot 112 (`FIRST_KIT_SLOT`, `KIT_ROWS` rows), at the slots each set's table names, so a new piece never moves an old one.

Rules (the Art Bible's section 12.9): light from the top left; a 1 px ink outline round every piece; at most three tones a material
and one highlight; a piece stays inside its block (it never reaches into the tile north of it, so a person standing there is never
drawn under it), and its feet are on the block's last rows. The shadow is the engine's (the silhouette moved 1 px right and 2 px down
in the floor's shade), never drawn here. A kit cell holds eight colours at most, ink counted (`forge.py`, `KIT_BUDGET`).
"""
from forge_art.pix import Canvas, Frame, blank, sub

TILE = 16
FIRST_KIT_SLOT = 112
KIT_ROWS = 4                                   # slots 112 to 175: the sheet of an interior set is 256x176

INK = "0"


def place(c: Canvas, part: Canvas, x: int, foot: int) -> None:
    """Stands `part` on `c` with its last row on `foot` and its left edge on `x`."""
    c.stamp(part.rows(), x, foot - part.h + 1)


def kit(pieces: list[tuple[int, Canvas]]) -> list[Frame]:
    """The KIT_ROWS * 16 cells of a set's kit rows: each piece's tiles at its slot, read row by row as props.csv reads a rectangle."""
    out: list[Frame | None] = [None] * (KIT_ROWS * 16)
    for slot, c in pieces:
        assert c.w % TILE == 0 and c.h % TILE == 0, (slot, c.w, c.h)
        f = c.rows()
        for ty in range(c.h // TILE):
            for tx in range(c.w // TILE):
                i = slot - FIRST_KIT_SLOT + tx + 16 * ty
                assert 0 <= i < len(out) and slot % 16 + tx < 16, f"piece at {slot} does not fit the kit rows"
                assert out[i] is None, f"piece at {slot} overlaps slot {FIRST_KIT_SLOT + i}"
                out[i] = sub(f, tx * TILE, ty * TILE, TILE, TILE)
    return [f if f is not None else blank(TILE, TILE) for f in out]


# ------------------------------------------------------------------------------------------------- parts (not pieces on their own)
def desk(w: int = 30, top: str = "3", lit: str = "i", front: str = "2", shade: str = "g", leg: str = "g") -> Canvas:
    """A grey office desk in 3/4 view, `w` wide inside its outline: a mist top (7 rows) with a lit back edge and left edge, a steel
    front (6 rows) under a lit lip with a drawer, two slate legs (4 rows). Five colours, ink counted."""
    d = Canvas(w + 2, 20)
    d.rect(1, 1, w, 7, top)
    d.rect(1, 1, w, 1, lit)
    d.rect(1, 1, 1, 7, lit)
    d.rect(1, 8, w, 13, front)
    d.rect(1, 8, w, 8, lit)
    d.rect(1, 9, w, 9, shade)
    d.rect(w - 11, 10, w - 3, 12, shade)              # a drawer and its handle
    d.rect(w - 8, 11, w - 6, 11, top)
    d.rect(2, 14, 3, 18, leg)
    d.rect(w - 2, 14, w - 1, 18, leg)
    d.outline(INK)
    return d


def crt() -> Canvas:
    """A beige CRT monitor: a lit top, a cream front round a dark pine screen with a lime prompt (green phosphor), a sand side and foot,
    and a lime power light. Six colours, ink counted."""
    m = Canvas(18, 17)
    m.rect(1, 1, 16, 12, "l")
    m.rect(2, 1, 15, 1, "i")
    m.rect(14, 2, 16, 12, "6")
    m.rect(2, 3, 12, 11, "6")                           # the bezel's inner edge
    m.rect(3, 4, 12, 11, "o")                           # the screen
    m.rect(4, 6, 7, 6, "c")
    m.rect(4, 8, 9, 8, "c")
    m.px(4, 10, "c")                                    # the cursor
    m.rect(5, 13, 11, 14, "6")
    m.px(15, 11, "c")
    m.outline(INK)
    return m


def tower(h: int = 17) -> Canvas:
    """A beige desktop tower: a lit top, two drive bays with slots, a floppy slot, a power button and a lime LED."""
    t = Canvas(12, h)
    t.rect(1, 1, 10, h - 2, "l")
    t.rect(1, 1, 10, 1, "i")
    t.rect(8, 2, 10, h - 2, "6")
    for y in (3, 6):
        t.rect(2, y, 7, y + 1, "6")
        t.rect(3, y + 1, 6, y + 1, INK)
    t.rect(4, 9, 6, 9, INK)
    t.rect(3, h - 5, 4, h - 4, "6")
    t.px(6, h - 5, "c")
    t.outline(INK)
    return t


def keyboard() -> Canvas:
    k = Canvas(14, 5)
    k.rect(1, 1, 12, 3, "i")
    k.rect(1, 3, 12, 3, "3")
    for x in range(2, 12, 2):
        k.px(x, 2, "3")
    k.outline(INK)
    return k


def open_case() -> Canvas:
    """A PC case lying open on the bench: a steel shell, its open side showing a green board, a red graphics card, gold RAM and the
    CPU fan."""
    c = Canvas(20, 16)
    c.rect(1, 1, 18, 14, "2")
    c.rect(1, 1, 18, 1, "i")
    c.rect(3, 3, 16, 12, "b")
    c.rect(4, 3, 15, 3, "p")
    c.pts("p", (4, 9), (5, 9), (6, 9), (13, 4), (13, 5), (13, 6))
    c.ellipse(6.5, 5.5, 2.2, 2.2, INK)
    c.ellipse(6.5, 5.5, 1.2, 1.2, "i")
    c.rect(10, 4, 11, 6, "a")
    c.rect(4, 10, 14, 11, "8")
    c.outline(INK)
    return c


def chair_back() -> Canvas:
    """An office chair seen from behind, pulled in to the desk north of it: a padded back, the seat showing either side, a post and a
    five-star foot on wheels."""
    c = Canvas(14, 17)
    c.rect(3, 1, 10, 8, "g")
    c.rect(4, 2, 8, 2, "2")
    c.rect(3, 2, 3, 7, "2")
    c.rect(1, 8, 12, 10, "1")
    c.rect(1, 8, 12, 8, "g")
    c.rect(2, 8, 11, 8, "2")
    c.rect(6, 11, 7, 12, "2")
    c.rect(2, 13, 11, 13, "1")
    c.pts(INK, (2, 14), (6, 14), (11, 14))
    c.outline(INK)
    return c


def floor_fan() -> Canvas:
    """A box fan on the floor: a steel frame, a dark grille, three mist blades round a pewter hub."""
    f = Canvas(16, 18)
    f.rect(1, 1, 14, 14, "2")
    f.rect(11, 1, 14, 14, "g")
    f.ellipse(7.5, 7.5, 5.5, 5.5, "1")
    f.ellipse(7.5, 7.5, 4.6, 4.6, "g")
    f.pts("3", (7, 4), (8, 4), (7, 5), (4, 8), (5, 8), (10, 9), (11, 9), (10, 10))
    f.rect(7, 7, 8, 8, "h")
    f.rect(3, 15, 4, 16, "1")
    f.rect(11, 15, 12, 16, "1")
    f.outline(INK)
    return f


def waste_bin() -> Canvas:
    """A waste paper basket: a steel tub with a pewter rim and paper balls on top."""
    b = Canvas(12, 12)
    b.rect(1, 2, 10, 10, "2")
    b.rect(8, 2, 10, 10, "g")
    b.rect(1, 2, 10, 2, "i")
    b.rect(1, 3, 10, 3, "g")
    b.pts("4", (3, 1), (4, 1), (4, 0), (6, 1), (7, 1), (7, 0))
    b.outline(INK)
    return b


def potted_plant() -> Canvas:
    """A small plant in a terracotta pot: three greens and a rust pot."""
    p = Canvas(12, 16)
    p.ellipse(6, 5, 5, 4.6, "b")
    p.ellipse(5, 4, 3.4, 3.2, "p")
    p.ellipse(4, 3, 1.6, 1.4, "c")
    p.rect(3, 9, 8, 13, "m")
    p.rect(7, 10, 7, 13, INK)
    p.outline(INK)
    return p


def carton(w: int = 14, h: int = 11, print_: str | None = None) -> Canvas:
    """A cardboard box: a cream top with the tape, an oak front with a brown shade on the right; `print_` puts a small square of that
    colour on the front (the maker's mark, no letters)."""
    b = Canvas(w + 2, h + 2)
    b.rect(1, 1, w, 4, "l")
    b.rect(1, 5, w, h, "k")
    b.rect(w - 3, 5, w, h, "5")
    b.rect(w // 2 + 1, 1, w // 2 + 1, 4, "k")
    if print_:
        b.rect(3, 7, 5, 9, print_)
    b.outline(INK)
    return b


def metal_shelf(w: int = 30, h: int = 29) -> Canvas:
    """A free-standing metal shelving unit with three shelves of parts: a box, a spare board, a fan, a beige case lying down, a
    boxed graphics card and a carton."""
    s = Canvas(w + 2, h + 2)
    s.rect(1, 1, 1, h, "2")
    s.rect(2, 1, 2, h, "h")
    s.rect(w, 1, w, h, "g")
    s.rect(w - 1, 1, w - 1, h, "2")
    for y in (8, 18, h - 2):
        s.rect(1, y, w, y + 1, "h")
        s.rect(1, y + 1, w, y + 1, "2")
    s.rect(4, 3, 11, 7, "k")
    s.rect(4, 3, 11, 3, "l")
    s.rect(14, 4, 21, 7, "o")
    s.rect(15, 5, 20, 5, "p")
    s.ellipse(25.5, 14.5, 3.4, 3.4, INK)
    s.rect(25, 14, 26, 15, "h")
    s.rect(5, 12, 14, 17, "l")
    s.rect(12, 12, 14, 17, "k")
    s.rect(6, 14, 10, 14, "k")
    s.rect(18, 23, 27, 27, "8")
    s.rect(18, 23, 27, 23, "l")
    s.rect(5, 22, 12, 27, "k")
    s.rect(5, 22, 12, 22, "l")
    s.outline(INK)
    return s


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


# hangings: one tile each, drawn over the wall's face (rows 3 to 11 are the plaster; keep inside them)
def window() -> Canvas:
    """A window: an oak frame round two ice panes, a sky reflection at the top and a paper glint."""
    w = Canvas(16, 16)
    w.rect(1, 3, 14, 11, "5")
    w.rect(2, 4, 7, 10, "t")
    w.rect(9, 4, 13, 10, "t")
    w.rect(2, 4, 7, 5, "e")
    w.rect(9, 4, 13, 5, "e")
    w.pts("4", (3, 7), (4, 6), (10, 7), (11, 6))
    w.rect(0, 11, 15, 11, "k")                          # the sill
    return w


def pinboard(half: str) -> Canvas:
    """One half of a cork board of pinned notes (the forum's pinned threads), `l` or `r`: oak frame, sand cork, notes of four colours
    with a red pin each."""
    b = Canvas(16, 16)
    x0, x1 = (1, 15) if half == "l" else (0, 14)
    b.rect(x0, 3, x1, 11, "5")
    b.rect(x0 + (1 if half == "l" else 0), 4, x1 - (0 if half == "l" else 1), 10, "6")
    notes = [(3, 4, "a"), (8, 5, "c"), (4, 8, "4"), (11, 4, "e")] if half == "l" else [(1, 4, "4"), (6, 6, "a"), (10, 4, "v"), (2, 8, "c")]
    for x, y, col in notes:
        b.rect(x, y, x + 3, y + 2, col)
        b.px(x + 1, y, "8")
    return b


def clock() -> Canvas:
    c = Canvas(16, 16)
    c.ellipse(8, 7.5, 4.0, 4.0, INK)
    c.ellipse(8, 7.5, 3.0, 3.0, "4")
    c.pts(INK, (8, 5), (8, 6), (8, 7), (9, 7), (10, 7))
    c.px(8, 4, "8")
    return c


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


# floor decor: lies on `.` tiles, the player walks over it
def rug(w: int, h: int, edge: str = "j", field: str = "7", line: str = "m", fringe: str = "l") -> Canvas:
    """A rug of `w` x `h` tiles with a 2 px margin: a dark edge, a field, an inner border, a row of diamonds and a cream fringe at the
    two short ends (top and bottom)."""
    c = Canvas(w * TILE, h * TILE)
    x0, y0, x1, y1 = 1, 3, w * TILE - 2, h * TILE - 4
    c.rect(x0, y0, x1, y1, edge)
    c.rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, field)
    for x in (x0 + 3, x1 - 3):
        c.rect(x, y0 + 3, x, y1 - 3, line)
    for y in (y0 + 3, y1 - 3):
        c.rect(x0 + 3, y, x1 - 3, y, line)
    cy = (y0 + y1) // 2
    for x in range(x0 + 9, x1 - 6, 8):
        c.pts(line, (x, cy - 1), (x - 1, cy), (x + 1, cy), (x, cy + 1))
    for x in range(x0, x1 + 1, 2):
        c.px(x, y0 - 1, fringe)
        c.px(x, y1 + 1, fringe)
    return c


def papers() -> Canvas:
    """Two sheets of printout dropped on the floor, a few ink lines on each."""
    c = Canvas(16, 16)
    c.rect(2, 5, 9, 12, "4")
    c.rect(3, 7, 7, 7, "2")
    c.rect(3, 9, 8, 9, "2")
    c.rect(7, 3, 13, 9, "i")
    c.rect(8, 5, 12, 5, "2")
    c.rect(8, 7, 11, 7, "2")
    c.outline(INK)
    return c


# ------------------------------------------------------------------------------------------------- the kit rows of each set
# Slot -> piece. A piece's slot is its top left tile; props.csv names it with the piece's `w` and `h`. Keep a slot once it is used:
# props.csv rows point at it. The top of the stairs sits in 142 in every set that has stairs.
STAIRS_TOP_SLOT = 142


def _stairs_top(material: str) -> Canvas:
    from forge_art import interiors           # interiors imports nothing from here; the import is local to keep the modules apart
    c = Canvas(TILE, TILE)
    c.stamp(interiors.stairs_top(material), 0, 0)
    return c


def kits() -> dict[str, list[tuple[int, Canvas]]]:
    """The pieces of each interior set's kit rows, by skin key (`hub`, `M`, `D`, `G`, `K`, `O`)."""
    return {
        "D": [
            (112, d_workstation()), (114, d_workstation(plant=True)), (116, d_bench()), (118, d_shelf()), (120, d_desk()),
            (122, d_cartons()),
            (124, window()), (125, pinboard("l")), (126, pinboard("r")), (127, clock()), (140, poster_tower()), (141, floppy_shelf()),
            (STAIRS_TOP_SLOT, _stairs_top("wood")), (143, papers()),
            (148, rug(4, 2)),
        ],
        "G": [(STAIRS_TOP_SLOT, _stairs_top("metal"))],
        "K": [(STAIRS_TOP_SLOT, _stairs_top("metal"))],
    }
