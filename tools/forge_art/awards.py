"""Award badges (docs/ART-BIBLE.md section 4). Round plate, ink outline, paper rim,
plate colour, one glyph, no text. The grids are the Art Bible's own, copied byte for byte
(the check at the bottom of the file re-reads the page and compares). Missar målet and
Undvik follow in a later run.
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
]

for _a, _name in zip(ASSETS, ("Toppklass", "Utmärkt", "Bra_produkt")):
    assert _a.anims["icon"][0] == _bible(_name), f"{_a.id} differs from docs/ART-BIBLE.md"
