"""NPC sprites, 16x16, two-frame idle at 2 fps (docs/ART-BIBLE.md section 2)."""
from forge_art.pix import Asset, Canvas

INK, STEEL, MIST, SAND = "0", "2", "3", "6"
ORANGE, SKY, BROWN, PAPER, RED, GOLD = "9", "e", "5", "4", "8", "a"
FOREST, NAVY = "b", "d"


def stammisen(sag=0):
    """The Regular: bald, grey beard, faded forum tee, cold coffee mug, weary.
    Colours: 0 ink, 6 sand (skin), 3 mist (beard, hair, mug), 2 steel (tee, trousers).
    `sag` lowers the head and mug by 1 px for the second idle frame."""
    c = Canvas(16, 16)
    c.rect(5, 13, 6, 14, STEEL)                        # legs
    c.rect(9, 13, 10, 14, STEEL)
    c.rect(3, 10 + sag, 12, 13, STEEL)                 # tee
    c.pts(".", (3, 10 + sag), (12, 10 + sag), (3, 13), (12, 13))
    c.rect(7, 12, 8, 12, MIST)                         # faded logo
    c.pts(SAND, (3, 12), (3, 13))                      # hands
    c.rect(11, 12 + sag, 13, 14 + sag, MIST)           # cold mug, no steam
    c.px(12, 12 + sag, INK)                            # coffee
    c.pts(INK, (14, 12 + sag), (14, 13 + sag))         # handle
    c.ellipse(8, 5.2 + sag, 4.8, 4.4, SAND)            # head
    c.rect(3, 3 + sag, 3, 5 + sag, MIST)               # hair at the sides
    c.rect(12, 3 + sag, 12, 5 + sag, MIST)
    c.pts(".", (3, 2 + sag), (12, 2 + sag))
    for y in range(6 + sag, 12):                       # beard, from row 6
        for x in range(16):
            nx, ny = (x + 0.5 - 8) / 4.5, (y + 0.5 - (8.6 + sag)) / 2.7
            if nx * nx + ny * ny <= 1.0:
                c.px(x, y, MIST)
    c.rect(5, 4 + sag, 6, 4 + sag, INK)                # weary eyes
    c.rect(9, 4 + sag, 10, 4 + sag, INK)
    c.rect(7, 8 + sag, 8, 8 + sag, INK)                # flat mouth in the beard
    c.pts(MIST, (7, 6 + sag), (8, 6 + sag))            # moustache
    c.outline(INK)
    return c.rows()


def _layers(c, *layers):
    """Composite outlined layers over `c` in order, so a later layer is inked against an earlier one."""
    for layer in layers:
        layer.outline(INK)
        for y in range(c.h):
            for x in range(c.w):
                if layer.get(x, y) != ".":
                    c.px(x, y, layer.get(x, y))


def grindvakten(sag=0):
    """Grindvakten, the gate guard of Grafikkort: a stern mist helmet with an orange crest, arms crossed, a huge monitor
    leaning against his side and a tiny gate across his boots. His uniform is mist, not steel, so he is lighter than the
    steel road of the map and the dark floor of the thread, and the ink between the monitor, the guard and the gate keeps
    the three apart. Colours: 0 ink, 3 mist (helmet, uniform, monitor foot, gate posts), 6 sand (face, hands), 9 orange
    (crest, screen glow, gate bar). `sag` drops the guard's shoulders 1 px and runs a scan line through the screen."""
    c = Canvas(16, 16)
    mon = Canvas(16, 16)
    mon.rect(1, 4, 4, 9, ORANGE)                                # the screen, its ink bezel comes from the outline
    mon.rect(2, 10, 3, 11, MIST)                                # neck
    mon.rect(1, 12, 4, 12, MIST)                                # foot
    g = Canvas(16, 16)
    g.rect(6, 8 + sag, 12, 12, MIST)                            # uniform
    g.pts(".", (6, 8 + sag), (12, 8 + sag))
    g.rect(7, 5 + sag, 11, 7 + sag, SAND)                       # face
    g.rect(6, 1 + sag, 12, 3 + sag, MIST)                       # helmet dome
    g.pts(".", (6, 1 + sag), (12, 1 + sag))
    g.rect(9, 0 + sag, 9, 3 + sag, ORANGE)                      # crest
    g.rect(5, 4 + sag, 13, 4 + sag, MIST)                       # the helmet brim
    g.pts(SAND, (5, 10 + sag), (13, 10 + sag))                  # hands tucked under the elbows
    gate = Canvas(16, 16)
    gate.rect(7, 11, 7, 14, MIST)                               # the tiny gate: two posts and an orange bar
    gate.rect(14, 11, 14, 14, MIST)
    gate.rect(8, 12, 13, 13, ORANGE)
    _layers(c, mon, g, gate)
    c.pts(INK, (8, 6 + sag), (10, 6 + sag), (7, 5 + sag), (11, 5 + sag))   # stern eyes under slanted brows
    c.rect(8, 7 + sag, 10, 7 + sag, INK)                        # a flat mouth
    c.rect(6, 9 + sag, 12, 9 + sag, INK)                        # the crossed arms, a band across the chest
    if sag:
        c.rect(1, 6, 4, 6, INK)                                 # the screen flickers
    return c.rows()


def overklockaren(sag=0):
    """Överklockaren, the K1 volt dealer: wild singed ginger hair, frosted goggles, a manic grin and a thermos held out at
    his side, in an orange coverall. Colours: 0 ink, 6 sand (face, hands), e sky (goggle glass, thermos), 9 orange (hair,
    coverall, thermos band). Orange and sand are the palette's closest warm pair, so an ink brow line splits the hair from the
    face. `sag` drops the head and body 1 px for the second idle frame."""
    c = Canvas(16, 16)
    c.rect(4, 13, 5, 14, ORANGE)                       # legs
    c.rect(8, 13, 9, 14, ORANGE)
    c.rect(2, 10 + sag, 11, 12, ORANGE)                # coverall
    c.pts(".", (2, 10 + sag), (11, 10 + sag))
    c.pts(INK, (6, 11 + sag), (6, 12 + sag))           # zip
    c.pts(ORANGE, (1, 10 + sag))                       # the hanging arm
    c.pts(SAND, (1, 11 + sag))
    c.ellipse(7, 5.8 + sag, 4.7, 4.3, SAND)            # head
    c.rect(2, 2 + sag, 11, 3 + sag, ORANGE)            # the singed ginger frizz, wider than the head and ragged
    c.pts(".", (2, 2 + sag), (11, 2 + sag))
    c.pts(ORANGE, (1, 3 + sag), (12, 3 + sag), (1, 4 + sag), (12, 4 + sag))
    c.pts(ORANGE, (3, 1 + sag), (6, 1 + sag), (9, 1 + sag), (11, 1 + sag), (12, 1 + sag), (2, 0 + sag), (8, 0 + sag))
    c.pts(SAND, (6, 3 + sag), (7, 3 + sag))
    c.outline(INK)
    c.rect(3, 4 + sag, 5, 6 + sag, SKY)                # goggles: glass, a bridge and a strap in ink
    c.rect(8, 4 + sag, 10, 6 + sag, SKY)
    c.pts(INK, (6, 5 + sag), (7, 5 + sag), (2, 5 + sag), (11, 5 + sag))
    c.pts(SAND, (3, 4 + sag), (8, 4 + sag))            # the glint is bare skin showing through the frost
    c.rect(3, 3 + sag, 5, 3 + sag, INK)                # singed eyebrows, one half gone
    c.rect(8, 3 + sag, 9, 3 + sag, INK)
    c.pts(INK, (4, 8 + sag), (10, 8 + sag), (5, 9 + sag), (6, 9 + sag), (7, 9 + sag), (8, 9 + sag), (9, 9 + sag))   # the grin
    t = 8 + sag                                        # the thermos, with its own ink: a cap, a sky body and an orange band
    c.rect(11, t, 15, t + 6, INK)
    c.rect(12, t + 1, 14, t + 5, SKY)
    c.rect(12, t + 3, 14, t + 3, ORANGE)
    c.rect(12, t - 2, 14, t - 2, INK)
    c.pts(SAND, (11, t + 5))                           # the hand round it
    return c.rows()


def unet(sag=0):
    """The Unet clerk: a paper apron over a brown shirt, a clipboard in one hand and a tower of taped cardboard parcels
    in the other. Colours: 0 ink, 6 sand (skin, cardboard), 5 brown (tape, shirt, hair), 4 paper (apron, clipboard).
    `sag` drops the head and body 1 px for the second idle frame."""
    c = Canvas(16, 16)
    c.rect(4, 13, 5, 14, INK)                          # legs
    c.rect(8, 13, 9, 14, INK)
    c.rect(3, 9 + sag, 10, 13, BROWN)                  # shirt
    c.rect(5, 10 + sag, 8, 13, PAPER)                  # apron
    c.pts(INK, (5, 9 + sag), (8, 9 + sag))             # apron straps
    c.rect(1, 8 + sag, 2, 12 + sag, PAPER)             # clipboard
    c.rect(1, 7 + sag, 2, 7 + sag, INK)
    c.pts(INK, (1, 9 + sag), (1, 11 + sag))
    c.pts(SAND, (3, 11 + sag))                         # hand on the clipboard
    c.rect(11, 9, 15, 13, SAND)                        # the parcel tower, two boxes, taped
    c.rect(13, 9, 13, 13, BROWN)
    c.rect(11, 4, 14, 8, SAND)
    c.rect(12, 4, 12, 8, BROWN)
    c.rect(11, 8, 14, 8, INK)                          # the join between the boxes
    c.pts(SAND, (10, 11 + sag))                        # hand under the tower
    c.ellipse(6.5, 4.8 + sag, 3.8, 3.7, SAND)          # head
    c.rect(3, 1 + sag, 10, 2 + sag, BROWN)             # hair
    c.outline(INK)
    c.pts(INK, (5, 4 + sag), (8, 4 + sag))             # eyes
    c.rect(6, 6 + sag, 7, 6 + sag, INK)                # a patient mouth
    return c.rows()


def webhallon(sag=0):
    """The Webhallon clerk: a red cap and vest, a gold megaphone in one hand and two price tags on the vest that flash
    in turn. Colours: 0 ink, 6 sand (skin), 8 red (cap, vest), a gold (megaphone, tag).
    `sag` drops the head 1 px and the tags swap places for the second idle frame."""
    c = Canvas(16, 16)
    c.rect(5, 13, 6, 14, INK)                          # trousers
    c.rect(9, 13, 10, 14, INK)
    c.rect(4, 10 + sag, 11, 13, RED)                   # vest
    c.pts(".", (4, 10 + sag), (11, 10 + sag))
    c.rect(7, 11 + sag, 8, 13, SAND)                   # shirt opening
    for x, y, lit in ((5, 11, sag == 0), (9, 12, sag == 1)):   # two price tags pinned on the vest, they take turns to flash
        if lit:
            c.rect(x, y + sag, x + 1, y + 1 + sag, GOLD)
            c.px(x, y + sag, INK)
    c.rect(10, 8 + sag, 11, 10 + sag, GOLD)            # megaphone: handle
    c.poly([(11, 8 + sag), (15.5, 5 + sag), (15.5, 12 + sag), (11, 10.5 + sag)], GOLD)   # bell
    c.rect(15, 5 + sag, 15, 12 + sag, INK)             # the mouth rim
    c.pts(SAND, (10, 11 + sag))
    c.ellipse(7.5, 5.4 + sag, 4.3, 4.0, SAND)          # head
    c.rect(3, 1 + sag, 11, 3 + sag, RED)               # cap
    c.rect(2, 3 + sag, 12, 3 + sag, RED)               # brim
    c.pts(".", (3, 1 + sag), (11, 1 + sag))
    c.outline(INK)
    c.pts(INK, (5, 4 + sag), (10, 4 + sag))            # eyes
    c.rect(7, 6 + sag, 8, 7 + sag, INK)                # open mouth, mid-shout
    return c.rows()


def eljatten(sag=0):
    """The Eljätten clerk: a green vest two sizes too big, a grin that takes up half the face and a brochure held out for
    you. Colours: 0 ink, 6 sand (skin), b forest (vest), 4 paper (teeth, brochure). `sag` drops the head and body 1 px
    and lifts the brochure 1 px for the second idle frame."""
    c = Canvas(16, 16)
    c.rect(5, 13, 6, 14, INK)                          # trousers
    c.rect(9, 13, 10, 14, INK)
    c.rect(2, 9 + sag, 13, 13, FOREST)                 # the vest, wider than the shoulders under it
    c.pts(".", (2, 9 + sag), (13, 9 + sag))
    c.rect(7, 10 + sag, 8, 13, PAPER)                  # the shirt between the fronts
    c.rect(3, 11 + sag, 4, 11 + sag, PAPER)            # the badge
    c.rect(10, 8 - sag, 14, 14 - sag, PAPER)           # the brochure
    c.rect(10, 8 - sag, 14, 8 - sag, FOREST)           # its green header
    c.rect(11, 10 - sag, 12, 11 - sag, INK)            # a picture and a line of small print
    c.rect(11, 13 - sag, 13, 13 - sag, INK)
    c.pts(SAND, (9, 12 - sag), (9, 13 - sag))          # the hand that holds it out
    c.ellipse(7.5, 5.2 + sag, 4.7, 4.3, SAND)          # head
    c.rect(3, 1 + sag, 12, 2 + sag, INK)               # slicked hair
    c.pts(".", (3, 1 + sag), (12, 1 + sag))
    c.outline(INK)
    c.pts(INK, (5, 4 + sag), (10, 4 + sag))            # eyes
    c.rect(5, 6 + sag, 10, 6 + sag, PAPER)             # the grin: teeth between two ink corners and a lip
    c.pts(INK, (4, 6 + sag), (11, 6 + sag))
    c.rect(5, 7 + sag, 10, 7 + sag, INK)
    return c.rows()


def inkomplett(sag=0):
    """The Inkomplett clerk: an orange shirt, a till carried in both arms (mist, with a dark display and a grid of keys) and
    a loose cable that hangs from the pocket with its plug swinging. Colours: 0 ink, 6 sand (skin), 9 orange (shirt),
    3 mist (till, cable). `sag` drops the head and body 1 px and swings the cable for the second idle frame."""
    c = Canvas(16, 16)
    c.rect(5, 13, 6, 14, INK)                          # trousers
    c.rect(8, 13, 9, 14, INK)
    c.rect(3, 9 + sag, 9, 13, ORANGE)                  # shirt
    c.pts(".", (3, 9 + sag))
    c.rect(4, 11 + sag, 5, 12 + sag, INK)              # the pocket the cable comes out of
    c.pts(MIST, (4, 11 + sag), (3, 12 + sag)) if not sag else c.pts(MIST, (4, 11 + sag), (3, 12 + sag), (3, 13 + sag))
    cable = [(3, 12), (3, 13), (2, 14)] if not sag else [(3, 13), (2, 14), (2, 15)]
    c.pts(MIST, *cable)
    c.pts(INK, (cable[-1][0] - 1, cable[-1][1]))       # the plug
    c.rect(9, 9, 15, 14, MIST)                        # the till: a body, a display and a grid of keys
    c.rect(10, 10, 14, 10, INK)                        # the display
    c.pts(INK, (10, 12), (12, 12), (14, 12), (10, 13), (12, 13), (14, 13))   # a block of keys
    c.pts(SAND, (8, 12))                               # the hand under it
    c.ellipse(6.5, 5.3 + sag, 4.2, 4.1, SAND)          # head
    c.rect(5, 1 + sag, 7, 1 + sag, INK)                # hair, combed over in a hurry
    c.rect(3, 2 + sag, 9, 2 + sag, INK)
    c.pts(SAND, (8, 2 + sag))
    c.outline(INK)
    c.pts(INK, (4, 4 + sag), (8, 4 + sag), (3, 3 + sag), (4, 3 + sag))   # eyes, one brow up
    c.rect(5, 7 + sag, 7, 7 + sag, INK)                # a flat, worried mouth
    return c.rows()


def netoffnet(sag=0):
    """The NetOffNet clerk: a navy polo, a steel headset with the microphone at the mouth, a tangle of steel cable on the
    chest and half-shut eyes over steel shadows. Colours: 0 ink, 6 sand (skin), d navy (polo), 2 steel (headset, cable,
    eye bags). `sag` drops the head and body 1 px and shuts the eyes for the second idle frame."""
    c = Canvas(16, 16)
    c.rect(5, 13, 6, 14, INK)                          # trousers
    c.rect(9, 13, 10, 14, INK)
    c.rect(3, 9 + sag, 12, 13, NAVY)                   # polo
    c.pts(".", (3, 9 + sag), (12, 9 + sag))
    c.ellipse(9.5, 11.5 + sag, 2.7, 2.2, STEEL)        # a coil of cable on the chest, with a loose end
    c.ellipse(9.5, 11.5 + sag, 1.3, 0.9, NAVY)
    c.pts(STEEL, (7, 12 + sag), (6, 13 + sag), (5, 13 + sag))
    c.ellipse(7.5, 5.3 + sag, 4.4, 4.2, SAND)          # head
    c.rect(4, 1 + sag, 11, 1 + sag, INK)               # short hair
    c.pts(".", (4, 1 + sag), (11, 1 + sag))
    c.rect(4, 0 + sag, 11, 0 + sag, STEEL)             # the headset band
    c.rect(3, 1 + sag, 3, 2 + sag, STEEL)
    c.rect(12, 1 + sag, 12, 2 + sag, STEEL)
    c.rect(2, 3 + sag, 3, 6 + sag, STEEL)              # ear cups
    c.rect(12, 3 + sag, 13, 6 + sag, STEEL)
    c.pts(STEEL, (3, 7 + sag), (4, 8 + sag), (5, 8 + sag))   # the microphone boom, down to the mouth
    c.outline(INK)
    if sag:
        c.rect(5, 5 + sag, 6, 5 + sag, INK)            # eyes shut
        c.rect(9, 5 + sag, 10, 5 + sag, INK)
    else:
        c.pts(INK, (5, 5), (10, 5))                    # eyes open, just
    c.rect(5, 6 + sag, 6, 6 + sag, STEEL)              # the shadows under them
    c.rect(9, 6 + sag, 10, 6 + sag, STEEL)
    c.rect(7, 7 + sag, 8, 7 + sag, INK)                # a small, flat mouth
    return c.rows()


ASSETS = [Asset("stammisen", {"idle": [stammisen(0), stammisen(1)]}),
          Asset("grindvakten", {"idle": [grindvakten(0), grindvakten(1)]}),
          Asset("overklockaren", {"idle": [overklockaren(0), overklockaren(1)]}),
          Asset("unet", {"idle": [unet(0), unet(1)]}),
          Asset("webhallon", {"idle": [webhallon(0), webhallon(1)]}),
          Asset("eljatten", {"idle": [eljatten(0), eljatten(1)]}),
          Asset("inkomplett", {"idle": [inkomplett(0), inkomplett(1)]}),
          Asset("netoffnet", {"idle": [netoffnet(0), netoffnet(1)]})]
