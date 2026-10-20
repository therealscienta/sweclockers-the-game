"""Item icons, 16x16, four colours with ink counted (docs/ART-BIBLE.md sections 2 and 5).

Icons float over a pickup shadow on any floor, so they sit on light fills: paper, mist, sky,
gold. Dark colours only as accents. One 1 px ink outline outside the silhouette, light from the
top left, at most three tones per material. File names follow `spr_item_<item_id>_icon.png`,
the item ids of data/items.csv (S2 loads them under that name).
"""
from forge_art.pix import Asset, Canvas


def con_kaffe() -> list[str]:
    """White mug of black coffee with a steam curl."""
    c = Canvas(16, 16)
    c.rect(3, 7, 10, 13, "4")                            # body
    c.rect(9, 8, 10, 13, "3")                            # shade on the right
    c.rect(3, 13, 10, 13, "3")                           # and along the foot
    c.rect(3, 6, 10, 7, "4")                             # rim
    c.rect(4, 6, 9, 6, "5")                              # coffee seen from above
    c.pts("3", (10, 6), (10, 7))
    for x, y in ((11, 8), (12, 8), (13, 9), (13, 10), (13, 11), (12, 12), (11, 12)):   # handle
        c.px(x, y, "3")
    c.px(12, 9, ".")
    c.pts("4", (5, 4), (6, 3), (6, 2), (5, 1))           # steam, two wisps
    c.pts("4", (8, 3), (9, 2), (9, 1), (8, 0))
    c.outline("0")
    return c.rows()


def con_spamfilter() -> list[str]:
    """A wide envelope with a red seal sinking into a mist funnel."""
    c = Canvas(16, 16)
    c.rect(3, 0, 12, 7, "4")                             # envelope, its lower part hides behind the funnel rim
    c.pts("3", (4, 1), (5, 2), (6, 3), (7, 4), (11, 1), (10, 2), (9, 3), (8, 4))   # flap
    c.rect(7, 4, 8, 5, "8")                              # seal
    spans = ((1, 14), (1, 14), (2, 13), (3, 12), (4, 11), (5, 10), (6, 9), (7, 8), (7, 8), (7, 8))
    for y, (x0, x1) in zip(range(6, 16), spans):
        c.rect(x0, y, x1, y, "3")                        # funnel: rim, cone, spout
    c.pts("4", (3, 9), (4, 10), (5, 11), (6, 12))        # lit left edge of the cone
    c.outline("0")
    return c.rows()


def col_forsta_gilla() -> list[str]:
    """The Likes thumbs-up (gold, ink outline, brown cuff) in a brown frame on a mist matte, hung on a nail."""
    from forge_art.awards import LIKES
    c = Canvas(16, 16)
    c.rect(1, 2, 14, 14, "5")                            # frame
    c.rect(2, 3, 13, 13, "3")                            # matte
    for y, row in enumerate(LIKES[2:13]):
        for x, ch in enumerate(row[2:13]):
            if ch != ".":
                c.px(2 + x, 3 + y, {"4": "a", "9": "5"}.get(ch, ch))
    c.pts("0", (7, 0), (8, 0))                           # nail
    c.outline("0")
    return c.rows()


def col_diskett() -> list[str]:
    """Blue 3.5 inch floppy with the notched corner, a mist metal shutter and a paper label."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 14, "d")
    c.pts(".", (14, 1), (13, 1), (14, 2))               # the notched corner
    c.rect(5, 1, 10, 5, "3")                             # shutter
    c.rect(8, 2, 9, 4, "0")
    c.rect(3, 8, 12, 14, "4")                            # label
    c.rect(4, 10, 11, 10, "3")
    c.rect(4, 12, 9, 12, "3")
    c.outline("0")
    return c.rows()


def con_voltpryl() -> list[str]:
    """Överklockaren's Voltpryl (row 146, added with the item): a mist battery pack with a gold label and a dark bolt on it,
    two gold terminals with bare orange wires leaning out like ears, a gold spark between them, and a corner burnt away
    and blackened. Colours: 0 ink, 3 mist, a gold, 9 orange."""
    c = Canvas(16, 16)
    c.rect(2, 7, 13, 14, "3")                            # the pack
    c.rect(2, 9, 13, 11, "a")                            # its label
    c.pts("0", (8, 9), (9, 9), (7, 10), (8, 10), (7, 11))   # the bolt on the label
    c.rect(4, 5, 5, 6, "a")                              # the terminals
    c.rect(10, 5, 11, 6, "a")
    c.pts("9", (4, 4), (3, 3), (3, 2), (2, 1), (11, 4), (12, 3), (12, 2), (13, 1))   # the bare wires
    c.pts("a", (8, 0), (7, 1), (8, 2), (7, 3), (8, 4))   # the spark between them
    c.pts(".", (13, 14), (13, 13), (12, 14))             # the burnt corner...
    c.pts("0", (11, 13), (12, 13), (11, 12), (12, 12), (10, 13), (13, 12), (13, 11))   # ...and the soot round it
    c.outline("0")
    return c.rows()


ASSETS = [
    Asset("con_kaffe", {"icon": [con_kaffe()]}),
    Asset("con_spamfilter", {"icon": [con_spamfilter()]}),
    Asset("col_forsta_gilla", {"icon": [col_forsta_gilla()]}),
    Asset("col_diskett", {"icon": [col_diskett()]}),
    Asset("con_voltpryl", {"icon": [con_voltpryl()]}),
]
