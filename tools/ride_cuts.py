#!/usr/bin/env python3
"""V8: the wall search behind the Turbostolen's two cuts (docs/GDD-tech.md section 31), on the layout of tools/build_world.py.

  python3 tools/ride_cuts.py            list every gap of 1 to 3 wall tiles that meets the four rules, then how the cuts in BARRIERS stand
  python3 tools/ride_cuts.py --all      also list the gaps that save 5 or more tiles but break a rule

A cut is a gap in the wall between two road or floor tiles that are joined already. It must (1) be at most 3 tiles thick, (2) not lie in a
house or an open plot, (3) save at least MIN_SAVED path tiles, and (4) leave the shortest path across with no fewer zone tiles than before, so
that it skips no fight. The map moves, so a new cut starts here: pick one from the list, put its cells in BARRIERS (id `VS<n>`, gate
`<the road's atom>+item:key_turbostol`) and its signs in CUT_SIGNS, run build_world.py, and tools/check_ride.gd holds the same rules on the data.
Needs nothing but the standard library.
"""
import heapq
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_world as bw  # noqa: E402

MIN_SAVED = 8
MAX_THICK = 3
STEPS = ((1, 0), (-1, 0), (0, 1), (0, -1))

CUTS = [b for b in bw.BARRIERS if b[0].startswith("VS")]
# The layout as the wall search sees it: the cuts and their signs taken away, so the gaps are walls again and the signs' tiles are road.
bw.BARRIERS = [b for b in bw.BARRIERS if not b[0].startswith("VS")]
bw.CUT_SIGNS = []
world = bw.World()
grid = world.grid
other_barriers = {c for _, cells, _, _ in bw.BARRIERS for c in cells}
WALK = set(".RPI")


def walkable(x, y, extra=frozenset()):
    """A tile a step can end on once every barrier but the cuts is open (a sign is an object, a house door a way in)."""
    if not (0 <= x < bw.W and 0 <= y < bw.H):
        return False
    return grid[y][x] in WALK or (x, y) in other_barriers or (x, y) in extra


def footprints():
    """The tiles of every house front and open plot: a wall there is a building, not a gap."""
    out = set()
    for house in world.houses.values():
        x, y, w, h = house["rect"]
        out |= {(i, j) for j in range(y, y + h) for i in range(x, x + w)}
    for _, x, y, w in world.plots:
        out |= {(i, j) for j in range(y, y + 3) for i in range(x, x + w)}
    return out


def zone_tiles():
    """The tiles that can roll a fight: the fields, the yards and every tile of Övriga ämnen's town."""
    out = set()
    rects = [(x, y, w, h) for x, y, w, h, _ in bw.FIELDS.values()]
    rects += [(x, y, w, h) for yard in bw.YARDS.values() for x, y, w, h, _, _ in yard]
    rects.append(world.towns["O"])
    for x, y, w, h in rects:
        out |= {(i, j) for j in range(y, y + h) for i in range(x, x + w)}
    return out


BUILDINGS, ZONE = footprints(), zone_tiles()


def distances(src, extra=frozenset()):
    """(path length, zone tiles on it) from `src` to every tile, the shortest path first and the one with fewest zone tiles among those."""
    dist = {src: (0, 0)}
    heap = [(0, 0, src)]
    while heap:
        length, zones, at = heapq.heappop(heap)
        if dist[at] != (length, zones):
            continue
        for dx, dy in STEPS:
            to = (at[0] + dx, at[1] + dy)
            if walkable(*to, extra):
                cost = (length + 1, zones + (1 if to in ZONE else 0))
                if to not in dist or cost < dist[to]:
                    dist[to] = cost
                    heapq.heappush(heap, (cost[0], cost[1], to))
    return dist


def judge(a, b, cells):
    """The four rules for a gap `cells` between the tiles `a` and `b`: (saved tiles, zone tiles before, after, thickness, ok)."""
    before = distances(a)
    if b not in before:
        return None
    after = distances(a, frozenset(cells))
    saved = before[b][0] - after[b][0]
    ok = len(cells) <= MAX_THICK and saved >= MIN_SAVED and after[b][1] >= before[b][1]
    return saved, before[b][1], after[b][1], len(cells), ok


def gaps():
    """Every straight run of 1 to 3 wall tiles between two walkable tiles that is no building."""
    for y in range(bw.H):
        for x in range(bw.W):
            if not walkable(x, y):
                continue
            for dx, dy, way in ((1, 0, "east"), (0, 1, "south")):
                for thick in range(1, MAX_THICK + 1):
                    cells = [(x + dx * (i + 1), y + dy * (i + 1)) for i in range(thick)]
                    b = (x + dx * (thick + 1), y + dy * (thick + 1))
                    if all(0 <= cx < bw.W and 0 <= cy < bw.H and grid[cy][cx] == "#" and (cx, cy) not in BUILDINGS for cx, cy in cells) and walkable(*b):
                        yield (x, y), b, cells, way


def main():
    show_all = "--all" in sys.argv
    print("gaps of 1 to 3 wall tiles (first wall tile, the way it runs, thickness, tiles saved, zone tiles on the path before and after):")
    for a, b, cells, way in sorted(gaps(), key=lambda g: -(judge(g[0], g[1], g[2]) or (0,))[0]):
        verdict = judge(a, b, cells)
        if verdict is None or verdict[0] < (5 if show_all else MIN_SAVED) or (not verdict[4] and not show_all):
            continue
        saved, zb, za, thick, ok = verdict
        print(f"  {'ok  ' if ok else 'FAIL'} {cells[0]} {way:5} thick {thick}  saves {saved:2}  zones {zb} -> {za}")
    print("the cuts in BARRIERS:")
    for bid, cells, gate, beyond in CUTS:
        xs, ys = sorted({x for x, _ in cells}), sorted({y for _, y in cells})
        vertical = len(ys) > 1
        best = None
        for x in xs if vertical else [None]:
            for y in ys if not vertical else [None]:
                col = [(x, yy) for yy in ys] if vertical else [(xx, y) for xx in xs]
                a = (col[0][0], col[0][1] - 1) if vertical else (col[0][0] - 1, col[0][1])
                b = (col[-1][0], col[-1][1] + 1) if vertical else (col[-1][0] + 1, col[-1][1])
                got = judge(a, b, col)
                if got and (best is None or got[0] > best[0]):
                    best = got
        saved, zb, za, thick, ok = best
        print(f"  {bid}: gate {gate}, {len(cells)} tiles, thickness {thick}, best lane saves {saved}, zones {zb} -> {za}: {'meets the four rules' if ok else 'BREAKS A RULE'}")
        if not ok:
            sys.exit(1)


if __name__ == "__main__":
    main()
