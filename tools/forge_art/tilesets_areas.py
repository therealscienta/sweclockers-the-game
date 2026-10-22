"""The four remaining overworld tilesets (docs/ART-BIBLE.md sections 2 and 5): Marknad, Grafikkort, Kylning och
överklockning and Övriga ämnen. Slots 0-40 are the shared tiles from `tilesets.py` (with the boss link in 37-40 for G,
K and O), 41-52 are the area props and 53-63 the decor, in the same layout as the hub and Stationära sets:

  41-44 block A, 2x2 read TL TR BL BR       45-48 block B, 2x2        49-52 four single props (solid)
  53-63 decor: walkable overlays on a transparent background

Props and decor are drawn with literal palette digits, because each set bakes for one area only. Budget: five colours
per 16x16 cell, ink counted. Light fills carry every prop over the dark floors.
"""
from forge_art.pix import Asset, Canvas, grid
from forge_art.tilesets import BOSS_LINK, quad, tileset


def box(c: Canvas, x0, y0, x1, y1, body, edge, lit=None, shade="0") -> None:
    """A solid block: edge colour all round, a lit top row and a shade bottom row when asked for."""
    c.rect(x0, y0, x1, y1, edge)
    c.rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, body)
    if lit:
        c.rect(x0 + 1, y0 + 1, x1 - 1, y0 + 1, lit)
    if shade:
        c.rect(x0 + 1, y1 - 1, x1 - 1, y1 - 1, shade)


# ============================================================================ Marknad (M)
# Floor brown, wall dusk with a sand rim, accent orange. A bazaar: stalls, crates, scales, price-tag flags.

def stall() -> list[list[str]]:
    """A market stall seen from the front: an orange and paper striped awning with a scalloped edge, two posts and a
    sand counter with a boxed card, a parcel and a price tag on it."""
    c = Canvas(32, 32)
    for x in range(1, 31):                                 # the awning
        col = "9" if ((x - 1) // 4) % 2 == 0 else "4"
        c.rect(x, 1, x, 8, col)
        if (x - 1) % 4 in (1, 2):                          # a scallop under each stripe
            c.px(x, 9, col)
    c.rect(1, 1, 30, 1, "4")
    c.rect(1, 8, 30, 8, "5")                               # the awning's shade line, broken by the scallops
    for x in range(1, 31):
        if (x - 1) % 4 in (1, 2):
            c.px(x, 8, "9" if ((x - 1) // 4) % 2 == 0 else "4")
    c.rect(2, 10, 3, 30, "6")                              # posts
    c.rect(3, 10, 3, 30, "5")
    c.rect(28, 10, 29, 30, "6")
    c.rect(29, 10, 29, 30, "5")
    c.rect(1, 19, 30, 30, "6")                             # the counter
    c.rect(1, 19, 30, 19, "4")
    c.rect(1, 26, 30, 30, "5")
    c.rect(1, 26, 30, 26, "0")
    c.rect(8, 23, 11, 23, "5")
    c.rect(20, 23, 23, 23, "5")
    c.rect(6, 12, 13, 18, "4")                             # a boxed card: paper with an orange band
    c.rect(6, 14, 13, 15, "9")
    c.rect(8, 16, 11, 16, "0")
    c.rect(15, 14, 21, 18, "6")                            # a parcel with brown tape
    c.rect(17, 14, 17, 18, "5")
    c.rect(15, 14, 21, 14, "4")
    c.rect(24, 12, 24, 18, "4")                            # a price tag on a stick
    c.rect(23, 11, 26, 13, "9")
    c.px(24, 12, "0")
    c.outline("0")
    return quad(c)


def crate_stack() -> list[list[str]]:
    """Three wooden crates, two below and one on top, with a paper label and an orange stencil."""
    c = Canvas(32, 32)

    def crate(x0, y0, x1, y1, mark):
        c.rect(x0, y0, x1, y1, "5")
        c.rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, "6")
        c.rect(x0 + 1, y0 + 1, x1 - 1, y0 + 1, "4")        # the lit top edge
        c.line(x0 + 1, y0 + 2, x1 - 1, y1 - 1, "5")        # the diagonal brace
        c.rect(x0 + 1, (y0 + y1) // 2, x1 - 1, (y0 + y1) // 2, "5")
        if mark == "label":
            c.rect(x0 + 3, y0 + 3, x0 + 7, y0 + 6, "4")
            c.rect(x0 + 4, y0 + 4, x0 + 6, y0 + 4, "0")
        elif mark == "stencil":
            c.rect(x1 - 6, y0 + 3, x1 - 3, y0 + 6, "9")
            c.px(x1 - 5, y0 + 4, "0")

    crate(1, 16, 15, 30, "label")
    crate(16, 16, 30, 30, "stencil")
    crate(6, 2, 25, 15, "")
    c.rect(11, 5, 20, 12, "6")                             # the top crate is open: a card box shows
    c.rect(12, 6, 19, 11, "4")
    c.rect(12, 8, 19, 9, "9")
    c.outline("0")
    return quad(c)


def scale() -> list[str]:
    """A brass balance scale: a foot, a post, a beam and two pans, one holding a gold coin."""
    c = Canvas(16, 16)
    c.rect(5, 13, 10, 14, "a")                             # the foot
    c.rect(5, 13, 10, 13, "4")
    c.rect(7, 4, 8, 12, "a")                               # the post
    c.rect(2, 4, 13, 4, "a")                               # the beam
    c.px(7, 3, "a")
    c.px(8, 3, "a")
    c.line(2, 5, 1, 9, "3")                                # strings
    c.line(2, 5, 4, 9, "3")
    c.line(13, 5, 11, 9, "3")
    c.line(13, 5, 14, 9, "3")
    c.rect(0, 10, 5, 10, "a")                              # the pans
    c.rect(10, 10, 15, 10, "a")
    c.rect(2, 8, 3, 9, "a")                                # a coin in the left pan
    c.px(2, 8, "4")
    c.outline("0")
    return c.rows()


def cash_box() -> list[str]:
    """An open cash box: a mist body, a steel lid propped up, a tray of coins and a fan of notes."""
    c = Canvas(16, 16)
    c.rect(1, 8, 14, 14, "3")
    c.rect(1, 8, 14, 8, "4")
    c.rect(1, 13, 14, 14, "2")
    c.rect(2, 9, 13, 11, "0")                              # the open tray
    c.rect(3, 10, 5, 11, "a")
    c.rect(7, 10, 9, 11, "a")
    c.rect(11, 9, 12, 11, "4")                             # notes
    c.rect(2, 2, 13, 6, "2")                               # the lid
    c.rect(2, 2, 13, 2, "3")
    c.rect(4, 4, 11, 4, "3")
    c.pts("a", (7, 13), (8, 13))                           # the lock
    c.outline("0")
    return c.rows()


def tag_flag() -> list[str]:
    """A price-tag flag on a pole: an orange pennant and a paper tag that hangs under it, on a sand foot."""
    c = Canvas(16, 16)
    c.rect(3, 13, 10, 14, "6")
    c.rect(3, 13, 10, 13, "4")
    c.rect(6, 1, 6, 12, "3")
    c.poly([(7, 2), (14, 4.5), (7, 7)], "9")
    c.rect(7, 8, 10, 11, "4")                              # the tag
    c.px(8, 9, "0")
    c.rect(9, 10, 10, 10, "0")
    c.line(6, 8, 7, 8, "0")
    c.outline("0")
    return c.rows()


def parcels() -> list[str]:
    """Three taped parcels stacked two and one, with a bit of twine."""
    c = Canvas(16, 16)
    c.rect(1, 8, 8, 14, "6")
    c.rect(1, 8, 8, 8, "4")
    c.rect(4, 8, 4, 14, "5")
    c.rect(9, 9, 14, 14, "5")
    c.rect(9, 9, 14, 9, "6")
    c.rect(11, 9, 11, 14, "6")
    c.rect(3, 2, 10, 7, "4")
    c.rect(3, 2, 10, 2, "6")
    c.rect(6, 2, 6, 7, "9")
    c.rect(3, 4, 10, 4, "9")
    c.outline("0")
    return c.rows()


PROPS_M = stall() + crate_stack() + [scale(), cash_box(), tag_flag(), parcels()]


def bunting(part: str) -> list[str]:
    """A string of pennants across the tile (`mid`) or ending in a post on the left (`l`) or right (`r`)."""
    c = Canvas(16, 16)
    x0 = 3 if part == "l" else 0
    x1 = 12 if part == "r" else 15
    for x in range(x0, x1 + 1):                            # the string sags to a low point in the middle
        c.px(x, 3 + (1 if 5 <= x <= 10 else 0), "0")
    for i, x in enumerate(range(x0 + 1, x1, 4)):
        col = ("9", "4", "a")[i % 3]
        y = 4 + (1 if 5 <= x <= 10 else 0)
        c.poly([(x, y), (x + 3.5, y), (x + 1.75, y + 4.5)], col)
    if part == "l":
        c.rect(1, 2, 2, 12, "6")
        c.rect(1, 2, 1, 12, "4")
    if part == "r":
        c.rect(13, 2, 14, 12, "6")
        c.rect(13, 2, 13, 12, "4")
    return c.rows()


def price_tag() -> list[str]:
    """A price tag dropped on the floor: an orange tag with a pointed end, a hole and a loop of string."""
    c = Canvas(16, 16)
    c.poly([(2, 6), (9, 6), (12.5, 9), (9, 12), (2, 12)], "9")
    c.px(9, 9, "0")
    c.line(10, 8, 13, 4, "4")
    c.line(13, 4, 14, 6, "4")
    c.rect(3, 7, 7, 7, "a")
    c.outline("0")
    return c.rows()


def coin() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(8, 9, 3.6, 3.2, "a")
    c.pts("4", (6, 8), (7, 7))
    c.rect(8, 10, 9, 11, "9")
    c.outline("0")
    return c.rows()


def receipt() -> list[str]:
    c = Canvas(16, 16)
    c.rect(5, 2, 10, 13, "4")
    for y in (4, 6, 8, 10):
        c.rect(6, y, 9 if y != 10 else 8, y, "2")
    c.pts("0", (5, 13), (7, 13), (9, 13))
    c.rect(6, 12, 9, 12, "9")
    c.outline("0")
    return c.rows()


def tape() -> list[str]:
    """A roll of packing tape with a loose tail."""
    c = Canvas(16, 16)
    c.poly([(9, 11), (14, 12), (14, 14), (8, 14)], "6")
    c.ellipse(7, 8, 5.4, 4.8, "6")
    c.ellipse(7, 8, 3.0, 2.5, ".")
    c.pts("4", (3, 5), (4, 4), (5, 4))
    c.pts("5", (10, 11), (9, 12), (11, 10))
    c.outline("0")
    return c.rows()


def sold_sticker() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(8, 8, 5, 5, "4")
    c.ellipse(8, 8, 3.9, 3.9, "8")
    c.line(5, 8, 7, 10, "4")
    c.line(7, 10, 11, 5, "4")
    c.outline("0")
    return c.rows()


def flyer() -> list[str]:
    c = Canvas(16, 16)
    c.poly([(3, 3), (11, 2), (13, 12), (5, 13)], "4")
    c.poly([(3.5, 3), (11, 2.2), (11.3, 5), (3.8, 5.8)], "9")
    for y in (7, 9, 11):
        c.line(5, y, 11, y - 1, "0")
    c.outline("0")
    return c.rows()


def bubble_wrap() -> list[str]:
    c = Canvas(16, 16)
    c.rect(2, 3, 13, 12, "3")
    for y in (4, 7, 10):
        for x in (3, 6, 9, 12 - 1):
            c.rect(x, y, x + 1, y + 1, "4")
            c.px(x + 1, y + 1, "2")
    c.outline("0")
    return c.rows()


def cardboard() -> list[str]:
    c = Canvas(16, 16)
    c.poly([(2, 5), (9, 3), (13, 6), (11, 11), (4, 12)], "6")
    c.line(3, 6, 9, 4, "4")
    c.line(5, 9, 10, 8, "5")
    c.line(4, 11, 10, 10, "5")
    c.outline("0")
    return c.rows()


DECOR_M = [bunting("mid"), bunting("l"), bunting("r"), price_tag(), coin(), receipt(), tape(), sold_sticker(),
           flyer(), bubble_wrap(), cardboard()]

# ============================================================================ Grafikkort (G)
# Floor ink with dusk specks, wall steel with a mist rim, accent orange. Hot silicon: cards, fans, heatsinks, vents.
import math


def fan_blades(c: Canvas, cx: float, cy: float, r: float, n=5, twist=0.0, ring="3", back="0", blade="3", hub="9") -> None:
    """A fan seen from the front: a mist rim round an ink disc, `n` wedge blades and an orange hub."""
    c.ellipse(cx, cy, r, r, ring)
    c.ellipse(cx, cy, r - 1, r - 1, back)
    for i in range(n):
        a = twist + i * 2 * math.pi / n
        tip = r - 1.6
        c.poly([(cx, cy), (cx + tip * math.cos(a - 0.5), cy + tip * math.sin(a - 0.5)),
                (cx + tip * math.cos(a + 0.35), cy + tip * math.sin(a + 0.35))], blade)
    c.ellipse(cx, cy, 1.8, 1.8, hub)


def gpu_card() -> list[list[str]]:
    """A graphics card from the front: a steel shroud with two big fans, an orange stripe and gold contacts."""
    c = Canvas(32, 32)
    c.rect(0, 2, 31, 25, "2")
    c.rect(0, 2, 31, 3, "3")                              # the lit top edge
    c.rect(0, 22, 31, 25, "0")
    c.rect(0, 22, 31, 22, "9")                            # the accent stripe
    fan_blades(c, 8.5, 12.5, 7.4, twist=0.3)
    fan_blades(c, 23.5, 12.5, 7.4, twist=1.1)
    c.rect(2, 26, 29, 30, "0")                            # the PCB edge with its contacts
    for x in range(3, 29, 2):
        c.rect(x, 27, x, 30, "a")
    c.rect(14, 26, 17, 30, "0")                           # the key notch
    c.outline("0")
    return quad(c)


def heatsink() -> list[list[str]]:
    """A tower heatsink: a mist fin stack with orange heat glowing between the fins and two gold heat pipes."""
    c = Canvas(32, 32)
    c.rect(0, 22, 31, 31, "2")                            # the base plate
    c.rect(0, 22, 31, 22, "3")
    c.rect(0, 30, 31, 31, "0")
    for x in range(1, 31, 3):                             # the fins
        c.rect(x, 1, x + 1, 21, "3")
        c.rect(x + 2, 1, x + 2, 21, "9" if x % 2 else "0")
        c.rect(x, 1, x + 1, 2, "2")
    c.rect(0, 12, 31, 13, "a")                            # the heat pipes through the stack
    c.rect(0, 17, 31, 18, "a")
    c.rect(0, 12, 31, 12, "9")
    c.rect(0, 17, 31, 17, "9")
    c.rect(4, 25, 27, 28, "0")                            # the mounting slot
    c.rect(5, 26, 26, 26, "9")
    c.outline("0")
    return quad(c)


def case_fan() -> list[str]:
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 14, "2")
    c.rect(1, 1, 14, 1, "3")
    c.pts("0", (2, 2), (13, 2), (2, 13), (13, 13))        # screws
    fan_blades(c, 8, 8, 5.6, n=7, twist=0.4)
    c.outline("0")
    return c.rows()


def pcie_slot() -> list[str]:
    """A PCIe slot with a card edge half in it: ink slot, gold contacts and the orange glow of the board."""
    c = Canvas(16, 16)
    c.rect(0, 5, 15, 12, "2")
    c.rect(0, 5, 15, 5, "3")
    c.rect(1, 7, 14, 10, "0")
    for x in range(2, 14, 2):
        c.rect(x, 8, x, 10, "a")
    c.rect(1, 11, 14, 11, "9")
    c.rect(6, 3, 8, 4, "3")                               # the retention latch
    c.outline("0")
    return c.rows()


def power_plug() -> list[str]:
    """A PCIe power connector: a mist block with eight gold pins and a loop of cable."""
    c = Canvas(16, 16)
    c.rect(2, 3, 13, 10, "3")
    c.rect(2, 3, 13, 3, "4")
    for x in (4, 6, 8, 10, 12):
        c.rect(x, 5, x, 5, "0")
    for x in (4, 6, 8, 10):
        c.rect(x, 7, x, 8, "a")
    c.rect(3, 11, 12, 11, "2")
    c.ellipse(8, 12.5, 6.2, 2.6, "2")
    c.ellipse(8, 12.5, 4.4, 1.2, ".")
    c.outline("0")
    return c.rows()


def hot_vent() -> list[str]:
    """A wall of vertical vent slats, orange behind them, in a mist frame."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 14, "3")
    c.rect(2, 2, 13, 13, "0")
    for x in range(3, 13, 2):
        c.rect(x, 3, x, 12, "9")
    c.rect(2, 7, 13, 7, "2")
    c.rect(1, 14, 14, 14, "2")
    c.outline("0")
    return c.rows()


PROPS_G = gpu_card() + heatsink() + [case_fan(), pcie_slot(), power_plug(), hot_vent()]


def trace(sides: str) -> list[str]:
    """A copper trace on the floor, steel with a gold pad. `sides` lists the edges it runs to."""
    c = Canvas(16, 16)
    if "W" in sides or "E" in sides:
        c.rect(0 if "W" in sides else 6, 7, 15 if "E" in sides else 9, 8, "2")
    if "N" in sides or "S" in sides:
        c.rect(7, 0 if "N" in sides else 6, 8, 15 if "S" in sides else 9, "2")
    if len(sides) == 2 and sides not in ("WE", "NS"):     # a corner: fill the join
        c.rect(6, 6, 9, 9, "2")
    c.pts("a", (7, 7), (8, 8))
    c.outline("0")
    return c.rows()


def shimmer() -> list[str]:
    c = Canvas(16, 16)
    for y, off in ((3, 0), (7, 2), (11, 1)):
        for x in range(1, 15):
            c.px(x, y + (1 if (x + off) % 6 < 3 else 0), "9")
    return c.rows()


def scorch() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(7.5, 8, 5.6, 4.2, "7")
    c.ellipse(9, 6.5, 3.2, 3.0, "7")
    c.ellipse(7, 9, 3.2, 2.2, "0")
    c.pts("9", (4, 6), (10, 10), (12, 5), (6, 11))
    return c.rows()


def solder() -> list[str]:
    c = Canvas(16, 16)
    for x, y, r in ((5, 6, 2.0), (10, 5, 1.6), (9, 10, 2.2), (4, 11, 1.4)):
        c.ellipse(x, y, r, r, "3")
        c.px(int(x - 1), int(y - 1), "4")
    c.outline("0")
    return c.rows()


def screw() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(8, 8, 3.8, 3.8, "3")
    c.rect(6, 8, 10, 8, "0")                              # a cross-head screw
    c.rect(8, 6, 8, 10, "0")
    c.pts("4", (6, 5), (5, 6))
    c.outline("0")
    return c.rows()


def spark() -> list[str]:
    c = Canvas(16, 16)
    c.rect(7, 3, 8, 12, "a")
    c.rect(3, 7, 12, 8, "a")
    c.line(4, 4, 11, 11, "a")
    c.line(11, 4, 4, 11, "a")
    c.rect(6, 6, 9, 9, "4")
    return c.rows()


def paste() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(8, 8, 5.4, 4.0, "3")
    c.ellipse(9, 7, 3.4, 2.4, "4")
    c.line(4, 10, 11, 10, "2")
    c.outline("0")
    return c.rows()


def led_strip() -> list[str]:
    c = Canvas(16, 16)
    c.rect(1, 6, 14, 10, "2")
    for x, col in ((3, "8"), (7, "a"), (11, "e")):
        c.rect(x, 7, x + 1, 9, col)
    c.outline("0")
    return c.rows()


DECOR_G = [trace("WE"), trace("NS"), trace("NE"), trace("SW"), shimmer(), scorch(), solder(), screw(), spark(),
           paste(), led_strip()]

# ============================================================================ Kylning och överklockning (K)
# Floor ink with dusk specks, wall steel with a mist rim, accent navy and sky. Cold coolant: radiators, tubes, pumps,
# and the orange and ink of voltage warnings.

def radiator() -> list[list[str]]:
    """A radiator: steel end tanks with sky coolant tubes running through a mist fin block."""
    c = Canvas(32, 32)
    c.rect(0, 0, 31, 31, "2")
    c.rect(0, 0, 31, 1, "3")
    c.rect(0, 30, 31, 31, "0")
    c.rect(0, 0, 4, 31, "d")                              # the end tanks, navy with a sky highlight
    c.rect(27, 0, 31, 31, "d")
    c.rect(0, 0, 1, 31, "e")
    c.rect(27, 0, 28, 31, "e")
    for y in range(3, 29, 2):                             # fins: mist and ink lines
        c.rect(6, y, 25, y, "3")
        c.rect(6, y + 1, 25, y + 1, "0")
    for y in (6, 14, 22):                                 # tubes cross the fins
        c.rect(0, y, 31, y + 2, "e")
        c.rect(0, y + 2, 31, y + 2, "d")
        c.rect(0, y, 31, y, "3")
    c.outline("0")
    return quad(c)


def reservoir() -> list[list[str]]:
    """A coolant reservoir: a glass cylinder of sky coolant with bubbles, gold end caps and a level mark."""
    c = Canvas(32, 32)
    c.rect(8, 0, 23, 31, "3")                             # the glass, lit on its left
    c.rect(10, 4, 21, 27, "e")                            # coolant
    c.rect(18, 4, 21, 27, "d")
    c.rect(10, 4, 21, 5, "3")                             # the level
    c.rect(8, 0, 23, 3, "a")                              # caps
    c.rect(8, 28, 23, 31, "a")
    c.rect(8, 3, 23, 3, "0")
    c.rect(8, 28, 23, 28, "0")
    for x, y in ((12, 22), (15, 17), (13, 11), (16, 24), (14, 8)):
        c.rect(x, y, x + 1, y + 1, "3")
    c.rect(11, 8, 11, 24, "3")                            # a glass glint
    c.rect(2, 14, 7, 17, "d")                             # an outlet and a tube stub
    c.rect(24, 14, 29, 17, "d")
    c.rect(2, 14, 7, 14, "e")
    c.rect(24, 14, 29, 14, "e")
    c.outline("0")
    return quad(c)


def rad_fan() -> list[str]:
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 14, "d")
    c.rect(1, 1, 14, 1, "e")
    c.pts("0", (2, 2), (13, 2), (2, 13), (13, 13))
    fan_blades(c, 8, 8, 5.6, n=7, twist=0.2, ring="e", hub="e")
    c.outline("0")
    return c.rows()


def pump() -> list[str]:
    """A water pump: a navy cylinder with a mist cap, a sky LED and two tube stubs."""
    c = Canvas(16, 16)
    c.rect(3, 5, 12, 13, "d")
    c.rect(3, 5, 4, 13, "e")
    c.rect(2, 3, 13, 5, "3")
    c.rect(6, 8, 9, 9, "e")
    c.rect(7, 8, 8, 8, "3")
    c.rect(0, 9, 2, 11, "2")
    c.rect(13, 9, 15, 11, "2")
    c.rect(3, 13, 12, 14, "0")
    c.outline("0")
    return c.rows()


def volt_sign() -> list[str]:
    """A voltage warning sign on a steel post: a gold triangle with an ink bolt."""
    c = Canvas(16, 16)
    c.rect(7, 9, 8, 15, "2")
    c.rect(7, 9, 7, 15, "3")
    c.poly([(8, 1), (14.5, 12), (1.5, 12)], "a")
    c.poly([(8, 3.5), (12, 11), (4, 11)], "9")
    c.poly([(8, 4.5), (11, 10.2), (5, 10.2)], "a")
    c.line(9, 5, 7, 8, "0")
    c.line(7, 8, 9, 8, "0")
    c.line(9, 8, 7, 10, "0")
    c.outline("0")
    return c.rows()


def tube_coil() -> list[str]:
    """A coil of sky coolant tubing with a mist clamp."""
    c = Canvas(16, 16)
    c.ellipse(8, 8, 6.6, 5.6, "d")
    c.ellipse(8, 8, 5.4, 4.5, "e")
    c.ellipse(8, 8, 3.8, 3.0, "d")
    c.ellipse(8, 8, 2.6, 1.9, "e")
    c.ellipse(8, 8, 1.2, 0.8, ".")
    c.rect(11, 12, 13, 14, "3")
    c.pts("3", (4, 4), (5, 4), (4, 5))
    c.outline("0")
    return c.rows()


PROPS_K = radiator() + reservoir() + [rad_fan(), pump(), volt_sign(), tube_coil()]


def tube(sides: str) -> list[str]:
    """A coolant tube on the floor: sky with a mist highlight and a navy underside. `sides` lists the edges it runs to."""
    c = Canvas(16, 16)
    if "W" in sides or "E" in sides:
        x0, x1 = (0 if "W" in sides else 6), (15 if "E" in sides else 9)
        c.rect(x0, 6, x1, 9, "e")
        c.rect(x0, 6, x1, 6, "3")
        c.rect(x0, 9, x1, 9, "d")
    if "N" in sides or "S" in sides:
        y0, y1 = (0 if "N" in sides else 6), (15 if "S" in sides else 9)
        c.rect(6, y0, 9, y1, "e")
        c.rect(6, y0, 6, y1, "3")
        c.rect(9, y0, 9, y1, "d")
    if len(sides) == 2 and sides not in ("WE", "NS"):
        c.rect(6, 6, 9, 9, "e")
        c.pts("3", (6, 6), (7, 6))
        c.pts("d", (9, 9), (8, 9))
    c.outline("0")
    return c.rows()


def coolant_puddle() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(7, 8, 5.4, 3.8, "d")
    c.ellipse(10.5, 9, 3.8, 3.0, "d")
    c.ellipse(7, 7.5, 4.0, 2.6, "e")
    c.pts("3", (5, 6), (6, 6), (9, 8))
    return c.rows()


def frost() -> list[str]:
    c = Canvas(16, 16)
    for cx, cy in ((5, 5), (11, 7), (7, 11)):
        c.rect(cx - 1, cy, cx + 1, cy, "4")
        c.rect(cx, cy - 1, cx, cy + 1, "4")
        c.pts("3", (cx - 2, cy - 2), (cx + 2, cy - 2), (cx - 2, cy + 2), (cx + 2, cy + 2))
    c.pts("3", (8, 3), (13, 12), (3, 9), (12, 3))
    return c.rows()


def hazard_strip() -> list[str]:
    """Orange and ink warning tape across the middle of the tile."""
    c = Canvas(16, 16)
    for x in range(16):
        for y in range(6, 11):
            c.px(x, y, "9" if ((x + y) // 3) % 2 == 0 else "0")
    c.rect(0, 5, 15, 5, "0")
    c.rect(0, 11, 15, 11, "0")
    return c.rows()


def zip_tie() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(7, 8, 3.8, 3.4, "3")
    c.ellipse(7, 8, 2.2, 1.8, ".")
    c.rect(9, 9, 14, 10, "3")
    c.pts("2", (11, 10), (13, 10))
    c.outline("0")
    return c.rows()


def drips() -> list[str]:
    c = Canvas(16, 16)
    for x, y in ((4, 4), (10, 7), (6, 11)):
        c.poly([(x, y - 2.2), (x + 2.2, y + 1), (x - 2.2, y + 1)], "e")
        c.ellipse(x, y + 1.2, 2.2, 1.8, "e")
        c.px(x - 1, y, "3")
    return c.rows()


def fitting() -> list[str]:
    c = Canvas(16, 16)
    c.poly([(5, 3), (11, 3), (14, 8), (11, 13), (5, 13), (2, 8)], "a")
    c.ellipse(8, 8, 2.6, 2.6, ".")
    c.rect(5, 3, 11, 3, "4")
    c.outline("0")
    return c.rows()


def probe() -> list[str]:
    c = Canvas(16, 16)
    for t in range(0, 12):
        x = 2 + t
        y = 11 - int(5 * math.sin(t / 11 * math.pi))
        c.px(x, y, "3")
        c.px(x, y + 1, "2")
    c.rect(12, 6, 14, 8, "e")
    c.px(12, 6, "4")
    c.outline("0")
    return c.rows()


DECOR_K = [tube("WE"), tube("NS"), tube("NE"), tube("SW"), coolant_puddle(), frost(), hazard_strip(), zip_tie(),
           drips(), fitting(), probe()]

# ============================================================================ Övriga ämnen (O)
# Floor ink with dusk specks, wall dusk with a violet rim, accent violet. The off-topic lair: crossed doors, bait barrels,
# a bin of random things, speech bubbles and clutter. Light fills are violet, sand, gold, paper and red.

def crossed_doors() -> list[list[str]]:
    """Two doors that lead the same place, crossed out with a gold and ink warning X."""
    c = Canvas(32, 32)
    c.rect(1, 1, 14, 31, "3")                             # left frame and door
    c.rect(3, 3, 12, 31, "f")
    c.rect(3, 3, 12, 3, "0")
    c.rect(5, 6, 10, 14, "0")                             # a window
    c.rect(6, 7, 9, 9, "f")
    c.pts("a", (11, 19), (11, 20))                        # a knob
    c.rect(17, 1, 30, 31, "3")                            # right frame and door
    c.rect(19, 3, 28, 31, "6")
    c.rect(19, 3, 28, 3, "0")
    c.rect(21, 6, 26, 14, "0")
    c.pts("a", (20, 19), (20, 20))
    for t in range(0, 3):                                 # the X: two bands of tape with ink edges
        c.line(2, 5 + t, 29, 27 + t, "a")
        c.line(2, 27 + t, 29, 5 + t, "a")
    for x in range(3, 29, 4):                             # ink stripes across the tape
        y1 = 5 + round((x - 2) * 22 / 27)
        y2 = 27 - round((x - 2) * 22 / 27)
        c.line(x, y1 - 1, x + 1, y1 + 3, "0")
        c.line(x, y2 - 1, x + 1, y2 + 3, "0")
    c.outline("0")
    return quad(c)


def junk_bin() -> list[list[str]]:
    """A bin overflowing with random things: a rubber duck, a boot, a floppy disk and a banana peel."""
    c = Canvas(32, 32)
    c.rect(3, 14, 28, 31, "2")                            # the bin
    c.rect(2, 13, 29, 15, "3")
    c.rect(3, 15, 28, 15, "0")
    for x in (7, 13, 19, 25):
        c.rect(x, 17, x, 30, "0")
    c.ellipse(9, 9, 5, 4.4, "a")                          # the duck
    c.ellipse(12.5, 5.5, 3.2, 3, "a")
    c.rect(15, 5, 17, 6, "a")
    c.pts("0", (13, 4), (16, 6))
    c.rect(18, 3, 27, 12, "5")                            # the boot, its sole a sock-white heel cut
    c.rect(23, 1, 25, 3, "5")
    c.pts("3", (24, 5), (25, 7), (24, 9))                 # laces
    c.rect(18, 3, 22, 4, "d")                             # a floppy poking out behind
    c.rect(19, 3, 21, 3, "3")
    c.outline("0")
    return quad(c)


def bait_barrel() -> list[str]:
    """A bait barrel: a brown barrel with sand hoops and a red lure on a gold hook hanging off the rim."""
    c = Canvas(16, 16)
    c.rect(3, 4, 12, 14, "5")
    c.rect(4, 4, 11, 4, "6")
    c.rect(3, 6, 12, 6, "6")
    c.rect(3, 11, 12, 11, "6")
    c.rect(5, 5, 5, 13, "6")
    c.line(12, 4, 14, 2, "a")
    c.line(14, 2, 14, 6, "a")
    c.ellipse(14, 8, 1.6, 2.0, "8")
    c.px(14, 7, "a")
    c.outline("0")
    return c.rows()


def signpost() -> list[str]:
    """A signpost whose arrows point every way: a sand post, a paper arrow right, a violet arrow left."""
    c = Canvas(16, 16)
    c.rect(7, 2, 8, 15, "6")
    c.rect(7, 2, 7, 15, "4")
    c.poly([(2, 3), (12, 3), (15, 5.5), (12, 8), (2, 8)], "4")
    c.poly([(14, 8.5), (4, 8.5), (1, 11), (4, 13.5), (14, 13.5)], "f")
    c.line(3, 5, 10, 5, "0")
    c.line(5, 11, 12, 11, "0")
    c.outline("0")
    return c.rows()


def throne() -> list[str]:
    """A gaming chair: a violet back with a red stripe, mist wheels and a steel stem."""
    c = Canvas(16, 16)
    c.rect(4, 1, 11, 9, "f")
    c.rect(4, 1, 11, 2, "3")
    c.rect(7, 2, 8, 9, "8")
    c.rect(2, 7, 13, 10, "f")
    c.rect(2, 7, 13, 7, "3")
    c.rect(7, 11, 8, 12, "2")
    c.rect(3, 13, 12, 13, "2")
    c.pts("3", (3, 14), (7, 14), (12, 14))
    c.outline("0")
    return c.rows()


def rope() -> list[str]:
    """A coil of rope: the derail link made solid."""
    c = Canvas(16, 16)
    c.ellipse(8, 9, 6.4, 4.6, "6")
    c.ellipse(8, 9, 4.6, 3.0, "5")
    c.ellipse(8, 9, 3.0, 1.6, "6")
    c.ellipse(8, 9, 1.4, 0.7, ".")
    for x in (3, 6, 10, 13):
        c.px(x, 9 - (1 if x in (6, 10) else 0), "0")
    c.line(12, 5, 14, 2, "6")
    c.px(14, 1, "a")
    c.outline("0")
    return c.rows()


PROPS_O = crossed_doors() + junk_bin() + [bait_barrel(), signpost(), throne(), rope()]


def bubble(kind: str) -> list[str]:
    """A paper speech bubble: `dots` is a typing "...", `q` a violet question mark."""
    c = Canvas(16, 16)
    c.rect(2, 3, 13, 9, "4")
    c.pts(".", (2, 3), (13, 3), (2, 9), (13, 9))
    c.poly([(4, 9.5), (8, 9.5), (4, 13)], "4")
    if kind == "dots":
        c.rect(4, 6, 5, 7, "0")
        c.rect(7, 6, 8, 7, "0")
        c.rect(10, 6, 11, 7, "0")
    else:
        c.rect(7, 4, 9, 4, "f")
        c.pts("f", (9, 5), (9, 6), (8, 7), (7, 7), (7, 8))
        c.px(8, 8, "f")
    c.outline("0")
    return c.rows()


def big_q() -> list[str]:
    """A big violet question mark with a paper gleam."""
    c = Canvas(16, 16)
    c.stamp(Q_GRID, 4, 3)
    c.pts("4", (5, 3), (6, 3), (5, 4))
    c.outline("0")
    return c.rows()


Q_GRID = [r.replace("#", "f") for r in grid("""
.######.
##....##
##....##
.....##.
...###..
...##...
........
...##...
...##...
""")]


def banana() -> list[str]:
    c = Canvas(16, 16)
    c.poly([(2, 7), (6, 11), (12, 10), (14, 6), (12, 8), (7, 8.5), (3, 4)], "a")
    c.line(3, 5, 5, 8, "4")
    c.px(14, 5, "5")
    c.outline("0")
    return c.rows()


def sock() -> list[str]:
    c = Canvas(16, 16)
    c.rect(3, 2, 7, 9, "4")
    c.rect(3, 4, 7, 4, "8")
    c.rect(3, 6, 7, 6, "8")
    c.rect(3, 9, 12, 12, "4")
    c.rect(9, 10, 12, 12, "8")
    c.outline("0")
    return c.rows()


def confetti() -> list[str]:
    c = Canvas(16, 16)
    for (x, y), col in zip(((3, 3), (8, 2), (12, 5), (5, 8), (10, 10), (2, 12), (7, 13), (13, 13)), "afeacfaf"):
        c.rect(x, y, x + 1, y, col)
        c.px(x + (1 if x % 2 else 0), y + 1, col)
    return c.rows()


def crack() -> list[str]:
    c = Canvas(16, 16)
    c.line(1, 6, 5, 9, "f")
    c.line(5, 9, 8, 7, "f")
    c.line(8, 7, 11, 11, "f")
    c.line(11, 11, 14, 10, "f")
    c.line(8, 7, 9, 3, "f")
    c.pts("3", (5, 9), (8, 7))
    return c.rows()


def cobweb(corner: str) -> list[str]:
    """A cobweb across the north-west or south-east corner of the tile: three threads from the corner and three arcs."""
    c = Canvas(16, 16)
    flip = corner == "se"

    def put(x, y):
        c.px(15 - x if flip else x, 15 - y if flip else y, "3")

    for i in range(16):
        put(i, 0)                                          # the two edge threads and the diagonal
        put(0, i)
        put(i, i)
    for r in (5, 9, 13):                                   # arcs that sag toward the corner between the threads
        m = round(r * 0.62)
        for t in range(m + 1):
            put(r - t, round(t * (m / max(m, 1))) if False else t)
        for t in range(m + 1):
            put(m - t, m + round(t * (r - m) / max(m, 1)))
    return c.rows()


def duck() -> list[str]:
    c = Canvas(16, 16)
    c.ellipse(7.5, 10, 5, 3.6, "a")
    c.ellipse(10.5, 5.5, 3, 2.8, "a")
    c.rect(13, 5, 15, 6, "9")
    c.pts("0", (11, 4))
    c.pts("4", (5, 9), (6, 9))
    c.outline("0")
    return c.rows()


def doodle() -> list[str]:
    """A scribbled smiley with crooked eyes, in violet."""
    c = Canvas(16, 16)
    c.ellipse(8, 8, 5.4, 5.0, ".")
    for t in range(24):
        a = t / 24 * 2 * math.pi
        c.px(round(8 + 5.2 * math.cos(a) * (1 + 0.06 * math.sin(3 * a))), round(8 + 4.8 * math.sin(a)), "f")
    c.pts("f", (5, 6), (6, 5), (10, 5), (11, 6), (5, 10), (6, 11), (7, 11), (8, 11), (9, 11), (10, 11), (11, 10))
    return c.rows()


DECOR_O = [bubble("dots"), bubble("q"), big_q(), banana(), sock(), confetti(), crack(), cobweb("nw"), cobweb("se"),
           duck(), doodle()]

ASSETS = [
    Asset("ov_marknad", {"tiles": tileset(PROPS_M, DECOR_M, "M")}),   # no boss link in Marknad
    Asset("ov_grafikkort", {"tiles": tileset(PROPS_G, DECOR_G, "G", BOSS_LINK, True)}),
    Asset("ov_kylning", {"tiles": tileset(PROPS_K, DECOR_K, "K", BOSS_LINK, True)}),
    Asset("ov_ovriga", {"tiles": tileset(PROPS_O, DECOR_O, "O", BOSS_LINK)}),
]
