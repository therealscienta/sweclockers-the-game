#!/usr/bin/env python3
"""Hand pass on a painted battle backdrop: take the busy parts out of the places the fighters and the gap between them cover.

  git show c4b426b:assets/backdrops/bg_battle_hardware.png > /tmp/hardware_painted.png
  python3 tools/backdrop_calm.py hardware /tmp/hardware_painted.png assets/backdrops/bg_battle_hardware.png

Run it on the painted PNG, not on its own output: a pass wipes the colours it lists inside its boxes, and a second run
would wipe the wall details its first run left. The painted PNG is still the source (`forge_art/painted.py`); this
script is the record of what was done to it after `leonardo_clean.py backdrop` (the Övriga pass in the hand-over of
the backdrops job did the same with four cloned boxes).

`erase` gives every pixel of the listed colours inside a box the colour of the nearest pixel outside the list, searched
in steps of two so that a pixel keeps its place in the 2x2 Bayer dither: the wall closes over a pipe as if the pipe had
never been drawn. The boxes are in the 320x180 picture. The fighters stand at `Battle.ENEMY_POS` and `PLAYER_POS` (64x64
cells), the plates cover (4,4)-(148,50) and (172,66)-(316,112), so what stays visible is the top right, the left middle
and the gap between the two fighters, and that gap is where the eye goes.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

INK, NAVY, STEEL, MIST, PAPER = (20, 18, 31), (43, 45, 74), (90, 97, 130), (169, 180, 207), (241, 239, 230)
MAROON, ORANGE = (125, 31, 58), (240, 138, 36)

# name -> list of (box x0,y0,x1,y1, colours to wipe). The pipes of the hardware backdrop ran in a loop round the mascot,
# dropped down the gap between the fighters and ended in a white glowing beam at the mascot's plate; the radiator's white
# band ran behind the boss's head. The fans on the left and the cyan coolant tubes on the right stay: they frame the
# picture and sit at its edges.
PASSES: dict[str, list[tuple[tuple[int, int, int, int], list[tuple[int, int, int]]]]] = {
    "hardware": [
        ((28, 44, 125, 128), [ORANGE, MAROON]),          # the loop behind and below the mascot
        ((104, 44, 210, 58), [ORANGE, MAROON]),          # the run from the radiator, and the drop down the gap
        ((120, 84, 285, 99), [ORANGE, MAROON, PAPER]),   # the glowing beam
        ((180, 30, 206, 56), [ORANGE, MAROON]),          # the two feeds under the radiator
        ((160, 2, 272, 36), [PAPER, MIST, STEEL, MAROON, ORANGE]),  # the radiator behind the boss's head
        ((48, 90, 90, 99), [MIST, STEEL]),               # a pale rail that ran across the mascot's shins
    ],
}


def erase(a: np.ndarray, box: tuple[int, int, int, int], colours: list[tuple[int, int, int]], reach: int = 60) -> None:
    x0, y0, x1, y1 = box
    h, w, _ = a.shape
    src = a.copy()
    bad = np.zeros((h, w), bool)
    for c in colours:
        bad |= (src == np.array(c)).all(axis=2)
    inside = np.zeros((h, w), bool)
    inside[y0:y1, x0:x1] = True
    bad &= inside
    for y, x in zip(*np.nonzero(bad)):
        for r in range(2, reach, 2):
            best = None
            for dy in range(-r, r + 1, 2):
                for dx in range(-r, r + 1, 2):
                    yy, xx = y + dy, x + dx
                    if max(abs(dx), abs(dy)) == r and 0 <= yy < h and 0 <= xx < w and not bad[yy, xx]:
                        d = dx * dx + dy * dy
                        if best is None or d < best[0]:
                            best = (d, yy, xx)
            if best:
                a[y, x] = src[best[1], best[2]]
                break
        else:
            a[y, x] = NAVY


def main() -> None:
    if len(sys.argv) != 4 or sys.argv[1] not in PASSES:
        sys.exit(__doc__)
    name, src, dst = sys.argv[1:]
    a = np.array(Image.open(src).convert("RGB"))
    for box, colours in PASSES[name]:
        erase(a, box, colours)
    Image.fromarray(a).convert("RGBA").save(dst, optimize=True)
    print(f"wrote {dst}: {len(set(map(tuple, a.reshape(-1, 3))))} colours")


if __name__ == "__main__":
    main()
