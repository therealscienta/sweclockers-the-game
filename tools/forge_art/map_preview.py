"""A preview of the whole world map drawn from its tileset, the way `RoomView` draws it (contact sheet only, not shipped).

Reads `data/rooms/MAP.txt` and the `MAP` rows of `props.csv`, `doors.csv` and `objects.csv`, so it shows whatever layout is in the
repo: walls by neighbour mask, floors and roads and the tangle field picked by position, the building fronts as `w` x `h`
rectangles from their slot, the front doors on the `D` tiles inside them, a trestle on every other `D`, a sign on every `A` that
has a `sign` object. `rf` turns a frame (rows of palette digits) into a PIL image.
"""
import csv
from pathlib import Path

from PIL import Image


def _rows(path: Path) -> list[dict]:
    with open(path, newline="", encoding="utf-8") as f:
        return [r for r in csv.DictReader(f) if r["room"] == "MAP"]


def render(frames, rf, root: Path, sprites=(), scale: int = 1) -> Image.Image:
    """`frames` are the 160 cells of the map sheet; `sprites` is a list of (frame, (col, row)) drawn on top."""
    grid = [r for r in (root / "data" / "rooms" / "MAP.txt").read_text().split("\n") if r]
    nr, nc = len(grid), len(grid[0])
    stuck = {}
    for p in _rows(root / "data" / "props.csv"):
        slot, w, h = int(p["slot"]), int(p["w"] or 1), int(p["h"] or 1)
        for j in range(h):
            for i in range(w):
                stuck[(int(p["col"]) + i, int(p["row"]) + j)] = slot + 16 * j + i
    signs = {(int(o["col"]), int(o["row"])) for o in _rows(root / "data" / "objects.csv") if o["kind"] == "sign"}
    img = Image.new("RGBA", (nc * 16, nr * 16), (0, 0, 0, 255))

    def at(x, y):
        return grid[y][x] if 0 <= x < nc and 0 <= y < nr else "#"

    def wall(x, y):
        return at(x, y) == "#" and (x, y) not in stuck

    def pick(x, y, n):
        return (x * 73856093 ^ y * 19349663) % n

    for y in range(nr):
        for x in range(nc):
            g = at(x, y)
            if wall(x, y):
                mask = sum(bit for bit, (dx, dy) in zip((1, 2, 4, 8), ((0, -1), (1, 0), (0, 1), (-1, 0)))
                           if not (0 <= x + dx < nc and 0 <= y + dy < nr) or wall(x + dx, y + dy) or at(x + dx, y + dy) in "DB")
                img.alpha_composite(rf(frames[mask]), (x * 16, y * 16))
                continue
            barrier = g == "D" and (x, y) not in stuck
            base = (124 + pick(x, y, 4)) if g == "R" or barrier else (140 + pick(x, y, 2)) if g == "Z" else 16 + pick(x, y, 4)
            img.alpha_composite(rf(frames[base]), (x * 16, y * 16))
            if (x, y) in stuck:
                img.alpha_composite(rf(frames[stuck[(x, y)]]), (x * 16, y * 16))
            if g == "D":
                img.alpha_composite(rf(frames[142 if barrier else 143]), (x * 16, y * 16))
            elif g == "A" and (x, y) in signs:
                img.alpha_composite(rf(frames[156]), (x * 16, y * 16))
            elif g == "A":
                img.alpha_composite(rf(frames[35]), (x * 16, y * 16))
            elif g == "I":
                img.alpha_composite(rf(frames[29]), (x * 16, y * 16))
    for frame, (x, y) in sprites:
        img.alpha_composite(rf(frame), (x * 16, y * 16))
    return img.resize((img.width * scale, img.height * scale), Image.NEAREST) if scale != 1 else img
