"""The Turbostolen (`swec_ride`, docs/GDD-tech.md section 31 and docs/ART-BIBLE.md section 12): the Swec on an overclocked gaming chair,
the sprite the overworld swaps in while the chair is switched on and the player is on the map.

Built by hand on the Swec's own frames, not painted: the head and torso of `spr_player_swec_ov_idle_<side>.png` (the painted source of
`swec_ov`, read back by `painted.read_strip`) are kept as they are, and a chair is drawn under them from shapes: a seat with its RGB strip, a
gas lift and a five-star base on casters. Seen from behind the backrest is what shows. 16x24 a frame like the walk set, so `Art.stand`, the
`hframes` of the strip and the HUD fade need nothing new, and the casters are on the bottom row, which is the feet of `check_characters.gd`.

Colours: the Swec's own (0 ink, 1 dusk, 2 steel, 3 mist, 4 paper, 6 sand) and one accent, c lime, for the RGB strip: seven with ink counted.
Frames: `idle_d`, `idle_u`, `idle_r` (one each) and `roll_d`, `roll_u`, `roll_r` (two each: the casters turn and the strip runs); west is
east flipped by the overworld.
"""
from pathlib import Path

from forge_art import painted
from forge_art.pix import Asset, Canvas, Frame

INK, DUSK, STEEL, MIST, LIME = "0", "1", "2", "3", "c"
SWEC_DIR = Path(__file__).resolve().parents[2] / "assets" / "characters"
W, H = 16, 24


def _swec(anim: str) -> Frame:
    """The first frame of one of the Swec's overworld idle strips, read back from the painted PNG."""
    frames, problems = painted.read_strip(SWEC_DIR / f"spr_player_swec_ov_{anim}.png", W, H, 1)
    if problems:
        raise SystemExit("\n".join(problems))
    return frames[0]


def _strip(c: Canvas, x0: int, x1: int, y: int, phase: int) -> None:
    """The RGB strip along the seat's front edge: lime, and on the second roll frame every other pixel lights mist so it seems to run."""
    for x in range(x0, x1 + 1):
        c.px(x, y, LIME if phase == 0 or (x - x0) % 2 == 0 else MIST)


def _base(c: Canvas, phase: int) -> None:
    """The gas lift, the arms of the five-star base and its casters on the bottom row, with a glint that turns from one pixel to the next."""
    c.rect(7, 21, 8, 21, STEEL)
    c.pts(INK, (6, 21), (9, 21))
    c.rect(3, 22, 12, 22, INK)
    c.pts(STEEL, (5, 22), (6, 22), (9, 22), (10, 22))
    for x in (2, 7, 12):
        c.rect(x, 23, x + 1, 23, INK)
        if phase:
            c.px(x + 1, 23, MIST)


def front(phase: int = 0) -> Frame:
    """From the front: the rider over the seat, the backrest's lit edges beside his shoulders, armrests under his hands."""
    swec = _swec("idle_d")
    c = Canvas(W, H)
    c.stamp(swec[:17] + [swec[18]], 0, 0)  # the hands drop a row: the repeated torso row is what the seat takes
    for x in (0, 15):  # the chair's back peeks out on both sides of the shoulders, with its strip lit
        c.pts(LIME, (x, 12), (x, 13), (x, 14))
        c.px(x, 11, INK)
    c.pts(INK, (1, 12), (14, 12))
    for x0 in (0, 13):  # armrests under the hands
        c.rect(x0, 18, x0 + 2, 19, STEEL)
        c.rect(x0, 18, x0 + 2, 18, MIST)
        c.pts(INK, (x0, 19), (x0 + 2, 19), (x0 + 1, 20))
    c.rect(3, 18, 12, 18, STEEL)
    c.pts(INK, (3, 18), (12, 18))
    c.rect(3, 19, 12, 19, DUSK)
    c.pts(INK, (2, 19), (13, 19))
    c.rect(2, 20, 13, 20, INK)
    _strip(c, 3, 12, 20, phase)
    _base(c, phase)
    return c.rows()


def back(phase: int = 0) -> Frame:
    """From behind: his head over the backrest, which covers the rest of him, with the strips down its edges."""
    swec = _swec("idle_u")
    c = Canvas(W, H)
    c.stamp(swec[:12], 0, 0)
    c.rect(2, 12, 13, 19, DUSK)
    c.rect(2, 12, 13, 12, INK)
    c.rect(1, 13, 1, 19, INK)
    c.rect(14, 13, 14, 19, INK)
    c.rect(0, 14, 0, 19, LIME)
    c.rect(15, 14, 15, 19, LIME)
    c.rect(2, 13, 3, 18, STEEL)
    c.rect(12, 13, 13, 18, STEEL)
    c.rect(7, 13, 8, 18, INK)  # the seam down the middle of the backrest
    c.rect(2, 19, 13, 20, INK)
    _strip(c, 3, 12, 20, phase)
    _base(c, phase)
    return c.rows()


def side(phase: int = 0) -> Frame:
    """From the east: the backrest behind him on the left, the seat under him, the base below."""
    swec = _swec("idle_r")
    c = Canvas(W, H)
    c.stamp(swec[:18], 0, 0)
    c.rect(0, 11, 2, 19, DUSK)  # the backrest
    c.rect(0, 11, 0, 19, LIME)
    c.rect(1, 11, 1, 19, INK)
    c.rect(2, 18, 12, 18, DUSK)
    c.rect(2, 19, 12, 19, INK)
    c.px(13, 18, INK)
    c.rect(3, 20, 12, 20, INK)
    _strip(c, 3, 11, 20, phase)
    _base(c, phase)
    return c.rows()


ASSETS = [
    Asset("swec_ride", {
        "idle_d": [front()], "idle_u": [back()], "idle_r": [side()],
        "roll_d": [front(0), front(1)], "roll_u": [back(0), back(1)], "roll_r": [side(0), side(1)],
    }),
]
