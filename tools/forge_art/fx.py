"""Effects (docs/ART-BIBLE.md section 2): 16x16 with four colours, 32x32 with six, ink counted. Bursts and
popups run 4 to 6 frames at 12 fps. Hit spark, Likes popup, poof, rank-up and the Missar malet popup carry the
1 px ink outline so they read on the light battle backdrops; the pickup glint, the door ripple and the cheat flash
float over floors and screens and stay bare colour. File names follow `spr_fx_<id>_<anim>.png`.
"""
import math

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


# ------------------------------------------------------------------- run 5
def _ring(c: Canvas, cx: float, cy: float, r: float, col: str, gaps: tuple[float, ...] = ()) -> None:
    """A 1 px ring of radius `r` on pixel centres. `gaps` are angles (degrees) where it is left open (6 degrees each side)."""
    for y in range(c.h):
        for x in range(c.w):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            if abs(math.hypot(dx, dy) - r) > 0.5:
                continue
            ang = math.degrees(math.atan2(dy, dx)) % 360
            if any(min(abs(ang - g) % 360, 360 - abs(ang - g) % 360) < 9 for g in gaps):
                continue
            c.px(x, y, col)


def door() -> list[list[str]]:
    """Link door ripple: sky rings spread from the middle of the tile, a navy ring trailing each, thinning into
    broken arcs. No outline, so it floats over any floor and the door."""
    c0 = Canvas(16, 16)
    c0.rect(7, 7, 8, 8, PAPER)
    _ring(c0, 8, 8, 3.2, "e")
    c1 = Canvas(16, 16)
    _ring(c1, 8, 8, 2.2, "d")
    _ring(c1, 8, 8, 4.6, "e")
    c1.pts(PAPER, (5, 5), (10, 5))
    c2 = Canvas(16, 16)
    _ring(c2, 8, 8, 3.6, "d")
    _ring(c2, 8, 8, 6.2, "e")
    c2.pts(PAPER, (3, 5), (4, 4), (12, 4))
    c3 = Canvas(16, 16)
    _ring(c3, 8, 8, 5.4, "d", gaps=(45, 135, 225, 315))
    _ring(c3, 8, 8, 7.4, "e", gaps=(0, 90, 180, 270))
    return [f.rows() for f in (c0, c1, c2, c3)]


def _sparkle(c: Canvas, cx: int, cy: int, arm: int, core: str, tip: str, body: str, wide: bool = False) -> None:
    """A four-point sparkle centred on pixel (cx, cy): arms of `arm` pixels, the last one `tip`, the rest `body`;
    `wide` makes the arms 2 px thick and the core 2x2."""
    if wide:
        c.rect(cx, cy, cx + 1, cy + 1, core)
        for i in range(1, arm + 1):
            col = tip if i == arm else body
            for a, b in ((cx + 1 + i, cy), (cx + 1 + i, cy + 1), (cx - i, cy), (cx - i, cy + 1),
                         (cx, cy + 1 + i), (cx + 1, cy + 1 + i), (cx, cy - i), (cx + 1, cy - i)):
                c.px(a, b, col)
        return
    c.px(cx, cy, core)
    for i in range(1, arm + 1):
        col = tip if i == arm else body
        c.pts(col, (cx + i, cy), (cx - i, cy), (cx, cy + i), (cx, cy - i))


def rankup() -> list[list[str]]:
    """A ring of eight gold stars opens around the 16x16 mascot (the middle of the cell stays clear from the
    second frame on), swells to its widest and scatters into sparks. Stars: paper core, gold arms, orange tips.
    Every star stays inside the cell, outline included."""
    cx = cy = 15.5
    out = []
    # (radius, arm of the four main stars, arm of the four diagonal ones, main stars wide)
    for r, main, diag, wide in ((8, 2, 1, False), (9, 3, 1, True), (10, 3, 2, True), (11, 2, 2, False), (12, 2, 1, False)):
        c = Canvas(32, 32)
        for k in range(8):
            ang = math.radians(k * 45)
            x, y = round(cx + r * math.cos(ang) - 0.5), round(cy + r * math.sin(ang) - 0.5)
            if k % 2 == 0:
                _sparkle(c, x, y, main, PAPER, "9", "a", wide)
            else:
                _sparkle(c, x, y, diag, "a", "9", "a")
        c.outline(INK)
        out.append(c)
    f5 = Canvas(32, 32)
    for k in range(8):
        ang = math.radians(k * 45 + 22.5)
        x, y = round(cx + 13 * math.cos(ang) - 0.5), round(cy + 13 * math.sin(ang) - 0.5)
        f5.rect(x, y, x + 1, y + 1, "a" if k % 2 else "9")
    f5.outline(INK)
    flash = Canvas(32, 32)
    _sparkle(flash, 15, 15, 5, PAPER, "9", "a", wide=True)
    for k in range(8):
        ang = math.radians(k * 45)
        flash.px(round(cx + 7 * math.cos(ang) - 0.5), round(cy + 7 * math.sin(ang) - 0.5), "a")
    flash.outline(INK)
    frames = [flash, *out[:4], f5]
    for i, f in enumerate(frames):
        edge = f.rows()[0] + f.rows()[-1] + "".join(r[0] + r[-1] for r in f.rows())
        assert set(edge) == {"."}, f"rankup frame {i} touches the edge of its cell"
    return [f.rows() for f in frames]


def _ray(c: Canvas, cx: float, cy: float, ang: float, r_in: float, r_out: float, w: float, col: str, line: str = "") -> None:
    """A tapering ray: `w` wide at radius `r_in`, a point at `r_out`; `line` draws a hot centre line along its inner half."""
    a = math.radians(ang)
    ux, uy = math.cos(a), math.sin(a)
    px, py = -uy, ux
    bx, by = cx + r_in * ux, cy + r_in * uy
    c.poly([(bx + px * w / 2, by + py * w / 2), (cx + r_out * ux, cy + r_out * uy), (bx - px * w / 2, by - py * w / 2)], col)
    if line:
        steps = int((r_out - r_in) * 0.55)
        for i in range(steps):
            c.px(int(cx + (r_in + i) * ux), int(cy + (r_in + i) * uy), line)


def cheat_flash() -> list[list[str]]:
    """The cheat-on flash: eight, then sixteen, tapering rays alternate gold and sky round a paper core, reach the
    edge of the cell and break into dashes. Original art, nothing of any logo. No outline: it floods the screen."""
    cx = cy = 16.0
    out = []
    # (long rays, their reach, base width, short rays between them: reach and width (0 = none), core radius)
    for reach, w, short, core in ((9, 4.0, (0, 0), 3.0), (13, 5.0, (8, 3.0), 4.0), (16.5, 5.5, (11, 3.5), 5.0)):
        c = Canvas(32, 32)
        for k in range(8):
            _ray(c, cx, cy, k * 45, 2.0, reach, w, "a" if k % 2 == 0 else "e", PAPER)
            if short[0]:
                _ray(c, cx, cy, k * 45 + 22.5, 2.0, short[0], short[1], "e" if k % 2 == 0 else "a")
        c.ellipse(cx, cy, core, core, PAPER)
        out.append(c)
    c = Canvas(32, 32)
    for k in range(16):
        ang = math.radians(k * 22.5)
        for r in ((11, 12, 13, 14) if k % 2 == 0 else (13, 14)):
            c.px(int(cx + r * math.cos(ang)), int(cy + r * math.sin(ang)), "a" if k % 4 < 2 else "e")
    c.ellipse(cx, cy, 2.0, 2.0, PAPER)
    out.append(c)
    return [f.rows() for f in out]


def _arrow() -> list[str]:
    """The red arrow, 15x8, pointing right: head, maroon shaft, paper fletching, ink outline."""
    c = Canvas(15, 8)
    c.poly([(15, 4), (10, 0.4), (10, 7.6)], "8")
    c.rect(2, 3, 10, 4, "7")
    c.rect(2, 3, 10, 3, "8")
    c.poly([(0, 0.5), (3.5, 0.5), (4.5, 3), (3, 3)], PAPER)
    c.poly([(0, 7.5), (3.5, 7.5), (4.5, 5), (3, 5)], PAPER)
    return c.rows()


def miss_popup() -> list[list[str]]:
    """Missar malet: a small bullseye sits right of the middle and a red arrow flies in from the left, passes a few
    pixels above it and leaves; the target wobbles as it goes by. The Award icon and the words come from the game."""
    arrow = _arrow()
    out = []
    for i, (x, y) in enumerate(((-7, 12), (-1, 10), (6, 8), (12, 7), (19, 6), (None, None))):
        c = Canvas(32, 32)
        tx = 22 + (1 if i in (3, 4) else 0)
        c.ellipse(tx, 22, 5.4, 5.4, "8")
        c.ellipse(tx, 22, 3.6, 3.6, PAPER)
        c.ellipse(tx, 22, 1.8, 1.8, "8")
        c.px(int(tx), 21, "a")
        c.outline(INK)
        if x is not None:
            c.stamp(arrow, x, y)
            for dy in (2, 5):                                   # streaks behind the tail
                c.rect(x - 8, y + dy, x - 4, y + dy, MIST)
            c.outline(INK)
        out.append(c.rows())
    return out


def _tongue(c: Canvas, cx: float, h: float, w: float, lean: float, col: str) -> None:
    """One tongue of flame standing on the bottom edge of the cell: wide at the foot, a belly, a tip that leans."""
    c.poly([(cx - w / 2, 16), (cx - w * 0.38 + lean * 0.3, 16 - h * 0.5), (cx + lean, 16 - h),
            (cx + w * 0.38 + lean * 0.3, 16 - h * 0.5), (cx + w / 2, 16)], col)


def fire() -> list[list[str]]:
    """A hazard flame on the floor, four frames at 8 a second: three tongues that sway and take turns being tallest, red at
    the edge, orange inside, a gold core, an ink outline so it reads on the steel wall and the dusk ground. It is the `F`
    tile of the boss stages (docs/GDD-tech.md section 14). Colours: 0 ink, 8 red, 9 orange, a gold."""
    # (centre, height, width, lean) for the left, middle and right tongue of each frame
    steps = (
        ((4.2, 8, 5.5, -1), (8.0, 12, 7.5, 0), (11.8, 7, 5.5, 1)),
        ((4.2, 6, 5.5, 1), (8.4, 13, 7.5, 1), (11.8, 9, 5.5, 0)),
        ((4.2, 9, 5.5, 0), (8.0, 11, 7.5, 0), (11.8, 6, 5.5, -1)),
        ((4.2, 7, 5.5, -1), (7.6, 12, 7.5, -1), (11.8, 8, 5.5, 1)),
    )
    out = []
    for tongues in steps:
        c = Canvas(16, 16)
        for cx, h, w, lean in tongues:
            _tongue(c, cx, h, w, lean, "8")
        for cx, h, w, lean in tongues:
            _tongue(c, cx, h * 0.74, w * 0.62, lean * 0.7, "9")
        for cx, h, w, lean in tongues:
            _tongue(c, cx, h * 0.42, w * 0.34, lean * 0.4, "a")
        c.outline(INK)
        out.append(c.rows())
    return out


def heat_shimmer() -> list[list[str]]:
    """Heat shimmer over a hot zone: four rows of dotted wavy lines, mist and orange in turn, that slide along one quarter of
    their wave each frame. The wave is 16 px long, so tiles join and the four frames loop. Dotted lines are the 2x2 dither
    the Art Bible allows for heat shimmer; no outline. Colours: 3 mist, 9 orange."""
    out = []
    for frame in range(4):
        c = Canvas(16, 16)
        for k, y0 in enumerate((1, 5, 9, 13)):
            for x in range(16):
                if (x + k) % 2:
                    continue
                dy = round(1.2 * math.sin((x + frame * 4 + k * 5) / 16 * 2 * math.pi))
                c.px(x, y0 + dy, MIST if k % 2 == 0 else "9")
        out.append(c.rows())
    return out


def _blob(c: Canvas, cx: float, cy: float, lobes, bands, hollow: float = 0.0) -> None:
    """A lumpy blast: the union of `lobes` ((angle in degrees, distance from the middle, radius), the first one the middle one),
    coloured by how far from the middle each pixel is. `bands` is ((limit, colour), ...) in fractions of the blast's reach,
    nearest first; a pixel beyond the last limit takes the last colour. `hollow` cuts the middle out to that fraction."""
    reach = max(d + r for _, d, r in lobes)
    for y in range(c.h):
        for x in range(c.w):
            px_, py_ = x + 0.5, y + 0.5
            inside = False
            for ang, d, r in lobes:
                lx, ly = cx + d * math.cos(math.radians(ang)), cy + d * math.sin(math.radians(ang))
                if math.hypot(px_ - lx, py_ - ly) <= r:
                    inside = True
                    break
            if not inside:
                continue
            t = math.hypot(px_ - cx, py_ - cy) / reach
            if t < hollow:
                continue
            c.px(x, y, next((col for lim, col in bands if t <= lim), bands[-1][1]))


def _sparks(c: Canvas, cx: float, cy: float, r: float, cols: tuple[str, ...], n: int = 8, turn: float = 22.5, size: int = 2) -> None:
    """`n` square sparks of `size` px on a ring of radius `r`, their colours taken from `cols` in turn."""
    for k in range(n):
        ang = math.radians(turn + k * 360 / n)
        x, y = round(cx + r * math.cos(ang) - size / 2), round(cy + r * math.sin(ang) - size / 2)
        c.rect(x, y, x + size - 1, y + size - 1, cols[k % len(cols)])


def explosion() -> list[list[str]]:
    """The boss's death blast, 32x32 and six frames at 12 fps: a paper flash, a fireball that swells to a lumpy cloud (a red edge,
    orange body, gold heart, paper core), the same cloud burning out hollow, embers drifting apart, and the last sparks. 1 px
    ink outline so it reads on the light backdrops too. Colours: 0 ink, 4 paper, a gold, 9 orange, 8 red, 7 maroon."""
    cx = cy = 16.0
    ring = lambda r, rr, n=8, off=0.0: [(off + k * 360 / n, r, rr) for k in range(n)]
    out = []
    # 0: the flash, a small paper burst with gold tips
    c = Canvas(32, 32)
    _blob(c, cx, cy, [(0, 0, 4.2)] + ring(4.6, 1.8, 4), ((0.45, "4"), (1.0, "a")))
    out.append(c)
    # 1: a round fireball
    c = Canvas(32, 32)
    _blob(c, cx, cy, [(0, 0, 6.6)] + ring(6.4, 3.8, 6, 15), ((0.28, "4"), (0.55, "a"), (0.8, "9"), (1.0, "8")))
    out.append(c)
    # 2: the widest, lumpy
    c = Canvas(32, 32)
    _blob(c, cx, cy, [(0, 0, 8.2)] + ring(9.0, 5.0, 8, 10) + ring(11.4, 2.6, 8, 32), ((0.2, "4"), (0.42, "a"), (0.7, "9"), (1.0, "8")))
    _sparks(c, cx, cy, 13.0, ("4", "a"), 4, 45, 2)
    out.append(c)
    # 3: burning out: the core goes dark, the cloud keeps its size
    c = Canvas(32, 32)
    _blob(c, cx, cy, [(0, 0, 8.0)] + ring(8.5, 4.6, 8, 20) + ring(11.0, 2.4, 6, 5), ((0.3, "7"), (0.55, "8"), (0.8, "9"), (1.0, "8")), hollow=0.0)
    c.ellipse(cx, cy, 3.0, 3.0, "a")
    _sparks(c, cx, cy, 12.8, ("a", "9"), 8, 0, 2)
    out.append(c)
    # 4: embers drifting apart, maroon smoke with orange sparks
    c = Canvas(32, 32)
    for k in range(8):
        ang = math.radians(k * 45 + 22.5)
        c.ellipse(cx + 10.5 * math.cos(ang), cy + 10.5 * math.sin(ang), 3.3 if k % 2 else 2.6, 3.3 if k % 2 else 2.6, "7" if k % 2 else "8")
    _sparks(c, cx, cy, 6.2, ("9", "a"), 6, 0, 2)
    out.append(c)
    # 5: the last sparks
    c = Canvas(32, 32)
    _sparks(c, cx, cy, 12.8, ("a", "9"), 8, 22.5, 2)
    _sparks(c, cx, cy, 8.0, ("7",), 4, 0, 1)
    out.append(c)
    for f in out:
        f.outline(INK)
    for i, f in enumerate(out):
        edge = f.rows()[0] + f.rows()[-1] + "".join(r[0] + r[-1] for r in f.rows())
        assert set(edge) == {"."}, f"explosion frame {i} touches the edge of its cell"
    return [f.rows() for f in out]


ASSETS = [
    Asset("hit_spark", {"burst": hit_spark()}),
    Asset("like_plus", {"pop": like_plus()}),
    Asset("pickup_glint", {"glint": pickup_glint()}),
    Asset("poof", {"poof": poof()}),
    Asset("door", {"ripple": door()}),
    Asset("rankup", {"burst": rankup()}),
    Asset("cheat_flash", {"burst": cheat_flash()}),
    Asset("miss_popup", {"miss": miss_popup()}),
    Asset("fire", {"flame": fire()}),
    Asset("heat_shimmer", {"wave": heat_shimmer()}),
    Asset("explosion", {"boom": explosion()}),
]
