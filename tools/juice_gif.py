#!/usr/bin/env python3
"""Turns the frames that tools/shoot_juice.gd records into a GIF, or into a before and after side by side.

Usage: tools/juice_gif.py --after <frames dir> [--before <frames dir>] --out <file.gif> [--scale 3] [--step 2] [--fps 30]

The frames are 320x180 PNGs, one per 1/60 s. They are enlarged with the nearest-neighbour filter (no smoothing, the pixels stay
square), every `step`th frame is kept and the GIF plays at 60 / step frames a second. With --before the two takes sit side by
side under a caption each; the shorter one holds its last frame. Needs Pillow.
"""
import argparse
import glob
import os
import sys

from PIL import Image, ImageDraw

CAPTION_H = 14


def load(folder, scale):
    files = sorted(glob.glob(os.path.join(folder, "*.png")))
    if not files:
        sys.exit("no frames in " + folder)
    frames = []
    for f in files:
        im = Image.open(f).convert("RGB")
        frames.append(im.resize((im.width * scale, im.height * scale), Image.NEAREST))
    return frames


def captioned(frame, text):
    out = Image.new("RGB", (frame.width, frame.height + CAPTION_H), (20, 18, 31))
    out.paste(frame, (0, CAPTION_H))
    ImageDraw.Draw(out).text((4, 2), text, fill=(241, 239, 230))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--after", required=True)
    ap.add_argument("--before")
    ap.add_argument("--out", required=True)
    ap.add_argument("--scale", type=int, default=3)
    ap.add_argument("--step", type=int, default=2)
    args = ap.parse_args()
    after = load(args.after, args.scale)[:: args.step]
    if args.before:
        before = load(args.before, args.scale)[:: args.step]
        n = max(len(before), len(after))
        pad = lambda seq: seq + [seq[-1]] * (n - len(seq))
        before, after = pad(before), pad(after)
        frames = []
        for b, a in zip(before, after):
            b, a = captioned(b, "before"), captioned(a, "after")
            both = Image.new("RGB", (b.width + 6 + a.width, b.height), (20, 18, 31))
            both.paste(b, (0, 0))
            both.paste(a, (b.width + 6, 0))
            frames.append(both)
    else:
        frames = after
    duration = round(1000.0 * args.step / 60.0)
    frames[0].save(args.out, save_all=True, append_images=frames[1:], duration=duration, loop=0, optimize=False)
    print("wrote %s: %d frames, %d ms each" % (args.out, len(frames), duration))


if __name__ == "__main__":
    main()
