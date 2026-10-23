"""Pixel helpers shared by forge.py and the art modules.

A frame is a list of equal-length strings, one character per pixel.
Characters: `.` transparent, 0-9 a-f the palette index (docs/ART-BIBLE.md
section 1), g-v the world's mid-tones (tiles and tilesets only), and for
tile masters the slot letters F S W R A H that `bake` swaps for the
area's colours.
"""
from __future__ import annotations

from dataclasses import dataclass, field

Frame = list[str]

PALETTE = {
    "0": "14121f", "1": "2b2d4a", "2": "5a6182", "3": "a9b4cf",
    "4": "f1efe6", "5": "6a4332", "6": "d9a877", "7": "7d1f3a",
    "8": "d6334a", "9": "f08a24", "a": "f6c93b", "b": "1f6b4a",
    "c": "a0e860", "d": "274bb0", "e": "5cb7ee", "f": "8a4fc0",
    # The world's mid-tones (23 Oct, docs/ART-BIBLE.md section 1): wood, plaster, glass, leaves and the in-betweens of the neutral
    # ramp, for tiles and tilesets only (`WORLD_ONLY`); a character, an item, a battle sprite or a UI part keeps the 16 above.
    "g": "42476a", "h": "7e87a7", "i": "d3d9e7", "j": "45291f",
    "k": "9a6a44", "l": "efd8ad", "m": "a8472f", "n": "c08d2c",
    "o": "163f33", "p": "4f9a3e", "q": "237876", "r": "6cc5b8",
    "s": "3b7fd8", "t": "bfe5f7", "u": "4b2a6b", "v": "c29ae6",
}
KEY = {
    "ink": "0", "dusk": "1", "steel": "2", "mist": "3", "paper": "4",
    "brown": "5", "sand": "6", "maroon": "7", "red": "8", "orange": "9",
    "gold": "a", "forest": "b", "lime": "c", "navy": "d", "sky": "e",
    "violet": "f", "slate": "g", "pewter": "h", "cloud": "i", "walnut": "j",
    "oak": "k", "cream": "l", "rust": "m", "ochre": "n", "pine": "o", "leaf": "p", "teal": "q", "aqua": "r",
    "azure": "s", "ice": "t", "plum": "u", "lilac": "v",
}
BASE = "0123456789abcdef"            # the 16 every asset may use
WORLD_ONLY = "ghijklmnopqrstuv"      # the mid-tones: tiles and tilesets only
SLOTS = "FSWRAH"  # floor, speck, wall, rim, accent, accent shade

# Accent shift per area (ART-BIBLE section 1). Boss stages reuse their region:
# B1 = D, B2 = G, B3 = K, B4 = O.
AREAS = {
    "S": ("Startsidan", "dusk", "ink", "steel", "mist", "sky", "navy"),
    "M": ("Marknad", "brown", "ink", "dusk", "sand", "orange", "brown"),
    "F": ("Fyndtrådar", "dusk", "ink", "steel", "mist", "lime", "forest"),
    "D": ("Stationära", "brown", "dusk", "sand", "paper", "sand", "brown"),
    "G": ("Grafikkort", "ink", "dusk", "steel", "mist", "orange", "maroon"),
    "K": ("Kylning", "ink", "dusk", "steel", "mist", "navy", "sky"),
    "O": ("Övriga", "ink", "dusk", "dusk", "violet", "violet", "dusk"),
}


def slot_map(area: str) -> dict[str, str]:
    """Slot letter -> palette digit for one area."""
    return {s: KEY[n] for s, n in zip(SLOTS, AREAS[area][1:])}


def grid(text: str) -> Frame:
    """Parse an indented triple-quoted block into rows."""
    return [ln.strip() for ln in text.strip("\n").splitlines() if ln.strip()]


def blank(w: int, h: int) -> Frame:
    return ["." * w] * h


def flip_h(f: Frame) -> Frame:
    return [r[::-1] for r in f]


def patch(f: Frame, y: int, rows: Frame) -> Frame:
    """Replace rows y.. of f."""
    out = list(f)
    out[y:y + len(rows)] = rows
    return out


def paste(base: Frame, sprite: Frame, x: int, y: int) -> Frame:
    """Draw sprite onto base at (x, y); `.` in sprite leaves base alone."""
    out = [list(r) for r in base]
    for j, row in enumerate(sprite):
        for i, c in enumerate(row):
            if c != "." and 0 <= y + j < len(out) and 0 <= x + i < len(out[0]):
                out[y + j][x + i] = c
    return ["".join(r) for r in out]


def shift(f: Frame, dx: int, dy: int) -> Frame:
    """Move the picture; the exposed edge becomes transparent."""
    return paste(blank(len(f[0]), len(f)), f, dx, dy)


def sub(f: Frame, x: int, y: int, w: int, h: int) -> Frame:
    return [r[x:x + w] for r in f[y:y + h]]


def mirror_pairs(rows: Frame) -> Frame:
    """Left half to full row by mirroring (rows are the left w/2 pixels)."""
    return [r + r[::-1] for r in rows]


@dataclass
class Asset:
    """One row of data/assets.csv. `anims` maps animation name to frames."""
    id: str
    anims: dict[str, list[Frame]] = field(default_factory=dict)


class Canvas:
    """Mutable pixel canvas for sprites that are easier to build from shapes.

    Everything still ends as a list of strings (`rows`), and `outline` adds
    the 1 px ink silhouette outline the Art Bible asks for.
    """

    def __init__(self, w: int, h: int, frame: Frame | None = None):
        self.w, self.h = w, h
        self.p = [list(r) for r in frame] if frame else [["."] * w for _ in range(h)]

    def px(self, x: int, y: int, c: str) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[y][x] = c

    def get(self, x: int, y: int) -> str:
        return self.p[y][x] if 0 <= x < self.w and 0 <= y < self.h else "."

    def pts(self, c: str, *xy: tuple[int, int]) -> None:
        for x, y in xy:
            self.px(x, y, c)

    def rect(self, x0: int, y0: int, x1: int, y1: int, c: str) -> None:
        """Filled, both corners inclusive."""
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.px(x, y, c)

    def line(self, x0: int, y0: int, x1: int, y1: int, c: str) -> None:
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            self.px(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, c: str,
                shade=None) -> None:
        """Filled ellipse on pixel centres. `shade(nx, ny)` may return another
        colour for the pixel (nx, ny are -1..1 across the shape)."""
        for y in range(self.h):
            for x in range(self.w):
                nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                if nx * nx + ny * ny <= 1.0:
                    self.px(x, y, (shade(nx, ny) if shade else None) or c)

    def poly(self, pts: list[tuple[float, float]], c: str) -> None:
        """Filled polygon (even-odd) on pixel centres."""
        n = len(pts)
        for y in range(self.h):
            for x in range(self.w):
                fx, fy, inside = x + 0.5, y + 0.5, False
                for i in range(n):
                    (x1, y1), (x2, y2) = pts[i], pts[(i + 1) % n]
                    if (y1 > fy) != (y2 > fy) and fx < (x2 - x1) * (fy - y1) / (y2 - y1) + x1:
                        inside = not inside
                if inside:
                    self.px(x, y, c)

    def outline(self, c: str = "0", diagonal: bool = False) -> None:
        """Ink outline on the outside of the silhouette."""
        src = [r[:] for r in self.p]
        nb = [(1, 0), (-1, 0), (0, 1), (0, -1)]
        if diagonal:
            nb += [(1, 1), (-1, 1), (1, -1), (-1, -1)]
        for y in range(self.h):
            for x in range(self.w):
                if src[y][x] != ".":
                    continue
                if any(0 <= x + dx < self.w and 0 <= y + dy < self.h
                       and src[y + dy][x + dx] != "." for dx, dy in nb):
                    self.p[y][x] = c

    def stamp(self, frame: Frame, x: int, y: int) -> None:
        for j, row in enumerate(frame):
            for i, c in enumerate(row):
                if c != ".":
                    self.px(x + i, y + j, c)

    def rows(self) -> Frame:
        return ["".join(r) for r in self.p]
