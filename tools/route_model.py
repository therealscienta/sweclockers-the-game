#!/usr/bin/env python3
"""Route model for the typical first run (docs/GDD-levels.md section 6).

Walks a scripted route through the real data (rooms, doors, objects, pickups, map regions), step by step, and works out the
walking time and the expected number of wild fights with the same counters as scripts/modes/encounter_roller.gd (grace,
cooldown, pity). The expectation is exact (a distribution over the counters), not a simulation. Where two shortest paths tie
(the open ground of a town or a thread), each walk picks one at random, and the report is the mean of RUNS walks.

Run from the repo root:  python3 tools/route_model.py            (report)
                         python3 tools/route_model.py --steps    (the steps of each leg of one walk, for tuning a layout)
                         python3 tools/route_model.py --json     (the route as a timeline for tools/balance_sim.gd: the actions in
                                                                  order and the expected wild fights between them, by zone id)
                         python3 tools/route_model.py --check    (exit 1 when tools/fixtures/route_typical.json, the --json output that
                                                                  the simulator reads, is out of date with the data)
Assumptions: the player walks shortest paths that avoid `~`, collects every pickup within DETOUR steps of the path, talks and
reads at once (the time of those actions is in GDD-systems, not here), and meets every gate when it is already open. A step on
the map is booked to the town (data/map_regions.csv) it is in, and to "Roads" when it is in none. From boss 2's first clear (V8, the
Turbostolen, docs/GDD-tech.md section 31) the player rolls: a step on the map takes STEP_SEC_RIDE, not STEP_SEC, a step in a house or in
a chase still takes STEP_SEC, and the two cuts that ask for the chair are floor. The chair is on, since it is on from the gift and
the bag turns it off.
"""
import csv
import heapq
import json
import random
import os
import sys
from collections import defaultdict

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DETOUR = 13
HAZARD_COST = 25
STEP_SEC = 16 / 64  # OW_SPEED
STEP_SEC_RIDE = 16 / 128  # OW_RIDE_SPEED: the Turbostolen, on the map only
RIDE_BOSS = 2  # the first clear of this boss hands over the chair (Session.RIDE_GIFT_BOSS)
STAND = ".ZIPR"
ZONE_STAND = ".ZIPR~"  # the glyphs a step can roll on (room_data.gd ZONE_STAND)
DOORS = "DBUV"  # a door, a boss link and the two stairs: end points of a walk
BLOCKED_OBJECTS = "NASK"
RUNS = 200
AREAS = "SMFDGKOR"  # R: the roads of the map, in no town
NAMES = {"S": "Startsidan", "M": "Marknad", "F": "Fyndtrådar", "D": "Stationära datorer", "G": "Grafikkort", "K": "Kylning och överklockning", "O": "Övriga ämnen", "R": "Vägarna mellan sektionerna"}


def rows(path):
    with open(os.path.join(ROOT, path), newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


CONST = {r["name"]: r["value"] for r in rows("data/constants.csv")}


def const(name):
    return float(CONST[name])


GRACE, COOLDOWN, PITY, CHANCE = int(const("ENC_ROOM_GRACE_STEPS")), int(const("ENC_COOLDOWN_STEPS")), int(const("ENC_PITY_STEPS")), const("ENC_CHANCE_STEP")


class World:
    def __init__(self):
        self.rooms = {}
        for r in rows("data/rooms.csv"):
            grid = [g for g in open(os.path.join(ROOT, f"data/rooms/{r['id']}.txt")).read().split("\n") if g]
            self.rooms[r["id"]] = {"area": r["area"], "scale": float(r["zone_scale"]), "zone": r["zone"], "zone_id": r["zone_id"], "grid": grid,
                                   "doors": {}, "objects": {}, "pickups": {}, "zones": []}
        for d in rows("data/doors.csv"):
            self.rooms[d["room"]]["doors"][(int(d["col"]), int(d["row"]))] = d
        for o in rows("data/objects.csv"):
            self.rooms[o["room"]]["objects"][(int(o["col"]), int(o["row"]))] = o
        for p in rows("data/pickups.csv"):
            self.rooms[p["room"]]["pickups"][(int(p["col"]), int(p["row"]))] = p
        self.regions = []  # the towns
        for g in rows("data/map_regions.csv"):
            if g["zone"] == "":
                self.regions.append(g)
            else:  # a zone rectangle: a blank area is the room's, a blank scale the room's
                room = self.rooms[g["room"]]
                rect = (int(g["col"]), int(g["row"]), int(g["col"]) + int(g["w"]), int(g["row"]) + int(g["h"]))
                room["zones"].append({"rect": rect, "id": g["zone_id"], "area": g["area"] or room["area"],
                                      "scale": float(g["scale"]) if g["scale"] != "" else room["scale"]})

    def zone_at(self, room, t):
        """The zone a step onto a tile rolls in (room_data.gd zone_at): {id, scale, area}, or None. The last rectangle that holds the tile
        wins; the room's own zone is `all` (every tile that can be stood on) or the `Z` lanes of its grid."""
        r = self.rooms[room]
        if self.glyph(room, t) not in ZONE_STAND:
            return None
        for z in reversed(r["zones"]):
            x0, y0, x1, y1 = z["rect"]
            if x0 <= t[0] < x1 and y0 <= t[1] < y1:
                return z
        if r["zone"] == "all" or (r["zone"] != "" and self.glyph(room, t) == "Z"):
            return {"id": r["zone_id"], "scale": r["scale"], "area": r["area"]}
        return None

    def area_of(self, room, t):
        """The area a step is booked to: the room's area, or on a map the town under the tile (the last row that holds it wins)."""
        found = None
        for g in self.regions:
            if g["room"] == room and int(g["col"]) <= t[0] < int(g["col"]) + int(g["w"]) and int(g["row"]) <= t[1] < int(g["row"]) + int(g["h"]):
                found = g["area"]
        if found:
            return found
        return "R" if any(g["room"] == room for g in self.regions) else self.rooms[room]["area"]

    def glyph(self, room, t):
        g = self.rooms[room]["grid"]
        if t[1] < 0 or t[0] < 0 or t[1] >= len(g) or t[0] >= len(g[0]):
            return "#"
        return g[t[1]][t[0]]

    def arrival(self, door):
        t = (int(door["to_col"]), int(door["to_row"]))
        way = door.get("way", "")
        if way:
            v = {"n": (0, -1), "s": (0, 1), "e": (1, 0), "w": (-1, 0), "here": (0, 0)}[way]
        elif t[0] == 0:
            v = (1, 0)
        elif t[0] == 19:
            v = (-1, 0)
        else:
            v = (0, 1) if t[1] == 0 else (0, -1)
        return door["to"], (t[0] + v[0], t[1] + v[1])


W = World()


def gate_open(door, bosses):
    """A barrier's gate (doors.csv `gate`: atoms joined by +) with the rank gates met (the typical run is a competent one) and the
    bosses in `bosses` down. A closed road (`locked_road`) never opens."""
    for atom in door["gate"].split("+"):
        if atom.startswith("boss:") and int(atom[5:]) not in bosses:
            return False
        if atom == "item:key_turbostol" and RIDE_BOSS not in bosses:
            return False
        if atom == "locked_road":
            return False
    return True


def dijkstra(room, start, opened=(), bosses=frozenset()):
    """Cost from start to every tile; doors and boss links are end points, a barrier is floor once its gate is open."""
    dist = {start: 0}
    heap = [(0, start)]
    while heap:
        c, t = heapq.heappop(heap)
        if c > dist[t]:
            continue
        if t != start and (W.glyph(room, t) in DOORS) and W.rooms[room]["doors"].get(t, {}).get("kind") != "barrier":
            continue
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (t[0] + d[0], t[1] + d[1])
            gl = W.glyph(room, n)
            obj = W.rooms[room]["objects"].get(n)
            if obj and n not in opened and gl in BLOCKED_OBJECTS:
                continue
            door = W.rooms[room]["doors"].get(n)
            if door and door["kind"] == "barrier" and not gate_open(door, bosses):
                continue
            if gl not in STAND + "D~B" + "UV" + (BLOCKED_OBJECTS if n in opened else ""):
                continue
            nc = c + (HAZARD_COST if gl == "~" else 1)
            if nc < dist.get(n, 1e9):
                dist[n] = nc
                heapq.heappush(heap, (nc, n))
    return dist


def path(room, a, b, opened=(), bosses=frozenset()):
    """Shortest path a -> b (tiles after a)."""
    dist = dijkstra(room, a, opened, bosses)
    if b not in dist:
        raise ValueError(f"{room}: no way from {a} to {b}")
    out = [b]
    t = b
    while t != a:
        preds = []
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (t[0] + d[0], t[1] + d[1])
            if n in dist and dist[n] + (HAZARD_COST if W.glyph(room, t) == "~" else 1) == dist[t] and (n == a or W.glyph(room, n) not in DOORS or W.rooms[room]["doors"].get(n, {}).get("kind") == "barrier"):
                preds.append(n)
        if not preds:
            raise ValueError("path trace failed")
        t = RNG.choice(preds)
        out.append(t)
    return list(reversed(out))[1:]


RNG = random.Random(1)


class Route:
    def __init__(self):
        self.events = []  # ("enter",) ("step", room, tile, zone) ("stage",)
        self.room = None
        self.tile = None
        self.collected = set()
        self.opened = set()
        self.bosses = set()  # the bosses down: their barriers (R4 to R6 and the shortcuts) are floor from then on
        self.legs = []  # (label, steps)

    def start(self, room, tile=None):
        self.room, self.tile = room, tile
        self.events.append(("enter", room))

    def act(self, kind, arg=""):
        """Marks something the player does at this point of the walk (read by --json only; the fight maths ignores it)."""
        self.events.append(("act", kind, arg))
        if kind == "stage":
            self.bosses.add(int(arg.lstrip("B")))

    def riding(self):
        """True on the map once boss 2 is down: the chair is on from the gift and the rest of the model never turns it off."""
        return self.room == "MAP" and RIDE_BOSS in self.bosses

    def _walk(self, tiles, label="", picked=()):
        at = {n: item for n, item in picked}
        for i, t in enumerate(tiles):
            self.events.append(("step", self.room, t, W.zone_at(self.room, t), self.riding()))
            self.tile = t
            if i + 1 in at:  # the pickup's tile is the last one of its stretch
                self.events.append(("act", "pickup", at[i + 1]))
        self.legs.append((self.room, label, len(tiles)))

    def _pickups_along(self, tiles, goal):
        """Pickups within DETOUR steps of the path: visit them in path order."""
        room = self.room
        picks = [p for p in W.rooms[room]["pickups"] if W.rooms[room]["pickups"][p]["id"] not in self.collected]
        if not picks:
            return None
        base = [self.tile] + tiles
        hits = []
        for p in picks:
            dist = dijkstra(room, p, self.opened, self.bosses)
            best = min(range(len(base)), key=lambda i: dist.get(base[i], 1e9))
            if dist.get(base[best], 1e9) <= DETOUR:
                hits.append((best, p))
        return sorted(hits)

    def go(self, tile, label="", pickups=True):
        room = self.room
        tiles = path(room, self.tile, tile, self.opened, self.bosses)
        if pickups:
            hits = self._pickups_along(tiles, tile)
            if hits:
                cur = self.tile
                allt = []
                picked = []
                for _i, p in hits:
                    allt += path(room, cur, p, self.opened, self.bosses)
                    cur = p
                    self.collected.add(W.rooms[room]["pickups"][p]["id"])
                    picked.append((len(allt), W.rooms[room]["pickups"][p]["item_id"]))
                allt += path(room, cur, tile, self.opened, self.bosses)
                tiles = allt
                self._walk(tiles, label, picked)
                return
        self._walk(tiles, label)

    def near(self, obj_tile, label="", open_it=False):
        """Walk to the closest open tile beside an object."""
        room = self.room
        dist = dijkstra(room, self.tile, self.opened, self.bosses)
        cands = [(dist[n], n) for n in ((obj_tile[0] + dx, obj_tile[1] + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                 if n in dist and W.glyph(room, n) in STAND]
        if not cands:
            raise ValueError(f"{room}: nobody can stand beside {obj_tile}")
        self.go(min(cands)[1], label)
        if open_it:
            self.opened.add(obj_tile)

    def door(self, tile, label=""):
        d = W.rooms[self.room]["doors"][tile]
        self.go(tile, label)
        if d["kind"] == "boss":
            self.events.append(("stage",))
            return
        self.room, arr = W.arrival(d)
        self.tile = arr
        self.events.append(("enter", self.room))

    def stage(self, tile, label=""):
        self.go(tile, label)
        self.events.append(("stage",))

    def throw_out(self, door_tile, landing, label=""):
        """Steps onto a derail door the Moderator has watched: the post is moved, and the map is entered again at the landing tile."""
        self.go(door_tile, label)
        self.room, self.tile = "MAP", landing
        self.events.append(("enter", "MAP"))

    def chase(self, door_tile, label=""):
        """The run for a house's door with the Moderator behind: the walk is by the shortest way, and a chase rolls no fights."""
        tiles = path(self.room, self.tile, door_tile, self.opened, self.bosses)
        for t in tiles:
            self.events.append(("step", self.room, t, None, False))  # the Moderator's chase is on foot
            self.tile = t
        self.legs.append((self.room, label, len(tiles)))
        d = W.rooms[self.room]["doors"][door_tile]
        self.room, arr = W.arrival(d)
        self.tile = arr
        self.events.append(("enter", self.room))


def expected_fights(events, on_fight=None, on_act=None):
    """Exact expectation of wild fights per area, with the counters of encounter_roller.gd. `on_fight(zone, expected)` is
    called for every step that can roll one (with the zone, `W.zone_at`'s answer) and `on_act(kind, arg)` for every marked action, in walking order."""
    dist = {(0, 0, 0): 1.0}  # (grace, cooldown, zone_steps)
    fights = defaultdict(float)
    zone_steps_by_area = defaultdict(int)
    steps_by_area = defaultdict(int)
    ride_by_area = defaultdict(int)
    for ev in events:
        if ev[0] == "act":
            if on_act:
                on_act(ev[1], ev[2])
        elif ev[0] == "enter":
            dist = remap(dist, lambda g, cd, zs: (GRACE, cd, zs))
        elif ev[0] == "stage":
            dist = remap(dist, lambda g, cd, zs: (g, COOLDOWN, 0))
        else:
            _, room, t, zone, ride = ev
            area = W.area_of(room, t)
            steps_by_area[area] += 1
            if ride:
                ride_by_area[area] += 1
            if zone:
                zone_steps_by_area[area] += 1
            chance = CHANCE * (zone["scale"] if zone else 0.0)
            new = defaultdict(float)
            if W.rooms[room]["doors"].get(t) and W.rooms[room]["doors"][t]["kind"] in ("link", "pager", "boss", "house", "stairs", "derail"):
                continue  # a door step takes a door: the roller is not stepped
            for (g, cd, zs), p in dist.items():
                quiet = g > 0 or cd > 0
                g2, cd2 = max(g - 1, 0), max(cd - 1, 0)
                if not zone:
                    new[(g2, cd2, zs)] += p
                    continue
                zs2 = zs + 1
                if quiet:
                    new[(g2, cd2, zs2)] += p
                    continue
                pf = 1.0 if zs2 >= PITY else chance
                fights[area] += p * pf
                if on_fight:
                    on_fight(zone, p * pf)
                new[(g2, COOLDOWN, 0)] += p * pf
                new[(g2, cd2, zs2)] += p * (1 - pf)
            dist = new
    return fights, steps_by_area, zone_steps_by_area, ride_by_area


def remap(dist, fn):
    out = defaultdict(float)
    for (g, cd, zs), p in dist.items():
        out[fn(g, cd, zs)] += p
    return out


# ------------------------------------------------------------------ the typical first run
LANDINGS = {r["house"]: (int(r["col"]), int(r["row"])) for r in rows("data/derail_landings.csv")}


def typical_run():
    R = Route()
    G = W.rooms
    obj = lambda room, oid: [t for t, o in G[room]["objects"].items() if o["id"] == oid][0]
    # the door of `room` that leads to `to`: a house front or a way out is kind house or derail, stairs between the floors of a house
    door_to = lambda room, to, kinds=("house", "derail", "stairs"): [t for t, d in G[room]["doors"].items() if d["to"] == to and d["kind"] in kinds][0]
    start = [(x, y) for y, line in enumerate(G["S1"]["grid"]) for x, c in enumerate(line) if c == "P"][0]
    R.start("S1", start)

    def visit(house, *stops):
        """Into a house by its front door, to each stop (object id, label) in turn, and out again onto the map."""
        R.door(door_to("MAP", house), "to " + house)
        for oid, label in stops:
            R.near(obj(house, oid), label)
        return lambda: R.door(door_to(house, "MAP"), "out of " + house)

    # Startsidan: Stammisen, the news comment, the help post on the square
    R.near(obj("S1", "stammisen_s1"), "Stammisen")
    R.near(obj("S1", "news_s1"), "news")
    R.act("news", "news_s1")
    R.door(door_to("S1", "MAP"), "out")
    R.near(obj("MAP", "help_s2"), "help post")
    R.act("help", "help_s2")
    # Nya medlemmen's errand (V9, optional, pays ERRAND_NEWBIE_*): talk in S3, step into M1 (Handla säkert på Marknad), both store reps in
    # Fyndtrådar (Unet in F3, Webhallon in F2), then back to S3 for the report
    leave = visit("S3", ("newbie_s3", "Nya medlemmen"))
    leave()
    # Marknad: M1 (two boards, the sell spot), M2 (two boards, two pickups), each a house on the map
    leave = visit("M1")
    R.act("enter_area", "M")
    R.near(obj("M1", "annons_m1_1"), "board 1")
    R.near(obj("M1", "sell_m1"), "sell spot")
    R.near(obj("M1", "annons_m1_2"), "board 2")
    leave()
    leave = visit("M2", ("annons_m2_1", "board 3"), ("annons_m2_2", "board 4"))
    leave()
    # Fyndtrådar: the board and two deal posts, each shop its speciality (Unet's chip, Inkomplett's PSU and its cable)
    leave = visit("F1")
    R.act("enter_area", "F")
    R.near(obj("F1", "fynd_f1"), "Dagens fynd")
    R.act("fynd", "fynd_f1")
    R.near(obj("F1", "deal_unet"), "deal post")
    R.act("shop", "unet")
    R.near(obj("F1", "deal_inkomplett"), "deal post")
    R.act("shop", "inkomplett")
    leave()
    leave = visit("F3", ("rep_unet", "Unet's rep"))
    leave()
    leave = visit("F2", ("rep_webhallon", "Webhallon's rep"))
    leave()
    leave = visit("S3", ("newbie_s3", "Nya medlemmen, report"))
    R.act("errand", "newbie_s3")
    leave()
    # Stationära datorer: D1 (Stammisen, news), D2 (help post), D3 up the stairs of D2 (boss link)
    leave = visit("D1")
    R.act("enter_area", "D")
    R.near(obj("D1", "stammisen_d1"), "Stammisen")
    R.near(obj("D1", "news_d1"), "news")
    R.act("news", "news_d1")
    leave()
    leave = visit("D2", ("help_d2", "help post"))
    R.act("help", "help_d2")
    R.door(door_to("D2", "D3"), "up to D3")
    R.stage([t for t, d in G["D3"]["doors"].items() if d["kind"] == "boss"][0], "boss 1")
    R.act("stage", "B1")
    # Back down and out for the gear (Eljätten's cooler waits for boss 1, check_playthrough shops here too), then Marknad again for the
    # Toppklass GPU (walking back; the breadcrumb is not used)
    R.door(door_to("D3", "D2"), "down to D2")
    leave()
    leave = visit("F1", ("deal_eljatten", "Eljätten"))
    R.act("shop", "eljatten")
    leave()
    leave = visit("M1", ("annons_m1_1", "GPU annons"))
    R.act("gpu", "annons_m1_1")
    leave()
    # Grafikkort: G1 (news), G2 (Grindvakten at the foot of the stairs, the help post), G3 up the stairs (boss link)
    leave = visit("G1")
    R.act("enter_area", "G")
    R.near(obj("G1", "news_g1"), "news")
    R.act("news", "news_g1")
    leave()
    leave = visit("G2")
    R.near(obj("G2", "grindvakten"), "Grindvakten", open_it=True)
    R.near(obj("G2", "help_g2"), "help post")
    R.act("help", "help_g2")
    R.door(door_to("G2", "G3"), "up to G3")
    R.stage([t for t, d in G["G3"]["doors"].items() if d["kind"] == "boss"][0], "boss 2")
    R.act("stage", "B2")
    R.door(door_to("G3", "G2"), "down to G2")
    leave()
    # the shortcut SC2 is open: the gear shops of Fyndtrådar are a short walk and back
    leave = visit("F1", ("deal_unet", "Unet"), ("deal_inkomplett", "Inkomplett"), ("deal_eljatten", "Eljätten"))
    R.act("shop", "unet")
    leave()
    # Kylning och överklockning: K1 (news, Överklockaren), K2 (help post past the baffles), K3 up the stairs (boss link)
    leave = visit("K1")
    R.act("enter_area", "K")
    R.near(obj("K1", "news_k1"), "news")
    R.act("news", "news_k1")
    R.near(obj("K1", "overklockaren"), "Överklockaren")
    R.act("shop", "overklockaren")
    leave()
    leave = visit("K2", ("help_k2", "help post"))
    R.act("help", "help_k2")
    R.door(door_to("K2", "K3"), "up to K3")
    R.stage([t for t, d in G["K3"]["doors"].items() if d["kind"] == "boss"][0], "boss 3")
    R.act("stage", "B3")
    R.door(door_to("K3", "K2"), "down to K2")
    leave()
    # SC3 leads to the hub: the gear shops of Fyndtrådar once more before the last town
    leave = visit("F1", ("deal_unet", "Unet"), ("deal_inkomplett", "Inkomplett"), ("deal_eljatten", "Eljätten"))
    R.act("shop", "unet")
    leave()
    # Övriga ämnen: O1 (Stammisen, news; the front door works once and the Moderator warns), O2 by the chase (the post is moved,
    # the player runs for O2's door from the landing; the chase rolls no fights), O3 (boss link), whose door the Moderator guards the
    # first time (1.3.0): out to O3's landing, the run for O2's door, the nearest, and back to O3
    leave = visit("O1", ("stammisen_o1", "Stammisen"), ("news_o1", "news"))
    R.act("enter_area", "O")
    R.act("news", "news_o1")
    leave()
    R.throw_out(door_to("MAP", "O1"), LANDINGS["O1"], "the post is moved")
    R.chase(door_to("MAP", "O2"), "run for O2")
    R.near(obj("O2", "help_o2"), "help post")
    R.act("help", "help_o2")
    R.door(door_to("O2", "MAP"), "out of O2")
    R.throw_out(door_to("MAP", "O3"), LANDINGS["O3"], "Stortrollet's door: the Moderator")
    R.chase(door_to("MAP", "O2"), "run for O2 again")
    R.door(door_to("O2", "MAP"), "out of O2 again")
    R.door(door_to("MAP", "O3"), "to O3")
    R.stage([t for t, d in G["O3"]["doors"].items() if d["kind"] == "boss"][0], "boss 4")
    R.act("stage", "B4")
    return R


def average(build, runs=RUNS):
    """Mean over `runs` walks, each with its own random pick among equally short paths."""
    tot = defaultdict(float)
    for k in range(runs):
        RNG.seed(1000 + k)
        R = build()
        fights, steps, zsteps, rides = expected_fights(R.events)
        for a in AREAS:
            tot[("steps", a)] += steps[a] / runs
            tot[("ride", a)] += rides[a] / runs
            tot[("zone", a)] += zsteps[a] / runs
            tot[("fights", a)] += fights[a] / runs
    return tot


def seconds(t, a):
    """The walking time of area `a` in the averaged table: the steps on foot at STEP_SEC and the ones on the chair at STEP_SEC_RIDE."""
    return (t[("steps", a)] - t[("ride", a)]) * STEP_SEC + t[("ride", a)] * STEP_SEC_RIDE


def report(build, runs=RUNS):
    t = average(build, runs)
    print("| Area | Steps | On the chair | Walking | Zone steps | Wild fights |")
    print("|---|---|---|---|---|---|")
    for a in AREAS:
        print(f"| {NAMES[a]} | {t[('steps', a)]:.0f} | {t[('ride', a)]:.0f} | {seconds(t, a):.0f} s | {t[('zone', a)]:.0f} | {t[('fights', a)]:.2f} |")
    steps = sum(t[("steps", a)] for a in AREAS)
    rides = sum(t[("ride", a)] for a in AREAS)
    total = sum(seconds(t, a) for a in AREAS)
    print(f"| Total | {steps:.0f} | {rides:.0f} | {total / 60:.1f} min | {sum(t[('zone', a)] for a in AREAS):.0f} | {sum(t[('fights', a)] for a in AREAS):.2f} |")
    print(f"\nWithout the chair the same steps would take {steps * STEP_SEC / 60:.1f} min: it saves {(steps * STEP_SEC - total) / 60:.1f} min of walking.")
    return t


def timeline(build, seed=1000):
    """One walk of the route as the list tools/balance_sim.gd plays: {"act": kind, "arg": ...} items in walking order, and between
    them {"fights": {zone id: expected wild fights}} for the steps that came before the next action. The zone ids are
    encounters.csv's; `zone_area` is the area of each zone the rewards use (map_regions.csv `area`, blank: the room's)."""
    RNG.seed(seed)
    R = build()
    out = []
    pending = defaultdict(float)
    area_of_zone = {}

    def flush():
        if any(v > 1e-9 for v in pending.values()):
            out.append({"fights": {z: round(v, 4) for z, v in pending.items() if v > 1e-9}})
        pending.clear()

    def on_fight(zone, amount):
        pending[zone["id"]] += amount
        area_of_zone[zone["id"]] = zone["area"]

    def on_act(kind, arg):
        flush()
        out.append({"act": kind, "arg": arg})

    expected_fights(R.events, on_fight, on_act)
    flush()
    return {"timeline": out, "zone_area": area_of_zone}


def timeline_average(build, runs=RUNS):
    """The timelines of `runs` walks with their fight expectations averaged leg by leg (the legs of every walk are the same
    actions in the same order; only the stretches between them differ a little with the path picked among equals)."""
    first = timeline(build, 1000)
    acts = [i for i in first["timeline"] if "act" in i]
    tot = [defaultdict(float) for _ in range(len(acts) + 1)]
    zone_area = dict(first["zone_area"])
    for k in range(runs):
        walk = timeline(build, 1000 + k)
        zone_area.update(walk["zone_area"])  # a walk that crosses a yard the first one did not still needs its area
        t = walk["timeline"]
        seg = 0
        for item in t:
            if "act" in item:
                seg += 1
            else:
                for z, v in item["fights"].items():
                    tot[seg][z] += v / runs
    out = []
    seg = 0
    for item in first["timeline"]:
        if "act" in item:
            out.append(item)
            seg += 1
        # fights are written once per segment, before its closing action (and a last one at the end)
    merged = []
    seg = 0
    for item in first["timeline"]:
        if "act" in item:
            if tot[seg]:
                merged.append({"fights": {z: round(v, 4) for z, v in tot[seg].items() if v > 1e-9}})
            merged.append(item)
            seg += 1
    if tot[seg]:
        merged.append({"fights": {z: round(v, 4) for z, v in tot[seg].items() if v > 1e-9}})
    return {"timeline": merged, "zone_area": dict(sorted(zone_area.items()))}


FIXTURE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fixtures", "route_typical.json")


def fixture_text():
    return json.dumps(timeline_average(typical_run), ensure_ascii=False, indent=1) + "\n"


if __name__ == "__main__":
    if "--json" in sys.argv:
        sys.stdout.write(fixture_text())
    elif "--check" in sys.argv:
        with open(FIXTURE, encoding="utf-8") as f:
            stale = f.read() != fixture_text()
        if stale:
            print("tools/fixtures/route_typical.json is stale: python3 tools/route_model.py --json > tools/fixtures/route_typical.json")
        sys.exit(1 if stale else 0)
    elif "--steps" in sys.argv:
        RNG.seed(1000)
        for room, label, n in typical_run().legs:
            print(f"{room:4} {label:24} {n:4}")
    else:
        report(typical_run)
