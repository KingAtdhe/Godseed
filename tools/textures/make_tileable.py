"""Turns generated texture images into seamless tiles for the game (art/textures/T_*.png).

  python3 make_tileable.py single <image> <out.png> <size>           centre square of a single texture image
  python3 make_tileable.py atlas <image> <cols> <rows> <names,...> <size> <outdir>   cells of a swatch atlas

Seamless: the tile is blended with itself shifted by half (the shifted copy wraps cleanly at the edges), with a
weight that is 1 in the middle and 0 at the borders, so the borders come from the wrapped copy.
"""
import sys
import numpy as np
from PIL import Image


def seamless(im):
    a = np.asarray(im.convert("RGB")).astype(np.float32)
    h, w, _ = a.shape
    b = np.roll(np.roll(a, h // 2, axis=0), w // 2, axis=1)
    y = np.abs(np.linspace(-1, 1, h))[:, None]
    x = np.abs(np.linspace(-1, 1, w))[None, :]
    d = np.maximum(x, y)  # 0 centre .. 1 border
    wgt = np.clip((1.0 - d) / 0.35, 0.0, 1.0)  # full original inside, blend in the outer 35%
    wgt = wgt * wgt * (3 - 2 * wgt)
    out = a * wgt[..., None] + b * (1 - wgt[..., None])
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


def centre_square(im, inset=0.0):
    w, h = im.size
    s = int(min(w, h) * (1.0 - inset))
    return im.crop(((w - s) // 2, (h - s) // 2, (w - s) // 2 + s, (h - s) // 2 + s))


if __name__ == "__main__":
    mode = sys.argv[1]
    if mode == "single":
        im = Image.open(sys.argv[2])
        size = int(sys.argv[4])
        seamless(centre_square(im, 0.02).resize((size, size), Image.LANCZOS)).save(sys.argv[3])
    else:
        im = Image.open(sys.argv[2])
        cols, rows = int(sys.argv[3]), int(sys.argv[4])
        names = sys.argv[5].split(",")
        size = int(sys.argv[6])
        out = sys.argv[7]
        cw, ch = im.width / cols, im.height / rows
        for i, n in enumerate(names):
            c, r = i % cols, i // cols
            cell = im.crop((int(c * cw), int(r * ch), int((c + 1) * cw), int((r + 1) * ch)))
            sq = centre_square(cell, 0.06).resize((size, size), Image.LANCZOS)
            seamless(sq).save("%s/%s.png" % (out, n))


def period(a, axis, lo, hi):
    """Strongest repeat length (pixels) of a grey image along an axis, between lo and hi."""
    g = a - a.mean()
    best, bp = -1e9, lo
    n = a.shape[axis]
    for p in range(lo, min(hi, n - 8)):
        x = np.take(g, range(0, n - p), axis=axis)
        y = np.take(g, range(p, n), axis=axis)
        c = (x * y).mean() / (x.std() * y.std() + 1e-6)
        if c > best:
            best, bp = c, p
    return bp, best


def periodic(cell, size, light=0.12):
    """Crops a whole number of pattern repeats (bricks, roof tiles, planks) so the tile wraps without ghosting."""
    a = np.asarray(cell.convert("L")).astype(np.float32)
    h, w = a.shape
    px, cx = period(a, 1, 24, w // 2)
    py, cy = period(a, 0, 24, h // 2)
    kx = max(1, int((w - 8) // px))
    ky = max(1, int((h - 8) // py))
    tw, th = px * kx, py * ky
    x0, y0 = (w - tw) // 2, (h - th) // 2
    tile = cell.crop((x0, y0, x0 + tw, y0 + th)).resize((size, size), Image.LANCZOS)
    print("period", px, py, "corr", round(cx, 2), round(cy, 2), "repeats", kx, ky)
    return tile
