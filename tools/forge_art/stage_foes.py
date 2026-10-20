"""Boss-stage enemy sprites, 16x16, facing right (the stage flips them to face left; docs/ART-BIBLE.md section 2).

Each is the small version of its battle portrait: same colours, same prop, four colours per sprite with the ink.
`walk` is the 4-frame cycle the stage plays at 8 fps, `act` the tell and the attack, `hurt` the stomped frame.
"""
from forge_art.pix import Asset, Canvas

INK, DUSK, STEEL, MIST, PAPER = "0", "1", "2", "3", "4"
MAROON, RED, GOLD, FOREST, LIME, SKY, VIOLET, BROWN = "7", "8", "a", "b", "c", "e", "f", "5"


def _lit(base, light, thresh=0.7):
    def f(nx, ny):
        return light if (nx * -0.6 + ny * -0.8) > thresh else base
    return f


# ------------------------------------------------------------------ troll_bait_st
def troll_bait_st(legs=(), arms=(), bob=0, lean=1, mood="grin", mound=0):
    """Betestrollet. Colours: 0 ink, b forest, c lime, 4 paper. `legs` and `arms` are forest rectangles; `mound` hides
    that many rows of the feet behind a lime mound (the pop-out frame)."""
    c = Canvas(16, 16)
    for r in legs:
        c.rect(*r, FOREST)
    c.rect(6 + lean, 9 + bob, 10 + lean, 12 + bob, FOREST)                # tunic
    c.rect(6 + lean, 11 + bob, 10 + lean, 11 + bob, LIME)                 # rope belt
    for r in arms:
        c.rect(*r, FOREST)
    c.poly([(4.5 + lean, 3.5 + bob), (1 + lean, 1.5 + bob), (5 + lean, 6.5 + bob)], FOREST)      # ears
    c.poly([(12.5 + lean, 3.5 + bob), (15.5, 1.5 + bob), (12 + lean, 6.5 + bob)], FOREST)
    c.ellipse(8.5 + lean, 5 + bob, 4.4, 3.9, FOREST, _lit(FOREST, LIME, 0.6))
    c.outline(INK)
    if mood == "hurt":
        c.pts(INK, (6 + lean, 3 + bob), (7 + lean, 4 + bob), (6 + lean, 5 + bob), (10 + lean, 3 + bob), (11 + lean, 4 + bob),
              (10 + lean, 5 + bob))
        c.rect(7 + lean, 7 + bob, 10 + lean, 7 + bob, INK)
    else:
        for ex in (6, 10):                                               # half-lidded eyes
            c.rect(ex + lean, 4 + bob, ex + 1 + lean, 4 + bob, PAPER)
            c.px(ex + 1 + lean, 4 + bob, INK)
            c.rect(ex + lean, 3 + bob, ex + 1 + lean, 3 + bob, INK)
        c.pts(LIME, (8 + lean, 5 + bob), (9 + lean, 5 + bob))            # nose
        if mood == "grin":
            c.rect(7 + lean, 7 + bob, 10 + lean, 7 + bob, INK)
            c.pts(PAPER, (8 + lean, 7 + bob), (10 + lean, 7 + bob))
        else:                                                            # lunge: open mouth
            c.rect(7 + lean, 6 + bob, 10 + lean, 7 + bob, INK)
            c.pts(PAPER, (8 + lean, 6 + bob), (9 + lean, 6 + bob))
    if mound:
        c.rect(0, 16 - mound, 15, 15, LIME)
        c.rect(0, 16 - mound, 15, 16 - mound, INK)
    return c.rows()


BAIT_WALK = [   # a loping run: arms swing against the legs, the body dips on the passing frames
    dict(legs=[(5, 13, 6, 14), (10, 13, 12, 14)], arms=[(4, 9, 5, 11), (11, 9, 13, 10)]),
    dict(legs=[(7, 13, 9, 14)], arms=[(6, 10, 6, 12), (10, 10, 11, 12)], bob=1),
    dict(legs=[(4, 13, 6, 14), (10, 13, 11, 14)], arms=[(11, 9, 12, 11), (4, 10, 5, 11)]),
    dict(legs=[(7, 13, 9, 14)], arms=[(6, 10, 6, 12), (10, 10, 11, 12)], bob=1),
]


# ---------------------------------------------------------------- troll_pedant_st
def troll_pedant_st(legs=(), ruler="side", arm=None, bob=0, mood="prim"):
    """Besserwissern. Colours: 0 ink, f violet (skin), 1 dusk (suit), a gold (monocle, ruler). `ruler` is side (held down),
    up (wound up over the head) or none (thrown)."""
    c = Canvas(16, 16)
    for r in legs:
        c.rect(*r, DUSK)
    c.rect(5, 9 + bob, 10, 12 + bob, DUSK)                                # jacket
    c.pts(VIOLET, (8, 9 + bob), (8, 10 + bob), (9, 9 + bob))             # the neck in the open collar
    c.poly([(5, 3.5 + bob), (2.5, 1.5 + bob), (6.5, 2.5 + bob)], VIOLET)   # swept ear
    c.ellipse(8, 5.2 + bob, 4.0, 3.7, VIOLET)
    c.rect(6, 1 + bob, 10, 1 + bob, DUSK)                                # neat hair
    c.pts(DUSK, (5, 2 + bob), (5, 3 + bob), (10, 2 + bob))
    c.poly([(11.5, 5 + bob), (15.4, 6.6 + bob), (11.5, 7.4 + bob)], VIOLET)   # long prim nose
    if arm:
        c.rect(*arm, VIOLET)
    c.outline(INK)
    c.pts(INK, (6, 4 + bob), (10, 4 + bob))                              # eyes
    c.pts(GOLD, (9, 3 + bob), (10, 3 + bob), (11, 3 + bob), (9, 4 + bob), (11, 4 + bob), (9, 5 + bob), (10, 5 + bob),
          (11, 5 + bob))                                                 # the monocle ring around the right eye
    c.rect(7, 7 + bob, 9, 7 + bob, INK)                                  # prim mouth
    if mood == "shout":
        c.rect(7, 7 + bob, 9, 8 + bob, INK)
    if ruler == "side":
        c.rect(12, 8 + bob, 12, 14 + bob, GOLD)
        c.pts(INK, (12, 9 + bob), (12, 11 + bob), (12, 13 + bob))
    elif ruler == "up":
        c.rect(12, 0, 13, 7, INK)
        c.rect(12, 0, 12, 7, GOLD)
        c.pts(INK, (12, 1), (12, 3), (12, 5))
    return c.rows()


# ---------------------------------------------------------------- troll_whiner_st
def _stack(c, *layers):
    """Composite outlined layers over `c` in order, so a later layer is inked against an earlier one."""
    for layer in layers:
        layer.outline(INK)
        for y in range(c.h):
            for x in range(c.w):
                if layer.get(x, y) != ".":
                    c.px(x, y, layer.get(x, y))


WHINER_CLOUD = [   # the storm cloud: three bumps on a flat belly, drawn in dusk
    "................",
    ".....111........",
    "...1111111.11...",
    "..1111111111111.",
    "...111111111111.",
]


def troll_whiner_st(phase=0, mood="sulk"):
    """Gnällspiken. Colours: 0 ink, 1 dusk (the hunched back and the storm cloud), 3 mist (the face, the hand, the lit rims), e sky (rain). It crawls
    along the floor under its own rain cloud; `phase` 0 to 3 is the crawl (the rain falls one row each frame). The back is dark and the face is light:
    a dark troll on the steel stage was one lump with two mist dots for eyes, and the cloud above it read as its hat. The face now carries the sprite
    (tall eye slits, a big nose and a hanging frown) and the cloud has bumps."""
    c = Canvas(16, 16)
    hurt = mood == "hurt"
    sq = 1 if hurt else 0
    reach = [0, 1, 2, 1][phase]
    lift = [0, 1, 0, 1][phase]
    cl = Canvas(16, 16, WHINER_CLOUD + ["." * 16] * (16 - len(WHINER_CLOUD)))
    back = Canvas(16, 16)
    back.ellipse(5.0, 11.8 + sq, 4.4, 3.4 - sq, DUSK, lambda nx, ny: MIST if (nx * -0.5 + ny * -0.9) > 0.62 else None)   # the hunched back, lit along the ridge
    back.rect(1, 14, 3, 14, DUSK)                                                      # hind foot
    back.rect(4 + lift, 14, 5 + lift, 14, DUSK)                                        # knee under the belly
    head = Canvas(16, 16)
    head.ellipse(10.2, 10.9 + sq, 3.3, 3.2 - sq * 0.6, MIST)                          # the head, hanging low
    head.pts(MIST, (13, 11 + sq), (14, 11 + sq))                                       # a big nose
    head.rect(8 + reach, 14, 12 + reach, 14, MIST)                                     # the reaching hand under the chin
    _stack(c, cl, back, head)
    c.pts(MIST, (6, 1), (5, 2), (4, 3))                                                # the lit rim of the cloud
    if hurt:
        c.rect(9, 10, 10, 10, INK)                                                     # squeezed eyes, an open mouth
        c.rect(12, 10, 13, 10, INK)
        c.rect(10, 12, 12, 13, INK)
    else:
        for i, x in enumerate((4, 7, 10)):
            y = 5 + (phase + i) % 3
            c.pts(SKY, (x, y), (x, y + 1))                                             # rain, in two-pixel streaks
        c.rect(10, 9, 10, 10, INK)                                                     # eyes, tall slits
        c.rect(12, 9, 12, 10, INK)
        c.rect(10, 12, 12, 12, INK)                                                    # a frown
        c.pts(INK, (9, 13), (13, 13))
    return c.rows()


# ------------------------------------------------------------------ bot_spam_st
def bot_spam_st(flap=0, mood="fly"):
    """Spambotten. Colours: 0 ink, 4 paper (envelope), 3 mist (folds, wings), 8 red (stamp). A flying envelope; `flap`
    0 to 3 is the wing beat (up, level, down, level)."""
    c = Canvas(16, 16)
    t = 1 if mood == "hurt" else 0
    tip = [2.5, 7.5, 12.5, 7.5][flap]
    c.poly([(5, 8 + t), (5, 11 + t), (0.5, tip + t)], MIST)                # the wings
    c.poly([(10, 8 + t), (10, 11 + t), (14.5, tip + t)], MIST)
    c.rect(4, 7 + t, 11, 13 + t, PAPER)                                    # the envelope
    c.outline(INK)
    for k in range(4):                                                     # flap lines: a V from the top corners
        c.px(5 + k, 8 + k // 2 + t, MIST)
        c.px(10 - k, 8 + k // 2 + t, MIST)
    c.rect(9, 11 + t, 10, 12 + t, RED)                                     # the stamp
    if mood == "hurt":
        c.pts(INK, (5, 10), (6, 11), (5, 12), (7, 10), (7, 12))
    return c.rows()


# ---------------------------------------------------------------- bot_scalper_st
def bot_scalper_st(legs=(), bob=0, crouch=0, lean=0, mood="idle"):
    """Skalpbotten. Colours: 0 ink, 3 mist (body, lighter than the stage's steel), a gold (price-tag head), 5 brown (sack). `crouch` lowers the body
    (the tell); `lean` throws it forward (the dash)."""
    c = Canvas(16, 16)
    for r in legs:
        c.rect(*r, MIST)
    top = bob + crouch
    c.rect(6 + lean, 7 + top, 10 + lean, 11 + top, MIST)                   # slim body
    c.ellipse(3.5 + lean, 9 + top, 2.8, 3.2, BROWN)                        # the sack on its back
    c.poly([(5 + lean, 4 + top), (7 + lean, 1 + top), (13.5 + lean, 1 + top), (13.5 + lean, 6.5 + top), (7 + lean, 6.5 + top)], GOLD)
    c.outline(INK)
    if mood == "hurt":
        c.pts(INK, (8 + lean, 2 + top), (9 + lean, 3 + top), (8 + lean, 4 + top), (11 + lean, 2 + top), (12 + lean, 3 + top),
              (11 + lean, 4 + top))
    else:
        c.rect(8 + lean, 3 + top, 9 + lean, 3 + top, INK)                  # sly slits
        c.rect(11 + lean, 3 + top, 12 + lean, 3 + top, INK)
        c.pts(INK, (8 + lean, 5 + top), (9 + lean, 5 + top), (10 + lean, 5 + top), (11 + lean, 4 + top))   # a smirk
    c.pts(INK, (6 + lean, 4 + top))                                        # the string hole
    return c.rows()


ASSETS = [
    Asset("troll_bait_st", {
        "walk": [troll_bait_st(**kw) for kw in BAIT_WALK],
        "act": [troll_bait_st(legs=[(6, 14, 9, 14)], arms=[(4, 9, 5, 9), (11, 9, 13, 9)], bob=3, mound=3),
                troll_bait_st(legs=[(3, 13, 5, 14), (11, 12, 13, 13)], arms=[(11, 10, 15, 10), (12, 8, 14, 8)], lean=1, bob=-1, mood="lunge")],
        "hurt": [troll_bait_st(legs=[(6, 13, 9, 14)], arms=[(3, 9, 5, 10), (12, 9, 14, 10)], bob=2, mood="hurt")],
    }),
    Asset("troll_pedant_st", {
        "walk": [troll_pedant_st(legs=[(5, 13, 6, 15), (9, 13, 10, 14)]),
                 troll_pedant_st(legs=[(6, 13, 9, 15)], bob=-1),
                 troll_pedant_st(legs=[(4, 13, 6, 14), (9, 13, 10, 15)]),
                 troll_pedant_st(legs=[(6, 13, 9, 15)], bob=-1)],
        "act": [troll_pedant_st(legs=[(6, 13, 9, 15)], ruler="up", arm=(10, 7, 12, 9)),
                troll_pedant_st(legs=[(6, 13, 9, 15)], ruler="none", arm=(10, 8, 14, 9), mood="shout")],
        "hurt": [troll_pedant_st(legs=[(6, 13, 9, 15)], ruler="none", mood="shout")],
    }),
    Asset("troll_whiner_st", {
        "walk": [troll_whiner_st(phase=i) for i in range(4)],
        "hurt": [troll_whiner_st(mood="hurt")],
    }),
    Asset("bot_spam_st", {
        "walk": [bot_spam_st(flap=i) for i in range(4)],
        "hurt": [bot_spam_st(flap=2, mood="hurt")],
    }),
    Asset("bot_scalper_st", {
        "walk": [bot_scalper_st(legs=[(6, 12, 7, 14), (9, 12, 10, 14)]),
                 bot_scalper_st(legs=[(7, 12, 9, 14)], bob=-1),
                 bot_scalper_st(legs=[(5, 12, 6, 14), (10, 12, 11, 14)]),
                 bot_scalper_st(legs=[(7, 12, 9, 14)], bob=-1)],
        "act": [bot_scalper_st(legs=[(5, 12, 7, 14), (9, 12, 11, 14)], crouch=2),
                bot_scalper_st(legs=[(4, 12, 6, 14), (10, 11, 13, 12)], lean=2)],
        "hurt": [bot_scalper_st(legs=[(6, 12, 10, 14)], crouch=1, mood="hurt")],
    }),
]
