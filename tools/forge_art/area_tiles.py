"""Overworld tiles that belong to one area or to a few (docs/ART-BIBLE.md section 5, rows 74, 75 and 81 to 83):
the Marknad classifieds board and sell spot, the boss link and the two Kylning hazards, and (run 10, rows 74 and 77 to 81)
the Dagens fynd board and the five deal posts of the Fyndtrådar. They are looked up by
name (`tile_<id>.png`, no slot letters except in the boss link, which also sits in slots 37 to 40 of the D, G, K
and O tilesets), so every one is drawn with literal palette digits. Budget: five colours per frame, ink counted.
"""
from forge_art.furniture import place
from forge_art.look_m import counter as market_counter   # area_tiles has its own `counter`, the deal counters'
from forge_art.pix import Asset, Canvas, grid

# --------------------------------------------------------------------------- Marknad


def annons(frame: int) -> list[str]:
    """Annonstavla in the neon night market (23 Oct, docs/ART-BIBLE.md section 12.9): a cork board on two walnut legs in a brown frame
    with a strip of sky neon along its top, lighting three paper ads with slate text lines, and two orange price tags that swing 1 px on
    the second frame. An object, so eight colours a frame (`forge.py`, `OBJECT_TILES`): ink, slate, paper, walnut, brown, oak, orange,
    sky."""
    c = Canvas(16, 16)
    c.rect(3, 12, 3, 15, "j")                           # the legs
    c.rect(12, 12, 12, 15, "j")
    c.rect(1, 1, 14, 12, "5")                           # the frame
    c.rect(1, 1, 14, 1, "e")                            # the neon strip
    c.rect(2, 2, 13, 11, "k")                           # the cork
    c.rect(3, 3, 6, 10, "4")                            # ad 1: tall, a photo block and a text line
    c.rect(4, 4, 5, 5, "g")
    c.rect(4, 7, 5, 7, "g")
    c.rect(8, 3, 12, 6, "4")                            # ad 2
    c.rect(9, 4, 11, 4, "g")
    c.rect(8, 8, 12, 10, "4")                           # ad 3
    c.rect(9, 9, 10, 9, "g")
    t = frame                                           # the price tags, tied on the corners, swing
    c.rect(5, 9 + t, 7, 10 + t, "9")
    c.rect(11, 5 - t, 13, 6 - t, "9")
    c.outline("0")
    return c.rows()


def sell_spot(frame: int) -> list[str]:
    """The sell spot, the middle of the sell counter (23 Oct): the night counter of `look_m.counter`, whose ends are Marknad's kit
    pieces 120 and 121 on each side, with a brass scale on it and a gold coin that glints on the first frame. An object, so eight
    colours a frame: ink, paper, brown, sand, gold, sky, walnut, ochre."""
    c = Canvas(16, 16)
    place(c, market_counter(), 0, 15)
    s = Canvas(12, 10)                                  # the scale: two pans on a beam on a post
    s.rect(5, 2, 6, 7, "n")
    s.rect(1, 2, 10, 2, "n")
    s.rect(1, 5, 3, 5, "n")
    s.rect(8, 5, 10, 5, "n")
    s.rect(1, 3, 1, 4, "n")
    s.rect(10, 3, 10, 4, "n")
    s.rect(3, 8, 8, 8, "n")
    s.outline("0")
    place(c, s, 1, 9)
    coin = Canvas(5, 5)
    coin.rect(1, 1, 3, 3, "a")
    coin.outline("0")
    place(c, coin, 11, 8)
    if frame == 0:
        c.px(12, 5, "4")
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
# The space station port (23 Oct, docs/ART-BIBLE.md section 12.9, "Startsidan and Fyndtrådar"): the Dagens fynd board and the five deal
# posts stand in F1 among the station's fittings as things in the room, in 3/4 view, lit from the top left, with a 1 px ink outline and
# eight colours a frame (`OBJECT_TILES` in tools/forge.py). A deal post is a kiosk on the deck: a pewter top, a front in its retailer's
# colours, no logo and no words, a slate kick plate, and the thing it sells on its top. The posts stand a row into the room and a clerk
# stands behind each (data/clerks.csv), clear of the HUD band.


def fynd_board(frame: int) -> list[str]:
    """Dagens fynd-tavlan: a deal screen on a steel stand, a steel frame with a lime header strip round a navy screen, three cloud deal
    cards on it, each with a line of slate print and a gold price tag at its foot. The tags take turns to glint (the first on frame 0, the
    last on frame 1), so it reads as new deals coming in. It is not the news board nor Marknad's board of ads.
    Colours: 0 ink, 2 steel, c lime, d navy, i cloud, g slate, a gold, 4 paper."""
    c = Canvas(16, 16)
    c.rect(7, 12, 8, 14, "2")                           # the stand and its foot
    c.rect(4, 15, 11, 15, "2")
    c.rect(1, 1, 14, 12, "2")                           # the frame
    c.rect(2, 2, 13, 3, "c")                            # the header
    c.rect(2, 4, 13, 11, "d")                           # the screen
    for k, x in enumerate((3, 7, 11)):
        c.rect(x, 5, x + 2, 10, "i")                    # a card
        c.rect(x, 6, x + 1, 6, "g")
        c.rect(x + 1, 9, x + 2, 10, "a")                # its price tag
        if k == (0 if frame == 0 else 2):
            c.px(x + 2, 9, "4")                         # the glint
    c.outline("0")
    return c.rows()


def counter(c: Canvas, front: str, lit: str, kick: str = "g", top: str = "h", edge: str = "i") -> None:
    """The kiosk of a deal post, on the tile's last rows: a pewter top seen from above (rows 7 to 9, its back edge lit cloud), a front in
    the retailer's colour under a lit lip, and a slate kick plate."""
    c.rect(1, 7, 14, 9, top)
    c.rect(1, 7, 14, 7, edge)
    c.rect(1, 10, 14, 14, front)
    c.rect(1, 10, 14, 10, lit)
    c.rect(1, 14, 14, 14, kick)


def deal_unet(frame: int) -> list[str]:
    """Unet's deal post: a paper kiosk with an orange lip, and a sand parcel on it with a paper lid, an oak tape line and a paper address
    label, its lid flap lifting on the second frame (the parcels Unet ships).
    Colours: 0 ink, 4 paper, 9 orange, g slate, h pewter, i cloud, 6 sand, k oak."""
    c = Canvas(16, 16)
    counter(c, "4", "9")
    c.rect(4, 3, 11, 4, "4")                            # the parcel: lid, front, tape and label
    c.rect(4, 5, 11, 8, "6")
    c.rect(7, 3, 8, 8, "k")
    c.rect(9, 6, 10, 7, "4")
    if frame:
        c.rect(4, 1, 7, 2, "4")                         # the flap, lifted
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
    """Webhallon's deal post: a red kiosk with a paper lip, and a gold megaphone on it that jumps 1 px as it shouts on the second frame,
    paper shout lines at its mouth.
    Colours: 0 ink, 8 red, 4 paper, g slate, h pewter, i cloud, a gold, n ochre."""
    c = Canvas(16, 16)
    counter(c, "8", "4")
    c.stamp(MEGAPHONE, 3, 0 if frame else 1)
    c.outline("0")
    if frame:
        c.pts("4", (14, 1), (14, 3), (13, 5))            # shouting
    return c.rows()


def deal_eljatten(frame: int) -> list[str]:
    """Eljätten's deal post: a forest kiosk with a lime lip, and a small screen on it, a slate case round a pine screen with a gold
    warranty seal that glints on the second frame.
    Colours: 0 ink, b forest, c lime, g slate, h pewter, i cloud, o pine, a gold."""
    c = Canvas(16, 16)
    counter(c, "b", "c")
    c.rect(3, 1, 12, 7, "g")                            # the set: a slate case round its screen
    c.rect(4, 2, 11, 6, "o")
    c.ellipse(7.5, 4, 2.0, 2.0, "a")                    # the seal
    c.px(7, 4, "o" if not frame else "i")
    c.outline("0")
    return c.rows()


def deal_inkomplett(frame: int) -> list[str]:
    """Inkomplett's deal post: an orange kiosk with a sand lip, a mist till on it with a lit orange display whose digits tick over, and a
    steel cable hanging loose over the kiosk's edge, its plug off, that twitches on the second frame.
    Colours: 0 ink, 9 orange, 6 sand, g slate, h pewter, i cloud, 3 mist, 2 steel."""
    c = Canvas(16, 16)
    counter(c, "9", "6")
    c.rect(2, 2, 9, 7, "3")                             # the till
    c.rect(2, 2, 9, 2, "i")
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
    """NetOffNet's deal post: a navy kiosk with a sky lip, and a headset on a steel stand on it, its mist ear cups and a sky light on one
    of them that blinks (on in frame 0).
    Colours: 0 ink, d navy, e sky, g slate, h pewter, i cloud, 2 steel, 3 mist."""
    c = Canvas(16, 16)
    counter(c, "d", "e")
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
