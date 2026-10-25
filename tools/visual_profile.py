#!/usr/bin/env python3
"""Draws the one-page visual profile, docs/VISUAL-PROFILE.png, from the game's own PNGs and engine shots.

The page is the settled look of 1.0 on one sheet: the frame (view, light, scale), the palette, the seven towns outside and
in, the people at 16x24 and in battle, the game in play, the type and UI parts, and a row of do and don't. It is drawn in the
game's palette with its own font and frames, 960 px wide and scaled 2x with no filtering, so it keeps the rules it shows;
the script fails if a colour outside the palette reaches the page. The words are the short form of docs/ART-BIBLE.md, which
stays the source of truth; docs/VISUAL-PROFILE.md carries them as text.

  python3 tools/visual_profile.py [--shots build/visual-profile] [--out docs/VISUAL-PROFILE.png]

--shots is the folder tools/visual_profile.sh fills (map.png from shoot_map.gd, rooms/ from shoot_room.gd, title.png,
talk.png and battle_menu.png from shoot_profile.gd). Run that script after an art change instead of editing the PNG.
Needs Pillow only.
"""
import argparse
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))
from forge_art import pix  # noqa: E402
from forge_art.font import ORDER  # noqa: E402

W = 960          # the page's width in game pixels; the PNG is SCALE times that
SCALE = 2
MARGIN = 16
GAP = 10         # between two sections
PAD = 10         # inside a section's frame
BODY_W = W - 2 * MARGIN - 2 * PAD
CELL = 8         # the font's cell: 8x8, 5 px wide glyphs, monospace (ART-BIBLE section 6)
LINE = 10        # the font's line pitch
TITLE_H = 2 * CELL + 8   # a section's number and title at 2x and the space under them

ASSETS = ROOT / "assets"
HEX = pix.PALETTE
NAMES = {digit: name for name, digit in pix.KEY.items()}


def rgb(key: str) -> tuple[int, int, int, int]:
    """A palette colour by its name (`gold`) or its digit (`a`)."""
    h = HEX[pix.KEY.get(key, key)]
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255


INK, DUSK, STEEL, MIST, PAPER, GOLD = (rgb(k) for k in ("ink", "dusk", "steel", "mist", "paper", "gold"))

# The seven towns: the name on the page, its look (ART-BIBLE 12.9, "The outdoor map"), the crop of map.png that shows its
# sign, a house front and its ground (its top left in px), and the thread and the crop that show its inside.
TOWNS = [
    ("Startsidan", "white hologram city", (560, 776), ("S1", 192, 2)),
    ("Marknad", "neon night market", (56, 776), ("M1", 184, 2)),
    ("Fyndtrådar", "space station port", (1064, 776), ("F1", 168, 2)),
    ("Stationära", "data city of beige towers", (360, 392), ("D1", 192, 2)),
    ("Grafikkort", "dark industrial station", (1040, 392), ("G1", 176, 2)),
    ("Kylning", "ice moon colony", (648, 24), ("K1", 176, 2)),
    ("Övriga ämnen", "violet neon grid", (56, 24), ("O1", 184, 2)),
]
TOWN_W, TOWN_GAP = 126, 4
MAP_H, ROOM_H = 96, 112

# The overworld cast at 16x24 in three groups of six, each on a floor of the game (a thread, and an empty tile of it):
# Swec-gubben first and the Moderator last (assets/characters).
CAST = ["player_swec_ov_idle_d"] + [f"npc_{n}_idle" for n in (
    "stammisen", "grindvakten", "overklockaren", "unet", "webhallon", "eljatten", "inkomplett", "netoffnet",
    "regelvakten", "nyamedlemmen", "buggjagaren", "kopesokaren", "kvittomannen", "chassifragaren", "kortagaren",
    "pastamannen")] + ["npc_ov_moderator_walk_d"]
FLOORS = [("S1", (8, 7), "mist", "on Startsidan's paper"), ("D1", (8, 7), "ink", "on Stationära's board"),
          ("O1", (9, 7), "ink", "on Övriga's grid")]
# The battle line: Swec-gubben, the eight foes and the four bosses, idle frame 1 (assets/characters, assets/foes).
FOES = ["troll_bait", "troll_pedant", "troll_whiner", "bot_spam", "bot_scalper", "fan_intal", "fan_amdo", "fan_nvidja",
        "boss_beige", "boss_gpu", "boss_psu", "boss_troll"]

RAMPS = [
    ("neutral", "ink dusk slate steel pewter mist cloud paper"),
    ("wood", "walnut brown oak sand cream"),
    ("brick", "maroon rust orange"),
    ("brass", "brown ochre gold"),
    ("green", "pine forest leaf lime"),
    ("teal", "pine teal aqua ice"),
    ("blue", "navy azure sky ice"),
    ("violet", "plum violet lilac"),
]
SPEAKS = [("hazard", "orange red maroon"), ("reward", "gold lime"), ("info", "sky navy"), ("text", "paper mist")]


class Font:
    """The game's bitmap font: white glyphs tinted to one palette colour a call, as the game does."""

    def __init__(self) -> None:
        sheet = Image.open(ASSETS / "ui" / "font_main.png").convert("RGBA")
        self.masks = {}
        for i, ch in enumerate(ORDER):
            x, y = (i % 16) * CELL, (i // 16) * CELL
            self.masks[ch] = sheet.crop((x, y, x + CELL, y + CELL)).getchannel("A")

    def draw(self, page: Image.Image, x: int, y: int, text: str, colour=PAPER, k: int = 1) -> int:
        """Writes `text` at (x, y), each glyph k times its size; returns the width."""
        solid = Image.new("RGBA", (CELL * k, CELL * k), colour)
        for i, ch in enumerate(text):
            if ch not in self.masks:
                raise SystemExit(f"the game's font has no glyph for {ch!r} (in {text!r})")
            mask = self.masks[ch] if k == 1 else self.masks[ch].resize((CELL * k, CELL * k), Image.NEAREST)
            page.paste(solid, (x + i * CELL * k, y), mask)
        return len(text) * CELL * k

    @staticmethod
    def wrap(text: str, width: int) -> list[str]:
        cols, lines, line = width // CELL, [], ""
        for word in text.split():
            if line and len(line) + 1 + len(word) > cols:
                lines.append(line)
                line = word
            else:
                line = f"{line} {word}" if line else word
        return lines + [line] if line else lines

    def para(self, page: Image.Image, x: int, y: int, text: str, width: int, colour=PAPER) -> int:
        """Writes `text` wrapped to `width` px; returns the y under it."""
        for line in self.wrap(text, width):
            self.draw(page, x, y, line, colour)
            y += LINE
        return y

    def bullets(self, page: Image.Image, x: int, y: int, items: list[str], width: int, mark="-", colour=PAPER,
                mark_colour=GOLD) -> int:
        """A list, each item a paragraph after a mark; returns the y under it."""
        for item in items:
            self.draw(page, x, y, mark, mark_colour)
            y = self.para(page, x + 2 * CELL, y, item, width - 2 * CELL, colour) + 3
        return y

    @classmethod
    def bullets_h(cls, items: list[str], width: int) -> int:
        return sum(len(cls.wrap(item, width - 2 * CELL)) * LINE + 3 for item in items)


def load(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def frame0(path: Path, w: int) -> Image.Image:
    """The first frame of a horizontal strip whose frames are `w` wide."""
    im = load(path)
    return im.crop((0, 0, w, im.height))


def zoom(im: Image.Image, k: int) -> Image.Image:
    return im.resize((im.width * k, im.height * k), Image.NEAREST) if k != 1 else im


def nine(page: Image.Image, x: int, y: int, w: int, h: int, name="dialogue_box") -> None:
    """The game's 24x24 nine-slice frame (8 px corners), its edges and middle tiled, never stretched."""
    src, c = load(ASSETS / "ui" / f"spr_ui_{name}_nine.png"), 8
    for ty in range(0, h, c):
        for tx in range(0, w, c):
            sx = 0 if tx == 0 else (16 if tx + c >= w else 8)
            sy = 0 if ty == 0 else (16 if ty + c >= h else 8)
            px, py = (w - c if sx == 16 else tx), (h - c if sy == 16 else ty)
            page.alpha_composite(src.crop((sx, sy, sx + c, sy + c)), (x + px, y + py))


def _span(hx: int, hy: int, row: int) -> int:
    return round(hx * (1.0 - (row / (hy + 0.5)) ** 2) ** 0.5) if abs(row) <= hy else -1


def oval_battle(ex=24, ey=4) -> Image.Image:
    """GroundShadow.oval: the ink oval under a pair of feet in battle, solid inside and checkered at its rim."""
    im = Image.new("RGBA", (ex * 2 + 1, ey * 2 + 1), (0, 0, 0, 0))
    for row in range(-ey, ey + 1):
        out, inner = _span(ex, ey, row), _span(ex - 4, ey - 2, row)
        for col in range(-out, out + 1):
            if (abs(row) <= ey - 2 and abs(col) <= inner) or (col + row) % 2 == 0:
                im.putpixel((col + ex, row + ey), INK)
    return im


def oval_cast(shade, hx=6, hy=2) -> Image.Image:
    """CastShadow.oval: the solid oval under a character on the overworld, in the shade of its floor."""
    im = Image.new("RGBA", (hx * 2 + 1, hy * 2 + 1), (0, 0, 0, 0))
    for row in range(-hy, hy + 1):
        s = _span(hx, hy, row)
        for col in range(-s, s + 1):
            im.putpixel((hx + col, hy + row), shade)
    return im


class Page:
    def __init__(self, shots: Path) -> None:
        self.shots = shots
        self.im = Image.new("RGBA", (W, 4000), INK)
        self.font = Font()
        self.y = MARGIN

    def shot(self, name: str) -> Image.Image:
        path = self.shots / name
        if not path.exists():
            raise SystemExit(f"missing shot {path}: run tools/visual_profile.sh")
        return load(path)

    def put(self, im: Image.Image, x: int, y: int) -> None:
        self.im.alpha_composite(im, (x, y))

    def chip(self, x: int, y: int, w: int, h: int, key: str) -> None:
        """A swatch with a 1 px ink rim, so dusk and the other dark colours show on the dusk frame."""
        self.im.paste(INK, (x - 1, y - 1, x + w + 1, y + h + 1))
        self.im.paste(rgb(key), (x, y, x + w, y + h))

    def section(self, number: int, title: str, body_h: int) -> tuple[int, int]:
        """A section in the game's dialogue frame: its number and title in gold at 2x over a body of `body_h`; returns the
        body's top left."""
        nine(self.im, MARGIN, self.y, W - 2 * MARGIN, PAD + TITLE_H + body_h + PAD)
        self.font.draw(self.im, MARGIN + PAD, self.y + PAD, f"{number} {title.upper()}", GOLD, 2)
        top = (MARGIN + PAD, self.y + PAD + TITLE_H)
        self.y += PAD + TITLE_H + body_h + PAD + GAP
        return top

    # ---- the parts of the page, top to bottom ----

    def header(self) -> None:
        f = self.font
        logo = zoom(load(ASSETS / "ui" / "spr_ui_title_logo_logo.png"), 2)
        self.put(logo, MARGIN, self.y)
        x = MARGIN + logo.width + 24
        f.draw(self.im, x, self.y + 4, "VISUAL PROFILE", GOLD, 2)
        f.draw(self.im, x, self.y + 26, "SweClockers the Game – the look of 1.0 – 24 Oct 2026", MIST)
        f.para(self.im, x, self.y + 42, "The forum as a sci-fi pixel world. Each section of the forum is a town with a look of "
               "its own, each thread a room inside it that wears the same look, and one cast of people walks all of them. "
               "Coherence comes first: the 8-bit look is a style, not a limit.", W - MARGIN - x)
        self.y += logo.height + GAP

    def the_frame(self) -> None:
        f, k = self.font, 3
        cx, cy, cw, ch = 160, 2, 160, 96  # D1, the data city's first thread: cols 10 to 19 and rows 0 to 5, right of the HUD
        top_x, top_y = self.section(1, "The frame", ch * k)
        fig = zoom(self.shot("rooms/D1_12_4.png").crop((cx, cy, cx + cw, cy + ch)), k)
        self.put(fig, top_x, top_y)
        for ty in range(16, ch, 16):  # the 16 px grid, as small crosses on the tile corners so the art stays clear
            for tx in range(16, cw, 16):
                px, py = top_x + tx * k, top_y + ty * k
                for d in range(-2, 3):
                    self.im.putpixel((px + d, py), MIST)
                    self.im.putpixel((px, py + d), MIST)
        # numbered marks: (number, x, y) in px of the crop
        for n, mx, my in [(1, 104, 3), (2, 146, 40), (3, 96, 50), (4, 50, 58), (5, 20, 74), (6, 129, 22)]:
            nine(self.im, top_x + mx * k, top_y + my * k, 24, 24, "battle_menu")
            f.draw(self.im, top_x + mx * k + 8, top_y + my * k + 8, str(n), GOLD)
        x = top_x + fig.width + 14
        width = MARGIN + PAD + BODY_W - x
        y = top_y
        for n, text in enumerate([
            "The north wall's face: the forum hangs here (screens, pinned threads, a clock, a framed post).",
            "The wall's top: the town's material seen from above, a lit lip on the open side.",
            "Furniture at the people's scale on a block of wall tiles, its feet on the block's last rows.",
            "People are 16x24: feet on the tile's bottom row, the head over the tile above.",
            "Shadows are the engine's, never drawn: a silhouette 1 px right and 2 down, an oval under the feet.",
            "Interactables are things too: the news board, the coffee pod, the help post, the signs.",
        ], 1):
            f.draw(self.im, x, y, str(n), GOLD)
            y = f.para(self.im, x + 2 * CELL, y, text, width - 2 * CELL) + 3
        y += 5
        f.draw(self.im, x, y, "EVERYWHERE", GOLD)
        f.bullets(self.im, x, y + LINE + 3, [
            "320x180 at a whole-number scale, 16x16 tiles, a 3/4 view from the south.",
            "Light from the top left, a 1 px ink outline, at most 3 tones a material and one highlight.",
            "No anti-aliasing, blending, alpha fades or dither in a sprite or a tile.",
            "A quiet floor: no icons, litter or worn paths, and no rugs for now.",
        ], width)

    def palette(self) -> None:
        f = self.font
        sw, gap = 54, (BODY_W - 16 * 54) // 15
        budgets = "tile 5 - furniture, interactable, map cell 8 - 16x16 sprite 4 - 16x24 person 6 - 64x64 battle 8 to 10"
        ramps_h = 4 * 14
        top_x, top_y = self.section(2, "The palette", 2 * (LINE + 2 + 44) + 4 + LINE + 2 + ramps_h + 6 + 2 * LINE)
        y = top_y
        for label, keys, note in (("THE 16", "0123456789abcdef", "for everything: people, items, battle sprites, UI, the world"),
                                  ("MID-TONES", "ghijklmnopqrstuv", "for the world only: tiles, furniture, interactables, the map")):
            w = f.draw(self.im, top_x, y, label, GOLD)
            f.draw(self.im, top_x + w + CELL, y, note, MIST)
            y += LINE + 2
            for i, key in enumerate(keys):
                x = top_x + i * (sw + gap)
                self.chip(x, y, sw, 18, key)
                f.draw(self.im, x + 3, y + 5, key, INK if sum(rgb(key)[:3]) > 380 else PAPER)
                f.draw(self.im, x, y + 21, NAMES[key], PAPER)
                f.draw(self.im, x, y + 31, HEX[key], MIST)
            y += 44
        y += 4
        col_w = BODY_W // 2
        f.draw(self.im, top_x, y, "RAMPS, SHADE TO LIGHT", GOLD)
        f.draw(self.im, top_x + col_w, y, "COLOUR SPEAKS", GOLD)
        y += LINE + 2

        def chips(x: int, ry: int, keys: str) -> None:
            for j, key in enumerate(keys.split()):
                self.chip(x + j * 14, ry, 12, 10, key)

        for i, (name, keys) in enumerate(RAMPS):
            rx, ry = top_x + (i // 4) * (col_w // 2), y + (i % 4) * 14
            f.draw(self.im, rx, ry + 1, name, MIST)
            chips(rx + 8 * CELL, ry, keys)
        x = top_x + col_w
        for i, (name, keys) in enumerate(SPEAKS):
            f.draw(self.im, x, y + i * 14 + 1, name, MIST)
            chips(x + 7 * CELL, y + i * 14, keys)
        cx = x + 7 * CELL + 3 * 14 + 14
        f.para(self.im, cx, y + 1, "A camp is a colour and a shape, never a hue alone:", MARGIN + PAD + BODY_W - cx)
        for j, (chip, name) in enumerate((("chip_intal", "Intal"), ("chip_amdo", "AMDÖ"), ("chip_nvidja", "Nvidja"))):
            ix = cx + j * 100
            self.put(zoom(load(ASSETS / "items" / f"spr_item_{chip}_icon.png"), 2), ix, y + 24)
            f.draw(self.im, ix + 38, y + 36, name, PAPER)
        y += ramps_h + 6
        w = f.draw(self.im, top_x, y, "BUDGETS, INK COUNTED", GOLD)
        f.para(self.im, top_x + w + CELL, y, budgets, BODY_W - w - CELL)

    def towns(self) -> None:
        f = self.font
        note = ("Top: the town on the map, with its sign, a house front, its ground and the shared data lane. Below: its first "
                "thread, which wears the town's look. Between the towns run server-rack walls, one data lane and cable tangles.")
        note_h = len(f.wrap(note, BODY_W)) * LINE
        top_x, top_y = self.section(3, "Seven towns, outside and in", 3 * LINE + 4 + MAP_H + 4 + ROOM_H + 8 + note_h)
        world = self.shot("map.png")
        for i, (name, look, (mx, my), (room, rx, ry)) in enumerate(TOWNS):
            x, y = top_x + i * (TOWN_W + TOWN_GAP), top_y
            f.draw(self.im, x, y, name, GOLD)
            for j, line in enumerate(f.wrap(look, TOWN_W)):
                f.draw(self.im, x, y + (j + 1) * LINE, line, MIST)
            y += 3 * LINE + 4
            self.put(world.crop((mx, my, mx + TOWN_W, my + MAP_H)), x, y)
            y += MAP_H + 4
            self.put(self.shot(f"rooms/{room}.png").crop((rx, ry, rx + TOWN_W, ry + ROOM_H)), x, y)
        f.para(self.im, top_x, top_y + 3 * LINE + 4 + MAP_H + 4 + ROOM_H + 8, note, BODY_W, MIST)

    def people(self) -> None:
        f = self.font
        half = (BODY_W - 16) // 2
        rules_l = [
            "Overworld, 16x24: six colours with ink, from the 16. A tall chibi: head 9 to 10 rows, body 8, legs 6.",
            "One strong hue on the hair or hat and the top, never the trousers (steel or brown, ink shoes).",
            "Eyes are two 1x2 ink dots; brows and mouth carry the mood. No shade tone on NPC clothes.",
        ]
        rules_r = [
            "Battle, 64x64: Leonardo art snapped to the 16, then a hand pass. Eight to ten colours.",
            "Swec-gubben in three-quarter view faces right, lower left; foes face left, upper right.",
            "Flat cartoon shading with a 1 px ink outline. The ink oval under the feet is code.",
            "Open: a shaded battle Swec, and batch 6 (Besserwissern, Gnällspiken, Skalpbotten).",
        ]
        rules_h = max(f.bullets_h(rules_l, half), f.bullets_h(rules_r, half))
        band_h, line_h = 64, 76
        top_x, top_y = self.section(4, "People", band_h + 4 + LINE + 8 + line_h + 8 + rules_h)
        # the overworld cast at 2x, six on each of three floors, each over the oval the engine draws there
        band_w = (BODY_W - 2 * 10) // 3
        tiles = band_w // 32
        for b, (room, (col, row), shade, caption) in enumerate(FLOORS):
            bx = top_x + b * (band_w + 10)
            tile = zoom(self.shot(f"rooms/{room}.png").crop((col * 16, 2 + row * 16, col * 16 + 16, 2 + row * 16 + 16)), 2)
            for tx in range(tiles):
                for ty in range(2):
                    self.put(tile, bx + tx * 32, top_y + ty * 32)
            step = tiles * 32 // 6
            for i, sprite in enumerate(CAST[b * 6:(b + 1) * 6]):
                x = bx + i * step + (step - 32) // 2
                fr = zoom(frame0(ASSETS / "characters" / f"spr_{sprite}.png", 16), 2)
                oval = zoom(oval_cast(rgb(shade)), 2)
                feet = top_y + 58  # the bottom row of the frame, 3 px over the tile's foot at 1x as in the engine
                self.put(oval, x + 16 - oval.width // 2 + 1, feet - 6 - oval.height // 2 + 1)
                self.put(fr, x, feet - fr.height)
            f.draw(self.im, bx, top_y + band_h + 4, caption, MIST)
        y = top_y + band_h + 4 + LINE + 8
        # the battle line at 1x over its ink oval
        oval = oval_battle()
        sprites = [frame0(ASSETS / "characters" / "spr_player_swec_battle_idle.png", 64)]
        sprites += [frame0(ASSETS / "foes" / f"spr_enemy_{foe}_idle.png", 64) for foe in FOES]
        step = (BODY_W - 64) // (len(sprites) - 1)
        for i, fr in enumerate(sprites):
            x = top_x + i * step
            box = fr.getbbox()
            feet = y + line_h - 6
            self.put(oval, x + (box[0] + box[2]) // 2 - oval.width // 2, feet - oval.height // 2)
            self.put(fr, x, feet - box[3])
        y += line_h + 8
        f.bullets(self.im, top_x, y, rules_l, half)
        f.bullets(self.im, top_x + half + 16, y, rules_r, half)

    def in_play(self) -> None:
        f = self.font
        sw = 296
        gap = (BODY_W - 3 * sw) // 2
        top_x, top_y = self.section(5, "In play", 180 + 4 + LINE)
        for i, (name, caption) in enumerate((("title.png", "Title: painted backdrop and logo"),
                                             ("talk.png", "A talk in a thread: the dialogue box"),
                                             ("battle_menu.png", "Battle: plates, menu, backdrop"))):
            x = top_x + i * (sw + gap)
            self.put(self.shot(name).crop((12, 0, 12 + sw, 180)), x, top_y)
            f.draw(self.im, x, top_y + 184, caption, MIST)

    def ui(self) -> None:
        f = self.font
        rx = MARGIN + PAD + 480
        rules = [
            "Text is paper on dusk, secondary text mist, a highlight gold.",
            "The dialogue box holds 36 columns and 3 lines and waits for A.",
            "Frames are the game's nine-slice: ink, a steel rim, a mist edge, dusk inside, in steps of 8.",
            "All the player reads is Swedish. No words in a sprite but the title logo.",
        ]
        width = MARGIN + PAD + BODY_W - rx
        top_x, top_y = self.section(6, "Type and UI", max(3 * 20 + LINE + 6 + 40, f.bullets_h(rules, width)))
        x, y = top_x, top_y
        for line in ("ABCDEFGHIJKLMNOPQRSTUVWXYZÅÄÖ", "abcdefghijklmnopqrstuvwxyzåäö", "0123456789 .,:!?–…»«×↑↓←→"):
            f.draw(self.im, x, y, line, PAPER, 2)
            y += 20
        f.draw(self.im, x, y, "8x8 cells, 5 px glyphs, monospace, a 10 px line", MIST)
        y += LINE + 6
        nine(self.im, x, y, 104, 40)
        f.draw(self.im, x + 10, y + 10, "Stammisen", GOLD)
        f.draw(self.im, x + 10, y + 22, "Hej igen.", PAPER)
        nine(self.im, x + 112, y, 120, 40, "battle_menu")
        self.put(load(ASSETS / "ui" / "spr_ui_cursor_idle.png").crop((0, 0, 8, 8)), x + 120, y + 10)
        f.draw(self.im, x + 130, y + 10, "Argumentera", PAPER)
        f.draw(self.im, x + 130, y + 22, "Prylar", PAPER)
        ix = x + 240
        for icon in ("like_likes_coin_icon", "award_toppklass_icon", "award_utmarkt_icon", "award_bra_produkt_icon",
                     "award_missar_malet_icon", "award_undvik_icon"):
            self.put(zoom(load(ASSETS / "items" / f"spr_{icon}.png"), 2), ix, y)
            ix += 36
        f.draw(self.im, x + 240, y + 34, "Likes and the five Awards", MIST)
        f.bullets(self.im, rx, top_y, rules, width)

    def do_dont(self) -> None:
        f = self.font
        iw, ih = 216, 104
        rx = MARGIN + PAD + 2 * (iw + 8) + 8
        width = MARGIN + PAD + BODY_W - rx
        do = ["Draw our own shapes; real brands only as parody names (Intal, AMDÖ, Nvidja, GrillForce, Unet, Webhallon)."]
        dont = ["Trace, sample or ship the paid pack: it is a mood board only.",
                "Show the SweClockers mascot, Likes icon or Awards, or a real logo.",
                "Put a mid-tone on a person, an item, a battle sprite or the UI."]
        text_h = f.bullets_h(do, width) + 2 + f.bullets_h(dont, width)
        top_x, top_y = self.section(7, "Do and don't", max(ih + 4 + LINE, text_h))
        # O1 now and before the physical forum, below the HUD: the floor is what they show
        self.put(self.shot("rooms/O1.png").crop((48, 26, 48 + iw, 26 + ih)), top_x, top_y)
        f.draw(self.im, top_x, top_y + ih + 4, "+ things on a quiet floor", GOLD)
        self.put(self.before_o1().crop((48, 24, 48 + iw, 24 + ih)), top_x + iw + 8, top_y)
        f.draw(self.im, top_x + iw + 8, top_y + ih + 4, "× icons and litter on it", MIST)
        y = f.bullets(self.im, rx, top_y, do, width, "+")
        f.bullets(self.im, rx, y + 2, dont, width, "×", MIST, MIST)

    @staticmethod
    def before_o1() -> Image.Image:
        """O1 before the physical forum of 23 Oct, from the before and after sheet in docs/screenshots (2x there)."""
        sheet = load(ROOT / "docs" / "screenshots" / "physical-forum" / "ovriga-before-after.png")
        return sheet.crop((8, 60, 8 + 640, 60 + 352)).resize((320, 176), Image.NEAREST)

    def footer(self) -> None:
        self.y = self.font.para(self.im, MARGIN, self.y, "Source of truth: docs/ART-BIBLE.md (sections 1, 2, 11 and 12) and "
                                "docs/VISUAL-PROFILE.md. Drawn by tools/visual_profile.sh from the game's own PNGs and engine "
                                "shots; re-run it after an art change.", W - 2 * MARGIN, MIST) + MARGIN - 2

    def render(self) -> Image.Image:
        for part in (self.header, self.the_frame, self.palette, self.towns, self.people, self.in_play, self.ui,
                     self.do_dont, self.footer):
            part()
        return zoom(self.im.crop((0, 0, W, self.y)).convert("RGB"), SCALE)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--shots", default=str(ROOT / "build" / "visual-profile"), help="the engine shots (tools/visual_profile.sh)")
    ap.add_argument("--out", default=str(ROOT / "docs" / "VISUAL-PROFILE.png"))
    args = ap.parse_args()
    page = Page(Path(args.shots)).render()
    used = {"%02x%02x%02x" % c for _, c in page.getcolors(1 << 16)}
    stray = sorted(used - set(HEX.values()))
    if stray:
        raise SystemExit(f"the page has {len(stray)} colours outside the palette, such as {stray[:6]}")
    # an indexed PNG of the 32 colours: every pixel is already one of them, so nothing is dithered or moved
    pal = Image.new("P", (1, 1))
    pal.putpalette([int(h[i:i + 2], 16) for h in HEX.values() for i in (0, 2, 4)])
    page.quantize(palette=pal, dither=Image.Dither.NONE).save(args.out, optimize=True)
    print(f"wrote {args.out} ({page.width}x{page.height}, {len(used)} palette colours)")


if __name__ == "__main__":
    main()
