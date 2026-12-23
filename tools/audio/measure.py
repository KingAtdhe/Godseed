#!/usr/bin/env python3
"""Measures every file in audio/: length, LUFS, true peak, silence at the start, and (music) the loop seam.
   python3 tools/audio/measure.py [kind]      kind = music | sfx | voice | ambient (all if left out)
LUFS: BS.1770 over the whole file; `short` is the loudest 400 ms (the number that matters for effects).
Seam: loudness of the last and first second of a loop, and the sample jump where it wraps."""
import sys, glob, os, warnings
import numpy as np, soundfile as sf, pyloudnorm as pl
from scipy.signal import resample_poly
warnings.filterwarnings("ignore")
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "audio")
# god lines that are whispered and stay 3 dB under the others (levels.py, process_new.py)
WHISPER = {"aurum_stage1", "verdant_stage1", "tide_stage1", "tide_greet_soft", "aurum_greet_soft"} \
    | {f"{d}_chapter{i}" for d in ("ember", "tide", "verdant", "umbra", "aurum") for i in (1, 2, 3)} | {"umbra_chapter7", "umbra_chapter10"}
db = lambda v: 20 * np.log10(max(float(v), 1e-6))


def measure(path):
    x, sr = sf.read(path, always_2d=True)
    n = len(x)
    peak = db(max(np.abs(resample_poly(x[i:i + sr * 10], 4, 1, axis=0)).max() for i in range(0, n, sr * 10)))
    pad = np.vstack([x, np.zeros((max(0, int(sr * 0.4) - n + 1), x.shape[1]))])
    m = pl.Meter(sr, block_size=0.4)
    lufs = m.integrated_loudness(pad)
    k = x.copy()
    for f in m._filters.values():
        k = np.column_stack([f.apply_filter(k[:, i]) for i in range(k.shape[1])])
    w = int(sr * 0.4)
    c = np.cumsum(np.vstack([np.zeros((1, k.shape[1])), np.vstack([k, np.zeros((max(0, w - n), k.shape[1]))]) ** 2]), axis=0)
    e = ((c[w:] - c[:-w]) / w).sum(axis=1)
    short = -0.691 + 10 * np.log10(max(e.max(), 1e-10))
    mono = np.abs(x).max(axis=1)
    loud = np.nonzero(mono > mono.max() * 0.05)[0]     # first sample within 26 dB of the peak
    lead = loud[0] / sr * 1000
    tail = (n - loud[-1]) / sr * 1000
    first, last = x[:sr], x[-sr:]
    return dict(sec=n / sr, sr=sr, ch=x.shape[1], lufs=lufs, short=short, peak=peak, lead=lead, tail=tail,
                head_db=db(np.sqrt((first ** 2).mean())), tail_db=db(np.sqrt((last ** 2).mean())),
                jump=db(np.abs(x[0] - x[-1]).max()))


if __name__ == "__main__":
    if sys.argv[1:2] == ["--wav"]:                     # one recording, for example the mix from tests/probes/sound_probe.gd
        for p in sys.argv[2:]:
            print(os.path.basename(p), {a: round(float(b), 1) for a, b in measure(p).items() if a in ("sec", "lufs", "short", "peak")})
        sys.exit()
    kinds = sys.argv[1:] or ["music", "ambient", "sfx", "voice"]
    for k in kinds:
        rows = [(os.path.basename(p)[:-4], measure(p)) for p in sorted(glob.glob(f"{ROOT}/{k}/*.ogg"))]
        if not rows:
            continue
        print(f"== {k}: {len(rows)} files")
        print(f"{'name':28}{'sec':>7}{'ch':>3}{'LUFS':>7}{'short':>7}{'peak':>6}{'lead ms':>8}{'tail ms':>8}" + ("  first/last s dB, jump" if k in ("music", "ambient") else ""))
        for n, r in rows:
            print(f"{n:28}{r['sec']:7.2f}{r['ch']:3}{r['lufs']:7.1f}{r['short']:7.1f}{r['peak']:6.1f}{r['lead']:8.0f}{r['tail']:8.0f}"
                  + (f"  {r['head_db']:.0f} / {r['tail_db']:.0f}, {r['jump']:.0f}" if k in ("music", "ambient") else ""))
        for f in ("lufs", "short", "peak", "lead"):
            v = [r[f] for _, r in rows]
            print(f"  {f}: {min(v):.1f} .. {max(v):.1f}, median {np.median(v):.1f}")
