"""Gaits for the mounts and the Huntmother (23 Dec 2026, animator): adds a "stand", a "trot" and a "gallop" (the
Huntmother: "stride" for the trot) to their GLBs as further animations. Mesh, textures, weights and the old "walk" stay byte for byte as they
are. Needs numpy only (no Blender):

  python3 tools/blender/build_gaits.py [lancers knights dreadriders stormriders paragons huntmother]     OUT=<folder> writes there instead

The Tripo rigs are untidy (legs hanging on the head, one leg skinned to two chains, a front hoof on a hind chain), so
nothing is taken from their hierarchy: each joint is told which part of the animal it carries (LEGS, by the vertices it
holds), the parts are moved in the animal's own space, and the joints' local keys follow from that.
  - a hoof on the ground goes back on a straight line at exactly the clip's pace, flat; leaves and lands at that speed
  - upper leg follows the hoof, the two bones below it are a 2-bone IK (knees forward, hocks back), all in the side plane
  - stand: four hooves where the model has them, the body breathing, neck and tail alive; trot: diagonal pairs; gallop: hind, hind, fore, fore, then a moment in the air with the legs gathered
Run it again after a mount is rebuilt (build_paragons_horse.py writes a GLB with its trot only).
"""
import json, math, os, struct, sys
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
T, G = f'{ROOT}/art/troops', f'{ROOT}/art/gods'
FPS = 30

# leg: [upper], [fore / shin], [cannon], [hoof] = the joints that carry each part, the pivot is the first one's.
# An empty first list: the rig has no joint for the upper leg. No hoof list: the lower leg is one piece.
L, R = 'tripo::%d_Left_Limb_%d', 'tripo::%d_Right_Limb_%d'
def l(a, *n): return [L % (a, i) for i in n]
def r(a, *n): return [R % (a, i) for i in n]
def b(*n): return ['bone_%d' % i for i in n]
def s(k, *n): return ['tripo::%s_%d' % (k, i) for i in n]

GAITS = {'trot': {'phase': {'LF': .5, 'RH': .5, 'RF': 0., 'LH': 0.}, 'pitch': 0.8, 'pitch_at': 0., 'neck': (0, 2.5, 2), 'tail': (8, 5)},
         'gallop': {'phase': {'LH': 0., 'RH': .11, 'LF': .36, 'RF': .48}, 'pitch': 4.5, 'pitch_at': .06, 'neck': (9, 6, 1), 'tail': (26, 9)},
         'stand': {'phase': {'LH': 0., 'LF': 0., 'RH': 0., 'RF': 0.}, 'pitch': 0.25, 'pitch_at': .2, 'neck': (0, 2.2, 1), 'tail': (0, 4)},
         'stride': {'phase': {'LH': 0., 'LF': .22, 'RH': .5, 'RF': .72}, 'pitch': 1.0, 'pitch_at': .1, 'neck': (3, 3, 2), 'tail': (4, 5)}}

STAND = dict(T=3.0, pace=0., duty=1.01, lift=(.1, .1), crouch=.016, bob=.008)
HORSE_CLIPS = {   # s a cycle, m/s, share of the cycle a hoof is down, lift fore / hind, crouch, bob (m)
    'stand': STAND,
    'trot': dict(T=.60, pace=2.05, duty=.40, lift=(.20, .15), crouch=.068, bob=.02),
    'gallop': dict(T=.5333, pace=4.45, duty=.27, lift=(.30, .24), crouch=.075, bob=.035)}

MOUNTS = {
    'lancers': dict(glb=f'{T}/troop_lancers_horse/SK_LancersHorse.glb', legs={
        'LF': [b(21), l(0, 0), l(0, 1), l(0, 2, 3)], 'RF': [r(0, 0), r(0, 1), r(0, 2), r(0, 3, 4)],
        'LH': [b(37) + l(1, 0), b(38) + l(1, 1), b(39) + l(1, 2), b(40, 41) + l(1, 3)], 'RH': [r(1, 0), r(1, 1), r(1, 2), r(1, 3, 4)]},
        shared=(L % (1, 4), 'LF', 'LH', 'RF'),      # a joint of a hind leg that holds half of the front hoof
        neck=s('Spine', 5) + s('Head', 0), tail=s('Tail', 0, 1, 2, 3), clips=HORSE_CLIPS),
    'knights': dict(glb=f'{T}/troop_knights_horse/SK_KnightsHorse.glb', legs={
        'LF': [l(0, 0), l(0, 1), l(0, 2), l(0, 3, 4)], 'RF': [s('Spine', 6), r(0, 0), r(0, 1), r(0, 2, 3)],
        'LH': [b(54), l(1, 0), l(1, 1), l(1, 2, 3, 4)], 'RH': [b(60), r(1, 0), r(1, 1), r(1, 2, 3, 4)]},
        neck=b(19) + s('Head', 0), tail=b(67) + s('Tail', 0, 1, 3), clips=HORSE_CLIPS),
    'dreadriders': dict(glb=f'{T}/troop_dreadriders_horse/SK_DreadridersHorse.glb', legs={
        'LF': [b(8, 13), l(0, 0) + b(12), l(0, 1), l(0, 2)], 'RF': [s('Spine', 3), r(0, 0) + b(18), r(0, 1), r(0, 2)],
        'LH': [l(1, 0), l(1, 1) + b(30), l(1, 2), l(1, 3)], 'RH': [r(1, 0), r(1, 1) + b(35), r(1, 2), r(1, 3)]},
        neck=s('Head', 1, 2), tail=b(20) + s('Tail', 0, 1) + b(25), clips=HORSE_CLIPS),
    'stormriders': dict(glb=f'{T}/elite_stormriders_mount/SK_EliteStormridersMount.glb', legs={
        'LF': [[], b(8), b(9), b(10)], 'RF': [[], r(0, 0), r(0, 1), r(0, 2)],
        'LH': [l(0, 0), l(0, 1), l(0, 2), l(0, 3)], 'RH': [r(1, 0), r(1, 1), r(1, 2), r(1, 3)]},
        shared=(L % (1, 2), 'RF', 'RH'),      # a joint of the tail that holds a part of both right hooves
        neck=s('Head', 1, 2), tail=b(25) + s('Tail', 0, 1) + l(1, 0),
        clips=dict(HORSE_CLIPS, trot=dict(T=.5667, pace=2.7, duty=.34, lift=(.22, .17), crouch=.07, bob=.028))),   # swift: 2.77 m/s in a battle,
    'paragons': dict(glb=f'{T}/troop_paragons_horse/SK_ParagonsHorse.glb', legs={
        k: [[f'{q}_upper'], [f'{q}_fore'], [f'{q}_cannon'], [f'{q}_hoof']] for k, q in (('LF', 'LF'), ('RF', 'RF'), ('LH', 'LB'), ('RH', 'RB'))},
        neck=['Neck', 'Head'], tail=['Tail_0', 'Tail_1', 'Tail_2'], clips={'stand': STAND, 'gallop': HORSE_CLIPS['gallop']}),
    # her front is -Z; her model is 5.9 m tall and stands at 0.55 in the game; m and m/s here are the model's
    'huntmother': dict(glb=f'{G}/god_verdant_huntmother/SK_VerdantHuntmother.glb', front=-1, legs={
        'LF': [b(7), l(0, 0) + b(11), l(0, 1), l(0, 2)], 'RF': [b(12), r(0, 0) + b(16), r(0, 1), r(0, 2)],
        'LH': [[], b(21, 22, 23, 25), b(24), []], 'RH': [[], b(18, 20) + r(1, 0), b(19), []]},
        neck=s('Head', 0, 1), tail=b(26, 27, 28), clips={
            'stand': dict(STAND, T=3.6, crouch=.04, bob=.02),
            'stride': dict(T=1.10, pace=1.82, duty=.62, lift=(.34, .30), crouch=.06, bob=.03),
            'gallop': dict(T=.60, pace=8.1, duty=.26, lift=(.70, .55), crouch=.14, bob=.09)}),
}


# ------------------------------------------------------------------------------------------------- GLB and small maths

def read(p):
    d = open(p, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]
    return json.loads(d[20:20 + n]), bytearray(d[28 + n:28 + n + struct.unpack('<I', d[20 + n:24 + n])[0]])


def qm(q):
    x, y, z, w = np.asarray(q, float) / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def mq(m):
    w = math.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2; x = math.sqrt(max(0, 1 + m[0, 0] - m[1, 1] - m[2, 2])) / 2
    y = math.sqrt(max(0, 1 - m[0, 0] + m[1, 1] - m[2, 2])) / 2; z = math.sqrt(max(0, 1 - m[0, 0] - m[1, 1] + m[2, 2])) / 2
    q = np.array([math.copysign(x, m[2, 1] - m[1, 2]), math.copysign(y, m[0, 2] - m[2, 0]), math.copysign(z, m[1, 0] - m[0, 1]), w])
    return q / np.linalg.norm(q)


def trs(n):
    m = np.eye(4); m[:3, :3] = qm(n.get('rotation', [0, 0, 0, 1])) * np.array(n.get('scale', [1, 1, 1]), float)
    m[:3, 3] = n.get('translation', [0, 0, 0]); return m


def turn(deg, at, to=None):
    """turn about the side axis (+ = what points forward goes down) round `at`, which lands on `to`"""
    a = math.radians(deg); c, sn = math.cos(a), math.sin(a)
    m = np.eye(4); m[1:3, 1:3] = [[c, -sn], [sn, c]]
    m[:3, 3] = (at if to is None else to) - m[:3, :3] @ at
    return m


def side(deg, at):
    a = math.radians(deg); c, sn = math.cos(a), math.sin(a)
    m = np.eye(4); m[0, 0], m[0, 2], m[2, 0], m[2, 2] = c, sn, -sn, c
    m[:3, 3] = at - m[:3, :3] @ at; return m


def ang(d): return math.degrees(math.atan2(-d[1], d[2]))      # of a direction in the side plane, as `turn` counts
def ap(m, p): return m[:3, :3] @ p + m[:3, 3]


class Rig:
    def __init__(self, path, front):
        self.path = path; self.j, self.b = read(path); N = self.j['nodes']
        self.name = {n.get('name'): i for i, n in enumerate(N)}
        self.par = {c: i for i, n in enumerate(N) for c in n.get('children', [])}
        self.order, st = [], list(self.j['scenes'][0]['nodes'])
        while st: i = st.pop(); self.order.append(i); st += N[i].get('children', [])
        self.turned = np.diag([front, 1., front, 1.])          # work with the front at +Z
        self.rest = {}
        for i in self.order: self.rest[i] = (self.rest[self.par[i]] if i in self.par else self.turned) @ trs(N[i])
        self.joints = [i for i in self.order if i in self.j['skins'][0]['joints']]
        # vertices (rest = bind pose here) and weights, to find soles and to check the result
        P = [(x, p) for x in N if 'mesh' in x for p in self.j['meshes'][x['mesh']]['primitives']][0][1]['attributes']
        ib = self.acc(self.j['skins'][0]['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)
        J = self.acc(P['JOINTS_0']).astype(int); self.w = self.acc(P['WEIGHTS_0']); self.w /= self.w.sum(1, keepdims=True)
        self.J, self.sj, self.ib = J, self.j['skins'][0]['joints'], ib
        self.h = np.c_[self.acc(P['POSITION']), np.ones(len(J))]
        self.v = self.skin(self.rest)

    def acc(self, i):
        a = self.j['accessors'][i]; bv = self.j['bufferViews'][a['bufferView']]
        t = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32}[a['componentType']]
        c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]; sz = np.dtype(t).itemsize * c
        o = bv.get('byteOffset', 0) + a.get('byteOffset', 0); st = bv.get('byteStride', sz)
        raw = np.frombuffer(bytes(self.b[o:o + st * (a['count'] - 1) + sz]), np.uint8)
        out = np.stack([raw[k:k + sz] for k in range(0, st * a['count'], st)]).copy().view(t).astype(float)
        return out / np.iinfo(t).max if a.get('normalized') else out

    def skin(self, W):
        M = np.stack([W[j] @ self.ib[k] for k, j in enumerate(self.sj)])
        return np.einsum('nk,nkab,nb->na', self.w, M[self.J][:, :, :3], self.h)


# ----------------------------------------------------------------------------------------------------------- one gait

def swing(u, z1, z0, v):
    """from z1 (leaving at speed -v per unit of u) forward to z0, met at that speed again"""
    a, c = 2*u**3 - 3*u**2 + 1, -2*u**3 + 3*u**2
    return a * z1 + (u**3 - 2*u**2 + u) * -v + c * z0 + (u**3 - u**2) * -v


def share(rig, spec, legs, D):
    one, *ks = spec['shared']; js = [rig.name[one]]
    for k in ks: js += [rig.name[n] for n in legs[k]['H']]
    D[js[0]] = legs[ks[0]]['now']; cols = [rig.sj.index(q) for q in js]; rows, want = [], []
    if 'soles' not in legs[ks[0]]:
        W = np.stack([(rig.w * (rig.J == q)).sum(1) for q in cols], 1)
        for k in ks:
            f = legs[k]['foot']; m = (np.abs(rig.v - f)[:, [0, 2]] < [.16, .22]).all(1) & (rig.v[:, 1] < f[1] + .06) & (W.sum(1) > .5)
            legs[k]['soles'] = m, W[m]
    for k in ks:
        m, w_ = legs[k]['soles']; x = rig.v[m]; h = legs[k]['up']; q = .4 + .6 / (1 + h / .05)
        got = sum(w_[:, [c]] * (x @ D[j][:3, :3].T + D[j][:3, 3]) for c, j in enumerate(js)); to = x @ legs[k]['now'][:3, :3].T + legs[k]['now'][:3, 3]
        rows.append(w_ * q); want.append((to * w_.sum(1, keepdims=True) - got) * q)
    A = np.concatenate(rows + [np.eye(len(js)) * .35]); y = np.concatenate(want + [np.zeros((len(js), 3))])
    for t, j in zip(np.linalg.lstsq(A, y, rcond=None)[0], js):
        off = np.eye(4); off[:3, 3] = t; D[j] = off @ D[j]


def build(rig, spec, name, c):
    g = GAITS[name]; F = int(round(c['T'] * FPS)); T_ = F / FPS; pos = lambda n: rig.rest[rig.name[n]][:3, 3].copy()
    travel = c['pace'] * T_ * c['duty']; big = pos(spec['neck'][0])[1] / 1.2
    centre = np.array([0, 0.5 * sum(pos((x[0] or x[1])[0])[1] for x in spec['legs'].values()) / 2, 0.])
    legs = {}
    for k, (U, A, C, H) in spec['legs'].items():
        knee = pos(C[0]); top = pos(A[0])
        if H: foot = pos(H[0])
        else:                      # the middle of the sole
            near = rig.v[(np.abs(rig.v[:, 0] - knee[0]) < .35 * big) & (np.abs(rig.v[:, 2] - knee[2]) < .5 * big)]
            foot = near[near[:, 1] < near[:, 1].min() + .05 * big].mean(0)
        hip = pos(U[0]) if U else top
        legs[k] = dict(U=U, A=A, C=C, H=H, hip=hip, top=top, knee=knee, foot=foot,
                       l1=np.linalg.norm((knee - top)[1:]), l2=np.linalg.norm((foot - knee)[1:]), at=(hip[2] + (.02 if k[1] == 'F' else -.03) * big))
    frames, miss, soles = [], 0., []
    for i in range(F + 1):
        p = (i % F) / F; w = 2 * math.pi
        beats = 2 if name not in ('gallop', 'stand') else 1
        up = -c['crouch'] + c['bob'] * (math.cos(w * (p - g.get('high', .86))) if beats == 1 else -math.cos(2 * w * (p - c['duty'] / 2)))
        nose = -g['pitch'] * math.cos(w * (p - g['pitch_at'])) if beats == 1 else -g['pitch'] * math.cos(2 * w * (p - g['pitch_at']))
        body = turn(nose, centre, centre + [0, up, 0])
        D = {}
        for k, q in legs.items():
            u = (p - g['phase'][k]) % 1.0; fore = k[1] == 'F'; dy = pitch = 0.
            if u < c['duty']: z = travel * (.5 - u / c['duty'])
            else:
                t = (u - c['duty']) / (1 - c['duty'])
                z = swing(t, -travel / 2, travel / 2, c['pace'] * T_ * (1 - c['duty']) * .75)
                dy = c['lift'][0 if fore else 1] * math.sin(math.pi * t ** (.9 if fore else .95)) ** .85     # comes down briskly: the step is heard as it lands
                pitch = (75 if fore else 60) * math.sin(math.pi * min(1., t * 1.18)) ** 1.1 * (1 if name == 'gallop' else .75)
            foot = np.array([q['foot'][0], q['foot'][1] + dy, q['at'] + z if name != 'stand' else q['foot'][2]])
            hip = ap(body, q['hip'])
            up_turn = -math.degrees(math.atan2(foot[2] - hip[2], q['hip'][1] - q['foot'][1])) + math.degrees(math.atan2(-(q['foot'] - q['hip'])[2], 1e9))
            Mu = body if not q['U'] or name == 'stand' else turn(.55 * up_turn + (-10 if fore else -6) * dy / max(c['lift'][0], .01), q['hip'], hip)
            top = ap(Mu, q['top']); d = foot - top; d[0] = 0; dist = np.linalg.norm(d); reach = (q['l1'] + q['l2']) * .9995
            if dist > reach:
                if u < c['duty']: miss = max(miss, dist - reach)
                d *= reach / dist; dist = reach
            e = d / dist; a = (q['l1'] ** 2 - q['l2'] ** 2 + dist ** 2) / (2 * dist); hh = math.sqrt(max(q['l1'] ** 2 - a * a, 0))
            fwd = np.array([0, -e[2], e[1]]) * (-1 if e[1] < 0 else 1)      # square to the leg, forward
            knee = top + e * a + fwd * hh * (1 if (fore or not q['H']) else -1); foot2 = top + d
            knee[0], foot2[0] = q['knee'][0], q['foot'][0]
            Ma = turn(ang(knee - top) - ang(q['knee'] - q['top']), q['top'], np.array([q['top'][0], *top[1:]]))
            Mc = turn(ang(foot2 - knee) - ang(q['foot'] - q['knee']), q['knee'], knee)
            for part, M in ((q['U'], Mu), (q['A'], Ma), (q['C'], Mc), (q['H'], turn(pitch, q['foot'], foot2))):
                for n in part: D[rig.name[n]] = M
            q['now'] = M; q['up'] = dy
        # one joint holds parts of several hooves: it and the hooves' own joints are shifted so that together they bring each
        # vertex as near as they can to where its hoof should be (least squares; the hoof on the ground counts most)
        if 'shared' in spec: share(rig, spec, legs, D)
        # neck, head and tail: turns on top of what they hang on
        extra = {}
        n0, n1, nb = g['neck']
        for m, n in enumerate(spec['neck']):
            extra[rig.name[n]] = turn((n0 if m == 0 else -.55 * n0) + n1 * (1 if m == 0 else -.6) * math.sin(w * nb * (p - g['pitch_at']) - .6 * m), pos(n))
        for m, n in enumerate(spec['tail']):
            lag = w * (1 if beats == 1 else 2) * p - .8 * m
            extra[rig.name[n]] = turn((g['tail'][0] if m == 0 else -.18 * g['tail'][0]) + .7 * g['tail'][1] * math.sin(lag), pos(n)) @ side(g['tail'][1] * math.sin(w * p - .7 * m), pos(n))
        W = {}
        root = rig.joints[0]
        for j in rig.order:
            if j not in rig.joints: W[j] = rig.rest[j]; continue
            up_ = rig.par[j]
            if j not in D:
                D[j] = body if j == root or up_ not in D else D[up_]
                if j in extra: D[j] = D[j] @ extra[j]
            W[j] = D[j] @ rig.rest[j]
        frames.append(W); v = rig.skin(W); soles.append(float(v[:, 1].min()))
    print('  %-7s %2d frames, %.2f m/s, %.2f m under a hoof, a stride %.2f m; IK misses by %.1f cm; lowest point %.1f to %.1f cm' % (
        name, F, travel / (T_ * c['duty']), travel, c['pace'] * T_, miss * 100, min(soles) * 100, max(soles) * 100))
    return frames, F


def add(rig, name, frames, F):
    j, bb = rig.j, rig.b
    j['animations'] = [a for a in j['animations'] if a['name'] != name]

    def put(arr, typ, lim=False):
        while len(bb) % 4: bb.append(0)
        raw = np.asarray(arr, np.float32); j['bufferViews'].append({'buffer': 0, 'byteOffset': len(bb), 'byteLength': raw.nbytes}); bb.extend(raw.tobytes())
        a = {'bufferView': len(j['bufferViews']) - 1, 'componentType': 5126, 'count': len(raw), 'type': typ}
        if lim: a['min'], a['max'] = [float(raw.min())], [float(raw.max())]
        j['accessors'].append(a); return len(j['accessors']) - 1

    time = put(np.arange(F + 1) / FPS, 'SCALAR', True); an = {'name': name, 'samplers': [], 'channels': []}
    for n in rig.joints:
        P, Q = [], []
        for W in frames:
            m = np.linalg.inv(W[rig.par[n]]) @ W[n]; sc = np.cbrt(np.linalg.det(m[:3, :3])); q = mq(m[:3, :3] / sc)
            if Q and q @ Q[-1] < 0: q = -q
            P.append(m[:3, 3]); Q.append(q)
        for arr, typ, path in ((P, 'VEC3', 'translation'), (Q, 'VEC4', 'rotation')):
            an['samplers'].append({'input': time, 'output': put(arr, typ), 'interpolation': 'LINEAR'})
            an['channels'].append({'sampler': len(an['samplers']) - 1, 'target': {'node': n, 'path': path}})
    j['animations'].append(an)


def write(rig, out):
    j, bb = rig.j, rig.b
    while len(bb) % 4: bb.append(0)
    j['buffers'][0]['byteLength'] = len(bb); js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
    open(out, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(bb)) + struct.pack('<II', len(js), 0x4E4F534A) + js
                          + struct.pack('<II', len(bb), 0x004E4942) + bytes(bb))


if __name__ == '__main__':
    for who in sys.argv[1:] or MOUNTS:
        spec = MOUNTS[who]; print(who); src = spec['glb']
        rig = Rig(os.path.join(os.environ['SRC'], os.path.relpath(src, f'{ROOT}/art')) if os.environ.get('SRC') else src, spec.get('front', 1))
        for name, c in spec['clips'].items(): add(rig, name, *build(rig, spec, name, c))
        out = os.path.join(os.environ['OUT'], os.path.basename(src)) if os.environ.get('OUT') else src
        write(rig, out); print('  wrote', out, os.path.getsize(out))
