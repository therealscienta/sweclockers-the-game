"""The town ground of the world map (A5, docs/ART-BIBLE.md section 12.4; redrawn for the sci-fi map, 23 Oct, section 12.9).

Each town paves its yard in the floor of its look (`map_looks.py`), so the player can tell where they are before the name is on the
screen: Startsidan white tiles with aqua light nodes, Marknad a herringbone of brick at night with puddles, Fyndtrådar a station's mist
deck plates, Stationära a motherboard, Grafikkort slate diamond plate, Kylning the pewter dust of an ice moon, Övriga ämnen black with a
plum grid of light. Each town is a strip of eight 16x16 tiles in `ts_ov_map.png` (`GROUND_SLOTS`), six plain variants and two with a
feature (a holo pad, a puddle, a lime guide, a chip, a warning light, a crater, a lit diamond), so a feature is one tile in four. Every
pattern is a function of the pixel's place modulo 16 and the same on every variant of a town, so tiles meet without a seam, and the
specks are seeded per town and variant, so a re-render is the same picture. A tile holds at most five colours, ink counted (`forge.py`
checks it), and the colour that most of a town's first tile is decides the shade a shadow on it takes (`CastShadow.shade_on`;
`check_shadows.gd` holds the table).
"""
import random

from forge_art.pix import Canvas

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, OCHRE, PINE, LEAF, TEAL, AQUA, ICE, PLUM, LILAC = "ghijkln" "opqrtuv"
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


def _grid(c: Canvas, base: str, line: str, node: str, nodes: dict[tuple[int, int], str] | None = None) -> None:
    """A floor of 8 by 8 panels: `base` with a `line` on each panel's top and left and a `node` of light where the lines cross; `nodes`
    gives some crossings another colour."""
    c.rect(0, 0, 15, 15, base)
    for k in (0, 8):
        c.rect(0, k, 15, k, line)
        c.rect(k, 0, k, 15, line)
    for x in (0, 8):
        for y in (0, 8):
            c.px(x, y, (nodes or {}).get((x, y), node))


CROSSINGS = ((0, 0), (8, 0), (0, 8), (8, 8))


def startsidan(v: int) -> list[str]:
    """The white hologram city: paper tiles of 8 by 8 with cloud joints and an aqua node of light where they cross; on each plain
    variant one node is dimmed to teal (a different one, and a mist scuff on two), and the featured tiles have a holo pad, an aqua
    ring round a paper core."""
    rng = _rng("S", v)
    c = Canvas(16, 16)
    _grid(c, PAPER, CLOUD, AQUA, {CROSSINGS[v % 4]: TEAL} if v not in FEATURED else None)
    if v in (4, 5):
        specks(c, rng, 2, MIST, PAPER)
    if v in FEATURED:
        cx, cy = (12, 4) if v == 6 else (4, 12)
        c.ellipse(cx, cy, 3.5, 2.2, AQUA)
        c.ellipse(cx, cy, 2.2, 1.2, PAPER)
    return c.rows()


# The herringbone of Marknad: bricks of 2 by 1 units of 4 px, a lying brick at (u, u) and a standing one under it at (u, u + 1), for u
# from 0 to 3; modulo 4 units (16 px) they cover every cell once, so the pattern wraps at the tile's edge.
HERRING = [((u, u), (u + 1, u)) for u in range(4)] + [((u, u + 1), (u, u + 2)) for u in range(4)]


def marknad(v: int) -> list[str]:
    """The market square at night: brown brick in a herringbone (lying and standing bricks of 8 by 4 px), walnut joints on each brick's
    right and foot, the glow of the neon (oak) on the top of a couple of bricks a tile; the featured tiles have a puddle, navy with the
    sky of a neon sign in it."""
    rng = _rng("M", v)
    c = Canvas(16, 16)
    lit = rng.sample(range(8), 2)
    for n, cells in enumerate(HERRING):
        lying = cells[0][1] == cells[1][1]
        for (cx, cy) in cells:
            c.rect(4 * (cx % 4), 4 * (cy % 4), 4 * (cx % 4) + 3, 4 * (cy % 4) + 3, BROWN)
        x0, y0 = 4 * (cells[0][0] % 4), 4 * (cells[0][1] % 4)
        if lying:                                        # the joints: the brick's right end and its foot
            c.rect(x0, y0 + 3, x0 + 3, y0 + 3, WALNUT)
            x1 = 4 * (cells[1][0] % 4)
            c.rect(x1, y0 + 3, x1 + 3, y0 + 3, WALNUT)
            c.rect(x1 + 3, y0, x1 + 3, y0 + 3, WALNUT)
            if n in lit:
                c.rect(x0, y0, x0 + 1, y0, OAK)
        else:
            y1 = 4 * (cells[1][1] % 4)
            c.rect(x0 + 3, y0, x0 + 3, y0 + 3, WALNUT)
            c.rect(x0 + 3, y1, x0 + 3, y1 + 3, WALNUT)
            c.rect(x0, y1 + 3, x0 + 3, y1 + 3, WALNUT)
            if n in lit:
                c.rect(x0, y0, x0, y0 + 1, OAK)
    if v in FEATURED:
        cx, cy = (6, 6) if v == 6 else (10, 11)
        c.ellipse(cx, cy, 3.6, 1.8, NAVY)
        c.rect(cx - 2, cy - 1, cx - 1, cy - 1, SKY)
    return c.rows()


def fyndtradar(v: int) -> list[str]:
    """The station port's deck: mist plates of 8 by 8 with a pewter joint on the right and the foot and a cloud rivet in each corner;
    on each plain variant one plate (a different one) is a steel vent or a cloud plate, and the featured tiles have a lime guide, two
    chevrons that point the way to the hatches."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, MIST)
    for x0 in (0, 8):
        for y0 in (0, 8):
            c.rect(x0 + 7, y0, x0 + 7, y0 + 7, PEWTER)
            c.rect(x0, y0 + 7, x0 + 7, y0 + 7, PEWTER)
            c.pts(CLOUD, (x0 + 1, y0 + 1), (x0 + 5, y0 + 1), (x0 + 1, y0 + 5), (x0 + 5, y0 + 5))
    if v not in FEATURED:
        x0, y0 = CROSSINGS[v % 4]
        if v < 4:
            for y in (y0 + 2, y0 + 4):
                c.rect(x0 + 2, y, x0 + 4, y, STEEL)
        else:
            c.rect(x0 + 1, y0 + 1, x0 + 5, y0 + 5, CLOUD)
    else:
        y = 4 if v == 6 else 11
        for x0 in (2, 9):
            c.pts(LIME, (x0, y - 2), (x0 + 1, y - 1), (x0 + 2, y), (x0 + 1, y + 1), (x0, y + 2))
    return c.rows()


# Where the pads of the motherboard can be, (x, y) of each one's hole; a plain variant has two of them, a pair no other variant has.
PADS = ((2, 3), (14, 5), (10, 8), (12, 13), (4, 11), (7, 1), (12, 1), (2, 5))


def stationara(v: int) -> list[str]:
    """The data city's yard, a motherboard: pine with forest traces (two buses along, two across, and one that turns off the second
    across, runs out on the right and comes in on the left to turn down and come in again at the top), two ochre pads with a gold lit
    corner and an ink hole; the featured tiles have a chip, ink with gold pins."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, PINE)
    for y in (3, 5):
        c.rect(0, y, 15, y, FOREST)
    for x in (10, 12):
        c.rect(x, 0, x, 15, FOREST)
    c.rect(13, 11, 15, 11, FOREST)
    c.rect(0, 11, 4, 11, FOREST)
    c.line(4, 11, 7, 14, FOREST)
    c.rect(7, 14, 7, 15, FOREST)
    c.rect(7, 0, 7, 1, FOREST)
    for x, y in (PADS[v], PADS[(v + 3) % 8]):
        c.rect(x - 1, y - 1, x + 1, y + 1, OCHRE)
        c.px(x, y, INK)
        c.px(x - 1, y - 1, GOLD)
    if v in FEATURED:
        x0 = 1 if v == 6 else 2
        c.rect(x0, 7, x0 + 5, 9, INK)
        for x in range(x0, x0 + 6, 2):
            c.px(x, 6, GOLD)
            c.px(x, 10, GOLD)
    return c.rows()


def grafikkort(v: int) -> list[str]:
    """The works' yard: slate diamond plate (a steel ridge and its dusk shade every 4 px, the rows staggered) with a dusk scuff or two,
    every speck seeded; the featured tiles have an orange warning light set in the deck."""
    rng = _rng("G", v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, SLATE)
    for y in range(0, 16, 4):
        for x in range(0, 16, 4):
            o = 2 if (y // 4) % 2 else 0
            c.px((x + o) % 16, y + 1, STEEL)
            c.px((x + o + 1) % 16, y + 2, DUSK)
    specks(c, rng, 2, DUSK, SLATE)
    if v in FEATURED:
        x = 3 if v == 6 else 10
        c.rect(x, 6, x + 2, 7, ORANGE)
        c.rect(x, 7, x + 2, 7, MAROON)
    return c.rows()


def kylning(v: int) -> list[str]:
    """The ice moon's dust: pewter with steel and mist specks and a glint of ice, every speck seeded; the featured tiles have a small
    crater, a steel bowl with a slate floor and a mist rim lit on its top left."""
    rng = _rng("K", v)
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, PEWTER)
    if v in FEATURED:
        cx, cy = (8, 8) if v == 6 else (5, 10)
        c.ellipse(cx, cy, 3.2, 2.2, STEEL)
        c.ellipse(cx + 0.5, cy + 0.4, 2.2, 1.4, SLATE)
        c.rect(cx - 2, cy - 2, cx, cy - 2, MIST)
    specks(c, rng, 8, STEEL, PEWTER)
    specks(c, rng, 3, MIST, PEWTER)
    specks(c, rng, 2, ICE, PEWTER)
    return c.rows()


def ovriga(v: int) -> list[str]:
    """The neon grid: ink panels of 8 by 8 with a plum line of light on their top and left and a violet node where the lines cross; on
    each plain variant a node (a different one) burns lilac, and on two a dusk panel is dark; the featured tiles have a lilac diamond."""
    c = Canvas(16, 16)
    _grid(c, INK, PLUM, VIOLET, {CROSSINGS[v % 4]: LILAC} if v not in FEATURED else None)
    if v in (4, 5):
        x0, y0 = CROSSINGS[(v + 1) % 4]
        c.rect(x0 + 2, y0 + 2, x0 + 6, y0 + 6, DUSK)
    if v in FEATURED:
        x, y = (12, 12) if v == 6 else (4, 12)
        c.pts(LILAC, (x, y - 2), (x - 1, y - 1), (x + 1, y - 1), (x - 2, y), (x + 2, y), (x - 1, y + 1), (x + 1, y + 1), (x, y + 2))
    return c.rows()


GROUND = {"S": startsidan, "M": marknad, "F": fyndtradar, "D": stationara, "G": grafikkort, "K": kylning, "O": ovriga}


def tiles() -> dict[int, list[str]]:
    """Slot -> tile for every town's strip."""
    out = {}
    for town, draw in GROUND.items():
        for v in range(VARIANTS):
            out[GROUND_SLOTS[town] + v] = draw(v)
    return out
