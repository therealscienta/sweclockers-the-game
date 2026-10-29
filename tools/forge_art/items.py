"""Item icons, 16x16, four colours with ink counted (docs/ART-BIBLE.md sections 2 and 5).

Icons float over a pickup shadow on any floor, so they sit on light fills: paper, mist, sky,
gold. Dark colours only as accents. One 1 px ink outline outside the silhouette, light from the
top left, at most three tones per material. File names follow `spr_item_<item_id>_icon.png`,
the item ids of data/items.csv (S2 loads them under that name).
"""
import math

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


# ---------------------------------------------------------------- run 11: the consumables and the gear

def con_pizza() -> list[str]:
    """LAN-pizza: a white cardboard box seen from above with a gold pie in it, red pepperoni, and one wedge gone (the box
    shows). Colours: 0 ink, 4 paper, a gold, 8 red."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 14, "4")                            # the box
    c.ellipse(7.5, 7.5, 5.8, 5.8, "a")                   # the pie
    for y in range(16):
        for x in range(16):
            dx, dy = x + 0.5 - 7.5, y + 0.5 - 7.5
            if c.get(x, y) == "a" and dx > 0.3 and dy > 0.3 and 0.27 < dy / dx < 3.7:
                c.px(x, y, "4")                          # the missing slice, a 60 degree wedge
    c.pts("8", (4, 5), (5, 5), (8, 3), (9, 3), (4, 9), (5, 9), (8, 10), (9, 10), (10, 6), (11, 6))
    c.outline("0")
    return c.rows()


def con_ignorelista() -> list[str]:
    """Ignoreringslista: a paper scroll with a mist roll at each end, four blocked names on it and a red cross over them.
    Colours: 0 ink, 4 paper, 3 mist, 8 red."""
    c = Canvas(16, 16)
    c.rect(2, 3, 13, 12, "4")                            # the sheet
    c.rect(1, 1, 14, 2, "3")                             # top roll, lit on its top row
    c.rect(1, 1, 14, 1, "4")
    c.rect(1, 13, 14, 14, "3")                           # bottom roll
    c.rect(1, 13, 14, 13, "4")
    for y, x1 in ((4, 10), (6, 8), (8, 11), (10, 7)):    # the names
        c.rect(3, y, x1, y, "3")
    for dx in (0, 1):                                    # the cross, two pixels thick
        c.line(3 + dx, 4, 10 + dx, 11, "8")
        c.line(11 - dx, 4, 4 - dx, 11, "8")
    c.outline("0")
    return c.rows()


def con_omstart() -> list[str]:
    """Omstartsknapp: a round red button in a mist bezel with a paper reload arrow on it: an open circle that runs clockwise
    and ends in a head pointing right along the top. Colours: 0 ink, 3 mist, 8 red, 4 paper."""
    c = Canvas(16, 16)
    c.ellipse(7.5, 7.5, 7.0, 7.0, "3")                   # bezel
    c.ellipse(7.5, 7.5, 5.4, 5.4, "8")                   # the button
    c.pts("4", (6, 4), (7, 4), (8, 2), (8, 3), (8, 4), (8, 5), (8, 6), (9, 3), (9, 4), (9, 5), (10, 4),   # top and the head
          (5, 5), (4, 6), (4, 7), (4, 8), (4, 9), (5, 10),                  # left
          (6, 11), (7, 11), (8, 11), (9, 11), (10, 10),                     # bottom
          (11, 7), (11, 8), (11, 9))                                        # right, where the arrow starts
    c.outline("0")
    return c.rows()


def con_energi() -> list[str]:
    """Energidryck: a tall sky can with mist rims and a big gold lightning bolt. Colours: 0 ink, e sky, 3 mist, a gold."""
    c = Canvas(16, 16)
    c.rect(3, 1, 12, 14, "e")                            # the can
    c.rect(3, 1, 12, 2, "3")                             # top rim
    c.rect(3, 13, 12, 14, "3")                           # bottom rim
    c.rect(3, 3, 4, 12, "3")                             # lit left edge
    for y, x0, x1 in ((4, 8, 10), (5, 7, 9), (6, 6, 8), (7, 5, 10), (8, 8, 9), (9, 7, 8), (10, 6, 7)):   # the bolt
        c.rect(x0, y, x1, y, "a")
    c.outline("0")
    return c.rows()


def _chip_body(c: Canvas, x0: int, y0: int, x1: int, y1: int, pins: str = "a", lit: str = "4") -> None:
    """A mist square with a lit top and left edge (`lit`, none when it is mist) and pins on every side."""
    c.rect(x0, y0, x1, y1, "3")
    c.rect(x0, y0, x1, y0, lit)
    c.rect(x0, y0, x0, y1, lit)
    for i in range(x0 + 1, x1, 2):
        c.px(i, y0 - 1, pins)
        c.px(i, y1 + 1, pins)
    for j in range(y0 + 1, y1, 2):
        c.px(x0 - 1, j, pins)
        c.px(x1 + 1, j, pins)


def chip_dualcore() -> list[str]:
    """Överklockad dualcore: a chip with two gold cores and its top-right corner burnt away, soot round the hole.
    Colours: 0 ink, 3 mist, 4 paper, a gold."""
    c = Canvas(16, 16)
    _chip_body(c, 3, 3, 12, 12)
    c.rect(5, 6, 6, 10, "a")                             # the two cores
    c.rect(9, 6, 10, 10, "a")
    c.pts(".", (12, 3), (11, 3), (12, 4), (13, 3), (12, 2), (13, 4))   # the burnt corner...
    c.pts("0", (10, 3), (11, 4), (12, 5), (10, 4), (11, 5))            # ...and the soot
    c.outline("0")
    return c.rows()


def chip_quadcore() -> list[str]:
    """Hyfsad quadcore: a clean chip with four tidy gold dots. Colours: 0 ink, 3 mist, 4 paper, a gold."""
    c = Canvas(16, 16)
    _chip_body(c, 3, 3, 12, 12)
    for x, y in ((5, 5), (9, 5), (5, 9), (9, 9)):
        c.rect(x, y, x + 1, y + 1, "a")
    c.outline("0")
    return c.rows()


def chip_karnkraft() -> list[str]:
    """Kärnkraft 8: a big chip with eight glowing cores in a ring (3 by 3 without the middle), gold with a paper spark.
    Colours: 0 ink, 3 mist, 4 paper, a gold."""
    c = Canvas(16, 16)
    _chip_body(c, 2, 2, 13, 13)
    for row in (4, 7, 10):
        for col in (4, 7, 10):
            if (row, col) != (7, 7):
                c.rect(col, row, col + 1, row + 1, "a")
                c.px(col, row, "4")
    c.outline("0")
    return c.rows()


def chip_guld() -> list[str]:
    """Guldexemplaret (Kisellotteriet, Pastamannen's quest): a delidded chip, its lid gone, the bare die a gold frame round a
    shining pool of liquid metal, a paper sparkle beside it, gold pins. Colours: 0 ink, 3 mist, 4 paper, a gold."""
    c = Canvas(16, 16)
    _chip_body(c, 2, 2, 13, 13)
    c.rect(5, 5, 10, 10, "a")                            # the bare die
    c.rect(6, 6, 9, 9, "4")                              # the liquid metal on it
    c.pts("a", (7, 7), (8, 8))                           # its shine
    c.pts("4", (11, 10), (10, 11), (11, 11), (12, 11), (11, 12))   # a golden sample's sparkle
    c.outline("0")
    return c.rows()


def chip_intal() -> list[str]:
    """Intal Kärna 9: a chip under a navy heat spreader with a sky lit edge, and a square navy flag on a pole planted on its
    top right (the Intal shape). Colours: 0 ink, 3 mist, d navy, e sky (the lit edge of the cap, the pins, the flag's glint)."""
    c = Canvas(16, 16)
    _chip_body(c, 2, 5, 11, 13, pins="e", lit="3")
    c.rect(4, 7, 9, 11, "d")                             # the cap
    c.rect(4, 7, 9, 7, "e")
    c.rect(4, 7, 4, 11, "e")
    c.rect(10, 0, 10, 5, "3")                            # the pole
    c.rect(11, 0, 14, 3, "d")                            # the flag
    c.rect(11, 0, 12, 0, "e")
    c.outline("0")
    return c.rows()


def chip_amdo() -> list[str]:
    """AMDÖ Trådrivaren: a chip under a red heat spreader, a paper coupon torn off at its corner with a dashed red edge and
    two red dots. Colours: 0 ink, 3 mist, 8 red, 4 paper."""
    c = Canvas(16, 16)
    _chip_body(c, 2, 2, 11, 11, pins="8")
    c.rect(4, 4, 9, 8, "8")                              # the cap
    c.rect(4, 4, 9, 4, "4")
    c.rect(4, 4, 4, 8, "4")
    c.rect(8, 9, 14, 14, "4")                            # the coupon
    for x in (8, 10, 12, 14):
        c.px(x, 9, "8")
        c.px(x, 14, "8")
    for y in (11, 13):
        c.px(8, y, "8")
        c.px(14, y, "8")
    c.pts("8", (10, 11), (12, 11))
    c.outline("0")
    return c.rows()


def chip_nvidja() -> list[str]:
    """GrillForce Spis 60: a graphics card that is a stove: a forest hob with two burners that are fans (an orange ring and
    cross), a lime front with knobs and an oven door with a handle. Colours: 0 ink, c lime, b forest, 9 orange."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 14, "c")
    c.rect(1, 1, 14, 7, "b")                             # the hob
    for x0 in (2, 9):
        c.pts("9", (x0 + 1, 2), (x0 + 2, 2), (x0 + 3, 2), (x0, 3), (x0 + 4, 3), (x0, 4), (x0 + 2, 4), (x0 + 4, 4),
              (x0, 5), (x0 + 4, 5), (x0 + 1, 6), (x0 + 2, 6), (x0 + 3, 6), (x0 + 2, 3), (x0 + 2, 5))
        c.pts("9", (x0 + 1, 4), (x0 + 3, 4))
    for x in (3, 6, 9, 12):                              # knobs
        c.px(x, 9, "b")
    c.rect(2, 11, 13, 14, "b")                           # the oven door...
    c.rect(4, 12, 11, 12, "c")                           # ...with its handle
    c.outline("0")
    return c.rows()


def cool_orkan() -> list[str]:
    """Luftkylare Orkan: a tower cooler seen from the front: a mist fin stack with steel gaps and a big fan on it, a paper
    disc with four swirling steel blades round a mist hub. Colours: 0 ink, 3 mist, 2 steel, 4 paper."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 14, "3")
    for y in range(2, 14, 2):
        c.rect(1, y, 14, y, "2")                         # the fins
    c.ellipse(7.5, 7.5, 6.2, 6.2, "4")                   # the fan
    for y in range(16):
        for x in range(16):
            dx, dy = x + 0.5 - 7.5, y + 0.5 - 7.5
            r = (dx * dx + dy * dy) ** 0.5
            if c.get(x, y) == "4" and r > 1.8:
                ang = math.degrees(math.atan2(dy, dx)) % 360
                if (ang + r * 16) % 90 < 38:
                    c.px(x, y, "2")                      # a blade
    c.rect(7, 7, 8, 8, "3")                              # hub
    c.outline("0")
    return c.rows()


def cool_vapokyl() -> list[str]:
    """Kompressorkylare VapoKyl (the Doom quest's reward): a steel compressor unit with mist vent slits, an ink hose that bends up
    out of it and across into a mist evaporator head with sky frost on it. The hose goes in after the outline, so it stays two
    pixels thick. Colours: 0 ink, 2 steel, 3 mist, e sky."""
    c = Canvas(16, 16)
    c.rect(1, 9, 11, 14, "2")                            # the compressor unit
    for y in (11, 13):
        c.rect(3, y, 9, y, "3")                          # its vents
    c.rect(10, 2, 14, 6, "3")                            # the evaporator head on the chip
    c.rect(10, 2, 14, 2, "e")                            # frost on it
    c.pts("e", (12, 3), (11, 4), (14, 4), (13, 6))
    c.outline("0")
    c.rect(3, 3, 4, 7, "0")                              # the insulated hose, up out of the unit
    c.rect(5, 3, 8, 4, "0")                              # and across into the head
    return c.rows()


def psu_stabil() -> list[str]:
    """Nätagg Stabil 750: a mist box with three steel vent slits and a gold label, and a steel cable bundle leaving it
    for a gold plug. Colours: 0 ink, 3 mist, 2 steel, a gold."""
    c = Canvas(16, 16)
    c.rect(1, 3, 10, 13, "3")
    for y in (5, 7, 9):                                  # vent slits
        c.rect(3, y, 8, y, "2")
    c.rect(3, 11, 8, 12, "a")                            # label
    c.rect(11, 8, 12, 9, "2")                            # the bundle: out of the box, up, to the plug
    c.rect(12, 6, 13, 9, "2")
    c.rect(11, 6, 12, 6, "2")
    c.rect(13, 3, 14, 5, "a")
    c.outline("0")
    return c.rows()


def psu_platina() -> list[str]:
    """Nätagg Platina 1000 (Gemtestet's reward): the shape of the Stabil 750 in a dusk box with steel vent slits, a paper
    platinum label and a paper plug at the end of the steel bundle. Colours: 0 ink, 1 dusk, 2 steel, 4 paper."""
    c = Canvas(16, 16)
    c.rect(1, 3, 10, 13, "1")
    for y in (5, 7, 9):                                  # vent slits
        c.rect(3, y, 8, y, "2")
    c.rect(3, 11, 8, 12, "4")                            # the platinum label
    c.rect(11, 8, 12, 9, "2")                            # the bundle: out of the box, up, to the plug
    c.rect(12, 6, 13, 9, "2")
    c.rect(11, 6, 12, 6, "2")
    c.rect(13, 3, 14, 5, "4")
    c.outline("0")
    return c.rows()


# ---------------------------------------------------------------- run 12: the key items, the collectibles and the junk

def key_monsterkort() -> list[str]:
    """Monsterkortet: a huge graphics card seen from the front, a mist shroud with three steel fans, a gold stripe along the
    top and gold edge-connector teeth along the foot. Colours: 0 ink, 3 mist, 2 steel, a gold."""
    c = Canvas(16, 16)
    c.rect(1, 2, 14, 11, "3")
    c.rect(1, 2, 14, 2, "a")                             # gold trim
    for cx in (4.0, 8.0, 12.0):
        c.ellipse(cx, 6.5, 2.1, 2.5, "2")                # the fans
        c.pts("3", (int(cx), 5), (int(cx) - 1, 7))       # two blade gaps, so each disc looks turned
    for x in range(2, 14, 2):
        c.rect(x, 12, x, 13, "a")                        # the edge connector
    c.rect(1, 10, 14, 10, "2")                           # shade along the shroud's foot
    c.outline("0")
    return c.rows()


def key_kabel() -> list[str]:
    """Strömkabel: a steel cable coiled into a loop (lit mist on its upper left) with its tail running to a mist plug with two
    gold prongs. Colours: 0 ink, 2 steel, 3 mist, a gold."""
    c = Canvas(16, 16)
    c.ellipse(6.5, 6.5, 6.0, 5.7, "2")                   # the coil
    c.ellipse(6.5, 6.5, 3.0, 2.8, ".")                   # its hole
    for y in range(16):
        for x in range(16):
            if c.get(x, y) == "2" and int(math.degrees(math.atan2(y - 6.5, x - 6.5)) % 360 // 45) % 2 == 0:
                c.px(x, y, "3")                          # windings: the cable alternates lit and shaded
    c.line(10, 10, 12, 12, "2")                          # the tail
    c.line(9, 10, 11, 12, "2")
    c.rect(11, 11, 13, 14, "3")                          # the plug
    c.pts("a", (14, 11), (14, 13), (15, 11), (15, 13))   # prongs
    c.outline("0")
    return c.rows()


def key_garantibevis() -> list[str]:
    """Garantibevis: a paper certificate, folded in three (mist creases), with a header bar and lines of small print, a corner
    turned over and a red wax stamp. Colours: 0 ink, 4 paper, 3 mist, 8 red."""
    c = Canvas(16, 16)
    c.rect(2, 1, 13, 14, "4")
    c.rect(4, 3, 9, 3, "3")                              # header
    for y in (6, 8):
        c.rect(4, y, 11, y, "3")                         # small print
    c.rect(2, 5, 13, 5, "3")                             # the two folds...
    c.rect(2, 10, 13, 10, "3")
    c.pts(".", (13, 1), (12, 1), (13, 2))                # ...and a corner turned over
    c.pts("3", (12, 2), (11, 2), (12, 3))
    c.ellipse(9.5, 11.5, 2.5, 2.5, "8")                  # the stamp
    c.px(8, 11, "4")
    c.outline("0")
    return c.rows()


def key_returkvitto() -> list[str]:
    """Returkvitto: a long paper receipt with a torn, zigzag foot and two lines of print, and a sky return arrow (a U-turn
    ending in a head pointing left) on it. Colours: 0 ink, 4 paper, 3 mist, e sky."""
    c = Canvas(16, 16)
    c.rect(3, 1, 12, 13, "4")
    for x in range(3, 13, 2):
        c.px(x, 14, "4")                                 # the torn foot
    c.rect(5, 2, 10, 2, "3")
    c.rect(5, 3, 8, 3, "3")
    c.pts("e", (7, 5), (6, 6), (7, 6), (5, 7), (6, 7), (7, 7), (8, 7), (9, 7), (10, 7),   # the head, then the line out...
          (6, 8), (7, 8), (11, 8), (7, 9), (11, 9), (10, 10), (8, 11), (9, 11))           # ...round the turn and back
    c.rect(5, 12, 10, 12, "3")
    c.outline("0")
    return c.rows()


def col_flakt() -> list[str]:
    """Trasig fläkt: a square mist fan frame with four steel screw holes, three paper blades round a steel disc, the fourth
    blade gone, and a steel crack running into the corner. Colours: 0 ink, 3 mist, 2 steel, 4 paper."""
    c = Canvas(16, 16)
    c.rect(1, 1, 14, 14, "3")
    for x, y in ((2, 2), (13, 2), (2, 13)):
        c.px(x, y, "2")                                  # screws (the fourth corner is cracked off)
    c.ellipse(7.5, 7.5, 5.3, 5.3, "2")                   # the opening
    for y in range(16):
        for x in range(16):
            dx, dy = x + 0.5 - 7.5, y + 0.5 - 7.5
            r = (dx * dx + dy * dy) ** 0.5
            if c.get(x, y) == "2" and 1.6 < r < 5.3:
                ang = math.degrees(math.atan2(dy, dx)) % 360
                if 0 <= (ang + r * 14) % 120 < 70 and not 200 < (ang + r * 14) % 360 < 300:
                    c.px(x, y, "4")                      # a blade
    c.rect(7, 7, 8, 8, "3")
    c.pts(".", (14, 14), (13, 14), (14, 13))             # the cracked-off corner
    c.pts("2", (13, 12), (12, 12), (12, 11), (11, 11))   # and the crack
    c.outline("0")
    return c.rows()


def col_kylpasta() -> list[str]:
    """Tom tub kylpasta: a flat, squeezed-out tube with a crimped end, a sky label stripe and a bare nozzle, and its cap lying
    next to it. Colours: 0 ink, 3 mist, 4 paper, e sky."""
    c = Canvas(16, 16)
    c.poly([(1.0, 3.0), (11.0, 5.0), (11.0, 10.0), (1.0, 12.0)], "3")   # the tube, wide at the crimp
    c.rect(11, 6, 13, 9, "3")                            # shoulder and nozzle
    c.rect(13, 7, 14, 8, "3")
    c.rect(1, 3, 1, 12, "4")                             # the crimp
    for y in range(4, 12, 2):
        c.px(2, y, "4")
    c.rect(5, 6, 9, 9, "e")                              # label
    c.rect(3, 4, 10, 4, "4")                             # a lit top edge
    c.rect(10, 13, 13, 14, "e")                          # the cap
    c.rect(10, 13, 13, 13, "4")
    c.outline("0")
    return c.rows()


def col_bannhammare() -> list[str]:
    """Bannhammaren: a small gavel: a brown head with a lit sand top and a red band at each end, and a sand handle running
    down to the right. Colours: 0 ink, 5 brown, 6 sand, 8 red."""
    c = Canvas(16, 16)
    c.rect(2, 2, 11, 7, "5")
    c.rect(2, 2, 11, 3, "6")                             # lit top
    c.rect(3, 2, 3, 7, "8")                              # bands
    c.rect(10, 2, 10, 7, "8")
    for i in range(0, 7):                                # the handle, two pixels thick
        c.px(6 + i, 8 + i, "6")
        c.px(7 + i, 8 + i, "6")
    c.px(13, 14, "5")
    c.px(14, 14, "5")
    c.outline("0")
    return c.rows()


def junk_guldkabel() -> list[str]:
    """Guldkabeln Järv 3000: a gold-plated cable in a loop with an orange shaded underside and a gold plug, a paper price
    tag hanging off it on an orange string, and a paper sparkle. Colours: 0 ink, a gold, 9 orange, 4 paper."""
    c = Canvas(16, 16)
    c.ellipse(6.0, 8.0, 5.2, 4.6, "a")                   # the loop
    c.ellipse(6.0, 8.0, 2.4, 1.9, ".")
    for y in range(16):
        for x in range(16):
            if c.get(x, y) == "a" and (x - 6.0) + (y - 8.0) > 3.4:
                c.px(x, y, "9")                          # shaded lower right
    c.rect(11, 10, 14, 12, "a")                          # the plug
    c.pts("9", (11, 12), (12, 12), (13, 12))
    c.pts("4", (14, 9), (15, 9))                         # a lit prong
    c.rect(1, 12, 5, 15, "4")                            # the price tag
    c.pts("9", (3, 11), (3, 10), (4, 9))                 # its string
    c.rect(2, 14, 4, 14, "9")                            # the price scrawl
    c.pts("4", (12, 2), (12, 3), (12, 4), (11, 3), (13, 3))   # a sparkle
    c.outline("0")
    return c.rows()


def key_gem() -> list[str]:
    """Gem (Gemtestet): a steel paperclip standing on end, drawn as the Gem spiral of four mist legs and three bends (the
    small one and the big one at the top, the middle one at the bottom), outlined in ink with a paper glint.
    Colours: 0 ink, 3 mist, 4 paper."""
    c = Canvas(16, 16)
    c.rect(5, 1, 9, 1, "3")                              # the big bend, over everything
    c.rect(4, 2, 4, 12, "3")                             # the outer left leg, full height
    c.rect(10, 2, 10, 10, "3")                           # the outer right leg, the free end
    c.rect(5, 13, 7, 13, "3")                            # the bottom bend
    c.rect(8, 4, 8, 12, "3")                             # up the middle
    c.px(7, 3, "3")                                      # the small bend
    c.rect(6, 4, 6, 10, "3")                             # the inner leg, the other free end
    c.pts("4", (5, 1), (4, 3), (4, 4))                   # glint
    c.outline("0")
    return c.rows()


def key_turbostol() -> list[str]:
    """Turbostolen: an overclocked gaming chair seen from the front, a steel backrest with a mist headrest and a lime RGB strip down each
    edge, a mist seat, a gas lift and a five-star base on casters. Colours: 0 ink, 2 steel, 3 mist, c lime."""
    c = Canvas(16, 16)
    c.rect(4, 0, 11, 8, "2")                             # the backrest
    c.rect(5, 0, 10, 2, "3")                             # the headrest
    c.rect(4, 3, 4, 8, "c")                              # the strip along each edge
    c.rect(11, 3, 11, 8, "c")
    c.rect(7, 3, 8, 8, "0")                              # the seam
    c.rect(3, 9, 12, 10, "3")                            # the seat
    c.rect(3, 10, 12, 10, "c")                           # its lit front edge
    c.rect(7, 11, 8, 12, "2")                            # the gas lift
    c.rect(2, 13, 13, 13, "2")                           # the base
    c.outline("0")
    for x in (1, 7, 13):                                 # the casters
        c.rect(x, 14, x + 1, 15, "0")
        c.px(x, 14, "3")
    return c.rows()


def key_kylskap() -> list[str]:
    """Kylskåpet (the Doom quest): a paper-white fridge from the front, a veteran of the old Vitvaror thread, with a mist side, the seam
    of the freezer door and two handles, a small red screen on its door with a horned ink face, the game it runs, and two ink feet under it.
    The feet go in after the outline, so they stay one pixel. Colours: 0 ink, 3 mist, 4 paper, 8 red."""
    c = Canvas(16, 16)
    c.rect(3, 1, 12, 13, "4")                            # the body
    c.rect(12, 1, 12, 13, "3")                           # its shaded side
    c.rect(3, 5, 11, 5, "3")                             # the seam under the freezer door
    c.rect(4, 2, 4, 3, "3")                              # the freezer handle
    c.rect(4, 7, 4, 10, "3")                             # the door handle
    c.rect(6, 7, 10, 10, "8")                            # the screen on the door
    c.pts("0", (6, 7), (10, 7), (7, 8), (9, 8), (8, 10))  # a horned face, what runs on it
    c.outline("0")
    c.pts("0", (4, 15), (11, 15))                        # the feet
    return c.rows()


ASSETS = [
    Asset("con_kaffe", {"icon": [con_kaffe()]}),
    Asset("con_spamfilter", {"icon": [con_spamfilter()]}),
    Asset("col_forsta_gilla", {"icon": [col_forsta_gilla()]}),
    Asset("col_diskett", {"icon": [col_diskett()]}),
    Asset("con_voltpryl", {"icon": [con_voltpryl()]}),
    Asset("con_pizza", {"icon": [con_pizza()]}),
    Asset("con_ignorelista", {"icon": [con_ignorelista()]}),
    Asset("con_omstart", {"icon": [con_omstart()]}),
    Asset("con_energi", {"icon": [con_energi()]}),
    Asset("chip_dualcore", {"icon": [chip_dualcore()]}),
    Asset("chip_quadcore", {"icon": [chip_quadcore()]}),
    Asset("chip_karnkraft", {"icon": [chip_karnkraft()]}),
    Asset("chip_guld", {"icon": [chip_guld()]}),
    Asset("chip_intal", {"icon": [chip_intal()]}),
    Asset("chip_amdo", {"icon": [chip_amdo()]}),
    Asset("chip_nvidja", {"icon": [chip_nvidja()]}),
    Asset("cool_orkan", {"icon": [cool_orkan()]}),
    Asset("cool_vapokyl", {"icon": [cool_vapokyl()]}),
    Asset("psu_stabil", {"icon": [psu_stabil()]}),
    Asset("psu_platina", {"icon": [psu_platina()]}),
    Asset("key_monsterkort", {"icon": [key_monsterkort()]}),
    Asset("key_kabel", {"icon": [key_kabel()]}),
    Asset("key_garantibevis", {"icon": [key_garantibevis()]}),
    Asset("key_returkvitto", {"icon": [key_returkvitto()]}),
    Asset("key_turbostol", {"icon": [key_turbostol()]}),
    Asset("key_kylskap", {"icon": [key_kylskap()]}),
    Asset("key_gem", {"icon": [key_gem()]}),
    Asset("col_flakt", {"icon": [col_flakt()]}),
    Asset("col_kylpasta", {"icon": [col_kylpasta()]}),
    Asset("col_bannhammare", {"icon": [col_bannhammare()]}),
    Asset("junk_guldkabel", {"icon": [junk_guldkabel()]}),
]
