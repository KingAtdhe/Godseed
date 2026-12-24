"""Rain on the mountains: droplets run down a height field, cut gullies and leave sharp ridges (numba, a few seconds)."""
import numpy as np
from numba import njit


@njit(cache=True)
def rain(H, mask, n, seed, cap=5.0, dep=.10, ero=.45, evap=.015, inertia=.12, steps=70):
    np.random.seed(seed); N = H.shape[0]
    for _ in range(n):
        x = np.random.random() * (N - 3) + 1; y = np.random.random() * (N - 3) + 1
        if mask[int(y), int(x)] < .15: continue
        dx = dy = 0.; v = 1.; w = 1.; s = 0.
        for _s in range(steps):
            i, j = int(y), int(x); u, q = x - j, y - i; a, b, c, d = H[i, j], H[i, j + 1], H[i + 1, j], H[i + 1, j + 1]
            gx = (b - a) * (1 - q) + (d - c) * q; gy = (c - a) * (1 - u) + (d - b) * u; h = a * (1 - u) * (1 - q) + b * u * (1 - q) + c * (1 - u) * q + d * u * q
            dx = dx * inertia - gx * (1 - inertia); dy = dy * inertia - gy * (1 - inertia); l = (dx * dx + dy * dy) ** .5
            if l < 1e-6: break
            dx /= l; dy /= l; x2, y2 = x + dx, y + dy
            if x2 < 1 or y2 < 1 or x2 > N - 3 or y2 > N - 3: break
            i2, j2 = int(y2), int(x2); u2, q2 = x2 - j2, y2 - i2; h2 = H[i2, j2] * (1 - u2) * (1 - q2) + H[i2, j2 + 1] * u2 * (1 - q2) + H[i2 + 1, j2] * (1 - u2) * q2 + H[i2 + 1, j2 + 1] * u2 * q2
            dh = h2 - h; C = max(-dh, .01) * v * w * cap
            if s > C or dh > 0:
                g = min(dh, s) if dh > 0 else (s - C) * dep; s -= g; H[i, j] += g * (1 - u) * (1 - q); H[i, j + 1] += g * u * (1 - q); H[i + 1, j] += g * (1 - u) * q; H[i + 1, j + 1] += g * u * q
            else:
                g = min((C - s) * ero, -dh) * mask[i, j]; s += g
                for a_ in range(-1, 3):
                    for b_ in range(-1, 3):
                        r = 1.6 - ((a_ - q) ** 2 + (b_ - u) ** 2) ** .5
                        if r > 0 and 0 <= i + a_ < N and 0 <= j + b_ < N: H[i + a_, j + b_] -= g * r / 7.2
            v = max(0., v * v - dh * 9.) ** .5; w *= 1 - evap; x, y = x2, y2
    return H
