#!/usr/bin/env python3
"""art/textures/T_GroundNoise.png: 512 px seamless RGBA noise for shaders/ground.gdshader.
R = mask for the second ground layer, G = mask for the third, B = macro brightness, A = macro hue.
Each channel is band-limited noise made in the frequency domain, so it tiles exactly.
    python3 tools/textures/make_ground_noise.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
N = 512


def fbm(seed: int, base: float, octaves: int = 4, falloff: float = 0.5) -> np.ndarray:
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(N)[:, None] * N
    fx = np.fft.fftfreq(N)[None, :] * N
    f = np.sqrt(fx * fx + fy * fy)
    out = np.zeros((N, N))
    amp = 1.0
    for o in range(octaves):
        c = base * (2 ** o)  # cycles per tile
        band = np.exp(-((f - c) ** 2) / (2 * (c * 0.45) ** 2))
        spec = (rng.normal(size=(N, N)) + 1j * rng.normal(size=(N, N))) * band
        layer = np.real(np.fft.ifft2(spec))
        out += amp * layer / (layer.std() + 1e-9)
        amp *= falloff
    # rank-normalise to an even 0..1 spread so shader thresholds mean the same everywhere
    flat = out.ravel()
    ranks = np.empty_like(flat)
    ranks[np.argsort(flat)] = np.linspace(0.0, 1.0, flat.size)
    return ranks.reshape(N, N)


def main() -> None:
    ch = [fbm(11, 3.0), fbm(23, 4.0), fbm(37, 2.0, 3), fbm(41, 1.5, 3)]
    img = np.stack([np.clip(c * 255 + 0.5, 0, 255).astype(np.uint8) for c in ch], -1)
    path = ROOT / "art" / "textures" / "T_GroundNoise.png"
    Image.fromarray(img, "RGBA").save(path, optimize=True)
    print(path.relative_to(ROOT))


if __name__ == "__main__":
    main()
