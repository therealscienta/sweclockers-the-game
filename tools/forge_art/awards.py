"""Award badges and the Likes thumbs-up (docs/ART-BIBLE.md section 4). Round plate, ink
outline, paper rim, plate colour, one glyph, no text. The grids are the Art Bible's own,
copied byte for byte (the check at the bottom of the file re-reads the page and compares).
The Likes coin spin is derived from the Likes grid: see `spin_frames`.
"""
import re
from pathlib import Path

from forge_art.pix import Asset, grid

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


ASSETS = [
    Asset("toppklass", {"icon": [TOPPKLASS]}),
    Asset("utmarkt", {"icon": [UTMARKT]}),
    Asset("bra_produkt", {"icon": [BRA_PRODUKT]}),
    Asset("missar_malet", {"icon": [MISSAR_MALET]}),
    Asset("undvik", {"icon": [UNDVIK]}),
    Asset("likes_coin", {"icon": [LIKES], "spin": spin_frames()}),
]

for _a, _name in zip(ASSETS, ("Toppklass", "Utmärkt", "Bra_produkt", "Missar_målet", "Undvik", "Likes")):
    assert _a.anims["icon"][0] == _bible(_name), f"{_a.id} differs from docs/ART-BIBLE.md"
