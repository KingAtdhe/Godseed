#!/usr/bin/env python3
"""Gives broad bodies their stance back (24 Dec 2026). The troops' clips are made for a man; on a treant or a stone giant the same
arms and legs sink into the trunk and nobody can read what he sees. Every clip of the GLB gets the same turn: upper arms and
thighs swung out (about the body's front axis) by a share of what the model's own rest pose has over its idle, feet turned back
flat, the hips lowered so that they still stand on the ground. Mesh, textures, timing and the other bones stay as they are.
  python3 tools/blender/widen_stance.py [--arms .75] [--legs .7] [--out x.glb] model.glb ...      --list only measures"""
import argparse, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../textures'))
from reatlas import read_glb, write_glb, acc

qn = lambda q: q / np.maximum(np.linalg.norm(q, axis=-1, keepdims=True), 1e-12)


def qmul(a, b):
    ax, ay, az, aw = np.moveaxis(a, -1, 0); bx, by, bz, bw = np.moveaxis(b, -1, 0)
    return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], -1)


inv = lambda q: q * np.array([-1, -1, -1, 1.0])


def turn(q, v):
    u = q[..., :3]; w = q[..., 3:]; t = 2 * np.cross(u, v); return v + w * t + np.cross(u, t)


class Rig:
    def __init__(s, path):
        s.j, s.b = read_glb(path); n = s.j['nodes']; s.n = n
        s.par = [-1] * len(n)
        for i, x in enumerate(n):
            for c in x.get('children', []): s.par[c] = i
        s.id = {x.get('name', '').split(':')[-1]: i for i, x in enumerate(n)}
        s.rest = [(np.array(x.get('translation', (0, 0, 0)), float), np.array(x.get('rotation', (0, 0, 0, 1)), float), np.array(x.get('scale', (1, 1, 1)), float)) for x in n]

    def clip(s, a):
        d = {}
        for c in a['channels']:
            sm = a['samplers'][c['sampler']]; d[(c['target']['node'], c['target']['path'])] = (acc(s.j, s.b, sm['input'])[:, 0].astype(float), acc(s.j, s.b, sm['output']).astype(float), sm['output'])
        return d

    def local(s, d, i, t):
        o = []
        for p, r in zip(('translation', 'rotation', 'scale'), s.rest[i]):
            k = d.get((i, p)) if d else None
            if k is None: o.append(np.broadcast_to(r, (len(t), len(r)))); continue
            T, V, _ = k; q = np.clip(np.searchsorted(T, t, 'right') - 1, 0, max(len(T) - 2, 0)); e = np.minimum(q + 1, len(T) - 1); f = np.clip((t - T[q]) / np.maximum(T[e] - T[q], 1e-9), 0, 1)[:, None]
            A, B = V[q], V[e]
            if p == 'rotation': B = np.where((A * B).sum(1, keepdims=True) < 0, -B, B)
            v = A + (B - A) * f; o.append(qn(v) if p == 'rotation' else v)
        return o

    def world(s, d, i, t):
        """Position, rotation, scale (uniform) of node i in the model's space at times t."""
        T, R, S = s.local(d, i, t); p = s.par[i]
        if p < 0: return T, R, S
        P, Q, K = s.world(d, p, t); return P + turn(Q, T * K), qmul(Q, R), K * S


def angle(rig, d, a, b, side, t):
    """How far the bone a -> b points out from straight down, degrees, in the front plane."""
    v = rig.world(d, rig.id[b], t)[0] - rig.world(d, rig.id[a], t)[0]
    return np.degrees(np.arctan2(v[:, 0] * side, -v[:, 1]))


LIMBS = [('LeftArm', 'LeftForeArm', 1), ('RightArm', 'RightForeArm', -1), ('LeftUpLeg', 'LeftLeg', 1), ('RightUpLeg', 'RightLeg', -1)]


def measure(rig):
    cl = {a['name']: a for a in rig.j['animations']}; d = rig.clip(cl['idle']); t = np.linspace(0, max(v[0][-1] for v in d.values()), 16); z = np.zeros(1); out = {}
    for a, b, s in LIMBS: out[a] = (float(angle(rig, None, a, b, s, z)[0]), float(angle(rig, d, a, b, s, t).mean()))
    return out


def run(path, out, arms, legs, cap, keep=()):
    rig = Rig(path); m = measure(rig); add = {}
    for a, b, s in LIMBS:
        k = arms if 'Arm' in a else legs; add[a] = float(np.clip((m[a][0] - m[a][1]) * k, 0, cap if 'Arm' in a else 24)) * s
    new = {}
    for an in rig.j['animations']:
        d = rig.clip(an); feet = [rig.id['LeftFoot'], rig.id['RightFoot']]; T = max(v[0][-1] for v in d.values()); tt = np.linspace(0, T, 24); low0 = np.minimum(*[rig.world(d, f, tt)[0][:, 1] for f in feet])
        for a, b, s in LIMBS:
            i = rig.id[a]; k = d.get((i, 'rotation'))
            if k is None or abs(add[a]) < .5 or ('Arm' in a and an['name'] in keep): continue
            h = np.radians(add[a]) / 2; o = np.array([0, 0, np.sin(h), np.cos(h)]); Q = rig.world(d, rig.par[i], k[0])[1]
            foot = rig.id[a.replace('UpLeg', 'Foot')] if 'Leg' in a else None; fk = d.get((foot, 'rotation')) if foot is not None else None
            FG = rig.world(d, foot, fk[0])[1] if fk is not None else None
            v = qmul(qmul(inv(Q), np.broadcast_to(o, Q.shape)), qmul(Q, k[1])); v = qn(v); d[(i, 'rotation')] = (k[0], v, k[2]); new[k[2]] = v
            if fk is not None:      # the sole as it was
                P = rig.world(d, rig.par[foot], fk[0])[1]; w = qn(qmul(inv(P), FG)); d[(foot, 'rotation')] = (fk[0], w, fk[2]); new[fk[2]] = w
        hip = d.get((rig.id['Hips'], 'translation'))
        if hip is not None:
            low1 = np.minimum(*[rig.world(d, f, tt)[0][:, 1] for f in feet]); par = rig.par[rig.id['Hips']]
            dy = np.interp(hip[0], tt, low0 - low1)
            P, Q, K = rig.world(d, par, hip[0]) if par >= 0 else (0, np.tile([0, 0, 0, 1.0], (len(hip[0]), 1)), np.ones((len(hip[0]), 3)))
            v = hip[1] + turn(inv(Q), np.stack([0 * dy, dy, 0 * dy], -1)) / K; new[hip[2]] = v
    accs = {}
    for i, v in new.items():
        ac = rig.j['accessors'][i]
        if ac['componentType'] == 5126: accs[i] = (v, 5126, ac['type'], None)
        else: accs[i] = (np.round(v * {5122: 32767, 5120: 127}[ac['componentType']]), ac['componentType'], ac['type'], None)
    write_glb(out, rig.j, rig.b, {}, accs)
    print(os.path.basename(path), 'turned', {k: round(v, 1) for k, v in add.items()})


if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('--arms', type=float, default=.75); ap.add_argument('--legs', type=float, default=.7); ap.add_argument('--cap', type=float, default=40)
    ap.add_argument('--keep', default='', help='clips whose arms stay as they are (a drawn bow, a blow)'); ap.add_argument('--out'); ap.add_argument('--list', action='store_true'); ap.add_argument('glb', nargs='+'); a = ap.parse_args()
    for g in a.glb:
        if not a.list: run(g, a.out or g, a.arms, a.legs, a.cap, a.keep.split(',')); continue
        try: m = measure(Rig(g)); print('%-34s' % os.path.basename(g), '  '.join('%s %4.0f>%4.0f' % (k, *v) for k, v in m.items()))
        except Exception as e: print(os.path.basename(g), 'no', type(e).__name__, e)
