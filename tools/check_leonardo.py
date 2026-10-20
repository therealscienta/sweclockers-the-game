#!/usr/bin/env python3
"""Self-check of the Leonardo cleanup (tools/forge_art/leonardo.py, painted.py) and its hook in the forge.

Builds a sprite on a known pixel grid, blows it up to an AI-image look (a cell size that is not a whole number, an
unaligned offset, a soft blur, noise, a gradient magenta background) and checks that the cleanup rebuilds the very same
grid. Then the fit to 64x64, the colour budget, the ink outline, the backdrop mode, and the forge's reading of a painted PNG
back as frames. Run: python3 tools/check_leonardo.py   (the numpy parts are skipped, and say so, when numpy is missing)
"""
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from PIL import Image, ImageFilter  # noqa: E402

from forge_art import painted, pix  # noqa: E402

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL", what)


# -------------------------------------------------- painted.read_strip (Pillow only)
def painted_part(tmp):
    pal = {d: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for d, h in pix.PALETTE.items()}
    img = Image.new("RGBA", (16, 8), (0, 0, 0, 0))
    for x in range(8):
        img.putpixel((x, 2), pal["0"] + (255,))
        img.putpixel((x + 8, 3), pal["e"] + (255,))
    path = Path(tmp) / "ok.png"
    img.save(path)
    frames, bad = painted.read_strip(path, 8, 8, 2)
    check(not bad and frames[0][2] == "00000000" and frames[1][3] == "eeeeeeee" and frames[0][0] == "." * 8, "painted: a clean strip reads back as frames")
    _, bad = painted.read_strip(path, 8, 8, 3)
    check(any("expected 24x8" in b for b in bad), "painted: a strip of the wrong size is an error")
    _, bad = painted.read_strip(Path(tmp) / "nope.png", 8, 8, 1)
    check(any("missing" in b for b in bad), "painted: a missing PNG is an error")
    img.putpixel((3, 5), (200, 10, 10, 255))
    img.putpixel((4, 5), pal["0"] + (128,))
    img.save(path)
    _, bad = painted.read_strip(path, 8, 8, 2)
    check(any("not in the palette" in b for b in bad) and any("partial alpha" in b for b in bad), "painted: an off-palette pixel and a half-transparent one are errors")


def forge_part(tmp):
    """A painted row goes through forge.load_assets and asset_errors like a drawn one, and is not written."""
    import forge
    row = {"id": "test_painted", "type": "enemy", "size": "64x64", "frames": "idle:2;hurt:1", "area": "all", "priority": "P0", "notes": ""}
    keep = (forge.OUT, forge.load_rows, painted.IDS)
    forge.OUT = Path(tmp) / "assets"
    forge.load_rows = lambda: [row]
    painted.IDS = ("test_painted",)
    try:
        folder = forge.OUT / "foes"
        folder.mkdir(parents=True)
        for anim, n in (("idle", 2), ("hurt", 1)):
            im = Image.new("RGBA", (64 * n, 64), (0, 0, 0, 0))
            for k in range(n):
                for x in range(20, 44):
                    for y in range(10, 60):
                        im.putpixel((k * 64 + x, y), (20, 18, 31, 255) if x in (20, 43) or y in (10, 59) else (90, 97, 130, 255))
            im.save(folder / f"spr_enemy_test_painted_{anim}.png")
        found = forge.load_assets()
        errs, notes = forge.asset_errors(found["test_painted"], row)
        check(not errs and not notes, f"forge: a clean painted enemy passes ({errs} {notes})")
        check(sorted(found["test_painted"].anims) == ["hurt", "idle"] and len(found["test_painted"].anims["idle"]) == 2, "forge: the painted frames are loaded per animation")
        im = Image.open(folder / "spr_enemy_test_painted_idle.png")
        im.putpixel((30, 30), (1, 2, 3, 255))
        im.save(folder / "spr_enemy_test_painted_idle.png")
        forge.PAINTED_PROBLEMS.clear()
        found = forge.load_assets()
        errs, _ = forge.asset_errors(found["test_painted"], row)
        check(any("not in the palette" in e for e in errs), "forge: an off-palette pixel in a painted PNG fails the check")
        forge.PAINTED_PROBLEMS.clear()
        im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        for k, c in enumerate("0123456789abcd"[:12]):
            im.putpixel((10 + k, 10), tuple(int(pix.PALETTE[c][i:i + 2], 16) for i in (0, 2, 4)) + (255,))
        im.save(folder / "spr_enemy_test_painted_hurt.png")
        found = forge.load_assets()
        errs, _ = forge.asset_errors(found["test_painted"], row)
        check(any("12 colours, budget for 64x64 is 10" in e for e in errs), f"forge: the 64x64 colour budget (10) holds for a painted sprite ({errs})")
    finally:
        forge.OUT, forge.load_rows, painted.IDS = keep
        forge.PAINTED_PROBLEMS.clear()


# ------------------------------------------------------ numpy parts
def synthetic(lc):
    """A 26x44 native sprite in palette colours with an ink ring, a hole between the legs and a loose speck."""
    import numpy as np
    c = np.full((44, 26), lc.BG, dtype=int)
    yy, xx = np.mgrid[0:44, 0:26]
    c[((xx - 13) ** 2 + (yy - 10) ** 2) <= 81] = 6            # sand head
    c[20:36, 6:20] = 2                                        # steel suit
    c[36:44, 6:12] = 1
    c[36:44, 14:20] = 1                                       # dusk legs, a gap between
    c[8:10, 8:12] = 4
    c[8:10, 15:19] = 4                                        # paper eyes
    c[13:15, 10:17] = 7                                       # maroon mouth
    c[22:34, 12:14] = 0                                       # ink tie
    c = lc.tidy(c, outline=True, min_blob=1)
    return c


def aiify(lc, cells, sx, sy, offset, seed=3):
    """The look of a web-app image: soft, noisy, a gradient background, cells of sx x sy px that do not divide evenly."""
    import numpy as np
    rng = np.random.default_rng(seed)
    h, w = cells.shape
    big = lc.to_image(cells).resize((round(w * sx), round(h * sy)), Image.NEAREST)
    canvas = np.zeros((1024, 1024, 3))
    canvas[:] = (222, 48, 140)
    canvas += np.linspace(-8, 8, 1024)[None, :, None]
    img = Image.fromarray(canvas.clip(0, 255).astype("uint8"), "RGB")
    img.paste(big.convert("RGB"), offset, big.split()[3])
    img = img.filter(ImageFilter.GaussianBlur(1.1))
    a = np.asarray(img).astype(float) + rng.normal(0, 5, (1024, 1024, 3))
    return Image.fromarray(a.clip(0, 255).astype("uint8"), "RGB")


def numpy_part(tmp):
    import numpy as np
    from forge_art import leonardo as lc
    native = synthetic(lc)
    rows = np.where((native >= 0).any(1))[0]
    cols = np.where((native >= 0).any(0))[0]
    native = native[rows.min():rows.max() + 1, cols.min():cols.max() + 1]
    for sx, sy, off in ((16.4, 16.1, (211, 140)), (12.3, 12.3, (301, 233)), (19.7, 20.2, (97, 33))):
        path = Path(tmp) / f"ai_{sx}.png"
        aiify(lc, native, sx, sy, off).save(path)
        got, info = lc.rebuild(path)
        same = got.shape == native.shape and (got == native).mean()
        check(got.shape == native.shape, f"rebuild {sx}x{sy}: native size {got.shape} is {native.shape}")
        check(same and same >= 0.98, f"rebuild {sx}x{sy}: {same} of the cells match the original grid")
        check(abs(info["sx"] - sx) < 0.15 and abs(info["sy"] - sy) < 0.15, f"rebuild {sx}x{sy}: the grid found is {info['sx']:.2f}x{info['sy']:.2f}")
        check(info["crisp"] > 0.9, f"rebuild {sx}x{sy}: crispness {info['crisp']:.2f} of a clean image")
    # an image with no pixel grid is told apart
    soft = Image.open(Path(tmp) / "ai_16.4.png").filter(ImageFilter.GaussianBlur(6)).resize((1024, 1024))
    soft.save(Path(tmp) / "soft.png")
    try:
        _, info = lc.rebuild(Path(tmp) / "soft.png")
        check(info["crisp"] < 0.9, "a blurred image is not crisp")
    except lc.CleanupError:
        pass
    # allowed palette and colour budget
    path = Path(tmp) / "ai_16.4.png"
    frame, info = lc.sprite(path, (64, 64), colours=4, palette="ink,dusk,steel,paper,sand")
    used = {k for k in info["colours"]}
    check(len(used) <= 4 and "ink" in used, f"budget: {len(used)} colours {sorted(used)}, ink kept")
    # fit: a native sprite that fits stays as it is, bottom centre
    frame, info = lc.sprite(path, (64, 64))
    ys, xs = np.where(frame >= 0)
    check(frame.shape == (64, 64) and ys.max() == 63 and abs((xs.min() + xs.max()) / 2 - 31.5) <= 1, "fit: 64x64, feet on the bottom row, centred")
    check(info["scale"] == 1.0 and (frame[ys.min():ys.max() + 1, xs.min():xs.max() + 1] >= 0).sum() == (native >= 0).sum(), "fit: a sprite that fits is not resampled")
    # fit: too big is shrunk to the canvas, never grown; --height scales to an exact height
    frame, info = lc.sprite(path, (32, 32))
    ys, xs = np.where(frame >= 0)
    check(frame.shape == (32, 32) and ys.max() == 31 and ys.max() - ys.min() + 1 <= 32 and info["scale"] < 1, "fit: a big sprite is shrunk to the canvas")
    frame, info = lc.sprite(path, (64, 64), height=36)
    ys, _ = np.where(frame >= 0)
    check(ys.max() - ys.min() + 1 == 36, f"fit: --height 36 gives {ys.max() - ys.min() + 1} px")
    # a ceiling: shrink, never grow, and every frame of a set takes the same factor
    frame, info = lc.sprite(path, (64, 64), max_height=30)
    ys, _ = np.where(frame >= 0)
    check(ys.max() - ys.min() + 1 <= 30 and info["scale"] < 1, f"fit: --max-height 30 gives {ys.max() - ys.min() + 1} px")
    _, info = lc.sprite(path, (64, 64), max_height=60)
    check(info["scale"] == 1.0, "fit: --max-height above the sprite leaves it alone")
    short = Path(tmp) / "ai_short.png"
    aiify(lc, native[:28], 16.4, 16.1, (211, 140)).save(short)
    both = lc.sprites([path, short], (64, 64), max_height=30)
    check(both[0][1]["scale"] == both[1][1]["scale"] < 1, f"frames of a set share one factor ({both[0][1]['scale']:.3f}, {both[1][1]['scale']:.3f})")
    ys0, _ = np.where(both[0][0] >= 0)
    ys1, _ = np.where(both[1][0] >= 0)
    check(ys0.max() - ys0.min() + 1 <= 30 and ys1.max() - ys1.min() + 1 < ys0.max() - ys0.min() + 1, "the shorter frame stays shorter")
    pair = lc.sprites([path, short], (64, 64), height=40)
    check(pair[0][1]["scale"] == pair[1][1]["scale"], "--height scales the first frame to H and the others by the same factor")
    pair = lc.sprites([path, short], (64, 64), heights=[40, 20])
    ys0, _ = np.where(pair[0][0] >= 0)
    ys1, _ = np.where(pair[1][0] >= 0)
    check(ys0.max() - ys0.min() + 1 == 40 and ys1.max() - ys1.min() + 1 == 20, "--heights names a height per frame")
    # outline: the silhouette's outer ring is ink
    op = frame >= 0
    p = np.pad(op, 1)
    ring = op & ~(p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:])
    check((frame[ring] == lc.INK).all(), "tidy: every silhouette pixel is ink")
    # specks go, the big blob stays
    specked = native.copy()
    canvas = np.full((specked.shape[0] + 6, specked.shape[1] + 10), lc.BG, dtype=int)
    canvas[3:3 + specked.shape[0], 5:5 + specked.shape[1]] = specked
    canvas[1, 1] = 4
    canvas[-2, -2] = 4
    check((lc.tidy(canvas, min_blob=6)[[1, canvas.shape[0] - 2], [1, canvas.shape[1] - 2]] == lc.BG).all(), "tidy: loose specks are dropped")
    # reduce_colours never drops a kept colour and holds the budget
    wide = lc.reduce_colours(np.arange(16).reshape(4, 4), 5)
    check(len(lc.counts(wide)) == 5 and (wide == 0).any(), "reduce_colours: five colours, ink kept")
    # backdrop: size, budget, palette, dither changes the picture
    grad = np.linspace(0, 255, 800)[None, :].repeat(450, 0)
    gimg = Image.fromarray(np.stack([grad * 0.35 + 40, grad * 0.4 + 45, grad * 0.5 + 60], -1).astype("uint8"), "RGB")
    gimg.save(Path(tmp) / "grad.png")
    flat, info = lc.backdrop(Path(tmp) / "grad.png", (320, 180), colours=6)
    dith, _ = lc.backdrop(Path(tmp) / "grad.png", (320, 180), colours=6, dither=True)
    check(flat.shape == (180, 320) and len(lc.counts(flat)) <= 6 and len(lc.counts(dith)) <= 6, "backdrop: 320x180 within the budget")
    check((flat != dith).any(), "backdrop: the dither changes the picture")
    check(set(np.unique(dith)) <= set(range(16)), "backdrop: palette indices only")
    wide_img = Image.new("RGB", (1344, 768), (90, 97, 130))
    wide_img.save(Path(tmp) / "wide.png")
    out, _ = lc.backdrop(Path(tmp) / "wide.png", (320, 180), colours=8)
    check(out.shape == (180, 320), "backdrop: a 1344x768 image is cropped to 16:9")
    check(lc.from_frame(lc.to_frame(native)).tolist() == native.tolist(), "frame text round trip")
    print("leonardo cleanup: numpy parts done")


def main():
    with tempfile.TemporaryDirectory() as tmp:
        painted_part(tmp)
        forge_part(tmp)
        try:
            import numpy  # noqa: F401
        except ImportError:
            print("SKIP the cleanup itself: numpy is not installed (pip install numpy)")
        else:
            numpy_part(tmp)
    if failures:
        print(f"{len(failures)} check(s) failed")
        sys.exit(1)
    print("CHECK PASS check_leonardo")


if __name__ == "__main__":
    main()
