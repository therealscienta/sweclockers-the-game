"""Overworld tilesets (docs/ART-BIBLE.md sections 2 and 5), 64 slots of 16x16.

Slots 0-40 are the shared tiles, assembled here from `tiles.py`; 41-63 are
drawn per set. Everything is written in slot letters (F floor, S speck, W wall,
R rim, A accent, H accent shade) and baked per area by `forge.py`. A set shared
by two areas (the hub) bakes twice. Props and decor keep a transparent
background so the floor under them shows through.

  0-15   wall autotile (mask N=1 E=2 S=4 W=8)      37-40  boss link (row 81), D G K O only
  16-19  floor variants                            41-52  area props, see PROPS_*
  20-27  pager e (2), w (2), link n (2), s (2)     53-63  decor, see DECOR_*
  28     lock overlay   29-30 pickup base          Multi-tile props run TL TR BL BR.
  31-32  Kaffemaskin    33-34 news board  35-36 help board
"""
from forge_art import area_tiles, interiors, tiles
from forge_art.pix import Asset, Canvas, blank, grid, sub

BLANK = blank(16, 16)
BOSS_LINK = area_tiles.ASSETS[2].anims["idle"]        # slots 37-40 of the D, G, K and O sets


def shared(boss_link: list[list[str]] | None = None) -> list[list[str]]:
    """Slots 0-40. `boss_link` is the four frames of slots 37-40, left blank for the hub (no boss link there)."""
    by_id = {a.id: a for a in tiles.ASSETS}
    door_p, door_l = by_id["ov_door_pager"].anims, by_id["ov_door_link"].anims
    out = list(by_id["ov_wall"].anims["auto"])
    out += by_id["ov_floor"].anims["v"]
    out += door_p["e"] + door_p["w"] + door_l["n"] + door_l["s"]
    out += by_id["ov_lock"].anims["idle"]
    for i in ("ov_pickup_base", "ov_kaffemaskin", "ov_board_news", "ov_board_help"):
        (frames,) = by_id[i].anims.values()
        out += frames
    out += boss_link or [BLANK] * 4                      # boss link
    assert len(out) == 41
    return out


def quad(c: Canvas) -> list[list[str]]:
    """A 32x32 canvas as four tiles, TL TR BL BR."""
    f = c.rows()
    return [sub(f, x, y, 16, 16) for y in (0, 16) for x in (0, 16)]


def card(c: Canvas, x0, y0, x1, y1, body="W", lit="R", shade="0") -> None:
    """A post card: lit rim on the top and left, a 2 px ink shadow below and right."""
    c.rect(x0, y0, x1, y1, body)
    c.rect(x0, y0, x1, y0, lit)
    c.rect(x0, y0, x0, y1, lit)
    c.rect(x0, y1 - 1, x1, y1, shade)
    c.rect(x1 - 1, y0, x1, y1, shade)


# ------------------------------------------------------------------- hub (S, F)
def post_block() -> list[list[str]]:
    """A forum post as a solid block: header strip, avatar slot with a bust, text lines."""
    c = Canvas(32, 32)
    card(c, 0, 0, 31, 31)
    c.rect(2, 2, 29, 7, "A")
    c.rect(4, 4, 12, 5, "4")                             # user name
    c.rect(25, 4, 27, 5, "0")                            # post number
    c.rect(3, 10, 12, 19, "0")                           # avatar slot
    c.ellipse(7.5, 14, 2.3, 2.6, "R")
    c.ellipse(7.5, 20.5, 4.2, 3.4, "R")
    c.rect(3, 20, 12, 23, "W")
    c.rect(3, 20, 12, 20, "0")
    c.rect(15, 11, 28, 11, "4")
    c.rect(15, 14, 25, 14, "4")
    c.rect(15, 17, 27, 17, "4")
    c.rect(3, 23, 27, 23, "4")
    c.rect(3, 26, 21, 26, "4")
    return quad(c)


def quote_block() -> list[list[str]]:
    """A quote box: accent bar, short lead-in, then a nested quote box."""
    c = Canvas(32, 32)
    card(c, 0, 0, 31, 31)
    c.rect(3, 3, 4, 27, "A")
    c.rect(7, 4, 14, 4, "R")
    c.rect(7, 7, 27, 7, "4")
    c.rect(7, 10, 23, 10, "4")
    c.rect(7, 13, 28, 26, "0")                           # nested quote
    c.rect(8, 14, 8, 25, "A")
    c.rect(11, 16, 25, 16, "4")
    c.rect(11, 19, 21, 19, "4")
    c.rect(11, 22, 26, 22, "4")
    return quad(c)


def avatar_slot() -> list[str]:
    """Framed portrait on a plinth: an empty member avatar."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 12, "R")
    c.rect(2, 2, 13, 12, "A")
    c.rect(3, 3, 12, 11, "0")
    c.ellipse(8, 6, 2.2, 2.4, "4")
    c.ellipse(8, 12.5, 3.8, 2.8, "4")
    c.rect(3, 12, 12, 12, "A")
    c.rect(4, 13, 11, 14, "W")
    c.rect(3, 15, 12, 15, "0")
    return c.rows()


def reply_box() -> list[str]:
    """Reply field with a caret and a send button."""
    c = Canvas(16, 16)
    card(c, 1, 2, 14, 14)
    c.rect(3, 4, 12, 8, "0")
    c.rect(4, 5, 4, 7, "4")                              # caret
    c.rect(6, 6, 10, 6, "R")
    c.rect(9, 10, 12, 11, "A")
    return c.rows()


def pinned_note() -> list[str]:
    """Klistrad: a note held by an accent pin."""
    c = Canvas(16, 16)
    c.rect(2, 3, 13, 14, "4")
    c.rect(10, 3, 13, 6, "R")                            # folded corner
    c.rect(3, 8, 11, 8, "0")
    c.rect(3, 10, 12, 10, "0")
    c.rect(3, 12, 8, 12, "0")
    c.ellipse(7.5, 3.5, 2.6, 2.6, "A")
    c.pts("4", (6, 2))
    c.outline("0")
    return c.rows()


def scrollbar() -> list[str]:
    """A scrollbar column: a post at the edge of a page."""
    c = Canvas(16, 16)
    c.rect(4, 0, 11, 15, "0")
    c.rect(5, 1, 10, 14, "W")
    c.rect(5, 1, 5, 14, "R")
    c.rect(6, 4, 9, 11, "A")
    c.rect(6, 4, 9, 4, "R")
    c.pts("4", (7, 2), (8, 2), (7, 13), (8, 13))
    return c.rows()


PROPS_HUB = post_block() + quote_block() + [avatar_slot(), reply_box(), pinned_note(), scrollbar()]


def rule_mid() -> list[str]:
    c = Canvas(16, 16)
    for x in range(0, 16, 4):
        c.rect(x, 8, x + 2, 8, "R")
    return c.rows()


def rule_end(left: bool) -> list[str]:
    """A divider that starts (left) or stops (right) at an accent diamond."""
    c = Canvas(16, 16)
    for x in (range(10, 16, 4) if left else range(0, 6, 4)):
        c.rect(x, 8, x + 2, 8, "R")
    c.poly([(5, 8), (8, 5), (11, 8), (8, 11)], "A")
    return c.rows()


def chevrons() -> list[str]:
    """A pair of quote chevrons, the forum's reply marker."""
    c = Canvas(16, 16)
    big = grid("""
A..A....
.A..A...
..A..A..
...A..A.
..A..A..
.A..A...
A..A....
""")
    c.stamp(big, 4, 4)
    return c.rows()


def avatar_outline() -> list[str]:
    c = Canvas(16, 16)
    for i in range(2, 14, 4):
        c.rect(i, 2, i + 1, 2, "R")
        c.rect(i, 13, i + 1, 13, "R")
        c.rect(2, i, 2, i + 1, "R")
        c.rect(13, i, 13, i + 1, "R")
    c.ellipse(7.5, 6.5, 1.8, 2.0, "R")
    c.ellipse(7.5, 11.5, 3.0, 2.0, "R")
    c.rect(3, 12, 12, 12, ".")
    return c.rows()


SMILEY = grid("""
...0000...
..0aaaa0..
.0aaaaaa0.
0aa0aa0aa0
0aaaaaaaa0
0a0aaaa0a0
0aa0000aa0
.0aaaaaa0.
..0aaaa0..
...0000...
""")


def smiley() -> list[str]:
    c = Canvas(16, 16)
    c.stamp(SMILEY, 3, 3)
    return c.rows()


def bullets() -> list[str]:
    c = Canvas(16, 16)
    for y in (3, 7, 11):
        c.rect(3, y, 4, y + 1, "A")
        c.rect(7, y, 12, y, "R")
    return c.rows()


def votes() -> list[str]:
    c = Canvas(16, 16)
    c.poly([(8, 2), (12.5, 7), (3.5, 7)], "A")
    c.rect(7, 7, 8, 8, "A")
    c.poly([(3.5, 9), (12.5, 9), (8, 14)], "R")
    return c.rows()


def reply_arrow() -> list[str]:
    c = Canvas(16, 16)
    c.rect(5, 9, 12, 9, "R")
    c.rect(12, 7, 12, 9, "R")
    c.rect(11, 6, 11, 6, "R")
    c.poly([(2, 9.5), (6, 5.5), (6, 13.5)], "R")
    return c.rows()


def caret() -> list[str]:
    c = Canvas(16, 16)
    c.rect(7, 3, 8, 12, "4")
    c.rect(5, 3, 10, 3, "4")
    c.rect(5, 12, 10, 12, "4")
    return c.rows()


def pushpin() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(8, 6, 3, 3, "a")
    c.pts("4", (7, 5))
    c.rect(7, 9, 8, 12, "R")
    c.pts("R", (7, 13))
    return c.rows()


DECOR_HUB = [rule_mid(), rule_end(True), rule_end(False), chevrons(), avatar_outline(),
             smiley(), bullets(), votes(), reply_arrow(), caret(), pushpin()]


# --------------------------------------------------------- Stationara (D, beige)
def tower_case() -> list[list[str]]:
    """Beige tower seen from the front: two bays, a floppy drive, a vent and a power button."""
    c = Canvas(32, 32)
    c.rect(1, 1, 30, 30, "6")
    c.rect(1, 1, 30, 1, "4")
    c.rect(1, 1, 1, 30, "4")
    c.rect(29, 2, 30, 30, "5")
    c.rect(2, 29, 30, 30, "5")
    c.rect(5, 4, 26, 8, "5")                              # 5.25 inch bay
    c.rect(6, 5, 25, 7, "0")
    c.rect(8, 6, 21, 6, "6")
    c.rect(5, 11, 26, 14, "5")                            # floppy bay
    c.rect(6, 12, 15, 12, "0")
    c.rect(6, 13, 15, 13, "0")
    c.rect(19, 12, 21, 13, "0")
    c.pts("c", (24, 13))
    for y in (18, 20, 22, 24):                            # vent
        c.rect(6, y, 17, y, "0")
    c.rect(21, 20, 25, 24, "5")                           # power button
    c.rect(22, 21, 24, 23, "4")
    c.pts("c", (22, 26), (23, 26))
    c.outline("0")
    return quad(c)


def crt() -> list[list[str]]:
    """CRT monitor: beige bezel, ink glass with a glare and a green prompt, on a plinth."""
    c = Canvas(32, 32)
    c.rect(1, 1, 30, 25, "6")
    c.rect(1, 1, 30, 1, "4")
    c.rect(1, 1, 1, 25, "4")
    c.rect(29, 2, 30, 25, "5")
    c.rect(2, 24, 30, 25, "5")
    c.rect(4, 4, 27, 21, "0")                             # glass, corners rounded
    c.pts("6", (4, 4), (27, 4), (4, 21), (27, 21))
    c.rect(6, 6, 10, 6, "4")                              # glare
    c.rect(6, 7, 6, 9, "4")
    c.pts("c", (8, 10), (9, 11), (10, 12), (9, 13), (8, 14))   # prompt ">_"
    c.rect(12, 14, 15, 14, "c")
    c.rect(24, 22, 26, 23, "5")                           # power light
    c.pts("c", (25, 22))
    c.rect(7, 26, 24, 30, "6")                            # plinth
    c.rect(7, 26, 24, 26, "5")
    c.rect(7, 30, 24, 30, "5")
    c.outline("0")
    return quad(c)


def floppy_stack() -> list[str]:
    """Three 3.5 inch disks, each with a mist shutter and a paper label."""
    c = Canvas(16, 16)
    for y, off in ((10, 0), (5, 1), (0, 0)):
        c.rect(2 + off, y, 12 + off, y + 4, "d")
        c.rect(5 + off, y, 9 + off, y + 1, "3")           # shutter
        c.rect(4 + off, y + 2, 10 + off, y + 4, "4")      # label
    c.outline("0")
    return c.rows()


def cable_spool() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(8, 8, 6.2, 5.6, "2")
    c.ellipse(8, 8, 5.0, 4.4, "3")
    c.ellipse(8, 8, 3.8, 3.2, "2")
    c.ellipse(8, 8, 2.5, 2.0, "3")
    c.ellipse(8, 8, 1.2, 1.0, "0")
    c.pts("6", (13, 12), (14, 12), (14, 13))
    c.outline("0")
    return c.rows()


def keyboard() -> list[str]:
    c = Canvas(16, 16)
    c.rect(1, 3, 14, 12, "6")
    c.rect(1, 3, 14, 3, "4")
    c.rect(1, 12, 14, 12, "5")
    for y in (5, 7, 9):
        for x in range(3, 13, 2):
            c.rect(x, y, x, y, "4")
    c.rect(4, 11, 11, 11, "4")                            # space bar
    c.pts("c", (13, 4))
    c.outline("0")
    return c.rows()


def modem() -> list[str]:
    c = Canvas(16, 16)
    c.rect(1, 4, 14, 12, "6")
    c.rect(1, 4, 14, 4, "4")
    c.rect(1, 12, 14, 12, "5")
    c.rect(3, 6, 12, 8, "0")
    for x in (4, 6, 8, 10):
        c.rect(x, 7, x, 7, "c")
    c.pts("4", (5, 7), (11, 7))
    c.rect(3, 10, 6, 10, "5")
    c.outline("0")
    return c.rows()


PROPS_D = tower_case() + crt() + [floppy_stack(), cable_spool(), keyboard(), modem()]


def ribbon(sides: str) -> list[str]:
    """Flat ribbon cable on the floor, steel with a red stripe. `sides` lists the
    edges it runs to: any of N E S W."""
    c = Canvas(16, 16)
    if "W" in sides or "E" in sides:
        x0 = 0 if "W" in sides else 6
        x1 = 15 if "E" in sides else 9
        c.rect(x0, 6, x1, 9, "2")
        c.rect(x0, 7, x1, 7, "8")
    if "N" in sides or "S" in sides:
        y0 = 0 if "N" in sides else 6
        y1 = 15 if "S" in sides else 9
        c.rect(6, y0, 9, y1, "2")
        c.rect(7, y0, 7, y1, "8")
    c.outline("0")
    return c.rows()


def loose_floppy() -> list[str]:
    c = Canvas(16, 16)
    c.rect(3, 4, 12, 12, "d")
    c.rect(5, 4, 10, 6, "3")
    c.rect(5, 9, 10, 12, "4")
    c.pts("e", (3, 4), (4, 4))
    c.outline("0")
    return c.rows()


def printout() -> list[str]:
    c = Canvas(16, 16)
    c.rect(2, 2, 13, 13, "4")
    for y in (3, 6, 9, 12):
        c.pts("0", (3, y), (12, y))                       # tractor holes
    c.rect(5, 4, 10, 4, "2")
    c.rect(5, 6, 9, 6, "2")
    c.rect(5, 8, 10, 8, "2")
    c.rect(5, 10, 8, 10, "2")
    c.outline("0")
    return c.rows()


def cable_tangle() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(7, 8, 5.5, 4.0, "3")
    c.ellipse(7, 8, 3.8, 2.4, ".")
    c.ellipse(9.5, 7, 4.2, 3.4, "2")
    c.ellipse(9.5, 7, 2.6, 1.8, ".")
    c.line(12, 10, 15, 13, "3")
    c.outline("0")
    return c.rows()


def coffee_ring() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(8, 8, 5.2, 4.8, "1")
    c.ellipse(8, 8, 3.8, 3.4, ".")
    c.pts("1", (13, 11), (14, 12))
    return c.rows()


def sticky_note() -> list[str]:
    c = Canvas(16, 16)
    c.rect(3, 3, 12, 12, "a")
    c.rect(3, 12, 12, 12, "9")
    c.rect(5, 5, 10, 5, "0")
    c.rect(5, 7, 9, 7, "0")
    c.rect(5, 9, 8, 9, "0")
    c.outline("0")
    return c.rows()


DECOR_D = [ribbon("WE"), ribbon("NS"), ribbon("NE"), ribbon("NW"), ribbon("SE"), ribbon("SW"),
           loose_floppy(), printout(), cable_tangle(), coffee_ring(), sticky_note()]


def stairs(up: bool) -> list[str]:
    """The stairs of a house (`U` leads up, `V` down), for the sets that have a second floor (D, G, K): a flight of six treads between two
    rails in an ink well, in the set's rim and wall colours, with a gold arrow. Up is lit all the way; down fades into the dark at the far
    end (the top of the tile)."""
    c = Canvas(16, 16)
    c.rect(0, 0, 15, 15, "0")
    c.rect(1, 1, 2, 14, "W")
    c.rect(13, 1, 14, 14, "W")
    c.rect(2, 1, 2, 14, "R")
    c.rect(13, 1, 13, 14, "R")
    shade = {0: ("1", "0"), 1: ("1", "1"), 2: ("W", "1")}
    for k in range(6):
        y = 2 + 2 * k
        top, riser = ("R", "W") if up or k > 2 else shade[k]
        c.rect(3, y, 12, y, top)
        c.rect(3, y + 1, 12, y + 1, riser)
    arrow = ["...aa...", "..aaaa..", ".aaaaaa.", "...aa...", "...aa...", "...aa..."]
    if not up:
        arrow = arrow[::-1]
    x0, y0 = 4, 3 if up else 8
    for dy, row in enumerate(arrow):                    # an ink halo first, so the arrow reads over the treads
        for dx, ch in enumerate(row):
            if ch == "a":
                for hy in (-1, 0, 1):
                    for hx in (-1, 0, 1):
                        c.px(x0 + dx + hx, y0 + dy + hy, "0")
    for dy, row in enumerate(arrow):
        for dx, ch in enumerate(row):
            if ch == "a":
                c.px(x0 + dx, y0 + dy, "a")
    return c.rows()


STAIRS = [stairs(True), stairs(False)]                  # slots 64-65 of the D, G and K sets


def tileset(props: list[list[str]], decor: list[list[str]], skin: str, boss_link: list[list[str]] | None = None,
            with_stairs: bool = False) -> list[list[str]]:
    """The 112 slots of an interior set: 0-63 as ever, the stairs in 64 and 65 for a set whose houses have a second floor (`with_stairs`),
    and the skin of its interior (A5, `interiors.py`) in 80-95 (the wall) and 96-99 (the floors); the rest is blank."""
    assert len(props) == 12 and len(decor) == 11, (len(props), len(decor))
    wall, floor = interiors.skin(skin)
    out = shared(boss_link) + props + decor
    out += (STAIRS + [BLANK] * 14) if with_stairs else [BLANK] * 16
    return out + wall + floor + [BLANK] * 12


ASSETS = [
    Asset("ov_hub", {"tiles": tileset(PROPS_HUB, DECOR_HUB, "hub")}),
    Asset("ov_stationara", {"tiles": tileset(PROPS_D, DECOR_D, "D", BOSS_LINK, True)}),
]
