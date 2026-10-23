"""The town ground of the world map (A5, docs/ART-BIBLE.md section 12.4; redrawn for the physical forum, 23 Oct, section 12.9).

Each town paves its yard in a material of its own, so the player can tell where they are before the name is on the screen: Startsidan
cream slabs with a navy inlay now and then, Marknad ochre herringbone brick, Fyndtrådar a cloud and mist checker, Stationära an oak basket
weave, Grafikkort dark asphalt with heat vents, Kylning bevelled teal tiles, Övriga ämnen old plum flagstones with moss in the joints.
None is grey, so a town never reads as the road. Each town is a strip of eight 16x16 tiles in `ts_ov_map.png` (`GROUND_SLOTS`), six
plain variants and two with a feature (an inlay, a dropped price tag, a sale sticker, a vent, frost, more litter), so a feature is one
tile in four. Every pattern is a function of the pixel's place modulo 16 and the same on every variant of a town, so tiles meet without
a seam, and the specks are seeded per town and variant, so a re-render is the same picture. A tile holds at most five colours, ink
counted (`forge.py` checks it), and the colour that most of a town's first tile is decides the shade a shadow on it takes
(`CastShadow.shade_on`; `check_shadows.gd` holds the table).
"""
import random

from forge_art.pix import Canvas

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
SLATE, CLOUD, OAK, CREAM, OCHRE, LEAF, TEAL, AQUA, ICE, PLUM, LILAC = "gikln" "pqrtuv"
VARIANTS = 8
FEATURED = (6, 7)   # the variants that carry the town's feature
# The first slot of each town's strip in `ts_ov_map.png` (rows 16 and 17 of the sheet, from slot 256).
GROUND_SLOTS = {"S": 256, "M": 264, "F": 272, "D": 280, "G": 288, "K": 296, "O": 304}


def _rng(town: str, variant: int) -> random.Random:
    return random.Random(f"ground:{town}:{variant}")


def specks(c: Canvas, rng: random.Random, n: int, col: str, on: str) -> None:
    """`n` single pixels of `col`, only on pixels that are `on` now, so a speck never breaks a joint or a feature."""
    placed = tries = 0
    while placed < n and tries < 200:
        tries += 1
        x, y = rng.randrange(16), rng.randrange(16)
        if c.get(x, y) == on:
            c.px(x, y, col)
            placed += 1


def _joints(c: Canvas, col: str, dash: int = 2, period: int = 4) -> None:
    """A dashed joint along the right and the bottom edge of the tile, so a slab reads as a slab and the dashes continue into the next tile."""
    for i in range(16):
        if i % period < dash:
            c.px(15, i, col)
            c.px(i, 15, col)


def _bricks(c: Canvas, brick: str, mortar: str, rng: random.Random, light: str | None = None, light_odds: float = 0.4) -> None:
    """Running-bond bricks 8 wide and 4 tall: a mortar line under every brick row and between bricks, the rows shifted by half a brick."""
    for y in range(16):
        row, ry = y // 4, y % 4
        for x in range(16):
            bx = (x + (4 if row % 2 else 0)) % 8
            if ry == 3 or bx == 7:
                c.px(x, y, mortar)
            else:
                c.px(x, y, brick)
    if light:
        for row in range(4):
            for bx0 in range(0, 16, 8):
                if rng.random() < light_odds:
                    x = (bx0 + (4 if row % 2 else 0)) % 16
                    c.px(x, row * 4, light)


def startsidan(v: int) -> list[str]:
    """The forum's square (the physical forum, 23 Oct): cream slabs of 8 by 8 in staggered rows, sand joints, a paper glint on each slab's
    top left corner and a worn sand speck or two. The featured tiles carry an inlay of the forum's blue: a navy diamond round a sky eye."""
    rng = _rng("S", v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, CREAM)
    for y0, joints in ((0, (7, 15)), (8, (3, 11))):
        c.rect(0, y0 + 7, 15, y0 + 7, SAND)
        for x in joints:
            c.rect(x, y0, x, y0 + 6, SAND)
            c.px((x + 1) % 16, y0, PAPER)
    specks(c, rng, 2, SAND, CREAM)
    if v in FEATURED:
        cx, cy = (11, 3) if v == 6 else (7, 11)
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                if abs(dx) + abs(dy) <= 2:
                    c.px(cx + dx, cy + dy, NAVY)
        c.px(cx, cy, SKY)
    return c.rows()


# The herringbone of Marknad: bricks of 2 by 1 units of 4 px, a lying brick at (u, u) and a standing one under it at (u, u + 1), for u
# from 0 to 3; modulo 4 units (16 px) they cover every cell once, so the pattern wraps at the tile's edge.
HERRING = [((u, u), (u + 1, u)) for u in range(4)] + [((u, u + 1), (u, u + 2)) for u in range(4)]


def marknad(v: int) -> list[str]:
    """The market square: ochre brick in a herringbone (lying and standing bricks of 8 by 4 px), brown joints on each brick's right and
    foot, a gold top light on a couple of bricks a tile; the featured tiles have a dropped price tag (paper with an ink hole)."""
    rng = _rng("M", v)
    c = Canvas(16, 16)
    lit = rng.sample(range(8), 2)
    for n, cells in enumerate(HERRING):
        xs = [4 * (cx % 4) for cx, _ in cells]
        ys = [4 * (cy % 4) for _, cy in cells]
        lying = cells[0][1] == cells[1][1]
        for (cx, cy) in cells:
            c.rect(4 * (cx % 4), 4 * (cy % 4), 4 * (cx % 4) + 3, 4 * (cy % 4) + 3, OCHRE)
        x0, y0 = 4 * (cells[0][0] % 4), 4 * (cells[0][1] % 4)
        if lying:                                        # the joints: the brick's right end and its foot
            c.rect(x0, y0 + 3, x0 + 3, y0 + 3, BROWN)
            x1 = 4 * (cells[1][0] % 4)
            c.rect(x1, y0 + 3, x1 + 3, y0 + 3, BROWN)
            c.rect(x1 + 3, y0, x1 + 3, y0 + 3, BROWN)
            if n in lit:
                c.rect(x0, y0, x0 + 1, y0, GOLD)
        else:
            y1 = 4 * (cells[1][1] % 4)
            c.rect(x0 + 3, y0, x0 + 3, y0 + 3, BROWN)
            c.rect(x0 + 3, y1, x0 + 3, y1 + 3, BROWN)
            c.rect(x0, y1 + 3, x0 + 3, y1 + 3, BROWN)
            if n in lit:
                c.rect(x0, y0, x0, y0 + 1, GOLD)
    if v in FEATURED:
        x, y = (4, 5) if v == 6 else (9, 9)
        c.rect(x, y, x + 3, y + 2, INK)
        c.rect(x, y, x + 2, y + 1, PAPER)
        c.px(x, y, INK)
    return c.rows()


def fyndtradar(v: int) -> list[str]:
    """The arcade's floor: a checker of cloud and mist squares of 8 by 8 with a scuff or two of steel and a worn mist speck on the cloud;
    the featured tiles have a sale sticker (lime with a forest edge) stuck on the floor."""
    rng = _rng("F", v)
    c = Canvas(16, 16)
    for y in range(16):
        for x in range(16):
            c.px(x, y, CLOUD if (x // 8 + y // 8) % 2 == 0 else MIST)
    specks(c, rng, 2, STEEL, CLOUD)                         # the scuffs keep mist the most of a tile, so a shadow on it is steel
    specks(c, rng, 1, MIST, CLOUD)
    if v in FEATURED:
        x, y = (3, 10) if v == 6 else (10, 3)
        c.rect(x, y, x + 3, y + 2, FOREST)
        c.rect(x, y, x + 2, y + 1, LIME)
    return c.rows()


def stationara(v: int) -> list[str]:
    """Oak brick pavers in a basket weave (the physical forum, 23 Oct): blocks of 8 by 8, two bricks across beside two bricks down,
    brown joints, no specks. One brick of each tile is darker (brown), a different one on each variant."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, OAK)
    for by in (0, 8):
        for bx in (0, 8):
            across = ((bx + by) // 8) % 2 == 0
            for i in (0, 4):
                if across:                               # two bricks lying across: a joint under each
                    c.rect(bx, by + i + 3, bx + 7, by + i + 3, BROWN)
                    c.rect(bx + 7, by + i, bx + 7, by + i + 2, BROWN)
                else:                                    # two bricks standing: a joint right of each
                    c.rect(bx + i + 3, by, bx + i + 3, by + 7, BROWN)
                    c.rect(bx + i, by + 7, bx + i + 2, by + 7, BROWN)
    bx, by, i = ((0, 0, 0), (8, 0, 4), (0, 8, 4), (8, 8, 0), (0, 0, 4), (8, 8, 4), (8, 0, 0), (0, 8, 0))[v]
    across = ((bx + by) // 8) % 2 == 0                 # one brick of each tile a shade darker, a different one on each variant
    if across:
        c.rect(bx, by + i, bx + 6, by + i + 2, BROWN)
    else:
        c.rect(bx + i, by, bx + i + 2, by + 6, BROWN)
    return c.rows()


def grafikkort(v: int) -> list[str]:
    """The lab yard: dark asphalt (dusk with slate grit and ink pits), every speck seeded; the featured tiles have a vent in the ground,
    an ink grate with steel bars over the orange glow of the heat under it."""
    rng = _rng("G", v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, DUSK)
    specks(c, rng, 10, SLATE, DUSK)
    specks(c, rng, 5, INK, DUSK)
    if v in FEATURED:
        x, y = (3, 4) if v == 6 else (7, 9)
        c.rect(x, y, x + 6, y + 4, INK)
        for gx in range(x + 1, x + 6, 2):
            c.rect(gx, y + 1, gx, y + 3, ORANGE)
        c.rect(x + 1, y + 1, x + 5, y + 1, STEEL)
    return c.rows()


def kylning(v: int) -> list[str]:
    """The cold yard: teal tiles of 8 by 8, bevelled (an aqua top and left edge, a slate grout on the right and the foot); a few tiles
    have a hairline crack (slate) and the featured ones a patch of frost (ice) in a corner."""
    c = Canvas(16, 16)
    for y0 in (0, 8):
        for x0 in (0, 8):
            c.rect(x0, y0, x0 + 7, y0 + 7, TEAL)
            c.rect(x0, y0, x0 + 6, y0, AQUA)
            c.rect(x0, y0, x0, y0 + 6, AQUA)
            c.rect(x0 + 7, y0, x0 + 7, y0 + 7, SLATE)
            c.rect(x0, y0 + 7, x0 + 7, y0 + 7, SLATE)
    x0, y0 = ((0, 0), (8, 0), (8, 8), (0, 8))[v % 4]   # a crack on a different plate or spot on each variant
    cx, cy = x0 + 2 + 2 * (v // 4), y0 + 2 + v // 4
    c.pts(SLATE, (cx, cy), (cx + 1, cy + 1), (cx + 1, cy + 2), (cx + 2, cy + 3))
    if v in FEATURED:
        x0, y0 = (8, 0) if v == 6 else (0, 8)
        c.pts(ICE, (x0 + 1, y0 + 1), (x0 + 2, y0 + 1), (x0 + 3, y0 + 1), (x0 + 1, y0 + 2), (x0 + 2, y0 + 2), (x0 + 1, y0 + 3))
    return c.rows()


# The flagstones of Övriga ämnen: a Voronoi of six stones that wraps at 16, the same on every variant, so the joints run on into the
# next tile whatever variant it is.
STONES = ((3, 3), (11, 2), (7, 9), (14, 11), (2, 13), (10, 14))


def _stone(x: int, y: int) -> int:
    """The stone a pixel belongs to: the nearest seed on the torus of 16."""
    best = []
    for n, (sx, sy) in enumerate(STONES):
        dx, dy = min(abs(x - sx), 16 - abs(x - sx)), min(abs(y - sy), 16 - abs(y - sy))
        best.append((dx * dx + dy * dy, n))
    return min(best)[1]


def ovriga(v: int) -> list[str]:
    """The den's yard: old plum flagstones (a wrapped Voronoi of six) with ink joints, a violet light on a few edges, moss (leaf) in
    the joints here and there and a lilac scrap of a note; the featured tiles have more scraps."""
    rng = _rng("O", v)
    c = Canvas(16, 16)
    for y in range(16):                                    # a joint where the stone to the right or below is another
        for x in range(16):
            n = _stone(x, y)
            c.px(x, y, INK if _stone((x + 1) % 16, y) != n or _stone(x, (y + 1) % 16) != n else PLUM)
    for y in range(16):                                    # the lit edge: a plum pixel with ink above and to its left
        for x in range(16):
            if c.get(x, y) == PLUM and c.get(x, (y - 1) % 16) == INK and (x + y) % 3 == 0:
                c.px(x, y, VIOLET)
    joints = [(x, y) for y in range(16) for x in range(16) if c.get(x, y) == INK]
    for x, y in rng.sample(joints, 4):
        c.px(x, y, LEAF)
    for _ in range(3 if v in FEATURED else 1):
        x, y = rng.randrange(1, 14), rng.randrange(1, 15)
        if c.get(x, y) == PLUM and c.get(x + 1, y) == PLUM:
            c.px(x, y, LILAC)
            c.px(x + 1, y, LILAC)
    return c.rows()


GROUND = {"S": startsidan, "M": marknad, "F": fyndtradar, "D": stationara, "G": grafikkort, "K": kylning, "O": ovriga}


def tiles() -> dict[int, list[str]]:
    """Slot -> tile for every town's strip."""
    out = {}
    for town, draw in GROUND.items():
        for v in range(VARIANTS):
            out[GROUND_SLOTS[town] + v] = draw(v)
    return out
