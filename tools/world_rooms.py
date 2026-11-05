"""The interiors of the 1.0.0 world that `tools/build_world.py` lays out (docs/WORLD-1.0.md sections 3 and 4).

`ROOMS` are the rooms the world adds (S2, S3, S4, M3, F4, D4, G4, K4) or lays out again at a new size (F2, F3, M2, G2, G3, K2, K3, O2).
`CARRIED` are the ten 20x11 rooms that keep their grid, objects, pickups and props and only change their doors: the old pagers and links
become wall, a ground floor gets its one door in the middle of the bottom wall, a second floor its stairs, and the lanes of `Z` (the
zones moved out onto the map) become floor.
Glyphs as docs/GDD-levels.md section 1, plus `U` and `V` (stairs up and down).
"""
from forge_art.looks import AREA_SKIN, LOOKS

# slot -> what, per tileset (the words of the existing rows of data/props.csv)
_HUB = {41: "post block", 45: "quote block", 49: "avatar slot", 50: "reply box", 51: "pinned note", 52: "scrollbar post", 53: "divider",
        54: "divider left end", 55: "divider right end", 56: "quote chevrons", 57: "avatar outline", 58: "smiley", 59: "bullets",
        60: "vote arrows", 61: "reply arrow", 62: "text caret", 63: "push pin"}
WHAT = {
    "S": _HUB, "F": _HUB,
    "M": {41: "market stall", 45: "crate stack", 49: "brass scale", 50: "cash box", 51: "price-tag flag", 52: "parcels", 53: "bunting",
          56: "price tag", 57: "coin", 58: "receipt", 59: "tape roll", 60: "sold sticker", 61: "flyer", 62: "bubble wrap", 63: "cardboard scrap"},
    "D": {41: "beige tower", 45: "CRT", 49: "floppy stack", 50: "cable spool", 51: "keyboard", 52: "modem", 59: "loose floppy", 60: "printout",
          61: "cable tangle", 62: "coffee ring", 63: "sticky note"},
    "G": {41: "graphics card", 45: "heatsink tower", 49: "case fan", 50: "PCIe slot", 51: "power connector", 52: "hot vent wall",
          57: "heat shimmer", 58: "scorch mark", 59: "solder blobs", 60: "screw", 61: "spark", 62: "thermal paste", 63: "RGB strip"},
    "K": {41: "radiator", 45: "coolant reservoir", 49: "fan", 50: "pump", 51: "voltage sign", 52: "tube coil", 57: "coolant puddle", 58: "frost",
          59: "warning tape", 60: "zip tie", 61: "drips", 62: "fitting", 63: "temperature probe"},
    "O": {41: "crossed-out doors", 45: "junk bin", 49: "bait barrel", 50: "signpost", 51: "gaming chair", 52: "rope coil", 53: "typing bubble",
          54: "question bubble", 55: "big question mark", 56: "banana peel", 57: "sock", 58: "confetti", 59: "floor crack", 60: "cobweb NW",
          61: "cobweb SE", 62: "rubber duck", 63: "doodle"},
}

# kit slot -> what, per area (each set's look module, `tools/forge_art/look_<area>.py`): the furniture, hangings and rugs of the physical
# forum, by the words props.csv uses
KIT_WHAT = {area: LOOKS[skin].KIT_WHAT for area, skin in AREA_SKIN.items()}

CARRIED = ["S1", "M1", "F1", "D1", "D2", "D3", "G1", "K1", "O1", "O3"]
# the carried rooms' own attributes in rooms.csv: id: (area, safe, zone, zone_id, zone_scale, hazard, page, pages)
CARRIED_ROW = {
    "S1": ("S", 1, "", "", 0, "", 0, 0), "M1": ("M", 1, "", "", 0, "", 0, 0), "F1": ("F", 1, "", "", 0, "", 0, 0),
    "D1": ("D", 1, "", "", 0, "", 0, 0), "D2": ("D", 1, "", "", 0, "", 1, 2), "D3": ("D", 1, "", "", 0, "", 2, 2),
    "G1": ("G", 1, "", "", 0, "", 0, 0), "K1": ("K", 1, "", "", 0, "", 0, 0), "O1": ("O", 1, "", "", 0, "", 0, 0),
    "O3": ("O", 0, "all", "HALL_O", 0.6, "", 0, 0),
}
# stairs of the carried two-floor house D2/D3: (col, row), the glyph goes on the room's own tile. Against the north wall since the
# physical forum (23 Oct), as G2's and K2's are, so the flight climbs into the wall above it (the hanging `stairs_top`).
CARRIED_STAIRS = {"D2": (17, 1, "U"), "D3": (17, 1, "V")}
# the boss link of a second floor, and a pinned thread's breadcrumb sign (the sign's tile): room: tile
BOSS_LINKS = {"D3": (16, 0, "B1"), "G3": (7, 0, "B2"), "K3": (7, 0, "B3"), "O3": (16, 0, "B4"), "S5": (4, 0, "B5")}
CRUMBS = {"M1": (8, 9), "F1": (1, 7), "D1": (8, 9), "G1": (6, 9), "K1": (8, 9), "O1": (6, 9)}

# id: area, safe, zone, zone_id, zone_scale, hazard, page, pages, grid, blocks (2x2 at the top left), singles, decor, objects, pickups,
# and `kit`: pieces of the set's kit rows as (col, row, slot, w, h), a piece of furniture or a rug a rectangle of w x h tiles at its top
# left, one tile w = h = 0 (on a wall a hanging on its face, on the floor decor; KIT_WHAT names them)
ROOMS = {
    "S2": dict(area="S", row=("S", 1, "", "", 0, "", 0, 0), grid=[
        "#########",
        "#.##...##",
        "#.##.N..#",
        "#.......#",
        "#.......#",
        "####D####"],
        blocks=[], singles=[], decor=[],
        kit=[(2, 1, 116, 2, 2), (7, 1, 126, 1, 1), (5, 0, 157, 0, 0), (6, 0, 156, 0, 0)],
        objects=[(5, 2, "npc", "joke_s2", "regelvakten")], pickups=[]),
    "S3": dict(area="S", row=("S", 1, "", "", 0, "", 0, 0), grid=[
        "##############",
        "#.##......##.#",
        "#.##......##.#",
        "#............#",
        "#.....N......#",
        "#............#",
        "#............#",
        "#######D######"],
        blocks=[], singles=[], decor=[],
        kit=[(2, 1, 118, 2, 2), (10, 1, 112, 2, 2), (5, 0, 156, 0, 0), (7, 0, 158, 0, 0), (8, 0, 159, 0, 0),
             (12, 0, 172, 0, 0)],
        objects=[(6, 4, "npc", "newbie_s3", "nyamedlemmen")], pickups=[]),
    "S4": dict(area="S", row=("S", 1, "", "", 0, "", 0, 0), grid=[
        "#########",
        "#.....###",
        "#.#..N###",
        "#.......#",
        "#......I#",
        "####D####"],
        blocks=[], singles=[], decor=[],
        kit=[(6, 1, 112, 2, 2), (2, 2, 127, 1, 1), (3, 0, 156, 0, 0), (5, 0, 157, 0, 0)],
        objects=[(5, 2, "npc", "joke_s4", "buggjagaren")], pickups=[("p23", 7, 4, "con_spamfilter", "consumable")]),
    # 1.4.0: Nya funktioner, the hackers' thread behind S5's boarded front, which the hack act opens (docs/GDD-tech.md section 37). Two
    # reading desks for their screens, Grindvakten between them during the act, and the link to boss 5 in the north wall.
    "S5": dict(area="S", row=("S", 1, "", "", 0, "", 0, 0), grid=[
        "####B####",
        "#.##..###",
        "#.##.N###",
        "#.......#",
        "#.......#",
        "####D####"],
        blocks=[], singles=[], decor=[],
        kit=[(2, 1, 112, 2, 2), (6, 1, 114, 2, 2), (1, 0, 172, 0, 0), (5, 0, 157, 0, 0)],
        objects=[(5, 2, "npc", "grindvakten_s5", "grindvakten")], pickups=[]),
    "M2": dict(area="M", row=("M", 1, "", "", 0, "", 0, 0), grid=[
        "##############",
        "#..S......S..#",
        "#............#",
        "#..##....##..#",
        "#..##....##..#",
        "#............#",
        "#I..........I#",
        "#######D######"],
        blocks=[], singles=[], decor=[],
        kit=[(3, 3, 112, 2, 2), (9, 3, 116, 2, 2), (1, 0, 122, 0, 0), (2, 0, 122, 0, 0), (5, 0, 124, 0, 0),
             (8, 0, 126, 0, 0), (11, 0, 122, 0, 0), (12, 0, 122, 0, 0)],
        objects=[(3, 1, "annons", "annons_m2_1", "ov_shop_annons"), (10, 1, "annons", "annons_m2_2", "ov_shop_annons")],
        pickups=[("p03", 1, 6, "con_spamfilter", "consumable"), ("p04", 12, 6, "con_omstart", "consumable")]),
    "M3": dict(area="M", row=("M", 1, "", "", 0, "", 0, 0), grid=[
        "#########",
        "#.......#",
        "#.N..##.#",
        "#....##.#",
        "#.I.....#",
        "####D####"],
        blocks=[], singles=[], decor=[],
        kit=[(5, 2, 114, 2, 2), (2, 0, 124, 0, 0), (4, 0, 122, 0, 0), (6, 0, 123, 0, 0)],
        objects=[(2, 2, "npc", "joke_m3", "kopesokaren")], pickups=[("p24", 2, 4, "con_omstart", "consumable")]),
    "F2": dict(area="F", row=("F", 1, "", "", 0, "", 0, 0), grid=[
        "#########",
        "#.##.##.#",
        "#.##.##.#",
        "#..N....#",
        "#.......#",
        "####D####"],
        blocks=[], singles=[], decor=[],
        kit=[(2, 1, 144, 2, 2), (5, 1, 150, 2, 2), (4, 2, 174, 0, 0), (4, 0, 173, 0, 0), (7, 0, 156, 0, 0)],
        objects=[(3, 3, "npc", "rep_webhallon", "webhallon")], pickups=[]),
    "F3": dict(area="F", row=("F", 1, "", "", 0, "", 0, 0), grid=[
        "#########",
        "#.......#",
        "#..N....#",
        "#.##.##.#",
        "#.##.##.#",
        "####D####"],
        blocks=[], singles=[], decor=[],
        kit=[(2, 3, 146, 2, 2), (5, 3, 114, 2, 2), (2, 0, 156, 0, 0), (5, 0, 173, 0, 0), (7, 0, 157, 0, 0)],
        objects=[(3, 2, "npc", "rep_unet", "unet")], pickups=[]),
    "F4": dict(area="F", row=("F", 1, "", "", 0, "", 0, 0), grid=[
        "#########",
        "#.......#",
        "#.....N.#",
        "#.##....#",
        "#.##...I#",
        "####D####"],
        blocks=[], singles=[], decor=[],
        kit=[(2, 3, 148, 2, 2), (2, 0, 156, 0, 0), (4, 0, 157, 0, 0), (6, 0, 173, 0, 0)],
        objects=[(6, 2, "npc", "joke_f4", "kvittomannen")], pickups=[("p25", 7, 4, "con_kaffe", "consumable")]),
    "D4": dict(area="D", row=("D", 1, "", "", 0, "", 0, 0), grid=[
        "#########",
        "#.......#",
        "#N...##.#",
        "#....##.#",
        "#.I.....#",
        "####D####"],
        blocks=[], singles=[], decor=[],
        kit=[(5, 2, 116, 2, 2), (2, 0, 124, 0, 0), (4, 0, 141, 0, 0), (6, 0, 140, 0, 0), (7, 4, 143, 0, 0)],
        objects=[(1, 2, "npc", "joke_d4", "chassifragaren")], pickups=[("p26", 2, 4, "con_pizza", "consumable")]),
    "G2": dict(area="G", row=("G", 1, "", "", 0, "", 1, 2), grid=[
        "##############",
        "#I........NU.#",
        "#..........N.#",
        "#..##....##..#",
        "#..##..A.##..#",
        "#............#",
        "#...........I#",
        "#######D######"],
        blocks=[], singles=[], decor=[],
        kit=[(3, 3, 120, 2, 2), (9, 3, 116, 2, 2), (11, 0, 142, 0, 0), (3, 0, 126, 0, 0), (4, 0, 127, 0, 0),
             (6, 0, 141, 0, 0), (9, 0, 139, 0, 0)],
        objects=[(7, 4, "help", "help_g2", "ov_board_help"), (11, 2, "npc", "grindvakten", "grindvakten"),
                 (10, 1, "npc", "grind_screen", "grindskarm")],
        pickups=[("p10", 1, 1, "con_pizza", "consumable"), ("p11", 12, 6, "con_energi", "consumable")]),
    "G3": dict(area="G", row=("G", 1, "", "", 0, "", 2, 2), grid=[
        "#######B######",
        "#I.........V.#",
        "#............#",
        "#..##....##..#",
        "#..##....##..#",
        "#............#",
        "#...........I#",
        "##############"],
        blocks=[], singles=[], decor=[],
        kit=[(3, 3, 118, 2, 2), (9, 3, 116, 2, 2), (2, 0, 139, 0, 0), (5, 0, 125, 0, 0), (9, 0, 125, 0, 0),
             (12, 0, 124, 0, 0)],
        objects=[], pickups=[("p12", 1, 1, "con_energi", "consumable"), ("p13", 12, 6, "con_omstart", "consumable")]),
    "G4": dict(area="G", row=("G", 1, "", "", 0, "", 0, 0), grid=[
        "#########",
        "#.......#",
        "#.##..N.#",
        "#.##....#",
        "#......I#",
        "####D####"],
        blocks=[], singles=[], decor=[],
        kit=[(2, 2, 114, 2, 2), (2, 0, 138, 0, 0), (4, 0, 140, 0, 0), (6, 0, 125, 0, 0), (4, 3, 143, 0, 0)],
        objects=[(6, 2, "npc", "joke_g4", "kortagaren")], pickups=[("p27", 7, 4, "con_energi", "consumable")]),
    "K2": dict(area="K", row=("K", 0, "hidden", "YARD_K", 0.8, "ov_vent", 1, 2), grid=[
        "##############",
        "#.##....##.U.#",
        "#.##....##...#",
        "#............#",
        "#.ZZZZ.A.ZZZ.#",
        "#.ZZZZ...ZZZ.#",
        "#I..~~....~~I#",
        "#######D######"],
        blocks=[], singles=[], decor=[],
        kit=[(2, 1, 120, 2, 2), (8, 1, 116, 2, 2), (5, 0, 124, 0, 0), (7, 0, 127, 0, 0), (10, 0, 141, 0, 0), (11, 0, 142, 0, 0),
             (12, 0, 143, 0, 0), (3, 4, 154, 0, 0), (10, 5, 155, 0, 0), (5, 2, 155, 0, 0), (12, 3, 154, 0, 0)],
        objects=[(7, 4, "help", "help_k2", "ov_board_help")],
        pickups=[("p15", 12, 6, "con_ignorelista", "consumable"), ("p16", 1, 6, "con_kaffe", "consumable")]),
    "K3": dict(area="K", row=("K", 0, "hidden", "FIELD_D", 1.5, "ov_pool", 2, 2), grid=[
        "#######B######",
        "#..........V.#",
        "#..##....##..#",
        "#..##....##..#",
        "#.ZZZZZZZZZ..#",
        "#.ZZZZZZZ~~..#",
        "#........~~.I#",
        "##############"],
        blocks=[], singles=[], decor=[],
        kit=[(3, 2, 118, 2, 2), (9, 2, 114, 2, 2), (4, 0, 124, 0, 0), (8, 0, 153, 0, 0), (10, 0, 124, 0, 0), (12, 0, 127, 0, 0),
             (4, 4, 154, 0, 0), (7, 5, 155, 0, 0), (12, 2, 154, 0, 0), (2, 6, 155, 0, 0)],
        objects=[], pickups=[("p17", 12, 6, "con_omstart", "consumable")]),
    "K4": dict(area="K", row=("K", 1, "", "", 0, "", 0, 0), grid=[
        "#########",
        "#.##....#",
        "#.##....#",
        "#.....N.#",
        "#I......#",
        "####D####"],
        blocks=[], singles=[], decor=[],
        kit=[(2, 1, 122, 2, 2), (5, 0, 140, 0, 0), (7, 0, 124, 0, 0)],
        objects=[(6, 3, "npc", "joke_k4", "pastamannen")], pickups=[("p28", 1, 4, "con_ignorelista", "consumable")]),
    "O2": dict(area="O", row=("O", 0, "all", "OVR", 0.8, "", 0, 0), grid=[
        "##############",
        "#I.........A.#",
        "#............#",
        "#..##....##..#",
        "#..##....##..#",
        "#............#",
        "#...........I#",
        "#######D######"],
        blocks=[], singles=[], decor=[],
        kit=[(3, 3, 118, 2, 2), (9, 3, 120, 2, 2), (3, 0, 157, 0, 0), (6, 0, 126, 0, 0), (9, 0, 155, 0, 0)],
        objects=[(11, 1, "help", "help_o2", "ov_board_help")],
        pickups=[("p19", 1, 1, "con_ignorelista", "consumable"), ("p20", 12, 6, "con_pizza", "consumable")]),
}
ROOM_ORDER = ["S1", "S2", "S3", "S4", "S5", "MAP", "M1", "M2", "M3", "F1", "F2", "F3", "F4", "D1", "D2", "D3", "D4", "G1", "G2", "G3", "G4",
              "K1", "K2", "K3", "K4", "O1", "O2", "O3"]
# stairs of the three new two-floor houses: ground (col, row), the second floor's, and the gate of the ground floor's stairs
STAIRS = {"D2": ((17, 1), (17, 1), ""), "G2": ((11, 1), (11, 1), "flag:crysis_open"), "K2": ((11, 1), (11, 1), "")}
