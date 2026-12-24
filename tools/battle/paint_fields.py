#!/usr/bin/env python3
"""art/textures/T_Field_<land>.png: the drawn plan of each battlefield (shaders/battle_ground.gdshader, BattleGround), 512 px for
128 m, seamless. Distances, not masks: an edge stays a clean curve at every zoom (24 Dec 2026).
  R  bare earth: distance to its border, 0.5 = the border, brighter = inside, +-2 m
  G,B  the slope of the land's drawn relief (x, z): lips, ruts, mounds, drifts, banks
  A  water / ice / lava: distance to its shore, 0.5 = the shore, +-4 m
Composed for the camera: x right, z toward the player (down in the picture); they fight within |x| < 14, -18 < z < 12.
  python3 tools/battle/paint_fields.py [preview dir]"""
import numpy as np, os, sys
from PIL import Image
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter as gf, map_coordinates
M = 128.0; N = 2048; OUT = 512; PX = N / M
ax = (np.arange(N) + .5) / PX - M / 2
X, Z = np.meshgrid(ax, ax)
F = np.fft.fftfreq(N) * N


NONE = np.full((N, N), -9.0)


def noise(seed, lo, hi, slope=1.6, stretch=(1, 1), turn=0.0):
    """-1..1, periodic; lo..hi in waves per 128 m."""
    fx, fz = np.meshgrid(F, F); c, s = np.cos(turn), np.sin(turn)
    r = np.maximum(np.hypot((fx * c + fz * s) * stretch[0], (-fx * s + fz * c) * stretch[1]), 1e-6)
    w = np.where((r >= lo) & (r <= hi), r ** -slope, 0)
    a = np.fft.ifft2(np.fft.fft2(np.random.RandomState(seed).randn(N, N)) * w).real
    return np.clip(a / a.std() / 2.2, -1.5, 1.5)


def sdf(mask, cap):
    """Distance in metres, + inside; seamless."""
    p = int(cap * PX) + 8; m = np.pad(mask, p, mode='wrap')
    d = (edt(m) - edt(~m))[p:-p, p:-p] / PX
    return gf(np.clip(d, -cap * 1.2, cap * 1.2), 1.6, mode='wrap')


def path(pts, width, wob=0.5, seed=1, n=600):
    """Distance field of a road or river through pts [(x, z)], positive inside; width a number or one per point."""
    from scipy.interpolate import make_interp_spline
    from scipy.spatial import cKDTree
    pts = np.array(pts, float); t = np.linspace(0, 1, len(pts)); w = np.broadcast_to(np.array(width, float), len(pts))
    u = np.linspace(0, 1, n); q = make_interp_spline(t, pts, k=min(3, len(pts) - 1))(u); wd = np.interp(u, t, w)
    s = 4; P = np.stack([X[::s, ::s].ravel(), Z[::s, ::s].ravel()], 1)
    d, i = cKDTree(q).query(P)
    v = (wd[i] / 2 - d).reshape(N // s, N // s)
    tan = np.gradient(q, axis=0); nr = np.stack([-tan[:, 1], tan[:, 0]], 1); nr /= np.linalg.norm(nr, axis=1, keepdims=True)
    side = ((P - q[i]) * nr[i]).sum(1).reshape(N // s, N // s)
    yy, xx = np.mgrid[0:N, 0:N] / s - 0.375
    up = lambda a: map_coordinates(a, [yy, xx], order=1, mode='nearest')
    return up(v) + noise(seed, 6, 60, 1.3) * wob, up(side)


def disc(x, z, r, seed, k=1.0, rag=.35):
    """A blob, positive inside (metres, about)."""
    return r - np.hypot((X - x) / k, Z - z) + noise(seed, 3, 40, 1.7) * r * rag * 1.25


def worn(x, z, r, seed, k=1.0):
    """A worn place: a few blots run together, ragged like a coast."""
    g = np.random.RandomState(seed); b = NONE
    for i in range(5):
        a = g.rand() * 6.28; d = r * (0 if i == 0 else g.uniform(.6, 1.35)); b = smax(b, r * g.uniform(.38, .72) - np.hypot((X - x - np.cos(a) * d * k) / k, Z - z - np.sin(a) * d * .7))
    return b + noise(seed, 5, 90, 1.25) * r * .34


def smax(*a):
    r = a[0]
    for b in a[1:]:
        h = np.clip(.5 + (r - b) / 1.6, 0, 1); r = b * (1 - h) + r * h + .4 * h * (1 - h)
    return r


ruts = lambda road, side, seed: road - 1.9 * np.exp(-(side / .38) ** 2) * np.clip(noise(seed, 3, 30, 1.4) * 1.6 + .75, 0, 1) - .5 * np.clip(noise(seed + 1, 4, 60, 1.3), 0, 1)
st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def grass():
    road, side = path([(6, 70), (4, 40), (-2, 18), (3, 2), (1, -14), (-5, -32), (-3, -70)], [2.8, 2.8, 3.2, 4.4, 3.4, 2.8, 2.8], .55, 1); road = ruts(road, side, 13)
    B = smax(road, worn(-4, -4, 2.2, 3, 1.5), worn(9.5, -10, 1.7, 4, 1.4), worn(5, 5, 1.6, 5, 1.5), worn(-14, 12, 1.8, 6), worn(-17, -13, 2.4, 7, 1.5))
    L, _ = path([(70, 10), (40, 2), (27, -8), (24, -20), (30, -34), (22, -52), (26, -70)], [3, 3, 2.6, 3.4, 3.6, 3, 3], .5, 9)
    L = smax(L, disc(25, -19, 3.2, 10, 1.3))
    B = smax(B, L + .9)
    H = -.30 * st(-.1, .7, B) - .5 * st(-.4, 1.4, L) - .10 * np.exp(-((np.abs(side) - .85) / .28) ** 2) * st(.2, .8, road) + .22 * noise(11, 2, 14, 1.8) + .02 * noise(12, 60, 240, .8) * st(0, .5, B)
    return B, L, H


def steppe():
    road, side = path([(-8, 70), (-5, 36), (2, 16), (-2, 0), (2, -16), (8, -34), (4, -70)], [3.2, 3.2, 3.6, 5, 4, 3.2, 3.2], .6, 21); road = ruts(road, side, 33)
    B = smax(road, worn(-9, -6, 3.0, 23, 1.6), worn(9, 5, 2.4, 24, 1.6), worn(-20, 10, 3, 25, 1.4), worn(19, -13, 3.6, 26, 1.4), worn(-4, 12, 1.8, 27, 1.5))
    L = NONE.copy()                                                        # a dry stream bed instead of water
    bed, _ = path([(-70, -4), (-40, -10), (-28, -20), (-14, -27), (4, -38), (10, -70)], [4, 4, 4.6, 4.2, 4, 4], .6, 29)
    B = smax(B, bed)
    H = -.26 * st(-.1, .8, B) - .45 * st(0, 1.6, bed) - .10 * np.exp(-((np.abs(side) - .9) / .3) ** 2) * st(.2, .8, road) + .25 * noise(31, 2, 12, 1.8) + .02 * noise(32, 60, 240, .8) * st(0, .5, B)
    return B, L, H


def snow():
    road, side = path([(4, 70), (3, 38), (-2, 17), (2, 1), (-1, -15), (3, -32), (0, -70)], [2.4, 2.4, 2.8, 4.2, 3.2, 2.4, 2.4], .45, 41); road = ruts(road, side, 54)
    B = smax(road, worn(-8, -7, 1.5, 43, 1.7), worn(8, 4, 1.4, 44, 1.6), worn(-21, 8, 1.7, 46, 1.4), worn(16, -18, 1.8, 47, 1.5))
    L = smax(disc(-25, -13, 6.0, 48, 1.35, .25), disc(27, 9, 4.6, 49, 1.3, .25), disc(-15, -24, 2.2, 50, 1.4, .3))
    drift = noise(51, 3, 26, 1.5, (1.0, .30), .5)
    H = -.30 * st(-.35, .8, B) - .42 * st(-1.0, .35, L) - .09 * np.exp(-((np.abs(side) - .8) / .3) ** 2) * st(.2, .7, road) + (.42 * drift + .10 * np.abs(noise(52, 8, 44, 1.2, (1, .4), .5))) * (1 - st(-.2, .6, np.maximum(B, L)))
    H += .012 * noise(53, 50, 200, .6) * st(0, .4, B)
    return B, L, H


def marsh():
    road, side = path([(-6, 70), (-4, 36), (1, 17), (-1, 1), (2, -15), (-3, -34), (0, -70)], [2.6, 2.6, 3, 4.4, 3.4, 2.6, 2.6], .55, 61); road = ruts(road, side, 76)
    L = smax(disc(-19, -6, 5.2, 62, 1.25, .42), disc(20, -11, 5.6, 63, 1.3, .42), disc(17, 11, 3.6, 64, 1.4, .42), disc(-15, 15, 3.0, 65, 1.4, .42), disc(-30, -26, 7, 66, 1.4, .4), disc(9, -25, 3.6, 67, 1.6, .42),
             disc(31, 24, 6, 68, 1.3, .4), disc(-34, 8, 5, 69, 1.2, .4), disc(-9.5, -13.5, 1.5, 70, 1.7, .5), disc(9.5, 1.5, 1.3, 71, 1.6, .5))
    L = np.minimum(L, -road + .2)
    B = smax(road, L + 1.0, worn(-6, 6, 1.4, 72, 1.6), worn(7, -7, 1.6, 73, 1.5))
    H = -.22 * st(-.1, .7, B) - .35 * st(-.7, .7, L) - .10 * np.exp(-((np.abs(side) - .8) / .3) ** 2) * st(.2, .7, road) + .24 * noise(74, 3, 22, 1.6) * (1 - st(-1, 0, L)) + .025 * noise(75, 50, 200, .6) * st(0, .5, B)
    return B, L, H


def ember():
    road, side = path([(5, 70), (2, 38), (-3, 18), (1, 2), (-1, -14), (5, -31), (2, -70)], [2.8, 2.8, 3.4, 4.8, 3.6, 2.8, 2.8], .55, 81); road = ruts(road, side, 92)
    r1, _ = path([(-70, 22), (-38, 14), (-24, 4), (-18, -8), (-21, -20), (-12, -31), (-16, -48), (-12, -70)], [4, 4.4, 3.2, 3.6, 4.4, 4.2, 5, 5], .55, 82)
    r2, _ = path([(70, -30), (42, -26), (28, -18), (19, -20), (12, -30), (14, -46), (10, -70)], [5, 4.6, 4, 3.2, 3.6, 4, 4], .55, 83)
    r3, _ = path([(28, -18), (26, -4), (21, 8), (30, 20), (44, 28), (70, 34)], [2.6, 2.2, 2.4, 3, 3, 3], .5, 84)
    L = smax(r1, r2, r3, disc(-18, -10, 2.8, 85, 1.2), disc(24, 7, 2.6, 86, 1.3))
    B = smax(road, L + 1.7, worn(-7, 6, 1.8, 87, 1.5), worn(8, -7, 1.9, 88, 1.5))
    dune = noise(89, 3, 20, 1.6, (1.0, .32), -.45); dune = np.abs(dune) * -1.0
    H = -.30 * st(-.2, .8, B) - .45 * st(-.8, .5, L) - .09 * np.exp(-((np.abs(side) - .85) / .3) ** 2) * st(.2, .7, road) + (.42 * dune + .05 * noise(90, 26, 80, 1, (1, .35), -.45)) * (1 - st(-.3, .5, np.maximum(B, L))) + .03 * noise(91, 40, 160, .6) * st(0, .4, B)
    return B, L, H


def cave():
    B = smax(path([(0, 70), (1, 30), (-2, 12), (2, -4), (0, -20), (0, -70)], [3.4, 3.4, 4, 5.5, 4.4, 4.4], .8, 101)[0], worn(-9, -8, 2.4, 102, 1.4), worn(10, 3, 2.2, 103, 1.4))
    L = smax(disc(-22, -10, 5.4, 104, 1.2, .3), disc(23, -14, 4.8, 105, 1.3, .3), disc(20, 13, 3.4, 106, 1.3, .35), disc(-19, 14, 2.6, 107, 1.3, .35), path([(-24, -12), (-15, -24), (-13, -40), (-20, -70)], [2, 2.2, 3, 3], .4, 108)[0])
    H = -.22 * st(-.1, .7, B) - .55 * st(-.5, .5, L) + .28 * noise(109, 3, 26, 1.5) + .05 * noise(110, 30, 90, 1.0)
    return B, L, H


if __name__ == '__main__':
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../art/textures')
    for f in (grass, steppe, snow, marsh, ember, cave):
        B, L, H = f(); b = sdf(B > 0, 2.0); l = sdf(L > 0, 4.0) if (L > 0).any() else np.full((N, N), -4.0)
        H = gf(H, 2.2, mode='wrap'); g = lambda a: (np.roll(H, -1, a) - np.roll(H, 1, a)) * PX / 2
        pic = np.stack([b / 4 + .5, np.clip(g(1), -1, 1) * .5 + .5, np.clip(g(0), -1, 1) * .5 + .5, l / 8 + .5], -1)
        pic = pic.reshape(OUT, N // OUT, OUT, N // OUT, 4).mean((1, 3)); pic = (np.clip(pic, 0, 1) * 255 + .5).astype('u1')
        Image.fromarray(pic, 'RGBA').save(f'{here}/T_Field_{f.__name__}.png', optimize=True)
        if len(sys.argv) > 1:
            nx, nz = pic[..., 1] / 127.5 - 1, pic[..., 2] / 127.5 - 1; lit = np.clip(.6 - .55 * nx - .3 * nz, 0, 1.2)
            c = np.where((pic[..., 0:1] > 127), [.45, .34, .24], [.4, .55, .28]); c = np.where(pic[..., 3:4] > 127, [.2, .4, .6], c) * lit[..., None]
            Image.fromarray((np.clip(c, 0, 1) * 255).astype('u1')).save(f'{sys.argv[1]}/{f.__name__}.png')
        print(f.__name__, 'done')
