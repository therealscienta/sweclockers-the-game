"""Award badges and the Likes thumbs-up (docs/ART-BIBLE.md section 4). Round plate, ink
outline, paper rim, plate colour, one glyph, no text. The grids are the Art Bible's own,
copied byte for byte (the check at the bottom of the file re-reads the page and compares).
The Likes coin spin is derived from the Likes grid: see `spin_frames`.
"""
import math as _m
import re
from pathlib import Path

from forge_art.pix import Asset, Canvas, grid

TOPPKLASS = grid("""
.....000000.....
...0044444400...
..004499994400..
.00499999999400.
.04999944999940.
0449999449999440
0499444444449940
0499944444499940
0499994444999940
0499994444999940
0449944994499440
.04994999949940.
.00499999999400.
..004499994400..
...0044444400...
.....000000.....
""")

UTMARKT = grid("""
.....000000.....
...0044444400...
..0044dddd4400..
.004eeeddddd400.
.04deeedddddd40.
044deeed444dd440
04ddeeed444ddd40
04ddeddd444ddd40
04ddedee44444d40
04ddddee4444dd40
044dddee44444440
.04dddeed44dd40.
.004dddddddd400.
..0044dddd4400..
...0044444400...
.....000000.....
""")

BRA_PRODUKT = grid("""
.....000000.....
...0044444400...
..004411114400..
.00411444111400.
.04111444111140.
0441114441111440
0411114441111140
0413344444441140
0413344444411140
0413344444441140
0443344444411440
.04331444441140.
.00411111111400.
..004411114400..
...0044444400...
.....000000.....
""")

MISSAR_MALET = grid("""
.....000000...88
...0044444400.88
..004444444408..
.00440000004800.
.04400444408440.
0440044004800440
0440440448440440
0440404994040440
0440404994040440
0440440440440440
0440044004400440
.04400444400440.
.00440000004400.
..004444444400..
...0044444400...
.....000000.....
""")

UNDVIK = grid("""
.....000000.....
...0044444400...
..004488884400..
.00338444448400.
.04334444448840.
0443344444448440
0483344444488840
0483344444448840
0488884448888840
0488884448888840
0448884448888440
.04888444888840.
.00488888888400.
..004488884400..
...0044444400...
.....000000.....
""")

LIKES = grid("""
................
................
......000.......
.....04aa0......
.....04aa0......
.....0aaa0......
...000aaa000....
..099aaaaaaa0...
..099aaaaaa0....
..099aaaaaaa0...
..099aaaaaa0....
..0990aaaaa0....
...00.00000.....
................
................
................
""")


def squash(frame: list[str], cols: list[int]) -> list[str]:
    """Keep only the listed columns of the 11 px wide thumbs-up (columns 2 to 12), packed together and
    centred on column 7 like the original. This is the 'turning' coin: a narrower picture, same height."""
    out = []
    n = len(cols)
    x0 = 7 - n // 2
    for row in frame:
        picked = "".join(row[2 + c] for c in cols)
        out.append("." * x0 + picked + "." * (16 - x0 - n))
    return out


# Edge view: the coin seen from the side is a thin gold slab, orange where the cuff is.
EDGE = grid("""
................
................
.......0........
......0a0.......
......0a0.......
......0a0.......
......0a0.......
......0a0.......
......090.......
......090.......
......090.......
......090.......
.......0........
................
................
................
""")


def spin_frames() -> list[list[str]]:
    """Full, three-quarter, edge, three-quarter mirrored (Art Bible section 4)."""
    three_q = squash(LIKES, [0, 1, 3, 4, 5, 6, 7, 9, 10])
    return [LIKES, three_q, EDGE, _mirror_in_place(three_q)]


def _mirror_in_place(frame: list[str]) -> list[str]:
    """Flip the picture inside its own bounding box so the coin stays centred."""
    cols = [x for x in range(16) if any(r[x] != "." for r in frame)]
    x0, x1 = cols[0], cols[-1]
    return [r[:x0] + r[x0:x1 + 1][::-1] + r[x1 + 1:] for r in frame]


def _bible(name: str) -> list[str]:
    """The grid for `name` as printed in the Art Bible (two badges per row)."""
    lines = (Path(__file__).resolve().parents[2] / "docs" / "ART-BIBLE.md").read_text(encoding="utf-8").splitlines()
    start = next(n for n, ln in enumerate(lines) if ln.startswith("## 4. Awards"))
    rows, names = [], None
    for ln in lines[start:]:
        if ln.startswith("## 5."):
            break
        parts = ln.split()
        if not parts or ln.startswith("```"):
            names = None
        elif names is None:
            names = parts
        elif name in names and len(parts) == len(names):
            rows.append(parts[names.index(name)])
    return rows


# ----------------------------------------------------------------------- the 32x32 versions (P2, run 13)
# Redrawn from the 16 px badges at twice the detail: an ink outline, a 2 px paper rim shaded on its lower right, a plate lit on its
# upper left rim and shaded on its lower right, and the same glyph. Six colours each, ink counted.
def _plate(plate: str, light: str, shade: str, rim_shade: str = "3", rim: str = "4") -> Canvas:
    """The round plate: ink outline (radius 16), a paper rim 2 px wide shaded in a crescent on its lower right, and a plate of
    radius 13.4 with a lit crescent on its upper left and a shaded one on its lower right."""
    c = Canvas(32, 32)
    c.ellipse(16, 16, 16, 16, "0")
    c.ellipse(16, 16, 15, 15, rim, shade=lambda nx, ny: rim_shade if (nx + 0.07) ** 2 + (ny + 0.07) ** 2 > 0.97 else None)
    c.ellipse(16, 16, 13.4, 13.4, plate,
              shade=lambda nx, ny: shade if (nx + 0.1) ** 2 + (ny + 0.1) ** 2 > 1.0 else (light if (nx - 0.09) ** 2 + (ny - 0.09) ** 2 > 1.0 else None))
    return c


# The thumb glyph is drawn pointing up in a 22x22 box: the thumb standing up, four fingers folded to the right, a cuff on the left.
_THUMB_POLY = [(8, 5.5), (8, 2.5), (9.5, 0.6), (12.5, 0.6), (13.8, 2.2), (13.8, 7.2), (19.2, 7.2), (21.4, 9.4), (21.4, 19.6),
               (19.4, 21.6), (7.2, 21.6), (6.2, 20.6), (6.2, 9.4), (8, 7.5)]


def _thumb(c: Canvas, x: int, y: int, light: str, shade: str, cuff: str, cuff_light: str, down: bool = False, scale: float = 1.0) -> None:
    """Stamp the thumbs-up (or, `down`, its vertical flip) with its top left corner at (x, y), `scale` times its 22 px: `light`
    fill, `shade` on the edges that face away from the light and on the lines between the fingers, a cuff in `cuff` with a
    `cuff_light` top. Only pixels on the plate (radius 13.4 round the middle) are drawn, so the glyph never runs onto the rim."""
    n = round(22 * scale)
    g = Canvas(n, n)
    flip = (lambda v: n - v) if down else (lambda v: v)
    g.poly([(px * scale, flip(py * scale)) for px, py in _THUMB_POLY], light)
    for ly in (11, 14, 17):                                       # the lines between the fingers
        yy = round(ly * scale)
        yy = n - 1 - yy if down else yy
        g.rect(round(14 * scale), yy, round(20 * scale), yy, shade)
    cx1, cy0, cy1 = max(round(4 * scale), 1), round(9 * scale), round(20 * scale)
    if down:
        cy0, cy1 = n - 1 - cy1, n - 1 - cy0
    g.rect(0, cy0, cx1, cy1, cuff)
    g.rect(0, cy1 if down else cy0, cx1, cy1 if down else cy0, cuff_light)
    rows = g.rows()
    for yy in range(n):                                           # shade: a lit pixel whose right or lower neighbour is empty
        for xx in range(n):
            if rows[yy][xx] == light and ((xx + 1 < n and rows[yy][xx + 1] == ".") or (yy + 1 < n and rows[yy + 1][xx] == ".")):
                g.px(xx, yy, shade)
    for yy, row in enumerate(g.rows()):
        for xx, ch in enumerate(row):
            if ch != "." and _m.hypot(x + xx + 0.5 - 16, y + yy + 0.5 - 16) <= 13.4:
                c.px(x + xx, y + yy, ch)


def _toppklass_big() -> list[str]:
    c = _plate("9", "a", "7")
    cx, cy, ro, ri = 16.0, 16.8, 10.6, 4.6
    pts = []
    for k in range(10):
        a = _m.radians(-90 + k * 36)
        r = ro if k % 2 == 0 else ri
        pts.append((cx + r * _m.cos(a), cy + r * _m.sin(a)))
    c.poly(pts, "4")
    for k in range(5):                                            # the shaded facet of every ray: its right side, in gold
        a0 = _m.radians(-90 + k * 72)
        tip = (cx + ro * _m.cos(a0), cy + ro * _m.sin(a0))
        right = pts[(2 * k + 1) % 10]
        c.poly([tip, right, (cx, cy)], "a")
    return c.rows()


def _utmarkt_big() -> list[str]:
    c = _plate("d", "e", "1")
    back = Canvas(32, 32)                                         # the thumb behind: sky, up and left
    _thumb(back, 5, 4, "e", "d", "e", "e", scale=0.82)
    front = Canvas(32, 32)
    _thumb(front, 9, 8, "4", "3", "3", "4", scale=0.82)
    halo = Canvas(32, 32, front.rows())
    halo.outline("d", diagonal=True)                              # the plate-coloured halo round the front thumb
    for y, row in enumerate(back.rows()):
        for x, ch in enumerate(row):
            if ch != ".":
                c.px(x, y, ch)
    for y, row in enumerate(halo.rows()):
        for x, ch in enumerate(row):
            if ch != ".":
                c.px(x, y, ch)
    return c.rows()


def _bra_produkt_big() -> list[str]:
    c = _plate("1", "2", "0")
    _thumb(c, 6, 6, "4", "3", "3", "4", scale=0.9)
    return c.rows()


def _ring(c: Canvas, cx: float, cy: float, r: float, col: str) -> None:
    """A 1 px ring of radius `r` on pixel centres."""
    for y in range(c.h):
        for x in range(c.w):
            if abs(_m.hypot(x + 0.5 - cx, y + 0.5 - cy) - r) <= 0.55:
                c.px(x, y, col)


def _missar_malet_big() -> list[str]:
    c = _plate("4", "4", "3")
    _ring(c, 15, 17, 10.2, "0")
    _ring(c, 15, 17, 6.6, "0")
    c.ellipse(15, 17, 3.2, 3.2, "9")
    c.px(14, 16, "4")
    arrow = Canvas(32, 32)                                        # the arrow lands up and right of the bullseye, its tail out of the plate
    arrow.line(28, 4, 19, 13, "8")
    arrow.line(27, 4, 18, 13, "8")
    arrow.line(29, 4, 20, 13, "7")
    arrow.poly([(31.5, 0.5), (24, 0.5), (27, 4.5), (28.5, 7.5), (31.5, 7.5)], "8")
    arrow.line(31, 2, 28, 5, "7")
    arrow.line(28, 0, 25, 3, "7")
    for y, row in enumerate(arrow.rows()):
        for x, ch in enumerate(row):
            if ch != ".":
                c.px(x, y, ch)
    return c.rows()


def _undvik_big() -> list[str]:
    c = _plate("8", "9", "7")
    _thumb(c, 6, 6, "4", "3", "3", "4", down=True, scale=0.9)
    return c.rows()


ASSETS = [
    Asset("toppklass", {"icon": [TOPPKLASS]}),
    Asset("utmarkt", {"icon": [UTMARKT]}),
    Asset("bra_produkt", {"icon": [BRA_PRODUKT]}),
    Asset("missar_malet", {"icon": [MISSAR_MALET]}),
    Asset("undvik", {"icon": [UNDVIK]}),
    Asset("likes_coin", {"icon": [LIKES], "spin": spin_frames()}),
    Asset("toppklass_big", {"icon": [_toppklass_big()]}),
    Asset("utmarkt_big", {"icon": [_utmarkt_big()]}),
    Asset("bra_produkt_big", {"icon": [_bra_produkt_big()]}),
    Asset("missar_malet_big", {"icon": [_missar_malet_big()]}),
    Asset("undvik_big", {"icon": [_undvik_big()]}),
]

for _a, _name in zip(ASSETS[:6], ("Toppklass", "Utmärkt", "Bra_produkt", "Missar_målet", "Undvik", "Likes")):
    assert _a.anims["icon"][0] == _bible(_name), f"{_a.id} differs from docs/ART-BIBLE.md"
