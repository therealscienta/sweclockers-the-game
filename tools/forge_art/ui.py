"""UI parts, runs 3 and 4 (docs/ART-BIBLE.md section 7). Run 3: the dialogue box nine-slice, the
speaker tab, the continue arrow and the menu cursor. Run 4: the HUD band pieces and Likes icon, the
HP bar and FOCUS pips, the battle menu and plate nine-slices and the intent marker. Five colours at
most. Ink, mist, steel and dusk make the frames, paper the arrow and cursor, so the parts sit on
every area without a colour shift.

Frame look: a forum post card seen from inside. Lit mist rim on the top and left edges, a steel
inner line on the others, a 2 px ink drop shadow to the right and below (the same shadow the wall
tiles throw). Dusk fill is the paper text colour's ground (Art Bible section 1, contrast 11.6).
"""
from forge_art.pix import Asset, Canvas, grid

INK, DUSK, STEEL, MIST, PAPER = "0", "1", "2", "3", "4"


def frame(w: int, h: int, bottom: bool = True, inner: str = STEEL, shadow: int = 2) -> Canvas:
    """A framed panel of w x h pixels. The frame itself is w-`shadow` by h-`shadow`; the last columns
    and rows hold the drop shadow. With `bottom` off (the tab) there is no bottom edge and no shadow
    below. `inner` is the colour of the line inside the lit rim."""
    c = Canvas(w, h)
    xr = w - 1 - shadow                                  # last column of the frame
    yb = h - 1 - shadow if bottom else 10 * h            # last row of the frame (far off the sprite for the tab)
    for y in range(h):
        for x in range(w):
            if x <= xr and y <= yb:                      # inside the frame
                if x in (0, xr) or y == 0 or y == yb:
                    col = INK
                elif x == 1 or y == 1:
                    col = MIST
                elif x == 2 or y == 2 or x == xr - 1 or y == yb - 1:
                    col = inner
                else:
                    col = DUSK
                c.px(x, y, col)
            elif x >= w - shadow and shadow <= y <= (h - 1 if bottom else h - 2 - shadow):
                c.px(x, y, INK)                          # shadow to the right
            elif bottom and y >= h - shadow and x >= shadow:
                c.px(x, y, INK)                          # shadow below
    c.px(0, 0, ".")                                      # knock out three outer corners: slightly rounded
    c.px(xr, 0, ".")
    if bottom:
        c.px(0, yb, ".")
    return c


def dialogue_box() -> list[str]:
    return frame(24, 24).rows()


def nameplate() -> list[str]:
    """24x16: left cap, 8 px middle, right cap. The bottom three rows are plain dusk with the side
    lines running on, so the tab covers the box's top edge (TAB_OVERLAP 3) and the two join up."""
    return frame(24, 16, bottom=False).rows()


ARROW = [
    "........",
    "........",
    "........",
    ".######.",
    "..####..",
    "...##...",
    "........",
    "........",
]
BLANK8 = ["." * 8] * 8


def cursor(x: int) -> list[str]:
    c = Canvas(8, 8)
    for i in range(4):
        c.rect(x + i, i, x + i, 7 - i, PAPER)
    return c.rows()


def arrow() -> list[list[str]]:
    return [[r.replace("#", PAPER) for r in ARROW], BLANK8]


# ------------------------------------------------------------------- run 4
def thumb8() -> list[str]:
    """The 8x8 Likes thumbs-up of the HUD counter: gold with a paper gleam and an orange cuff. Also the
    popup of `like_plus` in fx.py."""
    c = Canvas(8, 8)
    body = ["..4a..",
            "..aa..",
            ".aaaaa",
            "9aaaaa",
            "9aaaaa",
            "9aaaa."]
    c.stamp(body, 1, 1)
    c.outline(INK)
    return c.rows()


def hud_panel(part: str) -> list[str]:
    """8x16 piece of the 160x16 HUD band: ink panel, 1 px mist rim along the bottom (flip it vertically
    for a band that sits at the bottom of the room). The left cap meets the screen edge, so it only
    rounds the corner; the right cap has the rim up its end. Text sits on the two 8 px rows above the rim."""
    c = Canvas(8, 16)
    c.rect(0, 0, 7, 14, INK)
    c.rect(0, 15, 7, 15, MIST)
    if part == "cap_l":
        c.px(0, 15, ".")
        c.px(0, 14, MIST)
    elif part == "cap_r":
        c.rect(7, 0, 7, 15, MIST)
        c.px(7, 15, ".")
        c.px(6, 15, MIST)
        c.px(6, 14, INK)
    return c.rows()


def hp_cell(kind: str) -> list[str]:
    """8x8 piece of the HP bar. The bar is a steel frame 6 px high (rows 1 to 6) round a 4 px tray; the
    cells tile in a row between the two bracket pieces. A fill cell clips to any width (its pattern
    repeats every 2 px). Fill colour carries the state, and so does its pattern (solid, dashed top,
    vertical stripes), so the state never rests on hue alone."""
    c = Canvas(8, 8)
    if kind == "cap_l":                                  # the bracket of `HP[===]`: one steel column that
        c.rect(7, 1, 7, 6, STEEL)                        # closes the frame of the cells next to it. Nothing
        return c.rows()                                  # else, or its lines would run into the label
    if kind == "cap_r":
        c.rect(0, 1, 0, 6, STEEL)
        return c.rows()
    c.rect(0, 1, 7, 1, STEEL)
    c.rect(0, 6, 7, 6, STEEL)
    if kind == "empty":
        c.rect(0, 2, 7, 5, DUSK)
    elif kind == "fill_hi":
        c.rect(0, 2, 7, 4, "c")
        c.rect(0, 5, 7, 5, "b")
    elif kind == "fill_mid":
        c.rect(0, 2, 7, 5, "a")
        c.rect(0, 5, 7, 5, "9")
        for x in range(1, 8, 2):
            c.px(x, 2, DUSK)
    elif kind == "fill_lo":
        c.rect(0, 2, 7, 5, "8")
        for x in range(1, 8, 2):
            c.rect(x, 2, x, 5, "7")
    return c.rows()


def focus_pip(full: bool) -> list[str]:
    """8x8 FOCUS pip: a sky disc with a paper gleam, or the same ring hollow. Shape (full or hollow) and
    colour both tell the two apart."""
    c = Canvas(8, 8)
    c.ellipse(4, 4, 3.2, 3.2, "d")
    if full:
        c.ellipse(4, 4, 2.2, 2.2, "e")
        c.pts(PAPER, (3, 3))
    else:
        c.ellipse(4, 4, 1.7, 1.7, ".")
    return c.rows()


def intent_marker(frame: int) -> list[str]:
    """A red exclamation mark, ink outline, bobbing 1 px (frame 1 sits one row lower)."""
    c = Canvas(8, 8)
    c.rect(3, 1 + frame, 4, 3 + frame, "8")
    c.rect(3, 5 + frame, 4, 5 + frame, "8")
    c.outline(INK)
    return c.rows()


def interact_prompt(frame: int) -> list[str]:
    """The A-button bubble over something the player can talk to or use: a paper speech bubble with a
    gold button and its A, tail pointing down at the target. Frame 1 sits one row lower (the bob)."""
    c = Canvas(16, 16)
    c.rect(2, 0, 13, 9, PAPER)
    for x, y in ((2, 0), (13, 0), (2, 9), (13, 9)):          # rounded corners
        c.px(x, y, ".")
    c.rect(3, 9, 12, 9, MIST)                                # shade along the foot and the right side
    c.rect(13, 1, 13, 8, MIST)
    c.rect(6, 10, 9, 10, PAPER)                              # tail
    c.rect(7, 11, 8, 11, PAPER)
    c.ellipse(8, 4.5, 3.6, 3.6, "a")                         # the button
    c.stamp([".0.", "0.0", "000", "0.0", "0.0"], 7, 2)       # its A
    shifted = Canvas(16, 16)
    shifted.stamp(c.rows(), 0, frame)
    shifted.outline(INK)
    return shifted.rows()


def life_icon(full: bool) -> list[str]:
    """The stage life: the mascot's bald head seen from the front, 8x8, with two round lenses (steel, so they show against
    the face and against the ink HUD band) and the wide smile; a life that is gone is the same head in dusk, with steel
    for its outline. Colours: 0 ink, 6 sand, 2 steel, 4 paper (full) or 1 dusk, 2 steel, 0 ink (empty)."""
    c = Canvas(8, 8)
    c.ellipse(4, 4, 3.1, 3.3, "6" if full else DUSK)
    c.outline(INK if full else STEEL)
    lens = STEEL if full else INK
    c.rect(1, 3, 2, 4, lens)
    c.rect(5, 3, 6, 4, lens)
    if full:
        c.pts(PAPER, (1, 3), (5, 3))                      # a glint on each lens
    c.rect(3, 5, 4, 5, INK if full else STEEL)            # the smile
    return c.rows()


# The bracket pieces sit next to the HP label and the numbers, so each holds its one steel column and nothing else.
assert all(r[:7] == "." * 7 for r in hp_cell("cap_l")) and all(r[1:] == "." * 7 for r in hp_cell("cap_r")), \
    "hp_bar brackets must not draw outside their column"


def boss_pip(full: bool) -> list[str]:
    """The boss's hit pip, 8x8 and 6 px across, on the ink HUD band. A pip that is left is a lit red bead with an orange
    glint and a maroon underside; one that has been hit is an empty steel ring over a dusk tray, so the state shows in
    the shape (solid or hollow), not only in the hue. Colours: 8 red, 9 orange, 7 maroon (full) or 2 steel, 1 dusk."""
    c = Canvas(8, 8)
    c.rect(2, 1, 5, 6, "8" if full else STEEL)
    c.rect(1, 2, 6, 5, "8" if full else STEEL)
    if full:
        c.pts("9", (2, 2), (3, 2), (2, 3))             # the light comes from the top left
        c.rect(2, 6, 5, 6, "7")
        c.pts("7", (6, 4), (6, 5), (5, 5))
    else:
        c.rect(2, 2, 5, 5, DUSK)
    return c.rows()


FLAME8 = grid("""
...8....
..88..8.
..888.88
.8889888
.8899998
.89aa998
.89aaa98
..8998..
""")


def heat_cell(kind: str) -> list[str]:
    """8x8 piece of GrillForce's heat gauge, drawn like the HP bar: a steel frame (rows 1 and 6) round a 4 px tray. The gauge
    is a cap, then four `empty` cells with a fill cell clipped over them from the left. The cap is a small flame, so the gauge
    says what it measures. The state shows in the pattern as well as the hue: `cool` is a smooth gold-over-orange bar, `hot`
    a row of red flames with orange tips over a maroon base, `throttle` sky and navy in level stripes.
    Colours: 2 steel, 1 dusk; cool a, 9; hot 8, 9, 7; throttle e, d; the cap 8, 9, a."""
    c = Canvas(8, 8)
    if kind == "cap":
        c.stamp(FLAME8, 0, 0)
        return c.rows()
    c.rect(0, 1, 7, 1, STEEL)
    c.rect(0, 6, 7, 6, STEEL)
    if kind == "empty":
        c.rect(0, 2, 7, 5, DUSK)
    elif kind == "cool":
        c.rect(0, 2, 7, 3, "a")
        c.rect(0, 4, 7, 5, "9")
    elif kind == "hot":
        c.rect(0, 2, 7, 5, DUSK)
        for x in range(8):
            tip = x % 4 in (1, 2)                      # a flame is two columns wide, the gap between is dusk
            if tip:
                c.px(x, 2, "9")
            c.px(x, 3, "9" if tip else "8")
            c.px(x, 4, "8")
            c.px(x, 5, "7")
    elif kind == "throttle":
        for y, col in ((2, "e"), (3, "d"), (4, "e"), (5, "d")):
            c.rect(0, y, 7, y, col)
    return c.rows()


ASSETS = [
    Asset("dialogue_box", {"nine": [dialogue_box()]}),
    Asset("nameplate", {"tab": [nameplate()]}),
    Asset("dialogue_arrow", {"blink": arrow()}),
    Asset("cursor", {"idle": [cursor(1), cursor(2)]}),
    Asset("interact_prompt", {"bob": [interact_prompt(0), interact_prompt(1)]}),
    Asset("hud_panel", {p: [hud_panel(p)] for p in ("cap_l", "mid", "cap_r")}),
    Asset("hud_like", {"icon": [thumb8()]}),
    Asset("hp_bar", {k: [hp_cell(k)] for k in ("cap_l", "cap_r", "empty", "fill_hi", "fill_mid", "fill_lo")}),
    Asset("focus_pips", {"empty": [focus_pip(False)], "full": [focus_pip(True)]}),
    Asset("battle_menu", {"nine": [frame(24, 24, inner="e").rows()]}),
    Asset("battle_plate", {"nine": [frame(24, 24, shadow=1).rows()]}),
    Asset("intent_marker", {"idle": [intent_marker(0), intent_marker(1)]}),
    Asset("life", {"full": [life_icon(True)], "empty": [life_icon(False)]}),
    Asset("boss_pips", {"full": [boss_pip(True)], "empty": [boss_pip(False)]}),
    Asset("heat_meter", {k: [heat_cell(k)] for k in ("cap", "cool", "hot", "throttle", "empty")}),
]
