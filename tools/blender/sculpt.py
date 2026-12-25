"""A small sculpting bench in code (24 Dec 2026, round 50): a creature is a list of soft forms (limbs, eggs, slabs, rings) that melt into each
other or are cut out of each other. From the same forms come the mesh, the skin weights and every texel of the pictures: normals from the
form's own slope with bark, bone or bronze worked into it, shade from how closed in a place is, paint by material.
  P = Parts();  P.part("skull", cell=.05, tris=2500);  P.limb([a, b, c], [ra, rb, rc], mat, bone, k)...
  build(P, path, bones=[(name, parent, position)], clip=(name, seconds, function), size=1024)
Needs numba, scikit-image, xatlas, opencv, bpy (its decimator)."""
import os, sys, json, struct
import numpy as np, cv2
from numba import njit, prange
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../textures"))
from reatlas import raster, tangents, norm, lay_out, smooth
from scipy.ndimage import gaussian_filter, distance_transform_edt

V = lambda *a: np.array(a, float)
LIMB, EGG, SLAB, RING = 0, 1, 2, 3
NF = 32   # fields of a form


def rot(ax, a):
    c, s = np.cos(a), np.sin(a); return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[ax], float)


def look(d, up=(0, 1, 0)):
    """A frame whose z looks along d."""
    z = norm(V(*d)); x = np.cross(V(*up), z); x = norm(x) if np.linalg.norm(x) > 1e-4 else V(1, 0, 0); return np.stack([x, np.cross(z, x), z], 1)


class Parts:
    def __init__(s): s.few = 1.; s.f, s.parts, s.cur, s.mats, s.M, s.o, s.s = [], [], -1, {}, np.eye(3), V(0, 0, 0), 1.

    def mat(s, name, col, col2=None, detail=0, amp=0., scale=1., rough=.8, metal=0., glow=0.):
        """detail: 0 plain, 1 bone, 2 bark, 3 bronze, 4 drowned skin, 5 scales, 6 coral / barnacle, 7 water, 8 planks, 9 cloth / weed,
        10 wet cloth clinging in folds across it, 11 chain, 12 crazed china"""
        s.mats[name] = (len(s.mats), dict(col=col, col2=col2 or col, detail=detail, amp=amp, scale=scale, rough=rough, metal=metal, glow=glow)); return name

    def part(s, name, cell, tris): s.parts.append((name, cell, tris)); s.cur = len(s.parts) - 1; return s

    def at(s, o=(0, 0, 0), M=None, k=1.): s.o, s.M, s.s = V(*o), np.eye(3) if M is None else M, k; return s

    def _add(s, kind, c, R, a, b, k, op, mat, bone, bone2=None, L=0.):
        r = np.zeros(NF); r[0] = kind; r[1:4] = s.M @ (V(*c) * s.s) + s.o; r[4:13] = (s.M @ R).ravel(); r[13:17] = np.array(list(a) + [0] * (4 - len(a))) * (s.s if kind != RING else 1); r[17:19] = np.array(b) * s.s if len(b) else 0
        if kind == RING: r[13:15] = np.array(a[:2]) * s.s; r[15] = a[2] if len(a) > 2 else 7.
        r[19] = k * s.s; r[20] = op; r[21] = s.mats[mat][0]; r[22] = bone; r[23] = bone if bone2 is None else bone2; r[24] = s.cur; r[25] = L; s.f.append(r); return s

    def limb(s, pts, rad, mat, bone=0, k=.1, op=0, flat=1., cuts=1, up=(0, 0, 1)):
        """A bough through pts; rad at each; flat < 1 squashes it across `up`. bone: one, or one per point."""
        pts = [V(*p) for p in pts]; rad = list(rad)
        if cuts > 1:      # Catmull-Rom: smooth bends
            q = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]; o, r, bo = [], [], []; b = bone if np.ndim(bone) else [bone] * len(pts)
            for i in range(len(pts) - 1):
                for t in np.arange(cuts) / cuts:
                    a0, a1, a2, a3 = q[i:i + 4]; o.append(.5 * (2 * a1 + (a2 - a0) * t + (2 * a0 - 5 * a1 + 4 * a2 - a3) * t * t + (3 * a1 - a0 - 3 * a2 + a3) * t ** 3)); r.append(rad[i] * (1 - t) + rad[i + 1] * t); bo.append(b[i] if t < .5 else b[i + 1])
            pts, rad, bone = o + [pts[-1]], r + [rad[-1]], bo + [b[-1]]
        L = 0.
        for i in range(len(pts) - 1):
            d = pts[i + 1] - pts[i]; l = np.linalg.norm(d)
            if l < 1e-6: continue
            R = look(d, up); b = bone if not np.ndim(bone) else bone[i]; b2 = bone if not np.ndim(bone) else bone[i + 1]
            s._add(LIMB, pts[i], R, (l, rad[i], rad[i + 1], 0), (flat, 0), k, op, mat, b, b2, L); s.f[-1][16] = 0; s.f[-1][17] = flat; L += l * s.s
        return s

    def egg(s, c, r, mat, bone=0, k=.1, op=0, M=None): return s._add(EGG, c, np.eye(3) if M is None else M, tuple(np.array(r) * np.ones(3)), (), k, op, mat, bone)

    def slab(s, c, half, mat, bone=0, k=.05, op=0, M=None, round=.02): return s._add(SLAB, c, np.eye(3) if M is None else M, tuple(half) + (round,), (), k, op, mat, bone)

    def floor(s, y=0., mat=None):
        """Cuts the part off at the ground."""
        o = s.o, s.M, s.s; s.at(); s.slab((0, y - 2, 0), (12, 2, 12), mat or next(iter(s.mats)), 0, .02, 1); s.o, s.M, s.s = o; return s

    def ring(s, c, R, r, mat, bone=0, k=.05, op=0, M=None, arc=7.): return s._add(RING, c, np.eye(3) if M is None else M, (R, r, arc), (), k, op, mat, bone)      # in the frame's xy plane, open below by arc


@njit(cache=True, fastmath=True)
def _h(x, y, z):
    n = (x * 374761393 + y * 668265263 + z * 2147483647) & 0x7fffffff; n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff; return ((n ^ (n >> 16)) & 0xffff) / 65535.


@njit(cache=True, fastmath=True)
def noise(x, y, z):
    i, j, k = int(np.floor(x)), int(np.floor(y)), int(np.floor(z)); u, v, w = x - i, y - j, z - k; u, v, w = u * u * (3 - 2 * u), v * v * (3 - 2 * v), w * w * (3 - 2 * w); r = 0.
    for a in range(2):
        for b in range(2):
            for c in range(2): r += _h(i + a, j + b, k + c) * (u if a else 1 - u) * (v if b else 1 - v) * (w if c else 1 - w)
    return r


@njit(cache=True, fastmath=True)
def cells(x, y, z):
    """Distance to the nearest and the second nearest of scattered points."""
    i, j, k = int(np.floor(x)), int(np.floor(y)), int(np.floor(z)); d1 = d2 = 9.
    for a in range(-1, 2):
        for b in range(-1, 2):
            for c in range(-1, 2):
                p, q, r = i + a, j + b, k + c; e = np.sqrt((p + _h(p, q, r) - x) ** 2 + (q + _h(q, r, p + 7) - y) ** 2 + (r + _h(r, p, q + 13) - z) ** 2)
                if e < d1: d2 = d1; d1 = e
                elif e < d2: d2 = e
    return d1, d2


@njit(cache=True, fastmath=True)
def form(f, px, py, pz):
    """Distance to one form, and where on it: along (metres), round (radians)."""
    x, y, z = px - f[1], py - f[2], pz - f[3]; u = f[4] * x + f[7] * y + f[10] * z; v = f[5] * x + f[8] * y + f[11] * z; w = f[6] * x + f[9] * y + f[12] * z; kd = f[0]
    if kd == 0:
        l, ra, rb, fl = f[13], f[14], f[15], f[17]; t = min(max(w / l, 0.), 1.); r = ra + (rb - ra) * t; e = np.sqrt(u * u + v * v / (fl * fl)); c = w - t * l; return np.sqrt(e * e + c * c) * min(1., fl + (1 - fl) * .5) - r * min(1., fl + (1 - fl) * .5), f[25] + w, np.arctan2(v, u)
    if kd == 1:
        a, b, c = f[13], f[14], f[15]; k0 = np.sqrt((u / a) ** 2 + (v / b) ** 2 + (w / c) ** 2); k1 = np.sqrt((u / (a * a)) ** 2 + (v / (b * b)) ** 2 + (w / (c * c)) ** 2); return (k0 * (k0 - 1) / k1 if k1 > 1e-9 else -min(a, b, c)), v, np.arctan2(w, u)
    if kd == 2:
        r = f[16]; qx, qy, qz = abs(u) - f[13] + r, abs(v) - f[14] + r, abs(w) - f[15] + r; return np.sqrt(max(qx, 0.) ** 2 + max(qy, 0.) ** 2 + max(qz, 0.) ** 2) + min(max(qx, max(qy, qz)), 0.) - r, v, u
    R, r, arc = f[13], f[14], f[15]; a = np.arctan2(u, v)
    if abs(a) > arc: s = arc if a > 0 else -arc; ex, ey = np.sin(s) * R, np.cos(s) * R; return np.sqrt((u - ex) ** 2 + (v - ey) ** 2 + w * w) - r, a * R, 0.
    e = np.sqrt(u * u + v * v) - R; return np.sqrt(e * e + w * w) - r, a * R, np.arctan2(w, e)


@njit(cache=True, fastmath=True)
def bound(f):
    if f[0] == 0: return max(f[14], f[15]) + f[13]
    if f[0] == 1: return max(f[13], max(f[14], f[15]))
    if f[0] == 2: return np.sqrt(f[13] ** 2 + f[14] ** 2 + f[15] ** 2)
    return f[13] + f[14]


@njit(cache=True, fastmath=True)
def detail(kind, amp, sc, px, py, pz, al, ro, rad):
    """Relief worked into the surface, metres outward."""
    x, y, z = px / sc, py / sc, pz / sc
    if kind == 1:     # bone: fine grain along it, pits, a few cracks
        g = noise(ro * 5.0, al / sc * .7, 3.) - .5; d1, d2 = cells(x * .42, y * .42, z * .42); cr = (1 - min(1., (d2 - d1) * 26.)) * min(1., max(0., noise(x * .5 + 3, y * .5, z * .5) - .45) * 6.); return amp * (g * .7 + (noise(x * 2, y * 2, z * 2) - .5) * .6 - cr * .5 - max(0., .22 - cells(x * 3.1, y * 3.1, z * 3.1)[0]) * 3.)
    if kind == 2:     # bark: deep plaits that wander
        q = ro * max(2., np.round(rad * 6.3 / sc * .62)) / 6.283 * 2 + (noise(x * .45, y * .45, z * .45) - .5) * 3.6 + (noise(x * 1.3, y * 1.3, z * 1.3) - .5) * 1.6; g = abs((q - np.floor(q)) - .5) * 2; b = noise(np.floor(q) * 3.7, al / sc * .55, 1.); return amp * (g ** .6 * 1.3 - .7 + (b - .5) * .7 + (noise(x * 3, y * 3, z * 3) - .5) * .5)
    if kind == 3: return amp * ((noise(x * 2.2, y * 2.2, z * 2.2) - .5) * .8 - max(0., .3 - cells(x * 1.3, y * 1.3, z * 1.3)[0]) * 1.6)
    if kind == 4: return amp * ((noise(x, y, z) - .5) + (noise(x * 2.6, y * 2.6, z * 2.6) - .5) * .5 - (1 - min(1., abs(noise(x * .9 + 9, y * .9, z * .9) - .5) * 14)) * .5)
    if kind == 5:     # scales in rows
        n = max(6., np.round(rad * 6.283 / sc)); a = al / sc; row = np.floor(a); q = ro * n / 6.283 + (.5 if int(row) % 2 else 0.); fx = q - np.floor(q) - .5; fy = a - row; d = np.sqrt(fx * fx * 1.6 + (fy - .1) ** 2); return amp * ((1. - min(1., d * 1.55)) ** .7 * 1.2 + (.5 - fy) * .5 - .45)
    if kind == 6: d1, d2 = cells(x, y, z); return amp * (max(0., .55 - d1) * 2.2 - max(0., .20 - d1) * 5.)
    if kind == 7: return amp * (np.sin(ro * 3 + al / sc * 2.2 + noise(x, y, z) * 4) * .5 + noise(x * 1.7, y * 1.7, z * 1.7) - .5)
    if kind == 8: q = ro / sc if abs(ro) < 50 else 0.; g = abs(q - np.floor(q) - .5) * 2; return amp * (min(1., (1 - g) * 9.) - 1 + (noise(ro / sc * 4, al / sc * .5, 1.) - .5) * .5)
    if kind == 10:    # a wet sheet wound round something: folds that wander, split and lie flat again
        q = al / sc + (noise(x * .55, y * .55, z * .55) - .5) * 3.4 + (noise(x * 1.5 + 4, y * 1.5, z * 1.5) - .5) * .9; g = 1 - abs((q - np.floor(q)) - .5) * 2; h = noise(np.floor(q) * 5.3, y * .5, z * .5 + x * .5); return amp * (g ** 1.7 * (.35 + 1.25 * h) - .45 + (noise(x * 4, y * 4, z * 4) - .5) * .16)
    if kind == 11:    # links, each turned a quarter from the last
        q = al / sc; n = np.floor(q); u = q - n - .5; w = np.sin(ro + (1.5708 if int(n) % 2 else 0.)); d = np.sqrt((u * 1.7) ** 2 + w * w * .85); return amp * (max(0., 1 - abs(d - .62) * 3.2) * 1.5 - .7)
    if kind == 12:    # old glaze: hair cracks, chips, a soft wave under it
        d1, d2 = cells(x + noise(x * 2, y * 2, z * 2) * .5, y, z); cr = max(0., 1 - (d2 - d1) * 24.) * min(1., max(0., noise(x * .7 + 5, y * .7, z * .7) - .42) * 8.); return amp * ((noise(x * .8, y * .8, z * .8) - .5) * .8 - cr * 1.1 - max(0., .13 - cells(x * 1.7 + 3, y * 1.7, z * 1.7)[0]) * 9.)
    if kind == 9: return amp * (np.sin(ro * max(3., np.round(rad * 9 / sc)) + noise(x, y, z) * 3) * .6 + noise(x * 2, y * 2, z * 2) - .5)
    return 0.


@njit(cache=True, fastmath=True)
def field(F, D, part, px, py, pz, fine, W):
    """Union of all forms of a part (or of all parts, part = -1). W out: [mat a, mat b, mix, along, round, radius]"""
    d = 9e9; ma = mb = 0.; mix = 0.; al = ro = 0.; rad = 1.; low = 9e9
    for i in range(len(F)):
        f = F[i]
        if part >= 0 and f[24] != part: continue
        op, k = f[20], max(f[19], 1e-4); c = np.sqrt((px - f[1]) ** 2 + (py - f[2]) ** 2 + (pz - f[3]) ** 2) - bound(f)
        if op == 0 and c > d + k: continue
        if op > 0 and c > k - d and c > -d + k: continue
        e, a, r = form(f, px, py, pz)
        if op == 0:
            h = min(max(.5 + .5 * (d - e) / k, 0.), 1.)
            if e < low: low = e; al, ro = a, r; rad = f[14] if f[0] == 0 else (f[13] if f[0] != 3 else f[14])
            if h > .5: mb = ma if h < 1 else f[21]; ma = f[21]; mix = (1 - h) * 2 if h < 1 else 0.
            elif h > 0: mb = f[21]; mix = max(mix, h * 2)
            d = d * (1 - h) + e * h - k * h * (1 - h)
        else:     # cut out (1), or groove painted with its material (2)
            h = min(max(.5 - .5 * (d + e) / k, 0.), 1.); d = d * (1 - h) + (-e) * h + k * h * (1 - h)
            if h > .5: mb = ma; ma = f[21]; mix = (1 - h) * 2
    if W.size: W[0] = ma; W[1] = mb; W[2] = mix; W[3] = al; W[4] = ro; W[5] = rad
    if fine: m = D[int(ma)]; d -= detail(int(m[0]), m[1], m[2], px, py, pz, al, ro, rad) * (1 - .6 * mix)
    return d


@njit(cache=True, parallel=True, fastmath=True)
def grid(F, D, part, lo, cell, n, fine):
    out = np.empty((n[0], n[1], n[2]), np.float32); W = np.zeros(0)
    for i in prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]): out[i, j, k] = field(F, D, part, lo[0] + i * cell, lo[1] + j * cell, lo[2] + k * cell, fine, W)
    return out


@njit(cache=True, parallel=True, fastmath=True)
def shade(F, D, tp, P, N, near):
    """For every texel: normal of the worked surface, openness, hollow (+) or edge (-), the two materials."""
    n = len(P); O = np.zeros((n, 11), np.float32)
    for i in prange(n):
        W = np.zeros(6); Z = np.zeros(0); x, y, z = P[i]; nx, ny, nz = N[i]; part = tp[i]
        for _ in range(4): d = field(F, D, part, x, y, z, False, Z); x -= nx * d * .8; y -= ny * d * .8; z -= nz * d * .8
        h = near * .5; g = np.zeros(3); d0 = field(F, D, part, x, y, z, True, W)
        g[0] = field(F, D, part, x + h, y, z, True, Z) - field(F, D, part, x - h, y, z, True, Z); g[1] = field(F, D, part, x, y + h, z, True, Z) - field(F, D, part, x, y - h, z, True, Z); g[2] = field(F, D, part, x, y, z + h, True, Z) - field(F, D, part, x, y, z - h, True, Z); l = np.sqrt((g ** 2).sum()) + 1e-9; g /= l
        ao = 0.; wt = 0.
        for s in (4., 9., 20., 44.): q = near * s; w = 1. / s ** .35; ao += w * min(1., max(0., field(F, D, -1, x + g[0] * q, y + g[1] * q, z + g[2] * q, False, Z) / q)); wt += w
        r = near * 3.; cv = 0.
        for a in range(3):
            for sg in (-1., 1.): cv += field(F, D, part, x + (r * sg if a == 0 else 0.), y + (r * sg if a == 1 else 0.), z + (r * sg if a == 2 else 0.), True, Z)
        O[i, 0:3] = g; O[i, 3] = ao / wt; O[i, 4] = (cv / 6 - d0) / r; O[i, 5] = W[0]; O[i, 6] = W[1]; O[i, 7] = W[2]; O[i, 8] = W[3]; O[i, 9] = W[4]; O[i, 10] = d0
    return O


@njit(cache=True, parallel=True, fastmath=True)
def weigh(F, tp, P, nb, soft):
    O = np.zeros((len(P), nb), np.float32)
    for i in prange(len(P)):
        for q in range(len(F)):
            f = F[q]
            if f[24] != tp[i] or f[20] != 0: continue
            e, a, r = form(f, P[i, 0], P[i, 1], P[i, 2]); w = np.exp(-max(e, 0.) / soft - 0.) * (1. if e < 0 else 1.)
            if f[0] == 0: t = min(max((a - f[25]) / max(f[13], 1e-6), 0.), 1.); t = t * t * (3 - 2 * t); O[i, int(f[22])] += w * (1 - t); O[i, int(f[23])] += w * t
            else: O[i, int(f[22])] += w
    return O


def decimate(v, t, n):
    import bpy
    me = bpy.data.meshes.new("m"); me.from_pydata(v.tolist(), [], t.tolist()); ob = bpy.data.objects.new("m", me); bpy.context.scene.collection.objects.link(ob); md = ob.modifiers.new("d", "DECIMATE"); md.ratio = min(1., n / len(t)); md.use_collapse_triangulate = True
    e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); vv = np.empty(len(e.vertices) * 3); e.vertices.foreach_get("co", vv); e.calc_loop_triangles(); tt = np.empty(len(e.loop_triangles) * 3, int); e.loop_triangles.foreach_get("vertices", tt); bpy.data.objects.remove(ob); return vv.reshape(-1, 3), tt.reshape(-1, 3)


def mesh(P, fine_cell=1.):
    from skimage.measure import marching_cubes
    F = np.array(P.f); D = np.array([[m["detail"], m["amp"], m["scale"]] for _, m in sorted(P.mats.values(), key=lambda q: q[0])], float); VV, TT, TP, b = [], [], [], 0
    for i, (name, cell, tris) in enumerate(P.parts):
        f = F[F[:, 24] == i]; add = f[f[:, 20] == 0]
        if not len(add): continue
        cell *= fine_cell; r = np.array([bound(q) for q in add])[:, None]; lim = add[:, 0] == 0; c = add[:, 1:4].copy(); c2 = c.copy(); c2[lim] += add[lim][:, [6, 9, 12]] * add[lim, 13:14]; rr = r.copy(); rr[lim, 0] = np.maximum(add[lim, 14], add[lim, 15]); lo = np.minimum(c - rr, c2 - rr).min(0) - cell * 3; hi = np.maximum(c + rr, c2 + rr).max(0) + cell * 3
        n = np.ceil((hi - lo) / cell).astype(np.int64) + 1; g = grid(F, D, i, lo, cell, n, False); v, t, _, _ = marching_cubes(g, 0.); v = v * cell + lo; t = t[:, ::-1]
        k = len(t); v, t = decimate(v, t, tris * P.few * (1.45 if name.rstrip('-1') in ('face', 'head', 'bell', 'choir', 'crowns') else 1))
        # what lies inside another part is never seen (unless the two move apart: P.keep names those that stay whole)
        W = np.zeros(0); cen = v[t].mean(1); hid = np.zeros(len(t), bool)
        for j in range(len(P.parts)):
            if not name.startswith(getattr(P, "keep", ()) or "\0") and j != i and P.parts[j][0][0] != "_": hid |= np.array([field(F, D, j, *q, False, W) for q in cen]) < -cell * 1.0
        t = t[~hid]; use = np.unique(t); m = np.zeros(len(v), int); m[use] = np.arange(len(use)); v, t = v[use], m[t]; print(f"  {name:12s} grid {n.tolist()} {k} -> {len(t)} tris"); VV.append(v); TT.append(t + b); TP += [i] * len(v); b += len(v)
    v, t, tp = np.concatenate(VV), np.concatenate(TT), np.array(TP); a = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1); t = t[a > 1e-7]; fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (fn * (v[t].mean(1) - v[t].mean((0, 1)))).sum() < 0: t = t[:, ::-1]
    e = .012; W = np.zeros(0); N = np.array([[field(F, D, tp[i], *(v[i] + d), False, W) - field(F, D, tp[i], *(v[i] - d), False, W) for d in np.eye(3) * e] for i in range(len(v))]); return F, D, v, norm(N), t, tp


def build(P, out, bones=None, clip=None, size=1024, name="Boss", light=1., soft=.10, view=None, fine_cell=1.):
    """P.paint, if set: (weights, points, part names) -> weights, a brush over what the forms gave."""
    F, D, v, nr, t, tp = mesh(P, fine_cell); M = [m for _, m in sorted(P.mats.values(), key=lambda q: q[0])]; print(f"  {name}: {len(t)} tris"); uv3, ch, ut = lay_out(v, nr, None, t, size, 3, 2.5); print(f"  {ch} charts, {ut * 100:.0f}% used")
    # corners -> vertices
    key = np.concatenate([t.reshape(-1, 1), np.round(uv3.reshape(-1, 2) * 1e6)], 1); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); src = t.reshape(-1)[first]; pos, nrm, uv, tri, part = v[src], nr[src], uv3.reshape(-1, 2)[first], inv.reshape(-1, 3), tp[src]
    tid, bar = raster(uv[tri].astype(np.float64), size, 2.0); ok = tid >= 0; T = tri[tid[ok]]; B = bar[ok][..., None]; X = (pos[T] * B).sum(1); N = norm((nrm[T] * B).sum(1)); tpx = part[T[:, 0]]; H = np.ptp(v[:, 1]); tex = np.sqrt(np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1).sum() / 2 / ok.sum()); print(f"  a texel is {tex * 100:.1f} cm")
    O = shade(F, D, tpx.astype(np.int64), X, N, max(tex, .006)); g, ao, cv = O[:, :3].astype(float), O[:, 3], O[:, 4]; a, b, mix = O[:, 5].astype(int), O[:, 6].astype(int), O[:, 7] * .5; pick = lambda k: np.array([m[k] for m in M], float)
    c1, c2 = pick("col"), pick("col2"); nz = np.array([noise(*q) for q in X / (H * .055)]) if len(X) else 0; n2 = np.array([noise(*q) for q in X / (H * .016) + 5.]); q = np.clip(nz * .65 + n2 * .5 - .08, 0, 1)[:, None]
    col = (c1[a] * (1 - q) + c2[a] * q) * (1 - mix[:, None]) + (c1[b] * (1 - q) + c2[b] * q) * mix[:, None]
    gl = pick("glow")[a] * (1 - mix) + pick("glow")[b] * mix; hol = np.clip(-cv * 2.2, 0, 1); edg = np.clip(cv * 2.2, 0, 1) if False else np.clip(cv * 2.6, 0, 1); up = np.clip(g[:, 1] * .5 + .5, 0, 1)
    # what is closed in is dark and cool, edges are worn pale, tops catch the sky
    hgt = (X[:, 1] - X[:, 1].min()) / H; dirt = np.clip((1 - ao) * 1.1 + hol * .8 + (np.array([noise(*q) for q in X / (H * .10) + 11.]) - .55) * .9 + (.30 - hgt) * .5, 0, 1) * np.where(gl > .05, 0, 1); col = col * (1 - .52 * dirt[:, None]) + col * np.array([.62, .60, .66]) * .30 * dirt[:, None]
    s = (.26 + .80 * np.clip(ao, 0, 1) ** 1.25) * (1 - .60 * hol) * (1 + .50 * edg) * (.72 + .36 * up) * light; s = np.where(gl > .05, 1., s)[:, None]; col = col * s * np.array([1., 1., 1.]) ** 1 * (1 + (1 - np.clip(s, 0, 1)) * np.array([-.10, -.02, .10])) ; col += (edg * np.clip(ao, 0, 1) * .05)[:, None]
    # tangent space
    tg, sg = tangents(pos, nrm, uv, tri); Tn = norm((tg[T] * B).sum(1)); Tn = norm(Tn - N * (Tn * N).sum(1, keepdims=True)); Bn = np.cross(N, Tn) * sg[T[:, 0]][:, None]; g = np.where((g * N).sum(1, keepdims=True) < .15, norm(g + N * .6), g); nt = norm(np.stack([(g * Tn).sum(1), (g * Bn).sum(1), np.maximum((g * N).sum(1), .08)], 1))
    def img(x, bg):
        x = np.asarray(x, np.float32); k = x.shape[1] if x.ndim > 1 else 1; im = np.zeros((size, size, k), np.float32); im[ok] = x.reshape(-1, k); _, ix = distance_transform_edt(~ok, return_indices=True); return im[ix[0], ix[1]]
    e8 = lambda x: np.round(np.clip(x, 0, 1) * 255).astype(np.uint8); png = lambda x: cv2.imencode(".png", x, [cv2.IMWRITE_PNG_COMPRESSION, 7])[1].tobytes()
    bc = np.where(gl[:, None] > .05, col * .55, col); em = col * np.clip(gl, 0, 1)[:, None]
    # light spills out of the glowing places on what is near
    E = np.zeros((size, size, 3), np.float32); E[ok] = em; pics = {"BC": png(e8(img(bc, 0))[..., ::-1]), "N": png(e8(img(nt * .5 + .5, 0))[..., ::-1]), "ORM": png(e8(img(np.stack([np.clip(ao * (1 - .4 * hol), .1, 1), pick("rough")[a] * (1 - .25 * edg), pick("metal")[a] * (1 - mix)], 1), 0))[..., ::-1]), "E": png(e8(img(em, 0) * (ok | (distance_transform_edt(~ok) < 3))[..., None])[..., ::-1])}
    J = None
    if bones:
        w = weigh(F, part.astype(np.int64), pos, len(bones), soft); w = P.paint(w / (w.sum(1, keepdims=True) + 1e-9), pos, np.array([q[0] for q in P.parts])[part]) if getattr(P, "paint", None) else w; o = np.argsort(-w, 1)[:, :4]; ww = np.take_along_axis(w, o, 1); ww /= ww.sum(1, keepdims=True) + 1e-9; J = (o, ww)
    build.last = (J, bones, clip); write(out, name, pos, nrm, uv, tri, pics, bones, J, clip, any(m["glow"] for m in M)); print("  wrote", out, os.path.getsize(out) // 1024, "KB"); return pos, nrm, uv, tri, cv2.imdecode(np.frombuffer(pics["BC"], np.uint8), 1)[..., ::-1].astype(np.float32) / 255 + cv2.imdecode(np.frombuffer(pics["E"], np.uint8), 1)[..., ::-1].astype(np.float32) / 255


def skinned(pos, J, bones, bp, tr, tu):
    """The points in a pose: tr = every bone's place in its parent's frame, tu = {bone: turn}."""
    R, T = [], []
    for i, (_, p, _q) in enumerate(bones):
        r = tu.get(i, np.eye(3)); R.append(r if p < 0 else R[p] @ r); T.append(np.array(tr[i], float) if p < 0 else T[p] + R[p] @ tr[i])
    R, T = np.array(R), np.array(T); o, w = J; return sum(w[:, k:k + 1] * (np.einsum("nij,nj->ni", R[o[:, k]], pos - bp[o[:, k]]) + T[o[:, k]]) for k in range(o.shape[1]))


def lowest(pos, J, bones, bp, tr, tu): return skinned(pos[::5], (J[0][::5], J[1][::5]), bones, bp, tr, tu)[:, 1].min()


def write(path, name, pos, nrm, uv, tri, pics, bones, J, clip, glows):
    blob = bytearray(); views, accs = [], []
    def raw(b, target=None):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(b), **({"target": target} if target else {})}); blob.extend(b); return len(views) - 1
    def put(a, ct, ty, target=None, mm=False):
        d = {"bufferView": raw(a.tobytes(), target), "componentType": ct, "count": len(a), "type": ty}
        if mm: d["min"] = np.atleast_1d(a.min(0)).astype(float).tolist(); d["max"] = np.atleast_1d(a.max(0)).astype(float).tolist()
        accs.append(d); return len(accs) - 1
    at = {"POSITION": put(pos.astype("<f4"), 5126, "VEC3", 34962, True), "NORMAL": put(nrm.astype("<f4"), 5126, "VEC3", 34962), "TEXCOORD_0": put(uv.astype("<f4"), 5126, "VEC2", 34962)}
    if J: at["JOINTS_0"] = put(J[0].astype("<u2"), 5123, "VEC4", 34962); at["WEIGHTS_0"] = put(J[1].astype("<f4"), 5126, "VEC4", 34962)
    pr = {"attributes": at, "indices": put(tri.astype("<u4").reshape(-1), 5125, "SCALAR", 34963), "material": 0}; order = ["E", "N", "ORM", "BC"]
    j = {"asset": {"version": "2.0", "generator": "godseed sculpt"}, "scene": 0, "meshes": [{"name": "SM_" + name, "primitives": [pr]}], "samplers": [{"magFilter": 9729, "minFilter": 9987}],
         "images": [{"name": "T_%s_%s" % (name, k), "mimeType": "image/png", "bufferView": raw(pics[k])} for k in order], "textures": [{"source": i, "sampler": 0} for i in range(4)],
         "materials": [{"name": "MAT_" + name, "doubleSided": False, "normalTexture": {"index": 1}, "occlusionTexture": {"index": 2}, "pbrMetallicRoughness": {"baseColorTexture": {"index": 3}, "metallicRoughnessTexture": {"index": 2}}}]}
    if glows: j["materials"][0].update(emissiveFactor=[1, 1, 1], emissiveTexture={"index": 0}, extensions={"KHR_materials_emissive_strength": {"emissiveStrength": 3}}); j["extensionsUsed"] = ["KHR_materials_emissive_strength"]
    if not bones: j["nodes"] = [{"mesh": 0, "name": "SM_" + name}]; j["scenes"] = [{"nodes": [0]}]
    else:
        nodes = []; bp = np.array([b[2] for b in bones], float)
        for i, (n, p, q) in enumerate(bones): nodes.append({"name": n, "translation": (bp[i] - (bp[p] if p >= 0 else 0)).tolist(), "rotation": [0, 0, 0, 1], "children": [k for k, b in enumerate(bones) if b[1] == i]})
        for n in nodes:
            if not n["children"]: del n["children"]
        ibm = np.tile(np.eye(4), (len(bones), 1, 1)); ibm[:, :3, 3] = -bp; j["skins"] = [{"joints": list(range(len(bones))), "inverseBindMatrices": put(ibm.transpose(0, 2, 1).reshape(-1, 16).astype("<f4"), 5126, "MAT4"), "skeleton": 0}]
        nodes += [{"name": "SM_" + name, "mesh": 0, "skin": 0}, {"name": "Armature", "children": [0, len(bones)]}]; j["nodes"] = nodes; j["scenes"] = [{"nodes": [len(bones) + 1]}]
        for c in ([clip] if clip and isinstance(clip[0], str) else clip or []):      # one clip or a list: (name, seconds, function[, True: keep him above the ground])
            nm, sec, fn = c[:3]; K = int(round(sec * 24)) + 1; ts = np.linspace(0, sec, K); tr = np.zeros((K, len(bones), 3)); rq = np.zeros((K, len(bones), 4))
            for k, x in enumerate(ts):
                mv, tu = fn(x / sec)           # {bone: metres}, {bone: 3x3 turn in the parent's frame}
                for i in range(len(bones)): tr[k, i] = np.array(nodes[i]["translation"]) + mv.get(i, 0); rq[k, i] = quat(tu[i]) if i in tu else (0, 0, 0, 1)
                if len(c) > 3 and c[3]: tr[k, 0, 1] += max(0., -.06 - lowest(pos, J, bones, bp, tr[k], tu))
            for i in range(len(bones)):
                for k in range(1, K):
                    if (rq[k, i] * rq[k - 1, i]).sum() < 0: rq[k, i] *= -1
            tin = put(ts.astype("<f4"), 5126, "SCALAR", None, True); sam, cha = [], []
            for i in range(len(bones)):
                for what, d, ty in (("rotation", rq[:, i], "VEC4"), ("translation", tr[:, i], "VEC3")):
                    if what == "translation" and np.ptp(d, 0).max() < 1e-5: continue
                    sam.append({"input": tin, "output": put(d.astype("<f4"), 5126, ty), "interpolation": "LINEAR"}); cha.append({"sampler": len(sam) - 1, "target": {"node": i, "path": what}})
            j.setdefault("animations", []).append({"name": nm, "samplers": sam, "channels": cha})
    while len(blob) % 4: blob.append(0)
    j["accessors"], j["bufferViews"], j["buffers"] = accs, views, [{"byteLength": len(blob)}]; s = json.dumps(j, separators=(",", ":")).encode(); s += b" " * (-len(s) % 4)
    with open(path, "wb") as f: f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(s) + len(blob)) + struct.pack("<II", len(s), 0x4E4F534A) + s + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
    stem = os.path.splitext(path)[0]
    for k in order:      # the pictures Godot took out of the old model
        q = "%s_T_%s_%s.png" % (stem, name, k)
        if os.path.exists(q): open(q, "wb").write(pics[k])


def quat(m):
    w = np.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    if w > 1e-3: return np.array([(m[2, 1] - m[1, 2]) / (4 * w), (m[0, 2] - m[2, 0]) / (4 * w), (m[1, 0] - m[0, 1]) / (4 * w), w])
    i = int(np.argmax(np.diag(m))); q = np.zeros(4); j, k = (i + 1) % 3, (i + 2) % 3; s = np.sqrt(max(1e-12, 1 + m[i, i] - m[j, j] - m[k, k])) * 2; q[i] = s / 4; q[j] = (m[i, j] + m[j, i]) / s; q[k] = (m[i, k] + m[k, i]) / s; q[3] = (m[k, j] - m[j, k]) / s; return q


def poses(r, path, S=420, yaw=.55, pit=8, side=None):
    """A sheet of every clip, seven moments each, quick and without an engine."""
    import faces
    pos, nrm, uv, tri, bc = r; J, bones, clip = build.last; bp = np.array([b[2] for b in bones], float); rows = []; sd = side or np.ptp(pos[:, 1]) * 1.5; Q = rot("x", np.radians(pit)) @ rot("y", -yaw)
    for c in ([clip] if isinstance(clip[0], str) else clip):
        ims = []
        for x in np.linspace(0, 1, 7):
            mv, tu = c[2](x); tr = np.array([bp[i] - (bp[b[1]] if b[1] >= 0 else 0) + mv.get(i, 0) for i, b in enumerate(bones)])
            if len(c) > 3 and c[3]: tr[0, 1] += max(0., -.06 - lowest(pos, J, bones, bp, tr, tu))
            print('   %-6s %.2f lowest %.2f%s' % (c[0], x, lowest(pos, J, bones, bp, tr, tu), '  root up %.2f' % (tr[0, 1] - bp[0][1] - mv.get(0, [0, 0])[1])))
            q = skinned(pos, J, bones, bp, tr, tu); n = smooth_normals(q, tri, pos); p = q @ Q.T; g = dict(pos=p, nrm=n @ Q.T, uv=uv, tri=tri, bc=bc.astype(np.float32)); im = np.clip(faces.picture(g, S, [0, sd * .86, sd]) * 1.35, 0, 1) ** .75; im = im.copy(); y = int((sd * .86) / sd * S); im[min(y, S - 1):min(y, S - 1) + 1] = (.9, .4, .1); ims.append(im)
        im = (np.concatenate(ims, 1) * 255).astype(np.uint8)[..., ::-1].copy(); cv2.putText(im, "%s %.1fs" % (c[0], c[1]), (8, 24), 0, .7, (255, 255, 255), 2); rows.append(im)
    cv2.imwrite(path, np.concatenate(rows, 0))


def smooth_normals(q, tri, pos):
    f = np.cross(q[tri[:, 1]] - q[tri[:, 0]], q[tri[:, 2]] - q[tri[:, 0]]); _, inv = np.unique(np.round(pos * 1e4), axis=0, return_inverse=True); inv = inv.ravel(); n = np.zeros((inv.max() + 1, 3)); [np.add.at(n, inv[tri[:, k]], f) for k in range(3)]; return norm(n[inv])


def picture(r, path, views=((0, 8), (.7, 14), (-1.35, 10)), S=720, side=None, top=None):
    """Quick look without an engine."""
    import faces
    pos, nrm, uv, tri, bc = r; ims = []
    for yaw, pit in views:
        R = rot("x", np.radians(pit)) @ rot("y", -yaw); p = pos @ R.T; sd = side or max(np.ptp(p[:, 0]), np.ptp(p[:, 1])) * 1.06; g = dict(pos=p, nrm=nrm @ R.T, uv=uv, tri=tri, bc=bc.astype(np.float32)); im = faces.picture(g, S, [(p[:, 0].max() + p[:, 0].min()) / 2, (p[:, 1].max() + p[:, 1].min()) / 2 + sd / 2 if top is None else top, sd]); ims.append(np.clip(im * 1.35, 0, 1) ** .75)
    cv2.imwrite(path, (np.concatenate(ims, 1) * 255).astype(np.uint8)[..., ::-1])
