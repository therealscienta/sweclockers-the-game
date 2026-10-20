"""title_logo, 160x48: the one baked text of the game (docs/ART-BIBLE.md sections 6 and 7).

Own blocky lettering, redrawn from a lettering sketch by Ideogram 3.0 (see docs/ASSETS.md): four-pixel strokes, a light
top-left bevel and a dark bottom-right bevel like a microchip, a maroon extrusion, and chip pins under every letter.
It is built from rectangles per letter so each stroke is exact, and it is never traced from the SweClockers wordmark.
Five colours, ink counted: ink, gold, paper (bevel light), orange (bevel shade and pins), maroon (extrusion).
"""
from forge_art.pix import Canvas, Asset

W, H = 160, 48
INK, GOLD, PAPER, ORANGE, MAROON = "0", "a", "4", "9", "7"

LH = 20       # letter height
GAP = 1       # px between letters
EXTRUDE = 1   # the maroon extrusion goes this far down and right
# letters as filled rectangles (x0, y0, x1, y1) inclusive, on a 12 (W: 16) by 20 cell, strokes four px
LETTERS: dict[str, tuple[int, list[tuple[int, int, int, int]]]] = {
    "S": (12, [(1, 0, 11, 3), (0, 1, 3, 9), (1, 8, 10, 11), (8, 10, 11, 18), (0, 16, 10, 19), (0, 16, 3, 18)]),
    "W": (16, [(0, 0, 3, 19), (6, 6, 9, 19), (12, 0, 15, 19), (0, 16, 15, 19)]),
    "E": (12, [(0, 0, 3, 19), (0, 0, 11, 3), (0, 8, 9, 11), (0, 16, 11, 19)]),
    "C": (12, [(1, 0, 11, 3), (0, 1, 3, 18), (1, 16, 11, 19), (9, 4, 11, 5), (9, 14, 11, 15)]),
    "L": (12, [(0, 0, 3, 19), (0, 16, 11, 19)]),
    "O": (12, [(1, 0, 10, 3), (0, 1, 3, 18), (8, 1, 11, 18), (1, 16, 10, 19)]),
    "K": (12, [(0, 0, 3, 19), (8, 0, 11, 3), (6, 4, 9, 7), (4, 8, 7, 11), (6, 12, 9, 15), (8, 16, 11, 19)]),
    "R": (12, [(0, 0, 3, 19), (1, 0, 10, 3), (8, 1, 11, 9), (0, 8, 10, 11), (6, 12, 9, 15), (8, 16, 11, 19)]),
}
WORD = "SWECLOCKERS"

# the tagline in a 6 by 7 face with two-pixel strokes (M is 8 wide)
TAG = {
    "T": (6, [(0, 0, 5, 1), (2, 0, 3, 6)]),
    "H": (6, [(0, 0, 1, 6), (4, 0, 5, 6), (0, 3, 5, 4)]),
    "E": (6, [(0, 0, 1, 6), (0, 0, 5, 1), (0, 3, 4, 4), (0, 5, 5, 6)]),
    "G": (6, [(1, 0, 5, 1), (0, 1, 1, 5), (1, 5, 5, 6), (4, 3, 5, 5), (3, 3, 5, 4)]),
    "A": (6, [(1, 0, 4, 1), (0, 1, 1, 6), (4, 1, 5, 6), (1, 3, 4, 4)]),
    "M": (8, [(0, 0, 1, 6), (6, 0, 7, 6), (2, 1, 3, 3), (4, 1, 5, 3)]),
}
TAGLINE = ["T", "H", "E", " ", "G", "A", "M", "E"]


def _mask(width: int, height: int, rects) -> list[list[bool]]:
    m = [[False] * width for _ in range(height)]
    for x0, y0, x1, y1 in rects:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                m[y][x] = True
    return m


def _stamp(c: Canvas, ox: int, oy: int, width: int, height: int, rects, bevel: int, extrude: int) -> None:
    """Draw one letter: extrusion first, then the body with its bevel; the outline is added for the whole logo later."""
    m = _mask(width, height, rects)

    def on(x: int, y: int) -> bool:
        return 0 <= x < width and 0 <= y < height and m[y][x]

    for y in range(height):
        for x in range(width):
            if not m[y][x]:
                continue
            for d in range(1, extrude + 1):
                for dx, dy in ((d, d), (d, d - 1), (d - 1, d)):
                    if not on(x + dx, y + dy) and c.get(ox + x + dx, oy + y + dy) == ".":
                        c.px(ox + x + dx, oy + y + dy, MAROON)
    for y in range(height):
        for x in range(width):
            if not m[y][x]:
                continue
            col = GOLD
            if bevel and (not on(x, y - 1) or not on(x - 1, y)):
                col = PAPER
            elif bevel and (not on(x, y + 1) or not on(x + 1, y)):
                col = ORANGE
            c.px(ox + x, oy + y, col)


def _outline(c: Canvas) -> None:
    """One ink pixel around every opaque pixel (four neighbours), as every sprite has."""
    ring = [(x, y) for y in range(c.h) for x in range(c.w)
            if c.get(x, y) == "." and any(c.get(x + dx, y + dy) != "." for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
    for x, y in ring:
        c.px(x, y, INK)


def title_logo() -> list[str]:
    c = Canvas(W, H)
    widths = [LETTERS[ch][0] for ch in WORD]
    total = sum(widths) + GAP * (len(WORD) - 1)
    x = (W - total - EXTRUDE) // 2
    top = 5
    pins: list[int] = []
    for ch, w in zip(WORD, widths):
        _stamp(c, x, top, w, LH, LETTERS[ch][1], 1, EXTRUDE)
        pins.append(x + w // 2 - 1)
        x += w + GAP
    py = top + LH + EXTRUDE + 2                         # chip pins: two-pixel pads under each letter
    for px in pins:
        c.rect(px, py, px + 1, py + 1, ORANGE)
        c.px(px, py, GOLD)
    tw = sum(TAG[ch][0] if ch in TAG else 6 for ch in TAGLINE) + 2 * (len(TAGLINE) - 1)
    x = (W - tw) // 2
    ty = py + 7
    left = x
    for ch in TAGLINE:
        if ch == " ":
            x += 6 + 2
            continue
        w, rects = TAG[ch]
        _stamp(c, x, ty, w, 7, rects, 0, 1)
        x += w + 2
    mid = ty + 3                                        # chip traces from the tagline out to the edges, ending in a pad
    for x0, x1 in ((6, left - 6), (x - 2 + 6, W - 7)):
        c.rect(x0, mid, x1, mid, ORANGE)
        c.rect(x0, mid + 1, x1, mid + 1, MAROON)
    for px in (4, W - 7):
        c.rect(px, mid - 1, px + 2, mid + 2, GOLD)
        c.px(px + 1, mid, ORANGE)
    _outline(c)
    return ["".join(r) for r in c.p]


ASSETS = [Asset("title_logo", {"logo": [title_logo()]})]
