#!/usr/bin/env python3
"""New texture atlas for a Tripo model: the same mesh, rig and clips, its pictures laid out again in few large pieces.

Why (24 Dec 2026): Tripo's low-poly models come with 1,000-5,600 loose UV scraps that cover 3-20% of their pictures. A scrap
is a few texels wide, so one ASTC 8x8 block holds several unrelated ones, and every mipmap (a unit in battle is 75-200 pixels
tall) averages neighbours that have nothing to do with each other: steel, cloth and skin all became the same mud.
This cuts the mesh into a few hundred large charts (xatlas), fills 60-75% of the picture, and carries colour, normal, ORM and
glow over texel by texel (the geometry is the same, so nothing is projected). Normals are turned into the new tangent space.
Fewer seams also mean a third fewer vertices, and Godot's own mesh LODs begin to work.

  pip install xatlas numba opencv-python scipy numpy
  python3 tools/textures/reatlas.py [--size 1024] [--paint 1.0] [--hollow] [--out x.glb] [--sheet x.png] model.glb ...
Without --out the GLB is changed in place. --paint: how much light, cavity and edge wear is painted into the colour map (0 off).
"""
import argparse, json, struct, sys, os
import numpy as np, cv2, xatlas
from numba import njit
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.ndimage import distance_transform_edt, gaussian_filter

MIX = 1.0      # how far the Hollow's look replaces the model's own colours (--mix)

CT = {5120: 'i1', 5121: 'u1', 5122: 'i2', 5123: 'u2', 5125: 'u4', 5126: 'f4'}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def read_glb(p):
    b = open(p, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    return json.loads(b[20:20 + n]), b[28 + n:]


def view(j, b, i):
    v = j['bufferViews'][i]
    o = v.get('byteOffset', 0)
    return b[o:o + v['byteLength']]


def acc(j, b, i):
    a = j['accessors'][i]
    v = j['bufferViews'][a['bufferView']]
    n = NC[a['type']]
    dt = np.dtype(CT[a['componentType']])
    o = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    st = v.get('byteStride', n * dt.itemsize)
    if st == n * dt.itemsize:
        return np.frombuffer(b, dt, a['count'] * n, o).reshape(-1, n).copy()
    raw = np.frombuffer(b, 'u1', (a['count'] - 1) * st + n * dt.itemsize, o)
    return np.stack([raw[k * st:k * st + n * dt.itemsize] for k in range(a['count'])]).copy().view(dt).reshape(-1, n)


def write_glb(p, j, b, new_views, new_acc):
    """new_views: {old bufferView: bytes}; new_acc: {accessor: (array, componentType, type, target)}"""
    j = json.loads(json.dumps(j))
    out, views, remap = bytearray(), [], {}

    def add(data, src=None, target=None):
        while len(out) % 4:
            out.append(0)
        v = {'buffer': 0, 'byteOffset': len(out), 'byteLength': len(data)}
        if src:
            for k in ('byteStride', 'target'):
                if k in src:
                    v[k] = src[k]
        if target:
            v['target'] = target
        out.extend(data)
        views.append(v)
        return len(views) - 1
    for i, a in enumerate(j['accessors']):
        if i in new_acc:
            arr, ct, ty, target = new_acc[i]
            a.pop('byteOffset', None), a.pop('min', None), a.pop('max', None)
            a.update(bufferView=add(arr.astype(CT[ct]).tobytes(), target=target), componentType=ct, type=ty, count=len(arr))
            if ty == 'VEC3' and ct == 5126:
                a['min'], a['max'] = arr.min(0).astype(float).tolist(), arr.max(0).astype(float).tolist()
        elif 'bufferView' in a:
            o = a['bufferView']
            if o not in remap:
                remap[o] = add(view(j, b, o) if o not in new_views else new_views[o], j['bufferViews'][o])
            a['bufferView'] = remap[o]
    for im in j.get('images', []):
        o = im['bufferView']
        im['bufferView'] = add(new_views.get(o, view(j, b, o)))
        if o in new_views:
            im['mimeType'] = 'image/png'
    j['bufferViews'] = views
    while len(out) % 4:
        out.append(0)
    j['buffers'] = [{'byteLength': len(out)}]
    s = json.dumps(j, separators=(',', ':')).encode()
    s += b' ' * (-len(s) % 4)
    with open(p, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(s) + len(out)))
        f.write(struct.pack('<II', len(s), 0x4E4F534A) + s)
        f.write(struct.pack('<II', len(out), 0x004E4942) + out)


@njit(cache=True)
def raster(tri_uv, size, grow):
    """Which triangle each texel belongs to, and where in it (barycentric, clamped into the triangle at its rim)."""
    tid = np.full((size, size), -1, np.int32)
    bar = np.zeros((size, size, 3), np.float32)
    best = np.full((size, size), -1e9, np.float32)
    for t in range(len(tri_uv)):
        a, b, c = tri_uv[t, 0] * size, tri_uv[t, 1] * size, tri_uv[t, 2] * size
        d = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(d) < 1e-9:
            continue
        ha = abs(d) / max(1e-9, np.hypot(c[0] - b[0], c[1] - b[1]))
        hb = abs(d) / max(1e-9, np.hypot(c[0] - a[0], c[1] - a[1]))
        hc = abs(d) / max(1e-9, np.hypot(b[0] - a[0], b[1] - a[1]))
        x0 = max(0, int(min(a[0], b[0], c[0]) - grow - 1)); x1 = min(size - 1, int(max(a[0], b[0], c[0]) + grow + 1))
        y0 = max(0, int(min(a[1], b[1], c[1]) - grow - 1)); y1 = min(size - 1, int(max(a[1], b[1], c[1]) + grow + 1))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px, py = x + 0.5, y + 0.5
                u = ((b[0] - px) * (c[1] - py) - (b[1] - py) * (c[0] - px)) / d
                v = ((c[0] - px) * (a[1] - py) - (c[1] - py) * (a[0] - px)) / d
                w = 1.0 - u - v
                inside = min(u * ha, v * hb, w * hc)      # texels to the nearest edge, negative outside
                if inside < -grow or inside <= best[y, x]:
                    continue
                best[y, x] = min(inside, 0.0) if inside < 0 else 1.0
                u, v, w = max(u, 0.0), max(v, 0.0), max(w, 0.0)
                s = u + v + w
                tid[y, x] = t
                bar[y, x, 0] = u / s; bar[y, x, 1] = v / s; bar[y, x, 2] = w / s
    return tid, bar


def norm(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def tangents(pos, nrm, uv, tri):
    """Per vertex tangent and handedness as the importer makes them (v up: 1 - v)."""
    p, q = pos[tri], uv[tri].copy()
    q[..., 1] = 1.0 - q[..., 1]
    e1, e2 = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]
    d1, d2 = q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]
    det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]
    s = np.where(det < 0, -1.0, 1.0)
    t = norm((e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * s[:, None])
    T, S = np.zeros_like(pos), np.zeros(len(pos))
    for k in range(3):
        a, b = p[:, (k + 1) % 3] - p[:, k], p[:, (k + 2) % 3] - p[:, k]
        ang = np.arccos(np.clip((norm(a) * norm(b)).sum(1), -1, 1))
        np.add.at(T, tri[:, k], t * ang[:, None])
        np.add.at(S, tri[:, k], s * ang)
    T = T - nrm * (T * nrm).sum(1, keepdims=True)
    bad = np.linalg.norm(T, axis=1) < 1e-6
    if bad.any():
        T[bad] = np.cross(nrm[bad], [0.0, 0.0, 1.0]) + 1e-5
    return norm(T), np.where(S < 0, -1.0, 1.0)


def decode(j, b, tex):
    im = j['images'][j['textures'][tex]['source']]
    return im['bufferView'], cv2.imdecode(np.frombuffer(view(j, b, im['bufferView']), 'u1'), cv2.IMREAD_UNCHANGED)


def lay_out(pos, nrm, uv, tri, size, pad, cost):
    key = np.round((pos - pos.min(0)) / max(np.ptp(pos, 0).max(), 1e-9) * 1e5).astype(np.int64)
    _, first, weld = np.unique(key, axis=0, return_index=True, return_inverse=True)
    weld = weld.ravel()
    wn = np.zeros((len(first), 3))
    np.add.at(wn, weld, nrm)
    wt = weld[tri]
    at = xatlas.Atlas()
    at.add_mesh(pos[first].astype('f4'), wt.astype('u4'), norm(wn).astype('f4'))
    co, po = xatlas.ChartOptions(), xatlas.PackOptions()
    co.max_cost, co.max_iterations = cost, 4
    co.normal_deviation_weight, co.normal_seam_weight = 1.6, 1.5
    po.resolution, po.padding, po.bilinear, po.rotate_charts, po.bruteForce = size, pad, True, True, True
    at.generate(co, po)
    if at.atlas_count > 1:      # did not fit: let it choose the scale itself
        po.texels_per_unit = at.texels_per_unit * 0.93
        while True:
            at = xatlas.Atlas()
            at.add_mesh(pos[first].astype('f4'), wt.astype('u4'), norm(wn).astype('f4'))
            at.generate(co, po)
            if at.atlas_count <= 1:
                break
            po.texels_per_unit *= 0.95
    vm, ix, nuv = at[0]
    ix = ix.reshape(-1, 3)
    if len(ix) != len(tri) or not (vm[ix] == wt).all():
        raise RuntimeError('xatlas changed the triangles')
    # the uvs come back over the atlas's own width and height, which are seldom quite square: used as they are, the pieces
    # fill the whole picture, a few percent wider than high
    return nuv[ix], at.chart_count, at.utilization


def smooth(a, m, s):
    """Gaussian blur that only sees the texels of the mask."""
    k = np.maximum(gaussian_filter(m.astype('f4'), s), 1e-4)
    return gaussian_filter(np.where(m[..., None], a, 0), (s, s, 0)) / k[..., None] if a.ndim == 3 else gaussian_filter(np.where(m, a, 0), s) / k


def lum(c):
    return c @ np.array([0.3, 0.59, 0.11], 'f4')


def paint(bc, orm, wn, wp, tid, mask, S, k, kind, box, glow):
    """The light a painter puts into a colour map: cavities, worn edges, a lift on what faces the sky, more value between
    the materials. bc is linear-ish display colour 0..1. Returns colour, ORM, glow."""
    bc, orm = bc.copy(), orm.copy()
    # curvature: how the surface turns over a few texels (in the directions of the picture)
    curv = np.zeros((S, S), 'f4')
    for r, w in ((1, 0.5), (3, 0.9), (7, 0.9)):
        n2 = norm(smooth(wn, mask, r * 0.6))
        for ax in (0, 1):
            a, b = np.roll(n2, r, ax), np.roll(n2, -r, ax)
            pa, pb = np.roll(wp, r, ax), np.roll(wp, -r, ax)
            ok = np.roll(mask, r, ax) & np.roll(mask, -r, ax) & mask
            d = pb - pa
            dl = np.linalg.norm(d, axis=2)
            ok &= dl < np.percentile(dl[mask], 90) * 1.8
            c = ((b - a) * d).sum(2) / np.maximum(dl, 1e-9)
            curv += np.where(ok, c, 0) * w
    curv = np.where(mask, curv, 0)
    convex, concave = np.clip(curv - 0.12, 0, 1.0), np.clip(-curv - 0.08, 0, 1.0)
    ao = orm[..., 0]
    metal = orm[..., 2]
    h = np.clip((wp[..., 1] - box[0]) / max(box[1] - box[0], 1e-6), 0, 1)
    up = np.clip(wn[..., 1], -1, 1)
    L = lum(bc)
    # value: spread round the picture's own middle, dark maps lifted
    lo, hi = np.percentile(L[mask], [3, 97])
    mid = float(np.median(L[mask]))
    if kind != 'hollow':
        L2 = np.clip((L - lo) / max(hi - lo, 0.15), 0, 1.15)
        L2 = L2 ** (0.86 if mid < 0.2 else 1.0) * 0.74 + 0.035
        gain = np.clip(L2 / np.maximum(L, 0.02), 0.6, 2.4)
        bc = bc * (1 + (gain - 1) * 0.6 * k)[..., None]
    shade = 1 - k * (0.62 * concave + 0.42 * (1 - ao) ** 1.0)
    shade *= 1 + k * (0.12 * up + 0.16 * (h - 0.45))
    bc = bc * shade[..., None]
    # shaded places go cool and saturated, lit ones warm
    t = np.clip(k * (0.10 * up + 0.10 * (h - 0.4) - 0.22 * concave - 0.10 * (1 - ao)), -0.25, 0.25)[..., None]
    bc = bc * (1 + t * np.array([0.7, 0.1, -0.8], 'f4'))
    # worn edges: bright on metal, a pale rub on leather and cloth
    edge = np.clip(convex * 1.5, 0, 1) * k
    tgt = np.where(metal[..., None] > 0.45, np.clip(bc * 1.9 + 0.16, 0, 1), np.clip(bc * 1.45 + 0.05, 0, 1))
    bc = bc * (1 - 0.55 * edge[..., None]) + tgt * 0.55 * edge[..., None]
    orm[..., 1] = np.clip(orm[..., 1] - 0.22 * edge * (metal > 0.4) + 0.15 * concave * k, 0.12, 1)
    if kind == 'hollow':
        b2, orm, g2 = hollow(bc, orm, glow, convex, concave, ao, h, up, wp, mask, k, box)
        bc = bc * (1 - MIX) + b2 * MIX
        glow = g2 if glow is None or MIX >= 1 else np.maximum(glow * (1 - MIX), g2 * MIX)
    return np.clip(bc, 0, 1), np.clip(orm, 0, 1), glow


def value_noise(p, seed):
    """Smooth 3D noise at points p (one cell per unit), 0..1."""
    rs = np.random.RandomState(seed)
    tab = rs.rand(32, 32, 32).astype('f4')
    i = np.floor(p).astype(int)
    f = (p - i).astype('f4')
    f = f * f * (3 - 2 * f)
    out = 0
    for x in (0, 1):
        for y in (0, 1):
            for z in (0, 1):
                w = (f[..., 0] if x else 1 - f[..., 0]) * (f[..., 1] if y else 1 - f[..., 1]) * (f[..., 2] if z else 1 - f[..., 2])
                out = out + w * tab[(i[..., 0] + x) % 32, (i[..., 1] + y) % 32, (i[..., 2] + z) % 32]
    return out


def veins(p, seed, width):
    """Thin branching lines through space: where two smooth noises cross their middle. 1 on the line."""
    a = value_noise(p, seed) * 0.65 + value_noise(p * 2.1, seed + 1) * 0.35
    return np.clip(1 - np.abs(a - 0.5) / width, 0, 1)


def hollow(bc, orm, glow, convex, concave, ao, h, up, wp, mask, k, box):
    """The Hollow (round 49): big quiet dark shapes, ash above and near black below; bone only where the model has a large pale
    piece; the cold light sits where the model itself glows (eyes, chest, joints, crystals) and spills a little round it."""
    S = mask.shape[0]; q = S / 1024.0
    L = lum(bc)
    big = smooth(L, mask, 7.0 * q)                                    # the shapes, without the scratches
    lo, hi = np.percentile(big[mask], [5, 96])
    v = np.clip((big - lo) / max(hi - lo, 0.05), 0, 1)
    fine = np.clip((L - big) * 1.1, -0.10, 0.07)                      # a breath of the painting's own detail
    dark, body, bone = np.array([0.105, 0.115, 0.155]), np.array([0.36, 0.37, 0.44]), np.array([0.66, 0.62, 0.58])
    t = np.clip(v * 0.62 + 0.20 * np.clip(h, 0, 1) + 0.10 * up - 0.40 * concave - 0.35 * (1 - ao) + 0.10, 0, 1)
    c = dark + (body - dark) * t[..., None] ** 1.1
    pale = np.clip((v - 0.74) / 0.2, 0, 1) * np.clip(ao * 1.6 - 0.6, 0, 1)
    c = c + (bone - c) * (0.62 * pale)[..., None]
    c = c * (1 + 2.6 * fine[..., None]) + 0.05 * np.clip(convex, 0, 0.6)[..., None]
    cyan = np.clip((bc[..., 2] + bc[..., 1]) * 0.5 - bc[..., 0] - 0.06, 0, 1) * 6.0      # what Tripo painted as crystal
    cyan = np.clip(cyan, 0, 1) * np.clip(L * 2.6 - 0.2, 0, 1)
    own = np.clip(glow.max(2) * 1.3 - 0.12, 0, 1) if glow is not None else np.zeros_like(L)
    src = np.maximum(own, cyan * (0.35 if own[mask].mean() > 0.01 else 1.0))
    solid = np.clip(smooth(src, mask, 5.0 * q) * 2.2 - 0.25, 0, 1)    # thin threads go, pieces of light stay
    core = np.clip(src * solid * 1.5, 0, 1)
    if core[mask].mean() > 0.07:                                       # a model that glows all over: only its strongest places
        cut = np.percentile(core[mask], 90); core = np.clip((core - cut) / max(1 - cut, 0.1), 0, 1)
    halo = np.clip(smooth(core, mask, 20.0 * q) * 3.6, 0, 1)
    size = max(box[1] - box[0], 1e-6)
    crack = veins(wp / size * 4.2 + 3.0, 5, 0.035) * np.clip(halo * 1.8 - 0.25, 0, 1)      # a few cracks, only round the light
    ice = np.array([0.30, 0.86, 1.0])
    c = c * (1 - 0.35 * (halo * (1 - core))[..., None]) + ice * (0.10 * halo)[..., None]
    c = c * (1 - core[..., None]) + (np.array([0.13, 0.46, 0.58]) * (0.45 + 0.9 * L[..., None])) * core[..., None]
    g = np.clip(core * (0.45 + 0.8 * L) + 0.75 * crack ** 1.5, 0, 1)
    e = np.stack([g ** 2.4 * 0.62, g * 0.84, g ** 0.86], -1) + ice * (0.11 * halo ** 1.5)[..., None]
    orm[..., 1] = np.clip(0.62 + 0.3 * (1 - v) - 0.35 * core - 0.10 * pale, 0.2, 1)
    orm[..., 2] = orm[..., 2] * 0.35 * (1 - core)
    return c.astype('f4'), orm, e.astype('f4')


def run(path, out, size, k, kind, sheet, pad, cost):
    j, b = read_glb(path)
    prims = [p for m in j['meshes'] for p in m['primitives'] if 'TEXCOORD_0' in p['attributes'] and
             'baseColorTexture' in j['materials'][p.get('material', 0)].get('pbrMetallicRoughness', {})]
    mats = [p.get('material', 0) for p in prims]
    if not prims or len(set(mats)) != len(mats):
        print('SKIP (two meshes share one material):', path)
        return False
    views, new = {}, {}
    for i, pr in enumerate(prims):
        one(path, j, b, pr, size, k, kind, sheet if i == 0 else None, pad, cost, views, new)
    write_glb(out + '.tmp', j, b, views, new)
    os.replace(out + '.tmp', out)
    print('  %s  %.1f -> %.1f MB' % (os.path.basename(path), len(b) / 1e6, os.path.getsize(out) / 1e6), flush=True)
    return True


def one(path, j, b, pr, size, k, kind, sheet, pad, cost, views, new):
    at = {n: acc(j, b, i) for n, i in pr['attributes'].items()}
    tri = acc(j, b, pr['indices']).reshape(-1, 3).astype(np.int64)
    pos, nrm, uv = at['POSITION'].astype('f8'), norm(at['NORMAL'].astype('f8')), at['TEXCOORD_0'].astype('f8')
    mat = j['materials'][pr.get('material', 0)]
    pbr = mat['pbrMetallicRoughness']
    maps = {}
    for name, ref in (('BC', pbr.get('baseColorTexture')), ('ORM', pbr.get('metallicRoughnessTexture')), ('N', mat.get('normalTexture')),
                      ('E', mat.get('emissiveTexture'))):
        if ref:
            maps[name] = decode(j, b, ref['index'])
    src = max(max(m[1].shape[:2]) for m in maps.values())
    size = min(size or src, src * 2)
    cuv, charts, use = lay_out(pos, nrm, uv, tri, size, pad, cost)
    had = connected_components(coo_matrix((np.ones(len(tri) * 2), (np.r_[tri[:, 0], tri[:, 1]], np.r_[tri[:, 1], tri[:, 2]])), (len(pos), len(pos))), False)[0]
    if had <= charts and uv.min() >= 0 and uv.max() <= 1:      # a hand-made unwrap is better: keep it, only paint
        cuv, charts = uv[tri], had

    S = size * 2       # drawn at twice the size, then averaged
    tid, bar = raster(cuv.astype('f8'), S, 1.5)
    mask = tid >= 0
    tt = np.where(mask, tid, 0)
    corner = tri[tt]                                    # old vertices of each texel's triangle
    w = bar[..., None].astype('f8')
    ouv = (uv[corner] * w).sum(2)
    oT, oS = tangents(pos, nrm, uv, tri)
    wn = norm((nrm[corner] * w).sum(2))
    # new vertices: one per (old place, normal, skin) and new uv
    flat = cuv.reshape(-1, 2)
    old = tri.reshape(-1)
    keep = [np.round(pos[old], 6), np.round(nrm[old], 3), np.round(flat, 6)]
    for n in ('JOINTS_0', 'WEIGHTS_0', 'COLOR_0', 'COLOR_1'):
        if n in at:
            keep.append(np.round(at[n][old].astype('f8'), 4))
    _, f2, inv = np.unique(np.concatenate(keep, 1), axis=0, return_index=True, return_inverse=True)
    ntri = inv.reshape(-1, 3)
    npos, nnrm, nuv = pos[old][f2], nrm[old][f2], flat[f2]
    nT, nS = tangents(npos, nnrm, nuv, ntri)

    done = {}
    for name, (bv, im) in maps.items():
        im = im.astype('f4') / 255.0
        if im.ndim == 2:
            im = np.repeat(im[..., None], 3, 2)
        im = im[..., 2::-1]                       # BGR(A) -> RGB
        hh, ww = im.shape[:2]
        mx, my = (ouv[..., 0] % 1.0 * ww - 0.5).astype('f4'), (ouv[..., 1] % 1.0 * hh - 0.5).astype('f4')
        done[name] = np.clip(cv2.remap(im, mx, my, cv2.INTER_CUBIC, borderMode=cv2.BORDER_WRAP), 0, 1)
    if 'N' in done:
        tn = done['N'] * 2 - 1
        n0 = wn
        t0 = norm((oT[corner] * w).sum(2)); s0 = np.sign((oS[corner] * bar).sum(2) + 1e-9)
        b0 = np.cross(n0, t0) * s0[..., None]
        on = norm(t0 * tn[..., 0:1] + b0 * tn[..., 1:2] + n0 * np.maximum(tn[..., 2:3], 0.05))
        nc = ntri[tt]
        t1 = norm((nT[nc] * w).sum(2)); s1 = np.sign((nS[nc] * bar).sum(2) + 1e-9)
        b1 = np.cross(n0, t1) * s1[..., None]
        done['N'] = np.stack([(on * t1).sum(2), (on * b1).sum(2), (on * n0).sum(2)], -1).astype('f4')
    else:
        on = wn
    # down to the real size, only from texels that belong to the model
    def half(a):
        m = mask.astype('f4')
        s = lambda x: x.reshape(size, 2, size, 2, -1).sum((1, 3))
        c = s(m[..., None])
        return s(np.where(mask[..., None], a, 0)) / np.maximum(c, 1), c[..., 0] > 0
    m1 = half(mask[..., None].astype('f4'))[1]
    for n in done:
        done[n] = half(done[n])[0]
    onh = norm(half(on)[0])
    wph = half((pos[corner] * w).sum(2))[0]
    glow = done.get('E')
    if k > 0:
        orm = done.get('ORM', np.dstack([np.ones((size, size)), np.full((size, size), 0.8), np.zeros((size, size))]).astype('f4'))
        bc, orm, g = paint(done['BC'], orm, onh.astype('f4'), wph, tid, m1, size, k, kind, (pos[:, 1].min(), pos[:, 1].max()), glow)
        done['BC'] = bc
        if 'ORM' in done:
            done['ORM'] = orm
        if g is not None and 'E' in done:
            done['E'] = g
    if k > 0 and kind != 'hollow':   # a little crispness back after two resamplings
        d = done['BC']
        done['BC'] = np.clip(d + 0.45 * k * (d - smooth(d, m1, 1.0)), 0, 1)
    if 'N' in done:
        done['N'] = norm(done['N']) * 0.5 + 0.5
    # fill the gaps between the pieces from the nearest one, so no mipmap ever sees the background
    ii = distance_transform_edt(~m1, return_distances=False, return_indices=True)
    for n, a in done.items():
        a = a[ii[0], ii[1]]
        im = np.round(np.clip(a, 0, 1) * 255).astype('u1')
        views[maps[n][0]] = cv2.imencode('.png', im[..., ::-1], [cv2.IMWRITE_PNG_COMPRESSION, 7])[1].tobytes()
        done[n] = im
    for n, i in pr['attributes'].items():
        a = nuv if n == 'TEXCOORD_0' else (npos if n == 'POSITION' else (nnrm if n == 'NORMAL' else at[n][old][f2]))
        ac = j['accessors'][i]
        new[i] = (a, ac['componentType'], ac['type'], 34962)
    ct = 5123 if len(npos) < 65535 else 5125
    new[pr['indices']] = (ntri.reshape(-1, 1), ct, 'SCALAR', 34963)
    print('%-30s %-22s %4d charts  use %.2f  verts %5d -> %5d  maps %d -> %d' % (os.path.basename(path), mat.get('name', '')[:22], charts,
          m1.mean(), len(pos), len(npos), src, size), flush=True)
    if sheet:
        cv2.imwrite(sheet, np.concatenate([cv2.resize(done[n], (900, 900), interpolation=cv2.INTER_AREA) for n in ('BC', 'N', 'ORM', 'E') if n in done], 1)[..., ::-1])


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--size', type=int, default=0)
    ap.add_argument('--paint', type=float, default=0.0)
    ap.add_argument('--hollow', action='store_true')
    ap.add_argument('--mix', type=float, default=1.0, help='with --hollow: 1 all of it, 0.6 keeps some of its own colours')
    ap.add_argument('--out'); ap.add_argument('--sheet')
    ap.add_argument('--pad', type=int, default=4)
    ap.add_argument('--cost', type=float, default=6.0)
    ap.add_argument('glb', nargs='+')
    a = ap.parse_args()
    MIX = a.mix
    for g in a.glb:
        run(g, a.out or g, a.size, a.paint, 'hollow' if a.hollow else '', a.sheet, a.pad, a.cost)
