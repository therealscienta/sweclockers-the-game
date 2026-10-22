"""The sign of each town of the world map (A5, docs/ART-BIBLE.md section 12.4, the mock-ups `3-exterior-marknad.png` and
`4-exteriors-three-towns.png`): a plate of 2x1 tiles that hangs on the town's north hedge, so a player who walks in can tell the town by
its look before the name banner is up. It has no words (all text is in `locale/`): a picture says what the town is, and one detail of it
moves, two frames at 2 fps (`Overworld` steps every animated sprite; a town's sign has two frames, 32x16 each).

  S  navy plate, a paper card and a sky "unread" dot that blinks      M  an awning over a string of pennants that sway
  F  a lime banner and a gold price tag that swings                  D  two drive bays and a lime LED that blinks
  G  two heatsink fans on a maroon board that turn                   K  a steel pipe with sky bubbles that run along it
  O  cardboard with a paper note and a question mark that bobs

Each sign is four cells in `ts_ov_map.png` from `SIGN_SLOTS`: frame 0's left and right half, then frame 1's. A cell holds five colours at most,
ink counted (`forge.py` checks it).
"""
from forge_art.pix import Canvas, sub

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
# The first slot of each town's four cells in `ts_ov_map.png` (rows 19 to 21 of the sheet, from slot 312).
SIGN_SLOTS = {"S": 312, "M": 316, "F": 320, "D": 324, "G": 328, "K": 332, "O": 336}
FRAMES = 2


def plate(fill: str, rim: str) -> Canvas:
    """The board: two hooks, an ink outline, the town's fill and a lit lip along the top."""
    c = Canvas(32, 16)
    c.rect(1, 2, 30, 14, INK)
    c.rect(2, 3, 29, 13, fill)
    c.rect(2, 3, 29, 3, rim)
    c.rect(6, 0, 6, 1, INK)
    c.rect(25, 0, 25, 1, INK)
    return c


def sign_s(frame: int) -> Canvas:
    c = plate(NAVY, SKY)
    c.rect(4, 5, 13, 12, PAPER)
    c.rect(4, 5, 13, 5, SKY)
    c.rect(6, 8, 11, 8, INK)
    c.rect(6, 10, 10, 10, INK)
    c.rect(17, 7, 19, 9, SKY if frame == 0 else NAVY)       # the dot that blinks
    c.rect(22, 7, 28, 7, PAPER)
    c.rect(22, 10, 27, 10, PAPER)
    return c


def sign_m(frame: int) -> Canvas:
    c = plate(BROWN, ORANGE)
    for x in range(2, 30):
        c.rect(x, 4, x, 6, ORANGE if (x // 4) % 2 else PAPER)
    c.rect(2, 7, 29, 7, INK)
    for i, x in enumerate((5, 11, 17, 23)):                  # pennants on a string, swaying a pixel
        dx = frame if i % 2 == 0 else 1 - frame
        colour = (ORANGE, GOLD, PAPER, ORANGE)[i]
        c.rect(x + dx, 8, x + dx + 3, 8, colour)
        c.rect(x + dx, 9, x + dx + 2, 9, colour)
        c.rect(x + dx + 1, 10, x + dx + 1, 10, colour)
    return c


def sign_f(frame: int) -> Canvas:
    c = plate(DUSK, LIME)
    c.rect(4, 5, 17, 8, LIME)
    c.rect(6, 6, 15, 6, FOREST)
    c.rect(6, 8, 12, 8, FOREST)
    x = 21 + frame                                           # the price tag swings
    c.rect(x, 5, x, 6, GOLD)                                 # its string
    c.rect(x - 2, 7, x + 3, 12, GOLD)
    c.rect(x, 8, x + 1, 8, INK)
    c.rect(x - 1, 10, x + 2, 10, INK)
    return c


def sign_d(frame: int) -> Canvas:
    c = plate(SAND, PAPER)
    c.rect(15, 5, 15, 12, BROWN)
    c.rect(4, 5, 13, 8, BROWN)
    c.rect(5, 6, 12, 7, INK)
    c.rect(4, 10, 13, 12, BROWN)
    c.rect(5, 11, 12, 11, INK)
    c.rect(18, 6, 27, 8, BROWN)
    c.rect(19, 7, 26, 7, INK)
    c.rect(24, 10, 26, 11, LIME if frame == 0 else BROWN)  # the LED that blinks
    return c


def fan(c: Canvas, cx: int, cy: int, frame: int) -> None:
    """A fan of the heatsink: an ink disc with two steel blades, a plus and then a cross, and an orange hub."""
    c.ellipse(cx, cy, 5.0, 5.0, INK)
    if frame == 0:
        c.rect(cx - 4, cy - 1, cx + 3, cy, STEEL)
        c.rect(cx - 1, cy - 4, cx, cy + 3, STEEL)
    else:
        c.line(cx - 3, cy - 3, cx + 2, cy + 2, STEEL)
        c.line(cx - 2, cy - 3, cx + 3, cy + 2, STEEL)
        c.line(cx + 2, cy - 3, cx - 3, cy + 2, STEEL)
        c.line(cx + 3, cy - 3, cx - 2, cy + 2, STEEL)
    c.rect(cx - 1, cy - 1, cx, cy, ORANGE)


def sign_g(frame: int) -> Canvas:
    c = plate(MAROON, ORANGE)
    fan(c, 10, 9, frame)
    fan(c, 22, 9, frame)
    return c


def sign_k(frame: int) -> Canvas:
    c = plate(NAVY, SKY)
    c.rect(3, 5, 4, 12, INK)                                 # the flanges
    c.rect(27, 5, 28, 12, INK)
    c.rect(5, 6, 26, 6, INK)
    c.rect(5, 7, 26, 9, STEEL)
    c.rect(5, 7, 26, 7, MIST)
    c.rect(5, 10, 26, 10, INK)
    for x in (6, 18) if frame == 0 else (10, 22):            # the bubbles that run along it
        c.rect(x, 8, x + 1, 9, SKY)
    return c


QUESTION = [
    ".000.",
    "0...0",
    "....0",
    "...0.",
    "..0..",
    ".....",
    "..0..",
]


def sign_o(frame: int) -> Canvas:
    c = plate(SAND, VIOLET)
    c.rect(15, 5, 15, 13, BROWN)
    c.rect(2, 12, 29, 12, VIOLET)                            # the packing tape
    y = 6 - frame                                            # the question mark bobs
    for j, row in enumerate(QUESTION):
        for i, ch in enumerate(row):
            if ch == "0":
                c.px(7 + i, y + j, VIOLET)
    c.rect(19, 5, 27, 10, PAPER)
    c.rect(21, 7, 25, 7, INK)
    c.rect(21, 9, 24, 9, INK)
    return c


SIGNS = {"S": sign_s, "M": sign_m, "F": sign_f, "D": sign_d, "G": sign_g, "K": sign_k, "O": sign_o}


def tiles() -> dict[int, list[str]]:
    """Slot -> cell for every town's sign: frame 0's two halves, then frame 1's."""
    out = {}
    for town, draw in SIGNS.items():
        for frame in range(FRAMES):
            rows = draw(frame).rows()
            for half in range(2):
                out[SIGN_SLOTS[town] + frame * 2 + half] = sub(rows, half * 16, 0, 16, 16)
    return out
