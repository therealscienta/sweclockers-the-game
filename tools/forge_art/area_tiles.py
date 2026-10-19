"""Overworld tiles that belong to one area or to a few (docs/ART-BIBLE.md section 5, rows 74, 75 and 81 to 83):
the Marknad classifieds board and sell spot, the boss link and the two Kylning hazards. They are looked up by
name (`tile_<id>.png`, no slot letters except in the boss link, which also sits in slots 37 to 40 of the D, G, K
and O tilesets), so every one is drawn with literal palette digits. Budget: five colours per frame, ink counted.
"""
from forge_art.pix import Asset, Canvas, grid

# --------------------------------------------------------------------------- Marknad


def annons(frame: int) -> list[str]:
    """Annonstavla: a brown frame round a sand cork board with three pinned ads, a tall one on the left and two small
    ones stacked on the right, each with an orange price tag. The tags flutter 1 px on the second frame.
    Colours: 0 ink, 5 brown, 6 sand, 4 paper, 9 orange."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 14, "5")
    c.rect(2, 2, 13, 13, "6")
    c.rect(1, 1, 14, 1, "6")                            # the lit top edge of the frame
    c.rect(1, 14, 14, 14, "0")
    c.rect(3, 3, 7, 12, "4")                            # ad 1: tall, a photo block and text lines
    c.rect(4, 4, 6, 6, "0")
    c.rect(4, 8, 6, 8, "0")
    c.rect(4, 10, 5, 10, "0")
    c.rect(9, 3, 12, 7, "4")                            # ad 2
    c.rect(10, 4, 11, 4, "0")
    c.rect(10, 6, 11, 6, "0")
    c.rect(9, 9, 12, 12, "4")                           # ad 3
    c.rect(10, 10, 11, 10, "0")
    t = frame                                           # the price tags: tied on the corners, they swing
    c.rect(6, 11 + t, 8, 12 + t, "9")
    c.rect(11, 6 + t, 13, 7 + t, "9")
    c.rect(11, 11 - t, 13, 12 - t, "9")
    c.pts("0", (7, 11 + t), (12, 6 + t), (12, 11 - t))  # the tag holes
    return c.rows()


def sell_spot(frame: int) -> list[str]:
    """The sell spot: a member's desk with a small scale on the left, an open crate of coins on the right and a gold
    coin that hops 1 px above it. Colours: 0 ink, 5 brown, 6 sand, 3 mist, a gold."""
    c = Canvas(16, 16)
    c.rect(0, 9, 15, 15, "6")                           # the desk: a mist front edge on the top, a brown front
    c.rect(0, 9, 15, 9, "3")
    c.rect(0, 12, 15, 15, "5")
    c.rect(0, 12, 15, 12, "0")
    c.rect(6, 13, 9, 14, "0")                           # a drawer
    c.rect(7, 13, 8, 13, "6")
    c.rect(3, 4, 3, 8, "3")                             # the scale: a post on a foot, a beam, two hanging pans
    c.rect(2, 8, 4, 8, "3")
    c.rect(0, 3, 6, 3, "3")
    c.pts("0", (0, 4), (0, 5), (6, 4), (6, 5))          # chains
    c.rect(0, 6, 1, 6, "3")
    c.rect(5, 6, 6, 6, "3")
    c.rect(9, 5, 15, 9, "6")                            # the crate: sand slats, coins inside
    c.rect(9, 5, 15, 5, "0")
    c.rect(10, 6, 14, 7, "a")
    c.rect(9, 8, 15, 8, "5")
    c.rect(11, 1 - frame, 13, 3 - frame, "a")           # the coin that hops
    c.pts("0", (12, 2 - frame))
    c.outline("0")
    return c.rows()


# --------------------------------------------------------------------------- boss link
ARROW_U = grid("""
..4..
.444.
44444
..4..
""")
TEXT = grid("""
44.4.44
4..4.4.
4..4.44
""")


def boss_link(frame: int) -> list[str]:
    """Boss link: a red hyperlink portal in the top wall of the last page of a thread. It reads like the section link
    door (button, arrow, underlined text) but its rim pulses maroon, red, paper, red and the underline is red.
    Slot letters W (wall) and digits: 0 ink, 7 maroon, 8 red, 4 paper."""
    rim = ("7", "8", "4", "8")[frame]
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "W")
    c.rect(0, 14, 15, 15, "0")                          # the shadow under the wall row
    c.rect(2, 1, 13, 12, rim)
    c.rect(3, 2, 12, 11, "0")
    ay = 3 - (1 if frame in (1, 2) else 0)              # the arrow nudges up with the pulse
    c.stamp(ARROW_U, 5, ay + 1)
    c.stamp(TEXT, 4, 8)
    c.rect(4, 11, 11, 11, "8")                          # the underline
    c.pts("7" if frame in (0, 3) else "8", (3, 2), (12, 2), (3, 11), (12, 11))   # glow in the corners
    return c.rows()


# --------------------------------------------------------------------------- Kylning hazards


def vent(frame: int) -> list[str]:
    """Hazard vent: a slatted floor grille with an orange glow between the slats and steam that rises higher over three
    frames. Colours: 0 ink, 2 steel, 9 orange, 3 mist, 4 paper."""
    c = Canvas(16, 16)
    c.rect(1, 8, 14, 15, "2")                           # the plate
    c.rect(1, 8, 14, 8, "3")
    for y in (10, 12, 14):                              # slats: glow between ink bars
        c.rect(3, y, 12, y, "9")
    for y in (9, 11, 13):
        c.rect(3, y, 12, y, "0")
    c.outline("0")
    puffs = [
        [(7, 5, 2.0)],
        [(7, 5, 2.4), (8, 2, 1.9)],
        [(7, 5, 2.6), (8, 2.5, 2.2), (7, 0.5, 1.6)],
    ][frame]
    for cx, cy, r in puffs:                             # steam has no outline: it floats over the floor
        c.ellipse(cx + 0.5, cy + 0.5, r, r, "3", shade=lambda nx, ny: "4" if nx + ny < -0.6 else None)
    return c.rows()


def pool(frame: int) -> list[str]:
    """Hazard pool: a spill of coolant with a dashed orange and ink warning edge, a ripple that widens over three frames
    and a spark that jumps. Colours: 0 ink, 9 orange, d navy, e sky, 4 paper."""
    body = Canvas(16, 16)
    body.ellipse(7, 8, 5.4, 4.8, "e")                   # three blobs make an uneven spill
    body.ellipse(10.5, 9, 4.4, 4.2, "e")
    body.ellipse(6, 5.5, 3.6, 2.8, "e")
    c = Canvas(16, 16, body.rows())
    for y in range(16):                                 # shade the lower right of every blob navy
        for x in range(16):
            if c.get(x, y) == "e" and (c.get(x + 1, y + 1) == "." or c.get(x, y + 1) == "." and (x + y) % 2 == 0):
                c.px(x, y, "d")
    edge = Canvas(16, 16, body.rows())
    edge.outline("0", diagonal=True)
    for y in range(16):                                 # the dashed hazard edge: orange and ink in turn
        for x in range(16):
            if edge.get(x, y) == "0":
                c.px(x, y, "9" if (x + y) % 2 == 0 else "0")
    rx = (2.0, 3.6, 5.0)[frame]
    for y in range(16):                                 # the ripple: a thin paper ring that widens and is cut by the shore
        for x in range(16):
            nx, ny = (x + 0.5 - 7.5) / rx, (y + 0.5 - 8.5) / (rx * 0.62)
            if 0.74 <= (nx * nx + ny * ny) ** 0.5 <= 1.0 and c.get(x, y) in ("e", "d"):
                c.px(x, y, "4")
    c.pts("4", [(4, 5), (12, 6), (7, 11)][frame])       # the spark
    c.pts("9", [(5, 5), (11, 6), (8, 11)][frame])
    return c.rows()


ASSETS = [
    Asset("ov_shop_annons", {"idle": [annons(0), annons(1)]}),
    Asset("ov_shop_sell", {"idle": [sell_spot(0), sell_spot(1)]}),
    Asset("ov_boss_link", {"idle": [boss_link(i) for i in range(4)]}),
    Asset("ov_vent", {"idle": [vent(i) for i in range(3)]}),
    Asset("ov_pool", {"idle": [pool(i) for i in range(3)]}),
]
