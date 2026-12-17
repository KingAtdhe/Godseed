#!/usr/bin/env python3
"""Normal maps for the art/textures tiles, and the ground shader's macro noise.

Height comes from luminance (bright = high: stones over their gaps, blades over soil), lightly blurred, then a
Sobel filter gives the slope. Everything wraps, so the maps tile like their colour tiles. OpenGL convention
(green = +Y), which is what Godot expects.

    python3 tools/textures/make_normals.py            # every T_*.png -> T_*_N.png, plus T_GroundNoise.png
"""
import glob
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "textures")

# strength per tile: how steep the luminance slopes read (higher = deeper relief)
STRENGTH = {
    "T_Grass": 2.0, "T_Steppe": 2.0, "T_Snow": 3.0, "T_Marsh": 2.2, "T_Ash": 2.6, "T_Cobblestone": 3.2,
    "T_StoneWall": 3.2, "T_RoofTiles": 2.6, "T_WoodPlanks": 2.0, "T_Rock": 3.0, "T_HollowCrystal": 1.6,
    "T_Basalt": 3.0, "T_Cloth": 1.2, "T_Obsidian": 1.6, "T_Soil": 1.8, "T_Mosaic": 1.2, "T_Gold": 1.4,
}
BLUR = {"T_Grass": 1.0, "T_Steppe": 1.0, "T_Snow": 2.0}


def blur_wrap(a: np.ndarray, sigma: float) -> np.ndarray:
    """Gaussian blur with wrap-around (FFT), so the tile stays seamless."""
    if sigma <= 0:
        return a
    h, w = a.shape
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.fftfreq(w)[None, :]
    g = np.exp(-2.0 * (np.pi * sigma) ** 2 * (fx * fx + fy * fy))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def sobel_wrap(h: np.ndarray):
    r = lambda dy, dx: np.roll(np.roll(h, dy, 0), dx, 1)
    gx = (r(-1, -1) + 2 * r(0, -1) + r(1, -1)) - (r(-1, 1) + 2 * r(0, 1) + r(1, 1))
    gy = (r(-1, -1) + 2 * r(-1, 0) + r(-1, 1)) - (r(1, -1) + 2 * r(1, 0) + r(1, 1))
    return gx / 8.0, gy / 8.0


def normal_map(path: str) -> str:
    name = os.path.splitext(os.path.basename(path))[0]
    rgb = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32) / 255.0
    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    # remove the large-scale brightness (painted light falloff), keep the local relief
    hgt = lum - blur_wrap(lum, rgb.shape[0] / 16.0)
    hgt = blur_wrap(hgt, BLUR.get(name, 1.2))
    scale = rgb.shape[0] / 512.0          # same relief per tile whatever the resolution
    gx, gy = sobel_wrap(hgt)
    s = STRENGTH.get(name, 2.5) * 12.0 * scale
    # image rows go down, texture V goes down too; OpenGL normals: +Y (green) = up in the image
    n = np.dstack([gx * s, -gy * s, np.ones_like(hgt)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    out = ((n * 0.5 + 0.5) * 255.0 + 0.5).clip(0, 255).astype(np.uint8)
    dst = os.path.join(ROOT, name + "_N.png")
    Image.fromarray(out, "RGB").save(dst, optimize=True)
    return dst


def ground_noise(size: int = 256) -> str:
    """Three wrapping value-noise fields (R, G, B at different frequencies) for the ground shader's masks."""
    rng = np.random.default_rng(1234)
    chans = []
    for base in (3, 5, 2):
        acc = np.zeros((size, size), np.float32)
        amp, tot = 1.0, 0.0
        for o in range(4):
            f = base * (2 ** o)
            grid = rng.random((f, f)).astype(np.float32)
            acc += _fft_up(grid, size) * amp  # smooth, wrapping upsample
            tot += amp
            amp *= 0.5
        acc /= tot
        acc = (acc - acc.min()) / (acc.max() - acc.min())
        chans.append(acc)
    img = (np.dstack(chans) * 255.0 + 0.5).astype(np.uint8)
    dst = os.path.join(ROOT, "T_GroundNoise.png")
    Image.fromarray(img, "RGB").save(dst, optimize=True)
    return dst


def _fft_up(grid: np.ndarray, size: int) -> np.ndarray:
    """Smooth, wrapping upsample of a small random grid to size x size (bicubic over a 3x3 tiling)."""
    f = grid.shape[0]
    tiled = np.tile(grid, (3, 3))
    im = Image.fromarray(tiled.astype(np.float32), "F").resize((size * 3, size * 3), Image.BICUBIC)
    return np.asarray(im)[size:2 * size, size:2 * size]


if __name__ == "__main__":
    only = sys.argv[1:]   # tile names, or nothing for all
    srcs = [p for p in sorted(glob.glob(os.path.join(ROOT, "T_*.png")))
            if not p.endswith("_N.png") and "GroundNoise" not in p]
    if only:
        srcs = [p for p in srcs if os.path.splitext(os.path.basename(p))[0] in only]
    for p in srcs:
        print("normal", os.path.relpath(normal_map(p)))
    if only:
        sys.exit(0)
    print("noise", os.path.relpath(ground_noise()))
    sys.exit(0)
