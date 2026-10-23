"""The town ground of the world map (A5, docs/ART-BIBLE.md section 12.4, the mock-up `4-exteriors-three-towns.png`).

Each town paves its yard in a look of its own, so the player can tell where they are before the name is on the screen: Startsidan dusk
slabs with navy joints, Marknad brown cobbles with dark mortar, Fyndtrådar dusk slabs with forest joints and a lime corner, Stationära brown slabs with
dashed ink joints, Grafikkort dark bricks with orange vents, Kylning dark plates with sky bolts and pipe covers, Övriga ämnen dusk with
violet litter. The road and the fields outside the towns stay as they were. Each town is a strip of eight 16x16 tiles in `ts_ov_map.png`
(`GROUND_SLOTS`), six plain variants and two with a feature (a vent, a pipe cover, a navy square, a bit of litter), so a feature is one
tile in four. Every pattern is a function of the pixel's place modulo 16, so tiles meet without a seam, and the specks are seeded per
town and variant, so a re-render is the same picture. A tile holds at most five colours, ink counted (`forge.py` checks it).
"""
import random

from forge_art.pix import Canvas

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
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
    """Dusk slabs, navy joints in dashes, ink specks; one tile in eight has the plaza's navy square."""
    rng = _rng("S", v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, DUSK)
    _joints(c, NAVY)
    specks(c, rng, 4, INK, DUSK)
    if v == 7:
        for i in range(5, 11):
            c.px(i, 5, NAVY)
            c.px(i, 10, NAVY)
            c.px(5, i, NAVY)
            c.px(10, i, NAVY)
    return c.rows()


def marknad(v: int) -> list[str]:
    """Brown cobbles in running bond with ink mortar, a sand light on some bricks and a maroon one now and then."""
    rng = _rng("M", v)
    c = Canvas(16, 16)
    _bricks(c, BROWN, INK, rng, SAND, 0.55 if v in FEATURED else 0.35)
    specks(c, rng, 2, MAROON, BROWN)
    return c.rows()


def fyndtradar(v: int) -> list[str]:
    """Dusk slabs with forest joints and a lime corner, ink specks; the featured tiles carry a price tag (lime over forest)."""
    rng = _rng("F", v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, DUSK)
    _joints(c, FOREST)
    c.px(15, 15, LIME)
    specks(c, rng, 4, INK, DUSK)
    if v in FEATURED:
        x, y = (3, 4) if v == 6 else (8, 8)
        c.rect(x, y, x + 2, y, LIME)
        c.rect(x, y + 1, x + 2, y + 1, FOREST)
    return c.rows()


def stationara(v: int) -> list[str]:
    """Oak brick pavers in a basket weave (the physical forum, 23 Oct): blocks of 8 by 8, two bricks across beside two bricks down,
    brown joints, no specks. One brick of each tile is darker (brown), a different one on each variant."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "k")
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
    """Dark bricks with ink mortar and a steel light on some; the featured tiles have a vent, a row of five orange dots."""
    rng = _rng("G", v)
    c = Canvas(16, 16)
    _bricks(c, DUSK, INK, rng, STEEL, 0.3)
    if v in FEATURED:
        y = 1 if v == 6 else 9
        for x in range(2, 13, 2):
            c.px(x, y, ORANGE)
    return c.rows()


def kylning(v: int) -> list[str]:
    """Dark plates of 8x8 with ink grooves and a sky bolt in the corner of some; the featured tiles have a pipe cover (navy, a sky top)."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, DUSK)
    for i in range(16):
        c.px(7, i, INK)
        c.px(15, i, INK)
        c.px(i, 7, INK)
        c.px(i, 15, INK)
    bolts = (0b0101, 0b1010, 0b0011, 0b1100, 0b0110, 0b1001, 0b0001, 0b1000)[v]   # which of the four plates carry a bolt: a different set per variant
    for i, (x0, y0) in enumerate(((0, 0), (8, 0), (0, 8), (8, 8))):
        if bolts >> i & 1:
            c.px(x0 + 1, y0 + 1, SKY)
    if v in FEATURED:
        y = 5 if v == 6 else 9
        c.rect(2, y, 13, y + 3, INK)
        c.rect(3, y + 1, 12, y + 2, NAVY)
        c.rect(3, y + 1, 12, y + 1, SKY)
    return c.rows()


def ovriga(v: int) -> list[str]:
    """Dusk with ink specks and violet litter, two-pixel scraps and a paper one now and then; the featured tiles have more."""
    rng = _rng("O", v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, DUSK)
    specks(c, rng, 6, INK, DUSK)
    for _ in range(4 if v in FEATURED else 2):
        x, y = rng.randrange(1, 14), rng.randrange(1, 15)
        if c.get(x, y) == DUSK and c.get(x + 1, y) == DUSK:
            c.px(x, y, VIOLET)
            c.px(x + 1, y, VIOLET)
    if v in FEATURED:
        specks(c, rng, 1, PAPER, DUSK)
    return c.rows()


GROUND = {"S": startsidan, "M": marknad, "F": fyndtradar, "D": stationara, "G": grafikkort, "K": kylning, "O": ovriga}


def tiles() -> dict[int, list[str]]:
    """Slot -> tile for every town's strip."""
    out = {}
    for town, draw in GROUND.items():
        for v in range(VARIANTS):
            out[GROUND_SLOTS[town] + v] = draw(v)
    return out
