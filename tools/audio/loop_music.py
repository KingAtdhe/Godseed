#!/usr/bin/env python3
"""Makes music files loop without a hole: the themes were made with a fade at both ends, so every 90 s the music died and
came back. This finds two places inside the piece that sound alike (spectrum and beat), cuts there and crossfades over
2 s.   python3 tools/audio/loop_music.py theme_ember ...   (prints where; rewrites audio/music/<name>.ogg)"""
import sys, os
import numpy as np
from scipy.signal import stft, correlate
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from process_new import load, save, SR, ROOT

HOP = 1024


def features(m):
    _, _, z = stft(m, SR, nperseg=4096, noverlap=4096 - HOP, boundary=None)
    p = np.abs(z)
    edges = np.unique(np.geomspace(6, 800, 49).astype(int))
    b = np.log1p(40 * np.stack([p[a:c].mean(axis=0) for a, c in zip(edges[:-1], edges[1:])]))
    on = np.maximum(0, np.diff(b, axis=1, prepend=b[:, :1]))          # attacks: they carry the beat
    f = np.vstack([b - b.mean(axis=1, keepdims=True), 3.0 * on])
    return f / (np.linalg.norm(f, axis=0) + 1e-9), np.sqrt((p ** 2).sum(axis=0))


for name in sys.argv[1:]:
    path = f"{ROOT}/music/{name}.ogg"
    x = load(path, 2)
    m = x.mean(axis=1)
    f, lev = features(m)
    fps = SR / HOP
    w, fade = int(4.0 * fps), 2.0
    # the body: from the end of the fade-in to the start of the fade-out
    dur = len(m) / SR
    k = int(fps)
    run = np.sqrt(np.convolve(lev ** 2, np.ones(k) / k, "same"))
    full = np.nonzero(run > np.sqrt((lev ** 2).mean()) * 10 ** (-4 / 20))[0]
    lo, hi = full[0] + int((0.3 + fade) * fps), full[-1]
    best = (-9, 0, 0)
    for a in range(lo, lo + int(14 * fps)):
        A = f[:, a - w // 2:a + w // 2] if a >= w // 2 else None
        if A is None:
            continue
        for b in range(a + int(45 * fps), hi - w // 2, 2):
            s = float((A[:, ::4] * f[:, b - w // 2:b - w // 2 + A.shape[1]:4]).sum()) / (A.shape[1] / 4)
            s -= 0.15 * abs(np.log(lev[max(0, a - 20):a + 20].mean() / lev[b - 20:b + 20].mean()))
            s += 0.04 * (b - a) / fps / 10                              # a longer loop is worth a little
            if s > best[0]:
                best = (s, a, b)
    s, a, b = best
    a, b = a * HOP + 2048, b * HOP + 2048
    # to the sample: slide the end a little until the two waveforms agree best
    n = int(fade * SR); r = int(0.03 * SR)
    ref, seg = m[a - n:a], m[b - n - r:b + r]
    c = correlate(seg, ref, "valid", "fft")
    shift = int(np.argmax(c)) - r
    b += shift
    corr = float(np.corrcoef(m[a - n:a], m[b - n:b])[0, 1])
    t = np.linspace(0, np.pi / 2, n)[:, None]
    out = x[a:b].copy()
    cs, sn = np.cos(t), np.sin(t)
    if corr > 0.3:                                                     # alike to the wave: equal gain, not equal power
        cs, sn = cs ** 2, sn ** 2
    out[-n:] = x[b - n:b] * cs + x[a - n:a] * sn
    save(out, path, 5)
    print(f"{name}: {dur:.1f} s -> {len(out) / SR:.2f} s, from {a / SR:.2f} to {b / SR:.2f}, likeness {s:.2f}, wave {corr:.2f}")
