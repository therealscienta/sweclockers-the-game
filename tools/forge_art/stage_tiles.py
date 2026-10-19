"""Boss-stage tiles and the four stage tilesets (docs/ART-BIBLE.md sections 2 and 5, rows 84 to 88 and 101 to 104 of
data/assets.csv).

The ground, the one-way plates, the spike, the checkpoint and the exit are drawn once in slot letters (the same F S W R A H
as the overworld, baked per area) and written twice: as the tile strips `tile_st_*.png` baked for Startsidan, which the stage
reads second, and into slots 0 to 25 of the four 256x48 stage tilesets `ts_st_beige`, `ts_st_gpu`, `ts_st_psu` and
`ts_st_troll`, baked for D, G, K and O, which it reads first. Each tileset draws the ground with its own plate pattern and
a stripe in the stage's accent (the backdrop's band: sand, orange, gold, violet).

Stage slots (Art Bible section 5): 0-15 ground by mask (N 1, E 2, S 4, W 8, set when that neighbour is ground), 16-18 one-way
plate (left end, middle, right end), 19 spike, 20-23 checkpoint (idle 2 frames, active 2), 24-25 exit (shut, open). Slots
26 to 47 are left transparent: the hazards are strips of their own and nothing reads the decor slots.
Budget: five colours per cell, ink counted.
"""
from forge_art.pix import Asset, Canvas, blank
from forge_art.tiles import ARROW_R, TEXT

N, E, S, W = 1, 2, 4, 8


# ------------------------------------------------------------------------------------------------ ground
def _plate(c, motif, acc):
    """The plate pattern inside a ground cell. S is the dusk plate, F its shade, A or `acc` the stage accent."""
    if motif == "beige":                       # a drive bay: a slot with a lit lip, a rivet at each end
        c.rect(2, 6, 13, 8, "F")
        c.rect(2, 9, 13, 9, "R")
        c.pts(acc, (2, 11), (13, 11))
    elif motif == "gpu":                       # heatsink fins: vertical slits with a lit edge
        for x in (3, 6, 9, 12):
            c.rect(x, 4, x, 11, "F")
            c.rect(x + 1, 4, x + 1, 11, "R")
    elif motif == "psu":                       # scorched casing: a crack with embers in it and a patch of soot
        c.pts("F", (2, 4), (3, 4), (3, 5), (4, 5), (4, 6), (5, 6), (5, 7), (6, 7), (7, 8), (8, 8), (8, 9), (9, 9),
              (10, 10), (11, 10), (11, 11), (12, 11))
        c.pts(acc, (4, 4), (7, 7), (10, 9))
        c.rect(10, 4, 13, 5, "F")
        c.rect(11, 6, 12, 6, "F")
    elif motif == "troll":                     # a forum quote box: a bar down the left and two lines of text
        c.rect(3, 3, 3, 12, acc)
        c.rect(5, 5, 12, 5, "F")
        c.rect(5, 8, 10, 8, "F")
        c.rect(5, 11, 12, 11, "F")
    else:                                      # plain plate: four rivets
        c.pts(acc, (3, 3), (12, 3), (3, 12), (12, 12))


def ground(mask: int, motif: str = "plain", acc: str = "A") -> list[str]:
    """One ground tile: a dusk plate (S) with a pattern, an ink edge on every open side, a lit rim (R) inside the top and left
    edges, a shade (F) inside the right and bottom ones and an accent stripe under the top rim."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "S")
    _plate(c, motif, acc)
    if mask & S:
        c.rect(0, 15, 15, 15, "F")             # the plate seam
    else:
        c.rect(0, 13, 15, 13, "F")             # an open underside: shade, then the ink
        c.rect(0, 14, 15, 15, "0")
    if mask & E:
        c.rect(15, 0, 15, 15, "F")
    else:
        c.rect(14, 0, 14, 15, "F")
        c.rect(15, 0, 15, 15, "0")
    if not mask & W:
        c.rect(1, 0, 1, 15, "R")
        c.rect(0, 0, 0, 15, "0")
    if not mask & N:
        c.rect(0, 1, 15, 2, "R")
        c.rect(0, 3, 15, 3, acc)
        c.rect(0, 0, 15, 0, "0")
    return c.rows()


# ------------------------------------------------------------------------------------------------ one-way plates
def oneway(part: str, acc: str = "A") -> list[str]:
    """A thin riveted plate in the top five rows of its cell. `part` is l (left end), m (middle) or r (right end)."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 4, "S")
    c.rect(0, 0, 15, 0, "0")
    c.rect(0, 1, 15, 1, "R")
    c.rect(0, 3, 15, 3, "F")
    c.rect(0, 4, 15, 4, "0")
    c.pts(acc, (3, 2), (12, 2))
    if part == "l":                            # a rounded left end
        c.rect(0, 0, 1, 4, ".")
        c.rect(2, 0, 2, 4, "0")
        c.rect(3, 1, 3, 1, "R")
    if part == "r":
        c.rect(14, 0, 15, 4, ".")
        c.rect(13, 0, 13, 4, "0")
    return c.rows()


# ------------------------------------------------------------------------------------------------ spike
def spike() -> list[str]:
    """A floor spike strip: four tall teeth with red tips, ink round them so they read on the steel wall, on an ink base with
    a steel top. Colours: 0 ink, 4 paper (the lit side), 3 mist, 8 red, 2 steel."""
    c = Canvas(16, 16)
    for i in range(4):
        x0 = 4 * i
        c.poly([(x0 + 0.5, 13), (x0 + 3.5, 13), (x0 + 2.0, 3.0)], "3")
        c.poly([(x0 + 0.5, 13), (x0 + 2.0, 13), (x0 + 2.0, 3.0)], "4")
        c.pts("8", (x0 + 1, 5), (x0 + 2, 5), (x0 + 1, 6), (x0 + 2, 6), (x0 + 1, 7), (x0 + 2, 7))
    c.outline("0")
    c.rect(0, 13, 15, 15, "0")
    c.rect(0, 13, 15, 13, "2")
    return c.rows()


# ------------------------------------------------------------------------------------------------ checkpoint
FLAG = ["#######..", "#########", "#########", "#########", "#########", "#########", "###..####", "##....###", "#......##"]


def checkpoint(active: bool, frame: int) -> list[str]:
    """A bookmark flag on a post. Idle it is steel and droops; active it is gold and waves. Colours: 0 ink, 3 mist (the
    post and the flag's lit edge), 2 steel, a gold, 4 paper."""
    c = Canvas(16, 16)
    c.rect(2, 1, 3, 15, "0")                                # the post
    c.rect(2, 2, 2, 15, "3")
    c.rect(0, 14, 7, 15, "0")                               # its base
    c.rect(1, 14, 6, 14, "2")
    c.pts("a" if active else "3", (2, 0), (3, 0))            # the finial
    fill, lit = ("a", "4") if active else ("2", "3")
    for j, row in enumerate(FLAG):
        if active:                                          # the cloth ripples
            shift = [0, 1, 1, 0, 0, 1, 1, 0, 0][(j + 3 * frame) % 9]
        else:                                               # idle: the tail swings
            shift = 1 if frame and j >= 6 else 0
        for i, ch in enumerate(row):
            if ch == "#":
                c.px(4 + i + shift, 2 + j, fill)
    for j in range(6):                                      # the lit left edge
        c.px(4, 2 + j, lit)
    c.outline("0")
    return c.rows()


# ------------------------------------------------------------------------------------------------ exit
def exit_door(open_: bool, acc: str = "A") -> list[str]:
    """The exit, a link door in the ground. Shut it is a grey gate under a red light; open its rim glows in the accent
    and the link arrow and underlined text are lit. Colours: 0 ink, 2 steel, 3 mist, 8 red, R rim, A accent, 4 paper."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 15, "R" if open_ else "2")
    c.rect(2, 2, 13, 15, "0")
    if open_:
        c.rect(1, 1, 14, 1, acc)
        c.rect(1, 1, 1, 15, acc)
        c.rect(14, 1, 14, 15, acc)
        c.stamp(ARROW_R, 4, 3)
        c.stamp(TEXT, 4, 9)
        c.rect(4, 13, 10, 13, acc)
    else:
        for y in (4, 7, 10, 13):                            # a gate of bars
            c.rect(3, y, 12, y, "2")
        c.rect(3, 4, 3, 13, "2")
        c.rect(12, 4, 12, 13, "2")
        c.rect(7, 2, 8, 3, "8")                              # the red light
    return c.rows()


# ------------------------------------------------------------------------------------------------ assets
def _cells(motif: str, acc: str) -> list[list[str]]:
    frames = [ground(m, motif, acc) for m in range(16)]
    frames += [oneway(p, acc) for p in "lmr"]
    frames.append(spike())
    frames += [checkpoint(False, 0), checkpoint(False, 1), checkpoint(True, 0), checkpoint(True, 1)]
    frames += [exit_door(False), exit_door(True, acc)]
    return frames + [blank(16, 16)] * (48 - len(frames))


ASSETS = [
    Asset("st_ground", {"auto": [ground(m) for m in range(16)]}),
    Asset("st_oneway", {"l": [oneway("l")], "m": [oneway("m")], "r": [oneway("r")]}),
    Asset("st_spike", {"idle": [spike()]}),
    Asset("st_checkpoint", {"idle": [checkpoint(False, 0), checkpoint(False, 1)],
                            "active": [checkpoint(True, 0), checkpoint(True, 1)]}),
    Asset("st_exit", {"idle": [exit_door(False), exit_door(True)]}),
    Asset("st_beige", {"tiles": _cells("beige", "A")}),
    Asset("st_gpu", {"tiles": _cells("gpu", "A")}),
    Asset("st_psu", {"tiles": _cells("psu", "a")}),
    Asset("st_troll", {"tiles": _cells("troll", "A")}),
]
