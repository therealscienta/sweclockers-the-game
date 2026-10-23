"""The sign of each town of the world map (A5, docs/ART-BIBLE.md section 12.4, the mock-ups `3-exterior-marknad.png` and
`4-exteriors-three-towns.png`): a plate of 2x1 tiles that stands before the town's north wall, so a player who walks in can tell the town
by its look before the name banner is up. It has no words (all text is in `locale/`): a picture says what the town is, and one detail
of it moves, two frames at 2 fps (`Overworld` steps every animated sprite; a town's sign has two frames, 32x16 each).

  S  navy, a paper post and a sky "unread" dot that blinks           M  an awning over a string of pennants that sway
  F  forest, a lime banner and a gold price tag that swings          D  a beige tower's bays and a lime LED that blinks
  G  two heatsink fans on a maroon board that turn                   K  a steel pipe with sky bubbles that run along it
  O  a question mark that bobs and a note, in violet light

Since the sci-fi map (23 Oct) the picture sits on a plate on two posts (`plate`) in its town's family of look (`LOOKS`): a holo screen
in a frame of light on slim emitters (Startsidan, Stationära, Övriga ämnen), a steel panel with bolts on steel legs (Fyndtrådar,
Grafikkort, Kylning) or the market's board at night with a neon tube round it (Marknad). The picture fills rows 3 to 10 and columns 3 to
28. Each sign is four cells in `ts_ov_map.png` from `SIGN_SLOTS`: frame 0's left and right half, then frame 1's. A cell holds eight
colours at most, ink counted, as the map's other kit (`forge.py` checks it).
"""
from forge_art.pix import Canvas, sub

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
# The first slot of each town's four cells in `ts_ov_map.png` (rows 19 to 21 of the sheet, from slot 312).
SIGN_SLOTS = {"S": 312, "M": 316, "F": 320, "D": 324, "G": 328, "K": 332, "O": 336}
FRAMES = 2


SLATE, PEWTER, WALNUT, OAK, CREAM, PINE, PLUM, LILAC, TEAL, AQUA, AZURE, ICE = "g", "h", "j", "k", "l", "o", "u", "v", "q", "r", "s", "t"
# The plate of each family of look: its frame, the frame's lit top, the frame's shade on the right, and the posts and their lit side.
LOOKS = {
    "holo": None,                                            # a holo plate's frame is the town's own light (`plate`'s `rim`)
    "metal": (STEEL, PEWTER, SLATE, SLATE, PEWTER),
    "neon": (WALNUT, BROWN, INK, WALNUT, BROWN),
}


def plate(fill: str, rim: str, look: str = "metal") -> Canvas:
    """The plate on its two posts, standing before the wall: a frame round the town's fill (rows 3 to 10, columns 3 to 28, where the
    picture goes), the posts under it to the ground on row 15. A holo plate's frame is `rim`, a line of light with no lit top or shade,
    on slate emitters lit in `rim`; a metal one is steel with bolts in its corners; a neon one is the night's walnut board with a tube of
    `rim` round the picture. The ink contour is laid round the whole in `tiles`."""
    c = Canvas(32, 16)
    if look == "holo":
        frame, lit, shade, post, post_lit = rim, rim, rim, SLATE, rim
    else:
        frame, lit, shade, post, post_lit = LOOKS[look]
    for x in (5, 25):
        c.rect(x, 12, x + 1, 15, post)
        c.rect(x, 12, x, 15, post_lit)
    c.rect(1, 1, 30, 12, frame)
    c.rect(1, 1, 30, 1, lit)
    c.rect(30, 2, 30, 12, shade)
    c.rect(2, 2, 29, 11, rim if look == "neon" else INK)
    c.rect(3, 3, 28, 10, fill)
    if look == "metal":
        c.pts(SLATE, (2, 2), (29, 2), (2, 11), (29, 11))
    return c


def sign_s(frame: int) -> Canvas:
    """The forum index: a paper post with a sky header and two lines of ink, the sky "unread" dot that blinks, two lines of the list."""
    c = plate(NAVY, AQUA, "holo")
    c.rect(5, 4, 13, 9, PAPER)
    c.rect(5, 4, 13, 4, SKY)
    c.rect(7, 6, 11, 6, INK)
    c.rect(7, 8, 10, 8, INK)
    c.rect(16, 5, 18, 7, SKY if frame == 0 else DUSK)       # the dot that blinks
    c.rect(21, 5, 26, 5, PAPER)
    c.rect(21, 8, 25, 8, PAPER)
    return c


def sign_m(frame: int) -> Canvas:
    """The market: an orange and paper awning with a scalloped edge and a string of pennants under it that sway."""
    c = plate(BROWN, RED, "neon")
    for x in range(3, 29):
        col = ORANGE if (x - 3) // 4 % 2 == 0 else PAPER
        c.rect(x, 3, x, 4, col)
        c.px(x, 5, col if (x - 3) % 4 in (1, 2) else BROWN)
    c.rect(3, 6, 28, 6, INK)                                 # the string
    for i, x in enumerate((5, 11, 17, 23)):                  # pennants on it, swaying a pixel
        dx = frame if i % 2 == 0 else 1 - frame
        colour = (ORANGE, GOLD, PAPER, ORANGE)[i]
        c.rect(x + dx, 7, x + dx + 3, 7, colour)
        c.rect(x + dx, 8, x + dx + 2, 8, colour)
        c.rect(x + dx + 1, 9, x + dx + 1, 9, colour)
    return c


def sign_f(frame: int) -> Canvas:
    """The deals: a lime banner with two forest lines and a gold price tag on a string that swings."""
    c = plate(FOREST, LIME)
    c.rect(5, 4, 16, 9, LIME)
    c.rect(7, 6, 14, 6, FOREST)
    c.rect(7, 8, 12, 8, FOREST)
    x = 22 + frame                                           # the price tag swings
    c.rect(x, 3, x, 4, GOLD)                                 # its string
    c.rect(x - 2, 5, x + 3, 10, GOLD)
    c.rect(x, 6, x + 1, 6, INK)
    c.rect(x - 1, 8, x + 2, 8, INK)
    return c


def sign_d(frame: int) -> Canvas:
    """A beige tower on a navy holo screen, in sky light: two drive bays, a floppy drive and the power LED that blinks, and two lines of
    the post beside it."""
    c = plate(NAVY, AZURE, "holo")
    c.rect(5, 3, 11, 10, SKY)
    c.rect(6, 4, 10, 4, NAVY)
    c.rect(6, 6, 10, 6, NAVY)
    c.rect(7, 8, 9, 8, NAVY)
    c.px(10, 9, LIME if frame == 0 else NAVY)              # the LED that blinks
    c.rect(14, 4, 26, 4, ICE)
    c.rect(14, 7, 23, 7, SKY)
    c.rect(14, 9, 20, 9, SKY)
    return c


def fan(c: Canvas, cx: int, cy: int, frame: int) -> None:
    """A fan of the heatsink: an ink disc 8 across with two steel blades, a plus and then a cross, and an orange hub."""
    c.ellipse(cx, cy, 4.0, 4.0, INK)
    if frame == 0:
        c.rect(cx - 3, cy - 1, cx + 2, cy, STEEL)
        c.rect(cx - 1, cy - 3, cx, cy + 2, STEEL)
    else:
        c.line(cx - 3, cy - 3, cx + 2, cy + 2, STEEL)
        c.line(cx + 2, cy - 3, cx - 3, cy + 2, STEEL)
    c.rect(cx - 1, cy - 1, cx, cy, ORANGE)


def sign_g(frame: int) -> Canvas:
    """The GPUs: two heatsink fans on a maroon board, turning."""
    c = plate(MAROON, ORANGE)
    fan(c, 11, 7, frame)
    fan(c, 21, 7, frame)
    return c


def sign_k(frame: int) -> Canvas:
    """The cooling: a steel pipe between two flanges with sky bubbles that run along it."""
    c = plate(NAVY, SKY)
    c.rect(4, 4, 5, 9, INK)                                  # the flanges
    c.rect(26, 4, 27, 9, INK)
    c.rect(6, 5, 25, 5, INK)
    c.rect(6, 6, 25, 7, STEEL)
    c.rect(6, 6, 25, 6, MIST)
    c.rect(6, 8, 25, 8, INK)
    for x in (8, 18) if frame == 0 else (12, 22):            # the bubbles that run along it
        c.rect(x, 6, x + 1, 7, SKY)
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
    """The off-topic den on an ink holo screen in violet light: a lilac question mark that bobs and a plum note with lilac lines."""
    c = plate(INK, VIOLET, "holo")
    y = 4 - frame                                            # the question mark bobs
    for j, row in enumerate(QUESTION):
        for i, ch in enumerate(row):
            if ch == "0":
                c.px(7 + i, y + j, LILAC)
    c.rect(18, 4, 26, 9, PLUM)
    c.rect(20, 6, 24, 6, LILAC)
    c.rect(20, 8, 23, 8, LILAC)
    return c


SIGNS = {"S": sign_s, "M": sign_m, "F": sign_f, "D": sign_d, "G": sign_g, "K": sign_k, "O": sign_o}


def tiles() -> dict[int, list[str]]:
    """Slot -> cell for every town's sign: frame 0's two halves, then frame 1's."""
    out = {}
    for town, draw in SIGNS.items():
        for frame in range(FRAMES):
            c = draw(frame)
            c.outline(INK)
            rows = c.rows()
            for half in range(2):
                out[SIGN_SLOTS[town] + frame * 2 + half] = sub(rows, half * 16, 0, 16, 16)
    return out
