"""The hack act of 1.4.0 (docs/STORY.md section 5, docs/GDD-tech.md section 36): the fake moderators and Grindvakten as the fifth boss.

- `ov_fake_mod` (16x24): a fake moderator on the map, the Moderator's own drawing (moderator.py) in other colours, as the outline asked:
  a dusk robe with a violet rim instead of his ink and steel, lime eyes instead of red, and the ban hammer an orange toy. Frames `idle`
  (two, the second a blink) and `walk_d`, `walk_u`, `walk_r`, `walk_l` (two each), which the overworld shows one way at a time on his watch
  (`Art.facing`). Four colours plus ink, the same budget as the Moderator.
- `grindskarm` (16x24): Grindvakten's huge monitor, left on his post in G2 while he is away: a steel frame on a stand, a dusk screen with a
  lime login line and a cursor that blinks (the two `idle` frames). The note on it is the clue to the CAPTCHA.
- `mod_fake` (64x64, battle): the Falsk moderator. A hooded figure in the same colours, a crooked paper badge that says MOD, the toy hammer
  over his shoulder. `idle` two frames (the robe lifts one pixel), `hurt` one (thrown back, the badge askew, the eyes crossed out).
- `boss_gate_battle` (64x64, battle): Grindvakten, boss 5 (docs/GDD-bosses.md section 3.5). His overworld look grown up: the mist helmet
  with its orange crest, the stern face, the mist jacket with its orange badge, arms crossed behind his tiny gate, and the huge monitor
  beside him that shows the menu row he has locked. `idle` two frames, `telegraph` (the CAPTCHA: a red question mark on the screen and a
  raised finger), `dazed` (logged out: the helmet askew, the eyes shut, the screen dark) and `hurt`.

These are drawn stand-ins until a Leonardo pick replaces the two battle sprites (the prompts are in docs/ASSETS.md), like the other foes.
"""
from forge_art import moderator
from forge_art.pix import Asset, Canvas, flip_h

# ---- the fake moderator on the map: the Moderator recoloured ----

# The Moderator's colours -> the fake's: ink robe -> dusk, steel rim and handle -> violet, mist hammer head -> orange, red eyes -> lime.
FAKE = {"0": "1", "2": "f", "3": "9", "8": "c"}


def _recolour(frame: list[str]) -> list[str]:
    """The Moderator's frame in the fake's colours, with an ink outline round it (the dusk robe needs one on the dark ground)."""
    c = Canvas(16, 24, ["".join(FAKE.get(ch, ch) for ch in row) for row in frame])
    c.outline("0")
    return c.rows()


def _blink(frame: list[str]) -> list[str]:
    """The front frame with the eyes shut: the lime of the eyes goes dusk."""
    return [row.replace("c", "1") for row in frame]


_front = _recolour(moderator.front(False))
ov_fake_mod = Asset("ov_fake_mod", {
    "idle": [_front, _blink(_front)],
    "walk_d": [_front, _recolour(moderator.front(True))],
    "walk_u": [_recolour(moderator.back(False)), _recolour(moderator.back(True))],
    "walk_r": [_recolour(moderator.right(False)), _recolour(moderator.right(True))],
    "walk_l": [flip_h(_recolour(moderator.right(False))), flip_h(_recolour(moderator.right(True)))],
})


# ---- Grindvakten's monitor at his post ----

def _monitor(cursor: bool) -> list[str]:
    """A huge monitor on a short stand: steel frame, dusk screen with a lime line of text and a cursor, mist foot. Colours: 0 ink,
    2 steel, 1 dusk, c lime, 3 mist."""
    c = Canvas(16, 24)
    c.rect(0, 4, 15, 16, "2")                            # the frame
    c.rect(1, 5, 14, 15, "1")                            # the screen
    c.rect(2, 7, 9, 7, "c")                              # "Inloggad som:"
    c.rect(2, 9, 6, 9, "c")                              # "Moderatorerna"
    c.rect(2, 11, 11, 11, "c")                           # the note's line
    c.rect(2, 13, 4, 13, "c")                            # the prompt
    if cursor:
        c.rect(5, 13, 6, 13, "c")
    c.px(14, 15, "c")                                    # the power light
    c.rect(6, 17, 9, 20, "2")                            # the neck
    c.rect(3, 21, 12, 22, "3")                           # the foot
    c.outline("0")
    return c.rows()


grindskarm = Asset("grindskarm", {"idle": [_monitor(True), _monitor(False)]})


# ---- the Falsk moderator in battle ----

def _hooded(c: Canvas, cx: float, lift: int, eyes: str, robe: str = "1", rim: str = "f") -> None:
    """A hooded figure on a 64x64 canvas, the Moderator's shapes at about three times his size: the pointed cowl, the face opening with
    its ring and the eyes, the robe to the ground and the cord belt."""
    b = -lift
    c.poly([(cx - 2, 3 + b), (cx + 4, 3 + b), (cx + 15, 16 + b), (cx + 15.5, 34 + b), (cx - 15.5, 34 + b), (cx - 14.5, 16 + b)], robe)
    c.ellipse(cx, 19 + b, 15, 15, robe)
    c.poly([(cx - 12, 32 + b), (cx + 12, 32 + b), (cx + 18, 62), (cx - 18, 62)], robe)
    edge = [(x, y) for y in range(c.h) for x in range(c.w) if c.get(x, y) == robe and (c.get(x - 1, y) == "." or c.get(x, y - 1) == ".")]
    c.pts(rim, *edge)
    c.ellipse(cx, 21 + b, 9.5, 8.5, rim)                 # the ring round the face
    c.ellipse(cx + 0.5, 22 + b, 7.5, 6.5, "0")           # the dark inside
    if eyes == "open":
        c.rect(int(cx) - 5, 20 + b, int(cx) - 3, 22 + b, "c")
        c.rect(int(cx) + 3, 20 + b, int(cx) + 5, 22 + b, "c")
    else:                                                # crossed out
        for ex in (int(cx) - 4, int(cx) + 4):
            c.line(ex - 1, 20 + b, ex + 1, 22 + b, "c")
            c.line(ex - 1, 22 + b, ex + 1, 20 + b, "c")
    c.rect(int(cx) - 13, 44 + b // 2, int(cx) + 13, 45 + b // 2, rim)   # the cord belt


def _badge(c: Canvas, x: int, y: int) -> None:
    """A paper badge pinned on crooked, MOD in red: printed at home, and it shows."""
    c.rect(x, y, x + 13, y + 7, "4")
    c.px(x + 13, y, ".")                                 # a torn corner
    for dx, dy in ((0, 0), (0, 1), (0, 2), (0, 3), (1, 1), (2, 2), (3, 1), (4, 0), (4, 1), (4, 2), (4, 3)):   # M
        c.px(x + 2 + dx, y + 2 + dy, "8")
    c.rect(x + 7, y + 2, x + 9, y + 5, "8")              # O
    c.px(x + 8, y + 3, "4")
    c.px(x + 8, y + 4, "4")
    c.rect(x + 11, y + 2, x + 11, y + 5, "8")            # D, squeezed
    c.pts("8", (x + 12, y + 3), (x + 12, y + 4))


def _toy_hammer(c: Canvas, x: int, y: int) -> None:
    """The toy ban hammer over his shoulder: a gold handle and an orange head with a gold squeaker."""
    c.line(x, y, x + 9, y + 18, "a")
    c.line(x + 1, y, x + 10, y + 18, "a")
    c.rect(x - 7, y - 7, x + 7, y + 2, "9")
    c.rect(x - 6, y - 6, x + 6, y - 5, "a")              # the light top edge
    c.rect(x - 1, y - 3, x + 1, y - 1, "4")              # the squeaker


def _fake_battle(lift: int, hurt: bool) -> list[str]:
    c = Canvas(64, 64)
    cx = 28 + (-3 if hurt else 0)
    _hooded(c, cx, lift, "crossed" if hurt else "open")
    _badge(c, cx - 9 + (2 if hurt else 0), 35 - lift + (1 if hurt else 0))
    _toy_hammer(c, cx + 18 + (3 if hurt else 0), 18 - lift + (4 if hurt else 0))
    c.rect(cx + 12, 37 - lift, cx + 16, 41 - lift, "f")  # the hand on the handle
    c.outline("0")
    return c.rows()


mod_fake = Asset("mod_fake", {"idle": [_fake_battle(0, False), _fake_battle(1, False)], "hurt": [_fake_battle(0, True)]})


# ---- Grindvakten, boss 5 ----

def _grind(pose: str, lift: int = 0) -> list[str]:
    """Grindvakten in battle: helmet, face, jacket, crossed arms, the tiny gate in front and the huge monitor at his right. Colours: 0 ink,
    3 mist, 2 steel, 6 sand, 9 orange, 1 dusk, c lime, 4 paper, 8 red, 7 maroon."""
    c = Canvas(64, 64)
    b = -lift
    tilt = 2 if pose == "dazed" else 0
    hx = 22 + (-2 if pose == "hurt" else 0)
    # the huge monitor, on the right, behind him
    c.rect(36, 6, 62, 34, "2")
    c.rect(38, 8, 60, 32, "1")
    if pose == "telegraph":                              # the CAPTCHA: a red question mark
        c.rect(46, 12, 53, 13, "8")
        c.rect(52, 14, 53, 18, "8")
        c.rect(49, 19, 51, 20, "8")
        c.rect(49, 21, 50, 23, "8")
        c.rect(49, 26, 50, 27, "8")
    elif pose != "dazed":                                # the locked menu row: a lime list, one line struck through in red
        for i, w in enumerate((18, 12, 15, 9)):
            c.rect(41, 11 + i * 5, 41 + w, 12 + i * 5, "c")
        c.rect(40, 16, 59, 16, "8")
        if lift:
            c.rect(41, 31, 43, 31, "c")                  # the cursor blinks
    c.rect(48, 35, 52, 40, "2")                          # the stand
    c.rect(42, 41, 58, 43, "3")
    # the body: jacket, arms crossed, trousers
    c.poly([(hx - 15, 30 + b), (hx + 15, 30 + b), (hx + 17, 55), (hx - 17, 55)], "3")
    c.rect(hx - 13, 55, hx - 3, 61, "2")                 # the legs
    c.rect(hx + 3, 55, hx + 13, 61, "2")
    c.rect(hx - 14, 62, hx - 2, 63, "0")                 # the boots
    c.rect(hx + 2, 62, hx + 14, 63, "0")
    if pose == "telegraph":                              # one arm up, a finger raised at the screen
        c.rect(hx - 14, 39 + b, hx + 4, 44 + b, "3")
        c.rect(hx + 8, 22 + b, hx + 13, 38 + b, "3")
        c.rect(hx + 9, 17 + b, hx + 12, 22 + b, "6")
        c.rect(hx + 10, 13 + b, hx + 11, 17 + b, "6")
    else:                                                # arms crossed over the chest
        c.rect(hx - 14, 39 + b, hx + 14, 44 + b, "3")
        c.rect(hx - 12, 41 + b, hx + 12, 41 + b, "2")
        c.rect(hx - 16, 40 + b, hx - 13, 43 + b, "6")
        c.rect(hx + 13, 40 + b, hx + 16, 43 + b, "6")
    c.rect(hx + 4, 33 + b, hx + 9, 37 + b, "9")          # the orange badge
    c.rect(hx + 6, 34 + b, hx + 7, 36 + b, "4")
    # the head: sand face, stern brows, a frown
    c.ellipse(hx + tilt, 22 + b, 10, 9, "6")
    if pose == "dazed":
        c.rect(hx - 6 + tilt, 21 + b, hx - 3 + tilt, 21 + b, "0")
        c.rect(hx + 3 + tilt, 21 + b, hx + 6 + tilt, 21 + b, "0")
    elif pose == "hurt":
        c.line(hx - 6, 19 + b, hx - 3, 21 + b, "0")
        c.line(hx - 6, 22 + b, hx - 3, 21 + b, "0")
        c.line(hx + 6, 19 + b, hx + 3, 21 + b, "0")
        c.line(hx + 6, 22 + b, hx + 3, 21 + b, "0")
    else:
        c.rect(hx - 7, 18 + b, hx - 2, 18 + b, "0")      # the brows, down in the middle
        c.px(hx - 2, 19 + b, "0")
        c.rect(hx + 2, 18 + b, hx + 7, 18 + b, "0")
        c.px(hx + 2, 19 + b, "0")
        c.rect(hx - 5, 20 + b, hx - 4, 22 + b, "0")      # the eyes
        c.rect(hx + 4, 20 + b, hx + 5, 22 + b, "0")
    c.rect(hx - 3 + tilt, 26 + b, hx + 3 + tilt, 26 + b, "7")   # the mouth
    if pose == "telegraph":
        c.rect(hx - 3, 26 + b, hx + 3, 27 + b, "7")      # open: he asks
    # the helmet with its crest and its steel band
    c.poly([(hx - 14 + tilt, 17 + b), (hx + 14 + tilt, 17 + b), (hx + 9 + tilt, 6 + b), (hx - 9 + tilt, 6 + b)], "3")
    c.rect(hx - 15 + tilt, 15 + b, hx + 15 + tilt, 17 + b, "3")
    c.rect(hx - 12 + tilt, 12 + b, hx + 12 + tilt, 13 + b, "2")
    c.rect(hx - 2 + tilt * 2, 3 + b, hx + 2 + tilt * 2, 6 + b, "9")  # the crest, short of the top edge as the other bosses are
    # the tiny gate in front of his legs: two orange posts with knobs, two paper rails and paper pickets with ink between them
    c.rect(hx - 17, 48, hx + 16, 61, "0")
    for px_ in range(hx - 15, hx + 15, 4):
        c.rect(px_, 49, px_ + 1, 61, "4")
        c.px(px_, 48, "4")
    c.rect(hx - 17, 51, hx + 16, 51, "4")
    c.rect(hx - 17, 57, hx + 16, 57, "4")
    for gx in (hx - 19, hx + 16):
        c.rect(gx, 46, gx + 2, 62, "9")
        c.rect(gx, 44, gx + 2, 45, "9")
    c.outline("0")
    return c.rows()


boss_gate_battle = Asset("boss_gate_battle", {
    "idle": [_grind("idle"), _grind("idle", 1)],
    "telegraph": [_grind("telegraph")],
    "dazed": [_grind("dazed")],
    "hurt": [_grind("hurt")],
})

ASSETS = [ov_fake_mod, grindskarm, mod_fake, boss_gate_battle]
