#!/usr/bin/env python3
"""V3: builds the 1.0.0 world's data from the layout below (docs/WORLD-1.0.md, docs/GDD-tech.md sections 25 to 28).

  python3 tools/build_world.py            write the files this script owns
  python3 tools/build_world.py --check    write nothing, fail when a file differs from a fresh build
  python3 tools/build_world.py --preview  also write build/world_preview.png (8 px a tile, needs Pillow)

It owns `data/rooms/MAP.txt`, `data/houses.csv`, `data/unlock_steps.csv`, `data/derail_landings.csv`, every row of `data/doors.csv`,
`data/map_regions.csv`, `data/rooms.csv` and `data/props.csv` that belongs to the map, to a house door or to an open plot, and the
interiors of tools/world_rooms.py (the rooms the new world adds or lays out again). A carried-over room (S1, M1, ..., O3) and
its objects, pickups and props stay where they are in the data files: the script does not touch them.
The layout (towns, terraces, routes, fields, gates) is the same as `docs/world/sketch.py`; change both together.
"""
import csv
import io
import sys
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
sys.path.insert(0, str(Path(__file__).resolve().parent))

W, H = 90, 64
FRONT_COLUMNS = {"S": [0, 1, 3], "M": [0, 1, 2, 3], "L": [0, 2, 1, 2, 2, 3]}
WIDTH = {"S": 3, "M": 4, "L": 6}
INTERIOR = {"S": (9, 6), "M": (14, 8), "L": (20, 11)}
FRONT_ROWS = 3

# town letter: (name key letter, x0, y0, w, h, north terrace, south terrace); an int is an open plot of that width
TOWNS = {
    "S": (34, 50, 22, 12, ["S2", "S1", "S3", 4], ["S4", "plaza", "S5"]),
    "M": (3, 50, 19, 12, ["M1", "M2", "M3"], ["M4", 4, 4]),
    "F": (66, 50, 20, 12, ["F2", "F1", "F3", 3], ["F4", 4]),
    "D": (22, 26, 20, 13, ["D1", "D2", "D4"], ["D5", 4, 4]),
    "G": (64, 26, 22, 13, ["G1", "G2", "G4", 4], ["G5", 4]),
    "K": (40, 3, 20, 12, ["K1", "K2", "K4"], ["K5", 4, 4]),
    "O": (3, 3, 17, 12, ["O1", "O2", 3], ["O3", 3]),
}
PLAZA_W = 10
# id: (size, class, up, landmark). Class `H` (1.4.0) is a house the story opens: boarded like a locked one (`L`) until the flag of its
# `soon:` gate (STORY_DOORS) is set, with an interior behind it all along. S5 is the hackers' thread the act of the hack opens.
HOUSES = {
    "S1": ("L", "A", "", ""), "S2": ("S", "C", "", ""), "S3": ("M", "B", "", ""), "S4": ("S", "C", "", ""), "S5": ("S", "H", "", ""),
    "M1": ("L", "A", "", ""), "M2": ("M", "A", "", ""), "M3": ("S", "C", "", ""), "M4": ("S", "L", "", ""),
    "F1": ("L", "A", "", ""), "F2": ("S", "B", "", ""), "F3": ("S", "B", "", ""), "F4": ("S", "C", "", ""),
    "D1": ("L", "A", "", ""), "D2": ("L", "A", "D3", "hall_d"), "D4": ("S", "C", "", ""), "D5": ("S", "L", "", ""),
    "G1": ("L", "A", "", ""), "G2": ("M", "A", "G3", ""), "G4": ("S", "C", "", ""), "G5": ("S", "L", "", ""),
    "K1": ("L", "A", "", ""), "K2": ("M", "A", "K3", ""), "K4": ("S", "C", "", ""), "K5": ("S", "L", "", ""),
    "O1": ("L", "A", "", ""), "O2": ("M", "B", "", ""), "O3": ("L", "A", "", "hall_o"),
}
DERAIL = ("O1", "O2")
# the gate of each class H house's front door (RoomData.GATE_SOON): the flag that opens it
STORY_DOORS = {"S5": "soon:hack_s5_open"}
AREA_KEY = {"S": "startsidan", "M": "marknad", "F": "fyndtradar", "D": "stationara", "G": "grafikkort", "K": "kylning", "O": "ovriga"}

# routes: kind, width (road 3, shortcut and stub 2), polyline of tile centres; a band is centred on a 3-wide road and runs c..c+1 on a 2-wide one
ROUTES = {
    "R1": (3, [(21, 56), (34, 56)]),
    "R2": (3, [(55, 56), (66, 56)]),
    "R3": (3, [(44, 49), (44, 46), (34, 46), (34, 42), (30, 42), (30, 39)]),
    "R4": (3, [(42, 32), (47, 32), (47, 29), (56, 29), (56, 33), (63, 33), (63, 32)]),
    "R5": (3, [(70, 25), (70, 20), (62, 20), (62, 17), (56, 17), (56, 15)]),
    "R6": (3, [(39, 9), (33, 9), (33, 13), (26, 13), (26, 9), (20, 9)]),
    "SC1": (2, [(24, 39), (24, 45), (12, 45), (12, 49)]),
    "SC2": (2, [(75, 39), (75, 43), (79, 43), (79, 47), (75, 47), (75, 49)]),
    "SC3": (2, [(46, 15), (46, 20), (49, 20), (49, 48), (50, 48), (50, 49)]),
    "STUB_W": (2, [(21, 32), (5, 32)]),
    "STUB_NE": (2, [(70, 20), (80, 20), (80, 12)]),
}
# visible fields: id: (x, y, w, h, area)
FIELDS = {"FIELD_A": (36, 44, 10, 4, "S"), "FIELD_B": (50, 28, 8, 4, "D"), "FIELD_C": (60, 17, 10, 4, "G"), "FIELD_D": (27, 11, 6, 5, "K")}
FIELD_SCALE = {"FIELD_A": 1.0, "FIELD_B": 1.0, "FIELD_C": 1.2, "FIELD_D": 1.2}
# hidden yards: id: (x, y, w, h, area, scale)
YARDS = {
    "YARD_M": [(4, 56, 17, 1, "M", 1.0)],
    "YARD_D_W": [(24, 32, 7, 2, "D", 1.0)],
    "YARD_D_E": [(31, 32, 7, 2, "D", 1.0)],
    "YARD_G_W": [(66, 32, 7, 2, "G", 1.0)],
    "YARD_G_E": [(73, 32, 7, 2, "G", 1.0)],
    "YARD_K": [(41, 9, 18, 1, "K", 1.0)],
}
OVR_SCALE = 0.8
# barriers: (id, cells, gate, town beyond). `locked_road` is a stub's closed gate.
BARRIERS = [
    ("R3", [(29, 40), (30, 40), (31, 40)], "rank:GATE_RANK_STATIONARA", "D"),
    ("R4", [(44, 31), (44, 32), (44, 33)], "boss:1", "G"),
    ("R5", [(69, 23), (70, 23), (71, 23)], "boss:2+rank:GATE_RANK_KYLNING", "K"),
    ("R6", [(36, 8), (36, 9), (36, 10)], "boss:3", "O"),
    ("SC1", [(24, 41), (25, 41)], "boss:1", "M"),
    ("SC2", [(75, 41), (76, 41)], "boss:2", "F"),
    ("SC3N", [(46, 17), (47, 17)], "boss:3", "S"),
    ("SC3S", [(49, 46), (50, 46)], "boss:3", "K"),
    ("STUB_W", [(4, 32), (4, 33)], "locked_road", "stub_w"),
    ("STUB_NE", [(80, 11), (81, 11)], "locked_road", "stub_ne"),
    # The two cuts of the Turbostolen (V8, docs/GDD-tech.md section 31): gaps of wall that open for the chair, closed by barriers whose gate is the road's own atom
    # and the item. Found by `tools/ride_cuts.py` on this layout, which holds them to the four rules of the design (at most 3 thick, the ends already joined,
    # at least 8 path tiles saved, no zone tile skipped). VS1 straightens the S-bend of SC2 into Fyndtrådar (2 thick, saves 8); VS2 drops from SC1 into the free
    # corner of Marknad's north terrace (3 thick, saves 14 on the better of its two lanes: the design's (18,47) lands above M3's front, so it takes the two columns beside the free corner).
    ("VS1", [(75, 45), (76, 45), (75, 46), (76, 46)], "boss:2+item:key_turbostol", "F"),
    ("VS2", [(19, 47), (20, 47), (19, 48), (20, 48), (19, 49), (20, 49)], "boss:1+item:key_turbostol", "M"),
]
# The sign `sign_ride_cut` stands on the road at each mouth of a cut, beside it, so the way along the road stays open (a road is 2 wide).
CUT_SIGNS = [(77, 44), (77, 47), (21, 46), (21, 50)]
# Street lamps (the physical forum, 23 Oct): the columns, in each town, of a lamp standing in front of the town's north hedge (the row
# above its yard), the post on the hedge's face and the lantern on the tile above (`tilesets_map.LAMP_SLOTS`, two hangings). They keep
# off the two tiles of the town's sign (`data/town_signs.csv`) and the roads that come in through the hedge; Startsidan, the square, has three.
LAMPS = {"S": (41, 47, 54), "M": (10, 16), "F": (73, 83), "D": (30, 38), "G": (74, 82), "K": (47, 55), "O": (10, 16)}
# Each town has a lamp of its own look (the sci-fi map, 23 Oct): the lantern's slot, the post's is 16 more (`tilesets_map.LAMP_SLOTS`).
LAMP_TOP = {"S": 340, "M": 341, "F": 342, "D": 343, "G": 344, "K": 345, "O": 346}
# the open square of Startsidan
HELP = (41, 59)
START = (44, 59)
KAFFE_PICKUP = (47, 60)
# Kylskåpet, the fridge of the Doom quest (docs/GDD-tech.md section 21) lies at the closed gate at the end of the north-east stub road, Modifikationer,
# where the modder who built it could not get in: the tile in front of the gate's west half (STUB_NE's barrier is (80,11) and (81,11)).
DOOM_PICKUP = (80, 12)
CRUMB_LANDING = START
# The fake moderators of the hack act (1.4.0, docs/GDD-tech.md section 37): id: (col, row, facings, sight). Each stands on a `N` tile of
# floor beside a road that comes into its town and turns between the ways of `facings` (d, l, u, r; data/guards.csv); the act keeps them
# off the map until it starts and takes each away when it is beaten. On floor, not on the road, so an absent one leaves no hole in a street.
GUARDS = {
    "fake_s": (46, 50, "l r", 3), "fake_m": (19, 56, "r u", 3), "fake_f": (68, 56, "l r", 3), "fake_d": (36, 36, "d r", 3),
    "fake_g": (65, 33, "l r", 3), "fake_k": (41, 9, "l r", 3), "fake_o": (18, 9, "r l", 3),
}
STEPS = [  # unlock graph (docs/WORLD-1.0.md section 6): step, atoms met, houses reached (a locked house and a second floor included)
    ("0", [], "S1 S2 S3 S4 S5 M1 M2 M3 M4 F1 F2 F3 F4"),
    ("1", ["rank:GATE_RANK_STATIONARA"], "S1 S2 S3 S4 S5 M1 M2 M3 M4 F1 F2 F3 F4 D1 D2 D3 D4 D5"),
    ("2", ["rank:GATE_RANK_STATIONARA", "boss:1"], "S1 S2 S3 S4 S5 M1 M2 M3 M4 F1 F2 F3 F4 D1 D2 D3 D4 D5 G1 G2 G4 G5"),
    ("3", ["rank:GATE_RANK_STATIONARA", "boss:1", "flag:crysis_open"], "S1 S2 S3 S4 S5 M1 M2 M3 M4 F1 F2 F3 F4 D1 D2 D3 D4 D5 G1 G2 G3 G4 G5"),
    ("4", ["rank:GATE_RANK_STATIONARA", "boss:1", "flag:crysis_open", "boss:2", "item:key_turbostol"], "S1 S2 S3 S4 S5 M1 M2 M3 M4 F1 F2 F3 F4 D1 D2 D3 D4 D5 G1 G2 G3 G4 G5"),
    ("5", ["rank:GATE_RANK_STATIONARA", "boss:1", "flag:crysis_open", "boss:2", "item:key_turbostol", "rank:GATE_RANK_KYLNING"], "S1 S2 S3 S4 S5 M1 M2 M3 M4 F1 F2 F3 F4 D1 D2 D3 D4 D5 G1 G2 G3 G4 G5 K1 K2 K3 K4 K5"),
    ("6", ["rank:GATE_RANK_STATIONARA", "boss:1", "flag:crysis_open", "boss:2", "item:key_turbostol", "rank:GATE_RANK_KYLNING", "boss:3"], "S1 S2 S3 S4 S5 M1 M2 M3 M4 F1 F2 F3 F4 D1 D2 D3 D4 D5 G1 G2 G3 G4 G5 K1 K2 K3 K4 K5 O1 O2 O3"),
]
# The open lot kit of `ts_ov_map.png` (A4, tools/forge_art/tilesets_map.py `LOT_SLOTS`): per row, the first and last tile and the tiles
# between. Mid row: the second tile is the for-sale board and a fourth tile makes room for the scenery.
LOT_BACK, LOT_SIDES, LOT_FRONT = (208, 209, 210), (224, 225, 226, 227), (240, 241, 242)


def lot_row(slots, width):
    """The slots of one row of an open lot `width` tiles wide (3 or 4): the left end, the middle tiles, the right end. A four-wide mid row is
    left end, board, scenery, right end; a three-wide one drops the scenery, which the side fences carry as well."""
    if len(slots) == 4:
        return [slots[0], slots[1], slots[2], slots[3]] if width == 4 else [slots[0], slots[1], slots[3]]
    return [slots[0], slots[1], slots[1], slots[2]] if width == 4 else [slots[0], slots[1], slots[2]]


def band(width, points):
    """The tiles of a band along a polyline of tile centres."""
    lo, hi = (-1, 1) if width == 3 else (0, 1)
    cells = set()
    for (x1, y1), (x2, y2) in zip(points, points[1:]):
        if y1 == y2:
            for x in range(min(x1, x2) + lo, max(x1, x2) + hi + 1):
                for y in range(y1 + lo, y1 + hi + 1):
                    cells.add((x, y))
        else:
            for y in range(min(y1, y2) + lo, max(y1, y2) + hi + 1):
                for x in range(x1 + lo, x1 + hi + 1):
                    cells.add((x, y))
    return cells


def terrace(town, names):
    """(name, x, w) of the houses and plots of one terrace, left to right."""
    x0, _, w, _, _, _ = TOWNS[town]
    x = x0 + 1
    out = []
    for item in names:
        if item == "plaza":
            out.append(("plaza", x, PLAZA_W))
            x += PLAZA_W + 1
        elif isinstance(item, int):
            out.append(("open", x, item))
            x += item + 1
        else:
            wd = WIDTH[HOUSES[item][0]]
            out.append((item, x, wd))
            x += wd + 1
    assert x - 1 <= x0 + w - 1, (town, x, x0 + w)
    return out


class World:
    def __init__(self):
        self.grid = [["#"] * W for _ in range(H)]
        self.houses = {}      # id -> dict(town, door, rect, sign)
        self.plots = []       # (town, x, y, w)
        self.towns = {}       # letter -> (x0, y0, w, h)
        self.build()

    def put(self, x, y, g):
        self.grid[y][x] = g

    def at(self, x, y):
        return self.grid[y][x]

    def build(self):
        for t, (x0, y0, w, h, north, south) in TOWNS.items():
            self.towns[t] = (x0, y0, w, h)
            for y in range(y0, y0 + h):
                for x in range(x0, x0 + w):
                    self.put(x, y, ".")
            for y in (y0 + 4, y0 + 5, y0 + h - 2, y0 + h - 1):
                for x in range(x0, x0 + w):
                    self.put(x, y, "R")
        for rid, (width, pts) in ROUTES.items():
            for x, y in band(width, pts):
                self.put(x, y, "R")
        for fid, (x, y, w, h, _) in FIELDS.items():
            for yy in range(y, y + h):
                for xx in range(x, x + w):
                    if self.at(xx, yy) == "#":
                        self.put(xx, yy, ".")
        for t, (x0, y0, w, h, north, south) in TOWNS.items():
            for items, ty in ((terrace(t, north), y0 + 1), (terrace(t, south), y0 + (7 if h == 12 else 8))):
                for name, x, wd in items:
                    if name == "plaza":
                        continue
                    for yy in range(ty, ty + FRONT_ROWS):
                        for xx in range(x, x + wd):
                            self.put(xx, yy, "#")
                    if name == "open":
                        self.plots.append((t, x, ty, wd))
                        continue
                    size = HOUSES[name][0]
                    dx = x + FRONT_COLUMNS[size].index(1)
                    dy = ty + FRONT_ROWS - 1
                    self.put(dx, dy, "D")
                    sign = (dx - 1, dy + 1)
                    self.put(sign[0], sign[1], "A")
                    self.houses[name] = {"town": t, "door": (dx, dy), "rect": (x, ty, wd, FRONT_ROWS), "sign": sign}
        for _, cells, gate, _ in BARRIERS:
            for x, y in cells:
                self.put(x, y, "D")
        for x, y in CUT_SIGNS:
            self.put(x, y, "A")
        self.put(*START, "P")
        self.put(*HELP, "A")
        self.put(*KAFFE_PICKUP, "I")
        self.put(*DOOM_PICKUP, "I")
        for x, y, _, _ in GUARDS.values():
            assert self.at(x, y) == ".", (x, y)
            self.put(x, y, "N")

    # ---- checks of the layout ----
    def flood(self, start, passable=".RPI"):
        seen = {start}
        queue = deque([start])
        while queue:
            x, y = queue.popleft()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (x + dx, y + dy)
                if n not in seen and 0 <= n[0] < W and 0 <= n[1] < H and self.at(*n) in passable:
                    seen.add(n)
                    queue.append(n)
        return seen

    def problems(self):
        out = []
        open_all = self.flood(START, ".RPIDA")
        for y in range(H):
            for x in range(W):
                if self.at(x, y) in ".RPI" and (x, y) not in open_all:
                    out.append(f"({x}, {y}) is floor but unreachable with every barrier open")
        for hid, house in self.houses.items():
            dx, dy = house["door"]
            if self.at(dx, dy + 1) not in ".RP":
                out.append(f"{hid}: the tile in front of the door is not walkable")
        return out

    def text(self):
        return "\n".join("".join(row) for row in self.grid) + "\n"


def read_rows(rel):
    with open(ROOT / rel, newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        return list(reader.fieldnames), list(reader)


def csv_text(fields, rows):
    buf = io.StringIO()
    w = csv.DictWriter(buf, fieldnames=fields, lineterminator="\n")
    w.writeheader()
    for r in rows:
        w.writerow({k: r.get(k, "") for k in fields})
    return buf.getvalue()


def merged(rel, drop, new):
    """The file's rows without those `drop` says are the script's, then the script's own rows."""
    fields, rows = read_rows(rel)
    return csv_text(fields, [r for r in rows if not drop(r)] + new)


def fmt(v):
    return str(v)


def build_files(world):
    import world_rooms as wr
    files = {}
    files["data/rooms/MAP.txt"] = world.text()
    # ---- house rows
    house_rows = []
    for hid, (size, cls, up, landmark) in HOUSES.items():
        h = world.houses[hid]
        house_rows.append({"id": hid, "town": h["town"], "size": size, "col": h["door"][0], "row": h["door"][1], "class": cls, "up": up, "landmark": landmark})
    files["data/houses.csv"] = csv_text(["id", "town", "size", "col", "row", "class", "up", "landmark"], house_rows)
    files["data/unlock_steps.csv"] = csv_text(["step", "atoms", "reach"], [{"step": s, "atoms": " ".join(a), "reach": r} for s, a, r in STEPS])
    landings = LANDINGS
    files["data/derail_landings.csv"] = csv_text(["house", "col", "row", "way"], [{"house": h, "col": c, "row": r, "way": w} for h, (c, r, w) in landings.items()])
    # ---- rooms.csv
    room_rows = []
    for rid in wr.ROOM_ORDER:
        if rid == "MAP":
            room_rows.append({"id": "MAP", "area": "S", "safe": 0, "zone": "", "zone_id": "", "zone_scale": 1.0, "hazard": "", "page": 0, "pages": 0, "tileset": "MAP"})
            continue
        row = wr.ROOMS[rid]["row"] if rid in wr.ROOMS else wr.CARRIED_ROW[rid]
        area, safe, zone, zone_id, scale, hazard, page, pages = row
        room_rows.append({"id": rid, "area": area, "safe": safe, "zone": zone, "zone_id": zone_id, "zone_scale": scale, "hazard": hazard, "page": page, "pages": pages, "tileset": ""})
    files["data/rooms.csv"] = csv_text(["id", "area", "safe", "zone", "zone_id", "zone_scale", "hazard", "page", "pages", "tileset"], room_rows)
    # ---- map_regions.csv: the towns, then the zones (the last row that holds a tile wins)
    reg = []
    for t, (x0, y0, w, h) in world.towns.items():
        reg.append({"room": "MAP", "col": x0, "row": y0, "w": w, "h": h, "area": t})
    for fid, (x, y, w, h, area) in FIELDS.items():
        reg.append({"room": "MAP", "col": x, "row": y, "w": w, "h": h, "area": area if area != "S" else "", "zone": "visible", "zone_id": fid, "scale": "" if FIELD_SCALE[fid] == 1.0 else FIELD_SCALE[fid]})
    for zid, rects in YARDS.items():
        for x, y, w, h, area, scale in rects:
            reg.append({"room": "MAP", "col": x, "row": y, "w": w, "h": h, "area": area, "zone": "hidden", "zone_id": zid, "scale": scale})
    ox, oy, ow_, oh = world.towns["O"]
    reg.append({"room": "MAP", "col": ox, "row": oy, "w": ow_, "h": oh, "area": "O", "zone": "all", "zone_id": "OVR", "scale": OVR_SCALE})
    files["data/map_regions.csv"] = csv_text(["room", "col", "row", "w", "h", "area", "zone", "zone_id", "scale"], reg)
    # ---- doors.csv: every row is the script's
    doors = []

    def door(room, col, row, kind, to="", to_col="", to_row="", gate="", label="", place="", way=""):
        doors.append({"room": room, "col": col, "row": row, "kind": kind, "to": to, "to_col": to_col, "to_row": to_row, "gate": gate, "label": label, "place": place, "way": way})

    for hid, (size, cls, up, landmark) in HOUSES.items():
        h = world.houses[hid]
        dx, dy = h["door"]
        if cls == "L":
            door("MAP", dx, dy, "house", gate="locked", label=f"thread_{hid.lower()}_title", to_col=0, to_row=0)
            continue
        cols, rows = INTERIOR[size]
        ix, iy = cols // 2, rows - 1
        door("MAP", dx, dy, "derail" if hid in DERAIL else "house", hid, ix, iy, gate=STORY_DOORS.get(hid, ""), label=f"thread_{hid.lower()}_title")
        door(hid, ix, iy, "house", "MAP", dx, dy, label="thread_link_back", place=f"thread_area_{AREA_KEY[h['town']]}", way="s")
    for rid, (col, row, boss) in wr.BOSS_LINKS.items():
        door(rid, col, row, "boss", boss, 0, 0, label=f"thread_{boss.lower()}_title")
    for rid, (col, row) in wr.CRUMBS.items():
        door(rid, col, row, "crumb", "MAP", CRUMB_LANDING[0], CRUMB_LANDING[1], label="thread_link_crumb", way="here")
    for hid, (ground, upper, gate) in wr.STAIRS.items():
        up = HOUSES[hid][2]
        door(hid, ground[0], ground[1], "stairs", up, upper[0], upper[1], gate=gate, label="thread_link_next_page", way="s")
        door(up, upper[0], upper[1], "stairs", hid, ground[0], ground[1], label="thread_link_prev_page", way="s")
    for bid, cells, gate, beyond in BARRIERS:
        place = f"thread_area_{AREA_KEY[beyond]}" if beyond in AREA_KEY else f"thread_area_{beyond}"
        for x, y in cells:
            door("MAP", x, y, "barrier", gate=gate, label="thread_link_barrier", place=place)
    files["data/doors.csv"] = csv_text(["room", "col", "row", "kind", "to", "to_col", "to_row", "gate", "label", "place", "way"], doors)
    # ---- objects, pickups, props
    owned = set(wr.ROOMS) | {"MAP"}
    objs = []
    for hid, h in world.houses.items():
        objs.append({"room": "MAP", "col": h["sign"][0], "row": h["sign"][1], "kind": "sign", "id": f"sign_{hid.lower()}",
                     "sprite": "ov_sign_closed" if HOUSES[hid][1] in "LH" else "ov_sign_door"})
    objs.append({"room": "MAP", "col": HELP[0], "row": HELP[1], "kind": "help", "id": "help_s2", "sprite": "ov_board_help"})
    for gid, (x, y, _, _) in GUARDS.items():
        objs.append({"room": "MAP", "col": x, "row": y, "kind": "guard", "id": gid, "sprite": "ov_fake_mod"})
    for x, y in CUT_SIGNS:
        objs.append({"room": "MAP", "col": x, "row": y, "kind": "sign", "id": "sign_ride_cut", "sprite": "ov_sign_door"})
    for rid in wr.ROOMS:
        for col, row, kind, oid, sprite in wr.ROOMS[rid]["objects"]:
            objs.append({"room": rid, "col": col, "row": row, "kind": kind, "id": oid, "sprite": sprite})
    files["data/objects.csv"] = merged("data/objects.csv", lambda r: r["room"] in owned, objs)
    picks = [{"id": "p02", "room": "MAP", "col": KAFFE_PICKUP[0], "row": KAFFE_PICKUP[1], "item_id": "con_kaffe", "class": "consumable"},
             {"id": "p29", "room": "MAP", "col": DOOM_PICKUP[0], "row": DOOM_PICKUP[1], "item_id": "key_kylskap", "class": "key"}]
    for rid in wr.ROOMS:
        for pid, col, row, item, cls in wr.ROOMS[rid]["pickups"]:
            picks.append({"id": pid, "room": rid, "col": col, "row": row, "item_id": item, "class": cls})
    picks.sort(key=lambda r: r["id"])
    files["data/pickups.csv"] = merged("data/pickups.csv", lambda r: r["room"] in owned, picks)
    files["data/guards.csv"] = csv_text(["id", "facings", "sight"], [{"id": g, "facings": f, "sight": n} for g, (_, _, f, n) in GUARDS.items()])
    props = []
    for tx, ty, wd in [(x, y, w) for _, x, y, w in world.plots]:
        for dy, row in enumerate((lot_row(LOT_BACK, wd), lot_row(LOT_SIDES, wd), lot_row(LOT_FRONT, wd))):
            for dx in range(wd):
                props.append({"room": "MAP", "col": tx + dx, "row": ty + dy, "slot": row[dx], "what": "open plot lot piece", "w": 1, "h": 1})
    for t, cols in LAMPS.items():
        _, y0, _, _ = world.towns[t]
        for x in cols:
            props.append({"room": "MAP", "col": x, "row": y0 - 2, "slot": LAMP_TOP[t], "what": "street lamp lantern", "w": "", "h": ""})
            props.append({"room": "MAP", "col": x, "row": y0 - 1, "slot": LAMP_TOP[t] + 16, "what": "street lamp post", "w": "", "h": ""})
    for rid, spec in wr.ROOMS.items():
        for x, y, slot in spec["blocks"] + spec["singles"] + spec["decor"]:
            props.append({"room": rid, "col": x, "row": y, "slot": slot, "what": wr.WHAT[spec["area"]][slot], "w": "", "h": ""})
        for x, y, slot, w, h in spec.get("kit", []):
            props.append({"room": rid, "col": x, "row": y, "slot": slot, "what": wr.KIT_WHAT[spec["area"]][slot], "w": w or "", "h": h or ""})
    files["data/props.csv"] = merged("data/props.csv", lambda r: r["room"] in owned, props)
    # ---- grids
    for rid, spec in wr.ROOMS.items():
        grid = spec["grid"]
        problems_ = check_room(rid, spec)
        if problems_:
            raise SystemExit("\n".join(problems_))
        files[f"data/rooms/{rid}.txt"] = "\n".join(grid) + "\n"
    for rid in wr.CARRIED:
        old = (ROOT / f"data/rooms/{rid}.txt").read_text(encoding="utf-8").split("\n")
        grid = [list(r.replace("D", "#").replace("Z", ".").replace("U", ".").replace("V", ".")) for r in old if r]
        if rid in wr.CARRIED_STAIRS:
            x, y, g = wr.CARRIED_STAIRS[rid]
            grid[y][x] = g
        if rid not in ("D3",):
            grid[len(grid) - 1][len(grid[0]) // 2] = "D"
        files[f"data/rooms/{rid}.txt"] = "\n".join("".join(r) for r in grid) + "\n"
    return files


def check_room(rid, spec):
    """The grid of a room the script lays out agrees with its own lists."""
    out = []
    grid = spec["grid"]
    cols, rows = len(grid[0]), len(grid)
    size = {(9, 6): "S", (14, 8): "M", (20, 11): "L"}.get((cols, rows))
    if size is None or any(len(r) != cols for r in grid):
        out.append(f"{rid}: the grid is not 9x6, 14x8 or 20x11")
        return out
    glyph = lambda x, y: grid[y][x]  # noqa: E731
    cells = []
    for x, y, slot in spec["blocks"]:
        cells += [((x, y), "#"), ((x + 1, y), "#"), ((x, y + 1), "#"), ((x + 1, y + 1), "#")]
    for x, y, slot in spec["singles"]:
        cells.append(((x, y), "#"))
        if x in (0, cols - 1) or y in (0, rows - 1):
            out.append(f"{rid}: a single prop {x},{y} is on the outer wall")
    for x, y, slot in spec["decor"]:
        cells.append(((x, y), "."))
        if (x, y) in {(cols // 2, rows - 2)}:
            out.append(f"{rid}: decor {x},{y} is in front of the door")
    for x, y, slot, w, h in spec.get("kit", []):
        if w == 0:  # one tile: on a wall a hanging, which needs the wall's face, else decor on the floor
            if glyph(x, y) == "#" and y + 1 < rows and glyph(x, y + 1) == "#":
                out.append(f"{rid}: the hanging {x},{y} is not on the face of a wall")
            elif glyph(x, y) not in "#.Z":
                out.append(f"{rid}: the kit decor {x},{y} is on {glyph(x, y)!r}")
            continue
        rect = [(x + dx, y + dy) for dy in range(h) for dx in range(w)]
        if any(not (0 < cx < cols - 1 and 0 < cy < rows - 1) for cx, cy in rect):
            out.append(f"{rid}: the kit piece {x},{y} reaches the outer wall")
            continue
        on_block = glyph(x, y) == "#"
        if any((glyph(cx, cy) == "#") != on_block for cx, cy in rect):
            out.append(f"{rid}: the kit piece {x},{y} is half on a block and half on the floor")
    for (x, y), want in cells:
        got = glyph(x, y)
        if got != want and not (want == "." and got == "Z"):
            out.append(f"{rid}: {x},{y} is {got!r}, the prop list wants {want!r}")
    for col, row, kind, oid, sprite in spec["objects"]:
        want = {"npc": "N", "guard": "N", "help": "A", "annons": "S", "kaffe": "K", "news": "A", "sell": "S"}.get(kind)
        if glyph(col, row) != want:
            out.append(f"{rid}: object {oid} at {col},{row} stands on {glyph(col, row)!r}, not {want!r}")
    for pid, col, row, item, cls in spec["pickups"]:
        if glyph(col, row) != "I":
            out.append(f"{rid}: pickup {pid} at {col},{row} is not on an I")
    return out


# Where the Moderator throws the player out to. check_s16's `fair` part holds every straight run from a landing to every way out to
# MOD_ESCAPE_MARGIN tiles ahead of him. O2 landed at (13, 3) until 26 Oct: his reading-order spawn was (5, 3) on the same road and the
# shortest run to O1's door went towards him, 4 tiles to spare, so O1 could hardly be entered; from (11, 3) he appears at (3, 3) and the run
# turns down the lane at once, 7 tiles to spare.
# O3 (29 Oct, 1.3.0): the first time the player walks to Stortrollet's door the Moderator stops them there and chases them from (10, 9),
# at the corner of its block, on the street between the two rows of houses, so every player has met him before the reveal. From there he
# appears at (8, 3) and the run to O1, O2 or the road goes away from him.
LANDINGS = {"O1": (4, 14, "s"), "O2": (11, 3, "s"), "O3": (10, 9, "s")}


def main():
    check = "--check" in sys.argv
    world = World()
    bad = world.problems()
    if bad:
        print("\n".join(bad[:40]))
        print(f"{len(bad)} problems in the layout")
        sys.exit(1)
    files = build_files(world)
    if check:
        failed = False
        for rel, text in files.items():
            if not (ROOT / rel).exists() or (ROOT / rel).read_text(encoding="utf-8") != text:
                print("differs:", rel)
                failed = True
        sys.exit(1 if failed else 0)
    for rel, text in files.items():
        (ROOT / rel).write_text(text, encoding="utf-8")
    for rel in ("data/houses.csv", "data/unlock_steps.csv", "data/derail_landings.csv"):
        stub = ROOT / (rel + ".import")
        if not stub.exists():
            stub.write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")
    if "--preview" in sys.argv:
        preview(world)
    print(f"{len(world.houses)} houses, {len(world.plots)} open plots, {len(files)} files written")


def preview(world):
    from PIL import Image
    colours = {"#": (20, 18, 31), ".": (90, 97, 130), "R": (169, 180, 207), "D": (214, 51, 74), "A": (246, 201, 59), "P": (255, 255, 255), "I": (160, 232, 96)}
    img = Image.new("RGB", (W * 8, H * 8))
    px = img.load()
    for y in range(H):
        for x in range(W):
            c = colours.get(world.at(x, y), (255, 0, 255))
            for dy in range(8):
                for dx in range(8):
                    px[x * 8 + dx, y * 8 + dy] = c
    (ROOT / "build").mkdir(exist_ok=True)
    img.save(ROOT / "build" / "world_preview.png")


if __name__ == "__main__":
    main()
