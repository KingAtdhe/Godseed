#!/usr/bin/env python3
"""Footsteps, made by calculation (numpy, scipy, soundfile; no recordings, no credits): audio/sfx/step_<kind>_<a..d>.ogg.
   soft    boot on grass, earth, sand, snow: a dull heel, a rustle of blades, the ball of the foot after it
   hard    boot on rock and paving: a short knock with two stony tones and grit
   armour  a mailed foot: the earth step with the clink of rings and plates over it
   heavy   a god or a Behemoth: a deep thud, the ground giving way, crumbs of earth after it
Always the same files (fixed seeds).  python3 tools/audio/make_steps.py ; then tools/audio/levels.py and tools/import.sh"""
import os
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt
SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "audio", "sfx")


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def t(sec):
    return np.arange(int(sec * SR)) / SR


def put(y, x, at, g=1.0):
    i = int(at * SR); n = min(len(x), len(y) - i)
    y[i:i + n] += g * x[:n]


def thud(rng, f0, f1, sec, drop):
    """a body that is struck: a falling low tone with a soft front"""
    s = t(sec); f = f1 + (f0 - f1) * np.exp(-s / drop)
    return np.sin(2 * np.pi * np.cumsum(f) / SR + rng.uniform(0, 0.4)) * np.exp(-s / (sec * 0.22)) * np.minimum(1, s / 0.004)


def grains(rng, sec, n, lo, hi, dur=(0.002, 0.008), decay=0.4):
    """blades, sand, crumbs: many tiny bursts of noise, thinning out"""
    y = np.zeros(int(sec * SR))
    for _ in range(n):
        d = rng.uniform(*dur); at = min(rng.exponential(sec * decay), sec - d - 0.001)
        g = rng.standard_normal(int(d * SR)); g *= np.hanning(len(g))
        put(y, g, at, rng.uniform(0.2, 1.0) * np.exp(-at / (sec * 0.5)))
    return band(y, lo, hi)


def ring(rng, freqs, decay):
    s = t(decay * 6)
    return sum(rng.uniform(0.4, 1.0) * np.sin(2 * np.pi * f * s + rng.uniform(0, 6.28)) * np.exp(-s / (decay * rng.uniform(0.6, 1.2))) for f in freqs) \
        * np.minimum(1, s / 0.0008)


def norm(x, p=1.0):
    return x / max(np.abs(x).max(), 1e-9) * p


def soft(rng, sec=0.26):
    y = np.zeros(int(sec * SR)); toe = rng.uniform(0.055, 0.08)
    put(y, norm(thud(rng, rng.uniform(150, 185), 75, 0.12, 0.02)), 0.004, 0.32)
    put(y, norm(grains(rng, 0.14, 90, 300, 2600)), 0.004, 0.8)
    put(y, norm(thud(rng, 210, 110, 0.08, 0.015)), toe, 0.18)
    put(y, norm(grains(rng, 0.13, 70, 600, 4200)), toe, 0.5)
    return y


def hard(rng, sec=0.24):
    y = np.zeros(int(sec * SR)); toe = rng.uniform(0.05, 0.07); f = rng.uniform(0.92, 1.1)
    knock = norm(band(rng.standard_normal(int(0.02 * SR)) * np.exp(-t(0.02) / 0.004), 700, 5000))
    put(y, norm(thud(rng, 260 * f, 140, 0.07, 0.01)), 0.003, 0.45)
    put(y, knock, 0.003, 0.7)
    put(y, norm(ring(rng, [640 * f, 1180 * f, 1910 * f], 0.012)), 0.003, 0.4)
    put(y, knock, toe, 0.32)
    put(y, norm(grains(rng, 0.12, 40, 1500, 7000, (0.001, 0.004))), toe, 0.2)
    return y


def armour(rng, sec=0.34):
    y = np.zeros(int(sec * SR)); put(y, soft(rng), 0.0, 1.0)
    put(y, norm(thud(rng, 170, 80, 0.12, 0.02)), 0.004, 0.2)
    for _ in range(7):
        base = rng.uniform(1900, 3900)
        put(y, norm(ring(rng, [base, base * 1.51, base * 2.27], rng.uniform(0.010, 0.028))), 0.012 + rng.exponential(0.045), rng.uniform(0.05, 0.16))
    return y


def heavy(rng, sec=0.75):
    y = np.zeros(int(sec * SR))
    put(y, norm(thud(rng, rng.uniform(105, 125), 44, 0.5, 0.05)), 0.004, 0.6)
    put(y, norm(thud(rng, 230, 120, 0.16, 0.03)), 0.004, 0.8)            # what a phone's speaker can play of it
    n = band(rng.standard_normal(int(0.4 * SR)), 110, 900) * np.exp(-t(0.4) / 0.08)
    put(y, norm(n), 0.008, 0.9)
    put(y, norm(grains(rng, 0.5, 110, 400, 3200, (0.003, 0.012), 0.35)), 0.05, 0.4)
    return y


for kind, make, n in (("soft", soft, 4), ("hard", hard, 4), ("armour", armour, 4), ("heavy", heavy, 3)):
    for i in range(n):
        rng = np.random.default_rng(4500 + 10 * len(kind) + i + ord(kind[0]))
        y = make(rng); y = sosfilt(butter(2, 40 if kind == 'heavy' else 90, "high", fs=SR, output="sos"), y)
        fade = int(0.03 * SR); y[-fade:] *= np.linspace(1, 0, fade)
        name = f"step_{kind}_{'abcd'[i]}.ogg"
        sf.write(os.path.join(OUT, name), norm(y, 0.7).astype(np.float32), SR, format="OGG", subtype="VORBIS")
        print(name, round(len(y) / SR, 2), "s", os.path.getsize(os.path.join(OUT, name)), "bytes")
