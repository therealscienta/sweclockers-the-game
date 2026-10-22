"""Painted sprites: art that came from an AI image (tools/leonardo_clean.py) and was touched up by hand.

The committed PNG under assets/ is the source, not a render of a grid in this folder. The forge reads each one back as
frames, so it checks the file's size, palette, alpha and colour budget like a drawn sprite's, and never writes it
(`forge.py --check` fails when a file breaks the rules instead of when it differs from a render).

`IDS` lists the data/assets.csv rows that are painted. Such a row must have no grid in the other forge_art modules.
Needs Pillow only.
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

from forge_art import pix

IDS: tuple[str, ...] = (
    "battle_forum",
    "battle_stationara",
    "battle_hardware",
    "battle_ovriga",
    "title_screen",
    "swec_ov",
    "stammisen",
    "unet",
    "webhallon",
    "eljatten",
    "inkomplett",
    "netoffnet",
    "grindvakten",
    "overklockaren",
    "swec_battle",
    "troll_bait",
    "troll_pedant",
    "bot_spam",
    "fan_intal",
    "fan_amdo",
    "troll_whiner",
    "bot_scalper",
    "fan_nvidja",
    "boss_beige_battle",
    "boss_gpu_battle",
    "boss_psu_battle",
    "boss_troll_battle",
)

_BY_RGB = {tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)): d for d, h in pix.PALETTE.items()}


def read_strip(path: Path, w: int, h: int, n: int) -> tuple[list[pix.Frame], list[str]]:
    """The `n` frames of `w` x `h` in a strip PNG, and what is wrong with the file (empty when nothing is)."""
    if not path.is_file():
        return [], [f"{path}: missing (a painted sprite's PNG is its source)"]
    im = Image.open(path).convert("RGBA")
    if im.size != (w * n, h):
        return [], [f"{path.name}: {im.width}x{im.height}, expected {w * n}x{h} ({n} frame(s) of {w}x{h})"]
    px, bad, frames = im.load(), [], []
    for k in range(n):
        rows = []
        for y in range(h):
            row = ""
            for x in range(k * w, (k + 1) * w):
                r, g, b, a = px[x, y]
                if a == 0:
                    row += "."
                elif a != 255:
                    row += "."
                    bad.append(f"{path.name}: partial alpha {a} at {x},{y}")
                elif (r, g, b) in _BY_RGB:
                    row += _BY_RGB[(r, g, b)]
                else:
                    row += "."
                    bad.append(f"{path.name}: #{r:02x}{g:02x}{b:02x} at {x},{y} is not in the palette")
            rows.append(row)
        frames.append(rows)
    return frames, bad[:5] + ([f"{path.name}: ... and {len(bad) - 5} more"] if len(bad) > 5 else [])
