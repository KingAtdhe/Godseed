#!/usr/bin/env python3
"""Turns raw ElevenLabs takes into game files.   python3 tools/audio/process_new.py <folder of sfx__ / ambient__ / voice__name.mp3>
Effects: mono, the silence before the first sound cut (so a button answers at once) and the dead tail, short fades, peak at -3 dB.
God lines: mono, silence cut (gently: a whisper starts softly), -16 LUFS, whispers -19, peak at most -1 dB.
Beds: mono, rare loud events held down (a bed must not jump out), 
re-cut to about 22 s from its own pieces, the loop closed by a crossfade, -24 LUFS."""
import sys, os, glob, subprocess, tempfile
import numpy as np, soundfile as sf, pyloudnorm as pl
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from measure import WHISPER, ROOT
SR = 44100


def load(path, ch=1):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", str(ch), "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, ch).astype(np.float64)


def save(x, path, q=5):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav") as t:
        sf.write(t.name, x, SR, subtype="FLOAT")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", t.name, "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", str(q), path], check=True)


def env_db(x, ms=5):
    w = max(1, int(SR * ms / 1000))
    e = np.sqrt(np.convolve((x ** 2).max(axis=1), np.ones(w) / w, "same"))
    return 20 * np.log10(e / e.max() + 1e-9)


def trim(x, head_db=-32, tail_db=-48):
    e = env_db(x)
    on = np.nonzero(e > head_db)[0]
    a = max(0, on[0] - int(SR * 0.004))
    b = min(len(x), np.nonzero(e > tail_db)[0][-1] + int(SR * 0.03))
    x = x[a:b].copy()
    f = int(SR * 0.002); x[:f] *= np.linspace(0, 1, f)[:, None]
    g = min(len(x) // 3, int(SR * 0.04)); x[-g:] *= np.cos(np.linspace(0, np.pi / 2, g))[:, None] ** 2
    return x


def hold_down(x, over=8.0):
    """A slow compressor: whatever stands more than `over` dB above the bed's usual level is brought back to it."""
    w = int(SR * 0.05)
    e = np.sqrt(np.convolve((x ** 2).mean(axis=1), np.ones(w) / w, "same")) + 1e-9
    top = np.median(e) * 10 ** (over / 20)
    g = np.minimum(1.0, top / e)
    k = int(SR * 0.06)
    g = np.convolve(np.pad(g, k, mode="wrap"), np.hanning(2 * k + 1) / np.hanning(2 * k + 1).sum(), "valid")
    return x * g[:, None]


def close_loop(x, secs=1.0):
    """The last second fades out over the first one: the end runs into the start without a seam."""
    n = int(SR * secs)
    t = np.linspace(0, np.pi / 2, n)[:, None]
    out = x[:-n].copy()
    out[:n] = out[:n] * np.sin(t) + x[-n:] * np.cos(t)
    return out


def tame(x):
    """Peak at -3 dB; a sound that is one thin spike over a quiet body gets its spike held (at most 8 dB), or it could
    never be brought to the level of the others."""
    x = x / np.abs(x).max()
    w = int(SR * 0.4)
    pad = np.vstack([x, np.zeros((w, x.shape[1]))])[:, 0] ** 2
    c = np.concatenate([[0], np.cumsum(pad)])
    body = 10 * np.log10(((c[w:] - c[:-w]) / w).max())
    lift = 10 ** (np.clip(-16 - body, 0, 8) / 20)
    a = int(SR * 0.0015)
    e = np.maximum.reduce([np.roll(np.abs(x[:, 0]), k) for k in range(-a, a + 1, 4)] + [np.abs(x[:, 0])])
    g = np.minimum(1.0, 1.0 / np.maximum(e * lift, 1e-9))
    k = np.hanning(2 * a + 1); g = np.minimum(g, np.convolve(np.pad(g, a, mode="edge"), k / k.sum(), "valid"))
    x = x * lift * g[:, None]
    return x * 10 ** (-3 / 20) / np.abs(x).max()


def hold_peaks(x, most, top):
    """A line of a few sharp consonants over a soft voice stays under the others: its peaks are held by at most `most` dB
    (2 ms), what is still over `top` after that lowers the whole line."""
    top = max(top, np.abs(x).max() * 10 ** (-most / 20))
    a = int(SR * 0.002)
    e = np.maximum.reduce([np.roll(np.abs(x[:, 0]), k) for k in range(-a, a + 1, 4)] + [np.abs(x[:, 0])])
    k = np.hanning(2 * a + 1)
    g = np.convolve(np.pad(np.minimum(1.0, top / np.maximum(e, 1e-9)), a, mode="edge"), k / k.sum(), "valid")
    x = x * g[:, None]
    return x * min(1.0, 10 ** (-1 / 20) / np.abs(x).max())


def longer(x, secs=22.0, seed=5):
    """A short bed repeats its one bird every few seconds. Random pieces of it, crossfaded in a new order, do not."""
    r = np.random.default_rng(seed)
    n, f = len(x), SR
    t = np.linspace(0, np.pi / 2, f)[:, None]
    out = np.zeros((0, x.shape[1])); last = 0
    while len(out) < secs * SR + f:
        a = int(r.integers(0, n))
        while min((a - last) % n, (last - a) % n) < n // 5:   # not simply going on where the last piece stopped
            a = int(r.integers(0, n))
        m = int(r.uniform(4.0, min(6.5, n / SR - 0.5)) * SR)
        piece = np.take(x, np.arange(a, a + m), axis=0, mode="wrap")
        last = (a + m) % n
        if len(out):
            piece[:f] = piece[:f] * np.sin(t) + out[-f:] * np.cos(t)
            out = out[:-f]
        out = np.vstack([out, piece])
    return close_loop(out)


if __name__ == "__main__":
    for p in sorted(glob.glob(sys.argv[1] + "/*.mp3")):
        kind, name = os.path.basename(p)[:-4].split("__")
        x = load(p)
        n0 = len(x) / SR
        if kind == "ambient":
            x = longer(close_loop(hold_down(x)))
            x *= 10 ** ((-24 - pl.Meter(SR).integrated_loudness(x)) / 20)
            pk = np.abs(x).max()
            x *= min(1.0, 0.8 / pk)
        elif kind == "voice":
            x = trim(x, -42, -50)
            x *= 10 ** (((-19 if name in WHISPER else -16) - pl.Meter(SR).integrated_loudness(x)) / 20)
            x = hold_peaks(x, 4.0, 10 ** (-1 / 20))
        else:
            x = tame(trim(x, -30 if name == "research" else -32))
        save(x, f"{ROOT}/{kind}/{name}.ogg", 3 if kind == "ambient" else 5)
        print(f"{kind}/{name}: {n0:.2f} -> {len(x) / SR:.2f} s")
