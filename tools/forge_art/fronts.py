"""The house kit of the 1.0.0 world (A4, docs/ART-BIBLE.md section 12.3): a front per town as four columns that assemble into three sizes.

A town's front is a 64x48 canvas of four 16x48 columns, read as 4x3 tiles of `ts_ov_map.png`:

  column 0   L, the left end      column 1   D, the door piece (the engine lays `ov_door_building` over its bottom tile)
  column 2   M, the repeatable middle      column 3   R, the right end

and `RoomData.FRONT_COLUMNS` builds the sizes from them: small L D R (3 wide), medium L D M R (4) and large L M D M M R (6). So every
column is drawn to meet every other: the roof, the wall and the base are bands that run the whole width at a period that divides 16,
and what a column holds (an avatar, a porthole, a window) is inset from its edges, so a seam is always a plain stretch of wall and a
motif is never cut. The ink ring of the front is on the outer edge of L and R and on the top and bottom row of all four.

The two halls (`hall_d`, `hall_o`) are 96x48, six tiles, drawn whole: the door is the third tile.
The locked front (a boarded door), the open lot and the closed road's gate come after the fronts. Slots in `tilesets_map.py`.

Since the sci-fi map (23 Oct, docs/ART-BIBLE.md section 12.9, "The outdoor map") each town builds in the look of its section
(`map_looks.py` names them): Startsidan, Stationära and Övriga ämnen build forum posts (`post_card`: a title bar under a flat roof, a
card with an avatar and lines of text, a footer with a like) in white, beige and violet neon; Fyndtrådar a station's cabins, Grafikkort a
dark works and Kylning a moon colony's habitats, all three with a hatch (`hatch`); Marknad keeps the brick market hall, at night, with
neon signs on its roof. A cell holds eight colours at most, ink counted (`forge.py`, the map's front slots). Every door is drawn at x 3
to 12 of the door column, up to row 46, so the door step and the boarded door fit every front.
"""
import math

from forge_art.map_looks import night
from forge_art.pix import Canvas

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "0123456789abcdef"
SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE, PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC = "ghijklmnopqrstuv"
L, D, M, R = 0, 16, 32, 48   # the x of each column of a front
# The columns of a front that a house of each size is assembled from, left to right (the same lists as `RoomData.FRONT_COLUMNS`).
SIZE_COLUMNS = {"S": [0, 1, 3], "M": [0, 1, 2, 3], "L": [0, 2, 1, 2, 2, 3]}
EAVE = 15          # the last row of the roof; the wall starts under it


def dashes(c: Canvas, x: int, y: int, widths: list[int], col: str, gap: int = 2) -> None:
    """A line of small print: dashes of the given widths with a gap between."""
    for w in widths:
        c.rect(x, y, x + w - 1, y, col)
        x += w + gap


def framed(c: Canvas, x0: int, y0: int, x1: int, y1: int, fill: str, edge: str = INK) -> None:
    c.rect(x0, y0, x1, y1, edge)
    c.rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, fill)


# ------------------------------------------------------------------- the brick market hall (Marknad's front by day, drawn at night)
# Kept from the physical forum (23 Oct): a roof seen from the south over the wall's face, light from the top left, three tones a material.
def roof(c: Canvas, w: int, top: int, tiles: str, joint: str, lit: str, hip: int = 6, course: int = 3, eave: int = EAVE,
         lit_eave: bool = True) -> None:
    """A roof seen from the south: an ink ridge on row `top`, a lit ridge cap, tiles in courses `course` rows tall with staggered
    joints, a lit eave on the row over the ink line at `eave` (unless `lit_eave` is false). Each end is hipped: the roof narrows by one
    pixel a row over `hip` rows."""
    for y in range(top, eave + 1):
        cut = max(0, hip - (y - top))
        x0, x1 = cut, w - 1 - cut
        c.rect(x0, y, x1, y, INK)
        if y in (top, eave):
            continue
        k = (y - top - 1) // course
        for x in range(x0 + 1, x1):
            col = tiles
            if y == top + 1 or (y == eave - 1 and lit_eave):
                col = lit
            elif (y - top - 1) % course == course - 1:
                col = joint
            elif (x + 4 * (k % 2)) % 8 == 0:
                col = joint
            c.px(x, y, col)


def window(c: Canvas, x0: int, y0: int, w: int = 10, h: int = 11, frame: str = PAPER, glass: str = ICE, glint: str = AZURE,
           sill: str | None = PAPER) -> None:
    """A window in an ink frame: a light frame round two panes of glass split by a mullion, the glass darker at the foot (the room
    behind it), a sill under it."""
    c.rect(x0, y0, x0 + w - 1, y0 + h - 1, INK)
    c.rect(x0 + 1, y0 + 1, x0 + w - 2, y0 + h - 2, frame)
    c.rect(x0 + 2, y0 + 2, x0 + w - 3, y0 + h - 3, glass)
    c.rect(x0 + 2, y0 + h - 5, x0 + w - 3, y0 + h - 3, glint)
    c.rect(x0 + w // 2, y0 + 1, x0 + w // 2, y0 + h - 2, frame)
    if sill:
        c.rect(x0 - 1, y0 + h, x0 + w, y0 + h, sill)
        c.rect(x0 - 1, y0 + h + 1, x0 + w, y0 + h + 1, INK)


def front_door(c: Canvas, x0: int, y0: int, wood: str, panel: str, lit: str, glass: str = ICE, knob: str = GOLD, w: int = 10) -> None:
    """A front door to the bottom of the front: an ink frame, a wooden leaf with a lit left edge, a glass pane at the top and a panel
    below it, a knob on the right."""
    y1 = 46
    c.rect(x0, y0, x0 + w - 1, y1, INK)
    c.rect(x0 + 1, y0 + 1, x0 + w - 2, y1, wood)
    c.rect(x0 + 1, y0 + 1, x0 + 1, y1, lit)
    c.rect(x0 + 3, y0 + 3, x0 + w - 4, y0 + 7, INK)
    c.rect(x0 + 4, y0 + 4, x0 + w - 5, y0 + 6, glass)
    c.rect(x0 + 3, y0 + 10, x0 + w - 4, y1 - 3, panel)
    c.rect(x0 + 4, y0 + 11, x0 + w - 4, y1 - 3, wood)
    c.px(x0 + w - 3, y0 + 9 + (y1 - y0 - 9) // 2, knob)


def _bricks(c: Canvas, x0: int, y0: int, x1: int, y1: int, brick: str, mortar: str) -> None:
    """Running-bond brick, 8 wide and 3 tall with a mortar row under each course, the courses moved by half a brick."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            k = (y - y0) // 4
            if (y - y0) % 4 == 3 or (x + 4 * (k % 2)) % 8 == 0:
                c.px(x, y, mortar)
            else:
                c.px(x, y, brick)


def market_hall() -> Canvas:
    """The second-hand market by day: a hall of rust brick under brown wooden shingles, an orange and paper awning with a scalloped
    edge over the shop windows, used goods behind the glass, a crate stacked at the left end and an oak door."""
    c = Canvas(64, 48)
    roof(c, 64, 0, BROWN, WALNUT, OAK)
    c.rect(0, 16, 63, 47, INK)
    _bricks(c, 1, 16, 62, 44, RUST, MAROON)
    c.rect(1, 45, 62, 46, SLATE)
    for x in range(1, 63):                             # the awning: stripes 4 wide, a scallop under each
        col = ORANGE if (x - 1) // 4 % 2 == 0 else PAPER
        c.rect(x, 16, x, 20, col)
        deep = (x - 1) % 4 in (1, 2)
        c.px(x, 21, col if deep else INK)
        c.px(x, 22, INK if deep else MAROON)
    c.rect(1, 16, 62, 16, MAROON)
    for x0 in (L, M, R):                               # shop windows with used parts on a shelf behind the glass
        window(c, x0 + 3, 25, 10, 9, OAK, ICE, AZURE, sill=None)
        c.rect(x0 + 4, 31, x0 + 11, 31, OAK)
        c.rect(x0 + 5, 29, x0 + 7, 30, PAPER)
        c.rect(x0 + 9, 28, x0 + 10, 30, ORANGE)
    k = Canvas(9, 7)                                   # a crate at the left end's foot
    k.rect(1, 1, 7, 5, OAK)
    k.rect(1, 1, 7, 1, CREAM)
    k.rect(7, 2, 7, 5, BROWN)
    k.rect(2, 3, 6, 3, BROWN)
    k.outline(INK)
    c.stamp(k.rows(), L + 3, 39)
    front_door(c, D + 3, 26, OAK, WALNUT, CREAM, knob=CREAM)
    return c


# ------------------------------------------------------------------- neon: the night market's signs and the troll's big top
def neon(c: Canvas, pts: set[tuple[int, int]], tube: str, halo: str) -> None:
    """A neon tube along `pts` with its glow (`halo`) on the drawn pixels round it."""
    for x, y in pts:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) not in pts and c.get(x + dx, y + dy) != ".":
                c.px(x + dx, y + dy, halo)
    for x, y in pts:
        c.px(x, y, tube)


def thumb(x0: int, y0: int) -> set[tuple[int, int]]:
    """A thumbs-up in outline, 6 wide and 7 tall: the like."""
    return {(x0 + 3, y0), (x0 + 3, y0 + 1), (x0 + 2, y0 + 2), (x0 + 1, y0 + 3), (x0, y0 + 3), (x0, y0 + 4), (x0, y0 + 5), (x0, y0 + 6),
            (x0 + 1, y0 + 6), (x0 + 2, y0 + 6), (x0 + 3, y0 + 6), (x0 + 4, y0 + 6), (x0 + 5, y0 + 5), (x0 + 5, y0 + 4), (x0 + 5, y0 + 3),
            (x0 + 4, y0 + 3), (x0 + 4, y0 + 2), (x0 + 4, y0 + 1), (x0 + 4, y0)}


def bubble(x0: int, y0: int) -> set[tuple[int, int]]:
    """A speech bubble in outline, 9 wide and 8 tall with its tail on the lower left: a quote."""
    pts = {(x, y0) for x in range(x0 + 1, x0 + 8)} | {(x, y0 + 5) for x in range(x0 + 1, x0 + 8)}
    pts |= {(x0, y) for y in range(y0 + 1, y0 + 5)} | {(x0 + 8, y) for y in range(y0 + 1, y0 + 5)}
    return pts | {(x0 + 2, y0 + 6), (x0 + 2, y0 + 7), (x0 + 3, y0 + 6)}


def arrow(x0: int, y0: int) -> set[tuple[int, int]]:
    """A reply arrow, 7 wide and 6 tall: a head pointing left and a shaft that turns down."""
    pts = {(x0 + 2, y0), (x0 + 1, y0 + 1), (x0, y0 + 2), (x0 + 1, y0 + 3), (x0 + 2, y0 + 4)}
    return pts | {(x, y0 + 2) for x in range(x0 + 1, x0 + 6)} | {(x0 + 6, y0 + 3), (x0 + 6, y0 + 4), (x0 + 6, y0 + 5)}


# ------------------------------------------------------------------- the forum post as a building (S, D, O)
# A palette for `post_card` names the colour of each part: the roof and its lit back edge, the roof units, the title bar (its lit top
# and its print), the card and the eave's shade on it, the card's edge (none on a light card), the avatar's frame, ground and figure,
# the lines of text, the footer and its like counter, the light strip at its foot and the plinth, and the door's leaf, lit edge, seam
# and light.
WHITE = {"roof": CLOUD, "roof_lit": PAPER, "units": None, "bar": TEAL, "bar_lit": AQUA, "bar_text": PAPER, "card": PAPER,
         "card_shade": CLOUD, "edge": None, "av_frame": TEAL, "av_bg": AQUA, "av": PAPER, "text": PEWTER, "foot": CLOUD, "count": TEAL,
         "neon": AQUA, "plinth": MIST, "door": TEAL, "door_lit": AQUA, "door_seam": ICE, "door_light": AQUA}
BEIGE = {"roof": SLATE, "roof_lit": PEWTER, "units": (DUSK, STEEL), "bar": OCHRE, "bar_lit": GOLD, "bar_text": PAPER, "card": CLOUD,
         "card_shade": MIST, "edge": None, "av_frame": INK, "av_bg": NAVY, "av": SKY, "text": STEEL, "foot": DUSK, "count": AZURE,
         "neon": AZURE, "plinth": SLATE, "door": SLATE, "door_lit": STEEL, "door_seam": AZURE, "door_light": SKY}
VIOLET_NEON = {"roof": INK, "roof_lit": VIOLET, "units": None, "bar": PLUM, "bar_lit": VIOLET, "bar_text": LILAC, "card": DUSK,
               "card_shade": INK, "edge": VIOLET, "av_frame": VIOLET, "av_bg": INK, "av": PLUM, "text": LILAC, "foot": INK,
               "count": LILAC, "neon": VIOLET, "plinth": INK, "door": INK, "door_lit": DUSK, "door_seam": LILAC, "door_light": LILAC}
TEXT_LINES = ((19, 11), (22, 9), (25, 11), (28, 7), (31, 10))   # (row, width) of the card's lines of text, all in the middle tile row


def post_card(c: Canvas, w: int, door_col: int, p: dict, avatar: bool = True, like: bool = True) -> None:
    """A forum post as a building, `w` wide, in the palette `p`: a flat roof slab (with a roof unit every 8 px if the palette has them),
    the post's title bar along the eave with its print, the card with the poster's avatar in the first column and lines of text in the
    others (none in `door_col`), a footer with a thumbs-up and its counter in the last column, a light strip and a plinth."""
    c.rect(0, 0, w - 1, 47, INK)
    c.rect(1, 1, w - 2, 9, p["roof"])
    c.rect(1, 1, w - 2, 1, p["roof_lit"])
    if p["units"]:
        for x in range(5, w - 2, 8):
            c.rect(x, 3, x + 2, 7, p["units"][0])
            c.rect(x, 3, x + 2, 3, p["units"][1])
    c.rect(1, 10, w - 2, 14, p["bar"])
    c.rect(1, 10, w - 2, 10, p["bar_lit"])
    for x0 in range(0, w, 16):
        c.rect(x0 + 2, 12, x0 + 8, 12, p["bar_text"])
        c.rect(x0 + 10, 12, x0 + 13, 12, p["bar_text"])
    c.rect(1, 16, w - 2, 36, p["card"])
    c.rect(1, 16, w - 2, 17, p["card_shade"])
    if p["edge"]:
        c.rect(1, 16, 1, 46, p["edge"])
        c.rect(w - 2, 16, w - 2, 46, p["edge"])
    for x0 in range(0, w, 16):
        if x0 == door_col:
            continue
        if x0 == 0 and avatar:
            c.rect(2, 19, 13, 31, p["av_frame"])
            c.rect(3, 20, 12, 30, p["av_bg"])
            c.ellipse(8, 24, 2.6, 2.6, p["av"])
            c.rect(4, 27, 11, 30, p["av"])
            continue
        for y, wd in TEXT_LINES:
            c.rect(x0 + 2, y, x0 + 2 + wd, y, p["text"])
    c.rect(1, 37, w - 2, 37, p["card_shade"])
    c.rect(1 if not p["edge"] else 2, 38, w - (2 if not p["edge"] else 3), 43, p["foot"])
    if like:
        x0 = w - 16
        c.pts(GOLD, (x0 + 5, 39), (x0 + 5, 40), (x0 + 4, 41), (x0 + 4, 42), (x0 + 3, 41), (x0 + 3, 42))
        c.rect(x0 + 5, 41, x0 + 8, 42, GOLD)
        c.rect(x0 + 10, 40, x0 + 12, 41, p["count"])
    c.rect(1, 44, w - 2, 44, p["neon"])
    c.rect(1, 45, w - 2, 46, p["plinth"])


def slide_door(c: Canvas, x0: int, p: dict, badge: bool = True) -> None:
    """A sliding door at `x0` (10 wide, from row 23 to the foot): a light over it, two leaves that meet at a lit seam, and over the door
    the post's number on a badge."""
    c.rect(x0, 23, x0 + 9, 46, INK)
    c.rect(x0 + 1, 24, x0 + 8, 24, p["door_light"])
    c.rect(x0 + 1, 25, x0 + 8, 46, p["door"])
    c.rect(x0 + 1, 25, x0 + 1, 46, p["door_lit"])
    c.rect(x0 + 4, 25, x0 + 5, 46, p["door_seam"])
    if badge:
        c.rect(x0 + 2, 19, x0 + 7, 21, INK)
        c.rect(x0 + 3, 20, x0 + 6, 20, p["door_light"])


def post_front(p: dict) -> Canvas:
    c = Canvas(64, 48)
    post_card(c, 64, D, p)
    slide_door(c, D + 3, p)
    return c


def front_s() -> Canvas:
    """Startsidan, the white hologram city: a white post with a teal title bar, a teal avatar, pewter print and an aqua light strip."""
    return post_front(WHITE)


def front_d() -> Canvas:
    """Stationära datorer, the data city: a post card of cloud under an ochre title bar, a slate roof with its units, a navy avatar, a
    dusk footer with the like and an azure light strip, a slate sliding door."""
    return post_front(BEIGE)


def front_o() -> Canvas:
    """Övriga ämnen, the neon grid: a dusk post in a violet edge, a plum title bar with lilac print, lilac lines, a violet light strip."""
    return post_front(VIOLET_NEON)


# ------------------------------------------------------------------- the hatch and the cabins of the stations (F, G, K)
def hatch(c: Canvas, x0: int, glass: str = ICE, frame: str = GOLD) -> None:
    """An airlock hatch at `x0` (from row 22 to the foot): a frame of hazard stripes (`frame` and ink), a steel leaf lit on its left, a
    small window of `glass` and a handle bar."""
    c.rect(x0 - 1, 22, x0 + 10, 46, INK)
    for y in range(23, 47):
        for x in (x0, x0 + 9):
            c.px(x, y, frame if (y // 2) % 2 else INK)
    for x in range(x0, x0 + 10):
        c.px(x, 23, frame if (x // 2) % 2 else INK)
    c.rect(x0 + 1, 24, x0 + 8, 46, STEEL)
    c.rect(x0 + 1, 24, x0 + 1, 46, PEWTER)
    c.rect(x0 + 3, 27, x0 + 6, 30, INK)
    c.rect(x0 + 4, 28, x0 + 5, 29, glass)
    c.rect(x0 + 2, 35, x0 + 7, 35, INK)


def cabin(c: Canvas, w: int, door_col: int, stripe: tuple[str, str] = (LIME, FOREST)) -> None:
    """Fyndtrådar's cabin of the space station port, `w` wide: a hull roof of pewter plates with a vent, cloud walls in panels with a
    porthole on space a column (none in `door_col`), a band in the town's colour (`stripe`, lit and shade) over a pewter skirt, a slate plinth."""
    c.rect(0, 0, w - 1, 47, INK)
    c.rect(1, 1, w - 2, 13, PEWTER)
    for x in range(8, w - 1, 8):
        c.rect(x, 1, x, 13, SLATE)
    c.rect(1, 1, w - 2, 1, CLOUD)
    c.rect(1, 13, w - 2, 14, SLATE)
    for x in range(4, w - 4, 16):
        c.rect(x, 5, x + 4, 8, INK)
        c.rect(x + 1, 6, x + 3, 6, STEEL)
        c.rect(x + 1, 7, x + 3, 7, STEEL)
    c.rect(1, 16, w - 2, 31, CLOUD)
    for x in range(8, w - 1, 8):
        c.rect(x, 18, x, 31, MIST)
    c.rect(1, 16, w - 2, 17, MIST)
    c.rect(1, 32, w - 2, 33, MIST)
    c.rect(1, 34, w - 2, 36, stripe[0])
    c.rect(1, 36, w - 2, 36, stripe[1])
    c.rect(1, 37, w - 2, 44, PEWTER)
    c.rect(1, 37, w - 2, 37, MIST)
    c.rect(1, 45, w - 2, 46, SLATE)
    for x0 in range(0, w, 16):
        if x0 == door_col:
            continue
        c.ellipse(x0 + 8, 24, 5.0, 5.0, INK)          # a porthole on space: a pewter rim, navy glass with a star and an ice glint
        c.ellipse(x0 + 8, 24, 4.0, 4.0, PEWTER)
        c.ellipse(x0 + 8, 24, 3.2, 3.2, NAVY)
        c.pts(ICE, (x0 + 6, 22), (x0 + 7, 22), (x0 + 6, 23))
        c.px(x0 + 9, 26, PAPER)


def front_f() -> Canvas:
    """Fyndtrådar, the space station port: a cabin with portholes on the stars and a lime band, the deals' colour, and a hatch."""
    c = Canvas(64, 48)
    cabin(c, 64, D)
    hatch(c, D + 3)
    return c


def works(c: Canvas, w: int, door_col: int) -> None:
    """Grafikkort's works on the dark industrial station, `w` wide: a slate roof with a hot pipe along it and a vent a column, steel walls
    in panels with an orange heat window a column (none in `door_col`), a band of hazard stripes, a slate base."""
    c.rect(0, 0, w - 1, 47, INK)
    c.rect(1, 1, w - 2, 13, SLATE)
    c.rect(1, 1, w - 2, 1, STEEL)
    c.rect(1, 5, w - 2, 7, RUST)
    c.rect(1, 5, w - 2, 5, ORANGE)
    c.rect(1, 7, w - 2, 7, MAROON)
    for x in range(6, w - 4, 16):
        c.rect(x, 9, x + 5, 12, INK)
        c.rect(x + 1, 10, x + 4, 10, STEEL)
    c.rect(1, 14, w - 2, 14, DUSK)
    c.rect(1, 16, w - 2, 46, STEEL)
    for x in range(8, w - 1, 8):
        c.rect(x, 16, x, 36, SLATE)
    c.rect(1, 16, w - 2, 17, SLATE)
    c.rect(1, 26, w - 2, 26, SLATE)
    for x0 in range(0, w, 16):
        if x0 == door_col:
            continue
        c.rect(x0 + 4, 20, x0 + 11, 24, INK)
        c.rect(x0 + 5, 21, x0 + 10, 23, ORANGE)
        c.rect(x0 + 5, 23, x0 + 10, 23, MAROON)
        c.pts(PEWTER, (x0 + 2, 30), (x0 + 13, 30))
    for x in range(1, w - 1):
        c.px(x, 37, GOLD if x % 4 < 2 else INK)
        c.px(x, 38, GOLD if (x + 1) % 4 < 2 else INK)
    c.rect(1, 39, w - 2, 46, SLATE)
    c.rect(1, 39, w - 2, 39, STEEL)


def front_g() -> Canvas:
    """Grafikkort, the dark industrial station: gunmetal works with a hot pipe on the roof, windows glowing with the heat, hazard
    stripes, a hatch with an orange window and a red warning light over it."""
    c = Canvas(64, 48)
    works(c, 64, D)
    hatch(c, D + 3, glass=ORANGE)
    c.rect(D + 6, 18, D + 9, 19, RED)
    c.px(D + 6, 18, ORANGE)
    return c


def habitat(c: Canvas, w: int, door_col: int) -> None:
    """Kylning's habitat module on the ice moon, `w` wide: a vaulted white roof in bands from lit to shade with ribs, a solar panel on a
    wide one's right end, icicles under the eave, cloud walls in panels with a frosted round window a column (none in `door_col`), a
    teal band over a pewter skirt, a steel plinth."""
    c.rect(0, 0, w - 1, 47, INK)
    for y in range(1, 15):
        c.rect(1, y, w - 2, y, CLOUD if y < 4 else MIST if y < 9 else PEWTER if y < 13 else STEEL)
    c.rect(1, 1, w - 2, 1, PAPER)
    for x in range(12, w - 1, 16):
        c.rect(x, 1, x, 14, PEWTER)
    if w >= 48:
        c.rect(w - 15, 3, w - 4, 10, INK)
        c.rect(w - 14, 4, w - 5, 9, NAVY)
        for x in range(w - 14, w - 4, 3):
            c.rect(x, 4, x, 9, AZURE)
        c.rect(w - 14, 6, w - 5, 6, AZURE)
    c.rect(1, 15, w - 2, 15, INK)
    c.rect(1, 16, w - 2, 33, CLOUD)
    c.rect(1, 16, w - 2, 17, MIST)
    for x in range(8, w - 1, 8):
        c.rect(x, 18, x, 33, MIST)
    for x in range(3, w - 2, 5):                         # icicles under the eave, of three lengths
        c.rect(x, 16, x, 16 + (x * 7) % 3, ICE)
    c.rect(1, 34, w - 2, 36, AQUA)
    c.rect(1, 36, w - 2, 36, TEAL)
    c.rect(1, 37, w - 2, 44, PEWTER)
    c.rect(1, 45, w - 2, 46, STEEL)
    for x0 in range(0, w, 16):
        if x0 == door_col:
            continue
        c.ellipse(x0 + 8, 25, 4.5, 4.5, INK)
        c.ellipse(x0 + 8, 25, 3.5, 3.5, ICE)
        c.ellipse(x0 + 8.6, 25.6, 2.4, 2.4, AZURE)
        c.px(x0 + 6, 23, PAPER)


def front_k() -> Canvas:
    """Kylning, the ice moon colony: a white habitat with a solar panel, icicles, frosted windows, a teal band and a hatch."""
    c = Canvas(64, 48)
    habitat(c, 64, D)
    hatch(c, D + 3, glass=AQUA)
    return c


# ------------------------------------------------------------------- Marknad: the market hall at night under neon
def front_m() -> Canvas:
    """Marknad, the neon night market: the brick market hall at night (`night`: every colour a step darker, the windows lit gold and
    orange), and on its roof three neon signs on ink boards, a quote, a like and a reply, one on every column but the door's."""
    c = Canvas(64, 48, night(market_hall().rows(), keep=GOLD + OCHRE))
    for x0 in (L, M, R):
        c.rect(x0 + 2, 2, x0 + 13, 12, INK)
    neon(c, bubble(L + 3, 3), SKY, NAVY)
    neon(c, thumb(M + 5, 3), RED, MAROON)
    neon(c, arrow(R + 4, 4), LIME, FOREST)
    return c


# ------------------------------------------------------------------- the two landmark halls (96x48, six tiles, the door is the third)
def hall_d() -> Canvas:
    """Beigetornet's hall in Stationära datorer: two wings of the town's post cards (the avatar on the left one, the like on the right)
    on either side of the boss himself, a beige tower case that stands to the top of the front. The tower's drive bays are its upper
    windows, its floppy drive over the door is the angry face (two red LEDs under ink brows), the power button and a grille are on its
    right half, and its door is the town's sliding door. The door is the third column's, as on every front."""
    c = Canvas(96, 48)
    for x0 in (0, 64):
        w = Canvas(32, 48)
        post_card(w, 32, -1, BEIGE, avatar=x0 == 0, like=x0 == 64)
        c.stamp(w.rows(), x0, 0)
    c.rect(32, 0, 63, 47, INK)
    c.rect(33, 1, 62, 46, CREAM)
    c.rect(33, 1, 62, 1, PAPER)
    c.rect(60, 2, 62, 46, SAND)
    for y in (4, 9):                                    # two 5.25" bays: a sand bezel round an ink slot, an eject button
        c.rect(35, y, 58, y + 3, SAND)
        c.rect(36, y + 1, 57, y + 2, INK)
        c.rect(54, y + 1, 56, y + 1, STEEL)
    c.rect(37, 16, 47, 21, SAND)                        # the floppy drive over the door: its slot is the mouth
    c.rect(38, 19, 46, 19, INK)
    for x, brow in ((38, ((37, 13), (38, 13), (39, 14))), (44, ((47, 13), (46, 13), (45, 14)))):
        c.rect(x, 15, x + 1, 16, RED)                   # the LEDs, angry
        for bx, by in brow:
            c.px(bx, by, INK)
    c.rect(52, 26, 56, 30, INK)                         # the power button
    c.rect(53, 27, 55, 29, GOLD)
    c.px(54, 28, OCHRE)
    for y in range(34, 44, 2):                          # the grille
        for x in range(51, 59, 2):
            c.px(x + (y // 2) % 2, y, BROWN)
    slide_door(c, 35, BEIGE, badge=False)
    return c


def hall_o() -> Canvas:
    """Stortrollet's hall in Övriga ämnen: a big top in the neon grid, its canvas plum and dusk in stripes that fan out from the peak with
    a violet neon tube along both slopes, rising to a gold crown on a pole over the door; a scalloped fringe under a gold trim; walls of
    dusk panels with violet tubes and the troll's notes pinned to them (paper, no words); a plum stage under it; over the door a plum
    banner with the gold crown, and the neon sliding door."""
    c = Canvas(96, 48)
    peak = (40, 3)
    left, right = (0, 9), (96, 10)
    c.rect(0, 15, 95, 47, INK)
    c.poly([(left[0], left[1] - 1), (peak[0], peak[1] - 1), (right[0], right[1] - 1), (right[0], 13), (left[0], 13)], INK)
    top = Canvas(96, 48)
    top.poly([left, peak, right, (right[0], 13), (left[0], 13)], PLUM)
    for y in range(48):                                 # the stripes fan out from the peak, eight a side
        for x in range(96):
            if top.get(x, y) == ".":
                continue
            a = math.atan2(y + 0.5 - peak[1], x + 0.5 - peak[0])
            top.px(x, y, PLUM if int(a / math.pi * 16) % 2 == 0 else DUSK)
            if top.get(x, y - 1) == ".":
                top.px(x, y, VIOLET)                    # the neon tube along the slopes
    c.stamp(top.rows(), 0, 0)
    for x in range(1, 95):                              # a gold trim where the canvas meets the fringe
        c.px(x, 12, GOLD)
    c.rect(40, 0, 40, 3, INK)                           # the pole and the crown on it
    c.rect(38, 1, 42, 2, GOLD)
    c.pts(GOLD, (38, 0), (40, 0), (42, 0))
    for x0 in range(0, 96, 8):                          # the fringe: a scallop every 8 px
        col = PLUM if x0 // 8 % 2 == 0 else DUSK
        c.rect(x0, 13, x0 + 7, 15, INK)
        c.rect(x0 + 1, 13, x0 + 6, 14, col)
        c.rect(x0 + 2, 15, x0 + 5, 15, col)
        c.rect(x0 + 3, 16, x0 + 4, 16, INK)
    c.rect(1, 16, 94, 42, DUSK)                         # the walls: dusk panels with a violet tube on each panel's left
    c.rect(1, 16, 94, 17, INK)
    for x0 in range(0, 96, 8):
        c.rect(x0 + 1, 18, x0 + 1, 42, VIOLET)
    c.rect(1, 43, 94, 43, INK)                          # the stage: plum boards on an ink edge
    c.rect(1, 44, 94, 46, PLUM)
    for x in range(5, 95, 12):
        c.rect(x, 44, x, 46, INK)
    for x0, y0, w, h in ((4, 22, 9, 9), (19, 25, 10, 8), (52, 21, 10, 9), (68, 25, 9, 8), (82, 21, 10, 9)):   # the troll's notes
        c.rect(x0, y0, x0 + w - 1, y0 + h - 1, INK)
        c.rect(x0 + 1, y0 + 1, x0 + w - 2, y0 + h - 2, PAPER)
        dashes(c, x0 + 2, y0 + 3, [w - 5], INK, 0)
        dashes(c, x0 + 2, y0 + 5, [w - 6], INK, 0)
        c.px(x0 + w // 2, y0, GOLD)
    c.rect(34, 17, 45, 22, INK)                         # the banner over the door, the crown on it
    c.rect(35, 18, 44, 21, PLUM)
    c.rect(37, 20, 42, 21, GOLD)
    c.pts(GOLD, (37, 19), (39, 19), (40, 19), (42, 19))
    slide_door(c, 35, VIOLET_NEON, badge=False)
    return c


# ------------------------------------------------------------------- the locked front: a door barred by light and a closed sign
def door_boarded() -> list[str]:
    """The overlay of a locked house's door tile, in the place of `ov_door_building`: two slate emitters either side of the door (which
    every front draws at x 3 to 12) with three red light bars between them, and a no-entry sign in the middle."""
    c = Canvas(16, 16)
    for x in (1, 13):
        c.rect(x, 0, x + 1, 15, SLATE)
        c.rect(x, 0, x, 15, PEWTER)
    for y in (2, 7, 12):
        c.rect(3, y, 12, y, RED)
        c.rect(3, y + 1, 12, y + 1, MAROON)
        c.pts(ORANGE, (2, y), (13, y))
    c.rect(5, 4, 10, 10, INK)
    c.rect(6, 5, 9, 9, RED)
    c.rect(6, 7, 9, 7, PAPER)
    c.outline(INK)
    return c.rows()


def sign_closed(lift: int) -> list[str]:
    """The sign beside a locked house's door (`ov_sign_closed`), on the post of `ov_sign_door`: a red holo panel, hazard stripes over a
    line of print, Under uppbyggnad. It stands still; both frames are the same."""
    from forge_art.tilesets_map import signpost         # here: tilesets_map imports this module
    b = Canvas(12, 8)
    b.rect(0, 0, 11, 7, RED)
    b.rect(1, 1, 10, 4, ORANGE)
    for x in range(1, 11):                              # the hazard stripes, slanting
        for y in range(1, 5):
            if (x + y) % 4 < 2:
                b.px(x, y, INK)
    b.rect(1, 5, 10, 6, INK)
    b.rect(2, 5, 4, 5, PAPER)
    b.rect(6, 5, 8, 5, PAPER)
    return signpost(b)


def barrier_stub() -> list[str]:
    """A stub road's closed gate (`locked_road`): the trestle of `ov_barrier` in orange and ink hazard stripes with a red lamp, and a
    notice hung under the bar."""
    from forge_art import tilesets_map                  # here, as `sign_closed` does: tilesets_map imports this module
    c = tilesets_map.trestle((ORANGE, INK), (BROWN, INK), RED, 4)
    framed(c, 4, 9, 11, 14, PAPER)
    dashes(c, 5, 11, [5], INK, 0)
    dashes(c, 5, 13, [3], INK, 0)
    return c.rows()


# ------------------------------------------------------------------- the open lot: a building slot behind a fence of light
# Three rows by three or four tiles: a slot of dark deck plating inside a fence of light, the town's paving showing outside it (the
# pieces are transparent there). The fence stands in the 3/4 view of the houses: the back fence's emitters stand on the slot's far edge,
# the front fence's on the near edge, and the side fences are a line of emitters with their beams running north; an emitter is every
# 8 px and a middle tile has its emitter at x 7 to 8, so a seam never cuts one. The mid row holds a holo board with a plus, a new thread
# to start, and, on a four-wide lot, a stack of two cargo boxes. Eight colours a piece at most (`forge.py`, the map's pieces).
def _fence_post(c: Canvas, x: int, y0: int, y1: int) -> None:
    """An emitter 2 wide from `y0` to `y1` in its ink contour: slate with a pewter light on its left and an azure light on top."""
    p = Canvas(4, y1 - y0 + 3)
    p.rect(1, 1, 2, y1 - y0 + 1, SLATE)
    p.rect(1, 2, 1, y1 - y0 + 1, PEWTER)
    p.rect(1, 1, 2, 1, AZURE)
    p.outline(INK)
    c.stamp(p.rows(), x - 1, y0 - 1)


def _fence_rails(c: Canvas, x0: int, x1: int, y: int) -> None:
    """Two beams of light across, at `y` and 4 rows under it: sky with an azure glow under it."""
    for yy in (y, y + 4):
        c.rect(x0, yy, x1, yy, SKY)
        c.rect(x0, yy + 1, x1, yy + 1, AZURE)


def _deck(c: Canvas, x0: int, y0: int, x1: int, y1: int, seed: int) -> None:
    """The slot's deck: dusk plates with slate joints every 8 px and a few slate rivets."""
    c.rect(x0, y0, x1, y1, DUSK)
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if x % 8 == 7 or y % 8 == 7:
                c.px(x, y, SLATE)
    for i in range(3):
        h = ((seed + 1) * 2654435761 + i * 40503) & 0xFFFFFF
        c.px(x0 + h % (x1 - x0 + 1), y0 + (h >> 8) % (y1 - y0 + 1), INK)


def _crate(w: int, h: int) -> Canvas:
    """A cargo box in 3/4 view: a pewter lid, steel sides with a slate rib across and the right side in the shade, a lime light, in its
    ink contour."""
    k = Canvas(w + 2, h + 2)
    k.rect(1, 1, w, h, STEEL)
    k.rect(1, 1, w, 2, PEWTER)
    k.rect(w, 3, w, h, SLATE)
    k.rect(2, 3 + (h - 3) // 2, w - 1, 3 + (h - 3) // 2, SLATE)
    k.px(2, h, LIME)
    k.outline(INK)
    return k


def _lot_cell(part: str) -> Canvas:
    """One piece by its row (`t`, `m`, `b`) and place (`l`, `m`, `r`, and `a` the board, `b` the boxes in the mid row)."""
    row, place = part[0], part[1]
    c = Canvas(16, 16)
    left, right = place == "l", place == "r"
    ex0, ex1 = (3, 15) if left else (0, 12) if right else (0, 15)     # the deck inside the side fences
    if row == "t":
        _deck(c, ex0, 9, ex1, 15, {"l": 1, "m": 2, "r": 3}[place])
        _fence_rails(c, ex0 - (1 if left else 0), ex1 + (1 if right else 0), 4)
        if left or right:                                   # the corner emitter, and the side fence running on south from it
            _fence_post(c, 2 if left else 12, 2, 15)
        else:
            _fence_post(c, 7, 2, 11)
    elif row == "m":
        _deck(c, ex0, 0, ex1, 15, {"l": 4, "a": 5, "b": 6, "r": 7}[place])
        if left or right:
            _fence_post(c, 2 if left else 12, 0, 15)
        elif place == "a":                                  # the holo board: a plus on navy, a new thread to start, on an emitter
            b = Canvas(14, 15)
            b.rect(6, 8, 7, 13, SLATE)
            b.rect(6, 8, 6, 13, PEWTER)
            b.rect(1, 1, 12, 8, AZURE)
            b.rect(2, 2, 11, 7, NAVY)
            b.rect(6, 3, 7, 6, ICE)
            b.rect(4, 4, 9, 5, ICE)
            b.outline(INK)
            c.stamp(b.rows(), 1, 0)
        else:                                               # two cargo boxes, one on the other
            c.stamp(_crate(11, 7).rows(), 1, 7)
            c.stamp(_crate(7, 5).rows(), 3, 1)
    else:
        _deck(c, ex0, 0, ex1, 6, {"l": 8, "m": 9, "r": 10}[place])
        _fence_rails(c, ex0 - (1 if left else 0), ex1 + (1 if right else 0), 6)
        if left or right:
            _fence_post(c, 2 if left else 12, 0, 13)
        else:
            _fence_post(c, 7, 4, 13)
    return c


def lot_top(part: str) -> list[str]:
    """The back fence: part is `l`, `m` or `r`."""
    return _lot_cell("t" + part).rows()


def lot_mid(part: str) -> list[str]:
    """The deck between the fences. `l` and `r` are the side fences, `a` (the board) and `b` (the boxes) the deck."""
    return _lot_cell("m" + part).rows()


def lot_bottom(part: str) -> list[str]:
    """The front fence: beams across with the deck behind them."""
    return _lot_cell("b" + part).rows()


LOT = {"tl": lot_top("l"), "tm": lot_top("m"), "tr": lot_top("r"),
       "ml": lot_mid("l"), "ma": lot_mid("a"), "mb": lot_mid("b"), "mr": lot_mid("r"),
       "bl": lot_bottom("l"), "bm": lot_bottom("m"), "br": lot_bottom("r")}
