#!/usr/bin/env python3
"""Get a Leonardo picture ready for `leonardo_clean.py backdrop`: crop it to 16:9, lift its levels, and grow sky if needed.

The connector's Lucid Origin gives a 1024x576 JPEG, sometimes with black letterbox bars, and its mid tones sit darker than
a backdrop may (docs/ART-BIBLE.md section 1: steel or lighter). So the step before the shrink is:

  python3 tools/backdrop_prep.py raw/forum.jpg raw/forum_prep.png --crop 0,0,1024,576 --lift 0.6
  python3 tools/leonardo_clean.py backdrop raw/forum_prep.png --palette ink,dusk,steel,mist,paper,sky,navy --dither --out assets/backdrops/bg_battle_forum.png

`--crop x0,y0,x1,y1` takes a 16:9 window (or any window, with --sky-top to fill the missing height), `--lift` is a gamma
(below 1 brightens, above 1 darkens), `--contrast` stretches around mid grey, and `--sky-top PX` stacks PX source pixels
of flat sky (the colour of the crop's top rows) above the crop, with a few star dots, for a picture that came with bars.
`--veil x0,y0,x1,y1,alpha,feather` lays a soft ink patch behind text (art px of the 320x180 result).
`--ground PX --fade PX` darken the bottom into ink behind text (the lift is applied after, so it ends as ink).
Needs numpy and Pillow.
"""
import argparse
import random

import numpy as np
from PIL import Image

TARGET = 16 / 9


GROUND = (20, 18, 31)  # ink


def prep(im: Image.Image, crop=None, lift=1.0, contrast=1.0, sky_top=0, stars=0, ground=0, fade=0, veils=(), seed=7) -> Image.Image:
    im = im.convert("RGB")
    if crop:
        im = im.crop(crop)
    if sky_top:
        band = np.asarray(im.crop((0, 0, im.width, 12))).astype(float).mean(axis=(0, 1))
        top = Image.new("RGB", (im.width, sky_top), tuple(int(v) for v in band))
        rng = random.Random(seed)
        for _ in range(stars):
            x, y = rng.randrange(8, im.width - 8), rng.randrange(6, max(7, sky_top - 40))
            top.paste((241, 239, 230) if rng.random() < 0.4 else (169, 180, 207), (x, y, x + 3, y + 3))
        im2 = Image.new("RGB", (im.width, sky_top + im.height))
        im2.paste(top, (0, 0))
        im2.paste(im, (0, sky_top))
        im = im2
    a = np.asarray(im).astype(float) / 255.0
    if ground or fade:   # a dark foreground for text: solid at the bottom, a smooth ramp above it that the shrink turns into Bayer
        h = a.shape[0]
        y = np.arange(h)[:, None, None]
        t = np.clip((y - (h - ground - fade)) / max(fade, 1), 0, 1)
        a = a * (1 - t) + (np.array(GROUND) / 255.0) * t
    for x0, y0, x1, y1, alpha, feather in veils:   # a soft dark patch behind text, in 320x180 art px; the shrink dithers its edge
        k = a.shape[1] / 320.0
        yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
        dx = np.minimum(xx / k - x0, x1 - xx / k)
        dy = np.minimum(yy / k - y0, y1 - yy / k)
        t = np.clip(np.minimum(dx, dy) / max(feather, 1), 0, 1) * alpha
        a = a * (1 - t[..., None]) + (np.array(GROUND) / 255.0) * t[..., None]
    a = np.clip((a - 0.5) * contrast + 0.5, 0, 1) ** lift
    out = Image.fromarray((a * 255).round().astype(np.uint8), "RGB")
    if abs(out.width / out.height - TARGET) > 0.02:
        print(f"note: {out.width}x{out.height} is not 16:9, so the shrink will crop it (or use --fit stretch)")
    return out


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--crop", help="x0,y0,x1,y1 in source pixels")
    ap.add_argument("--lift", type=float, default=1.0)
    ap.add_argument("--contrast", type=float, default=1.0)
    ap.add_argument("--sky-top", type=int, default=0, help="source px of flat sky to stack above the crop")
    ap.add_argument("--stars", type=int, default=0, help="star dots scattered in that sky")
    ap.add_argument("--ground", type=int, default=0, help="source px of ink at the bottom, a dark foreground under the text")
    ap.add_argument("--fade", type=int, default=0, help="source px of ramp above that ground")
    ap.add_argument("--veil", action="append", default=[], metavar="X0,Y0,X1,Y1,ALPHA,FEATHER",
                    help="a dark patch behind text, in 320x180 art px (repeatable)")
    a = ap.parse_args()
    crop = tuple(int(v) for v in a.crop.split(",")) if a.crop else None
    prep(Image.open(a.src), crop, a.lift, a.contrast, a.sky_top, a.stars, a.ground, a.fade,
         [tuple(float(v) for v in t.split(",")) for t in a.veil]).save(a.dst)


if __name__ == "__main__":
    main()
