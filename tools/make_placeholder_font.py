#!/usr/bin/env python3
"""Writes assets/ui/font_main.png, the S1 placeholder bitmap font.

Layout follows docs/ART-BIBLE.md section 6: 128x64 sheet, 16x8 cells of 8x8, 112 glyphs in the
order of GLYPHS below, pure white on transparent. P-06's real font_main.png replaces this file
at the same path; nothing else changes. Pillow only.

Glyph shapes: the generic 5x7 dot-matrix pattern (one byte per column, bit 0 = top row) for
ASCII; accented capitals, arrows and punctuation are drawn here. Placeholder, never shipped.
"""
import sys
from pathlib import Path
from PIL import Image

# ASCII 32..126, five column bytes each (bit 0 = row 0).
COLS = """
00 00 00 00 00|00 00 5F 00 00|00 07 00 07 00|14 7F 14 7F 14|24 2A 7F 2A 12|23 13 08 64 62
36 49 55 22 50|00 05 03 00 00|00 1C 22 41 00|00 41 22 1C 00|14 08 3E 08 14|08 08 3E 08 08
00 50 30 00 00|08 08 08 08 08|00 60 60 00 00|20 10 08 04 02|3E 51 49 45 3E|00 42 7F 40 00
42 61 51 49 46|21 41 45 4B 31|18 14 12 7F 10|27 45 45 45 39|3C 4A 49 49 30|01 71 09 05 03
36 49 49 49 36|06 49 49 29 1E|00 36 36 00 00|00 56 36 00 00|08 14 22 41 00|14 14 14 14 14
00 41 22 14 08|02 01 51 09 06|32 49 79 41 3E|7E 11 11 11 7E|7F 49 49 49 36|3E 41 41 41 22
7F 41 41 22 1C|7F 49 49 49 41|7F 09 09 09 01|3E 41 49 49 7A|7F 08 08 08 7F|00 41 7F 41 00
20 40 41 3F 01|7F 08 14 22 41|7F 40 40 40 40|7F 02 0C 02 7F|7F 04 08 10 7F|3E 41 41 41 3E
7F 09 09 09 06|3E 41 51 21 5E|7F 09 19 29 46|46 49 49 49 31|01 01 7F 01 01|3F 40 40 40 3F
1F 20 40 20 1F|3F 40 38 40 3F|63 14 08 14 63|07 08 70 08 07|61 51 49 45 43|00 7F 41 41 00
02 04 08 10 20|00 41 41 7F 00|04 02 01 02 04|40 40 40 40 40|00 01 02 04 00|20 54 54 54 78
7F 48 44 44 38|38 44 44 44 20|38 44 44 48 7F|38 54 54 54 18|08 7E 09 01 02|08 14 54 54 3C
7F 08 04 04 78|00 44 7D 40 00|20 40 44 3D 00|7F 10 28 44 00|00 41 7F 40 00|7C 04 18 04 78
7C 08 04 04 78|38 44 44 44 38|7C 14 14 14 08|08 14 14 18 7C|7C 08 04 04 08|48 54 54 54 20
04 3F 44 40 20|3C 40 40 20 7C|1C 20 40 20 1C|3C 40 30 40 3C|44 28 10 28 44|0C 50 50 50 3C
44 64 54 4C 44|00 08 36 41 00|00 00 7F 00 00|00 41 36 08 00|10 08 08 10 08
"""

# Order after ASCII, per the Art Bible: å ä ö Å Ä Ö é É, ↑ ↓ ← →, … » « – ×
EXTRA = "åäöÅÄÖéÉ↑↓←→…»«–×"
GLYPHS = "".join(chr(c) for c in range(32, 127)) + EXTRA

# Hand-drawn glyphs: row index -> 5-char row. Accented capitals use 5-row bodies (rows 2..6) so the
# accent fits in rows 0 and 1, as the Art Bible asks.
BODY_A = [".###.", "#...#", "#####", "#...#", "#...#"]
BODY_O = [".###.", "#...#", "#...#", "#...#", ".###."]
BODY_E = ["#####", "#....", "####.", "#....", "#####"]


def body(rows: list[str], accent: dict[int, str]) -> dict[int, str]:
    return {**accent, **{2 + i: r for i, r in enumerate(rows)}}


DRAWN = {
    "Å": body(BODY_A, {0: "..#..", 1: ".#.#."}),
    "Ä": body(BODY_A, {1: ".#.#."}),
    "Ö": body(BODY_O, {1: ".#.#."}),
    "É": body(BODY_E, {0: "...#.", 1: "..#.."}),
    "↑": {1: "..#..", 2: ".###.", 3: "#.#.#", 4: "..#..", 5: "..#.."},
    "↓": {1: "..#..", 2: "..#..", 3: "#.#.#", 4: ".###.", 5: "..#.."},
    "←": {1: "..#..", 2: ".#...", 3: "#####", 4: ".#...", 5: "..#.."},
    "→": {1: "..#..", 2: "...#.", 3: "#####", 4: "...#.", 5: "..#.."},
    "…": {6: "#.#.#"},
    "»": {2: "#..#.", 3: ".#..#", 4: "#..#."},
    "«": {2: ".#..#", 3: "#..#.", 4: ".#..#"},
    "–": {4: "#####"},
    "×": {2: "#...#", 3: ".#.#.", 4: "..#..", 5: ".#.#.", 6: "#...#"},
    # Descenders use row 7, as the Art Bible asks (the 5x7 pattern squeezes them into 7 rows).
    "g": {2: ".####", 3: "#...#", 4: "#...#", 5: ".####", 6: "....#", 7: ".###."},
    "p": {2: "####.", 3: "#...#", 4: "#...#", 5: "####.", 6: "#....", 7: "#...."},
    "q": {2: ".####", 3: "#...#", 4: "#...#", 5: ".####", 6: "....#", 7: "....#"},
    "y": {2: "#...#", 3: "#...#", 4: "#...#", 5: ".####", 6: "....#", 7: ".###."},
}
LOWER_BASE = {"å": "a", "ä": "a", "ö": "o", "é": "e"}
LOWER_ACCENT = {"å": {0: "..#..", 1: ".#.#."}, "ä": {0: ".#.#."}, "ö": {0: ".#.#."}, "é": {0: "..#..", 1: ".#..."}}


def ascii_rows(ch: str) -> dict[int, str]:
    """Rows 0..6 of an ASCII glyph as 5-char strings."""
    cells = COLS.replace("\n", "|").replace("||", "|").strip("|").split("|")
    col = [int(b, 16) for b in cells[ord(ch) - 32].split()]
    return {y: "".join("#" if col[x] >> y & 1 else "." for x in range(5)) for y in range(7)}


def glyph(ch: str) -> set[tuple[int, int]]:
    """Pixels in 8x8 cell coordinates; the 5-wide body sits in columns 1 to 5."""
    if ch in LOWER_BASE:
        rows = {**ascii_rows(LOWER_BASE[ch]), **LOWER_ACCENT[ch]}
    elif ch in DRAWN:
        rows = DRAWN[ch]
    else:
        rows = ascii_rows(ch)
    return {(1 + x, y) for y, r in rows.items() for x, c in enumerate(r) if c == "#"}


def main(out: Path) -> None:
    assert len(GLYPHS) == 112, len(GLYPHS)
    img = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
    for i, ch in enumerate(GLYPHS):
        ox, oy = (i % 16) * 8, (i // 16) * 8
        for x, y in glyph(ch):
            img.putpixel((ox + x, oy + y), (255, 255, 255, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    print(f"wrote {out} ({len(GLYPHS)} glyphs)")


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "assets/ui/font_main.png")
