"""Boss-stage things in the world (docs/ART-BIBLE.md sections 2 and 5, rows 89 to 96 of data/assets.csv): the steam jet's
emitter, the moving platform, the Undvik bait coin, the rolling floppy, the spam wall, Besserwissern's ruler, the swollen
capacitor and the arena lane. Each is a strip of 16x16 frames that the stage loads as `tile_st_<id>[_<anim>].png`
(docs/GDD-tech.md section 14, "Art"). Literal palette digits only, so they look the same in whatever area bakes them.
Budget: five colours per frame, ink counted.

How the stage uses each (so the frames join):
- the emitter sits in the floor row and is a floor tile with a vent in it; the 3-tile plume above it is code;
- a platform is `width` tiles wide and one tile high, built from l, m, r, so the middle piece repeats;
- the lane stands on the floor line, one tile per 16 px of its width, and adjacent tiles show different frames, so
  every frame ends with the same flame height at both edges;
- a spam wall segment is stacked two high and adjacent segments show different frames, so the top and the bottom row
  are the same in every frame.
"""
import math

from forge_art.awards import EDGE, LIKES, _mirror_in_place, squash
from forge_art.pix import Asset, Canvas

INK, DUSK, STEEL, MIST, PAPER = "0", "1", "2", "3", "4"
MAROON, RED, ORANGE, GOLD, NAVY, SKY = "7", "8", "9", "a", "d", "e"


# ------------------------------------------------------------------------------------------------ steam jet
def steam_jet(state: str, frame: int = 0) -> list[str]:
    """The emitter tile of the steam jet: a floor tile (lit rim, orange stripe, plate) with a louvred vent. Shut (`off`) the
    louvres are steel. Warning (`warn`, 2 frames) they glow orange and puffs of steam leak out over the rim. Blowing (`on`,
    4 frames) the vent is open, a column of steam pours out of it and the stem rises through the rim to meet the code's plume.
    Colours: 0 ink, 1 dusk, 3 mist, 9 orange, plus 2 steel (off) or 4 paper (warn, on)."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, DUSK)
    c.rect(0, 0, 15, 0, INK)
    c.rect(0, 1, 15, 2, MIST)
    c.rect(0, 3, 15, 3, ORANGE)
    c.rect(0, 15, 15, 15, INK)
    c.rect(3, 5, 12, 12, INK)                                           # the vent
    if state == "off":
        for y in (6, 8, 10):
            c.rect(4, y, 11, y, STEEL)
    elif state == "warn":
        for y in (6, 8, 10):
            c.rect(4, y, 11, y, ORANGE)
        if frame == 0:                                                  # a wisp
            c.rect(7, 1, 8, 2, PAPER)
        else:                                                           # a bigger puff
            c.rect(6, 0, 9, 2, PAPER)
            c.pts(PAPER, (5, 2), (10, 2))
    else:
        # steam pours out: the stem is 8 wide (x 4..11), paper at the core and mist at the edges; each frame the
        # edges breathe 1 px and the streaks inside the vent move down
        edge = (0, 1, 0, -1)[frame]
        c.rect(4 - edge, 0, 11 + edge, 4, MIST)
        c.rect(5, 0, 10, 4, PAPER)
        c.rect(4, 3, 11, 4, MIST)
        c.rect(4, 5, 11, 12, MIST)                                      # the vent is full of steam
        for k, x in enumerate((5, 7, 9)):                               # paper streaks rushing up it
            y = 6 + (k * 2 + frame * 2) % 7
            c.rect(x, y, x, min(y + 3, 12), PAPER)
        c.rect(3, 5, 3, 12, ORANGE)                                     # the glowing vent walls
        c.rect(12, 5, 12, 12, ORANGE)
    return c.rows()


# ------------------------------------------------------------------------------------------------ moving platform
def platform(part: str) -> list[str]:
    """One tile of a moving platform: a slab with a lit top and a sky stripe, and a gold cog turning under it. `part` is
    l (rounded left end), m (middle) or r (rounded right end); the cog is in the middle of every tile.
    Colours: 0 ink, 1 dusk, 3 mist, e sky, a gold."""
    c = Canvas(16, 16)
    x0 = 1 if part == "l" else 0
    x1 = 14 if part == "r" else 15
    c.rect(x0, 0, x1, 8, DUSK)
    c.rect(x0, 0, x1, 0, INK)
    c.rect(x0, 1, x1, 2, MIST)
    c.rect(x0, 3, x1, 3, SKY)
    # the cog: a gold disc, a hole and eight teeth, hanging below the slab
    c.ellipse(8, 11.5, 3.3, 3.3, GOLD)
    c.pts(GOLD, (4, 11), (4, 12), (11, 11), (11, 12), (7, 15), (8, 15))
    c.rect(7, 11, 8, 12, INK)
    c.outline(INK)
    return c.rows()


# ------------------------------------------------------------------------------------------------ Undvik coin
def _tint(frame: list[str], gleam: bool = False) -> list[str]:
    """The Likes thumbs-up turned over and painted the Undvik colours: red where it was gold, maroon for the cuff. The bait
    coin is the anti-Like, the same shape and size as the coin it hides among, so shape and colour both tell them apart."""
    out = [row.replace("a", RED).replace("9", MAROON).replace("4", RED) for row in frame[::-1]]
    if gleam:                                                           # light from the top left, on the fist
        out[5] = out[5][:6] + PAPER + PAPER + out[5][8:]
    return out


def undvik_coin() -> list[list[str]]:
    """The bait coin: a red thumbs-down, the Likes coin upside down. It turns through three quarters and an edge view like
    the Likes coin (Art Bible section 4). Colours: 0 ink, 8 red, 7 maroon, 4 paper."""
    base = _tint(LIKES, gleam=True)
    three_q = squash(base, [0, 1, 3, 4, 5, 6, 7, 9, 10])
    return [base, three_q, _tint(EDGE), _mirror_in_place(three_q)]


# ------------------------------------------------------------------------------------------------ floppy
def _rot(pts, ang, cx, cy):
    ca, sa = math.cos(ang), math.sin(ang)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]


def floppy(frame: int) -> list[str]:
    """The rolling floppy disk, a navy square that tumbles on its corners: a metal shutter on top, a paper label at the
    bottom and the notch, turned 0, 22, 45 and 67 degrees; the lowest point always touches the floor.
    Colours: 0 ink, d navy, e sky (the lit edge), 3 mist (the shutter), 4 paper (the label)."""
    ang = math.radians((0, 22.5, 45, 67.5)[frame])
    half = 4.6
    ext = half * (abs(math.cos(ang)) + abs(math.sin(ang)))
    cx, cy = 8.0, 15.9 - ext
    c = Canvas(16, 16)
    c.poly(_rot([(-half, -half), (half, -half), (half, half), (-half, half)], ang, cx, cy), NAVY)
    c.poly(_rot([(-half, -half), (half, -half), (half, -half + 1.2), (-half, -half + 1.2)], ang, cx, cy), SKY)
    c.poly(_rot([(-2.4, -half), (2.4, -half), (2.4, -1.4), (-2.4, -1.4)], ang, cx, cy), MIST)
    c.poly(_rot([(-1.6, -half + 0.6), (-0.4, -half + 0.6), (-0.4, -2.4), (-1.6, -2.4)], ang, cx, cy), INK)
    c.poly(_rot([(-3.2, 1.2), (3.2, 1.2), (3.2, half - 0.6), (-3.2, half - 0.6)], ang, cx, cy), PAPER)
    c.outline(INK)
    return c.rows()


# ------------------------------------------------------------------------------------------------ spam wall
def spam_wall(frame: int) -> list[str]:
    """One segment of the spam wall: a boxed envelope with a mist flap and a red banner whose paper dashes march 2 px to
    the left each frame. The outline is the same in every frame, so segments stack in any phase.
    Colours: 0 ink, 4 paper, 3 mist, 8 red."""
    c = Canvas(16, 16)
    c.rect(1, 0, 14, 15, INK)
    c.rect(2, 1, 13, 14, PAPER)
    c.line(2, 1, 7, 5, MIST)                                            # the flap
    c.line(13, 1, 8, 5, MIST)
    c.rect(2, 13, 13, 14, MIST)                                         # shade along the foot
    c.rect(2, 6, 13, 9, RED)                                            # the banner
    for k in range(4):                                                  # dashes with a period of 8 px
        x = 2 + (k * 4 - frame * 2) % 16
        for dx in range(3):
            c.px(2 + (x - 2 + dx) % 12, 7, PAPER)
            c.px(2 + (x - 2 + dx + 2) % 12, 8, PAPER)
    return c.rows()


# ------------------------------------------------------------------------------------------------ ruler
def ruler(frame: int) -> list[str]:
    """Besserwissern's thrown ruler, flying to the right: a gold rule with ink ticks along one edge, level on the first frame
    and turned a quarter on the second (the 2 frames at 12 a second read as a spin). Colours: 0 ink, a gold, 9 orange
    (the shade), 4 paper (the lit end)."""
    c = Canvas(16, 16)
    if frame == 0:
        c.rect(1, 6, 14, 9, GOLD)
        c.rect(1, 9, 14, 9, ORANGE)
        c.rect(1, 6, 2, 8, PAPER)
        for x in (4, 6, 8, 10, 12):
            c.px(x, 6, INK)
            if x % 4 == 0:
                c.px(x, 7, INK)
    else:
        c.poly([(4.5, 1.5), (6.5, 0.5), (14.5, 12.5), (12.5, 14.5)], GOLD)
        c.line(12, 14, 14, 12, ORANGE)
        c.line(4, 2, 6, 1, PAPER)
        for t in (0.3, 0.45, 0.6, 0.75):
            c.px(round(6 + 7 * t), round(2 + 10 * t), INK)
    c.outline(INK)
    return c.rows()


# ------------------------------------------------------------------------------------------------ capacitor
def capacitor(state: str, frame: int = 0) -> list[str]:
    """A swollen electrolytic capacitor on a platform, 12 wide and 16 tall: a navy can with a sky highlight and a mist
    stripe, and a domed top that bulges (more on the second frame, with a bead of orange leaking out). `popped` is the can
    with its top blown off, scorched, and smoke rising from it. Colours: 0 ink, d navy, e sky, 3 mist, 9 orange."""
    c = Canvas(16, 16)
    if state == "idle":
        bulge = frame
        c.rect(3, 6 - bulge, 12, 14, NAVY)
        c.rect(4, 3 - bulge, 11, 6 - bulge, MIST)                       # the swollen top
        c.rect(5, 2 - bulge, 10, 2 - bulge, MIST)
        c.pts(INK, (6, 4 - bulge), (7, 4 - bulge), (8, 3 - bulge), (9, 4 - bulge), (8, 5 - bulge))   # the scored vent
        c.rect(4, 7, 4, 13, SKY)
        c.rect(9, 7, 10, 13, MIST)
        c.pts(INK, (9, 9), (10, 9), (9, 11), (10, 11))
        if bulge:
            c.pts(ORANGE, (10, 2 - bulge), (11, 3 - bulge))
        if frame:                                                       # shaking: the whole can leans
            c.pts(".", (3, 14))
    else:
        c.rect(3, 8, 12, 14, NAVY)
        c.rect(4, 6, 11, 7, NAVY)
        c.rect(5, 6, 10, 7, INK)                                        # the open, scorched top
        c.pts(NAVY, (3, 7), (12, 7), (5, 5), (10, 5))                   # torn edges of the can
        c.pts(ORANGE, (6, 7), (9, 7))                                   # embers
        c.rect(4, 9, 4, 13, SKY)
        c.rect(9, 9, 10, 13, MIST)
        c.ellipse(7, 3.6, 2.2, 1.9, MIST)                               # smoke puffs
        c.ellipse(10, 2.2, 1.9, 1.6, MIST)
        c.ellipse(5.2, 1.6, 1.4, 1.2, MIST)
    c.outline(INK)
    return c.rows()


# ------------------------------------------------------------------------------------------------ lane
# Flame heights above the 3 px plate for each column (10 px from the floor line at most, the lane's box), both ends at 3 so
# any two frames meet.
BURN = [
    [3, 4, 5, 7, 5, 4, 5, 6, 7, 6, 4, 4, 5, 7, 5, 3],
    [3, 5, 7, 5, 4, 5, 6, 7, 6, 5, 4, 6, 7, 5, 4, 3],
]


def lane(state: str, frame: int = 0) -> list[str]:
    """One 16 px tile of the arena's floor lane, standing on the floor line (the bottom row is the floor): `idle` a dull
    plate; `spark` the plate glowing orange with gold sparks jumping off it; `burn` a strip of flames up to 10 px high with
    a gold core. Colours: 0 ink, 1 dusk, 9 orange, a gold, 8 red."""
    c = Canvas(16, 16)
    c.rect(0, 13, 15, 14, DUSK)
    c.rect(0, 15, 15, 15, INK)
    if state == "idle":
        c.rect(0, 13, 15, 13, STEEL)                                    # a dull lit edge
        c.pts(INK, (2, 14), (13, 14))                                   # two rivets
        return c.rows()
    if state == "spark":
        c.rect(0, 13, 15, 13, ORANGE)
        c.rect(0, 14, 15, 14, RED)
        pos = ([(2, 11), (6, 9), (9, 11), (13, 8)], [(4, 8), (7, 11), (11, 9), (14, 11)])[frame]
        for x, y in pos:
            c.px(x, y, GOLD)
        for x, y in ((3, 12), (8, 12), (12, 12)):
            c.px(x, y, ORANGE if frame else GOLD)
        return c.rows()
    heights = BURN[frame]
    c.rect(0, 14, 15, 14, RED)
    for x, h in enumerate(heights):
        top = 13 - h
        c.rect(x, top, x, 13, ORANGE)
        c.px(x, top, RED)
        core = h - 4
        if core > 0 and 0 < x < 15:
            c.rect(x, 13 - core, x, 13, GOLD)
    return c.rows()


ASSETS = [
    Asset("st_steam_jet", {"off": [steam_jet("off")], "warn": [steam_jet("warn", 0), steam_jet("warn", 1)],
                           "on": [steam_jet("on", f) for f in range(4)]}),
    Asset("st_moving_platform", {p: [platform(p)] for p in "lmr"}),
    Asset("st_undvik_coin", {"spin": undvik_coin()}),
    Asset("st_floppy", {"roll": [floppy(f) for f in range(4)]}),
    Asset("st_spam_wall", {"scroll": [spam_wall(f) for f in range(4)]}),
    Asset("st_ruler", {"fly": [ruler(0), ruler(1)]}),
    Asset("st_capacitor", {"idle": [capacitor("idle", 0), capacitor("idle", 1)], "popped": [capacitor("popped")]}),
    Asset("st_lane", {"idle": [lane("idle")], "spark": [lane("spark", 0), lane("spark", 1)],
                      "burn": [lane("burn", 0), lane("burn", 1)]}),
]
