"""The world's own low-poly kit: trees, bushes, crags, boulders, cottages, fences, carts... built from code (meshkit.py).
  python tools/world/make_kit.py <out dir>   -> kit.npz (tools/world/pack_world.gd puts it into the game)
Foliage meshes: UV = cell of T_Foliage, UV2 = the corner of a leaf card that turns to the camera (0,0 = a fixed point),
colour = painted shade. Prop meshes: UV in metres, UV2.x = slice of T_PropArray, colour = paint."""
import sys
import numpy as np
from meshkit import Mesh, rot, SL
import arch
from arch import A, bake

WHITE = (1, 1, 1)


def cell(i, x0=0., y0=0., x1=1., y1=1.):
    """Corners of a foliage cell: lower left, lower right, upper right, upper left."""
    cx, cy = i % 4, i // 4; e = .004; f = lambda u, v: ((cx + e + u * (1 - 2 * e)) / 4, (cy + e + v * (1 - 2 * e)) / 4)
    return [f(x0, y1), f(x1, y1), f(x1, y0), f(x0, y0)]


def puff(m, at, size, c, centre, shade, col=WHITE, flip=False, asp=1.0):
    """A leaf cloud that always faces the camera."""
    at = np.array(at, float); n = at - centre; n = n / (np.linalg.norm(n) + 1e-6)
    uv = cell(c)
    if flip: uv = [uv[1], uv[0], uv[3], uv[2]]
    h = size / 2; cor = [(-h * asp, -h), (h * asp, -h), (h * asp, h), (-h * asp, h)]
    # the normals bulge a little over the card, so a cloud is round, not flat
    N = []
    for x, y in cor:
        q = n + np.array([x, y, 0]) * .0; N.append(q / np.linalg.norm(q))
    cc = np.ones((4, 4)); cc[:, :3] = np.array(col) * shade; cc[:2, :3] *= .80
    m.verts(np.tile(at, (4, 1)), N, uv, cor, cc, [0, 1, 2, 0, 2, 3])


def trunk(m, r, h, lean=(0, 0), n=6, dead=False, roots=True, col=(1, 1, 1)):
    uv = cell(15 if dead else 14); a = np.arange(n + 1) * 2 * np.pi / n
    rings = [(0, r * 1.7 if roots else r), (h * .16, r * 1.05), (h, r * .62)]
    P, N, U, C = [], [], [], []
    for k, (y, rr) in enumerate(rings):
        for j in range(n + 1):
            d = np.array([np.cos(a[j]), 0, np.sin(a[j])]); w = 1.25 if (k == 0 and j % 2 == 0) else 1.
            P.append(d * rr * w + [lean[0] * y / h, y, lean[1] * y / h]); N.append(d + [0, .2, 0])
            u = j / n; v = k / 2; U.append([uv[0][0] + (uv[1][0] - uv[0][0]) * u, uv[0][1] + (uv[3][1] - uv[0][1]) * v]); C.append([*(np.array(col) * (.55 + .3 * k)), 1])
    I = []
    for k in range(2):
        for j in range(n):
            q = k * (n + 1) + j; I += [q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2]
    m.verts(P, N, U, np.zeros((len(P), 2)), C, I)


def limb(m, a, b, r0, r1, dead=False, n=4):
    a, b = np.array(a, float), np.array(b, float); d = b - a; d /= np.linalg.norm(d)
    s = np.cross(d, [.3, 1, .1]); s /= np.linalg.norm(s); t = np.cross(d, s); uv = cell(15 if dead else 14); P, N, U, C, I = [], [], [], [], []
    for k, (q, r) in enumerate(((a, r0), (b, r1))):
        for j in range(n + 1):
            w = j * 2 * np.pi / n; e = s * np.cos(w) + t * np.sin(w)
            P.append(q + e * r); N.append(e); U.append([uv[0][0] + (uv[1][0] - uv[0][0]) * j / n, uv[0][1] + (uv[3][1] - uv[0][1]) * k]); C.append([.85, .85, .85, 1])
    for j in range(n): I += [j, j + 1, n + 1 + j, j + 1, n + 2 + j, n + 1 + j]
    m.verts(P, N, U, np.zeros((len(P), 2)), C, I)


def oak(seed, blobs, per, size, h=3.6, far=False):
    """blobs = [(x, y, z, r)]: leaf clouds over them; dark inside and below, light on top."""
    r = np.random.default_rng(seed); m = Mesh(); mid = np.average([b[:3] for b in blobs], axis=0, weights=[b[3] for b in blobs]) - [0, .35, 0]
    ys = [b[1] + b[3] for b in blobs]; lo = min(b[1] - b[3] for b in blobs); hi = max(ys)
    if not far:
        trunk(m, .20, mid[1], n=5)
        for b in blobs[1:4]: limb(m, (0, mid[1] * .55, 0), (b[0] * .8, b[1] - b[3] * .2, b[2] * .8), .10, .05)
    else: trunk(m, .24, mid[1], n=3, roots=False)
    for bi, b in enumerate(blobs):
        k = per if bi else per + 1
        for i in range(k):
            y = 1 - (i + .5) / k * 1.55; a = i * 2.39996 + bi; q = np.sqrt(max(0, 1 - y * y))
            p = np.array(b[:3]) + np.array([np.cos(a) * q, y * .82, np.sin(a) * q]) * b[3] * .72
            t = np.clip((p[1] - lo) / (hi - lo), 0, 1)
            puff(m, p, size * b[3] * r.uniform(.9, 1.15), [0, 1][(i + bi) % 2], mid, .58 + .46 * t ** .9, flip=bool((i + bi) % 3 == 0))
    return m


def pine(seed, tiers=5, per=6, h=4.2, r=1.25, far=False, y0=.62):
    """Whorls of drooping boughs round a dark core."""
    g = np.random.default_rng(seed); m = Mesh()
    trunk(m, .13, h * .4, n=3 if far else 4, roots=not far)
    uvd = cell(14, .4, .4, .6, .6)
    n = 5   # core: hides the see-through between boughs
    for k in range(n):
        a0, a1 = k * 2 * np.pi / n, (k + 1) * 2 * np.pi / n
        P = [[np.cos(a1) * r * .5, y0 + .1, np.sin(a1) * r * .5], [np.cos(a0) * r * .5, y0 + .1, np.sin(a0) * r * .5], [0, h * .92, 0]]
        c2 = cell(2, .42, .3, .58, .6)
        d = np.array([np.cos((a0 + a1) / 2), .5, np.sin((a0 + a1) / 2)])
        m.verts(P, np.tile(d, (3, 1)), [c2[0], c2[1], c2[2]], np.zeros((3, 2)), [[.34, .36, .4, 1]] * 3, [0, 1, 2])
    for t in range(tiers):
        f = t / (tiers - 1); y = y0 + (h - y0) * (f * .80 + .03); L = r * (1 - f * .78); q = max(4, per - (1 if f > .7 else 0))
        for i in range(q):
            a = i * 2 * np.pi / q + t * .55 + g.normal() * .08; LL = L * g.uniform(.9, 1.1)
            d = np.array([np.cos(a), 0, np.sin(a)]); s = np.array([-d[2], 0, d[0]]); w = LL * (.62 if q > 4 else .8)
            rise = .30 + .22 * f; top = np.array([0, y + LL * rise, 0]) + d * LL * .05; end = np.array([0, y - LL * .20, 0]) + d * LL * 1.02
            midp = (top + end) / 2 + [0, LL * .13, 0]
            N = d * .72 + [0, .85, 0]; N /= np.linalg.norm(N); uv = cell(2)
            um = lambda j, v: [uv[0][0] + (uv[1][0] - uv[0][0]) * j, uv[0][1] + (uv[3][1] - uv[0][1]) * v]
            sh = .60 + .40 * f
            drp = np.array([0, -w * .28, 0])   # the bough's sides hang
            if far:
                P = [top - s * w * .6 + drp, top + s * w * .6 + drp, end + s * w * .6 + drp, end - s * w * .6 + drp]
                U = [um(0, 0), um(1, 0), um(1, 1), um(0, 1)]; C = [[sh * .6] * 3 + [1]] * 2 + [[sh * 1.0] * 3 + [1]] * 2
                m.verts(P, np.tile(N, (4, 1)), U, np.zeros((4, 2)), C, [0, 1, 2, 0, 2, 3])
            else:
                P = [top + drp * .4 - s * w * .55, top, top + drp * .4 + s * w * .55, end + drp - s * w * .6, end, end + drp + s * w * .6]
                U = [um(0, 0), um(.5, 0), um(1, 0), um(0, 1), um(.5, 1), um(1, 1)]
                NN = [N - s * .35, N, N + s * .35] * 2; C = [[sh * .52] * 3 + [1]] * 3 + [[sh * .98] * 3 + [1], [sh * 1.05] * 3 + [1], [sh * .98] * 3 + [1]]
                m.verts(P, NN, U, np.zeros((6, 2)), C, [0, 1, 3, 1, 4, 3, 1, 2, 4, 2, 5, 4])
    # the leader
    for a in (0, np.pi / 2):
        s = np.array([np.cos(a), 0, np.sin(a)]) * r * .22; uv = cell(2); y = h * .84
        m.verts([[-s[0], y, -s[2]], [s[0], y, s[2]], [s[0], h * 1.06, s[2]], [-s[0], h * 1.06, -s[2]]], np.tile([0, 1, 0.], (4, 1)), uv, np.zeros((4, 2)), [[1, 1, 1, 1]] * 4, [0, 1, 2, 0, 2, 3])
    return m


def cypress(seed, far=False):
    m = Mesh(); g = np.random.default_rng(seed); trunk(m, .12, .8, n=4)
    n = 5 if far else 9
    for i in range(n):
        t = i / (n - 1); y = .55 + t * 3.3; s = (1.0 - abs(t - .3) * 1.0) * 1.25 + .1; a = i * 2.4
        puff(m, [np.cos(a) * .16 * (1 - t), y, np.sin(a) * .16 * (1 - t)], s, 3, np.array([0, y - .5, 0]), .55 + .5 * t, asp=.72, flip=i % 2 == 0)
    return m


def speck(puffs, cel, foot=False):
    """A tree for the view of the whole island: a few clouds, no trunk."""
    m = Mesh(); top = max(p[1] for p in puffs)
    if foot:   # Low quality looks at these from near too: a flat trunk
        uv = cell(14); m.verts([[0, 0, 0]] * 4, np.tile([0, .6, .8], (4, 1)), uv, [(-.16, 0), (.16, 0), (.12, 1.7), (-.12, 1.7)], [[.6, .6, .6, 1]] * 4, [0, 1, 2, 0, 2, 3])
    for i, (x, y, z, s) in enumerate(puffs): puff(m, [x, y, z], s, cel if cel else i % 2, np.array([0, y - .8, 0]), .55 + .5 * (y / top) ** 1.5, flip=i % 2 == 0, asp=.9 if cel else 1.)
    return m


def birch(seed):
    m = oak(seed, [(0, 3.0, 0, .85), (.35, 2.3, .2, .7), (-.35, 2.45, -.2, .7), (0, 3.7, .05, .55)], 5, 1.25); return m


def dead(seed):
    g = np.random.default_rng(seed); m = Mesh(); trunk(m, .24, 2.0, (.25, .1), dead=True)
    top = np.array([.25, 2.0, .1])
    for i in range(6):
        a = i * 1.05 + g.normal() * .2; s = np.array([.25 * (.5 + i * .08), 1.1 + i * .17, .1 * (.5 + i * .08)]); L = g.uniform(.8, 1.5)
        e = s + np.array([np.cos(a) * L, .55 * L, np.sin(a) * L]); limb(m, s, e, .10, .05, True, 3)
        for b in (-.6, .6): limb(m, e, e + np.array([np.cos(a + b) * L * .6, .35 * L, np.sin(a + b) * L * .6]), .05, .012, True, 3)
        puff(m, e + [0, .25, 0], 1.5, 13, s, .8, flip=i % 2 == 0)
    limb(m, top, top + [.2, .8, -.1], .12, .03, True, 3)
    return m


def bush(seed, cel=3, n=6, r=.62):
    m = Mesh(); g = np.random.default_rng(seed)
    for i in range(n):
        a = i * 2.4; q = r * np.sqrt(i / n) * .9; y = .34 + .22 * (1 - q / r)
        puff(m, [np.cos(a) * q, y, np.sin(a) * q], g.uniform(.78, 1.0), cel, np.array([0, -.35, 0]), .62 + .38 * (1 - q / r) + (.1 if y > .5 else 0), flip=i % 2 == 0)
    return m


def cards(cel, n, w, h, lean=.18, sh=(.62, 1.05), ring=.0, x0=0., x1=1.):
    """Upright cards crossed at the foot (grass, reeds, wheat): normals point up, so they take the ground's light."""
    m = Mesh(); uv = cell(cel, x0, 0, x1, 1)
    for i in range(n):
        a = i * np.pi / n + .3; s = np.array([np.cos(a), 0, np.sin(a)]) * w / 2; o = np.array([-np.sin(a), 0, np.cos(a)]); l = o * lean * h * (1 if i % 2 else -1)
        b = o * ring * (1 if i % 2 else -1)
        m.verts([-s + b, s + b, s + b + l + [0, h, 0], -s + b + l + [0, h, 0]], np.tile([0, 1, 0.], (4, 1)), uv, np.zeros((4, 2)), [[sh[0]] * 3 + [1]] * 2 + [[sh[1]] * 3 + [1]] * 2, [0, 1, 2, 0, 2, 3])
    return m


def cards3():
    """Three tufts side by side, each a 1 x 1 card that turns to the camera (tuft.gdshader): UV over one cell, the
    instance says which. The foot of each card is its fixed point, UV2 the corner."""
    m = Mesh()
    for x, z, s, f in ((0, .10, 1.0, 0), (-.34, -.14, .82, 1), (.30, -.22, .74, 0)):
        uv = [(0, 1), (1, 1), (1, 0), (0, 0)]; uv = [uv[1], uv[0], uv[3], uv[2]] if f else uv
        m.verts([[x, 0, z]] * 4, np.tile([0, 1, 0.], (4, 1)), uv, [(-.5 * s, 0), (.5 * s, 0), (.5 * s, s), (-.5 * s, s)], [[.62, .62, .62, 1]] * 2 + [[1.0, 1.0, 1.0, 1]] * 2, [0, 1, 2, 0, 2, 3])
    return m


def flat(cel, w, y=.03):
    m = Mesh(); uv = cell(cel); q = w / 2
    m.verts([[-q, y, q], [q, y, q], [q, y, -q], [-q, y, -q]], np.tile([0, 1, 0.], (4, 1)), uv, np.zeros((4, 2)), [[1, 1, 1, 1]] * 4, [0, 1, 2, 0, 2, 3])
    return m


def crop_row(kind):
    """Two metres of a tilled row."""
    m = Mesh()
    if kind == "wheat":
        uv = cell(7)
        for i in range(3):
            for s, z in ((1, -.34), (-1, 0.0), (1, .34)):
                x = (i - 1) * .68 + (.2 if z == 0 else 0)
                m.verts([[x - .46, 0, z], [x + .46, 0, z], [x + .46, .98, z - .28], [x - .46, .98, z - .28]], np.tile([0, 1, 0.], (4, 1)), uv if s > 0 else [uv[1], uv[0], uv[3], uv[2]], np.zeros((4, 2)),
                        [[.5, .46, .40, 1]] * 2 + [[1.05, 1.05, 1.05, 1]] * 2, [0, 1, 2, 0, 2, 3])
    else:
        for i in range(3):
            q = flat(11, .74, .16); m.add(q, ((i - 1) * .68, 0, 0), ry=i * 1.1)
    return m


# ------------------------------------------------------------------------------------------------- rock
def crag(seed, kind, far=False):
    """Stylised rock: a few tall cut blocks leaning together. peak = a mountain's tooth, cliff = a flat-topped wall
    block, slab = a leaning shelf."""
    g = np.random.default_rng(seed); m = Mesh()

    def block(x, z, r, h, lean=(0, 0), top=.55, n=6, flat_top=0.0, y0=-.6):
        P = []; ph = g.random() * 6
        for lv, (y, s) in enumerate((((y0, 1.0), (h * g.uniform(.45, .60), .95), (h * g.uniform(.88, .96), top)) if flat_top else ((y0, 1.22), (h * g.uniform(.26, .38), g.uniform(.66, .80)), (h * g.uniform(.64, .76), top * 1.05)))):
            for k in range(n):
                a = ph + k * 2 * np.pi / n + g.normal() * .16; q = r * s * g.uniform(.86, 1.12)
                yy = y if lv == 0 else y + g.normal() * h * (.05 if not flat_top or lv == 1 else .012)
                P.append([x + np.cos(a) * q + lean[0] * y, yy, z + np.sin(a) * q + lean[1] * y])
        if not flat_top:   # a broken ridge, not a point
            a = g.random() * 6.28; q = r * .20
            for e, k in ((1, 1.05), (-1, g.uniform(.84, .97))): P.append([x + lean[0] * h + np.cos(a) * q * e, h * k, z + lean[1] * h + np.sin(a) * q * e])
        return np.array(P)
    B = []
    if kind == "peak":
        B.append(block(0, 0, 1.0, 2.5, (g.normal() * .06, g.normal() * .06), .26, 7))
        for i in range(4):
            a = i * 1.57 + g.normal() * .3; B.append(block(np.cos(a) * .72, np.sin(a) * .72, g.uniform(.45, .68), g.uniform(.9, 1.7), (np.cos(a) * -.10, np.sin(a) * -.10), .34, 5))
    elif kind == "cliff":   # local +z is the open side
        B.append(block(0, -.25, .95, 1.6, (0, 0), .92, 7, 1)); B.append(block(-.85, .02, .62, 1.38, (0, 0), .86, 6, 1)); B.append(block(.82, .0, .66, 1.48, (0, 0), .88, 6, 1))
        B.append(block(-.35, .62, .42, .92, (0, -.06), .7, 5, 1)); B.append(block(.45, .66, .36, .66, (0, -.06), .7, 5)); B.append(block(1.2, .55, .27, .40, (0, 0), .6, 5))
    elif kind == "slab":
        B.append(block(0, 0, .8, 1.1, (.25, 0), .75, 6, 1)); B.append(block(.7, .3, .5, .7, (.2, .1), .6, 5)); B.append(block(-.6, .35, .36, .45, (.1, .1), .6, 5))
    y1 = max(b[:, 1].max() for b in B)
    if far: B = [B[0], np.concatenate(B[1:])] if kind == "cliff" else [B[0]] + ([B[1]] if len(B) > 1 else [])
    for b in B: m.hull(b, "rock", WHITE, 2.0, lo=.50, y0=-.1, y1=y1 * .8, vary=g)
    return m


def boulder(seed):
    g = np.random.default_rng(seed); p = g.normal(size=(13, 3)); p /= np.linalg.norm(p, axis=1, keepdims=True); p *= [1.0, .72, .85]; m = Mesh()
    m.hull(p * g.uniform(.9, 1.08, (13, 1)) + [0, .3, 0], "rock", WHITE, 1.4, lo=.55, y0=-.2, y1=.9); return m


def stones(seed):
    """A handful of loose stones, a metre and a half across."""
    g = np.random.default_rng(seed); m = Mesh()
    for i in range(6):
        p = g.normal(size=(8, 3)); p /= np.linalg.norm(p, axis=1, keepdims=True); s = g.uniform(.10, .26)
        a = g.random() * 6.28; q = g.uniform(.1, .8); m.hull(p * [s, s * .7, s] + [np.cos(a) * q, s * .3, np.sin(a) * q], "rock", WHITE, 1.0, lo=.7, y0=0, y1=.3)
    return m


def peak(seed, far=False, n=15, ring=6, tall=2.5):
    """A crag like a small mountain: ridges run down from a broken top, gullies between them, scree at the foot. Vertex alpha = how
    high (0 foot .. 1 top), for the snow. Normals half smooth: rock, not foil."""
    g = np.random.default_rng(seed); n, ring = (9, 3) if far else (n, ring); k = 5; ph = g.random() * 6.28; am = g.uniform(.6, 1.2, k); off = np.sort(g.uniform(0, 1, k)) * .5 + np.arange(k); lean = g.normal(size=2) * .16; P = np.zeros((ring + 1, n, 3)); L = np.zeros((ring + 1, n))
    for j in range(ring + 1):
        t = j / ring
        for i in range(n):
            a = i * 2 * np.pi / n; u = (a + ph) / 6.2832 * k % k; dd = np.min([min(abs(u - o), k - abs(u - o)) for o in off]); w = am[int(np.argmin([min(abs(u - o), k - abs(u - o)) for o in off]))]; ridge = np.clip(1 - dd * 1.7, -.2, 1) * w
            r = (1.18 * (1 - t) ** 1.45 + .10 * (1 - t)) * (1 + .46 * (ridge - .35) * (1 - .35 * t)) + .045; r *= 1 + (g.normal() * .05 if j else 0); y = tall * (t ** .92) * (1 + .16 * (ridge - .4) * np.sin(np.pi * t)) + (g.normal() * .05 * tall if 0 < j < ring else 0) - (.6 if j == 0 else 0)
            P[j, i] = [np.cos(a) * r + lean[0] * t * t * 1.4, y, np.sin(a) * r + lean[1] * t * t * 1.4]; L[j, i] = .52 + .30 * np.clip(ridge, 0, 1) + .26 * t
    P[ring, :, 1] += g.normal(size=n) * .10; m = Mesh(); N = np.zeros_like(P); F = []
    for j in range(ring):
        for i in range(n):
            q = (i + 1) % n; A_, B_, C_, D_ = (j, i), (j, q), (j + 1, q), (j + 1, i)
            for t_ in (((B_, A_, D_), (B_, D_, C_)) if (i + j) % 2 else ((B_, A_, C_), (A_, D_, C_))):
                nn = np.cross(P[t_[1]] - P[t_[0]], P[t_[2]] - P[t_[0]]); F.append((t_, nn))
                for c in t_: N[c] += nn
    for i in range(1, n - 1): t_ = ((ring, i + 1), (ring, i), (ring, 0)); F.append((t_, np.cross(P[t_[1]] - P[t_[0]], P[t_[2]] - P[t_[0]])))
    N /= np.linalg.norm(N, axis=2, keepdims=True) + 1e-9; hi = P[..., 1].max()
    for t_, nn in F:
        nn = nn / (np.linalg.norm(nn) + 1e-9); v = g.uniform(.93, 1.05); pts = np.array([P[c] for c in t_]); no = np.array([N[c] * .62 + nn * .38 for c in t_]); no /= np.linalg.norm(no, axis=1, keepdims=True); c = np.ones((3, 4)); c[:, :3] = np.array([L[q] for q in t_])[:, None] * v; c[:, 3] = np.clip(pts[:, 1] / hi, 0, 1); m.verts(pts, no, pts[:, [0, 2]] / 2, np.tile([SL["rock"], 0.], (3, 1)), c, [0, 1, 2])
    return m


def crest(seed, far=False, tall=2.5):
    """A peak with its shoulders."""
    g = np.random.default_rng(seed + 50); m = peak(seed, far, tall=tall)
    for i in range(1 if far else 2): a = g.random() * 6.28 + i * 2.6; m.add(peak(seed + 10 + i, True if far else False, 10, 4, tall * g.uniform(.72, .95)), (np.cos(a) * .72, -.1, np.sin(a) * .72), ry=a, s=g.uniform(.50, .66))
    return m


# ------------------------------------------------------------------------------------------------- folk and beasts
def folk(seed=1, woman=False):
    """Someone on the road, 1.75 m: tunic, legs or skirt, arms, hood or hat, a bundle. White cloth takes the instance's colour; UV2.y
    = -1, 1 marks the legs and arms that swing (road_life.gdshader)."""
    m = A(seed); sk = (.95, .72, .55); W_ = (1, 1, 1); br = (.42, .30, .22)
    def T(p, r, c, sl="plaster", n=6, sw=0.):
        k = len(m.u2); m.tube(p, r, sl, c, n, 1.4)
        for q in m.u2[k:]: q[:, 1] = sw
    if woman: T([(0, .08, 0), (0, .55, 0), (0, .98, 0)], [.25, .20, .13], W_, n=8)
    else:
        for x, w in ((.09, .35), (-.09, -.35)): T([(x, .92, 0), (x, .48, 0), (x, .06, .03)], [.085, .07, .065], br, n=5, sw=w); T([(x, .05, -.04), (x, .05, .13)], [.05, .045], (.25, .17, .12), n=4, sw=w)
    T([(0, .72, 0), (0, .96, 0), (0, 1.28, 0), (0, 1.42, 0)], [(.20, .16) if not woman else (.16, .13), (.16, .12), (.20, .14), (.09, .08)], W_, n=8); T([(0, .93, 0), (0, .97, 0)], [.18, .18], br, n=8)
    for x, w in ((.22, -.3), (-.22, .3)): T([(x, 1.32, 0), (x * 1.15, 1.08, .02), (x * 1.05, .86, .10)], [.065, .055, .045], W_, n=5, sw=w); m.lump((x * 1.05, .83, .11), .05, "plaster", sk, 6)
    m.lump((0, 1.57, .01), .125, "plaster", sk, 10, (.92, 1.1, 1)); m.lump((0, 1.63, -.02), .14, "plaster", (.35, .22, .14) if seed % 2 else (.8, .6, .3), 8, (1, .82, 1))
    if seed % 3 == 0: m.cyl(.24, .22, .03, (0, 1.68, 0), "hay", (1, .85, .6), 9, cap="hay", foot=1); m.cyl(.13, .09, .13, (0, 1.70, 0), "hay", (1, .85, .6), 8, cap="hay", foot=1)
    if seed % 3 == 1: m.lump((0, 1.16, -.24), .20, "cloth", (.85, .66, .45), 9, (1, 1.15, .7))
    return m


def beast(kind, col=(.46, .24, .13)):
    import make_buildings as MB
    m = A(3); MB.horse(m, (0, 0, 0), 0, col, 1., kind=kind); return m


def oxcart():
    """A loaded cart behind its ox, 4.6 m from nose to tail, facing +z."""
    import make_buildings as MB
    m = A(5); MB.wagon(m, (0, 0, -1.6), -np.pi / 2, False); m.sacks((-.2, .9, -1.9), 5); m.barrel((.25, .85, -1.0), .8); MB.horse(m, (0, 0, 1.0), 0, (.50, .32, .20), .95, kind="cow"); return bake(m, 24, 1.6, .5)


# ------------------------------------------------------------------------------------------------- houses
OAK = (.56, .42, .32); DARK = (.40, .30, .24); PLAS = (1.0, .97, .90)


def house(w=3.6, d=4.6, h=2.5, rh=2.3, floors=1, roof="roof", rcol=(1, 1, 1), pcol=PLAS, chimney=1, stone=.7, timber=True, sag=.10, dormer=False,
          porch=False, jetty=.0, lean_to=False, detail=1, seed=1, shut=(.62, .78, .72), door=0):
    """A timber-framed house, door toward +z, with real courses on its roof. Metres (a storey 2.4)."""
    m = A(seed); m.cut = None if not detail else 2.6; W, D = w / 2, d / 2; O = (.78, .60, .45); r = m.r
    if not detail: m.box((w, h * floors + stone, d), (0, -.1, 0), "plaster", np.array(pcol) * .95, tile=2.6, foot=.6, skip="bt"); m.gable(w, d, rh, (0, h * floors + stone - .1, 0), roof, rcol, over=.42, thick=.17, tile=1.6, seg=1, wall="plaster", wallcol=pcol, edgecol=DARK); return m
    m.cb((w + .24, stone, d + .24), (0, -.12, 0), "stone", (.92, .88, .82), b=.06, tile=1.6, foot=.7); y = stone - .12
    for f in range(floors):
        j = jetty * f; WW, DD = W + j, D + j; hh = h if f == 0 else h * .92; m.box((WW * 2, hh, DD * 2), (0, y, 0), "plaster" if timber != "plank" else "planks", np.array(pcol), tile=2.4, foot=.82, skip="bt")
        if timber:
            if j: [m.bm((sx * (WW - .1), y - .02, -DD), (sx * (WW - .1), y - .02, DD), .22, DARK2) for sx in (1, -1)]
            for ax, L, s_, n in (("x", 2 * WW, 1, 2 + (w > 3.9)), ("x", 2 * WW, -1, 2), ("z", 2 * DD, 1, 3), ("z", 2 * DD, -1, 3)):
                P = (lambda u, v, e=0.: np.array([u, y + v, s_ * (DD + .04 + e)])) if ax == "x" else (lambda u, v, e=0.: np.array([s_ * (WW + .04 + e), y + v, u])); c = lambda: np.array(O) * r.uniform(.9, 1.08)
                for v in (.08, hh - .10): m.beam(P(-L / 2 - .02, v, .02), P(L / 2 + .02, v, .02), .19, "beam", c(), .13, tile=.9)
                for k in range(n + 1): u = -L / 2 + L * k / n; m.beam(P(u, .1), P(u, hh - .1), .20 if k in (0, n) else .15, "beam", c(), .11, tile=.9)
                if ax == "z" or f:
                    for k in ((0, n - 1) if n > 2 else (0,)): u0, u1 = -L / 2 + L * (k + .1) / n, -L / 2 + L * (k + .9) / n; m.beam(P(u0 if k else u1, hh * .93), P(u1 if k else u0, .18), .11, "beam", c(), .09, tile=.9)
        zz = (-D * .52, 0., D * .55) if d > 4.5 else (-D * .5, D * .5)
        for sx in (1, -1):
            for z in zz[:: 1 if f else 2]: m.win((sx * (WW + .03), y + hh * .34, z), sx * np.pi / 2, .62, .82, O, shut if f == 0 or floors == 1 else None, box=(f == 0 and sx > 0))
        for x in ((-WW * .5, WW * .5) if f else (WW * .56,)): m.win((x, y + hh * .34, DD + .03), 0, .62, .82, O, shut if f else None, box=bool(f) or seed % 2 == 0)
        m.win((0, y + hh * .34, -DD - .03), np.pi, .62, .82, O)
        if f == 0:
            x = -WW * .30; m.arch((x, y - .32, DD + .04), 0, .92, 1.35, (.98, .92, .82) if door == 0 else (1.05, .8, .6), "ashlar" if door == 0 else "beam", d=.24, t=.17, n=5, step=False); m.cb((1.5, .20, .62), (x, -.02, DD + .42), "stone", (.95, .92, .88), b=.04, tile=1.2); m.lamp((x + .85, 0, DD + .55), 1.9) if seed % 3 == 0 else None
        y += hh
    WW, DD = W + jetty * (floors - 1), D + jetty * (floors - 1); th = roof == "thatch"
    m.roof(WW * 2, DD * 2, rh, (0, y - .02, 0), 0, roof, rcol, .42, .58 if not th else .72, 1.75 if not th else 2.0, .075 if not th else .12, sag, .16, "plaster" if timber != "plank" else "planks", np.array(pcol) * .97, 2.4, O, seg=2, finial=None, thick=.15 if not th else .24)
    for sz in (1, -1): z = sz * (DD + .05); m.beam((0, y, z), (0, y + rh * .82, z), .15, "beam", O, .09); [m.beam((s_ * WW * .52, y + .04, z), (0, y + rh * .52, z), .12, "beam", O, .08) for s_ in (1, -1)]; m.win((0, y + rh * .16, z + sz * .02), 0 if sz > 0 else np.pi, .46, .56, O)
    if chimney: x, z = -WW * .46, -DD * .42; m.cb((.66, y + rh * .62 + 1.35, .66), (x, 0, z), "stone", (.92, .82, .74), b=.05, tile=1.1); t = y + rh * .62 + 1.35; m.cb((.86, .16, .86), (x, t, z), "stone", (.80, .74, .68), b=.05, tile=1.1, under=True); m.cyl(.14, .12, .30, (x, t + .15, z), "roof", (.8, .7, .66), 7, cap="planks", capcol=(.1, .1, .1))
    if dormer:
        for s_ in (1, -1): a = A(5); a.cut = None; a.box((1.0, .8, 1.5), (0, 0, -.5), "plaster", pcol, tile=2.4, skip="btk"); a.roof(1.0, 1.6, .65, (0, .8, -.5), 0, roof, rcol, .2, .42, 1.75, wall="plaster", wcol=pcol, seg=1, barge=.12); a.win((0, .12, .27), 0, .48, .54, O); m.put(a, (s_ * WW * .50, y + rh * .22, DD * .1), s_ * np.pi / 2)
    if lean_to:
        x = W + .85; m.box((1.7, 1.45, d * .6), (x, 0, -D * .25), "planks", (1.0, .84, .70), tile=1.4, foot=.6, skip="btl"); z0, z1 = -D * .25 - d * .30 - .2, -D * .25 + d * .30 + .2
        for c in range(3):
            f = lambda t, l=0.: (W + 1.98 - 1.98 * t, 1.42 + 1.0 * t + l); (xa, ya), (xb, yb) = f(c / 3, .08), f((c + 1) / 3); m.strip((xa, ya, z1), (xa, ya, z0), (xb, yb, z0), (xb, yb, z1), roof, rcol, c, 1.75, np.array([0, .10, 0]))
    if porch:
        for x in (-1.6, .5): m.post((x, 0, DD + 1.35), 2.15, .16, O)
        a = A(6); a.cut = None; a.roof(1.5, 2.6, .6, (0, 0, 0), np.pi / 2, roof, rcol, .2, .42, 1.75, one=-1 if False else 0, seg=1, barge=.12); m.put(a, (-.55, 2.2, DD + .72))
    return bake(m, 40, 2.8, .42)


DARK2 = (.55, .42, .33)


def windmill():
    m = A(7); m.cyl(2.5, 2.35, 1.1, (0, -.3, 0), "stone", (.95, .90, .82), 14, tile=1.6, foot=.65, cap=None); m.cyl(2.25, 1.55, 5.4, (0, .8, 0), "plaster", (1.05, .99, .89), 14, tile=2.6, foot=.85, cap=None); m.ring(1.2, 2.55, 2.5, .16, (0, 0, 0), "planks", (1.05, .88, .66), 14, 1.3)
    for k in range(10): a = k * np.pi / 5; d = np.array([np.cos(a), 0, np.sin(a)]); e = np.array([np.cos(a + np.pi / 5), 0, np.sin(a + np.pi / 5)]); m.bm(d * 2.42 + [0, 2.6, 0], d * 2.42 + [0, 3.4, 0], .10); m.bm(d * 2.42 + [0, 3.35, 0], e * 2.42 + [0, 3.35, 0], .09); m.bm(d * 1.95 + [0, 1.6, 0], d * 2.45 + [0, 2.5, 0], .12)
    m.ring(1.2, 1.85, 6.0, .22, (0, 0, 0), "planks", (.8, .6, .45), 14); m.rcone(2.05, 2.3, (0, 6.15, 0), "roof", (.80, .68, .66), 14, .55, 1.8, .07, finial=(.6,)); m.arch((0, .05, 2.28), 0, 1.05, 1.35, (.98, .92, .82), d=.4, key=None); m.win((0, 4.0, 1.86), 0, .6, .8); m.win((1.95, 3.3, 0), np.pi / 2, .6, .8); m.win((-1.95, 3.3, 0), -np.pi / 2, .6, .8)
    m.beam((0, 6.6, 0), (0, 6.6, 2.5), .28, col=DARK); m.cyl(.32, .32, .3, (0, 6.45, 2.4), "beam", DARK, 6); m.sacks((1.9, 0, 2.2), 4); return bake(m, 40, 3.0, .42)


def sails():
    m = Mesh()
    for k in range(4):
        a = k * np.pi / 2; d = np.array([np.cos(a), np.sin(a), 0]); s = np.array([-d[1], d[0], 0]); m.beam(d * .1, d * 4.0, .13, col=DARK)
        q = [d * .9 + s * .06, d * 3.9 + s * .06, d * 3.9 + s * 1.05, d * .9 + s * .85]
        for z, qq in ((.06, q), (.05, q[::-1])): m.face([p + [0, 0, z] for p in qq], "cloth", (.98, .90, .76), tile=1.2, n=(0, .55, .83))
        for t in (.9, 1.65, 2.4, 3.15, 3.9): m.beam(d * t + [0, 0, .08], d * t + s * 1.0 + [0, 0, .08], .06, col=OAK)
        m.beam(d * .9 + s * .95 + [0, 0, .08], d * 3.9 + s * 1.05 + [0, 0, .08], .06, col=OAK)
    return m


def fence(n=1, broken=False):
    """A 2 m bay of split-rail fence along x."""
    m = Mesh(); c = (.82, .72, .62)
    m.box((.15, 1.05, .15), (-1.0, -.1, 0), "beam", c, foot=.6, taper=.8, grain=(0, 1, 0))
    m.beam((-1.05, .72, .02), (1.05, .68 if not broken else .2, .03), .10, col=c, h=.07); m.beam((-1.05, .36, -.02), (1.05, .40, .0), .10, col=c, h=.07); return m


def wall_run():
    """Two metres of dry-stone field wall along x."""
    m = Mesh(); g = np.random.default_rng(4)
    for i in range(4):
        x = -.78 + i * .52; m.box((.54, g.uniform(.55, .68), .42), (x, -.08, 0), "stone", (.88, .85, .78), tile=1.0, foot=.6, taper=.88)
    return m


def hay():
    m = A(8); m.lump((0, .62, 0), .95, "hay", (1.08, .95, .72), 16, (1, .95, 1), 1.1, .6); m.lump((0, 1.35, 0), .52, "hay", (1.15, 1.0, .75), 12, (1, 1.0, 1), 1.1, .8); m.beam((0, 1.7, 0), (0, 2.15, 0), .07, col=DARK); return m


def bale():
    m = Mesh(); R = rot("z", np.pi / 2); m.cyl(.55, .55, 1.0, (.5, .5, 0), "hay", (1, .94, .82), 10, M=R, cap="hay", foot=1.0); return m


def logs(): m = A(9); m.logs((0, 0, 0), 0, 3, 2.6, .24); return bake(m, 32, 1.6, .5)


def stump():
    m = Mesh(); m.cyl(.36, .27, .42, (0, -.05, 0), "bark", (.95, .85, .75), 7, foot=.6); return m


def crate(): m = A(10); m.crate((0, 0, 0), .8); return bake(m, 24, 1.0, .6)


def barrel(): m = A(11); m.barrel((0, 0, 0), 1.08); return bake(m, 24, 1.0, .6)


def wheel(m, at, r=.45, axis="z"):
    n = 10; a = np.arange(n + 1) * 2 * np.pi / n; at = np.array(at, float)
    p = lambda q, rr, z: at + [np.cos(a[q]) * rr, np.sin(a[q]) * rr, z]
    for k in range(n):
        for z, o in ((.05, 1), (-.05, -1)):
            f = [p(k, r * .78, z), p(k, r, z), p(k + 1, r, z), p(k + 1, r * .78, z)]; m.face(f if o > 0 else f[::-1], "beam", OAK)
        m.face([p(k, r, .05), p(k, r, -.05), p(k + 1, r, -.05), p(k + 1, r, .05)], "beam", DARK)
    for k in range(3): b = k * np.pi / 3; e = np.array([np.cos(b), np.sin(b), 0]) * r * .8; m.beam(at - e, at + e, .07, col=OAK)


def cart(load="hay", cover=None):
    import make_buildings as MB
    m = A(12)
    if load == "hay": MB.wagon(m, (0, 0, 0), 0, False); m.lump((0, 1.25, 0), .85, "hay", (1.1, .97, .74), 16, (1.55, .62, .85), 1.1, .65)
    else: MB.wagon(m, (0, 0, 0), 0, True)
    o = Mesh(); o.add(m, s=.86); return bake(o, 32, 1.6, .5)


def stall(col=(.8, .3, .25), goods=0):
    import make_buildings as MB
    m = A(13 + goods); MB.stall(m, (0, 0, 0), 0, col, goods, 2.7); m.barrel((1.75, 0, .5), .9); m.crate((-1.75, 0, .4), .6, .3); return bake(m, 36, 2.0, .45)


def tent(col=(.86, .30, .22)):
    import make_buildings as MB
    m = A(17); MB.pavilion(m, (0, 0, 0), 1.7, 1.7); return bake(m, 36, 2.4, .5)


def well():
    import make_buildings as MB
    m = A(18); MB.well(m, (0, 0, 0)); return bake(m, 36, 1.8, .45)


def laundry():
    m = Mesh()
    for x in (-1.6, 1.6): m.box((.1, 2.1, .1), (x, 0, 0), "beam", OAK, foot=.7, grain=(0, 1, 0)); m.beam((x, 2.0, -.35), (x, 2.0, .35), .08, col=OAK)
    for i, (x, w, h, c) in enumerate(((-1.05, .7, .95, (.96, .94, .88)), (-.2, .62, .75, (.62, .72, .84)), (.55, .7, 1.0, (.94, .88, .72)), (1.2, .45, .6, (.78, .42, .36)))):
        z = -.06 if i % 2 else .06; P = [(x - w / 2, 1.95 - h, z + .07), (x + w / 2, 1.95 - h, z + .07), (x + w / 2, 1.95, z), (x - w / 2, 1.95, z)]
        m.face(P, "cloth", c, tile=1.0, shade=[.88, .88, 1, 1]); m.face(P[::-1], "cloth", c, tile=1.0, shade=[1, 1, .88, .88])
    m.beam((-1.6, 1.96, 0), (1.6, 1.96, 0), .025, col=(.8, .75, .6)); return m


def waystone():
    m = Mesh(); g = np.random.default_rng(3); P = []
    for y, r in ((-.3, .42), (.9, .36), (1.9, .26), (2.15, .12)):
        for k in range(5): a = k * 1.2566 + y * .1; P.append([np.cos(a) * r * g.uniform(.9, 1.1), y, np.sin(a) * r * .7])
    m.hull(P, "rock", (1.0, .97, .92), 1.4, lo=.6)
    m.face([(-.13, .95, .262), (.13, .95, .262), (.13, 1.35, .235), (0, 1.55, .225), (-.13, 1.35, .235)], "rock", (.42, .75, .85), tile=1.4)
    for i in range(5): a = i * 1.26; m.add(boulder(i), (np.cos(a) * .75, -.05, np.sin(a) * .75), s=.22)
    return m


def signpost():
    m = Mesh(); m.box((.14, 2.3, .14), (0, -.1, 0), "beam", OAK, foot=.7, grain=(0, 1, 0))
    for y, a in ((1.75, .3), (1.35, 2.2)): m.box((1.1, .26, .06), (np.cos(a) * .4, y, -np.sin(a) * .4), "planks", (1, .86, .66), ry=a, tile=.8)
    return m


def shrinelet():
    m = Mesh(); m.box((1.3, .3, 1.3), (0, 0, 0), "stone", (.95, .92, .88), tile=1.0); m.box((.75, 1.15, .75), (0, .3, 0), "stone", (1, .97, .92), tile=1.0); m.box((.95, .8, .95), (0, 1.45, 0), "plaster", PLAS, tile=2); m.box((.5, .55, .1), (0, 1.55, .46), "window", (1.25, .95, .6)); m.gable(1.0, 1.0, .6, (0, 2.25, 0), "roof", WHITE, over=.2, thick=.1, tile=1.2, seg=1, edgecol=DARK, wall="plaster"); return m


def jetty():
    m = Mesh()
    for k in range(8): m.box((1.7, .12, .92), (0, .75 + .02 * (k % 2), .5 + k * 1.0), "planks", (.86, .78, .70), tile=1.0, skip="", foot=.8, ry=.02 * ((k * 7) % 3 - 1), grain=(1, 0, 0))
    for z in (.4, 3.1, 5.8, 8.2):
        for x in (-.85, .85): m.cyl(.13, .11, 2.6, (x, -1.4, z), "bark", (.8, .7, .62), 6, foot=.5)
    return m


def boat(sail=True):
    m = Mesh(); n = 6; L = 4.4; zs = np.linspace(-L / 2, L / 2, n + 1); w = lambda z: .82 * (1 - abs(z / (L / 2)) ** 2.4) + .04; k = lambda z: .22 * (z / (L / 2)) ** 2
    for i in range(n):
        a, b = zs[i], zs[i + 1]
        for s in (1, -1):
            P = [(s * w(a) * .55, -.15 + k(a), a), (s * w(b) * .55, -.15 + k(b), b), (s * w(b), .52 + k(b) * 1.4, b), (s * w(a), .52 + k(a) * 1.4, a)]
            m.face(P[::-1] if s > 0 else P, "planks", (.80, .60, .44), tile=1.0, shade=[1, 1, .7, .7] if s > 0 else [.7, .7, 1, 1]); q = [np.array(p) * [.9, 1, .97] for p in P]; m.face(q if s > 0 else q[::-1], "planks", (.6, .48, .38), tile=1.0)
        m.face([(-w(a) * .6, .02 + k(a), a), (w(a) * .6, .02 + k(a), a), (w(b) * .6, .02 + k(b), b), (-w(b) * .6, .02 + k(b), b)][::-1], "planks", (.75, .6, .46), tile=1.0)
    for z in (-1.1, .9): m.box((1.35, .07, .3), (0, .38, z), "planks", (.95, .8, .62), tile=1)
    if sail:
        m.beam((0, 0, .2), (0, 4.0, .2), .1, col=OAK); m.beam((-1.15, 3.55, .24), (1.15, 3.55, .24), .08, col=OAK)
        for s in (1, -1):
            for r in range(3):
                y0, y1 = 3.55 - r * .85, 3.55 - (r + 1) * .85; z0, z1 = [.25 + .42 * np.sin(q / 3 * np.pi * .9) for q in (r, r + 1)]; P = [(-1.12, y1, z1), (1.12, y1, z1), (1.12, y0, z0), (-1.12, y0, z0)]; m.face(P if s > 0 else P[::-1], "cloth", (.96, .90, .78) if r != 1 else (.80, .34, .26), tile=1.3)
    return m


def pillar(broken=0):
    m = Mesh(); h = 3.6 if not broken else 1.6; m.box((1.0, .35, 1.0), (0, -.1, 0), "stone", (.95, .93, .88), tile=1.2); m.cyl(.36, .31, h, (0, .25, 0), "plaster", (.86, .84, .78), 9, foot=.7, tile=2.2, cap="rock")
    if not broken: m.box((.95, .3, .95), (0, h + .25, 0), "stone", (1, .97, .92), tile=1.2)
    return m


def cone_volcano():
    """A cinder cone with a glowing throat and two streams of lava (colour alpha 0 = it glows)."""
    m = Mesh(); g = np.random.default_rng(5); n = 14; prof = [(3.7, -.5), (2.9, .7), (2.0, 2.3), (1.35, 3.9), (.95, 4.9)]
    R = [[np.array((np.cos(k * 2 * np.pi / n) * r * (1 + .13 * (-1) ** k * (i < 4) + g.normal() * .03), y + g.normal() * .12 - (.55 if k in (3, 9) and i == 4 else 0), np.sin(k * 2 * np.pi / n) * r * (1 + .13 * (-1) ** k * (i < 4) + g.normal() * .03))) for k in range(n)] for i, (r, y) in enumerate(prof)]
    for i, (a, b) in enumerate(zip(R, R[1:])):
        s = (.62, .78, .92, 1.05)[i]
        for k in range(n): q = (k + 1) % n; v = g.uniform(.85, 1.12); m.face([a[q], a[k], b[k], b[q]], "rock", np.array((.25, .20, .20)) * v, tile=2.2, shade=[s, s, s * 1.15, s * 1.15])
        for k in (3, 9):   # streams down two gullies
            o = lambda P, w: [P[k] * 1.035 + (P[(k + 1) % n] - P[k]) * w, P[k] * 1.035 + (P[(k - 1) % n] - P[k]) * w]; w0, w1 = (.42, .30, .24, .20, .22)[i], (.42, .30, .24, .20, .22)[i + 1]
            A, B = o(a, w0), o(b, w1); m.face([A[0] + [0, .08, 0], A[1] + [0, .08, 0], B[1] + [0, .08, 0], B[0] + [0, .08, 0]], "magma", (1.5, 1.2, .9), tile=1.6); m.c[-1][:, 3] = .5
    top = R[-1]; c = np.array([0, 3.9, 0])
    for k in range(n): m.face([top[(k + 1) % n], top[k], top[k] * [.62, 1, .62] - [0, .55, 0], top[(k + 1) % n] * [.62, 1, .62] - [0, .55, 0]], "rock", (.24, .16, .14), tile=2)
    m.face([(p_ * [.7, 0, .7]) + [0, 4.25, 0] for p_ in top][::-1], "magma", (1.6, 1.3, .9), tile=1.2); m.c[-1][:, 3] = .5
    return m


KIT_FOL = {"oak0": oak(1, [(0, 2.75, 0, 1.05), (.95, 2.25, .2, .82), (-.85, 2.3, .4, .85), (-.1, 2.2, -.95, .85), (.35, 2.05, .95, .72)], 6, 1.42),
           "oak1": oak(2, [(0, 2.9, 0, 1.0), (.75, 2.35, -.5, .82), (-.75, 2.55, -.1, .85), (.1, 2.2, .8, .82)], 7, 1.42),
           "oak_far": oak(1, [(0, 2.75, 0, 1.15), (.75, 2.25, .35, .95), (-.75, 2.3, .0, .95)], 3, 1.75, far=True),
           "pine0": pine(3, 5, 6, 4.6, 1.30), "pine1": pine(4, 5, 6, 3.8, 1.2), "pine_far": pine(3, 4, 5, 4.6, 1.42, far=True),
           "pine_speck": speck([(0, 1.3, 0, 2.3), (.1, 2.6, 0, 1.7), (0, 3.7, 0, 1.1)], 3), "pine_lo": speck([(0, 1.3, 0, 2.3), (.1, 2.6, 0, 1.7), (0, 3.7, 0, 1.1)], 3, True), "oak_lo": speck([(0, 2.9, 0, 2.3), (.8, 2.2, .4, 2.0), (-.8, 2.3, .1, 2.1), (.1, 2.0, -.8, 1.9)], 0, True), "oak_speck": speck([(0, 2.9, 0, 2.3), (.8, 2.2, .4, 2.0), (-.8, 2.3, .1, 2.1), (.1, 2.0, -.8, 1.9)], 0), "cypress": cypress(3), "dead": dead(3), "cover": cards3(), "bush": bush(3), "bush2": bush(5, 0, 5, .7), "fern": cards(9, 3, 1.15, .62, .5, (.55, 1.0)),
           "tuft": cards(4, 3, 1.05, .62, .30), "tall": cards(5, 3, 1.15, .82, .22), "reed": cards(6, 3, 1.25, 1.75, .10), "flower": cards(8, 2, .95, .72, .25), "flower2": cards(12, 2, .95, .72, .25),
           "lily": flat(10, 1.7), "wheat": crop_row("wheat"), "cabbage": crop_row("cabbage"), "twig": cards(13, 2, 1.3, 1.0, .1)}
KIT_ROCK = {"peak0": crest(1), "peak1": crest(2, tall=2.1), "peak2": crest(7), "cliff0": crag(3, "cliff"), "cliff1": crag(4, "cliff"), "slab": crag(5, "slab"), "peak0_far": crest(1, True), "peak1_far": crest(2, True, 2.1), "cliff0_far": crag(3, "cliff", True), "slab_far": crag(5, "slab", True), "boulder0": boulder(1), "boulder1": boulder(2), "stones": stones(3)}
R1, R2, R3 = (.86, .72, .68), (.82, .80, .84), (1.05, .86, .70)
for q_ in KIT_ROCK.values():   # how high in the rock: the snow lies by it
    y_ = np.concatenate(q_.p)[:, 1]; lo_, hi_ = max(y_.min(), 0.), y_.max()
    for p_, c_ in zip(q_.p, q_.c): c_[:, 3] = np.clip((p_[:, 1] - lo_) / (hi_ - lo_), 0, 1)
KIT_PROP = {"cottage0": house(3.6, 4.6, 2.2, 2.6, 1, "thatch", (1, .96, .90), sag=.14, seed=2, shut=(.36, .52, .72)), "cottage1": house(3.7, 5.0, 2.3, 2.6, 1, "roof", R1, lean_to=True, seed=3, shut=(.62, .78, .52)), "house0": house(3.9, 5.2, 2.4, 2.8, 2, "roof", R1, jetty=.22, seed=4, shut=(.72, .30, .24)),
            "house1": house(4.3, 5.6, 2.5, 3.0, 2, "slate", (1.05, 1.02, 1.0), pcol=(1.02, .95, .82), jetty=.18, dormer=True, porch=True, seed=5), "house_far": house(3.8, 5.0, 3.6, 2.5, 1, "roof", R1, timber=False, detail=0, chimney=0),
            "barn": house(5.0, 7.0, 3.0, 3.2, 1, "thatch", (.95, .88, .80), pcol=(1.05, .50, .36), chimney=0, timber="plank", sag=.14, seed=6, shut=(1.05, 1.0, .92)), "windmill": windmill(), "sails": sails(), "fence": fence(), "wall": wall_run(), "hay": hay(), "bale": bale(), "logs": logs(), "stump": stump(),
            "crate": crate(), "barrel": barrel(), "cart": cart(), "wagon": cart("goods"), "stall0": stall((.80, .28, .22), 0), "stall1": stall((.28, .46, .66), 1), "stall2": stall((.90, .66, .24), 2), "tent": tent(), "well": well(), "laundry": laundry(),
            "waystone": waystone(), "sign": signpost(), "shrinelet": shrinelet(), "jetty": jetty(), "boat": boat(True), "rowboat": boat(False), "pillar": pillar(), "pillar_b": pillar(1), "volcano": cone_volcano()}

HOUSES = {k: None for k in ("cottage0", "cottage1", "house0", "house1", "barn")}
def firebowl(): m = A(21); m.cb((.9, .5, .9), (0, 0, 0), "ashlar", (.95, .88, .80), b=.06); m.cyl(.30, .22, 1.3, (0, .5, 0), "basalt", (1.1, 1.0, .95), 8, cap=None); m.brazier((0, 1.8, 0), .1, 1.0, "gold", stem=False); return bake(m, 24, 1.6, .5)
def menhir():
    m = A(22); m.tube([(0, -.3, 0), (0, .9, .05), (.08, 1.9, .05), (.12, 2.5, 0)], [(.52, .34), (.50, .32), (.40, .26), (.20, .16)], "rock", (.98, .95, .90), 7, 2.2, under=.75); k = 0
    for x0, y0, x1, y1 in ((0, .9, 0, 1.7), (0, 1.25, .18, 1.5), (0, 1.25, -.18, 1.5)): m.beam((x0 + .04, y0, .39), (x1 + .06, y1, .34), .06, "gold", (1.6, 1.3, .9), .05); m.c[-1][:, 3] = .5
    for i in range(4): a = i * 1.57 + .4; m.lump((np.cos(a) * .5, .0, np.sin(a) * .42), .18, "leaf", (.60, .85, .42), 8)
    return bake(m, 24, 1.6, .5)
KIT_PROP.update({"firebowl": firebowl(), "menhir": menhir(), "folk0": folk(1), "folk1": folk(3), "folk2": folk(2, True), "sheep": beast("sheep"), "cow": beast("cow", (.55, .33, .20)), "horse": beast("horse"), "oxcart": oxcart()})
arch.LOD = 1
KIT_PROP.update({"cottage0_f": house(3.6, 4.6, 2.2, 2.6, 1, "thatch", (1, .96, .90), seed=2), "cottage1_f": house(3.7, 5.0, 2.3, 2.6, 1, "roof", R1, lean_to=True, seed=3), "house0_f": house(3.9, 5.2, 2.4, 2.8, 2, "roof", R1, jetty=.22, seed=4),
                 "house1_f": house(4.3, 5.6, 2.5, 3.0, 2, "slate", (1.05, 1.02, 1.0), pcol=(1.02, .95, .82), jetty=.18, seed=5), "barn_f": house(5.0, 7.0, 3.0, 3.2, 1, "thatch", (.95, .88, .80), pcol=(1.05, .50, .36), chimney=0, timber="plank", seed=6), "windmill_f": windmill()})
arch.LOD = 0

if __name__ == "__main__":
    out = {}
    for grp, kit in (("f", KIT_FOL), ("r", KIT_ROCK), ("p", KIT_PROP)):
        for n, m in kit.items():
            print(f"{grp} {n:10s} {m.tris:5d} tris"); a = m.arrays()
            for k, v in a.items(): out[f"{grp}.{n}.{k}"] = v
    np.savez_compressed(sys.argv[1] + "/kit.npz", **out)
