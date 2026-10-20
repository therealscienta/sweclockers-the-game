#!/usr/bin/env python3
"""Clean up Leonardo images into palette-true pixel art for "SweClockers the Game" (library: tools/forge_art/leonardo.py).

  python3 tools/leonardo_clean.py sprite raw/swec_idle1.png raw/swec_idle2.png --size 64x64 --colours 10 \\
          --out assets/characters/spr_player_swec_battle_idle.png --preview /tmp/swec_idle.png
  python3 tools/leonardo_clean.py backdrop raw/forum.png --size 320x180 --colours 8 --dither --out assets/backdrops/bg_battle_forum.png
  python3 tools/leonardo_clean.py dump assets/foes/spr_enemy_troll_bait_idle.png --size 64x64

`sprite` takes one image per frame, in order, and writes them as one horizontal strip (the forge's animation format). It
finds each image's pixel grid, takes each cell's median colour, snaps to the 16 colours, drops the background (the border
colour, or --bg), holds --colours (ink counted), fits the sprite to the canvas (shrunk if too big, bottom centre) and
makes the outer ring of the silhouette ink. The frames share one scale: --height, --heights or --max-height set it.
`backdrop` is for full-frame images with no usable grid: area-average, snap to the --colours it uses most, optional 2x2
Bayer dither. `dump` prints a PNG as the forge's text grid (for the hand pass). Needs numpy and Pillow.
"""
import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from forge_art import leonardo as lc  # noqa: E402


def size_arg(text):
    w, h = text.lower().split("x")
    return int(w), int(h)


def pair_arg(text):
    a, b = text.split(":")
    return int(a), int(b)


def report(name, info):
    cols = ", ".join(f"{k} {v}" for k, v in info["colours"].items())
    extra = ""
    if "native" in info:
        extra = f"grid {info['sx']:.2f}x{info['sy']:.2f} px, native {info['native'][0]}x{info['native'][1]}, scale {info['scale']:.3f}; "
    print(f"{name}: {extra}{len(info['colours'])} colours: {cols}")
    if info.get("crisp", 1) < 0.9:
        print(f"  WARNING {name}: only {info['crisp']:.0%} of the pixels sit on the grid found. The image is not made of square pixels "
              "of one size (connector images mix 8 and 16 px): use `backdrop` for it, or generate it again in the web app")


def cmd_sprite(a):
    forced = tuple(float(v) for v in a.grid.split(",")) if a.grid else None
    heights = [int(v) for v in a.heights.split(",")] if a.heights else None
    done = lc.sprites(a.images, a.size, a.colours, a.palette, a.keep, a.height, heights, a.max_height, a.pad, a.anchor,
                      not a.no_outline, a.bg, a.tol, a.min_blob, a.cells, forced)
    frames, previews = [], []
    for p, (frame, info) in zip(a.images, done):
        report(Path(p).name, info)
        frames.append(frame)
        previews.append((p, info["native_cells"], frame))
    lc.strip(frames).save(a.out, optimize=True)
    print(f"wrote {a.out}: {a.size[0] * len(frames)}x{a.size[1]}, {len(frames)} frame(s)")
    if a.preview:
        sheets = [lc.preview(p, nat, fin) for p, nat, fin in previews]
        out = sheets[0] if len(sheets) == 1 else lc.Image.new("RGBA", (max(s.width for s in sheets), sum(s.height for s in sheets)))
        if len(sheets) > 1:
            y = 0
            for s in sheets:
                out.paste(s, (0, y))
                y += s.height
        out.save(a.preview)
        print(f"wrote {a.preview}")


def cmd_backdrop(a):
    cells, info = lc.backdrop(a.image, a.size, a.colours, a.palette, a.dither, a.strength, a.fit)
    lc.to_image(cells).save(a.out, optimize=True)
    report(Path(a.image).name, info)
    print(f"wrote {a.out}: {a.size[0]}x{a.size[1]}")


def cmd_dump(a):
    import numpy as np
    from PIL import Image
    im = np.asarray(Image.open(a.png).convert("RGBA"))
    w = a.size[0] if a.size else im.shape[1]
    idx = lc.snap(im[..., :3].astype(float))
    for k in range(im.shape[1] // w):
        print(f"# frame {k}")
        for y in range(im.shape[0]):
            print("".join("." if im[y, x, 3] == 0 else lc.DIGITS[idx[y, x]] for x in range(k * w, (k + 1) * w)))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)

    s = sub.add_parser("sprite", help="images (one per frame) -> one sprite strip")
    s.add_argument("images", nargs="+")
    s.add_argument("--out", required=True)
    s.add_argument("--size", type=size_arg, default=(64, 64), help="frame size WxH (default 64x64)")
    s.add_argument("--colours", type=int, help="colour budget, ink counted (Art Bible: 8 to 10 for 64x64)")
    s.add_argument("--palette", help="allowed colours, e.g. ink,dusk,steel,paper,sand,brown,maroon (default all 16)")
    s.add_argument("--keep", help="colours the budget never drops (default ink)")
    s.add_argument("--height", type=int, help="scale the first frame to this many px tall; the others get the same factor")
    s.add_argument("--heights", help="a height in px for each frame, e.g. 51,49,50 (images that came out at different grids)")
    s.add_argument("--max-height", type=int, help="shrink (never grow) every frame, by one factor, until none is taller than this")
    s.add_argument("--pad", type=int, default=0, help="empty px kept round the sprite")
    s.add_argument("--anchor", choices=("bottom", "center"), default="bottom")
    s.add_argument("--bg", default="auto", help="'auto' (border median), 'alpha' or a colour such as #ff00ff")
    s.add_argument("--tol", type=float, default=lc.BG_TOL, help="how close to the background colour still counts as background")
    s.add_argument("--min-blob", type=int, default=6, help="loose blobs smaller than this are dropped")
    s.add_argument("--cells", type=pair_arg, default=(24, 90), metavar="MIN:MAX", help="the sprite is MIN to MAX art pixels tall (bounds the grid search)")
    s.add_argument("--grid", metavar="SX,SY", help="force the cell size in image px instead of searching")
    s.add_argument("--no-outline", action="store_true", help="keep the silhouette's colours instead of an ink ring")
    s.add_argument("--preview", help="write a sheet: original, rebuilt grid, result")
    s.set_defaults(fn=cmd_sprite)

    b = sub.add_parser("backdrop", help="a full-frame image -> a backdrop")
    b.add_argument("image")
    b.add_argument("--out", required=True)
    b.add_argument("--size", type=size_arg, default=(320, 180))
    b.add_argument("--colours", type=int, default=8)
    b.add_argument("--palette")
    b.add_argument("--dither", action="store_true", help="2x2 Bayer dither between neighbouring colours")
    b.add_argument("--strength", type=float, default=36.0, help="dither strength in RGB steps")
    b.add_argument("--fit", choices=("cover", "stretch"), default="cover")
    b.set_defaults(fn=cmd_backdrop)

    d = sub.add_parser("dump", help="print a PNG as the forge's text grid")
    d.add_argument("png")
    d.add_argument("--size", type=size_arg, help="frame size, to split a strip")
    d.set_defaults(fn=cmd_dump)

    a = ap.parse_args()
    try:
        a.fn(a)
    except lc.CleanupError as err:
        sys.exit(f"error: {err}")


if __name__ == "__main__":
    main()
