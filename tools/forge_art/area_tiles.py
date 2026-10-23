"""Overworld tiles that belong to one area or to a few (docs/ART-BIBLE.md section 5, rows 74, 75 and 81 to 83):
the Marknad classifieds board and sell spot, the boss link and the two Kylning hazards, and (run 10, rows 74 and 77 to 81)
the Dagens fynd board and the five deal posts of the Fyndtrådar. They are looked up by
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
    """Hazard pool: a sheet of coolant that fills the whole cell, so the cells of a room's `~` block read as one pool, under a dashed
    orange and ink warning edge on every side (a cell is a hazard tile, whatever its neighbours are). A drip makes a ripple: a small
    ring, then a wider ring, then a navy ring that has faded, and a spark jumps from corner to corner. The ring is lit paper on its
    upper left and navy on its lower right. Colours: 0 ink, 9 orange, d navy, e sky, 4 paper."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "e")
    for i in range(1, 15):                              # the coolant sits below the rim: a navy bevel on the lower right
        c.px(i, 14, "d")
        c.px(14, i, "d")
    rx, lit = ((3.2, "4"), (4.8, "4"), (6.2, "d"))[frame]
    if frame == 0:
        c.rect(7, 7, 8, 8, "4")                         # the drip
    for y in range(2, 14):                              # the ripple: a 1 px ring, lit from the top left
        for x in range(2, 14):
            nx, ny = (x + 0.5 - 7.5) / rx, (y + 0.5 - 7.5) / (rx * 0.62)
            if abs((nx * nx + ny * ny) ** 0.5 - 1.0) * rx <= 0.5:
                c.px(x, y, lit if (nx * -0.6 + ny * -0.8) > -0.05 else "d")
    sx, sy = [(3, 3), (11, 4), (4, 10)][frame]          # the spark: an orange cross with a paper heart
    c.pts("9", (sx - 1, sy), (sx + 1, sy), (sx, sy - 1), (sx, sy + 1))
    c.px(sx, sy, "4")
    for i in range(16):                                 # the dashed hazard edge: orange and ink in turn, orange corners
        for x, y in ((i, 0), (i, 15), (0, i), (15, i)):
            c.px(x, y, "9" if i % 2 == 0 else "0")
    for x, y in ((0, 0), (15, 0), (0, 15), (15, 15)):
        c.px(x, y, "9")
    return c.rows()


# --------------------------------------------------------------------------- Fyndtrådar
# The physical forum (23 Oct, docs/ART-BIBLE.md section 12.9): the Dagens fynd board and the five deal posts stand in F1 among the hub
# set's furniture as things in the room, in 3/4 view, lit from the top left, with a 1 px ink outline and eight colours a frame
# (`OBJECT_TILES` in tools/forge.py). A deal post is a shop counter in its retailer's colours, no logo and no words, with the thing it
# sells on its top; the clerks of three of them stand behind it on the wall row (data/clerks.csv).


def fynd_board(frame: int) -> list[str]:
    """Dagens fynd-tavlan: a notice board on walnut legs, a forest frame with a lime header strip, and three paper deal slips pinned on
    its cloud board, each with a line of steel print and a gold price tag at its foot. The tags take turns to glint (the first on frame
    0, the last on frame 1), so it reads as new deals coming in. It is not the news board (an oak frame round a paper with a red
    masthead) nor Marknad's cork board of ads.
    Colours: 0 ink, j walnut, b forest, c lime, i cloud, 4 paper, 2 steel, a gold."""
    c = Canvas(16, 16)
    c.rect(3, 12, 3, 15, "j")                           # the legs
    c.rect(12, 12, 12, 15, "j")
    c.rect(1, 1, 14, 12, "b")                           # the frame
    c.rect(2, 2, 13, 3, "c")                            # the header
    c.rect(2, 4, 13, 11, "i")                           # the board
    for k, x in enumerate((3, 7, 11)):
        c.rect(x, 5, x + 2, 10, "4")                    # a slip
        c.rect(x, 6, x + 1, 6, "2")
        c.rect(x + 1, 9, x + 2, 10, "a")                # its price tag
        if k == (0 if frame == 0 else 2):
            c.px(x + 2, 9, "4")                         # the glint
    c.outline("0")
    return c.rows()


def counter(c: Canvas, front: str, lit: str, kick: str, top: str = "i", edge: str = "4") -> None:
    """The counter of a deal post, on the tile's last rows: a top seen from above (rows 7 to 9, its back edge lit), a front in the
    retailer's colour under a lit lip, and a kick strip in its shade."""
    c.rect(1, 7, 14, 9, top)
    c.rect(1, 7, 14, 7, edge)
    c.rect(1, 10, 14, 14, front)
    c.rect(1, 10, 14, 10, lit)
    c.rect(1, 14, 14, 14, kick)


def deal_unet(frame: int) -> list[str]:
    """Unet's deal post: a paper counter with an orange lip and a cloud kick under an oak top, and a sand parcel on it with an oak tape
    line and a paper address label, its lid flap lifting on the second frame (the parcels Unet ships).
    Colours: 0 ink, 4 paper, 9 orange, i cloud, k oak, l cream, 6 sand."""
    c = Canvas(16, 16)
    counter(c, "4", "9", "i", top="k", edge="l")
    c.rect(4, 3, 11, 4, "l")                            # the parcel: lid, front, tape and label
    c.rect(4, 5, 11, 8, "6")
    c.rect(7, 3, 8, 8, "k")
    c.rect(9, 6, 10, 7, "4")
    if frame:
        c.rect(4, 1, 7, 2, "l")                         # the flap, lifted
    c.outline("0")
    return c.rows()


MEGAPHONE = grid("""
........n
......aan
....aaaan
aaaaaaaan
aaaaaaaan
.n..nnnnn
.n.......
""")


def deal_webhallon(frame: int) -> list[str]:
    """Webhallon's deal post: a red counter with a paper lip and a maroon kick under a cloud top, and a gold megaphone on it that jumps
    1 px as it shouts on the second frame, two paper shout lines at its mouth.
    Colours: 0 ink, 8 red, 4 paper, 7 maroon, i cloud, a gold, n ochre."""
    c = Canvas(16, 16)
    counter(c, "8", "4", "7")
    c.stamp(MEGAPHONE, 3, 0 if frame else 1)
    c.outline("0")
    if frame:
        c.pts("4", (14, 1), (14, 3), (13, 5))            # shouting
    return c.rows()


def deal_eljatten(frame: int) -> list[str]:
    """Eljätten's deal post: a forest counter with a lime lip and a pine kick under a cloud top, and a small television on it with a
    gold warranty seal on its screen that glints on the second frame.
    Colours: 0 ink, b forest, c lime, o pine, i cloud, 4 paper, 1 dusk, a gold."""
    c = Canvas(16, 16)
    counter(c, "b", "c", "o")
    c.rect(3, 1, 12, 7, "1")                            # the set: a dusk case round its screen, on a foot
    c.rect(4, 2, 11, 6, "o")
    c.ellipse(7.5, 4, 2.0, 2.0, "a")                    # the seal
    c.px(7, 4, "1" if not frame else "4")
    c.outline("0")
    return c.rows()


def deal_inkomplett(frame: int) -> list[str]:
    """Inkomplett's deal post: an orange counter with a sand lip and a rust kick under a cloud top, a mist till on it with a lit
    orange display whose digits tick over, and a steel cable hanging loose over the counter's edge, its plug off, that twitches on the
    second frame.
    Colours: 0 ink, 9 orange, 6 sand, m rust, i cloud, 4 paper, 3 mist, 2 steel."""
    c = Canvas(16, 16)
    counter(c, "9", "6", "m")
    c.rect(2, 2, 9, 7, "3")                             # the till
    c.rect(2, 2, 9, 2, "4")
    c.rect(3, 3, 8, 4, "9")                             # its display
    c.pts("0", *([(4, 4), (6, 4), (7, 4)] if frame == 0 else [(4, 4), (5, 4), (7, 4)]))
    c.pts("0", (3, 6), (5, 6), (7, 6))                  # keys
    c.outline("0")
    z = frame
    c.rect(11, 6, 11, 6, "2")                           # the cable: off the top, over the edge, its plug swinging
    c.rect(12, 7, 12, 11 + z, "2")
    c.px(13, 12 + z, "2")
    return c.rows()


HEADSET = grid("""
..222222..
.2......2.
.2......2.
33......33
33..22..33
33..22..33
....22....
..222222..
""")


def deal_netoffnet(frame: int) -> list[str]:
    """NetOffNet's deal post: a navy counter with a sky lip and a dusk kick under a cloud top, and a headset on a steel stand on it, its
    mist ear cups and a sky light on one of them that blinks (on in frame 0).
    Colours: 0 ink, d navy, e sky, 1 dusk, i cloud, 4 paper, 2 steel, 3 mist."""
    c = Canvas(16, 16)
    counter(c, "d", "e", "1")
    c.stamp(HEADSET, 3, 0)
    if frame == 0:
        c.px(11, 4, "e")
    c.outline("0")
    return c.rows()


ASSETS = [
    Asset("ov_shop_annons", {"idle": [annons(0), annons(1)]}),
    Asset("ov_shop_sell", {"idle": [sell_spot(0), sell_spot(1)]}),
    Asset("ov_boss_link", {"idle": [boss_link(i) for i in range(4)]}),
    Asset("ov_vent", {"idle": [vent(i) for i in range(3)]}),
    Asset("ov_pool", {"idle": [pool(i) for i in range(3)]}),
    Asset("ov_board_fynd", {"idle": [fynd_board(0), fynd_board(1)]}),
    Asset("ov_shop_deal_unet", {"idle": [deal_unet(0), deal_unet(1)]}),
    Asset("ov_shop_deal_webhallon", {"idle": [deal_webhallon(0), deal_webhallon(1)]}),
    Asset("ov_shop_deal_eljatten", {"idle": [deal_eljatten(0), deal_eljatten(1)]}),
    Asset("ov_shop_deal_inkomplett", {"idle": [deal_inkomplett(0), deal_inkomplett(1)]}),
    Asset("ov_shop_deal_netoffnet", {"idle": [deal_netoffnet(0), deal_netoffnet(1)]}),
]
