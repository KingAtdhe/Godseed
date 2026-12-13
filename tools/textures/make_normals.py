#!/usr/bin/env python3
"""Normal maps for the art/textures tiles: height from luminance, Sobel slopes, OpenGL (+Y up) convention, which
is what Godot expects. Wrap-around filtering keeps every map as seamless as its colour tile.

    python3 tools/textures/make_normals.py            # all tiles -> art/textures/T_*_N.png
    python3 tools/textures/make_normals.py T_Grass    # one

Per-tile settings: `strength` (slope gain), `blur` (pre-blur in px, so painted noise doesn't become fizz),
`invert` (bright = low, e.g. for dark grout that should read as the high part... rarely), `large` (weight of a
second, wider height pass that gives big shapes like cobbles and bricks their bevel).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TEX = ROOT / "art" / "textures"

SETTINGS = {
    "T_Grass":        dict(strength=2.2, blur=1.0, large=0.6),
    "T_Steppe":       dict(strength=2.4, blur=1.0, large=0.6),
    "T_Snow":         dict(strength=3.2, blur=2.0, large=1.2),
    "T_Marsh":        dict(strength=2.6, blur=1.2, large=0.8),
    "T_Ash":          dict(strength=2.8, blur=1.2, large=1.0),
    "T_Cobblestone":  dict(strength=3.0, blur=1.5, large=1.6),
    "T_StoneWall":    dict(strength=3.0, blur=1.2, large=1.6),
    "T_RoofTiles":    dict(strength=2.6, blur=1.2, large=1.4),
    "T_WoodPlanks":   dict(strength=2.0, blur=1.0, large=1.0),
    "T_Rock":         dict(strength=3.0, blur=1.2, large=1.4),
    "T_HollowCrystal": dict(strength=1.8, blur=1.5, large=1.0),
    "T_Basalt":       dict(strength=3.0, blur=1.2, large=1.4),
}


def blur_wrap(a: np.ndarray, sigma: float) -> np.ndarray:
    """Gaussian blur with wrap-around edges, done in the frequency domain (exactly periodic)."""
    if sigma <= 0:
        return a
    h, w = a.shape
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.fftfreq(w)[None, :]
    g = np.exp(-2.0 * (np.pi ** 2) * (sigma ** 2) * (fx ** 2 + fy ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def sobel_wrap(hgt: np.ndarray) -> tuple:
    r = lambda dy, dx: np.roll(np.roll(hgt, dy, 0), dx, 1)
    gx = (r(1, -1) + 2 * r(0, -1) + r(-1, -1)) - (r(1, 1) + 2 * r(0, 1) + r(-1, 1))
    gy = (r(-1, 1) + 2 * r(-1, 0) + r(-1, -1)) - (r(1, 1) + 2 * r(1, 0) + r(1, -1))
    return gx / 8.0, gy / 8.0


def make(name: str) -> Path:
    s = SETTINGS.get(name, dict(strength=2.5, blur=1.2, large=1.0))
    img = np.asarray(Image.open(TEX / f"{name}.png").convert("RGB")).astype(np.float64) / 255.0
    lum = img @ np.array([0.299, 0.587, 0.114])
    size = lum.shape[0]
    k = size / 512.0  # settings are tuned for 512 px; scale blur radii with the image
    fine = blur_wrap(lum, s["blur"] * k)
    wide = blur_wrap(lum, 6.0 * k)
    hgt = fine + s["large"] * wide
    if s.get("invert"):
        hgt = -hgt
    gx, gy = sobel_wrap(hgt)
    gain = s["strength"] * 8.0 * k  # slope per pixel -> visible bevels
    # OpenGL convention: +X right, +Y up in the image (rows grow downward, so the image Y slope flips)
    nx = -gx * gain
    ny = gy * gain
    nz = np.ones_like(nx)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / ln, ny / ln, nz / ln], -1)
    out = np.clip((n * 0.5 + 0.5) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    path = TEX / f"{name}_N.png"
    Image.fromarray(out, "RGB").save(path, optimize=True)
    return path


def main() -> None:
    names = sys.argv[1:] or [p.stem for p in sorted(TEX.glob("T_*.png")) if not p.stem.endswith("_N")
                             and p.stem != "T_GroundNoise"]
    for n in names:
        p = make(n)
        print(p.relative_to(ROOT))


if __name__ == "__main__":
    main()
