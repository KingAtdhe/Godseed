#!/usr/bin/env python3
"""Paints the interface's metal, wood and enamel by code (interface round 50, 24 Dec 2026): no bought pictures, no credits.
Every plate is a distance field: a rounded moulding lit from the upper left with a gold ramp, over faces of dark walnut or
enamel. Output: art/ui/skin (nine-patches and three-piece plates; the margins stand in UiSkin).
  python3 tools/ui/paint_skin.py [out dir] [only these names ...]
"""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "art/ui/skin")
ONLY = set(sys.argv[2:])
SS = 3                     # painted three times as large, then shrunk
rng = np.random.default_rng(50)

GOLD = np.array([[0.00, 38, 20, 6], [0.22, 92, 54, 18], [0.45, 168, 112, 44], [0.62, 226, 172, 84], [0.80, 252, 218, 142],
                 [1.00, 255, 246, 214]], float)
BRONZE = np.array([[0.00, 20, 14, 10], [0.3, 60, 42, 26], [0.55, 112, 82, 52], [0.8, 158, 124, 84], [1.0, 206, 178, 136]], float)
STEEL = np.array([[0.00, 22, 22, 24], [0.3, 62, 62, 66], [0.55, 104, 104, 108], [0.8, 142, 142, 146], [1.0, 186, 186, 190]], float)
WHITE = np.array([[0.00, 40, 40, 40], [0.22, 96, 96, 96], [0.45, 158, 158, 158], [0.62, 206, 206, 206], [0.80, 238, 238, 238],
                  [1.00, 255, 255, 255]], float)


def ramp(t, r):
    t = np.clip(t, 0, 1)
    return np.stack([np.interp(t, r[:, 0], r[:, i]) for i in (1, 2, 3)], -1)


def grain(h, w, lo, hi, sx=1.0, sy=1.0):
    """Noise that repeats at the edges (band-passed white noise), about -1..1. sx, sy > 1 draw it out."""
    f = np.fft.fft2(rng.standard_normal((h, w)))
    fy, fx = np.meshgrid(np.fft.fftfreq(h) * sy, np.fft.fftfreq(w) * sx, indexing="ij")
    r = np.hypot(fx, fy)
    f *= np.exp(-(r / hi) ** 2) * (1 - np.exp(-(r / lo) ** 2))
    n = np.real(np.fft.ifft2(f))
    return n / (n.std() * 2.2 + 1e-9)


def grid(w, h):
    y, x = np.mgrid[0:h * SS, 0:w * SS].astype(float)
    return (x + 0.5) / SS, (y + 0.5) / SS


def sd_cut(x, y, w, h, m, cut):
    """Distance into a rectangle with chamfered corners (positive inside), `m` in from the picture's edge."""
    dx = np.minimum(x - m, w - m - x)
    dy = np.minimum(y - m, h - m - y)
    return np.minimum(np.minimum(dx, dy), (dx + dy - cut) / np.sqrt(2))


def sd_round(x, y, w, h, m, r):
    qx = np.abs(x - w / 2) - (w / 2 - m - r)
    qy = np.abs(y - h / 2) - (h / 2 - m - r)
    return r - (np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0))


def cover(d):
    return np.clip(d * SS * 0.8 + 0.5, 0, 1)


def moulding(sd, a, b, pal, lift=1.0, light=(-0.45, -0.89), tone=0.0):
    """A half-round bar of metal between the distances a and b inside `sd`: its colour and cover."""
    gy, gx = np.gradient(nd.gaussian_filter(sd, 0.6 * SS))
    n = np.hypot(gx, gy) + 1e-9
    gx, gy = gx / n, gy / n
    u = np.clip((sd - a) / (b - a), 0, 1) * 2 - 1       # -1 outer lip .. 1 inner lip
    slope = -u * lift                                   # the bar falls away from its crown
    nx, ny = gx * slope, gy * slope                     # (the outside faces away from the middle)
    nz = np.sqrt(np.maximum(0.0, 1 - np.clip(nx * nx + ny * ny, 0, 0.96)))
    lam = nx * -light[0] * -1 + ny * -light[1] * -1
    t = 0.47 + 0.42 * lam + 0.10 * nz + tone + 0.12 * gy + 0.05 * gx      # (the upper and left bars stand in the light)
    t += 0.35 * np.exp(-((lam - 0.62) / 0.13) ** 2) + 0.10 * np.exp(-((lam + 0.75) / 0.12) ** 2)
    t += 0.05 * grain(*sd.shape, 0.01, 0.12)
    return ramp(t, pal), cover(sd - a) * cover(b - sd)


class Pic:
    def __init__(s, w, h):
        s.w, s.h = w, h
        s.rgb = np.zeros((h * SS, w * SS, 3))
        s.a = np.zeros((h * SS, w * SS))

    def over(s, col, a):
        col = np.broadcast_to(np.asarray(col, float), s.rgb.shape)
        na = a + s.a * (1 - a)
        s.rgb = np.where(na[..., None] > 1e-6, (col * a[..., None] + s.rgb * (s.a * (1 - a))[..., None]) / np.maximum(na, 1e-6)[..., None], s.rgb)
        s.a = na

    def light(s, k):
        s.rgb = np.clip(s.rgb * k[..., None], 0, 255)

    def save(s, name):
        if ONLY and name not in ONLY:
            return
        pm = np.dstack([s.rgb * s.a[..., None], s.a * 255])
        pm = pm.reshape(s.h, SS, s.w, SS, 4).mean((1, 3))
        a = pm[..., 3:] / 255
        rgb = np.where(a > 1e-4, pm[..., :3] / np.maximum(a, 1e-4), 0)
        # colour carried a little outside the edge, so filtering brings in no black
        solid = a[..., 0] > 0.02
        if not solid.all() and solid.any():
            i = nd.distance_transform_edt(~solid, return_distances=False, return_indices=True)
            rgb = rgb[i[0], i[1]]
        im = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), pm[..., 3:]]).round().astype(np.uint8), "RGBA")
        im.save(os.path.join(OUT, name + ".png"), optimize=True)
        print("%-18s %dx%d" % (name, s.w, s.h))


def walnut(w, h, base, amp=0.10):
    """A dark oiled board: long grain, a few pores. Repeats."""
    g = 0.75 * grain(h * SS, w * SS, 0.001, 0.010, 1.6, 0.5) + 0.42 * grain(h * SS, w * SS, 0.006, 0.05, 3.2, 0.7) \
        + 0.22 * grain(h * SS, w * SS, 0.05, 0.25)
    return np.array(base, float) * (1 + amp * g)[..., None]


def diamond(p, x, y, cx, cy, r, pal=GOLD):
    """A small faceted stud."""
    d = r - (np.abs(x - cx) + np.abs(y - cy))
    p.over((24, 13, 6), cover(d + 2.4) * 0.9)
    f = np.where(y < cy, np.where(x < cx, 0.98, 0.72), np.where(x < cx, 0.52, 0.24))
    p.over(ramp(f, pal), cover(d))


# ------------------------------------------------------------------------------------------------ panels

def panel(name, w, m, small=False, grand=False, rim=False):
    x, y = grid(w, w)
    p = Pic(w, w)
    cut = 11 if small else 20
    s = sd_cut(x, y, w, w, 5, cut)
    if not rim:
        p.over((0, 0, 0), np.clip(nd.gaussian_filter(cover(s), 2.2 * SS), 0, 1) * 0.55)     # a soft edge shadow
    face = walnut(w, w, (50, 37, 30) if not small else (43, 32, 26), 0.075)
    deep = 6 if small else 30
    k = 0.66 + 0.34 * np.clip((s - (7 if small else 13)) / deep, 0, 1) ** 0.7          # darker toward the frame
    p.over(face * k[..., None], cover(s) * (0.95 if small else 0.985) * (not rim))
    if small:
        c, a = moulding(s, 0.5, 4.2, GOLD, 0.95, tone=-0.07)
        p.over((18, 11, 6), cover(s - 3.2) * cover(6.2 - s) * 0.7)
        p.over(c, a)
    else:
        p.over((15, 9, 5), cover(s - 7) * cover(14 - s) * 0.85)
        c, a = moulding(s, 0.4, 8.4, GOLD, 1.0, tone=-0.05)
        p.over(c, a)
        s2 = sd_cut(x, y, w, w, 5 + 13, cut - 5)
        c, a = moulding(s2, 0, 2.1, GOLD, 0.8, tone=-0.14)
        p.over(c, a * 0.85)
        q = 5 + cut * 0.55 + 9.5
        for cx in (q, w - q):
            for cy in (q, w - q):
                diamond(p, x, y, cx, cy, 8.5)
    if grand:   # the old leaf corners, cut from the round-39 rim
        old = Image.open(os.path.join(ROOT, "tools/ui/source/leaf_corner.png")).convert("RGBA")
        c0 = old.resize((78 * SS, 78 * SS), Image.LANCZOS)
        im = np.zeros((w * SS, w * SS, 4))
        t = np.asarray(c0, float)
        n = t.shape[0]
        im[:n, :n], im[:n, -n:], im[-n:, :n], im[-n:, -n:] = t, t[:, ::-1], t[::-1], t[::-1, ::-1]
        p.over(im[..., :3], im[..., 3] / 255)
    p.save(name)


def inset(name, w, tone, rim, a0=1.0):
    """A list row or a slot: a shallow tray in the board."""
    x, y = grid(w, w)
    p = Pic(w, w)
    s = sd_cut(x, y, w, w, 2, 9)
    p.over(walnut(w, w, tone, 0.06), cover(s) * a0)
    p.light(0.80 + 0.20 * np.clip(s / 7, 0, 1) + 0.10 * np.clip(1 - y / 26, 0, 1))
    p.over((0, 0, 0), cover(s) * cover(1.6 - s) * 0.6)
    c, a = moulding(s, 1.2, 3.0, rim, 0.7, tone=-0.10)
    p.over(c, a * 0.8)
    p.save(name)


def card(name, w, h):
    """A portrait card's frame, light grey: the rarity tints it. The window is empty."""
    x, y = grid(w, h)
    p = Pic(w, h)
    s = sd_cut(x, y, w, h, 4, 16)
    c, a = moulding(s, 0.3, 6.6, WHITE, 1.0)
    p.over((10, 6, 4), np.clip(nd.gaussian_filter(cover(s) * cover(8 - s), 2.0 * SS) * 1.2, 0, 1) * 0.75)
    p.over(c, a)
    s2 = sd_cut(x, y, w, h, 13, 12)
    c, a = moulding(s2, 0, 1.8, WHITE, 0.8, tone=-0.1)
    p.over(c, a * 0.9)
    for cx, cy in ((w / 2, 7.5), (w / 2, h - 7.5)):
        diamond(p, x, y, cx, cy, 8, WHITE)
    p.save(name)


# ------------------------------------------------------------------------------------------------ plates

def plate(name, w, h, top, bottom, pal=GOLD, tone=-0.04, gloss=0.16, sunk=False, cut=15, rimw=6.0, stud=True, grit=0.07, shade=0.5, a0=1.0):
    x, y = grid(w, h)
    p = Pic(w, h)
    s = sd_cut(x, y, w, h, 5, cut)
    p.over((0, 0, 0), np.clip(nd.gaussian_filter(cover(sd_cut(x, y - 1.5, w, h, 5, cut)), 2.0 * SS), 0, 1) * shade)
    v = np.clip((y - 8) / (h - 16), 0, 1)
    if sunk:
        v = 1 - v * 0.8
    col = np.array(top, float) * (1 - v)[..., None] + np.array(bottom, float) * v[..., None]
    col *= (1 + grit * grain(h * SS, w * SS, 0.004, 0.07, 0.25, 2.0))[..., None]
    p.over(col, cover(s) * a0)
    hl = np.clip(1 - np.abs(s - rimw - 2.6) / 1.3, 0, 1) * np.clip(1 - (y - 6) / (h * 0.30), 0, 1)
    if sunk:    # pressed in: dark under the upper edge
        p.light(1 - 0.45 * np.clip(1 - (s - rimw) / 11, 0, 1) * np.clip(1.25 - y / h, 0, 1))
    else:
        p.over((255, 236, 200), hl * gloss * 2.0)
        sheen = np.clip(1 - (y - rimw - 4) / (h * 0.42), 0, 1) * cover(s - rimw - 1)
        p.over((255, 232, 190), sheen * gloss * 0.45)
    p.over((14, 8, 4), cover(s - rimw + 0.8) * cover(rimw + 2.2 - s) * 0.8)
    c, a = moulding(s, 0.2, rimw, pal, 1.0, tone=tone)
    p.over(c, a)
    if stud:
        for cx in (10.5, w - 10.5):
            diamond(p, x, y, cx, h / 2, 9.5, pal)
    p.save(name)


def thin(name, w, h, face, a0, rim, cut=None, part="both", w0=2.6):
    """A slim tag for names on the map and lines over the picture: pointed ends, a hair of gold."""
    x, y = grid(w, h)
    p = Pic(w, h)
    cut = h * 0.36 if cut is None else cut
    s = sd_cut(x, y, w, h, 4, cut)
    if part != "rim":
        if part == "both":
            p.over((0, 0, 0), np.clip(nd.gaussian_filter(cover(s), 2.2 * SS), 0, 1) * 0.45)
        v = np.clip(y / h, 0, 1)
        col = np.array(face, float)[None, None] * (1.12 - 0.30 * v)[..., None]
        p.over(col, cover(s) * a0)
    if part != "face":
        if part == "rim":
            p.over((8, 5, 3), cover(s + 1.6) * cover(w0 + 2.2 - s) * 0.55)
        c, a = moulding(s, 0.0, w0, rim, 0.9, tone=-0.04)
        p.over(c, a)
    p.save(name)


def bar(name, w, h, top, bottom, rim=None, a0=1.0):
    x, y = grid(w, h)
    p = Pic(w, h)
    m = 2 if rim is not None else 1
    s = sd_round(x, y, w, h, m, h / 2 - m)
    v = np.clip((y - m) / (h - 2 * m), 0, 1)
    col = np.array(top, float) * (1 - v)[..., None] + np.array(bottom, float) * v[..., None]
    p.over(col, cover(s) * a0)
    if rim is not None:
        p.light(1 - 0.6 * np.clip(1 - (s - 4) / 7, 0, 1) * np.clip(1.4 - v * 1.4, 0, 1))
        c, a = moulding(s, 0, 4.2, rim, 0.95, tone=-0.08)
        p.over(c, a)
    else:
        p.over((255, 255, 255), np.clip(1 - np.abs(v - 0.27) / 0.15, 0, 1) * cover(s - 3) * 0.42)
        p.over((0, 0, 0), np.clip(1 - s / 2.2, 0, 1) * cover(s) * 0.35)
    p.save(name)


# ------------------------------------------------------------------------------------------------ round things

def medal(name, d, inner, outer, pal=GOLD, rimw=11.0, notch=True, tone=-0.02, glow=None):
    x, y = grid(d, d)
    p = Pic(d, d)
    c0 = d / 2
    r = np.hypot(x - c0, y - c0)
    R = d / 2 - 9
    s = R - r
    p.over((0, 0, 0), np.clip(1 - (np.hypot(x - c0, y - c0 - 2) - R + 5) / 13, 0, 1) ** 1.6 * 0.62)
    if glow is not None:
        p.over(glow, np.clip(1 - np.abs(r - R) / 9, 0, 1) ** 1.5 * 0.7)
    t = np.clip(np.hypot(x - c0 * 0.92, y - c0 * 0.74) / (R * 1.12), 0, 1)
    face = np.array(inner, float) * (1 - t)[..., None] + np.array(outer, float) * t[..., None]
    face *= (1 + 0.07 * grain(d * SS, d * SS, 0.004, 0.09, 0.4, 1.6))[..., None]
    p.over(face, cover(s))
    p.over((8, 5, 3), np.clip(1 - (s - rimw) / 9, 0, 1) * cover(s) * 0.75)
    c, a = moulding(s, 0.2, rimw, pal, 1.0, tone=tone)
    p.over(c, a)
    c, a = moulding(s, rimw + 2.2, rimw + 4.2, pal, 0.8, tone=tone - 0.15)
    p.over(c, a * 0.8)
    if notch:
        for cx, cy in ((c0, c0 - R + 5), (c0, c0 + R - 5), (c0 - R + 5, c0), (c0 + R - 5, c0)):
            diamond(p, x, y, cx, cy, rimw * 0.95, pal)
    p.save(name)


def ring(name, d, rimw, pal, notch=False, inner_line=True):
    """An empty ring (the round map's frame, the god's portrait)."""
    x, y = grid(d, d)
    p = Pic(d, d)
    c0 = d / 2
    r = np.hypot(x - c0, y - c0)
    R = d / 2 - 12
    s = R - r
    p.over((0, 0, 0), np.clip(1 - np.abs(s - rimw * 0.5) / (rimw * 0.5 + 10), 0, 1) ** 1.3 * 0.75)
    c, a = moulding(s, 0.2, rimw, pal, 1.0)
    p.over((20, 12, 6), cover(s) * cover(rimw + 4 - s) * 0.95)
    p.over(c, a)
    if inner_line:
        c, a = moulding(s, rimw + 3.5, rimw + 6, pal, 0.8, tone=-0.12)
        p.over(c, a)
    if notch:
        for k in range(8):
            t = k * np.pi / 4
            big = k % 2 == 0
            diamond(p, x, y, c0 + (R - rimw * 0.5) * np.sin(t), c0 - (R - rimw * 0.5) * np.cos(t), 13 if big else 7, pal)
    p.save(name)


def arc(name, d, w):
    """A white ring for round progress (tinted, filled by angle)."""
    x, y = grid(d, d)
    p = Pic(d, d)
    s = d / 2 - 2 - np.hypot(x - d / 2, y - d / 2)
    u = np.clip(s / w, 0, 1)
    p.over(np.repeat((170 + 85 * np.sin(np.pi * u))[..., None], 3, -1), cover(s) * cover(w - s))
    p.save(name)


def glow(name, d):
    x, y = grid(d, d)
    p = Pic(d, d)
    r = np.hypot(x - d / 2, y - d / 2) / (d / 2)
    p.over((255, 255, 255), np.clip(1 - r, 0, 1) ** 2.2)
    p.save(name)


def rule(name, w, h):
    """A thin rule with a stud in the middle, fading out at both ends."""
    x, y = grid(w, h)
    p = Pic(w, h)
    k = np.clip(1 - np.abs(x - w / 2) / (w / 2), 0, 1) ** 0.8
    p.over((10, 6, 3), cover(2.2 - np.abs(y - h / 2 - 1)) * k * 0.8)
    p.over((214, 162, 84), cover(1.1 - np.abs(y - h / 2)) * k)
    for o, r in ((0, 7.5), (-17, 3.6), (17, 3.6)):
        diamond(p, x, y, w / 2 + o, h / 2, r)
    p.save(name)


def shade(name, w, h):
    """The dark fall under the top row: no box, the map goes on under it."""
    im = np.zeros((h, w, 4), np.uint8)
    v = np.linspace(0, 1, h)
    im[..., :3] = (14, 9, 7)
    im[..., 3] = (np.clip(1 - v, 0, 1) ** 1.5 * 205)[:, None]
    if not ONLY or name in ONLY:
        Image.fromarray(im, "RGBA").save(os.path.join(OUT, name + ".png"))
        print(name)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    panel("panel", 384, 64)
    panel("panel_grand", 384, 78, grand=True)
    panel("panel_rim", 384, 64, rim=True)
    panel("panel_grand_rim", 384, 78, grand=True, rim=True)
    panel("panel_small", 128, 28, small=True)
    inset("row", 96, (66, 50, 40), BRONZE)
    inset("row_gold", 96, (92, 62, 30), GOLD)
    inset("slot", 96, (27, 20, 17), BRONZE)
    card("card", 192, 240)
    plate("button", 384, 112, (94, 69, 52), (50, 35, 27))
    plate("button_primary", 384, 112, (238, 160, 46), (150, 70, 12), gloss=0.34, tone=0.04, grit=0.05)
    plate("button_pressed", 384, 112, (206, 128, 34), (120, 60, 14), sunk=True, tone=0.02, grit=0.05)
    plate("button_disabled", 384, 112, (74, 70, 68), (52, 49, 48), STEEL, tone=-0.14, gloss=0.05)
    plate("tab", 384, 112, (150, 100, 40), (92, 54, 20), gloss=0.2)
    plate("square", 120, 120, (90, 66, 50), (50, 35, 27), stud=False, cut=13)
    plate("square_primary", 120, 120, (238, 160, 46), (150, 70, 12), stud=False, cut=13, gloss=0.34, tone=0.04, grit=0.05)
    plate("square_pressed", 120, 120, (206, 128, 34), (120, 60, 14), stud=False, cut=13, sunk=True, grit=0.05)
    plate("square_disabled", 120, 120, (74, 70, 68), (52, 49, 48), STEEL, stud=False, cut=13, tone=-0.14, gloss=0.05)
    thin("plaque", 256, 80, (36, 27, 22), 0.90, GOLD)
    thin("plaque_face", 256, 80, (244, 244, 244), 1.0, GOLD, part="face")
    thin("plaque_rim", 256, 80, (0, 0, 0), 0.0, GOLD, part="rim", w0=3.4)
    thin("chip", 256, 80, (26, 19, 16), 0.80, BRONZE, cut=24, w0=2.4)
    bar("bar", 308, 47, (26, 19, 16), (44, 33, 27), GOLD)
    bar("bar_gold", 298, 34, (255, 206, 104), (206, 116, 26))
    bar("bar_blue", 296, 36, (120, 206, 255), (32, 104, 206))
    bar("bar_white", 298, 34, (255, 255, 255), (190, 190, 190))
    medal("medal", 168, (104, 78, 60), (38, 27, 22))
    medal("medal_big", 208, (148, 100, 54), (52, 32, 20), rimw=14)
    medal("medal_on", 168, (232, 156, 52), (118, 56, 14), tone=0.05)
    medal("medal_off", 168, (78, 74, 72), (40, 38, 37), STEEL, tone=-0.08, notch=False)
    medal("badge", 64, (240, 78, 52), (150, 22, 14), rimw=6, notch=False)
    medal("badge_gold", 64, (150, 214, 84), (44, 110, 28), rimw=6, notch=False)
    medal("gem", 96, (52, 40, 33), (24, 17, 14), rimw=7, notch=False)
    ring("ring_god", 208, 13, GOLD)
    ring("map_ring", 352, 13, GOLD, notch=True)
    arc("arc", 192, 13)
    glow("glow", 128)
    rule("rule", 640, 26)
    shade("shade_top", 8, 128)
