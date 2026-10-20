"""Cleanup of AI-generated pixel art (Leonardo) into palette-true sprites and backdrops (docs/ART-BIBLE.md sections 1 and 2).

An image from Leonardo's web app is "pixel art" only to the eye: each art pixel is a square of about 16 px with soft
edges, off-palette colours and a noisy background. This module finds that pixel grid, takes the median colour of each
cell, snaps it to our 16 colours, drops the background, holds a colour budget, fits the sprite to its size and puts a
1 px ink outline round the silhouette. The result is a starting point: the touched-up PNG is the committed source
(tools/forge_art/painted.py). Needs numpy and Pillow; tools/leonardo_clean.py is the command line.

Pipeline for a sprite:  rebuild()  ->  reduce_colours()  ->  fit()  ->  tidy()
Pipeline for a backdrop: backdrop()  (no grid: the connector mixes 8 and 16 px pixels, so it is area-averaged and snapped,
with an optional 2x2 Bayer dither, which the Art Bible allows in backdrops only).
"""
from __future__ import annotations

from pathlib import Path

try:
    import numpy as np
except ImportError as err:  # pragma: no cover
    raise SystemExit("tools/forge_art/leonardo.py needs numpy (pip install numpy)") from err
from PIL import Image

from forge_art import pix

DIGITS = "0123456789abcdef"
RGB = np.array([[int(pix.PALETTE[d][i:i + 2], 16) for i in (0, 2, 4)] for d in DIGITS], dtype=float)
NAMES = [next(n for n, d in pix.KEY.items() if d == digit) for digit in DIGITS]
INK = 0
BG = -1                  # a transparent cell

BG_TOL = 60.0            # redmean distance below which a colour counts as the background key
CELL_MARGIN = 0.3        # a cell's colour comes from its middle 40 %, where the soft edges do not reach
CRISP_TOL = 40.0         # a pixel this close to its cell's median counts as part of the cell (see sample_cells)
INK_WEIGHT = 1.35        # ink lines are thin: let them survive a shrink


class CleanupError(Exception):
    """The image could not be cleaned (no sprite found, no grid found)."""


# ------------------------------------------------------------------ colour
def redmean(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    """Perceptual distance between RGB arrays (broadcast on the last axis), the 'redmean' approximation."""
    r = (a[..., 0] + b[..., 0]) / 2
    d = a - b
    return np.sqrt((2 + r / 256) * d[..., 0] ** 2 + 4 * d[..., 1] ** 2 + (2 + (255 - r) / 256) * d[..., 2] ** 2)


def parse_colour(text: str) -> np.ndarray:
    """'#ff00ff' or 'ff00ff' -> RGB."""
    t = text.lstrip("#")
    if len(t) != 6:
        raise ValueError(f"not a colour: {text!r}")
    return np.array([int(t[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


def parse_palette(names: str | None) -> list[int]:
    """'ink,dusk,paper' (names or digits) -> palette indices; None -> all 16."""
    if not names:
        return list(range(16))
    out = []
    for n in names.split(","):
        n = n.strip().lower()
        if n in pix.KEY:
            out.append(DIGITS.index(pix.KEY[n]))
        elif len(n) == 1 and n in DIGITS:
            out.append(DIGITS.index(n))
        else:
            raise ValueError(f"unknown palette colour {n!r}")
    return out


def snap(rgb: np.ndarray, allowed: list[int] | None = None) -> np.ndarray:
    """Index of the nearest palette colour (of `allowed`) for each RGB in an array of shape (..., 3)."""
    allowed = allowed or list(range(16))
    dist = redmean(rgb[..., None, :], RGB[allowed])
    return np.array(allowed)[dist.argmin(-1)]


# ------------------------------------------------------------------- input
def load(path: str | Path, bg: str = "auto", tol: float = BG_TOL) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """(rgb, background colour, foreground mask) of an image. `bg` is 'auto' (the median of the border), a colour, or
    'alpha' (the image has a transparent background); a PNG with transparent pixels is always read as 'alpha'."""
    im = Image.open(path)
    if im.mode in ("RGBA", "LA", "PA") or "transparency" in im.info:
        im = im.convert("RGBA")
        alpha = np.asarray(im)[..., 3]
        if bg == "alpha" or (bg == "auto" and alpha.min() < 250):
            key = np.array([255.0, 0.0, 255.0])
            a = np.asarray(im)[..., :3].astype(float)
            a[alpha < 128] = key
            return a, key, redmean(a, key) > tol
    a = np.asarray(im.convert("RGB")).astype(float)
    if bg in ("auto", "alpha"):
        border = np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]])
        key = np.median(border, axis=0)
    else:
        key = parse_colour(bg)
    return a, key, redmean(a, key) > tol


def bounding_box(fg: np.ndarray, min_run: int = 3) -> tuple[int, int, int, int]:
    """(x0, x1, y0, y1) of the foreground; a row or column needs `min_run` pixels so a speck of noise does not count."""
    cols = np.where(fg.sum(0) >= min_run)[0]
    rows = np.where(fg.sum(1) >= min_run)[0]
    if not len(cols) or not len(rows):
        raise CleanupError("no sprite found: the whole image reads as background (try --bg with the key colour)")
    return int(cols.min()), int(cols.max()) + 1, int(rows.min()), int(rows.max()) + 1


# -------------------------------------------------------------- pixel grid
def edge_profile(a: np.ndarray, axis: int, lo: int, hi: int, span: tuple[int, int]) -> np.ndarray:
    """Colour change across each pixel boundary along `axis` (0 = rows, 1 = columns), summed over `span` of the other axis.
    `prof[i]` is the boundary between pixel i - 1 and i."""
    sl = a[span[0]:span[1], :] if axis == 1 else a[:, span[0]:span[1]]
    d = np.abs(np.diff(sl, axis=axis)).sum(2).sum(1 - axis)
    prof = np.concatenate([[0.0], d])
    return prof


def best_grid(prof: np.ndarray, lo: float, hi: float, smin: float, smax: float) -> tuple[float, float, float]:
    """(cell size, offset from `lo`, score) of the comb that best fits the edges of `prof` between lo and hi: a coarse search
    over the whole size range, a fine one round each of the three best sizes, then a least-squares fit of the grid to the
    edges themselves (a comb of 20 cells cannot place the size closer than about 1 %, the fit can)."""
    def search(sizes, step):
        top = []
        for s in sizes:
            offs = np.arange(0, s, step)
            sc = _score_offsets(prof, lo, hi, s, offs)
            top.append((sc.max(), s, offs[sc.argmax()]))
        return top
    coarse = sorted(search(np.arange(smin, smax, 0.05), 0.5), reverse=True)
    picks = []
    for _, s, _ in coarse:
        if all(abs(s - q) > 0.3 for q in picks):
            picks.append(s)
        if len(picks) == 3:
            break
    fine = max(t for q in picks for t in search(np.arange(max(smin, q - 0.1), min(smax, q + 0.1), 0.005), 0.125))
    score, s, o = fine
    s, o = refine(prof, lo, hi, s, lo + o)
    return s, (o - lo) % s, score


def refine(prof: np.ndarray, lo: float, hi: float, s: float, o: float) -> tuple[float, float]:
    """Least-squares fit of the lines `o + k * s` to the strong edges of `prof` (their centre of mass, so a soft edge
    counts at its middle); two rounds, each keeping only the edges that sit within a fifth of a cell of a line."""
    n = len(prof)
    peaks = [i for i in range(max(int(lo) - 2, 2), min(int(hi) + 2, n - 2))
             if prof[i] >= prof[i - 1] and prof[i] > prof[i + 1] and prof[i] > 0.3 * prof[int(lo):int(hi)].max()]
    pos = np.array([(prof[i - 2:i + 3] * np.arange(i - 2, i + 3)).sum() / prof[i - 2:i + 3].sum() for i in peaks])
    for _ in range(2):
        if len(pos) < 6:
            break
        k = np.rint((pos - o) / s)
        keep = np.abs(pos - (o + k * s)) < 0.2 * s
        if keep.sum() < 6 or len(set(k[keep])) < 4:
            break
        s, o = np.polyfit(k[keep], pos[keep], 1)[0], np.polyfit(k[keep], pos[keep], 1)[1]
    return float(s), float(o)


def _score_offsets(prof: np.ndarray, lo: float, hi: float, s: float, offs: np.ndarray) -> np.ndarray:
    """Score the combs of cell size `s` at each offset in `offs` on a boundary profile: the mean edge strength on the comb's
    lines minus the mean on the midpoints between them. The mean alone cannot tell s from s / 2 (half the lines of the
    finer comb hit nothing); the midpoints cannot tell s from 2 s (the coarser comb's midpoints are real edges); together
    they settle on s. Edges are soft, so each reading is the larger of the boundary and its two neighbours."""
    n = len(prof)
    k = np.arange(int(np.ceil((hi - lo) / s)) + 1)
    pos = lo + offs[:, None] + s * k[None, :]
    mid = pos + s / 2
    ok = (pos >= lo) & (mid < hi)
    li = np.rint(pos).astype(int)
    mi = np.rint(mid).astype(int)
    lv = np.maximum.reduce([prof[np.clip(li + d, 0, n - 1)] for d in (-1, 0, 1)])
    mv = np.maximum.reduce([prof[np.clip(mi + d, 0, n - 1)] for d in (-1, 0, 1)])
    cnt = ok.sum(1)
    score = ((lv * ok).sum(1) - (mv * ok).sum(1)) / np.maximum(cnt, 1)
    score[cnt < 8] = -1e18
    return score


def find_grid(a: np.ndarray, box: tuple[int, int, int, int], cells: tuple[int, int] = (24, 90),
              forced: tuple[float, float] | None = None) -> tuple[float, float, float, float]:
    """(sx, ox, sy, oy): the pixel size and offset of the image's grid on each axis; a grid line is at ox + k * sx. The sprite is expected to be
    between `cells[0]` and `cells[1]` art pixels tall, which bounds the cell size; `forced` is a known (sx, sy)."""
    x0, x1, y0, y1 = box
    out = []
    for axis, (lo, hi), span in ((1, (x0, x1), (y0, y1)), (0, (y0, y1), (x0, x1))):
        prof = edge_profile(a, axis, lo, hi, span)
        if forced:
            s = forced[1 - axis]
            offs = np.arange(0, s, 0.125)
            o = (lo + offs[_score_offsets(prof, lo, hi, s, offs).argmax()]) % s
        else:
            h = (y1 - y0)
            smin, smax = max(3.0, h / cells[1]), max(4.0, h / cells[0])
            s, o, _ = best_grid(prof, lo, hi, smin, smax)
            o = (lo + o) % s                 # the comb starts at `lo`; the grid is absolute from here on
        out += [s, o]
    return out[0], out[1], out[2], out[3]


def sample_cells(a: np.ndarray, bg: np.ndarray, box: tuple[int, int, int, int], grid: tuple[float, float, float, float],
                 allowed: list[int] | None = None, tol: float = BG_TOL) -> tuple[np.ndarray, float]:
    """The sprite rebuilt on its grid: (palette indices with BG (-1) for the background, cropped to the sprite; crispness).
    Crispness is the share of the middle pixels of the sprite's cells that sit close to their cell's median colour: near 1
    when the image really is made of square pixels on this grid, much lower when it is not."""
    x0, x1, y0, y1 = box
    sx, ox, sy, oy = grid
    gx = ox + sx * np.arange(int(np.floor((x0 - ox) / sx)) - 1, int(np.ceil((x1 - ox) / sx)) + 2)
    gy = oy + sy * np.arange(int(np.floor((y0 - oy) / sy)) - 1, int(np.ceil((y1 - oy) / sy)) + 2)
    h, w = a.shape[:2]
    cells = np.full((len(gy) - 1, len(gx) - 1), BG, dtype=int)
    near = total = 0
    for j in range(len(gy) - 1):
        for i in range(len(gx) - 1):
            xa, xb = gx[i] + sx * CELL_MARGIN, gx[i + 1] - sx * CELL_MARGIN
            ya, yb = gy[j] + sy * CELL_MARGIN, gy[j + 1] - sy * CELL_MARGIN
            xa, xb, ya, yb = max(int(xa), 0), min(int(xb) + 1, w), max(int(ya), 0), min(int(yb) + 1, h)
            if xb <= xa or yb <= ya:
                continue
            block = a[ya:yb, xa:xb].reshape(-1, 3)
            med = np.median(block, axis=0)
            if redmean(med, bg) < tol:
                continue
            cells[j, i] = snap(med, allowed)
            near += int((redmean(block, med) < CRISP_TOL).sum())
            total += len(block)
    rows = np.where((cells >= 0).any(1))[0]
    cols = np.where((cells >= 0).any(0))[0]
    if not len(rows):
        raise CleanupError("the grid was found but every cell reads as background")
    return cells[rows.min():rows.max() + 1, cols.min():cols.max() + 1], near / max(total, 1)


def rebuild(path: str | Path, bg: str = "auto", allowed: list[int] | None = None, cells: tuple[int, int] = (24, 90),
            forced: tuple[float, float] | None = None, tol: float = BG_TOL) -> tuple[np.ndarray, dict]:
    """The image on its own pixel grid, snapped to the palette: (cells, info). `info` has the grid and the native size."""
    a, key, fg = load(path, bg, tol)
    box = bounding_box(fg)
    grid = find_grid(a, box, cells, forced)
    out, crisp = sample_cells(a, key, box, grid, allowed, tol)
    return out, {"sx": grid[0], "sy": grid[2], "native": (out.shape[1], out.shape[0]), "bg": tuple(int(v) for v in key),
                 "crisp": crisp}


# ------------------------------------------------------------ colour budget
def counts(cells: np.ndarray) -> dict[int, int]:
    used, n = np.unique(cells[cells >= 0], return_counts=True)
    return {int(u): int(c) for u, c in zip(used, n)}


def reduce_colours(cells: np.ndarray, n: int, keep: tuple[int, ...] = (INK,)) -> np.ndarray:
    """Hold a colour budget (ink counted): the rarest colour goes to the nearest one left, until `n` are used."""
    cells = cells.copy()
    while True:
        c = counts(cells)
        if len(c) <= n:
            return cells
        victims = [k for k in c if k not in keep]
        if not victims:
            return cells
        v = min(victims, key=lambda k: c[k])
        rest = [k for k in c if k != v]
        cells[cells == v] = rest[int(redmean(RGB[v], RGB[rest]).argmin())]


# ---------------------------------------------------------------- fit & tidy
def shrink(cells: np.ndarray, scale: float, out_w: int, out_h: int) -> np.ndarray:
    """Resample by `scale` with a majority vote per target pixel (ink counts 1.35 times, so thin outlines survive)."""
    nh, nw = cells.shape
    out = np.full((out_h, out_w), BG, dtype=int)
    for ty in range(out_h):
        sy0, sy1 = ty / scale, (ty + 1) / scale
        for tx in range(out_w):
            sx0, sx1 = tx / scale, (tx + 1) / scale
            votes: dict[int, float] = {}
            for y in range(int(sy0), min(nh, int(np.ceil(sy1)))):
                for x in range(int(sx0), min(nw, int(np.ceil(sx1)))):
                    wgt = (min(sy1, y + 1) - max(sy0, y)) * (min(sx1, x + 1) - max(sx0, x))
                    c = int(cells[y, x])
                    if c == INK:
                        wgt *= INK_WEIGHT
                    votes[c] = votes.get(c, 0.0) + wgt
            if votes:
                out[ty, tx] = max(votes, key=votes.get)
    return out


def fit(cells: np.ndarray, size: tuple[int, int], height: int | None = None, pad: int = 0, anchor: str = "bottom",
        max_height: int | None = None, scale: float | None = None) -> tuple[np.ndarray, float]:
    """The sprite on a `size` canvas, bottom centre by default. It is left alone when it fits, shrunk (never grown) to
    fit when it does not, or scaled to `height` px tall when that is given. `max_height` is a ceiling under the canvas
    (the sprite is shrunk to it, never grown), `scale` a ready-made factor that overrides both (see `sprites`)."""
    W, H = size
    nh, nw = cells.shape
    room_w, room_h = W - 2 * pad, H - 2 * pad
    if scale is None:
        scale = height / nh if height else min(1.0, min(room_h, max_height or room_h) / nh, room_w / nw)
    if round(nh * scale) > room_h or round(nw * scale) > room_w:
        raise CleanupError(f"a sprite {round(nw * scale)}x{round(nh * scale)} px does not fit {W}x{H} with {pad} px of padding")
    if abs(scale - 1.0) < 1e-9:
        body = cells
    else:
        body = shrink(cells, scale, max(1, round(nw * scale)), max(1, round(nh * scale)))
        rows = np.where((body >= 0).any(1))[0]
        cols = np.where((body >= 0).any(0))[0]
        body = body[rows.min():rows.max() + 1, cols.min():cols.max() + 1]
    th, tw = body.shape
    left = (W - tw) // 2
    top = H - pad - th if anchor == "bottom" else (H - th) // 2
    out = np.full((H, W), BG, dtype=int)
    out[top:top + th, left:left + tw] = body
    return out, scale


def components(opaque: np.ndarray) -> list[list[tuple[int, int]]]:
    """8-connected blobs of the opaque pixels, biggest first."""
    h, w = opaque.shape
    seen = np.zeros_like(opaque)
    blobs = []
    for y in range(h):
        for x in range(w):
            if opaque[y, x] and not seen[y, x]:
                stack, blob = [(y, x)], []
                seen[y, x] = True
                while stack:
                    cy, cx = stack.pop()
                    blob.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and opaque[ny, nx] and not seen[ny, nx]:
                                seen[ny, nx] = True
                                stack.append((ny, nx))
                blobs.append(blob)
    return sorted(blobs, key=len, reverse=True)


def tidy(cells: np.ndarray, outline: bool = True, min_blob: int = 6) -> np.ndarray:
    """Drop specks (blobs under `min_blob` pixels, the biggest always stays) and make the silhouette's outer ring ink:
    every opaque pixel with a transparent 4-neighbour, or at the canvas edge, which is the Art Bible's 1 px outline."""
    out = cells.copy()
    for blob in components(out >= 0)[1:]:
        if len(blob) < min_blob:
            for y, x in blob:
                out[y, x] = BG
    if outline:
        op = out >= 0
        p = np.pad(op, 1)
        inside = p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
        out[op & ~inside] = INK
    return out


# ------------------------------------------------------------------ output
def to_frame(cells: np.ndarray) -> pix.Frame:
    """Palette indices -> the forge's text grid."""
    return ["".join("." if c < 0 else DIGITS[c] for c in row) for row in cells]


def from_frame(frame: pix.Frame) -> np.ndarray:
    return np.array([[-1 if ch == "." else DIGITS.index(ch) for ch in row] for row in frame], dtype=int)


def to_image(cells: np.ndarray) -> Image.Image:
    h, w = cells.shape
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    m = cells >= 0
    rgba[m, :3] = RGB[cells[m]].astype(np.uint8)
    rgba[m, 3] = 255
    return Image.fromarray(rgba, "RGBA")


def strip(frames: list[np.ndarray]) -> Image.Image:
    """Frames side by side, as the forge writes an animation."""
    out = Image.new("RGBA", (sum(f.shape[1] for f in frames), frames[0].shape[0]), (0, 0, 0, 0))
    x = 0
    for f in frames:
        out.paste(to_image(f), (x, 0))
        x += f.shape[1]
    return out


def sprites(paths: list[str | Path], size: tuple[int, int] = (64, 64), colours: int | None = None, palette: str | None = None,
            keep: str | None = None, height: int | None = None, heights: list[int] | None = None, max_height: int | None = None,
            pad: int = 0, anchor: str = "bottom", outline: bool = True, bg: str = "auto", tol: float = BG_TOL,
            min_blob: int = 6, cells: tuple[int, int] = (24, 90), forced: tuple[float, float] | None = None) -> list[tuple[np.ndarray, dict]]:
    """The frames of one animation set, one image each: [(palette indices, report)]. The frames of a character should
    show one pixel density, so they share a scale. `height` scales the first frame to that many px tall and gives the
    others the same factor; `heights` names a height for each frame (when the images came out at different grids, whose
    same character is then 51 and 57 cells tall); `max_height` shrinks all by the smallest factor that brings every frame
    under it; with none of them the smallest factor that makes every frame fit the canvas."""
    allowed = parse_palette(palette)
    kept = tuple(parse_palette(keep)) if keep else (INK,)
    natives, infos = [], []
    for p in paths:
        native, info = rebuild(p, bg, allowed, cells, forced, tol)
        natives.append(reduce_colours(native, colours, kept) if colours else native)
        infos.append(info)
    W, H = size
    room_w, room_h = W - 2 * pad, min(H - 2 * pad, max_height or H)
    if heights:
        if len(heights) != len(natives):
            raise CleanupError(f"{len(heights)} heights for {len(natives)} images")
        scales = [h / n.shape[0] for h, n in zip(heights, natives)]
    elif height:
        scales = [height / natives[0].shape[0]] * len(natives)
    else:
        scales = [min(1.0, room_h / n.shape[0], room_w / n.shape[1]) for n in natives]
        scales = [min(scales)] * len(natives)
    out = []
    for native, info, sc in zip(natives, infos, scales):
        frame, scale = fit(native, size, pad=pad, anchor=anchor, scale=sc)
        frame = tidy(frame, outline, min_blob)
        if colours:                          # the outline can add ink, and a shrink can drop a colour: hold the budget again
            frame = reduce_colours(frame, colours, kept)
        info.update(scale=scale, colours={NAMES[c]: n for c, n in sorted(counts(frame).items(), key=lambda kv: -kv[1])},
                    native_cells=native)
        out.append((frame, info))
    return out


def sprite(path: str | Path, *args, **kwargs) -> tuple[np.ndarray, dict]:
    """One image to one sprite frame (see `sprites`)."""
    return sprites([path], *args, **kwargs)[0]


# ---------------------------------------------------------------- backdrops
BAYER2 = np.array([[0, 2], [3, 1]]) / 4.0 - 0.375      # four thresholds centred on zero


def backdrop(path: str | Path, size: tuple[int, int] = (320, 180), colours: int = 8, palette: str | None = None,
             dither: bool = False, strength: float = 36.0, fit_mode: str = "cover") -> tuple[np.ndarray, dict]:
    """A full-frame image to a palette-true backdrop. No grid: the image is area-averaged to `size` ('cover' crops to the
    aspect, 'stretch' squeezes) and snapped to the `colours` palette entries it uses most. `dither` sets a 2x2 Bayer
    pattern between neighbouring colours (`strength` is how far, in RGB, a threshold moves the pixel)."""
    im = Image.open(path).convert("RGB")
    W, H = size
    if fit_mode == "cover":
        sc = max(W / im.width, H / im.height)
        cw, ch = round(W / sc), round(H / sc)
        im = im.crop(((im.width - cw) // 2, (im.height - ch) // 2, (im.width - cw) // 2 + cw, (im.height - ch) // 2 + ch))
    small = np.asarray(im.resize((W, H), Image.BOX)).astype(float)
    allowed = parse_palette(palette)
    first = snap(small, allowed)
    use = counts(first)
    chosen = sorted(use, key=lambda c: -use[c])[:colours]
    if dither:
        yy, xx = np.mgrid[0:H, 0:W]
        small = small + (BAYER2[yy & 1, xx & 1] * strength)[..., None]
    out = snap(small, chosen)
    return out, {"colours": {NAMES[c]: n for c, n in sorted(counts(out).items(), key=lambda kv: -kv[1])}}


# ------------------------------------------------------------------ preview
def preview(original: str | Path, native: np.ndarray, final: np.ndarray, floor: int = 1, scale: int = 4) -> Image.Image:
    """Three panels for a look: the original, the rebuilt grid at its own size, the result on a floor colour."""
    src = Image.open(original).convert("RGB")
    ph = max(final.shape[0] * scale, 128)
    src = src.resize((max(1, round(src.width * ph / src.height)), ph), Image.LANCZOS)
    nat = to_image(native)
    nat = nat.resize((nat.width * max(1, ph // native.shape[0]), nat.height * max(1, ph // native.shape[0])), Image.NEAREST)
    fin = to_image(final).resize((final.shape[1] * scale, final.shape[0] * scale), Image.NEAREST)
    panels = [src, nat, fin]
    sheet = Image.new("RGBA", (sum(p.width for p in panels) + 8 * (len(panels) + 1), ph + 16), (20, 18, 31, 255))
    x = 8
    for p in panels:
        tile = Image.new("RGBA", p.size, tuple(int(v) for v in RGB[floor]) + (255,))
        tile.alpha_composite(p.convert("RGBA"))
        sheet.paste(tile, (x, 8 + (ph - p.height)))
        x += p.width + 8
    return sheet
