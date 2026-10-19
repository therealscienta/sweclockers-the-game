"""Enemy battle portraits, 32x32 (docs/ART-BIBLE.md section 2).

Trolls and bots face the player (lower left). Each portrait has idle (2 frames,
2 fps) and hurt (1 frame). Colour budget: 6 per sprite, ink counted.
"""
from forge_art.pix import Asset, Canvas

INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND = "0", "1", "2", "3", "4", "5", "6"
MAROON, RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET = "7", "8", "9", "a", "b", "c", "d", "e", "f"


def _lit(base, light, thresh=0.82):
    """Shading callback: a small light patch at the top left."""
    def f(nx, ny):
        return light if (nx * -0.55 + ny * -0.83) > thresh else base
    return f


def _shaded(thresh_light, thresh_dark):
    """Three tones for a pale shape: paper at the top left, steel below and to the right, mist between."""
    def f(nx, ny):
        d = nx * -0.55 + ny * -0.83
        return PAPER if d > thresh_light else STEEL if d < -thresh_dark else MIST
    return f


def troll_bait(mode="idle1"):
    """Betestrollet. Colours: 0 ink, b forest, c lime, 4 paper, 5 brown, a gold."""
    c = Canvas(32, 32)
    dy = 1 if mode == "idle2" else 0          # squash on the second idle frame
    hurt = mode == "hurt"
    lean = -1 if hurt else 0
    # legs and feet
    c.rect(7 + lean, 28, 10 + lean, 30, FOREST)
    c.rect(14 + lean, 28, 17 + lean, 30, FOREST)
    # tunic
    c.poly([(6 + lean, 21 + dy), (17 + lean, 21 + dy), (18 + lean, 29), (5 + lean, 29)], BROWN)
    c.rect(7 + lean, 26, 16 + lean, 26, LIME)       # rope belt
    # arm to the rod
    c.rect(17 + lean, 22 + dy, 21 + lean, 24 + dy, FOREST)
    c.rect(21 + lean, 22 + dy, 22 + lean, 24 + dy, LIME)
    # ears
    c.poly([(4 + lean, 11 + dy), (0.5 + lean, 7 + dy), (3.5 + lean, 15 + dy)], FOREST)
    c.poly([(19 + lean, 11 + dy), (22.5 + lean, 7 + dy), (19.5 + lean, 15 + dy)], FOREST)
    # head
    c.ellipse(11.5 + lean, 14 + dy, 8.8, 7.6, FOREST, _lit(FOREST, LIME, 0.88))
    # eyes: half-lidded and smug, wide-open ">_<" squint when hurt
    for ex in (7, 15):
        ex += lean
        if hurt:
            c.line(ex - 1, 11 + dy, ex + 1, 12 + dy, INK)
            c.line(ex - 1, 13 + dy, ex + 1, 12 + dy, INK)
        else:
            c.rect(ex - 1, 12 + dy, ex + 2, 13 + dy, PAPER)
            c.rect(ex, 12 + dy, ex + 1, 13 + dy, INK)
            c.rect(ex - 2, 11 + dy, ex + 3, 11 + dy, INK)   # lid
    # nose and mouth
    c.rect(10 + lean, 14 + dy, 12 + lean, 15 + dy, LIME)
    if hurt:                                  # open yell
        c.rect(8 + lean, 17 + dy, 14 + lean, 20 + dy, INK)
        c.rect(9 + lean, 17 + dy, 13 + lean, 17 + dy, PAPER)
        c.pts(".", (8 + lean, 20 + dy), (14 + lean, 20 + dy))
    else:                                     # smug smirk, higher on the right
        c.pts(INK, (6 + lean, 17 + dy), (7 + lean, 18 + dy), (16 + lean, 16 + dy), (17 + lean, 16 + dy))
        c.rect(8 + lean, 18 + dy, 15 + lean, 18 + dy, INK)
        c.rect(9 + lean, 19 + dy, 14 + lean, 19 + dy, PAPER)
        c.rect(15 + lean, 17 + dy, 16 + lean, 17 + dy, INK)
        c.pts(INK, (11 + lean, 19 + dy), (13 + lean, 19 + dy))
    c.outline(INK)
    # rod, line, lure (drawn after the outline: thin lines stay thin)
    rx0, ry0 = 22 + lean, 22 + dy
    c.line(rx0, ry0, 29, 3, INK)
    c.line(rx0 + 1, ry0, 30, 3, BROWN)
    by = 12 + (2 if mode == "idle2" else 0) + (4 if hurt else 0)
    if not hurt:
        c.line(29, 3, 27, by - 1, INK)
        c.pts(GOLD, (27, by - 1), (26, by - 1))
        c.rect(22, by, 30, by + 5, PAPER)
        c.pts(".", (22, by), (30, by), (22, by + 5), (30, by + 5))
        c.rect(21, by + 1, 31, by + 4, PAPER)
        c.pts(".", (21, by + 1), (21, by + 4), (31, by + 1), (31, by + 4))
        c.pts(INK, *[(x, by - 0) for x in range(23, 30)], *[(x, by + 5) for x in range(23, 30)])
        c.pts(INK, (22, by + 1), (22, by + 4), (30, by + 1), (30, by + 4), (21, by + 2), (21, by + 3), (31, by + 2), (31, by + 3))
        c.pts(INK, (24, by + 2), (26, by + 2), (28, by + 2))       # ellipsis
        c.pts(PAPER, (23, by + 6), (24, by + 7))
        c.pts(INK, (22, by + 6), (23, by + 7), (24, by + 8), (25, by + 7), (25, by + 6))
    else:
        c.line(29, 3, 29, by - 2, INK)
        c.pts(PAPER, (27, by), (31, by - 1), (29, by + 1), (26, by + 2), (30, by + 2))   # popped bubble
        c.pts(GOLD, (29, by - 2))
    return c.rows()


def troll_pedant(mode="idle1"):
    """Pedanten. Colours: 0 ink, f violet, 1 dusk, 3 mist, 4 paper, a gold."""
    c = Canvas(32, 32)
    dy = 1 if mode == "idle2" else 0          # chin up, ruler end lifts
    hurt = mode == "hurt"
    lean = 1 if hurt else 0
    # legs and shoes
    c.rect(11, 26, 13, 29, DUSK)
    c.rect(17, 26, 19, 29, DUSK)
    c.rect(10, 29, 13, 30, DUSK)
    c.rect(17, 29, 20, 30, DUSK)
    # jacket, paper shirt front, buttons
    c.poly([(10.5 + lean, 15 + dy), (20.5 + lean, 15 + dy), (21.5 + lean, 27), (9.5 + lean, 27)], DUSK)
    c.poly([(13 + lean, 15 + dy), (18 + lean, 15 + dy), (15.5 + lean, 23 + dy)], PAPER)
    c.pts(MIST, (15 + lean, 22 + dy), (15 + lean, 25), (15 + lean, 27 - 1))
    # ruler tucked under the left arm, arm over it
    ry = 20 + (dy if not hurt else 3)
    c.rect(1, ry, 13, ry + 1, MIST)
    for x in (2, 5, 8, 11):
        c.px(x, ry, INK)
    c.rect(8 + lean, 16 + dy, 9 + lean, 21 + dy, VIOLET)
    c.rect(8 + lean, 21 + dy, 10 + lean, 22 + dy, VIOLET)
    # right hand at the lapel
    c.rect(20 + lean, 16 + dy, 21 + lean, 19 + dy, VIOLET)
    c.rect(16 + lean, 18 + dy, 20 + lean, 19 + dy, VIOLET)
    # neck, collar
    c.rect(14 + lean, 13 + dy, 16 + lean, 15 + dy, VIOLET)
    c.poly([(12.5 + lean, 14 + dy), (18.5 + lean, 14 + dy), (15.5 + lean, 17 + dy)], PAPER)
    # head with swept ears and neat hair
    c.poly([(9.5 + lean, 6 + dy), (6.5 + lean, 2 + dy), (11 + lean, 5 + dy)], VIOLET)
    c.poly([(21.5 + lean, 6 + dy), (24.5 + lean, 2 + dy), (20 + lean, 5 + dy)], VIOLET)
    c.ellipse(15.5 + lean, 7.5 + dy, 6.2, 6.4, VIOLET, _lit(VIOLET, MIST, 0.80))
    c.rect(11 + lean, 1 + dy, 20 + lean, 2 + dy, DUSK)
    c.pts(".", (11 + lean, 1 + dy), (20 + lean, 1 + dy))
    c.rect(11 + lean, 3 + dy, 12 + lean, 4 + dy, DUSK)
    # long prim nose
    c.poly([(11 + lean, 8 + dy), (5 + lean, 12 + dy), (13 + lean, 11.5 + dy)], VIOLET)
    c.pts(MIST, (8 + lean, 10 + dy), (9 + lean, 10 + dy))
    # eyes: plain left, monocle right, stern brows
    if hurt:
        c.rect(12 + lean, 7, 14 + lean, 8, PAPER)
        c.rect(17 + lean, 7, 19 + lean, 8, PAPER)
        c.pts(INK, (13 + lean, 7), (18 + lean, 7))
    else:
        c.rect(12 + lean, 7 + dy, 14 + lean, 8 + dy, PAPER)
        c.pts(INK, (13 + lean, 8 + dy))
        c.rect(17 + lean, 7 + dy, 19 + lean, 8 + dy, PAPER)
        c.pts(INK, (18 + lean, 8 + dy))
        c.line(11 + lean, 6 + dy, 14 + lean, 7 + dy, INK)
        c.line(19 + lean, 4 + dy, 17 + lean, 4 + dy, INK)
    # prim frown
    if hurt:
        c.rect(15 + lean, 11, 17 + lean, 12, INK)
    else:
        c.rect(15 + lean, 11 + dy, 18 + lean, 11 + dy, INK)
        c.pts(INK, (14 + lean, 12 + dy), (19 + lean, 12 + dy))
    c.outline(INK)
    # monocle ring and chain, drawn over the outline
    if hurt:
        c.pts(GOLD, (26, 4), (27, 3), (28, 4), (27, 5))
    else:
        mx, my = 16 + lean, 5 + dy
        for p in ((mx + 1, my), (mx + 2, my), (mx + 3, my), (mx, my + 1), (mx + 4, my + 1), (mx, my + 2),
                  (mx + 4, my + 2), (mx, my + 3), (mx + 4, my + 3), (mx + 1, my + 4), (mx + 2, my + 4), (mx + 3, my + 4)):
            c.px(p[0], p[1], GOLD)
        c.line(mx + 3, my + 4, mx + 6, my + 11, GOLD)
    return c.rows()


def bot_spam(mode="idle1"):
    """Spambotten. Colours: 0 ink, 4 paper, 3 mist, 8 red, 7 maroon, 2 steel."""
    c = Canvas(32, 32)
    f2 = mode == "idle2"
    hurt = mode == "hurt"
    tilt = 1 if hurt else 0
    # legs
    c.rect(9, 27, 11, 29, STEEL)
    c.rect(18, 27, 20, 29, STEEL)
    c.rect(8, 30, 12, 30, STEEL)
    c.rect(17, 30, 21, 30, STEEL)
    # envelope body with flap lines and a stamp
    c.rect(5, 14, 24, 26, PAPER)
    for k in range(10):                                   # flap: V from the top corners to the middle
        c.px(6 + k, 15 + k // 2 - (2 if hurt else 0), MIST)
        c.px(23 - k, 15 + k // 2 - (2 if hurt else 0), MIST)
    for k in range(7):                                    # lower folds
        c.px(6 + k, 26 - k, MIST)
        c.px(23 - k, 26 - k, MIST)
    c.rect(20, 16, 23, 19, MAROON)
    c.rect(21, 17, 22, 18, RED)
    # arms
    c.rect(2, 18, 4, 19, STEEL)
    c.rect(25, 18, 27, 19, STEEL)
    # banner pole and red banner with a paper starburst; dropped when hurt
    sway = 1 if f2 else 0
    if not hurt:
        c.rect(28, 8, 28, 26, STEEL)
        c.rect(21, 1, 30, 9, RED)
        c.rect(21, 9, 30, 9 + sway, MAROON)
        c.pts(".", (21, 1), (30, 1))
        c.pts(PAPER, (25, 3), (24, 4), (25, 4), (26, 4), (23, 5), (24, 5), (25, 5), (26, 5), (27, 5),
              (24, 6), (25, 6), (26, 6), (25, 7))
    else:
        c.rect(21, 28, 30, 29, RED)
        c.rect(22, 30, 30, 30, MAROON)
        c.pts(".", (21, 28))
    # head: steel box, mist top, frantic eyes
    c.rect(8, 3, 19, 12, STEEL)
    c.rect(9, 3, 18, 3, MIST)
    c.rect(10, 5, 13, 8, PAPER)
    c.rect(14, 5, 17, 8, PAPER)
    if hurt:
        for ex in (10, 14):
            c.line(ex, 5, ex + 3, 8, INK)
            c.line(ex + 3, 5, ex, 8, INK)
    else:
        lx, ly = (10, 5) if not f2 else (12, 7)           # left pupil swaps corners
        rx, ry = (16, 7) if not f2 else (14, 5)
        c.rect(lx, ly, lx + 1, ly + 1, INK)
        c.rect(rx, ry, rx + 1, ry + 1, INK)
    # speaker grille mouth
    for x in (10, 12, 14, 16):
        c.rect(x, 10, x, 11, INK)
    # antenna
    c.rect(13, 1 + (1 if f2 else 0), 13, 2, INK)
    c.outline(INK)
    c.pts(RED, (13, 0 + (1 if f2 else 0)), (14, 0 + (1 if f2 else 0)))
    if hurt:
        c.pts(PAPER, (3, 8), (6, 5), (2, 12), (29, 22), (3, 24))
    return c.rows()


def _fan(c, p, mode, lean=0, smug=False):
    """Shared fanboy body: marching legs, paper shirt, sand face, cap with a
    brim to the left, scarf. `p` holds the camp colours. Returns (ox, oy)."""
    f2 = mode == "idle2"
    hurt = mode == "hurt"
    oy = 1 if f2 else 0
    ox = lean - (2 if hurt else 0)
    up_l = not f2
    for side, x0 in (("l", 8), ("r", 15)):                  # legs: the raised foot alternates
        raised = (side == "l") == up_l and not hurt
        if raised:
            c.rect(x0 + ox, 22, x0 + 4 + ox, 25, DUSK)
            c.rect(x0 - 1 + ox, 26, x0 + 4 + ox, 27, PAPER)
        else:
            c.rect(x0 + 1 + ox, 22, x0 + 4 + ox, 28, DUSK)
            c.rect(x0 + ox, 29, x0 + 5 + ox, 30, PAPER)
    c.rect(8 + ox, 16 + oy, 19 + ox, 23 + oy, PAPER)         # shirt with a camp sash
    c.rect(8 + ox, 20 + oy, 19 + ox, 21 + oy, p["sash"])
    c.pts(".", (8 + ox, 16 + oy), (19 + ox, 16 + oy))
    c.ellipse(13.5 + ox, 10 + oy, 6, 5.6, SAND, _lit(SAND, PAPER, 0.92))   # face
    for y in range(3 + oy, 8 + oy):                          # cap dome, above the eyes only
        for x in range(32):
            nx, ny = (x + 0.5 - 13.5 - ox) / 6.3, (y + 0.5 - 8 - oy) / 5.0
            if nx * nx + ny * ny <= 1.0:
                c.px(x, y, p["cap"])
    c.rect(3 + ox, 8 + oy, 12 + ox, 9 + oy, p["cap"])        # brim to the left
    c.rect(4 + ox, 9 + oy, 12 + ox, 9 + oy, p["brim"])
    c.rect(9 + ox, 6 + oy, 18 + ox, 6 + oy, p["band"])
    if hurt:
        for ex in (10, 15):
            c.line(ex + ox, 10 + oy, ex + 2 + ox, 12 + oy, INK)
            c.line(ex + 2 + ox, 10 + oy, ex + ox, 12 + oy, INK)
        c.rect(12 + ox, 14 + oy, 16 + ox, 14 + oy, INK)
    elif smug:                                               # heavy lids, eyes looking down the nose, a smirk
        for ex in (11, 16):
            c.rect(ex + ox, 11 + oy, ex + 1 + ox, 11 + oy, PAPER)
            c.px(ex + 1 + ox, 11 + oy, INK)
            c.rect(ex - 1 + ox, 10 + oy, ex + 2 + ox, 10 + oy, INK)
        c.pts(INK, (12 + ox, 14 + oy), (13 + ox, 14 + oy), (14 + ox, 14 + oy), (15 + ox, 13 + oy), (16 + ox, 13 + oy))
        c.pts(PAPER, (13 + ox, 14 + oy))
    else:
        for ex in (11, 16):
            c.rect(ex + ox, 10 + oy, ex + 1 + ox, 11 + oy, PAPER)
            c.px(ex + ox, 11 + oy, INK)
        c.rect(12 + ox, 13 + oy, 16 + ox, 14 + oy, INK)      # shouting mouth
        c.rect(13 + ox, 13 + oy, 15 + ox, 13 + oy, PAPER)
    c.ellipse(13.5 + ox, 17 + oy, 6, 1.9, p["scarf"])         # scarf and its tail
    c.rect(14 + ox, 18 + oy, 15 + ox, 22 + oy, p["scarf"])
    c.pts(p["stripe"], (14 + ox, 19 + oy), (15 + ox, 19 + oy), (14 + ox, 21 + oy), (15 + ox, 21 + oy))
    return ox, oy



def _stack(c, *layers):
    """Composite outlined layers over `c` in order, so a later layer is inked against an earlier one."""
    for layer in layers:
        layer.outline(INK)
        for y in range(c.h):
            for x in range(c.w):
                if layer.get(x, y) != ".":
                    c.px(x, y, layer.get(x, y))


def troll_whiner(mode="idle1"):
    """Gnällspiken. Colours: 0 ink, 2 steel (skin), 3 mist (cloud, lit skin), 1 dusk (hoodie, shade), e sky (rain, tears),
    4 paper (eyes, lightning). The rain cloud follows it; the second idle frame droops and the rain moves down."""
    f2 = mode == "idle2"
    hurt = mode == "hurt"
    dy = 1 if f2 else 0
    lean = 2 if hurt else 0
    c = Canvas(32, 32)
    # body: legs, hoodie, long arms
    body = Canvas(32, 32)
    body.rect(11 + lean, 27, 14 + lean, 30, DUSK)
    body.rect(18 + lean, 27, 21 + lean, 30, DUSK)
    body.poly([(9 + lean, 19 + dy), (23 + lean, 19 + dy), (21.5 + lean, 28), (10.5 + lean, 28)], DUSK)
    body.rect(14 + lean, 24, 18 + lean, 26, STEEL)                 # the hoodie pocket
    body.rect(14 + lean, 24, 18 + lean, 24, MIST)
    arms = Canvas(32, 32)
    arms.poly([(6.5 + lean, 19 + dy), (10.5 + lean, 20 + dy), (8 + lean, 27), (4.5 + lean, 27)], STEEL)
    arms.poly([(25.5 + lean, 19 + dy), (21.5 + lean, 20 + dy), (24 + lean, 27), (27.5 + lean, 27)], STEEL)
    arms.rect(4 + lean, 27, 8 + lean, 29, MIST)
    arms.rect(24 + lean, 27, 28 + lean, 29, MIST)
    ears = Canvas(32, 32)
    ears.poly([(9 + lean, 14 + dy), (4 + lean, 16 + dy), (5 + lean, 23 + dy), (9.5 + lean, 19 + dy)], MIST)
    ears.poly([(23 + lean, 14 + dy), (28 + lean, 16 + dy), (27 + lean, 23 + dy), (22.5 + lean, 19 + dy)], MIST)
    ears.pts(DUSK, (6 + lean, 18 + dy), (6 + lean, 19 + dy), (26 + lean, 18 + dy), (26 + lean, 19 + dy))
    head = Canvas(32, 32)
    head.ellipse(16 + lean, 16.2 + dy, 8.2, 7.2, MIST, _shaded(0.82, 0.42))
    head.ellipse(16 + lean, 18.8 + dy, 3.0, 2.0, MIST, _shaded(0.35, 0.3))             # the big nose
    if hurt:                                              # eyes squeezed shut, mouth wide open
        for ex in (10, 19):
            head.line(ex + lean, 12 + dy, ex + 3 + lean, 13 + dy, INK)
            head.line(ex + lean, 15 + dy, ex + 3 + lean, 14 + dy, INK)
        head.rect(12 + lean, 21 + dy, 20 + lean, 23 + dy, INK)
        head.rect(13 + lean, 21 + dy, 19 + lean, 21 + dy, PAPER)
        head.rect(14 + lean, 23 + dy, 18 + lean, 23 + dy, DUSK)
    else:                                                 # heavy-lidded, sad brows, downturned mouth
        for ex in (10, 18):
            head.rect(ex + lean, 13 + dy, ex + 3 + lean, 16 + dy, PAPER)
            head.rect(ex + 1 + lean, 14 + dy, ex + 2 + lean, 16 + dy, INK)
            head.rect(ex + lean, 13 + dy, ex + 3 + lean, 13 + dy, INK)          # the heavy lid
        head.line(9 + lean, 12 + dy, 13 + lean, 10 + dy, INK)                   # sad brows: the inner ends rise
        head.line(22 + lean, 12 + dy, 18 + lean, 10 + dy, INK)
        head.pts(INK, (12 + lean, 22 + dy), (13 + lean, 21 + dy), *[(x + lean, 21 + dy) for x in range(14, 19)],
                 (19 + lean, 21 + dy), (20 + lean, 22 + dy))
    cloud = Canvas(32, 32)
    cloud.ellipse(13, 3.4, 3.2, 1.9, MIST)
    cloud.ellipse(18, 2.9, 4.0, 2.1, MIST)
    cloud.ellipse(22, 3.7, 2.8, 1.7, MIST)
    cloud.rect(11, 4, 24, 4, MIST)
    cloud.rect(11, 5, 24, 5, STEEL)
    if hurt:
        cloud.rect(11, 3, 24, 5, STEEL)
        cloud.rect(13, 2, 21, 2, STEEL)
    _stack(c, body, arms, ears, head, cloud)
    if hurt:                                              # a paper lightning bolt and tears
        c.pts(PAPER, (17, 6), (16, 7), (17, 8), (16, 9))
        c.pts(SKY, (11, 17), (11, 18), (24 + lean, 17), (24 + lean, 18), (25 + lean, 19))
    else:
        for x in (13, 19) if not f2 else (15, 21):
            c.pts(SKY, (x, 7), (x, 8))
        for x, y in ((4, 10), (28, 14)) if not f2 else ((4, 14), (28, 10)):
            c.pts(SKY, (x, y), (x, y + 1))
        c.pts(SKY, (11, 17 + dy))                         # a tear
    return c.rows()



def bot_scalper(mode="idle1"):
    """Skalpbotten. Colours: 0 ink, 2 steel (frame), 3 mist (lit steel, parts), a gold (price-tag head), 5 brown (sack),
    8 red (sale sticker). A slim bot bent under a sack of parts; the second idle frame jostles the sack and the eyes
    glance the other way. Hurt: the tag cracks and the sack spills."""
    f2 = mode == "idle2"
    hurt = mode == "hurt"
    sway = 1 if f2 else 0
    lean = 1 if hurt else 0
    c = Canvas(32, 32)
    legs = Canvas(32, 32)
    for x0 in (11, 18):
        legs.rect(x0 + lean, 24, x0 + 1 + lean, 29, STEEL)
        legs.rect(x0 - 1 + lean, 30, x0 + 2 + lean, 30, STEEL)
    legs.pts(MIST, (11 + lean, 25), (18 + lean, 25))
    torso = Canvas(32, 32)
    torso.rect(10 + lean, 15, 21 + lean, 24, STEEL)
    torso.rect(10 + lean, 15, 21 + lean, 16, MIST)
    torso.rect(10 + lean, 15, 11 + lean, 23, MIST)
    torso.rect(14 + lean, 19, 17 + lean, 21, INK)
    torso.pts(GOLD, (15 + lean, 20), (16 + lean, 20))
    arms = Canvas(32, 32)
    arms.rect(7 + lean, 17, 9 + lean, 22, STEEL)                          # the free arm, hand rubbing at the front
    arms.rect(7 + lean, 22, 12 + lean, 23, MIST)
    arms.rect(22 + lean, 14, 24 + lean, 21, STEEL)                        # the other arm holds the sack strap
    sack = Canvas(32, 32)
    if hurt:                                                              # spilled: the sack lies flat on the floor
        sack.ellipse(24 + lean, 27, 6.5, 3.2, BROWN)
        sack.rect(19 + lean, 26, 22 + lean, 27, BROWN)
        parts = Canvas(32, 32)
        parts.rect(3, 28, 6, 30, MIST)
        parts.rect(8, 29, 12, 30, STEEL)
        parts.pts(MIST, (14, 30), (15, 29), (2, 25), (28, 24), (30, 26))
    else:
        sack.ellipse(25, 19 + sway, 6.4, 7.4, BROWN)
        sack.rect(22, 9 + sway, 27, 12 + sway, BROWN)
        parts = Canvas(32, 32)
        parts.rect(21, 7 + sway, 23, 9 + sway, MIST)                      # a cog and a pipe stick out of the neck
        parts.pts(".", (21, 7 + sway), (23, 7 + sway))
        parts.rect(26, 5 + sway, 27, 10 + sway, STEEL)
        parts.pts(MIST, (26, 5 + sway))
    tag = Canvas(32, 32)
    hx = 1 if f2 else 0
    tag.poly([(4 + lean, 8 + hx), (9 + lean, 1 + hx), (23 + lean, 1 + hx), (23 + lean, 14 + hx), (9 + lean, 14 + hx)], GOLD)
    tag.rect(10 + lean, 2 + hx, 21 + lean, 2 + hx, MIST)
    tag.pts(MIST, (8 + lean, 4 + hx), (7 + lean, 6 + hx))
    _stack(c, legs, torso, arms, sack, parts, tag)
    # the string hole and a red sale sticker, drawn over the outlines
    c.rect(8 + lean, 7 + hx, 9 + lean, 8 + hx, INK)
    c.poly([(18 + lean, 2 + hx), (23 + lean, 2 + hx), (23 + lean, 7 + hx)], RED)
    if hurt:
        for ex in (12, 17):                                               # X eyes and a zigzag crack
            c.line(ex + lean, 5, ex + 2 + lean, 8, INK)
            c.line(ex + 2 + lean, 5, ex + lean, 8, INK)
        c.rect(13 + lean, 11, 18 + lean, 11, INK)
        c.pts(INK, (14 + lean, 1), (15 + lean, 3), (14 + lean, 5), (15 + lean, 7))
    else:
        e = 1 if f2 else 0                                                # sly slits that glance left, then right
        c.rect(12 + e + lean, 6 + hx, 14 + e + lean, 6 + hx, INK)
        c.rect(17 + e + lean, 6 + hx, 19 + e + lean, 6 + hx, INK)
        c.pts(INK, (11 + e + lean, 5 + hx), (20 + e + lean, 4 + hx), (19 + e + lean, 4 + hx))      # lids, one brow raised
        c.pts(INK, (12 + lean, 10 + hx), (13 + lean, 11 + hx), (14 + lean, 11 + hx), (15 + lean, 11 + hx), (16 + lean, 11 + hx),
              (17 + lean, 10 + hx), (18 + lean, 9 + hx))                  # a smirk, higher on the right
    return c.rows()


INTAL = dict(cap=NAVY, brim=SKY, band=SKY, scarf=SKY, stripe=NAVY, sash=NAVY)
AMDO = dict(cap=RED, brim=MAROON, band=MAROON, scarf=RED, stripe=MAROON, sash=RED)
NVIDJA = dict(cap=FOREST, brim=LIME, band=LIME, scarf=LIME, stripe=FOREST, sash=FOREST)


def fan_intal(mode="idle1"):
    """Intal-fanboy: marching, square flag held high.
    Colours: 0 ink, d navy, e sky, 6 sand, 1 dusk, 4 paper."""
    c = Canvas(32, 32)
    hurt = mode == "hurt"
    ox, oy = _fan(c, INTAL, mode)
    c.rect(5 + ox, 17 + oy, 7 + ox, 21 + oy, PAPER)           # swinging left arm
    c.rect(5 + ox, 22 + oy, 7 + ox, 23 + oy, SAND)
    if hurt:
        c.line(19 + ox, 18, 24 + ox, 21, PAPER)
        c.rect(24 + ox, 21, 25 + ox, 22, SAND)
    else:
        c.rect(19, 16 + oy, 21, 17 + oy, PAPER)
        c.rect(21, 12 + oy, 22, 16 + oy, PAPER)
        c.rect(22, 10 + oy, 23, 12 + oy, SAND)
    c.outline(INK)
    fy = 1 + oy
    if hurt:                                                  # flag dropped on the floor
        c.poly([(21, 25.5), (30, 24.5), (31, 28.5), (22, 29.5)], NAVY)
        c.poly([(24, 26.5), (28, 26), (28.5, 27.8), (24.5, 28.3)], SKY)
        c.line(20, 27, 31, 26, INK)
    else:
        c.line(23, 23 + oy, 23, fy, INK)
        c.rect(24, fy, 30, fy + 7, NAVY)
        c.rect(24, fy, 30, fy, INK)
        c.rect(24, fy + 7, 30, fy + 7, INK)
        c.rect(30, fy, 30, fy + 7, INK)
        c.rect(26, fy + 2, 28, fy + 5, SKY)
    return c.rows()


def fan_amdo(mode="idle1"):
    """AMDÖ-fanboy: leaning in, pennant over the shoulder, fistful of coupons.
    Colours: 0 ink, 8 red, 7 maroon, 6 sand, 1 dusk, 4 paper."""
    c = Canvas(32, 32)
    hurt = mode == "hurt"
    ox, oy = _fan(c, AMDO, mode, lean=2)
    c.rect(19 + ox, 17 + oy, 21 + ox, 21 + oy, PAPER)         # right arm back, holding the pole
    c.rect(20 + ox, 22 + oy, 22 + ox, 23 + oy, SAND)
    if hurt:                                                  # left arm flung out, coupons scatter
        c.rect(4 + ox, 18, 7 + ox, 19, PAPER)
        c.rect(2 + ox, 18, 3 + ox, 19, SAND)
    else:                                                     # left arm thrust out with coupons
        c.rect(5 + ox, 17 + oy, 7 + ox, 18 + oy, PAPER)
        c.rect(3 + ox, 17 + oy, 4 + ox, 18 + oy, SAND)
    if hurt:
        c.poly([(25, 4), (30, 8), (25, 12)], RED)
    else:
        c.poly([(24, 2 + oy), (30.5, 5.5 + oy), (24, 9 + oy)], RED)
    c.outline(INK)
    if hurt:
        for (x, y) in ((1, 14), (4, 10), (1, 22), (6, 25)):
            c.rect(x, y, x + 3, y + 2, PAPER)
            c.px(x + 1, y + 1, MAROON)
        c.line(23 + ox, 24, 25, 5, INK)
    else:
        for x, y in ((1, 11), (2, 14), (3, 17)):             # coupons fanned out to the left
            c.rect(x, y + oy, x + 5, y + 2 + oy, PAPER)
            c.rect(x, y + oy, x + 5, y + oy, INK)
            c.pts(MAROON, (x + 1, y + 1 + oy), (x + 3, y + 1 + oy))
        c.line(23, 24 + oy, 23, 1 + oy, INK)
        c.pts(PAPER, (25, 4 + oy), (25, 6 + oy))             # the two dots
    return c.rows()


def fan_nvidja(mode="idle1"):
    """Nvidja-fanboy: chin up, a swallowtail flag held high, a thumb jerked at his own chest.
    Colours: 0 ink, b forest, c lime, 6 sand, 1 dusk, 4 paper."""
    c = Canvas(32, 32)
    hurt = mode == "hurt"
    ox, oy = _fan(c, NVIDJA, mode, smug=True)
    if hurt:
        c.line(19 + ox, 18, 24 + ox, 21, PAPER)               # the flag arm drops, the thumb arm flings wide
        c.rect(24 + ox, 21, 25 + ox, 22, SAND)
        c.line(5 + ox, 18, 8 + ox, 20, PAPER)
        c.line(5 + ox, 19, 8 + ox, 21, PAPER)
    else:                                                     # right arm up with the flag, left arm bent, thumb at the chest
        c.rect(19, 16 + oy, 21, 17 + oy, PAPER)
        c.rect(21, 12 + oy, 22, 16 + oy, PAPER)
        c.rect(22, 10 + oy, 23, 12 + oy, SAND)
        c.rect(5 + ox, 17 + oy, 7 + ox, 20 + oy, PAPER)
        c.rect(7 + ox, 19 + oy, 10 + ox, 20 + oy, PAPER)
        c.rect(10 + ox, 18 + oy, 11 + ox, 19 + oy, SAND)
    fy = 1 + oy
    if hurt:                                                  # flag dropped on the floor, inked with the rest
        c.poly([(19, 26), (30, 25), (28.5, 27.2), (30, 29.4), (19, 29.6)], FOREST)
        c.rect(21, 27, 26, 28, LIME)
    c.outline(INK)
    if hurt:
        c.line(18, 27, 31, 25, INK)
    else:
        c.line(23, 23 + oy, 23, fy, INK)
        c.poly([(24, fy), (31.5, fy), (28.2, fy + 3.5), (31.5, fy + 7), (24, fy + 7)], FOREST)
        c.line(24, fy, 31, fy, INK)
        c.line(24, fy + 7, 31, fy + 7, INK)
        c.pts(INK, (28, fy + 3), (29, fy + 4), (30, fy + 5), (31, fy + 6), (31, fy), (31, fy + 7))
        c.rect(25, fy + 2, 27, fy + 5, LIME)
    return c.rows()


ASSETS = [
    Asset("troll_whiner", {"idle": [troll_whiner("idle1"), troll_whiner("idle2")], "hurt": [troll_whiner("hurt")]}),
    Asset("bot_scalper", {"idle": [bot_scalper("idle1"), bot_scalper("idle2")], "hurt": [bot_scalper("hurt")]}),
    Asset("troll_bait", {"idle": [troll_bait("idle1"), troll_bait("idle2")], "hurt": [troll_bait("hurt")]}),
    Asset("troll_pedant", {"idle": [troll_pedant("idle1"), troll_pedant("idle2")], "hurt": [troll_pedant("hurt")]}),
    Asset("bot_spam", {"idle": [bot_spam("idle1"), bot_spam("idle2")], "hurt": [bot_spam("hurt")]}),
    Asset("fan_nvidja", {"idle": [fan_nvidja("idle1"), fan_nvidja("idle2")], "hurt": [fan_nvidja("hurt")]}),
    Asset("fan_intal", {"idle": [fan_intal("idle1"), fan_intal("idle2")], "hurt": [fan_intal("hurt")]}),
    Asset("fan_amdo", {"idle": [fan_amdo("idle1"), fan_amdo("idle2")], "hurt": [fan_amdo("hurt")]}),
]
