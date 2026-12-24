#!/usr/bin/env python3
"""Hand repairs of generated models, on the GLB itself (24 Dec 2026): same rig, clips, textures and size; each works on the file as
it lies in art/ and is meant to run once (a second run would do it again).
  python3 tools/blender/repair_models.py longbow spear boss sunknight titan tempest treants     (or all)
  longbow    limbs as wide as paddles -> a bow stave            spear    a four-winged black star -> a leaf blade
  boss       the Militia shield's square stub -> a round boss    sunknight  the cape hangs clear of what it used to swallow
  titan      its smoke was four white corkscrews of stone: cut off (the game blows real smoke there)
  treants    Elderwood and Rootbreaker: burning eyes, bark, moss and crown told apart
  tempest    hair and foam like dripping wax -> strands: smoothed, tapered, painted from storm blue to white"""
import os, sys
import numpy as np, cv2
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here + '/../textures')
from reatlas import read_glb, write_glb, acc, decode, raster, norm, smooth, lum
A = here + '/../../art/'
st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def weld(P):
    k = np.round((P - P.min(0)) / max(np.ptp(P, 0).max(), 1e-9) * 2e4).astype(np.int64); return np.unique(k, axis=0, return_inverse=True)[1].ravel()


def normals(P, T, old, touched):
    """New normals where the shape changed: smooth over welded places, split where the old ones were split."""
    w = weld(P); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); N = np.zeros_like(P); key = np.concatenate([w[:, None], np.round(old * 2).astype(int)], 1); g = np.unique(key, axis=0, return_inverse=True)[1].ravel(); acc_n = np.zeros((g.max() + 1, 3))
    for c in range(3): np.add.at(acc_n, g[T[:, c]], f)
    N = norm(acc_n[g]); return np.where(touched[:, None], N, old)


class Glb:
    def __init__(s, path): s.p = A + path; s.j, s.b = read_glb(s.p); s.v, s.a = {}, {}
    def prim(s, name=None):
        for m in s.j['meshes']:
            if name is None or m['name'] == name: return m['primitives'][0]
    def get(s, p): return acc(s.j, s.b, p['attributes']['POSITION']).astype(float), acc(s.j, s.b, p['attributes']['NORMAL']).astype(float), acc(s.j, s.b, p['indices']).reshape(-1, 3).astype(int)
    def put(s, p, P, N, T=None):
        s.a[p['attributes']['POSITION']] = (P, 5126, 'VEC3', 34962); s.a[p['attributes']['NORMAL']] = (N, 5126, 'VEC3', 34962)
        if T is not None: s.a[p['indices']] = (T.reshape(-1, 1), s.j['accessors'][p['indices']]['componentType'], 'SCALAR', 34963)
    def image(s, p, what='baseColorTexture'):
        m = s.j['materials'][p['material']]; r = m['pbrMetallicRoughness'].get(what) or m.get(what); return decode(s.j, s.b, r['index'])
    def set_image(s, view, im): s.v[view] = cv2.imencode('.png', im, [cv2.IMWRITE_PNG_COMPRESSION, 7])[1].tobytes()
    def save(s): write_glb(s.p + '.tmp', s.j, s.b, s.v, s.a); os.replace(s.p + '.tmp', s.p); print('repaired', os.path.basename(s.p))


def longbow():
    g = Glb('troops/troop_longbows_longbow/SM_LongbowsLongbow.glb'); p = g.prim(); P, N, T = g.get(p); y = np.abs(P[:, 1] - 1.1); k = 1 - .70 * st(.14, .34, y); Q = P.copy(); Q[:, 0] *= k * (1 - .25 * st(.7, 1.1, y)); string = (P[:, 2] < -.055) & (y < .72); Q[string, 0] *= .14 / k[string]
    g.put(p, Q, normals(Q, T, N, (y > .14) | string)); g.save()


def spear():
    g = Glb('troops/troop_spearmen_spear/SM_SpearmenSpear.glb'); p = g.prim(); P, N, T = g.get(p); h = st(.70, .78, P[:, 2]); Q = P.copy(); cy = .136
    Q[:, 0] *= 1 - .50 * h; Q[:, 1] = cy + (P[:, 1] - cy) * (1 - .62 * h); g.put(p, Q, normals(Q, T, N, h > 0)); v, im = g.image(p); g.save()


def boss():
    for path, name in (('militia/Militia_anim.glb', 'SM_Militia_Shield'), ('militia/SM_Militia_Shield.glb', None)):
        g = Glb(path); p = g.prim(name); P, N, T = g.get(p); c = (P.min(0) + P.max(0)) / 2
        w, V = np.linalg.eigh(np.cov((P - c).T)); ax = V[:, 0]                      # the shield's own axis
        r3 = P - c; d = r3 @ ax; rad = np.linalg.norm(r3 - d[:, None] * ax, axis=1); mid = np.median(d[rad < .20]); s = 1 if d.max() - mid > mid - d.min() else -1
        dd = (d - mid) * s; face = np.percentile(dd[(rad > .16) & (rad < .26)], 85); top = (dd > face + .002) & (rad < .19); Q = P.copy()
        Q[top] -= (ax * s) * (dd[top] - face + .004)[:, None]                       # the stub sinks into the boards
        at = {k: acc(g.j, g.b, i) for k, i in p['attributes'].items()}; uv = at['TEXCOORD_0']; v, im = g.image(p); h, w = im.shape[:2]
        rim = np.where(rad > .325)[0]; col = im[(np.clip(uv[rim, 1] % 1 * h, 0, h - 1)).astype(int), (np.clip(uv[rim, 0] % 1 * w, 0, w - 1)).astype(int)][:, :3].astype(float).sum(1); brass = uv[rim[np.argsort(col)[int(len(col) * .62)]]]
        e1 = V[:, 1]; e2 = np.cross(ax * s, e1); n = 18; rings = [(.150, .000, .5), (.150, .014, .9), (.118, .018, .35), (.112, .014, .15), (.104, .040, .75), (.080, .072, 1), (.045, .094, 1), (.006, .102, 1)]
        VP, VN = [], []
        for r, y, _ in rings:
            for q in range(n): t = q * 2 * np.pi / n; o = e1 * np.cos(t) + e2 * np.sin(t); VP.append(c + o * r + ax * s * (mid * s + face + y - .003)); VN.append(o)
        VP = np.array(VP); F = [(a0, b0, c0) for i in range(len(rings) - 1) for q in range(n) for a0, b0, c0 in ((i * n + q, i * n + (q + 1) % n, (i + 1) * n + (q + 1) % n), (i * n + q, (i + 1) * n + (q + 1) % n, (i + 1) * n + q))]; F = np.array(F)
        f = np.cross(VP[F[:, 1]] - VP[F[:, 0]], VP[F[:, 2]] - VP[F[:, 0]]); VN = np.zeros_like(VP)
        for k in range(3): np.add.at(VN, F[:, k], f)
        VN = norm(VN); src = int(np.where(top)[0][0]) if top.any() else 0; m = len(P); NP, NN = np.concatenate([Q, VP]), np.concatenate([normals(Q, T, N, top), VN])
        g.put(p, NP, NN, np.concatenate([T, F + m]))
        for k, i in p['attributes'].items():
            if k in ('POSITION', 'NORMAL'): continue
            add = np.repeat(at[k][src:src + 1], len(VP), 0)
            if k == 'TEXCOORD_0': add = brass + np.stack([VP @ e1, VP @ e2], 1) * .02 - np.array([[c @ e1, c @ e2]]) * .02
            ac = g.j['accessors'][i]; g.a[i] = (np.concatenate([at[k], add]).astype(at[k].dtype), ac['componentType'], ac['type'], 34962)
        print(name, 'stub', int(top.sum()), 'points'); g.save()


def sunknight():
    g = Glb('gods/god_aurum_sunknight/SK_AurumSunknight.glb'); p = g.prim(); P, N, T = g.get(p); Q = P.copy()
    out = st(.6, 1.7, P[:, 1]) * st(3.7, 2.9, P[:, 1]) * st(2.0, 1.0, np.abs(P[:, 0])) * (P[:, 2] < 0); fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); fn = norm(fn); m = P[T].mean(1)
    lining = (fn[:, 2] > .12) & (m[:, 2] < -.30) & (m[:, 1] > .5) & (m[:, 1] < 3.55) & (np.abs(m[:, 0]) < 1.75); print('lining', int(lining.sum()))      # two skins a finger apart cross as soon as one moves: the outer one stays, seen from both sides
    T = T[~lining]; g.j['materials'][p['material']]['doubleSided'] = True; Q[:, 2] *= 1 + .42 * out; g.put(p, Q, normals(Q, T, N, out > .02), T); g.save()


def titan():
    g = Glb('troops/troop_titanengine/SM_Titanengine.glb'); p = g.prim(); P, N, T = g.get(p); UV = acc(g.j, g.b, p['attributes']['TEXCOORD_0']); v, im = g.image(p); h, w = im.shape[:2]
    c = im[(np.clip(UV[:, 1] % 1 * h, 0, h - 1)).astype(int), (np.clip(UV[:, 0] % 1 * w, 0, w - 1)).astype(int)][:, :3].astype(float) / 255
    white = (c.min(1) > .42) & (c.max(1) - c.min(1) < .14); W = weld(P); n = W.max() + 1
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    e = np.concatenate([W[T[:, [0, 1]]], W[T[:, [1, 2]]]]); lab = connected_components(coo_matrix((np.ones(len(e)), e.T), (n, n)), False)[1][W]
    top = P[:, 1] > 2.75; tw = white & top; tri = tw[T].mean(1) > .5
    for i in range(3):      # what hangs on it and is pale enough goes too
        near = np.zeros(n, bool); near[W[T[tri]].ravel()] = True; tri |= (near[W[T]].sum(1) >= 2) & (P[T][:, :, 1].min(1) > 2.72) & (c[T].mean((1, 2)) > .30)
    q = P[T[tri]].reshape(-1, 3); print('smoke cut', int(tri.sum()), 'triangles, from', q.min(0).round(2), 'to', q.max(0).round(2)); K = T[~tri]
    lab = connected_components(coo_matrix((np.ones(len(K) * 2), (np.r_[W[K[:, 0]], W[K[:, 1]]], np.r_[W[K[:, 1]], W[K[:, 2]]])), (n, n)), False)[1][W[K[:, 0]]]; size = np.bincount(lab); K = K[~((size[lab] < 40) & (P[K][:, :, 1].min(1) > 2.6))]
    g.put(p, P, N, K); g.save()


def tempest():
    g = Glb('gods/god_tide_tempest/SM_TideTempest.glb'); p = g.prim(); P, N, T = g.get(p); UV = acc(g.j, g.b, p['attributes']['TEXCOORD_0']).astype(float); v, im = g.image(p); h, w = im.shape[:2]
    c = im[(np.clip(UV[:, 1] % 1 * h, 0, h - 1)).astype(int), (np.clip(UV[:, 0] % 1 * w, 0, w - 1)).astype(int)][:, 2::-1].astype(float) / 255
    pale = (c.min(1) > .40) & (c.max(1) - c.min(1) < .22); W = weld(P); n = W.max() + 1; U = np.zeros((n, 3)); cnt = np.zeros(n); np.add.at(U, W, P); np.add.at(cnt, W, 1); U /= cnt[:, None]
    ph = np.zeros(n); np.add.at(ph, W, pale); ph /= cnt; e = np.concatenate([W[T[:, [0, 1]]], W[T[:, [1, 2]]], W[T[:, [2, 0]]]]); e = np.concatenate([e, e[:, ::-1]]); deg = np.bincount(e[:, 0], minlength=n)
    body = np.hypot(U[:, 0], U[:, 2] - .1)
    m = ph.copy()
    for _ in range(3): s = np.zeros(n); np.add.at(s, e[:, 0], m[e[:, 1]]); m = .5 * m + .5 * s / np.maximum(deg, 1)
    hair = st(.45, .8, m) * st(2.9, 3.4, U[:, 1] + .9 * st(.6, 1.1, body)); X = U.copy()
    for k in range(22):      # Taubin: beads melt into strands, the length stays
        for f in (.62, -.60):
            s = np.zeros_like(X); np.add.at(s, e[:, 0], X[e[:, 1]]); X += (f * hair)[:, None] * (s / np.maximum(deg, 1)[:, None] - X)
    Q = X[W]; hv = hair[W]; N2 = normals(Q, T, N, hv > .05); g.put(p, Q, N2)
    # paint: roots storm blue, tips white, dark between the strands
    S = im.shape[0]; tid, bar = raster(UV[T], S, 1.5); mask = tid >= 0; tt = T[np.where(mask, tid, 0)]; at = lambda a: (a[tt] * bar[..., None]).sum(2)
    hp = at(hv[:, None])[..., 0]; wp = at(Q); wn = norm(at(N2)); bc = im[..., 2::-1].astype(np.float32) / 255; L = lum(bc); pal = st(.30, .55, L) * (bc.max(2) - bc.min(2) < .25); foam = pal * (1 - hp) * st(2.2, 1.8, wp[..., 1])
    far = np.clip((np.hypot(wp[..., 0], wp[..., 2]) - .35) / 1.6, 0, 1); streak = .5 + .5 * np.sin(np.arctan2(wn[..., 0], wn[..., 2]) * 7 + wp[..., 1] * 5 + L * 9)
    t = np.clip(.20 + .72 * far + .34 * (L - .6) + .22 * (streak - .5) + .22 * np.clip(wn[..., 1], -1, 1), 0, 1)[..., None]
    root, midc, tip = np.array([.10, .24, .36]), np.array([.30, .58, .68]), np.array([.80, .92, .95]); col = np.where(t < .5, root + (midc - root) * t * 2, midc + (tip - midc) * (t - .5) * 2)
    out = bc * (1 - (hp * mask)[..., None]) + col * (hp * mask)[..., None]; fc = np.array([.42, .68, .76]) * (.55 + .7 * L[..., None]); out = out * (1 - .75 * foam[..., None]) + fc * .75 * foam[..., None]
    im = im.copy(); im[..., :3] = np.round(np.clip(out, 0, 1) * 255).astype('u1')[..., ::-1]; g.set_image(v, im); print('hair points', int((hv > .5).sum())); g.save()


def treants():
    """Faces: eyes that burn amber in dark sockets; bark darker and warmer than the moss, crowns lighter: three clear materials."""
    for path, eyes, r in (('gods/god_verdant_elderwood/SK_VerdantElderwood.glb', ((-.130, 4.08), (.114, 4.085)), .062), ('troops/elite_rootbreaker/SK_EliteRootbreaker.glb', ((-.117, 2.867), (.078, 2.867)), .050)):
        g = Glb(path); p = g.prim(); P, N, T = g.get(p); UV = acc(g.j, g.b, p['attributes']['TEXCOORD_0']).astype(float); v, im = g.image(p); S = im.shape[0]
        tid, bar = raster(UV[T], S, 1.5); mask = tid >= 0; tt = T[np.where(mask, tid, 0)]; wp = (P[tt] * bar[..., None]).sum(2); wn = norm((N[tt] * bar[..., None]).sum(2)); bc = im[..., 2::-1].astype(np.float32) / 255
        green = st(.02, .12, bc[..., 1] - bc[..., 0] * .92)[..., None]; h = np.clip((wp[..., 1] - P[:, 1].min()) / np.ptp(P[:, 1]), 0, 1)[..., None]; grey = st(.10, .04, bc.max(2) - bc.min(2))[..., None] * (1 - green)
        bark = bc * np.array([.84, .75, .66]) * (.72 + .42 * h); moss = np.clip(bc * (np.array([.70, .92, .62]) * (1 - st(.72, .85, h)) + np.array([1.02, 1.16, .62]) * st(.72, .85, h)), 0, 1)
        out = moss * green + (bark * (1 - grey) + bc * grey) * (1 - green); glow = np.zeros((S, S))
        for ex, ey in eyes:
            d = np.hypot((wp[..., 0] - ex) * .8, wp[..., 1] - ey); front = (wn[..., 2] > .15) & (wp[..., 2] > 0) & mask
            out *= 1 - (.72 * st(r * 2.6, r * 1.0, d) * front)[..., None]; e = st(r * .95, r * .45, d) * front; glow = np.maximum(glow, e)
        out = out * (1 - glow[..., None]) + np.array([1.0, .72, .22]) * glow[..., None]; im = im.copy(); im[..., :3] = np.round(np.clip(out, 0, 1) * 255).astype('u1')[..., ::-1]; g.set_image(v, im)
        E = (glow[..., None] * np.array([1.0, .62, .14]) * 255).astype('u1')[..., ::-1]; E = cv2.dilate(cv2.resize(E, (S // 2, S // 2), interpolation=cv2.INTER_AREA), np.ones((2, 2), 'u1')); data = cv2.imencode('.png', E)[1].tobytes()
        b = bytearray(g.b); b += b'\0' * (-len(b) % 4); j = g.j; j['bufferViews'].append({'buffer': 0, 'byteOffset': len(b), 'byteLength': len(data)}); b += data; g.b = bytes(b)
        name = j['materials'][p['material']]['name'].replace('MAT_', 'T_') + '_E'; j['images'].append({'bufferView': len(j['bufferViews']) - 1, 'mimeType': 'image/png', 'name': name}); j['textures'].append({'source': len(j['images']) - 1, 'sampler': 0} if j.get('samplers') else {'source': len(j['images']) - 1})
        mt = j['materials'][p['material']]; mt['emissiveTexture'] = {'index': len(j['textures']) - 1}; mt['emissiveFactor'] = [1, 1, 1]; mt.setdefault('extensions', {})['KHR_materials_emissive_strength'] = {'emissiveStrength': 2.2}
        if 'KHR_materials_emissive_strength' not in j.setdefault('extensionsUsed', []): j['extensionsUsed'].append('KHR_materials_emissive_strength')
        print(name, 'eye texels', int((glow > .5).sum())); g.save()


if __name__ == '__main__':
    ALL = dict(treants=treants, longbow=longbow, spear=spear, boss=boss, sunknight=sunknight, titan=titan, tempest=tempest); w = sys.argv[1:] or sys.exit(__doc__)
    for k in (ALL if w == ['all'] else w): ALL[k]()
