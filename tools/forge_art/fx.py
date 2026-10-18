"""Effects, 16x16, four colours with ink counted (docs/ART-BIBLE.md section 2): bursts and popups run
4 to 6 frames at 12 fps. Hit spark, Likes popup and poof carry the 1 px ink outline so they read on the
light battle backdrops; the pickup glint floats over dark floors and stays bare paper and gold.
File names follow `spr_fx_<id>_<anim>.png`.
"""
from forge_art.pix import Asset, Canvas
from forge_art.ui import INK, MIST, PAPER, STEEL, thumb8


def star(c: Canvas, axis: int, diag: int, core: str, tip: str, body: str = PAPER, outline: bool = True) -> Canvas:
    """A four-point burst on the 2x2 centre (7..8, 7..8): axis rays 2 px thick and `axis` long, one pixel
    diagonal rays `diag` long from the core's corners, the last pixel of each ray in `tip`."""
    c.rect(7, 7, 8, 8, core)
    for i in range(axis):
        col = tip if i == axis - 1 else body
        for a, b in ((9 + i, 7), (9 + i, 8), (6 - i, 7), (6 - i, 8), (7, 9 + i), (8, 9 + i), (7, 6 - i), (8, 6 - i)):
            c.px(a, b, col)
    for i in range(diag):
        col = tip if i == diag - 1 else body
        c.pts(col, (9 + i, 6 - i), (6 - i, 6 - i), (9 + i, 9 + i), (6 - i, 9 + i))
    if outline:
        c.outline(INK)
    return c


def hit_spark() -> list[list[str]]:
    """Swells from a small cross to a wide star, then breaks into sparks (paper and gold, orange cinders)."""
    f0 = star(Canvas(16, 16), 1, 0, "4", "a")
    f1 = star(Canvas(16, 16), 3, 2, "a", "a")
    f2 = star(Canvas(16, 16), 5, 3, "4", "a", body="4")
    f3 = Canvas(16, 16)
    for x, y, col in ((7, 1, "a"), (8, 14, "a"), (1, 8, "a"), (14, 7, "a"), (3, 3, "4"), (12, 3, "4"), (3, 12, "4"),
                      (12, 12, "4"), (5, 7, "9"), (10, 8, "9")):
        f3.rect(x, y, x + 1 if col != "9" else x, y + 1 if col != "9" else y, col)
    f3.outline(INK)
    return [f.rows() for f in (f0, f1, f2, f3)]


def like_plus() -> list[list[str]]:
    """The HUD thumbs-up rising: four steps up the cell. The digits come from the font."""
    out = []
    for step, y in enumerate((7, 5, 3, 1)):
        c = Canvas(16, 16)
        c.stamp(thumb8(), 4, y)
        if step == 3:
            c.pts("4", (3, y + 1), (12, y + 4))              # sparkle at the top of the climb
        out.append(c.rows())
    return out


def pickup_glint() -> list[list[str]]:
    """A four-point paper sparkle with gold tips that grows and shrinks over a pickup; no outline."""
    f0 = Canvas(16, 16)
    f0.pts("4", (7, 7), (8, 8))
    f1 = Canvas(16, 16)
    star(f1, 1, 0, "4", "a", outline=False)
    f2 = Canvas(16, 16)
    star(f2, 3, 0, "4", "a", outline=False)
    f3 = Canvas(16, 16)
    star(f3, 2, 0, "a", "4", outline=False)
    return [f.rows() for f in (f0, f1, f2, f3)]


def _shade(c: Canvas) -> None:
    """Rim light and shade from the outlined silhouette: mist next to ink on the top or left turns paper, next to
    ink on the bottom or right turns steel."""
    rows = c.rows()
    for y in range(1, 15):
        for x in range(1, 15):
            if rows[y][x] != MIST:
                continue
            if rows[y - 1][x] == INK or rows[y][x - 1] == INK:
                c.px(x, y, PAPER)
            elif rows[y + 1][x] == INK or rows[y][x + 1] == INK:
                c.px(x, y, STEEL)


def poof() -> list[list[str]]:
    """A mist puff that swells into a lumpy cloud, then splits into puffs that drift apart."""
    sets = (
        ((6.5, 9.5, 2.6), (9.5, 9.5, 2.6), (8, 7.5, 2.8)),
        ((5, 10, 3.2), (11, 10, 3.2), (8, 6.5, 3.6), (8, 10.5, 3.4)),
        ((4.5, 10, 3.6), (11.5, 10, 3.6), (6, 5.5, 3.6), (10, 5.5, 3.6), (8, 9, 4.4)),
        ((3.5, 4.5, 2.4), (12.5, 4.5, 2.4), (2.5, 11, 2.2), (13.5, 11.5, 2.6), (8, 13.5, 2.0)),
        ((2, 2.5, 1.5), (13.5, 2.5, 1.5), (1.5, 12.5, 1.4), (14, 13.5, 1.6), (8, 1.5, 1.1)),
    )
    out = []
    for lobes in sets:
        c = Canvas(16, 16)
        for cx, cy, r in lobes:
            c.ellipse(cx, cy, r, r, MIST)
        c.outline(INK)
        _shade(c)
        out.append(c.rows())
    return out


ASSETS = [
    Asset("hit_spark", {"burst": hit_spark()}),
    Asset("like_plus", {"pop": like_plus()}),
    Asset("pickup_glint", {"glint": pickup_glint()}),
    Asset("poof", {"poof": poof()}),
]
