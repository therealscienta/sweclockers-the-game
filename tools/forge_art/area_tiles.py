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
    """Hazard vent (K2), a thing in the deck of the ice moon colony (23 Oct, docs/ART-BIBLE.md section 12.9): a steel grate set in the
    plates inside a frame of gold and ink hazard stripes, as round the colony's hatches on the map, an icy glow under its slats, and
    freezing vapour that rises higher over three frames. Colours: 0 ink, a gold, 2 steel, h pewter, t ice, 3 mist, i cloud, 4 paper."""
    c = Canvas(16, 16)
    for y in range(5, 16):                              # the hazard stripes round the grate, on the diagonal
        for x in range(1, 15):
            if x < 3 or x > 12 or y < 7 or y > 13:
                c.px(x, y, "a" if (x + y) // 2 % 2 == 0 else "0")
    c.rect(3, 7, 12, 13, "t")                           # the glow under the grate
    for y in (7, 9, 11, 13):                            # the slats: steel, lit on top
        c.rect(3, y, 12, y, "2")
    c.rect(3, 7, 12, 7, "h")
    c.rect(3, 8, 3, 13, "2")
    c.rect(12, 8, 12, 13, "2")
    puffs = [
        [(8.0, 6.5, 3.0), (5.5, 4.5, 2.0)],
        [(8.0, 6.0, 3.4), (5.0, 3.5, 2.4), (10.0, 2.5, 2.2)],
        [(8.0, 6.0, 3.6), (5.0, 3.0, 2.8), (10.5, 2.0, 2.6), (7.5, 0.8, 2.0)],
    ][frame]
    for cx, cy, r in puffs:                             # vapour has no outline: it floats over the floor, mist under, paper on top
        c.ellipse(cx, cy, r, r * 0.85, "i", shade=lambda nx, ny: "4" if nx + ny < -0.5 else "3" if ny > 0.55 else None)
    return c.rows()


# How far the spill stays in from each side of its cell, at each pixel along the side: 0 runs to the edge and meets the spill of the
# next cell, so the cells of a `~` block read as one spill; the corners stay dry.
POOL_TOP = (4, 2, 1, 1, 0, 0, 0, 1, 1, 1, 0, 0, 0, 1, 2, 4)
POOL_BOTTOM = (4, 2, 1, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 1, 2, 4)
POOL_LEFT = (4, 2, 1, 0, 0, 0, 1, 1, 0, 0, 0, 0, 1, 1, 2, 4)
POOL_RIGHT = (4, 2, 1, 1, 0, 0, 0, 0, 0, 1, 1, 0, 0, 1, 2, 4)


def pool(frame: int) -> list[str]:
    """Hazard pool (K3), a spill of coolant on the deck of the ice moon colony (23 Oct): azure that runs out to the edges of its cell in
    places (`POOL_*`), so the cells of a room's `~` block join into one spill with a ragged rim. Navy where the rim holds it on the lower
    right, sky on the upper left, streaks of light that shift on the surface, a drop that rings out over three frames and a spark that
    jumps from place to place: the coolant is live. Colours: d navy, s azure, e sky, t ice, 9 orange, 4 paper."""
    c = Canvas(16, 16)
    for y in range(16):
        for x in range(16):
            if POOL_TOP[x] <= y <= 15 - POOL_BOTTOM[x] and POOL_LEFT[y] <= x <= 15 - POOL_RIGHT[y]:
                c.px(x, y, "s")
    src = [r[:] for r in c.p]

    def dry(x: int, y: int) -> bool:
        return 0 <= x < 16 and 0 <= y < 16 and src[y][x] == "."

    for y in range(16):                                 # the rim, where the spill ends inside the cell
        for x in range(16):
            if src[y][x] == "s" and (dry(x + 1, y) or dry(x, y + 1) or dry(x + 1, y + 1)):
                c.px(x, y, "d")
            elif src[y][x] == "s" and (dry(x - 1, y) or dry(x, y - 1) or dry(x - 1, y - 1)):
                c.px(x, y, "e")
    streaks = (((3, 4, 4), (9, 9, 3), (5, 12, 2)), ((4, 4, 4), (8, 9, 3), (6, 12, 2)), ((3, 4, 3), (9, 9, 4), (5, 12, 3)))[frame]
    for x0, y, n in streaks:
        c.rect(x0, y, x0 + n - 1, y, "e")
    c.px(streaks[0][0], streaks[0][1], "t")
    if frame == 0:                                      # the drop, then its ring
        c.px(11, 5, "t")
    elif frame == 1:
        c.pts("e", (10, 5), (12, 5), (11, 4), (11, 6))
    else:
        c.pts("e", (9, 5), (13, 5), (10, 4), (12, 4), (10, 6), (12, 6))
    sx, sy = ((4, 10), (12, 12), (7, 7))[frame]         # the spark: an orange cross with a paper heart
    c.pts("9", (sx - 1, sy), (sx + 1, sy), (sx, sy - 1), (sx, sy + 1))
    c.px(sx, sy, "4")
    return c.rows()


# --------------------------------------------------------------------------- Fyndtrådar


def fynd_board(frame: int) -> list[str]:
    """Dagens fynd-tavlan: a steel frame with a lit mist rim round a paper list of three deals, each a line of small print
    with a gold price tag at its end. The tags take turns to glint (the first on frame 0, the last on frame 1), so it reads
    as new deals coming in. It is not the Marknad board: that is brown cork with big ads.
    Colours: 0 ink, 2 steel, 3 mist, 4 paper, a gold."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 14, "2")
    c.rect(1, 1, 14, 1, "3")                            # the lit top and left edges of the frame
    c.rect(1, 1, 1, 13, "3")
    c.rect(1, 14, 14, 14, "0")
    c.rect(2, 2, 13, 13, "4")
    for row, y in enumerate((3, 7, 11)):
        c.rect(3, y, 8, y, "0")                         # a headline and, but for the last, a line under it
        if row < 2:
            c.rect(3, y + 2, 5, y + 2, "0")
        c.rect(10, y, 12, y + 1, "a")                   # the price tag
        c.px(10, y, "0")                                # its hole
        if row == (0 if frame == 0 else 2):
            c.px(12, y, "4")                            # the glint
    return c.rows()


def deal_unet(frame: int) -> list[str]:
    """Unet's deal post: a stack of two taped parcels with an address label, the top one leaning 1 px on the second frame, and
    a clipboard with a gold clip and a few ticked lines beside it. Colours: 0 ink, 6 sand, 5 brown, 4 paper, a gold."""
    c = Canvas(16, 16)
    c.rect(1, 9, 8, 14, "6")                            # the big parcel
    c.rect(4, 9, 4, 14, "5")
    c.rect(1, 8, 8, 8, "0")
    c.rect(1, 11, 2, 12, "4")                           # its address label
    c.px(1, 12, "0")
    c.rect(2 + frame, 3, 7 + frame, 7, "6")             # the small parcel on top, leaning
    c.rect(4 + frame, 3, 4 + frame, 7, "5")
    c.rect(10, 4, 15, 14, "5")                          # the clipboard
    c.rect(11, 6, 14, 13, "4")
    c.rect(12, 3, 13, 5, "a")                           # its clip
    c.pts("0", (11, 8), (12, 8), (11, 10), (12, 10), (13, 10), (11, 12), (12, 12))
    c.pts("0", (14, 8), (14, 12))
    c.outline("0")
    return c.rows()


def deal_webhallon(frame: int) -> list[str]:
    """Webhallon's deal post: a gold megaphone on a steel stand that jumps 1 px as it shouts, with a red price tag on each
    side that flash in turn (a lit tag is gold). Colours: 0 ink, a gold, 8 red, 4 paper, 2 steel."""
    c = Canvas(16, 16)
    c.rect(4, 13, 11, 14, "2")                          # the stand
    c.rect(7, 8, 8, 12, "2")
    j = 1 - frame
    c.rect(2, 4 + j, 5, 6 + j, "a")                     # the megaphone: handle and a bell opening to the right
    c.poly([(5, 3.5 + j), (13.5, 0.5 + j), (13.5, 8.5 + j), (5, 6.5 + j)], "a")
    c.rect(13, 1 + j, 13, 8 + j, "0")                   # the mouth rim
    for x, lit in ((1, frame == 0), (11, frame == 1)):  # the two price tags
        c.rect(x, 9, x + 3, 12, "a" if lit else "8")
        c.px(x + 1, 9, "0")
        c.rect(x + 1, 11, x + 2, 11, "0" if lit else "4")
    c.outline("0")
    return c.rows()


def deal_eljatten(frame: int) -> list[str]:
    """Eljätten's deal post: a green banner with a gold warranty seal between lines of paper print, its hem swaying, above a brown brochure rack with two
    shelves of leaflets, one of which is pulled up 1 px on the second frame. Colours: 0 ink, b forest, 4 paper, 5 brown, a gold."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 5, "b")                            # the banner
    c.ellipse(7.5, 3.5, 2.5, 2.4, "a")                  # the warranty seal, in gold, between lines of small print
    c.px(7, 3, "0")
    c.pts("4", (2, 2), (3, 2), (4, 2), (2, 4), (3, 4), (11, 2), (12, 2), (13, 2), (11, 4), (12, 4))
    sway = frame
    c.pts("b", *[(x + sway % 2, 6) for x in (2, 4, 6, 8, 10, 12)])   # the ragged hem
    c.rect(1, 8, 14, 14, "5")                           # the rack
    c.rect(2, 9, 13, 10, "0")
    c.rect(2, 12, 13, 13, "0")
    for i, x in enumerate((3, 6, 9, 12)):               # leaflets: a coloured top over paper
        up = 1 if (frame and i == 1) else 0
        c.rect(x - 1 + 0, 9 - up, x, 10, "4")
        c.px(x - 1, 9 - up, "b" if i % 2 == 0 else "a")
        c.rect(x - 1, 12, x, 13, "4")
        c.px(x - 1, 12, "a" if i % 2 == 0 else "b")
    c.outline("0")
    return c.rows()


def deal_inkomplett(frame: int) -> list[str]:
    """Inkomplett's deal post: a mist till with a lit orange display of dark digits, a block of keys and an orange drawer, and
    a loose steel cable lying on the floor beside it with its plug off. The digits tick over and the cable twitches on the
    second frame. Colours: 0 ink, 3 mist, 9 orange, 2 steel."""
    c = Canvas(16, 16)
    c.rect(1, 8, 10, 13, "3")                           # the till
    c.rect(2, 3, 9, 7, "3")
    c.rect(3, 4, 8, 6, "9")                             # the display
    c.pts("0", *([(4, 5), (6, 5), (7, 5)] if frame == 0 else [(4, 5), (5, 5), (7, 5)]))
    c.pts("0", (3, 9), (5, 9), (7, 9), (9, 9), (3, 11), (5, 11), (7, 11), (9, 11))   # keys
    c.rect(2, 13, 9, 13, "9")                           # the drawer
    z = frame
    c.rect(11, 13, 12, 13, "2")                         # the cable on the floor, plug off
    c.rect(13, 12 - z, 14, 12 - z, "2")
    c.px(15, 13, "2")
    c.px(15, 14, "0")
    c.outline("0")
    return c.rows()


def deal_netoffnet(frame: int) -> list[str]:
    """NetOffNet's deal post: a headset hung on a steel stand over a navy desk mat, with its cable in a tangle on the mat and
    a blinking sky light on one ear cup. Colours: 0 ink, 2 steel, 3 mist, d navy, e sky."""
    c = Canvas(16, 16)
    c.rect(1, 11, 14, 14, "d")                          # the desk mat
    c.rect(7, 9, 8, 11, "2")                            # the stand
    c.ellipse(7.5, 7.5, 5.5, 5.5, "2")                  # the band
    c.ellipse(7.5, 8.5, 3.5, 4.5, ".")
    c.rect(2, 7, 4, 10, "3")                            # the ear cups
    c.rect(11, 7, 13, 10, "3")
    if frame == 0:
        c.px(12, 8, "e")
    c.pts("2", (3, 11), (4, 12))                        # the microphone boom
    c.ellipse(6.5, 12.5, 2.8, 1.4, "3")                 # the tangle: two loops of cable over the mat, one in each colour
    c.px(6, 12, "d")
    c.ellipse(10.5, 12.5, 2.8, 1.4, "2")
    c.px(10, 12, "d")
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
