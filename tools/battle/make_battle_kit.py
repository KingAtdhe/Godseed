#!/usr/bin/env python3
"""art/battle/SM_BattleKit.glb: what stands round a battlefield, built from code (tools/world/meshkit.py; 24 Dec 2026).
One node per piece; UV2.x = slice of T_PropArray, colour = paint x shade, colour alpha 0 = cloth that takes its side's colour
(shaders/battle_prop.gdshader; the stone pieces wear battle_rock). Metres, foot at y 0, front toward +z.
  python3 tools/battle/make_battle_kit.py"""
import os, sys
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here + '/../world')
from meshkit import Mesh, rot, write_glb, SL
OAK = (.62, .48, .37); DARK = (.42, .32, .26); PALE = (.92, .80, .64); IRON = (.30, .30, .33); BONE = (1.0, .93, .80); WHITE = (1, 1, 1)


def dyed(m, f):
    """What f() adds to m is cloth in the side's colour."""
    a = len(m.c); f()
    for c in m.c[a:]: c[:, 3] = 0.0


def log(m, a, b, r0, r1, col=PALE, n=7, tip=0.0, tipcol=(1.0, .88, .66)):
    """A round pole from a to b, with a cut point of length tip."""
    a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); d /= L
    s = np.cross(d, [0, 0, 1.0]) if abs(d[2]) < .9 else np.cross(d, [1.0, 0, 0]); s /= np.linalg.norm(s); t = np.cross(s, d); M = np.stack([s, d, t], 1)
    if np.linalg.det(M) < 0: M[:, 0] *= -1
    m.cyl(r0, r1, L, a, 'bark' if tip else 'beam', col, n, M=M, tile=.8, foot=.7, cap=None if tip else 'logend')
    if tip: m.cyl(r1 * .98, .012, tip, b, 'beam', tipcol, n, M=M, tile=.5, foot=1.0, cap=None)


def earth(m, x0, x1, z, w, h, seed, col=(.80, .72, .62), sl='soil', n=5):
    """A thrown-up bank of earth along x, its foot in the ground."""
    g = np.random.default_rng(seed); xs = np.linspace(x0, x1, n + 1); R = []
    for i, x in enumerate(xs):
        e = .25 if i in (0, n) else 1.0; hh = h * e * g.uniform(.8, 1.15); ww = w * (.6 if i in (0, n) else 1) * g.uniform(.9, 1.1); q = x + g.normal() * .06
        R.append([(q, -.12, z + ww), (q, hh * .62, z + ww * .52), (q, hh, z + ww * .08), (q, hh * .55, z - ww * .5), (q, -.12, z - ww)])
    P = np.array(R, float); u = np.gradient(P, axis=0); v = np.gradient(P, axis=1); N = np.cross(v, u); N *= np.sign(N[..., 1:2]) + (N[..., 1:2] == 0); N /= np.linalg.norm(N, axis=2, keepdims=True)
    sh = np.array((.55, .85, 1.08, .8, .5)); C = np.ones((n + 1, 5, 4)); C[..., :3] = np.array(col) * sh[None, :, None]
    idx = [q for i in range(n) for k in range(4) for a in [i * 5 + k] for q in (a, a + 5, a + 6, a, a + 6, a + 1)]      # smooth: one soft bank
    m.verts(P.reshape(-1, 3), N.reshape(-1, 3), np.stack([P[..., 0], P[..., 1] * 1.2 - P[..., 2]], -1).reshape(-1, 2) / 1.6, np.tile([SL[sl], 0.0], (5 * n + 5, 1)), C.reshape(-1, 4), idx)


def abatis():
    """Four metres of sharpened stakes dug into a bank of earth, leaning at the enemy (+z)."""
    m = Mesh(); g = np.random.default_rng(3); earth(m, -2.25, 2.25, -.25, .85, .55, 5)
    for i in range(9):
        x = -1.95 + i * .49 + g.normal() * .05; y = g.uniform(.95, 1.35); r = g.uniform(.075, .10)
        log(m, (x, .05, -.35), (x + g.normal() * .10, y, .62 + g.normal() * .10), r, r * .85, (g.uniform(.8, 1.0),) * 3, 7, .42)
    for i in range(4): x = -1.7 + i * 1.12; log(m, (x, .1, .3), (x + g.normal() * .15, g.uniform(.55, .75), 1.15), .06, .05, (.85, .78, .7), 6, .3)
    log(m, (-2.05, .62, .08), (2.05, .66, .12), .065, .06, (.7, .62, .55), 6)
    return m


def palisade():
    """Three metres of palisade: trunks side by side, cut to points, tied behind."""
    m = Mesh(); g = np.random.default_rng(8); earth(m, -1.6, 1.6, 0, .7, .35, 6, n=3)
    for i in range(9): x = -1.36 + i * .34; r = g.uniform(.15, .185); t = g.uniform(.78, 1.02); log(m, (x, -.1, 0), (x + g.normal() * .03, g.uniform(2.0, 2.5), g.normal() * .04), r, r * .93, (t, t * .97, t * .92), 7, .42)
    for y in (.75, 1.7): log(m, (-1.55, y, -.22), (1.55, y + .04, -.22), .07, .07, DARK, 6)
    return m


def mantlet():
    """A shooting wall on two wheels, propped from behind."""
    m = Mesh(); T = rot('x', -.22)
    for i in range(5): m.box((.36, 1.75 + (.12 if i % 2 else 0), .10), (-.76 + i * .38, .18, 0), 'planks', (.95, .82, .66) if i % 2 else (.82, .70, .56), M=T, tile=.8, foot=.6, skip='')
    for y in (.55, 1.35): m.box((1.98, .12, .06), T @ np.array([0, y, .09]) + (0, .18, 0), 'beam', IRON, M=T, foot=1)
    dyed(m, lambda: m.face([T @ np.array(p) + (0, .18, 0) for p in ((-.42, .62, .13), (.42, .62, .13), (.42, 1.62, .13), (-.42, 1.62, .13))], 'cloth', WHITE, tile=1.0, shade=[.8, .8, 1.05, 1.05]))
    for x in (-.8, .8): m.beam((x, .1, -1.05), (x, 1.35, -.38), .10, col=DARK); m.beam((x, .22, -1.05), (x, .3, .12), .10, col=DARK)
    return m


def tent_ridge():
    """A soldier's ridge tent, 2.6 x 3.4 m, its mouth to +z."""
    m = Mesh(); W, D, H = 1.35, 1.75, 2.05
    f = lambda x, y, z: (x, y, z)
    def cloth():
        for s in (1, -1):
            rows = [(W * 1.06, 0.0), (W * .80, .52), (W * .42, 1.22), (0.0, H)]
            for k in range(3):
                for q in range(4):
                    z0, z1 = -D + 2 * D * q / 4, -D + 2 * D * (q + 1) / 4; (x0, y0), (x1, y1) = rows[k], rows[k + 1]
                    sag = lambda z, y: -.10 * np.sin((z + D) / (2 * D) * np.pi) * (1 if y > 1.9 else .6)
                    P = [f(s * x0, y0 + (sag(z1, y0) if y0 else 0), z1), f(s * x0, y0 + (sag(z0, y0) if y0 else 0), z0), f(s * x1, y1 + sag(z0, y1), z0), f(s * x1, y1 + sag(z1, y1), z1)]
                    sh = [.62 + .13 * k, .62 + .13 * k, .75 + .13 * k, .75 + .13 * k]; m.face(P if s > 0 else [P[1], P[0], P[3], P[2]], 'cloth', WHITE if q % 2 else (.90, .88, .84), tile=1.0, shade=sh if s > 0 else sh)
        m.face([f(W * 1.06, 0, -D), f(-W * 1.06, 0, -D), f(0, H, -D)], 'cloth', (.8, .8, .78), tile=1.0, shade=[.6, .6, 1])
    dyed(m, cloth)
    for s in (1, -1): m.face([f(s * W * 1.05, 0, D + .02), f(s * .28, 0, D - .10), f(0, H - .02, D + .02)][::s], 'cloth', (.95, .90, .80), tile=1.0, shade=[.6, .55, 1])
    m.face([f(-.30, 0, D - .14), f(.30, 0, D - .14), f(0, H - .1, D - .14)], 'cloth', (.10, .09, .09), tile=1.0)
    for z in (D + .05, -D - .02): log(m, (0, -.1, z), (0, H + .28, z), .045, .04, DARK, 5)
    log(m, (0, H - .02, -D - .2), (0, H - .02, D + .25), .04, .04, DARK, 5)
    for s in (1, -1):
        for z in (-D, 0, D): m.beam((s * W * .9, .35, z), (s * (W + .75), 0, z * 1.05), .025, col=(.8, .72, .55))
    return m


def pavilion():
    """A commander's round tent, striped in his colour, 4.4 m across."""
    m = Mesh(); n = 12; a = np.arange(n + 1) * 2 * np.pi / n; q = lambda k, r, y: (np.cos(a[k]) * r, y, np.sin(a[k]) * r)
    for k in range(n):
        def go(k=k):
            m.face([q(k + 1, 2.1, 0), q(k, 2.1, 0), q(k, 2.2, 1.9), q(k + 1, 2.2, 1.9)], 'cloth', (1, .98, .95), tile=1.2, shade=[.58, .58, 1, 1])
            m.face([q(k + 1, 2.42, 1.84), q(k, 2.42, 1.84), q(k, 1.25, 2.85), q(k + 1, 1.25, 2.85)], 'cloth', WHITE, tile=1.2, shade=[1, 1, .92, .92]); m.face([q(k + 1, 1.25, 2.85), q(k, 1.25, 2.85), (0, 4.5, 0)], 'cloth', WHITE, tile=1.2, shade=[.92, .92, 1.1])
            m.face([q(k + 1, 2.42, 1.55), q(k, 2.42, 1.55), q(k, 2.42, 1.86), q(k + 1, 2.42, 1.86)], 'cloth', WHITE, tile=1.2, shade=[.8, .8, 1, 1])
        if k in (2, 3): m.face([q(k + 1, 2.05, 0), q(k, 2.05, 0), q(k, 2.18, 1.9), q(k + 1, 2.18, 1.9)], 'cloth', (.07, .06, .06), tile=1.2)      # the open mouth, to +z
        b = len(m.c); (go() if k not in (2, 3) else [m.face(P, 'cloth', WHITE, tile=1.2, shade=s) for P, s in (([q(k + 1, 2.42, 1.84), q(k, 2.42, 1.84), q(k, 1.25, 2.85), q(k + 1, 1.25, 2.85)], [1, 1, .92, .92]), ([q(k + 1, 1.25, 2.85), q(k, 1.25, 2.85), (0, 4.5, 0)], [.92, .92, 1.1]))])
        if k % 2 == 0:
            for c in m.c[b:]: c[:, 3] = 0.0
    log(m, (0, 4.3, 0), (0, 5.2, 0), .05, .04, DARK, 5); dyed(m, lambda: [m.face(P, 'cloth', WHITE, tile=.8) for P in ([(0, 4.75, .0), (.95, 4.92, .06), (0, 5.15, 0)], [(0, 5.15, 0), (.95, 4.92, .06), (0, 4.75, 0)])])
    return m


def wheel(m, at, r=.55, w=.12, n=12, M=None):
    a = np.arange(n + 1) * 2 * np.pi / n; at = np.array(at, float); p = lambda q, rr, x: at + [x, np.cos(a[q]) * rr, np.sin(a[q]) * rr]
    for k in range(n):
        for x, o in ((w / 2, -1), (-w / 2, 1)):
            f = [p(k, r * .76, x), p(k, r, x), p(k + 1, r, x), p(k + 1, r * .76, x)]; m.face(f if o > 0 else f[::-1], 'beam', OAK, tile=.7)
        m.face([p(k, r, -w / 2), p(k, r, w / 2), p(k + 1, r, w / 2), p(k + 1, r, -w / 2)][::-1], 'beam', IRON, tile=.7); m.face([p(k, r * .76, -w / 2), p(k, r * .76, w / 2), p(k + 1, r * .76, w / 2), p(k + 1, r * .76, -w / 2)], 'beam', DARK, tile=.7)
    for k in range(4): b = k * np.pi / 4; e = np.array([0, np.cos(b), np.sin(b)]) * r * .8; m.beam(at - e, at + e, .07, col=OAK)
    m.cyl(.13, .13, w * 1.8, at - [w * .9, 0, 0], 'beam', DARK, 8, M=rot('z', -np.pi / 2), cap='logend')


def wagon():
    """A covered wagon, 4.6 m long, its shaft to +z, the cover in its owner's colour."""
    m = Mesh(); c = (.92, .78, .60); m.box((1.75, .14, 3.5), (0, .85, 0), 'planks', c, tile=1.2, skip='', foot=.6)
    for s in (1, -1):
        m.box((.08, .62, 3.5), (s * .86, .95, 0), 'planks', c, tile=1.2, foot=.75); m.beam((s * .92, 1.55, -1.8), (s * .92, 1.55, 1.8), .09, col=DARK)
        wheel(m, (s * 1.02, .62, -1.05), .62); wheel(m, (s * 1.02, .52, 1.15), .52)
        for z in (-1.6, 0, 1.6): m.box((.09, .75, .10), (s * .93, .85, z), 'beam', DARK, foot=.8)
    for z in (-1.75, 1.75): m.box((1.75, .5 if z > 0 else .62, .08), (0, .95, z), 'planks', c, tile=1.2, foot=.75)
    for s in (.38, -.38): m.beam((s, .72, 1.6), (s * .8, .62, 3.6), .09, col=OAK)
    n = 8; hoop = [(np.cos(t) * .98, 1.5 + np.sin(t) * 1.25) for t in np.linspace(0, np.pi, n + 1)]; zs = np.linspace(-1.85, 1.75, 6)
    def cover():
        for q in range(5):
            for k in range(n):
                puff = lambda i, z: (hoop[i][0] * (1 - .035 * np.sin((z - zs[0]) / (zs[1] - zs[0]) * np.pi) ** 2), hoop[i][1], z)
                P = [puff(k, zs[q + 1]), puff(k, zs[q]), puff(k + 1, zs[q]), puff(k + 1, zs[q + 1])]; s0, s1 = .68 + .42 * np.sin(np.pi * k / n), .68 + .42 * np.sin(np.pi * (k + 1) / n)
                m.face(P, 'cloth', WHITE if q % 2 else (.86, .84, .80), tile=1.1, shade=[s0, s0, s1, s1])
    dyed(m, cover)
    for z, o in ((zs[0] + .1, -1), (zs[-1] - .12, 1)):
        P = [(x * .97, y, z) for x, y in hoop]; m.face(P if o > 0 else P[::-1], 'cloth', (.20, .17, .14), tile=1.1)
    return m


def goods():
    """Crates, sacks and barrels set down in a heap, 3 m."""
    m = Mesh(); g = np.random.default_rng(2)
    for x, z, s, ry in ((-.7, 0, .95, .2), (.35, -.25, .85, -.3), (-.6, .02, .62, .7)): m.box((s, s * .92, s), (x, 0 if s > .7 else .87, z), 'planks', (.95, .82, .64), ry=ry, tile=.8, foot=.6); m.box((s * 1.04, .08, s * 1.04), (x, (0 if s > .7 else .87) + s * .42, z), 'beam', DARK, ry=ry, foot=1)
    for x, z in ((1.15, .35), (-1.55, .55), (1.45, -.45)):
        m.cyl(.30, .37, .42, (x, 0, z), 'planks', (.88, .70, .52), 9, tile=.7, foot=.55, cap=None); m.cyl(.37, .30, .42, (x, .42, z), 'planks', (.88, .70, .52), 9, tile=.7, foot=1, cap='logend')
        for y in (.14, .66): m.cyl(.365, .365, .06, (x, y, z), 'beam', IRON, 9, foot=1, cap=None)
    for i in range(4): p = g.normal(size=(14, 3)); p = p / np.linalg.norm(p, axis=1, keepdims=True) * [.36, .24, .27]; m.hull(p + [-.1 + (i % 2) * .62, .20 + (i // 2) * .33, .78 + g.normal() * .08], 'cloth', (.80, .68, .50), tile=.8, lo=.6)
    return m


def rack():
    """A weapon rack: spears and shields, 2.4 m."""
    m = Mesh(); g = np.random.default_rng(4)
    for x in (-1.1, 1.1): m.beam((x, 0, -.45), (x, 1.5, 0), .09, col=OAK); m.beam((x, 0, .45), (x, 1.5, 0), .09, col=OAK)
    m.beam((-1.25, 1.42, 0), (1.25, 1.42, 0), .10, col=DARK)
    for i in range(6):
        x = -.95 + i * .38; t = np.array([x + g.normal() * .05, 2.35, -.02]); b = np.array([x + g.normal() * .08, 0, .5]); log(m, b, t, .024, .022, (.8, .62, .46), 5)
        d = (t - b) / np.linalg.norm(t - b); s = np.array([.07, 0, 0]); w = np.array([0, .3, .95]) * .02
        for o in (1, -1): m.face([t - s, t + d * .02 + w * o, t + d * .34][::o], 'plaster', (.62, .66, .72)); m.face([t + d * .02 + w * o, t + s, t + d * .34][::o], 'plaster', (.40, .43, .50))
    for x in (-.6, .5):
        T = rot('x', -.35); c = np.array([x, .52, .62]); n = 12; ring = [T @ np.array([np.cos(a) * .46, np.sin(a) * .46, 0]) + c for a in np.arange(n) * 2 * np.pi / n]; boss = T @ np.array([0, 0, .13]) + c
        for k in range(n):
            f = lambda k=k: m.face([ring[k], ring[(k + 1) % n], boss], 'planks', WHITE, tile=.7, shade=[.75, .75, 1.15]); dyed(m, f) if (k // 3) % 2 else f(); m.beam(ring[k], ring[(k + 1) % n], .05, col=IRON)
    return m


def brazier():
    m = Mesh()
    for k in range(3): a = k * 2.094 + .5; m.beam((np.cos(a) * .42, 0, np.sin(a) * .42), (np.cos(a + .5) * .20, 1.0, np.sin(a + .5) * .20), .055, col=IRON)
    m.cyl(.16, .40, .34, (0, .86, 0), 'rock', (.34, .33, .36), 9, tile=.8, foot=.7, cap='rock', capcol=(.9, .35, .10)); m.cyl(.42, .42, .05, (0, 1.18, 0), 'rock', IRON, 9, foot=1, cap=None); return m


def tower():
    """The besiegers' tower, 7.4 m, hides and shields in their colour, its bridge up (+z)."""
    m = Mesh(); H = 7.0; w = lambda y: 1.75 - .52 * y / H; C = (.80, .66, .52)
    for y0, y1 in ((.7, 2.5), (2.5, 4.3), (4.3, 6.1)):
        for s, o in ((1, 1), (-1, -1)):
            P = [(-w(y0), y0, s * w(y0)), (w(y0), y0, s * w(y0)), (w(y1), y1, s * w(y1)), (-w(y1), y1, s * w(y1))]; m.face(P[::o], 'planks', C, tile=1.3, shade=[.72, .72, 1, 1]); Q = [(s * w(y0), y0, w(y0)), (s * w(y0), y0, -w(y0)), (s * w(y1), y1, -w(y1)), (s * w(y1), y1, w(y1))]; m.face(Q[::o], 'planks', tuple(np.array(C) * .92), tile=1.3, shade=[.72, .72, 1, 1])
        for s in (1, -1):
            m.beam((-w(y1) - .06, y1, s * (w(y1) + .04)), (w(y1) + .06, y1, s * (w(y1) + .04)), .17, col=DARK); m.beam((s * (w(y1) + .04), y1, -w(y1) - .06), (s * (w(y1) + .04), y1, w(y1) + .06), .17, col=DARK)
    for sx in (1, -1):
        for sz in (1, -1): m.beam((sx * 1.78, .2, sz * 1.78), (sx * 1.26, H + .25, sz * 1.26), .20, col=OAK)
        wheel(m, (sx * 1.95, .6, 1.15), .6, .2); wheel(m, (sx * 1.95, .6, -1.15), .6, .2)
        m.beam((sx * 1.80, .9, 1.4), (sx * 1.50, 4.2, -1.2), .12, col=OAK)
    m.box((2.75, .12, 2.75), (0, 6.1, 0), 'planks', PALE, tile=1.2, skip='', foot=1)
    for k in range(4):
        for s in (1, -1): m.box((.42, .85, .10), (-1.0 + k * .66, 6.2, s * 1.33), 'planks', C, tile=.8, foot=.8); m.box((.10, .85, .42), (s * 1.33, 6.2, -1.0 + k * .66), 'planks', C, tile=.8, foot=.8)
    m.box((1.9, 2.3, .12), (0, 4.45, 1.55), 'planks', PALE, tile=1.0, M=rot('x', .10), foot=.8); 
    for y in (4.9, 5.9): m.box((2.0, .10, .06), (0, y, 1.72 + (y - 4.45) * .1), 'beam', IRON, foot=1)
    def hides():
        for s in (1, -1): m.face([(s * 1.72, 1.1, .95), (s * 1.72, 1.1, -.95), (s * 1.46, 3.9, -.95), (s * 1.46, 3.9, .95)][::s], 'cloth', WHITE, tile=1.1, shade=[.7, .7, 1.05, 1.05])
        m.face([(-.95, 1.0, 1.78), (0, .7, 1.80), (.95, 1.0, 1.78), (.95, 3.9, 1.52), (-.95, 3.9, 1.52)], 'cloth', WHITE, tile=1.1, shade=[.7, .7, .7, 1.05, 1.05])
    dyed(m, hides); return m


def trebuchet():
    """A trebuchet at rest, 6.5 m high, its beam to +z."""
    m = Mesh()
    for s in (1, -1):
        m.beam((s * 1.0, .22, -2.3), (s * 1.0, .22, 2.3), .26, col=OAK)
        for z in (1.55, -1.55): m.beam((s * 1.0, .3, z), (s * .62, 4.1, 0), .22, col=OAK)
        m.beam((s * .95, 1.6, -1.05), (s * .95, 1.6, 1.05), .13, col=DARK); m.beam((s * 1.0, .3, 0), (s * .62, 4.1, 0), .16, col=DARK)
    for z in (-2.2, 0, 2.2): m.beam((-1.25, .2, z), (1.25, .2, z), .22, col=DARK)
    m.beam((-.85, 4.1, 0), (.85, 4.1, 0), .24, col=IRON); m.beam((0, 2.9, -1.35), (0, 7.0, 4.4), .24, col=PALE)
    m.box((1.0, 1.15, 1.0), (0, 1.55, -1.45), 'planks', (.7, .56, .44), tile=.8, skip='', foot=.7)
    for y in (1.62, 2.55): m.box((1.06, .10, 1.06), (0, y, -1.45), 'beam', IRON, foot=1)
    m.beam((0, 7.0, 4.4), (.1, 4.3, 5.0), .035, col=(.8, .72, .55))
    dyed(m, lambda: [m.face([(-.5, 1.72, z), (.5, 1.72, z), (.5, 2.5, z), (-.5, 2.5, z)][::o], 'cloth', WHITE, tile=.9, shade=[.8, .8, 1, 1]) for z, o in ((-.93, 1), (-1.97, -1))]); return m


def ribs():
    """The ribs of something huge, half sunk, 7 m long along z."""
    m = Mesh(); g = np.random.default_rng(6)
    for i in range(6):
        z = -2.9 + i * 1.15; k = np.sin((i + 1.2) / 7.4 * np.pi); 
        for s in (1, -1):
            if (i, s) in ((4, 1),): continue
            P = [np.array([s * (1.55 * np.sin(t)) * k * 1.25, 3.3 * k * np.sin(min(t * 1.12, 2.3)) - .3 if t < 9 else 0, z + .55 * t * .4]) for t in np.linspace(2.75, .35, 6)]
            P = [np.array([s * k * (1.75 * np.sin(u * np.pi * .86 + .28)), -.4 + 3.4 * k * u ** .85, z + (1 - u) * .7 + g.normal() * .04]) for u in np.linspace(0, 1, 6)]
            for q in range(5): a, b = P[q], P[q + 1]; r = .17 * k * (1.1 - .10 * q); log_b(m, a, b, r * (.75 if q == 0 else 1.0), r * .95)
    for i in range(9): z = -3.4 + i * .85; k = np.sin((i + 1.4) / 10.5 * np.pi); m.hull(np.random.default_rng(i).normal(size=(12, 3)) * [.13, .12, .20] + [0, 3.05 * k - .15, z], 'plaster', BONE, tile=1.4, lo=.7)
    return m


def log_b(m, a, b, r0, r1):
    a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); d /= L; s = np.cross(d, [0, 0, 1.0]); s /= np.linalg.norm(s); t = np.cross(s, d); M = np.stack([s, d, t], 1)
    if np.linalg.det(M) < 0: M[:, 0] *= -1
    m.cyl(r0, r1, L * 1.04, a, 'plaster', tuple(np.array(BONE) * (.62 + .10 * min(a[1] + .4, 3.8))), 6, M=M, tile=1.2, foot=.96, cap=None)


def organ(seed, n=11, H=5.5, spread=2.1):
    """Basalt columns: six-sided pipes of many heights in one clump."""
    m = Mesh(); g = np.random.default_rng(seed); r = .62; cells = []
    for i in range(-4, 5):
        for j in range(-4, 5):
            x, z = (i + j * .5) * r * 1.76, j * r * 1.53
            if np.hypot(x, z * 1.35) < spread * 1.35: cells.append((x, z, np.hypot(x, z)))
    for x, z, d in cells:
        h = H * max(.10, 1 - (d / (spread * 1.45)) ** 1.3) * g.uniform(.66, 1.08); a = np.arange(7) * np.pi / 3 + np.pi / 6; lean = np.array([x, 0, z]) * .02
        lo = [np.array([x + np.cos(t) * r, -.4, z + np.sin(t) * r]) for t in a]; hi = [np.array([x + np.cos(t) * r * .97, h, z + np.sin(t) * r * .97]) + lean * h for t in a]; v = g.uniform(.8, 1.1)
        for k in range(6):
            if (hi[k] + hi[k + 1])[:].dot([0, 0, 0]) == 0: m.face([lo[k + 1], lo[k], hi[k], hi[k + 1]], 'rock', (v, v, v), tile=2.4, shade=[.42, .42, 1, 1])
        m.face([hi[k] + [0, g.uniform(-.05, .05), 0] for k in range(6)][::-1], 'rock', (v * 1.12,) * 3, tile=2.4)
    return m


def arch():
    """A broken arch of dressed stone, 6 m wide: what is left of a hall."""
    m = Mesh(); g = np.random.default_rng(12); c = (.92, .90, .86)
    for s, hh in ((-1, 3.4), (1, 3.4)):
        m.box((1.35, .45, 1.35), (s * 2.6, -.1, 0), 'stone', c, tile=1.6, foot=.6)
        for k in range(4): m.box((1.0, hh / 4, 1.0), (s * 2.6 + g.normal() * .03, .35 + k * hh / 4, g.normal() * .03), 'stone', tuple(np.array(c) * g.uniform(.88, 1.05)), ry=g.normal() * .03, tile=1.6, foot=.75 if k == 0 else .95)
        m.box((1.3, .35, 1.3), (s * 2.6, .35 + hh, 0), 'stone', (1, .98, .94), tile=1.6, foot=.8)
    for k in range(7):
        t = np.pi * (1 - (k + .5) / 9.0); x, y = np.cos(t) * 2.6, 4.1 + np.sin(t) * 2.2; M = rot('z', t - np.pi / 2); m.box((1.0, .85, .95), (x, y - .1, 0), 'stone', tuple(np.array(c) * g.uniform(.86, 1.06)), M=M, tile=1.6, skip='', foot=.85)
    for x, z, s in ((2.0, 1.5, .8), (3.6, 1.2, .6), (1.0, 2.2, .5), (4.2, -.8, .7)): m.box((s * 1.2, s * .8, s), (x, -.12, z), 'stone', c, ry=x, M=rot('y', x) @ rot('x', .3), tile=1.6, skip='', foot=.7)
    return m


def column(h, broken, seed):
    m = Mesh(); g = np.random.default_rng(seed); c = (.95, .92, .87); m.box((1.5, .35, 1.5), (0, -.08, 0), 'stone', c, tile=1.5, foot=.6); y = .27; r = .52
    while y < h: q = min(g.uniform(.7, 1.0), h - y + .05); m.cyl(r, r * .985, q, (g.normal() * .025, y, g.normal() * .025), 'stone', tuple(np.array(c) * g.uniform(.86, 1.06)), 10, tile=1.3, foot=.9, cap='stone'); y += q; r *= .985
    if not broken: m.box((1.35, .4, 1.35), (0, y, 0), 'stone', c, tile=1.5, foot=.8, skip='')
    else: m.hull(g.normal(size=(12, 3)) * [.25, .16, .25] + [0, y + .05, 0], 'stone', c, tile=1.2, lo=.8); 
    return m


def fallen():
    """Drums of a fallen column."""
    m = Mesh(); c = (.92, .89, .84)
    for x, a in ((-1.6, .1), (-.35, -.08), (1.0, .3), (2.3, 1.0)): m.cyl(.48, .48, 1.05, (x, .40, a), 'stone', c, 10, M=rot('y', a) @ rot('z', -np.pi / 2), tile=1.3, foot=.95, cap='stone')
    return m


def gallows():
    """A tall crosspiece that carries a hanging banner (the cloth is drawn apart, banner.gdshader)."""
    m = Mesh(); log(m, (0, -.2, 0), (0, 4.6, 0), .075, .06, OAK, 7); m.beam((-.78, 4.35, .05), (.78, 4.35, .05), .075, col=DARK); m.hull([(0, 4.55, .10), (0, 5.05, 0), (.12, 4.65, 0), (-.12, 4.65, 0), (0, 4.65, -.12), (0, 4.65, .12)], 'plaster', (1.0, .72, .28), lo=.8)
    for k in range(5): a = k * 1.257; m.hull(np.random.default_rng(k).normal(size=(9, 3)) * [.10, .08, .10] + [np.cos(a) * .24, .04, np.sin(a) * .24], 'rock', (.9, .88, .85), lo=.6)
    return m


if __name__ == '__main__':
    kit = {'abatis': abatis(), 'palisade': palisade(), 'mantlet': mantlet(), 'tent': tent_ridge(), 'pavilion': pavilion(), 'wagon': wagon(), 'goods': goods(), 'rack': rack(), 'brazier': brazier(), 'tower': tower(), 'trebuchet': trebuchet(),
           'ribs': ribs(), 'organ0': organ(1), 'organ1': organ(5, H=3.6, spread=1.7), 'arch': arch(), 'column': column(4.6, False, 3), 'column_b': column(2.3, True, 5), 'fallen': fallen(), 'pole': gallows()}
    for n, m in kit.items(): print(f'{n:10s} {m.tris:5d} tris')
    out = here + '/../../art/battle'; os.makedirs(out, exist_ok=True); write_glb(out + '/SM_BattleKit.glb', kit)
