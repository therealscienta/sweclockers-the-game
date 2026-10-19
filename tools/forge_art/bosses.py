"""Boss sprites for the boss stages (docs/ART-BIBLE.md section 2, rows 69 to 72 of data/assets.csv).

32x32 (Stortrollet 48x48), six colours for the whole asset with the ink, facing LEFT: the mascot walks in from the left and the
stage mirrors a boss only when it turns right. The feet are on the bottom row (the stage anchors a boss bottom middle) and the
`idle` frames fill the hit box of `data/stage_boxes.csv` (28x30, 30x22, 30x28, 36x44): the S7 check holds the box to the union
of the idle silhouettes, outline included.
"""
from forge_art.pix import Asset, Canvas, paste, blank

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND = "0", "1", "2", "3", "4", "5", "6"
MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "7", "8", "9", "a", "b", "c", "d", "e", "f"


def _shear(rows, lean, floor=31):
    """Tilt the picture: row y moves lean * (floor - y) / floor pixels to the right (negative: to the left), feet fixed."""
    out = []
    for y, r in enumerate(rows):
        dx = round(lean * (floor - y) / floor)
        out.append(("." * dx + r)[:len(r)] if dx >= 0 else (r[-dx:] + "." * -dx))
    return out


def _shift(rows, dx, dy=0):
    return paste(blank(len(rows[0]), len(rows)), rows, dx, dy)


# ------------------------------------------------------------------------------------------------ boss_beige
def beige(mode="idle0"):
    """Beigetornet. Colours: 0 ink, 6 sand, 4 paper (the lit edges), 5 brown (the shade and the side panel), 2 steel (the
    drive bays, the grille, the fan), 8 red (the LEDs). A beige tower case seen from the front, its side panel on the
    right, two floppy-drive bays for angry eyes and a grille for teeth; the fan on the top is the weak point."""
    blink = mode == "idle1"
    tele = mode == "telegraph"
    ram = mode.startswith("ram")
    dazed = mode.startswith("dazed")
    hurt = mode == "hurt"
    c = Canvas(32, 32)
    body, light, shade = (PAPER, PAPER, SAND) if hurt else (SAND, PAPER, BROWN)
    c.rect(3, 7, 28, 29, body)                                    # the case
    c.rect(25, 7, 28, 29, shade)                                  # the side panel
    c.rect(25, 7, 25, 29, INK)                                    # its seam
    for y in (12, 16, 20):                                        # its vent slits
        c.rect(26, y, 27, y, INK)
    c.rect(3, 7, 24, 7, light)                                    # lit top and left edges
    c.rect(3, 7, 3, 29, light)
    c.rect(3, 29, 28, 29, shade)                                  # shaded foot rail
    c.rect(5, 30, 9, 30, shade)                                   # feet
    c.rect(19, 30, 23, 30, shade)
    c.rect(10, 4, 21, 6, body)                                    # the fan housing on the top
    c.rect(10, 4, 10, 6, light)
    c.rect(21, 4, 21, 6, shade)
    c.ellipse(16, 3.9, 6.2, 2.6, STEEL)                           # the fan grille seen from above
    if dazed:                                                      # the blades spin: a blur, then a slant
        if mode == "dazed0":
            c.rect(11, 3, 20, 4, PAPER)
            c.rect(13, 2, 18, 2, PAPER)
        else:
            c.line(12, 5, 15, 2, PAPER)
            c.line(17, 5, 20, 2, PAPER)
    else:                                                          # still: ink slots between the blades, a paper hub
        c.rect(11, 3, 14, 4, INK)
        c.rect(17, 3, 20, 4, INK)
        c.rect(15, 2, 16, 5, INK)
        c.rect(15, 3, 16, 4, PAPER)
    # drive-bay eyes
    for x0 in (5, 15):
        c.rect(x0, 11, x0 + 7, 16, STEEL)
        c.rect(x0 + 1, 12, x0 + 6, 15, INK)
    if hurt:                                                       # screwed shut: > <
        c.pts(RED, (6, 12), (7, 13), (8, 14), (7, 15), (6, 15), (9, 13), (10, 12))
        c.pts(RED, (21, 12), (20, 13), (19, 14), (20, 15), (21, 15), (18, 13), (17, 12))
    elif dazed:                                                    # crossed out, and one bay gone dim
        c.pts(RED, (6, 12), (7, 13), (8, 14), (9, 15), (9, 12), (8, 13), (7, 14), (6, 15))
        c.rect(17, 13, 20, 14, STEEL)
        c.pts(RED, (18, 13), (19, 14))
    elif tele:                                                     # lit from inside: the whole slot glows
        c.rect(6, 12, 11, 15, RED)
        c.rect(16, 12, 21, 15, RED)
    elif blink:
        c.rect(6, 14, 11, 14, RED)
        c.rect(16, 14, 21, 14, RED)
    else:
        c.rect(6, 13, 8, 14, RED)                                  # the pupils look left
        c.rect(16, 13, 18, 14, RED)
    c.line(5, 9, 11, 11, INK)                                      # angry brows, thick
    c.line(5, 10, 11, 12, INK)
    c.line(22, 9, 16, 11, INK)
    c.line(22, 10, 16, 12, INK)
    c.rect(13, 17, 14, 18, RED)                                    # the power LED between the eyes
    c.rect(6, 20, 21, 24, INK)                                     # the teeth
    for x in range(7, 21, 2):
        c.rect(x, 21, x, 23, STEEL)
    c.rect(5, 26, 22, 26, shade)                                   # the drive tray seam
    c.rect(20, 27, 22, 28, STEEL)                                  # the power button
    c.outline(INK)
    rows = c.rows()
    if tele:
        rows = _shear(rows, 2)
    elif ram:
        rows = _shear(rows, -3)
        for y in (13, 18, 23):                                     # speed streaks behind it
            rows = paste(rows, ["2222" if mode == "ram0" else "222"], 28, y)
    elif dazed:
        rows = _shear(rows, 1)
        for x, y in ((1, 5), (28, 3)):                             # the stars circling its head
            rows = paste(rows, [".4.", "444", ".4."], x, y)
    elif hurt:
        rows = _shear(rows, 2)
    return rows


# ------------------------------------------------------------------------------------------------ boss_gpu
# A card fan, 7x7: a mist ring round an ink well, three mist blades and a hub (h). Two phases of the pinwheel and a blur for
# the fast frames.
FAN_RING = ["..MMM..", ".M000M.", "M00000M", "M00000M", "M00000M", ".M000M.", "..MMM.."]
FAN_BLADES = {
    0: ["..B..", "..B..", ".BhB.", "B...B", "....."],
    1: ["B...B", ".B.B.", "..h..", "..B..", "..B.."],
    "blur": ["BBBBB", "BBBBB", "BBhBB", "BBBBB", "BBBBB"],
}


def _fan(c, x0, y0, phase, hub):
    """The fan whose top left is (x0, y0); `phase` None leaves the well empty."""
    for j, row in enumerate(FAN_RING):
        for i, ch in enumerate(row):
            if ch != ".":
                c.px(x0 + i, y0 + j, MIST if ch == "M" else INK)
    for j, row in enumerate(FAN_BLADES[phase] if phase is not None else ()):
        for i, ch in enumerate(row):
            if ch != ".":
                c.px(x0 + 1 + i, y0 + 1 + j, MIST if ch == "B" else hub)


def gpu(mode="idle0"):
    """GrillForce Ugn 9000. Colours: 0 ink, 1 dusk (the shroud), 3 mist (fans, I/O plate, steam), 9 orange (idle glow),
    8 red (hot) and e sky (throttled). A flat triple-fan graphics card on two stubby legs, the I/O plate toward the mascot.
    The fans are its eyes: heavy lidded and smug while it claims it is not hot, wide open under angry brows when it is, half
    shut and blue once it throttles. The LED strip and the heatsink slits glow in the same colour."""
    hot, thr, hurt = mode.startswith("hot"), mode.startswith("throttle"), mode == "hurt"
    n = int(mode[-1]) if mode[-1].isdigit() else 0
    glow = SKY if thr else RED if hot else ORANGE
    sag = 2 if thr else 0                                          # throttled: it slumps
    body = MIST if hurt else DUSK
    c = Canvas(32, 32)
    top = 11 + sag
    c.rect(1, top, 29, 26, body)                                   # the shroud
    c.rect(1, top, 3, 26, MIST)                                    # the I/O plate with its port slots
    for y in range(top + 3, 26, 4):
        c.rect(1, y, 2, y + 1, INK)
    c.rect(5, top + 1, 28, top + 1, glow)                          # the LED strip
    c.rect(5, 24, 28, 24, INK)                                     # the heatsink slits
    for x in range(5, 29):
        c.px(x, 25, glow if (x + (n if hot else 0)) % 2 == 0 else INK)
    c.rect(5, 26, 28, 26, INK)
    c.rect(5, 27, 9, 30, body)                                     # legs
    c.rect(21, 27, 25, 30, body)
    c.rect(10, 27, 20, 27, body)
    c.outline(INK)
    phase = {"idle0": 0, "idle1": 1, "hot0": 0, "hot1": "blur", "throttle0": 0, "throttle1": 0, "hurt": None}[mode]
    fy = 14 + sag
    for x0 in (5, 13, 21):
        _fan(c, x0, fy, phase, glow)
        if hurt:                                                   # crossed out
            c.pts(glow, (x0 + 1, fy + 1), (x0 + 2, fy + 2), (x0 + 3, fy + 3), (x0 + 4, fy + 4), (x0 + 5, fy + 5),
                  (x0 + 5, fy + 1), (x0 + 4, fy + 2), (x0 + 2, fy + 4), (x0 + 1, fy + 5))
        elif thr or not hot:                                       # the lid: shroud with an ink edge
            lid = 3 if thr else 2
            c.rect(x0, fy, x0 + 6, fy + lid - 1, DUSK)
            c.rect(x0, fy + lid, x0 + 6, fy + lid, INK)
    if hot:                                                        # angry brows, slanting down toward the middle
        c.pts(INK, (5, fy - 2), (6, fy - 2), (7, fy - 1), (8, fy - 1), (9, fy - 1),
              (27, fy - 2), (26, fy - 2), (25, fy - 1), (24, fy - 1), (23, fy - 1))
    steam = {"idle0": [(25, 6, 2.6)], "idle1": [(26, 6, 2.6), (24, 2, 1.8)],
             "hot0": [(21, 6, 3.0), (26, 3, 2.6)], "hot1": [(22, 5, 3.0), (25, 2, 2.8), (12, 6, 2.0)],
             "throttle0": [], "throttle1": [(26, 8, 1.8)], "hurt": [(9, 6, 2.6), (24, 5, 2.6)]}[mode]
    for cx, cy, r in steam:                                        # steam has no outline: it floats over the stage
        c.ellipse(cx + 0.5, cy + 0.5, r, r, MIST)
    if thr:                                                        # a bead of coolant on the I/O plate
        c.pts(SKY, (4, 13 + sag + n), (4, 14 + sag + n))
    return c.rows()


# ------------------------------------------------------------------------------------------------ boss_psu
def _cable(c, pts, plug):
    """A cable tentacle: a 2 px steel line through `pts` ending in a gold plug (x, y of the plug's top left)."""
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        c.line(x0, y0, x1, y1, STEEL)
        c.line(x0 + (0 if abs(x1 - x0) > abs(y1 - y0) else 1), y0 + (1 if abs(x1 - x0) > abs(y1 - y0) else 0),
               x1 + (0 if abs(x1 - x0) > abs(y1 - y0) else 1), y1 + (1 if abs(x1 - x0) > abs(y1 - y0) else 0), STEEL)
    c.rect(plug[0], plug[1], plug[0] + 2, plug[1] + 2, GOLD)


def psu(mode="idle0"):
    """Glödvolt 850. Colours: 0 ink, 1 dusk (the scorched casing), 2 steel (edges, grille, cables), 9 orange (glow, core),
    a gold (capacitor domes, plugs, sparks), 3 mist (smoke). A boxy power supply with one big fan-grille eye, a sooty vent
    for a mouth, three swollen capacitors on the top and cable tentacles. It stays calm: the eye is a slit until a lane is
    lit, a capacitor pops (vent) or the hatch is open (core)."""
    lane, vent, core, hurt = mode.startswith("lane"), mode.startswith("vent"), mode == "core", mode == "hurt"
    n = int(mode[-1]) if mode[-1].isdigit() else 0
    c = Canvas(32, 32)
    c.rect(6, 9, 25, 28, DUSK)                                     # the casing
    c.rect(6, 9, 25, 9, STEEL)                                     # lit top and left edges
    c.rect(6, 9, 6, 28, STEEL)
    c.poly([(19.5, 9), (25.5, 9), (25.5, 15.5), (23.5, 14), (21.5, 12.5)], INK)    # a scorch mark over the top right corner
    c.pts(ORANGE, (23, 12), (24, 14))                                                # embers in it
    c.poly([(6, 27), (10, 27), (9, 28.5), (6, 28.5)], INK)
    c.rect(8, 28, 11, 30, DUSK)                                    # feet
    c.rect(20, 28, 23, 30, DUSK)
    # the three swollen capacitors; the right one is the one that pops
    for i, cx in enumerate((9.5, 15.5, 21.5)):
        popped = vent and i == 2
        if popped:
            c.rect(int(cx) - 1, 8, int(cx) + 1, 8, INK)
            continue
        c.ellipse(cx + 0.5, 7.2, 2.3, 2.6, GOLD)
        c.rect(int(cx) - 1, 8, int(cx) + 1, 8, STEEL)
    # the eye: a fan grille of two rings round a pupil
    ex, ey = 15, 18
    lit = lane or core
    c.ellipse(ex + 0.5, ey + 0.5, 5.4, 5.4, STEEL)
    c.ellipse(ex + 0.5, ey + 0.5, 4.3, 4.3, INK)
    c.ellipse(ex + 0.5, ey + 0.5, 3.0, 3.0, ORANGE if lit else STEEL)
    c.ellipse(ex + 0.5, ey + 0.5, 1.7, 1.7, GOLD if lit else INK)
    if hurt:
        c.pts(ORANGE, (ex - 2, ey - 2), (ex - 1, ey - 1), (ex, ey), (ex + 1, ey + 1), (ex + 2, ey + 2),
              (ex + 2, ey - 2), (ex + 1, ey - 1), (ex - 1, ey + 1), (ex - 2, ey + 2))
    # the mouth, or the open hatch
    if core:
        c.rect(8, 24, 23, 27, INK)
        c.rect(9, 25, 22, 26, ORANGE)
        c.rect(12, 25, 19, 26, GOLD)
    else:
        c.rect(9, 24, 22, 26, INK)
        for x in range(10, 22, 2):
            c.rect(x, 25, x, 26, STEEL)
    # cable tentacles
    sway = n if mode.startswith("idle") else 0
    if lane:
        _cable(c, [(6, 14), (3, 18), (2, 26)], (0, 27))
        _cable(c, [(25, 15), (28, 21), (29, 27)], (28, 27))
    elif core or hurt:
        _cable(c, [(6, 16), (3, 21), (2, 25)], (1, 26))
        _cable(c, [(25, 16), (28, 21), (29, 25)], (28, 26))
    else:
        _cable(c, [(6, 13), (3, 11 + sway), (1, 8 + sway)], (0, 5 + sway))
        _cable(c, [(6, 21), (3, 24), (1, 27 - sway)], (0, 27 - sway))
        _cable(c, [(25, 14), (28, 11 - sway), (30, 8 - sway)], (29, 5 - sway))
    c.outline(INK)
    if lane:                                                       # the lane is lit: an orange glow, sparks at the plugs
        c.rect(6, 29, 25, 29, ORANGE)
        c.pts(GOLD, *([(1, 25), (4, 28), (30, 26)] if n == 0 else [(3, 25), (0, 29), (29, 24)]))
    smoke = {"idle0": [(23, 2, 2.4)], "idle1": [(24, 1.5, 2.4)], "lane0": [(23, 2, 2.4)], "lane1": [(24, 1.5, 2.4)],
             "vent0": [(21, 5, 2.8), (24, 2, 2.4)], "vent1": [(21, 3.5, 3.0), (25, 1.5, 2.2), (17, 1.5, 1.8)],
             "core": [(8, 2.5, 2.2)], "hurt": [(23, 2, 2.4)]}[mode]
    for sx, sy, r in smoke:
        c.ellipse(sx + 0.5, sy + 0.5, r, r, MIST)
    return c.rows()


ASSETS = [
    Asset("boss_beige", {"idle": [beige("idle0"), beige("idle1")], "telegraph": [beige("telegraph")],
                         "ram": [beige("ram0"), beige("ram1")], "dazed": [beige("dazed0"), beige("dazed1")],
                         "hurt": [beige("hurt")]}),
    Asset("boss_gpu", {"idle": [gpu("idle0"), gpu("idle1")], "hot": [gpu("hot0"), gpu("hot1")],
                       "throttle": [gpu("throttle0"), gpu("throttle1")], "hurt": [gpu("hurt")]}),
    Asset("boss_psu", {"idle": [psu("idle0"), psu("idle1")], "lane": [psu("lane0"), psu("lane1")],
                       "vent": [psu("vent0"), psu("vent1")], "core": [psu("core")], "hurt": [psu("hurt")]}),
]
