"""Draws docs/world/world-sketch.png, the 1.0.0 world as a schematic (not tile grids).

Run: python3 -I docs/world/sketch.py   (needs Pillow; prints the route lengths the docs quote)
The layout below is the single source for docs/WORLD-1.0.md; change both together.
"""
from PIL import Image, ImageDraw, ImageFont

PAL = {"ink": "14121f", "dusk": "2b2d4a", "steel": "5a6182", "mist": "a9b4cf", "paper": "f1efe6",
       "brown": "6a4332", "sand": "d9a877", "maroon": "7d1f3a", "red": "d6334a", "orange": "f08a24",
       "gold": "f6c93b", "forest": "1f6b4a", "lime": "a0e860", "navy": "274bb0", "sky": "5cb7ee", "violet": "8a4fc0"}
C = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) for k, v in PAL.items()}
W, H, PX = 90, 64, 10
DJ = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
DJB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

# town: (x0, y0, w, h, ground, accent, north terrace, south terrace); S/M/L are 3/4/6 tiles wide, ('open', w) is an empty plot
TOWNS = {
    "S": ("Startsidan", 34, 50, 22, 12, "dusk", "sky",
          [("S2", "S"), ("S1", "L"), ("S3", "M"), ("open", 4)], [("S4", "S"), ("plaza", 10), ("S5", "S")]),
    "M": ("Marknad", 3, 50, 19, 12, "brown", "orange",
          [("M1", "L"), ("M2", "M"), ("M3", "S")], [("M4", "S"), ("open", 4), ("open", 4)]),
    "F": ("Fyndtrådar", 66, 50, 20, 12, "dusk", "lime",
          [("F2", "S"), ("F1", "L"), ("F3", "S"), ("open", 3)], [("F4", "S"), ("open", 4)]),
    "D": ("Stationära datorer", 22, 26, 20, 13, "brown", "sand",
          [("D1", "L"), ("D2", "L"), ("D4", "S")], [("D5", "S"), ("open", 4), ("open", 4)]),
    "G": ("Grafikkort", 64, 26, 22, 13, "ink", "orange",
          [("G1", "L"), ("G2", "M"), ("G4", "S"), ("open", 4)], [("G5", "S"), ("open", 4)]),
    "K": ("Kylning och överklockning", 40, 3, 20, 12, "ink", "sky",
          [("K1", "L"), ("K2", "M"), ("K4", "S")], [("K5", "S"), ("open", 4), ("open", 4)]),
    "O": ("Övriga ämnen", 3, 3, 17, 12, "ink", "violet",
          [("O1", "L"), ("O2", "M"), ("open", 3)], [("O3", "L"), ("open", 3)]),
}
WIDTH = {"S": 3, "M": 4, "L": 6}
# class: A anchor, B content, C flavour, L locked
CLASS = {h: "A" for h in "S1 M1 M2 F1 D1 D2 G1 G2 K1 K2 O1 O3".split()}
CLASS.update({h: "B" for h in "S3 F2 F3 O2".split()})
CLASS.update({h: "C" for h in "S2 S4 M3 F4 D4 G4 K4".split()})
CLASS.update({h: "L" for h in "S5 M4 D5 G5 K5".split()})
CLS_FILL = {"A": "gold", "B": "sky", "C": "mist", "L": "steel"}

ROUTES = {  # name: (kind, polyline of tile corners, note)
    "R1 S-M": ("road", [(21, 56), (34, 56)]),
    "R2 S-F": ("road", [(55, 56), (66, 56)]),
    "R3 S-D": ("route", [(44, 49), (44, 46), (34, 46), (34, 42), (30, 42), (30, 39)]),
    "R4 D-G": ("route", [(42, 32), (47, 32), (47, 29), (56, 29), (56, 33), (63, 33), (63, 32)]),
    "R5 G-K": ("route", [(70, 25), (70, 20), (62, 20), (62, 17), (56, 17), (56, 15)]),
    "R6 K-O": ("route", [(39, 9), (33, 9), (33, 13), (26, 13), (26, 9), (20, 9)]),
    "SC1 D-M": ("short", [(24, 39), (24, 45), (12, 45), (12, 49)]),
    "SC2 G-F": ("short", [(75, 39), (75, 43), (79, 43), (79, 47), (75, 47), (75, 49)]),
    "SC3 K-S": ("short", [(46, 15), (46, 20), (49, 20), (49, 48), (50, 48), (50, 49)]),
    "Stub W": ("stub", [(21, 32), (5, 32)]),
    "Stub NE": ("stub", [(70, 20), (80, 20), (80, 12)]),
}
FIELDS = {"A": (36, 44, 10, 4), "B": (50, 28, 8, 4), "C": (60, 17, 10, 4), "D": (27, 9, 6, 5)}
BARRIERS = [((30, 40), "rank Medlem"), ((44, 32), "boss 1"), ((70, 23), "boss 2 + rank Hedersmedlem"), ((36, 9), "boss 3")]
# SC3 crosses R4 at (49, 29), so it has a gate on each side of the junction: without the south one the hub
# could walk up SC3 and along R4 to Grafikkort before rank Medlem and boss 1.
SHORT_GATES = [((24, 41), "boss 1"), ((75, 41), "boss 2"), ((46, 17), "boss 3"), ((49, 46), "boss 3")]
STUB_GATES = [((4, 32), "Processorer, moderkort och minnen"), ((80, 11), "Modifikationer och egna konstruktioner")]


def length(pts):
    return sum(abs(b[0] - a[0]) + abs(b[1] - a[1]) for a, b in zip(pts, pts[1:]))


def place(town):
    """House rectangles (x, y, w) of one town, 3 rows tall, fronts facing the street below them."""
    _, x0, y0, w, h, *_ , north, south = TOWNS[town]
    out = []
    for terrace, ty in ((north, y0 + 1), (south, y0 + 7)):
        x = x0 + 1
        for name, size in terrace:
            wd = WIDTH.get(size, size)
            out.append((name, x, ty, wd))
            x += wd + 1
        assert x - 1 <= x0 + w - 1, (town, x, x0 + w)
    return out


def main():
    img = Image.new("RGB", (W * PX, H * PX + 70), C["ink"])
    d = ImageDraw.Draw(img)
    f_s, f_m, f_b = (ImageFont.truetype(DJ, 9), ImageFont.truetype(DJ, 11), ImageFont.truetype(DJB, 13))
    d.rectangle((0, 0, W * PX - 1, H * PX - 1), fill=C["dusk"], outline=C["steel"])

    def R(x, y, w, h, **kw):
        d.rectangle((x * PX, y * PX, (x + w) * PX - 1, (y + h) * PX - 1), **kw)

    def tile_path(pts, col, width=2, dash=None):
        for a, b in zip(pts, pts[1:]):
            if dash:
                n = max(abs(b[0] - a[0]), abs(b[1] - a[1]))
                for i in range(0, n, dash * 2):
                    p = (a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n)
                    q = (a[0] + (b[0] - a[0]) * min(i + dash, n) / n, a[1] + (b[1] - a[1]) * min(i + dash, n) / n)
                    d.line((p[0] * PX + PX // 2, p[1] * PX + PX // 2, q[0] * PX + PX // 2, q[1] * PX + PX // 2), fill=col, width=width)
            else:
                d.line((a[0] * PX + PX // 2, a[1] * PX + PX // 2, b[0] * PX + PX // 2, b[1] * PX + PX // 2), fill=col, width=width)

    # roads first, then fields over them, then towns
    for name, (kind, pts) in ROUTES.items():
        if kind in ("road", "route"):
            tile_path(pts, C["mist"], PX - 2)
        elif kind == "short":
            tile_path(pts, C["gold"], 3, dash=1)
        else:
            tile_path(pts, C["steel"], 3, dash=1)
    for name, (fx, fy, fw, fh) in FIELDS.items():
        for yy in range(fh):
            for xx in range(fw):
                if (xx + yy) % 2 == 0:
                    R(fx + xx, fy + yy, 1, 1, fill=C["forest"])
        R(fx, fy, fw, fh, outline=C["lime"])
        d.text((fx * PX + 3, fy * PX + 2), f"{name} {fw * fh}", font=f_s, fill=C["paper"])

    for t, (name, x0, y0, w, h, ground, accent, north, south) in TOWNS.items():
        R(x0, y0, w, h, fill=C[ground], outline=C[accent], width=2)
        if t == "O":
            R(x0 - 1, y0 - 1, w + 2, h + 2, outline=C["violet"], width=3)
        # streets
        for ty in (y0 + 4, y0 + 10):
            R(x0 + 1, ty, w - 2, 2, fill=C["steel"])
        d.text((x0 * PX + 2, y0 * PX - (21 if t == "O" else 17)), name + (" (spawnar överallt)" if t == "O" else ""), font=f_b, fill=C[accent])
        for hname, hx, hy, hw in place(t):
            if hname == "open":
                R(hx, hy, hw, 3, outline=C["mist"])
                continue
            if hname == "plaza":
                R(hx, hy + 1, hw, 4, fill=C["navy"], outline=C["sky"])
                d.text((hx * PX + 6, (hy + 2) * PX), "torget", font=f_s, fill=C["paper"])
                continue
            R(hx, hy, hw, 3, fill=C[CLS_FILL[CLASS[hname]]], outline=C["ink"])
            d.text((hx * PX + 2, hy * PX + 8), hname, font=f_s, fill=C["ink"])
            if hname in ("D2",):
                d.text((hx * PX + 2, hy * PX + 19), "boss 1", font=f_s, fill=C["maroon"])
            if hname in ("G2", "K2"):
                d.text((hx * PX + 2, hy * PX + 19), "boss " + ("2" if hname == "G2" else "3"), font=f_s, fill=C["maroon"])
            if hname == "O3":
                d.text((hx * PX + 2, hy * PX + 19), "boss 4", font=f_s, fill=C["maroon"])
        if t in ("D", "G", "K"):
            for xx in range(x0 + 2, x0 + w - 2, 2):
                R(xx, y0 + 6, 1, 1, fill=C["forest"])

    for (gx, gy), label in BARRIERS:
        R(gx - 1, gy, 3, 1, fill=C["red"], outline=C["paper"])
        d.text((gx * PX + 22, gy * PX - 4), label, font=f_s, fill=C["paper"])
    for (gx, gy), label in SHORT_GATES:
        R(gx, gy, 2, 1, fill=C["gold"], outline=C["paper"])
        d.text((gx * PX + 24, gy * PX - 3), "genväg: " + label, font=f_s, fill=C["gold"])
    for (gx, gy), label in STUB_GATES:
        R(gx, gy, 1, 2, fill=C["steel"], outline=C["paper"])
        d.text((gx * PX + 14 if gx < 40 else gx * PX - 60, gy * PX - 12 if gx < 40 else gy * PX - 14), "Under uppbyggnad", font=f_s, fill=C["mist"])
        d.text((gx * PX + 14 if gx < 40 else gx * PX - 60, gy * PX - 2 if gx < 40 else gy * PX - 4), label.split(" och ")[0], font=f_s, fill=C["mist"])
    px, py = 44, 59  # the start tile on Startsidan's torg
    R(px, py, 1, 1, fill=C["paper"], outline=C["red"])
    d.text((px * PX + 12, py * PX - 2), "start", font=f_s, fill=C["paper"])

    # legend
    ly = H * PX + 8
    items = [("gold", "A: kaffemaskin, shop eller boss"), ("sky", "B: hjälpinlägg, handlare, berättelse"), ("mist", "C: skämt eller liten pryl"),
             ("steel", "L: Under uppbyggnad")]
    lx = 8
    for col, text in items:
        d.rectangle((lx, ly, lx + 9, ly + 9), fill=C[col], outline=C["ink"])
        d.text((lx + 14, ly - 1), text, font=f_s, fill=C["paper"])
        lx += 14 + int(d.textlength(text, font=f_s)) + 18
    d.text((8, ly + 18), "Streckad guldlinje: genväg som öppnas av en boss. Rött: barriär. Grön rutning: spawnfält (synliga härvor). Violett kant: hela Övriga ämnen kan spawna. "
           "Streckade rutor: lediga tomter.", font=f_s, fill=C["mist"])
    d.text((8, ly + 34), "Schematisk skiss, 90 x 64 rutor, 10 px per ruta. Inte kartdata: husens exakta platser och interiörer ritas under bygget.", font=f_s, fill=C["steel"])
    img.save("docs/world/world-sketch.png")
    for name, (kind, pts) in ROUTES.items():
        print(f"{name:9} {kind:6} {length(pts):3} tiles")
    print({n: w * h for n, (_, _, w, h) in FIELDS.items()}, "field tiles")
    for t in TOWNS:
        print(t, [(n, w) for n, _, _, w in place(t)])


if __name__ == "__main__":
    main()
