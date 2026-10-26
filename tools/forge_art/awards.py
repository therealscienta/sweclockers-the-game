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
..0044eedd4400..
.004dee4dddd400.
.04dde44ddddd40.
044dde444dddd440
04deee444deddd40
04deee444444dd40
04deee444eeddd40
04deee444444dd40
044dee444eddd440
.04ddd44444dd40.
.004dddddddd400.
..0044dddd4400..
...0044444400...
.....000000.....
""")

BRA_PRODUKT = grid("""
.....000000.....
...0044444400...
..004411114400..
.00411143111400.
.04111443111140.
0441114443111440
0411114443111140
0411334444441140
0411334441111140
0411334444441140
0441334441111440
.04111444441140.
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
.00488888888400.
.04888444448840.
0448334448888440
0488334444448840
0488334448888840
0488334444448840
0488884443888840
0448884443888440
.04888443888840.
.00488843888400.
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


# ----------------------------------------------------------------------- the 32x32 versions (Dennis's Leonardo picks)
# Dennis generated each badge in the Leonardo web app (Nano Banana 2.1, prompts in docs/ASSETS.md); the glyph of the pick was cleaned
# by tools/leonardo_clean.py's grid sampling and redrawn by hand into the grids below, on a plate built in code so the five rings are
# round and alike: an ink outline (radius 16), a 2 px paper rim, a plate of the badge's colour with a shaded crescent on its lower
# right. A glyph keeps the pick's own ink outline. Six colours each at most, ink counted.
def _plate(plate: str, light: str, shade: str, rim_shade: str = "3", rim: str = "4") -> Canvas:
    """The round plate: ink outline (radius 16), a paper rim 2 px wide shaded in a crescent on its lower right, and a plate of
    radius 13.4 with a lit crescent on its upper left and a shaded one on its lower right."""
    c = Canvas(32, 32)
    c.ellipse(16, 16, 16, 16, "0")
    c.ellipse(16, 16, 15, 15, rim, shade=lambda nx, ny: rim_shade if (nx + 0.07) ** 2 + (ny + 0.07) ** 2 > 0.97 else None)
    c.ellipse(16, 16, 13.4, 13.4, plate,
              shade=lambda nx, ny: shade if (nx + 0.1) ** 2 + (ny + 0.1) ** 2 > 1.0 else (light if (nx - 0.09) ** 2 + (ny - 0.09) ** 2 > 1.0 else None))
    return c


def _disc(plate: str, crescent: str) -> Canvas:
    """The round plate: ink outline, a flat paper rim and the plate with `crescent` on its lower right."""
    return _plate(plate, plate, crescent, rim_shade="4")


def _stamp(c: Canvas, x: int, y: int, glyph: list[str]) -> None:
    """Draw a glyph grid (`.` leaves the plate showing) with its top left corner at (x, y)."""
    for dy, row in enumerate(glyph):
        for dx, ch in enumerate(row):
            if ch != ".":
                c.px(x + dx, y + dy, ch)


# Thumbs-up, 17x18: the thumb with an ink outline, four finger bumps divided by notches on the right, a mist cuff on the left.
THUMB_UP = grid("""
........00.......
.......0440......
.......0440......
.......0440......
.......0440......
......04440......
.....044440.0000.
....0444444044440
00004444444044440
03304444444400000
03304444444044440
03304444444044440
03304444444400000
03304444444044440
03304444444044440
03304444444400000
0330444444404440.
0000000000000000.
""")

# The small thumbs-up of Utmärkt's pair, 14x14: the same hand as THUMB_UP with a shorter thumb and three fingers.
THUMB_SMALL = grid("""
......00......
.....0440.....
.....0440.....
.....0440.....
....04440.000.
...04444404440
00004444404440
03304444440000
03304444404440
03304444404440
03304444440000
0330444440440.
0330444440440.
0000000000000.
""")

# The star, 18x18: two pixels wide at the tip, the arms two rows of 18, two legs.
STAR = grid("""
........44........
........44........
.......4444.......
.......4444.......
.......4444.......
......444444......
444444444444444444
444444444444444444
.4444444444444444.
..44444444444444..
...444444444444...
....4444444444....
....4444444444....
....4444444444....
....4444444444....
...44444..44444...
...4444....4444...
...44........44...
""")


def _toppklass_big() -> list[str]:
    c = _disc("9", "7")
    _stamp(c, 7, 7, STAR)
    return c.rows()


def _utmarkt_big() -> list[str]:
    """Two thumbs-up: a sky-blue hand behind on the upper right, its wrist hidden, and a paper hand in front on the lower left."""
    c = _disc("d", "1")
    back = [("...0" + r[4:] if r[:4] in ("0000", "0330") else r).replace("4", "e") for r in THUMB_SMALL]
    _stamp(c, 13, 5, back)
    _stamp(c, 6, 10, THUMB_SMALL)
    return c.rows()


def _bra_produkt_big() -> list[str]:
    c = _disc("1", "0")
    _stamp(c, 8, 6, THUMB_UP)
    return c.rows()


def _ring(c: Canvas, cx: float, cy: float, r: float, col: str) -> None:
    """A 1 px ring of radius `r` on pixel centres."""
    for y in range(c.h):
        for x in range(c.w):
            if abs(_m.hypot(x + 0.5 - cx, y + 0.5 - cy) - r) <= 0.55:
                c.px(x, y, col)


def _missar_malet_big() -> list[str]:
    c = _disc("4", "3")
    for r in (11.4, 8.2, 5.0):                                    # three ink rings round an orange bullseye
        _ring(c, 15.5, 16.5, r, "0")
    c.ellipse(15.5, 16.5, 2.6, 2.6, "9")
    for x in range(16, 32):                                       # the arrow lands in the bullseye: a red shaft with a maroon edge
        c.px(x, 32 - x, "8")
        if x + 1 < 32:
            c.px(x + 1, 32 - x, "7")
    for a in (25, 27, 29):                                        # three feather strokes across it, the tail poking out of the plate
        for k in range(-2, 3):
            x, y = a + k, 32 - a + k
            if x < 32:
                c.px(x, y, "8")
                if x + 1 < 32:
                    c.px(x + 1, y, "7")
    return c.rows()


def _undvik_big() -> list[str]:
    c = _disc("8", "7")
    _stamp(c, 8, 6, THUMB_UP[::-1])                               # the thumbs-down is the thumbs-up turned over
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
