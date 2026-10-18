"""NPC sprites, 16x16, two-frame idle at 2 fps (docs/ART-BIBLE.md section 2)."""
from forge_art.pix import Asset, Canvas

INK, STEEL, MIST, SAND = "0", "2", "3", "6"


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


ASSETS = [Asset("stammisen", {"idle": [stammisen(0), stammisen(1)]})]
