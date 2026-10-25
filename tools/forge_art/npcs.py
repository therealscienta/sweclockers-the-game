"""NPC sprites: the eight small-house NPCs of V9 (A6) and three Fyndtrådar clerks (unet, inkomplett, netoffnet, redrawn as
women on 25 Oct) are drawn here, 16x24 with a two-frame idle each. The other five A3 NPCs
(stammisen, webhallon, eljatten, grindvakten, overklockaren) are painted assets from Dennis's
Leonardo picks of 22 Oct (tools/forge_art/painted.py, docs/ASSETS.md) and the Moderator is drawn in moderator.py.

Each grid is hand-written on the 16x24 skeleton of the Swec and the A3 eight (docs/ART-BIBLE.md section 12.2): head rows 0 to 11
(the dome, the face from row 4, the chin on row 10 and the ink of the neck on row 11), body rows 12 to 19 (sleeves, torso and
hands, the hem on row 19), legs rows 20 to 23. Six colours with ink counted (`TALL_BUDGET`). Frame 2 is frame 1 with the head one
pixel lower, as for the A3 eight, so the face never jitters sideways. If Dennis's Leonardo batch 5 comes in (docs/ASSETS.md),
a pick can replace a grid: move its id to `painted.IDS` and delete the grid here."""
from forge_art.pix import Asset, Frame, grid, paste


def _idle(frame: Frame) -> list[Frame]:
    """Frame 1 as drawn, and frame 2 with the head (rows 0 to 11) one pixel lower over the body."""
    body = ["." * 16] * 12 + frame[12:]
    return [frame, paste(body, frame[:12], 0, 1)]


# Regelvakten, the rules reciter of S2: neat grey hair, stern flat brows and a frown, a jacket the colour of the Startsidan's
# mist and a red rulebook held in both hands. Colours: 0 ink, 2 steel (hair, trousers), 6 sand, 3 mist (jacket), 8 red (the
# book), 4 paper (collar, label, page edge).
REGELVAKTEN = grid("""
    .....000000.....
    ...0022222200...
    ..022222222220..
    .02222222222220.
    .02266666666220.
    .02600666600620.
    0606666666666060
    0606606666066060
    .06666666666660.
    ..066600006660..
    ...0606666060...
    ....00000000....
    .03330444403330.
    .03300000000330.
    .03308888880330.
    .06608844880660.
    .06608888880660.
    .06604444440660.
    .00000000000000.
    ..033333333330..
    ..022200002220..
    ..02220..02220..
    ..00000..00000..
    ...000....000...
""")


# Nya medlemmen, the new member of S3 (a woman since 25 Oct, Dennis): long brown hair with a fringe to the shoulders, lashes at
# the outer corners of the eyes, a bead of sweat at the temple, a sky hoodie with a paper name tag and a steel skirt. Colours: 0
# ink, 5 brown (hair), 6 sand, e sky (hoodie, sweat), 4 paper (tag), 2 steel (skirt).
NYAMEDLEMMEN = grid("""
    .....000000.....
    ...0055555500...
    ..055555555550..
    .05555555555550.
    0555555555555550
    055606666660e550
    0556606666066550
    0556606666066550
    0556666666666550
    0556666006666550
    0555066666605550
    0555000000005550
    .055e0eeee0e550.
    .0eeeeeeeeeeee0.
    .0eee4444eeeee0.
    .06604004ee0660.
    .0660eeeeee0660.
    .0660eeeeee0660.
    ..000eeeeee000..
    ..0eeeeeeeeee0..
    ..022222222220..
    ..022222222220..
    ...0660..0660...
    ...000....000...
""")


# Buggjägaren, the bug reporter of S4 (a woman since 25 Oct): a lime bucket hat over long brown hair, lashes, a lime vest, brown
# trousers and a jar with a red bug in it held at the side. Colours: 0 ink, c lime (hat, vest), 6 sand, 5 brown (hair, trousers,
# lid), e sky (the glass), 8 red (the bug).
BUGGJAGAREN = grid("""
    .....000000.....
    ...00cccccc00...
    ..0cccccccccc0..
    .0cccccccccccc0.
    0cccccccccccccc0
    0556066666606550
    0556606666066550
    0556606666066550
    0556666666666550
    0556666006666550
    0555066666605550
    0555000000005550
    .055c0cccc0.550.
    .0ccccccccc05550
    .0ccccccccc0eee0
    .0660cccccc6ee80
    .0660cccccc6e8e0
    .0660cccccc0eee0
    ..000cccccc00000
    ..0cccccccccc0..
    ..055500005550..
    ..05550..05550..
    ..00000..00000..
    ...000....000...
""")


# Köpesökaren, the wanted-ads poster of M3: a brown flat cap, two gold teeth in a grin, a gold coat and a notice board hung on
# the chest with two lines of text on it. Colours: 0 ink, 5 brown (cap, board), 6 sand, a gold (coat, teeth), 4 paper (the
# notice), 2 steel (trousers).
KOPESOKAREN = grid("""
    .....000000.....
    ...0055555500...
    ..055555555550..
    .05555555555550.
    0555555555555550
    .06666666666660.
    0606606666066060
    0606606666066060
    .06666666666660.
    ..06660aa06660..
    ...0666666660...
    ....00000000....
    .0aaa5aaaa5aaa0.
    .0a0000000000a0.
    .0a0544444450a0.
    .06054000045060.
    .06054444445060.
    .06054004445060.
    ..005444444500..
    ..000000000000..
    ..022200002220..
    ..02220..02220..
    ..00000..00000..
    ...000....000...
""")


# Kvittomannen, the receipt keeper of F4: a green eyeshade on a bald head, an archive box of receipts in both arms with sheets
# sticking out of it and one very long receipt hanging down between the legs. Colours: 0 ink, 6 sand, b forest (the eyeshade), 4
# paper (shirt, sheets, receipt), 2 steel (trousers), 5 brown (hair, the box).
KVITTOMANNEN = grid("""
    .....000000.....
    ...0066666600...
    ..066666666660..
    .06666666666660.
    .05bbbbbbbbbb50.
    0bbbbbbbbbbbbbb0
    0606606666066060
    0606606666066060
    .06666666666660.
    ..066660066660..
    ...0666666660...
    ....00000000....
    .04404404440440.
    .04404444040440.
    .04000000000040.
    .06055555555060.
    .06055444455060.
    .06055555555060.
    ..000000000000..
    ..022204402220..
    ..022204402220..
    ..022204402220..
    ..000004400000..
    ...000.00.000...
""")


# Chassifrågaren, the case shopper of D4: a violet hoodie with the hood up, one eyebrow raised higher than the other, the
# mouth off to one side, and a beige case with two drive bays and a power button at the side. Colours: 0 ink, f violet (hood,
# hoodie), 6 sand (face, the case), 5 brown (drive bays), 4 paper (the power LED), 2 steel (trousers).
CHASSIFRAGAREN = grid("""
    .....000000.....
    ...00ffffff00...
    ..0ffffffffff0..
    .0ffffffffffff0.
    .0ff66666600ff0.
    .0ff00666666ff0.
    0f066666666660f0
    0f066066660660f0
    .0f6666666666f0.
    ..0f66006666f0..
    ...0f666666f0...
    ....00000000....
    .0fff0ffff000000
    .0ffffffff066660
    .0ffffffff055550
    .0660fffff066660
    .0660fffff055550
    .0660fffff066460
    ..000fffff066660
    ..0fffffff000000
    ..022200002220..
    ..02220..02220..
    ..00000..00000..
    ...000....000...
""")


# Kortägaren, the owner of a hot card in G4: a red face and red hands, blond hair, sweat flying off the head, a paper tee and
# a graphics card with two fans held against the chest. Colours: 0 ink, a gold (hair), 8 red (face, hands), 4 paper (tee,
# sweat), 3 mist (the card), 2 steel (trousers).
KORTAGAREN = grid("""
    .....000000.....
    ...00aaaaaa00...
    ..0aaaaaaaaaa0.4
    40aaaaaaaaaaaa04
    40a8888888888a0.
    .0a8888888888a0.
    0808808888088080
    0808808888088080
    .08888888888880.
    ..088880088880..
    ...0888888880...
    ....00000000....
    .04440444404440.
    .04444444444440.
    .04000000000040.
    .08000033000080.
    .08003033030080.
    .08000033000080.
    ..000000000000..
    ..044444444440..
    ..022200002220..
    ..02220..02220..
    ..00000..00000..
    ...000....000...
""")


# Pastamannen, the thermal paste man of K4: a chef's toque, a sky neckerchief over a double-breasted paper jacket and a
# syringe of paste held up at the side. Colours: 0 ink, 4 paper (toque, jacket, syringe), 6 sand, e sky (neckerchief), 3 mist
# (the paste), 2 steel (plunger, buttons, trousers).
PASTAMANNEN = grid("""
    ...0000000000...
    ..044444444440..
    .04444444444440.
    .04444444444440.
    ..044444444440..
    ...0000000000...
    .06666666666660.
    0606606666066060
    0606660660666060
    .06666600666660.
    ..066660066660..
    ....000000002220
    .0444eeeeee4020.
    .04444eeee404440
    .044444ee4404440
    .066042442464440
    .066044444463330
    .066042442403330
    ..0004444440000.
    ..044444444442..
    ..022200002220..
    ..02220..02220..
    ..00000..00000..
    ...000....000...
""")


# The three Fyndtrådar clerks below were painted Leonardo picks (A3, 22 Oct) and are hand-written grids since 25 Oct, when Dennis
# asked for women among the NPCs: the body, prop and colours of each pick stay, the head is the long-hair head of Unet (hair to
# the shoulders, its ends lying on row 12, lashes at the outer corners of the eyes on row 5).

# Unet's clerk: long brown hair with a side parting, the paper apron over a steel shirt and the tower of orange parcels. Colours:
# 0 ink, 5 brown (hair), 6 sand, 2 steel, 4 paper (apron), 9 orange (parcels).
UNET = grid("""
    .....000000.....
    ...0055555500...
    ..055555555550..
    .05555555555550.
    0555566666655550
    0556066666606550
    0556606666066550
    0556606666066550
    0556666666666550
    0556666006666550
    0555066666605550
    0555000000005550
    .05520444402550.
    .02224444459950.
    .02224444459950.
    .06604444400000.
    .06604444459950.
    .06604444459950.
    ..0004444400000.
    ..044444444440..
    ..022200002220..
    ..02220..02220..
    ..00000..00000..
    ...000....000...
""")


# Inkomplett's clerk: long maroon hair with a straight fringe, the orange vest, the till held at the hip and the loose cable.
# Colours: 0 ink, 7 maroon (hair), 6 sand, 2 steel, 9 orange (vest), 3 mist (the till).
INKOMPLETT = grid("""
    .....000000.....
    ...0077777700...
    ..077777777770..
    .07777777777770.
    0777777777777770
    0776066666606770
    0776606666066770
    0776606666066770
    0776666666666770
    0776666006666770
    0777066666607770
    0777000000007770
    .07702299220770.
    .02209999990220.
    .02209999990220.
    .06609999333330.
    .06609999300030.
    .00009999303030.
    ..0009999333330.
    .0022222200000..
    0.022200002220..
    0.02220..02220..
    0.00000..00000..
    .0.000....000...
""")


# NetOffNet's clerk: long black hair under the steel headset, brown skin, gold earrings, a navy shirt and the tangled sky cable.
# Colours: 0 ink (hair), 2 steel (headset, trousers), 5 brown (skin), a gold (earrings), d navy (shirt), e sky (cable).
NETOFFNET = grid("""
    .....000000.....
    ...0000000000...
    ..020000000020..
    .02000000000020.
    0200055555500020
    0200055555500020
    0225505555055220
    0225505555055220
    0225555555555220
    .ea0555005550a00
    .e00055555500000
    e..0000000000000
    e00d0dd55dd0d00.
    .edd0dddddd0dd0.
    .edd0dddddd0dd0.
    e0550dddddd0550.
    e0550dddddd0550.
    .e000dddddd0000.
    ..022222222220..
    ..022222222220..
    ..022200002220..
    ..02220..02220..
    ..00000..00000..
    ...000....000...
""")


ASSETS = [
    Asset("regelvakten", {"idle": _idle(REGELVAKTEN)}),
    Asset("nyamedlemmen", {"idle": _idle(NYAMEDLEMMEN)}),
    Asset("buggjagaren", {"idle": _idle(BUGGJAGAREN)}),
    Asset("kopesokaren", {"idle": _idle(KOPESOKAREN)}),
    Asset("kvittomannen", {"idle": _idle(KVITTOMANNEN)}),
    Asset("chassifragaren", {"idle": _idle(CHASSIFRAGAREN)}),
    Asset("kortagaren", {"idle": _idle(KORTAGAREN)}),
    Asset("pastamannen", {"idle": _idle(PASTAMANNEN)}),
    Asset("unet", {"idle": _idle(UNET)}),
    Asset("inkomplett", {"idle": _idle(INKOMPLETT)}),
    Asset("netoffnet", {"idle": _idle(NETOFFNET)}),
]
