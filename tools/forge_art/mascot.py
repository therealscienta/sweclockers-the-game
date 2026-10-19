"""Swec-gubben (docs/ART-BIBLE.md section 3). Own shapes, nothing traced.

Colours: 0 ink, 6 sand (skin), 4 paper (shirt, tufts, lens centres),
1 dusk (tie, trousers). The battle portrait adds 3 mist and 5 brown.
"""
import re

from forge_art.pix import Asset, Canvas, grid

# ---------------------------------------------------------------- overworld
# Rows 0-10 are the head and never change between frames of one direction.
HEAD_D = grid("""
.....000000.....
...0044666600...
.44666666666644.
4406666666666044
.40600066000604.
..060400004060..
..060006600060..
..066066660660..
...0660000660...
....06666660....
.....000000.....
""")

HEAD_U = grid("""
.....000000.....
...0044666600...
.44666666666644.
4406666666666044
.40666666666604.
..066666666660..
..066666666660..
..066666666660..
...0666666660...
....06666660....
.....000000.....
""")

HEAD_R = grid("""
.....000000.....
...0044666600...
.446666666660...
4406666666660...
.406666666000...
..06660000040...
..06666666000...
..0666666606 0...
...066666660....
....0666660.....
.....00000......
""".replace(" ", ""))


def build(head, body):
    rows = head + body
    return rows + ["." * 16] * (16 - len(rows))


# front bodies (rows 11..)
SHIRT_D = "...0444114440..."
SHIRT_U = "...0444444440..."
LEGS_STAND = ["....01100110....", "....000..000...."]
LEGS_L_DOWN = ["....0110.000....", "....000........."]
LEGS_R_DOWN = ["....000.0110....", ".........000...."]
LEGS_PASS_A = ["....01101110....", ".....000000....."]
LEGS_PASS_B = ["....01110110....", ".....000000....."]


# The Art Bible's dusk tie and trousers vanish on dusk floors (Startsidan, Fyndtrådar). Two fixes within
# the four-colour budget were compared at the run 2 style review:
#   dusk:  the Art Bible as drawn
#   steel: tie and trousers steel (2) instead of dusk
#   rim:   the first pixel of every trouser run is paper (4), a lit edge on the left
# Dennis picked steel. STYLE is what ships; the portrait keeps its dusk, which reads on the steel-or-lighter backdrops.
LEG_STYLES = ("dusk", "steel", "rim")
STYLE = "steel"


def _dress(shirt, legs, style):
    if style == "steel":
        return shirt.replace("1", "2"), [r.replace("1", "2") for r in legs]
    if style == "rim":
        lit = lambda r: re.sub(r"(?<!1)1", "4", r)
        return shirt, [lit(r) for r in legs]
    return shirt, legs


def front(head, shirt, legs, n_shirt=3, style="dusk"):
    shirt, legs = _dress(shirt, legs, style)
    return build(head, [shirt] * n_shirt + legs)


def walk(head, shirt, style="dusk"):
    # contact, passing, contact, passing; on passing frames the body rises
    # 1 px (the shirt loses a row and the feet leave row 15), the head stays
    return [
        front(head, shirt, LEGS_L_DOWN, 3, style),
        front(head, shirt, LEGS_PASS_A, 2, style),
        front(head, shirt, LEGS_R_DOWN, 3, style),
        front(head, shirt, LEGS_PASS_B, 2, style),
    ]


# profile bodies (rows 11..), tie hangs as a dusk column at the front
SHIRT_R = "....0444110....."
SHIRT_R_PASS = "....0441110....."
R_STAND = [".....01110......", ".....0000000...."]
R_CONTACT_A = ["....0110.0110...", "...000..0000...."]
R_CONTACT_B = ["....0110.0110...", "....000..0000..."]
R_PASS = [".....011110.....", ".....000000....."]


def prof(shirt, legs, n=3, style="dusk"):
    shirt, legs = _dress(shirt, legs, style)
    return build(HEAD_R, [shirt] * n + legs)


def overworld(style):
    return {
        "idle_d": [front(HEAD_D, SHIRT_D, LEGS_STAND, 3, style)],
        "idle_u": [front(HEAD_U, SHIRT_U, LEGS_STAND, 3, style)],
        "idle_r": [prof(SHIRT_R, R_STAND, 3, style)],
        "walk_d": walk(HEAD_D, SHIRT_D, style),
        "walk_u": walk(HEAD_U, SHIRT_U, style),
        "walk_r": [
            prof(SHIRT_R, R_CONTACT_A, 3, style),
            prof(SHIRT_R_PASS, R_PASS, 2, style),
            prof(SHIRT_R, R_CONTACT_B, 3, style),
            prof(SHIRT_R_PASS, R_PASS, 2, style),
        ],
    }


swec_ov = Asset("swec_ov", overworld(STYLE))


# ------------------------------------------------------------------ battle
# 32x32, three-quarter view facing up and right (toward the enemy).
# Colours: 0 ink, 1 dusk, 3 mist, 4 paper, 5 brown, 6 sand. Light from the top left.
INK, DUSK, MIST, PAPER, BROWN, SAND = "0", "1", "3", "4", "5", "6"

LENS_NEAR = ["..000..", ".04440.", "0440040", "0440040", "0444440", ".04440.", "..000.."]
LENS_FAR = ["..00..", ".0440.", "040040", "040040", "044440", ".0440.", "..00.."]
MOUTH = ["0.......0", ".0.....0.", "..00000.."]


def _skin(nx, ny):
    d = nx * -0.55 + ny * -0.83
    return PAPER if d > 0.90 else BROWN if d < -0.80 else SAND


def _paper(nx, ny):
    return MIST if (nx * 0.5 + ny * 0.86) > 0.40 else PAPER


def portrait(mode):
    """mode: idle1, idle2 (shoulders 1 px lower, glint on the far lens),
    attack (lunge 3 px, pointing arm, tie flipped back), hurt (leans back,
    dash eyes, flat mouth, tufts 1 px out)."""
    c = Canvas(32, 32)
    hx = hy = bx = by = out = 0
    ox = 1
    if mode == "idle2":
        hy = by = 1
    elif mode == "attack":
        ox = 4
    elif mode == "hurt":
        hx, bx, out = -2, -1, 1
    # legs and shoes, toes to the right
    c.rect(11 + ox, 26, 13 + ox, 28, DUSK)
    c.rect(16 + ox, 26, 18 + ox, 28, DUSK)
    c.rect(10 + ox, 29, 14 + ox, 30, BROWN)
    c.rect(16 + ox, 29, 20 + ox, 30, BROWN)
    # torso, shaded on the right and below
    tx = ox + bx
    c.poly([(11 + tx, 19.5 + by), (19 + tx, 19.5 + by), (21.5 + tx, 22 + by), (20.5 + tx, 27 + by),
            (10.5 + tx, 27 + by), (9.5 + tx, 22 + by)], PAPER)
    c.rect(18 + tx, 22 + by, 20 + tx, 26 + by, MIST)
    c.rect(11 + tx, 26 + by, 19 + tx, 26 + by, MIST)
    c.rect(10 + tx, 22 + by, 10 + tx, 25 + by, MIST)
    c.pts(MIST, (13 + tx, 19 + by), (18 + tx, 19 + by))
    if mode == "attack":
        for dy in (21, 22, 23):
            c.line(14 + tx, dy, 6 + tx, dy - 2, INK)
        c.line(14 + tx, 22, 7 + tx, 20, DUSK)
        c.line(13 + tx, 22, 8 + tx, 21, DUSK)
        c.pts(INK, (5 + tx, 19), (5 + tx, 20))
        c.rect(14 + tx, 20, 16 + tx, 21, DUSK)
        c.line(19 + tx, 22, 22 + tx, 19, PAPER)       # arm out
        c.line(19 + tx, 23, 22 + tx, 20, PAPER)
        c.line(19 + tx, 24, 22 + tx, 21, MIST)
        c.rect(23 + tx, 17, 25 + tx, 19, SAND)
        c.pts(SAND, (26 + tx, 16))
        c.rect(23 + tx, 19, 25 + tx, 19, BROWN)
    else:
        c.rect(14 + tx, 20 + by, 17 + tx, 21 + by, INK)
        c.rect(15 + tx, 20 + by, 16 + tx, 21 + by, DUSK)
        c.rect(14 + tx, 22 + by, 17 + tx, 25 + by, INK)
        c.rect(15 + tx, 22 + by, 16 + tx, 25 + by, DUSK)
        c.pts(INK, (15 + tx, 26 + by), (16 + tx, 26 + by))
    # head, then tufts over its edge
    c.ellipse(14.5 + ox + hx, 10.5 + hy, 9.5, 8.5, SAND, _skin)
    c.ellipse(5.5 + ox + hx - out, 10 + hy, 2.2, 3.2, PAPER, _paper)
    c.ellipse(24 + ox + hx + out, 10 + hy, 1.8, 2.8, PAPER, _paper)
    gx, gy = ox + hx, 6 + hy
    near, far = [list(r) for r in LENS_NEAR], [list(r) for r in LENS_FAR]
    near, far = ["".join(r) for r in near], ["".join(r) for r in far]
    if mode in ("idle1", "attack"):
        near[1] = ".03340."
    if mode == "idle2":
        far[1] = ".0330."
    if mode == "hurt":
        near[2], near[3] = "0444440", "0400040"
        far[2], far[3] = "044440", "040040"
    c.stamp(near, 8 + gx, gy)
    c.stamp(far, 17 + gx, gy)
    c.rect(15 + gx, gy + 3, 16 + gx, gy + 3, INK)       # bridge
    c.rect(5 + gx - out, gy + 3, 7 + gx, gy + 3, INK)   # temple arm into the tuft
    c.pts(BROWN, (16 + gx, gy + 6), (16 + gx, gy + 7))  # nose shade
    if mode == "hurt":
        c.rect(13 + gx, gy + 9, 16 + gx, gy + 9, INK)
    else:
        c.stamp(MOUTH, 11 + gx, gy + 8)
    c.outline(INK)
    return c.rows()


swec_battle = Asset("swec_battle", {
    "idle": [portrait("idle1"), portrait("idle2")],
    "attack": [portrait("attack")],
    "hurt": [portrait("hurt")],
})



# ---------------------------------------------------------------- side view
# 16x16, facing right, for the boss stages (docs/ART-BIBLE.md section 3). The overworld profile's four colours
# (0 ink, 2 steel, 4 paper, 6 sand) and the same head language: a bald dome, one paper tuft at the back, one round
# lens with its arm back to the tuft, a smile and a nose to read as a profile. The head is a row shorter than the
# overworld one so the legs have room to scissor and tuck. Each pose is drawn from shapes and outlined once.
INK_, STEEL_, PAPER_, SAND_ = "0", "2", "4", "6"


def _side(legs, oy=0, hx=0, tx=0, tie=None, mood="smile", glint=False, line=False):
    """One pose. `legs` is a list of steel rectangles (x0, y0, x1, y1). `oy` lowers the head and torso (the run's
    contact frames sit 1 px lower than its passing frames), `hx` moves the head and `tx` the torso (the run leans
    1 px). `tie` lists the tie pixels that stream away from the chest; None keeps the front column. `mood` is
    smile or hurt, `glint` puts the paper flash on the lens and `line` is the stomp's speed line."""
    c = Canvas(16, 16)
    for x0, y0, x1, y1 in legs:
        c.rect(x0, y0, x1, y1, STEEL_)
    c.rect(5 + tx, 10 + oy, 9 + tx, 11 + oy, PAPER_)          # shirt
    c.rect(5 + tx, 12 + oy, 9 + tx, 12 + oy, STEEL_)          # trousers
    if tie is None:
        c.rect(8 + tx, 10 + oy, 9 + tx, 11 + oy, STEEL_)
    else:
        c.pts(STEEL_, *[(x + tx, y + oy) for x, y in tie])
    hy = oy
    c.ellipse(8 + hx, 4.6 + hy, 5.4, 4.0, SAND_)              # head
    c.pts(SAND_, (13 + hx, 5 + hy))                           # the nose
    c.pts(PAPER_, (5 + hx, 1 + hy), (6 + hx, 1 + hy), (4 + hx, 2 + hy))   # dome gleam
    c.rect(2 + hx, 3 + hy, 3 + hx, 5 + hy, PAPER_)            # the tuft
    c.outline(INK_)
    up = 1 if mood == "hurt" else 0                           # hurt: the glasses are pushed up the dome
    if mood != "hurt":
        c.rect(4 + hx, 3 + hy, 8 + hx, 3 + hy, INK_)          # the lens arm, back to the tuft
    c.rect(9 + hx, 2 + hy - up, 11 + hx, 4 + hy - up, INK_)   # the lens ring
    c.px(10 + hx, 3 + hy - up, PAPER_)
    if glint:
        c.pts(PAPER_, (10 + hx, 2 + hy), (9 + hx, 3 + hy))
    if mood == "smile":
        c.pts(INK_, (9 + hx, 6 + hy), (10 + hx, 7 + hy), (11 + hx, 6 + hy))
    else:
        c.pts(INK_, (9 + hx, 6 + hy), (10 + hx, 6 + hy), (9 + hx, 7 + hy))   # an ink "o" with the jaw outline
    if line:
        c.pts(PAPER_, (6 + hx, 0), (7 + hx, 0))
    return c.rows()


# legs: standing, the four run frames (contact, passing, contact, passing), jump, fall, stomp
STAND = [(5, 13, 6, 14), (8, 13, 9, 14), (10, 14, 10, 14)]
RUN = [   # contact, passing (one foot planted, the other lifted past it), contact, passing
    [(4, 13, 5, 13), (3, 14, 4, 14), (9, 13, 10, 13), (10, 14, 11, 14)],
    [(6, 13, 7, 14), (8, 13, 10, 13)],
    [(5, 13, 6, 13), (4, 14, 5, 14), (8, 13, 9, 13), (10, 14, 11, 14)],
    [(8, 13, 9, 14), (5, 13, 7, 13)],
]
# the tie streams back 2 px on frames 1 and 3, 1 px on frames 2 and 4
RUN_TIE = [((9, 10), (8, 10), (7, 11)), ((9, 10), (8, 10)), ((9, 10), (8, 10), (7, 11)), ((9, 10), (8, 10))]
JUMP = [(5, 13, 6, 13), (8, 13, 9, 13), (10, 13, 10, 13)]
FALL = [(4, 13, 5, 14), (9, 13, 10, 14)]
STOMP = [(6, 13, 8, 14)]

swec_side = Asset("swec_side", {
    "idle": [_side(STAND)],
    "run": [_side(legs, hx=1, tx=1, tie=tie) for legs, tie in zip(RUN, RUN_TIE)],
    "jump": [_side(JUMP, tie=((9, 9), (8, 9)))],
    "fall": [_side(FALL, tie=((9, 8), (9, 9)), glint=True)],
    "stomp": [_side(STOMP, oy=1, line=True)],
    "hurt": [_side(STAND, hx=-1, mood="hurt")],
})
ASSETS = [swec_ov, swec_battle, swec_side]
