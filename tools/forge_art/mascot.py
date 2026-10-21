"""Swec-gubben (docs/ART-BIBLE.md section 3). Own shapes, nothing traced.

Only the 16x16 side view for the boss stages is drawn here. The overworld frames (`swec_ov`, 16x24) are painted: they come from Dennis's
Leonardo picks (cells kept, repeated rows dropped, the walk by hand) and the PNGs under assets/characters/ are their source
(`forge_art/painted.py`, docs/ASSETS.md).

Colours of the 16x16 mascot: 0 ink (outline, tie), 6 sand (skin), 4 paper (shirt V, tufts, lens centres),
2 steel (suit jacket and trousers). The 64x64 battle sprite is painted too (Leonardo art, cleaned by tools/leonardo_clean.py).
"""
from forge_art.pix import Asset, Canvas

# ---------------------------------------------------------------- side view
# 16x16, facing right, for the boss stages (docs/ART-BIBLE.md section 3). The four colours of the first overworld Swec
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
    c.rect(5 + tx, 10 + oy, 9 + tx, 12 + oy, STEEL_)          # jacket and trousers, one steel suit
    c.pts(PAPER_, (9 + tx, 10 + oy), (9 + tx, 11 + oy))       # the shirt in the open jacket
    if tie is None:
        c.rect(8 + tx, 10 + oy, 8 + tx, 11 + oy, INK_)
    else:
        c.pts(INK_, *[(x + tx, y + oy) for x, y in tie])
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
ASSETS = [swec_side]
