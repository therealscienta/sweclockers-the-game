"""A preview of the whole world map drawn from its tileset, the way `RoomView` draws it (contact sheet only, not shipped).

Reads `data/rooms/MAP.txt`, `data/houses.csv` and the `MAP` rows of `props.csv`, `doors.csv` and `objects.csv`, so it shows whatever
layout is in the repo: walls by neighbour mask (a town's own within `WALL_REACH` of its yard, the hangings over them), floors and roads and the tangle field picked by position, each house's front assembled
by its size as `RoomData.front_tiles` does (a landmark from its own tiles, a locked house with its boarded door), the open lots and
decor of `props.csv`, a trestle on every other `D` (a stub road's gate with its notice), a sign on every `A` that has a `sign`
object. `rf` turns a frame (rows of palette digits) into a PIL image.
"""
import csv
from pathlib import Path

from PIL import Image


def _rows(path: Path) -> list[dict]:
    with open(path, newline="", encoding="utf-8") as f:
        return [r for r in csv.DictReader(f) if r["room"] == "MAP"]


def render(frames, rf, root: Path, sprites=(), scale: int = 1) -> Image.Image:
    """`frames` are the 256 cells of the map sheet; `sprites` is a list of (frame, (col, row)) drawn on top."""
    from forge_art import fronts, map_looks, tilesets_map, town_ground
    grid = [r for r in (root / "data" / "rooms" / "MAP.txt").read_text().split("\n") if r]
    nr, nc = len(grid), len(grid[0])
    stuck, hung = {}, {}
    for p in _rows(root / "data" / "props.csv"):
        slot, w, h = int(p["slot"]), int(p["w"] or 1), int(p["h"] or 1)
        if not p["w"] and slot >= 53 and grid[int(p["row"])][int(p["col"])] == "#":   # a hanging: the wall stays, the slot over it
            hung[(int(p["col"]), int(p["row"]))] = slot
            continue
        for j in range(h):
            for i in range(w):
                stuck[(int(p["col"]) + i, int(p["row"]) + j)] = slot + 16 * j + i
    locked = set()
    with open(root / "data" / "houses.csv", newline="", encoding="utf-8") as f:
        for h in csv.DictReader(f):
            cols = fronts.SIZE_COLUMNS[h["size"]] if not h["landmark"] else list(range(6))
            door_col = 2 if h["landmark"] else 1
            base = tilesets_map.HALLS[h["landmark"]][0] if h["landmark"] else tilesets_map.FRONTS[h["town"]][0]
            x0, y0 = int(h["col"]) - cols.index(door_col), int(h["row"]) - 2
            for j in range(3):
                for i, c in enumerate(cols):
                    stuck[(x0 + i, y0 + j)] = base + c + 16 * j
            if h["class"] == "L":
                locked.add((int(h["col"]), int(h["row"])))
    gates = {(int(d["col"]), int(d["row"])): d["gate"] for d in _rows(root / "data" / "doors.csv")}
    signs = {(int(o["col"]), int(o["row"])): o["sprite"] for o in _rows(root / "data" / "objects.csv") if o["kind"] == "sign"}
    fields, towns = [], []
    with open(root / "data" / "map_regions.csv", newline="", encoding="utf-8") as f:
        for z in csv.DictReader(f):
            if z["room"] == "MAP" and z.get("zone") == "visible":
                fields.append((int(z["col"]), int(z["row"]), int(z["w"]), int(z["h"])))
            elif z["room"] == "MAP" and not z.get("zone"):
                towns.append((int(z["col"]), int(z["row"]), int(z["w"]), int(z["h"]), z["area"]))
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
                reach = map_looks.WALL_REACH
                town = next((t for tx, ty, tw, th, t in towns if tx - reach <= x < tx + tw + reach and ty - reach <= y < ty + th + reach), "")
                img.alpha_composite(rf(frames[map_looks.WALL_SLOTS[town] + mask if town else mask]), (x * 16, y * 16))
                if (x, y) in hung:
                    img.alpha_composite(rf(frames[hung[(x, y)]]), (x * 16, y * 16))
                continue
            barrier = g == "D" and (x, y) not in stuck
            in_field = g in ".ZIPR~" and any(fx <= x < fx + fw and fy <= y < fy + fh for fx, fy, fw, fh in fields)
            town = next((t for tx, ty, tw, th, t in towns if tx <= x < tx + tw and ty <= y < ty + th), "")
            ground = town_ground.GROUND_SLOTS[town] + pick(x, y, town_ground.VARIANTS) if town else 16 + pick(x, y, 4)
            street = g == "A" and at(x - 1, y) == "R" and at(x + 1, y) == "R"     # a sign in a street stands on the road
            base = (124 + pick(x, y, 4)) if g == "R" or barrier or street else (140 + pick(x, y, 2)) if g == "Z" or in_field else ground
            if in_field:
                base = 140 + pick(x, y, 2)
            img.alpha_composite(rf(frames[base]), (x * 16, y * 16))
            if (x, y) in stuck:
                img.alpha_composite(rf(frames[stuck[(x, y)]]), (x * 16, y * 16))
            if g == "D":
                door = 175 if barrier and gates.get((x, y)) == "locked_road" else 142 if barrier else 172 if (x, y) in locked else 143
                img.alpha_composite(rf(frames[door]), (x * 16, y * 16))
            elif g == "A" and (x, y) in signs:
                img.alpha_composite(rf(frames[173 if signs[(x, y)] == "ov_sign_closed" else 156]), (x * 16, y * 16))
            elif g == "A":
                img.alpha_composite(rf(frames[35]), (x * 16, y * 16))
            elif g == "I":
                img.alpha_composite(rf(frames[29]), (x * 16, y * 16))
    for frame, (x, y) in sprites:
        img.alpha_composite(rf(frame), (x * 16, y * 16))
    return img.resize((img.width * scale, img.height * scale), Image.NEAREST) if scale != 1 else img
