#!/usr/bin/env python3
"""art/textures/T_FieldMask.png: the battlefield's masks (shaders/battle_ground.gdshader), seamless, 512 px.
R big patches with ragged edges, G another set (bare soil), B fine break-up (grain of the borders), A slow light and dark."""
import numpy as np, os
from PIL import Image
N = 512
rs = np.random.RandomState(48)
fx = np.fft.fftfreq(N)[:, None] * N; fy = np.fft.fftfreq(N)[None] * N
r = np.maximum(np.hypot(fx, fy), 1e-6)
def field(lo, hi, slope):
    w = np.where((r >= lo) & (r <= hi), r ** -slope, 0)
    a = np.fft.ifft2(np.fft.fft2(rs.randn(N, N)) * w).real
    o = np.argsort(np.argsort(a.ravel())) / (N * N - 1)     # equalised: a threshold t covers exactly 1 - t of the ground
    return o.reshape(N, N)
im = np.stack([field(2, 90, 1.75), field(3, 120, 1.6), field(24, 200, 0.6), field(1, 12, 1.6)], -1)
p = os.path.join(os.path.dirname(__file__), '../../art/textures/T_FieldMask.png')
Image.fromarray((im * 255).astype('u1'), 'RGBA').save(p); print(p)
