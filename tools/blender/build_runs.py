"""AN_Militia_Run and AN_Slinger_Run (23 Dec 2026): the run of the rigged troops (the Tripo preset "run" on the Spearmen's
Mixamo skeleton) retargeted to the two hand-made skeletons, and added to their GLBs as one more animation. Meshes,
textures, weights and the other four clips stay byte for byte as they are.

  python3 -c "import bpy,sys; sys.argv=['x','militia']; __file__='tools/blender/build_runs.py'; exec(open(__file__).read())"
  (and 'slinger'; bpy 5.3 or newer, run from the project's folder; OUT=<glb> writes elsewhere. Run it again after
  build_militia.py / build_slinger.py: they write a GLB without a run.)

How: the two gait cycles of the preset are averaged into one (0.63 s, so it closes on itself); pelvis, spine and head take
the preset's turns; the balls of the feet follow its path scaled to the length of these legs, held on the ground at one
constant speed while they carry (2-bone IK, knees over the toes); the arms carry the weapon: the Militia his spear leaning
ahead and the shield before him, the Slinger pumps his free arm and the sling trails from his fist.
"""
import json, math, os, struct, sys, tempfile
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
sys.path.insert(0, os.path.join(ROOT, 'tools', 'blender'))
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
import troop_anim as TA

WHO = sys.argv[1]
CFG = {
    'militia': dict(glb='Militia_anim.glb', blend='militia_anim.blend', walk='AN_Militia_Walk', clip='AN_Militia_Run', up=-0.015),
    'slinger': dict(glb='Slinger_anim.glb', blend='slinger_anim.blend', walk='AN_Slinger_Walk', clip='AN_Slinger_Run'),
}[WHO]
SRC = f'{ROOT}/art/troops/troop_spearmen/SK_Spearmen.glb'
FPS, CYCLES = 30, 2
N = 19                                  # frames of the clip (0.633 s; the preset's cycle is 0.625 s)

# ------------------------------------------------------------------------------------------------ the preset's run
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = FPS
bpy.ops.import_scene.gltf(filepath=SRC)
srig = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
for t in srig.animation_data.nla_tracks: t.mute = True
sact = bpy.data.actions['run']
srig.animation_data.action = sact
if hasattr(srig.animation_data, 'action_slot'): srig.animation_data.action_slot = sact.slots[0]
LEN = float(sact.frame_range[1])
MAP = {'pelvis': 'Hips', 'spine_01': 'Spine', 'spine_02': 'Spine1', 'spine_03': 'Spine2', 'neck': 'Neck', 'head': 'Head',
       'L_clavicle': 'LeftShoulder', 'L_upperarm': 'LeftArm', 'L_forearm': 'LeftForeArm', 'L_hand': 'LeftHand',
       'R_clavicle': 'RightShoulder', 'R_upperarm': 'RightArm', 'R_forearm': 'RightForeArm', 'R_hand': 'RightHand',
       'L_foot': 'LeftFoot', 'R_foot': 'RightFoot', 'L_toe': 'LeftToeBase', 'R_toe': 'RightToeBase',
       'L_thigh': 'LeftUpLeg', 'R_thigh': 'RightUpLeg', 'L_calf': 'LeftLeg', 'R_calf': 'RightLeg'}
W = srig.matrix_world
WR = W.to_3x3().normalized()
rest = {k: (W @ srig.data.bones['mixamorig:' + s].head_local, WR @ srig.data.bones['mixamorig:' + s].matrix_local.to_3x3()) for k, s in MAP.items()}


def sample(f):
    sc.frame_set(int(f), subframe=f - int(f))
    out = {}
    for k, s in MAP.items():
        M = W @ srig.pose.bones['mixamorig:' + s].matrix
        out[k] = (M.translation.copy(), (M.to_3x3().normalized() @ rest[k][1].inverted()).to_quaternion())   # place, turn away from rest
    return out


a0, a1 = sample(0.0), sample(LEN - 0.001)
vel = (a1['pelvis'][0] - a0['pelvis'][0]) / LEN          # m a frame, forward is -Y
vel.z = 0.0
src = []
for i in range(N):
    acc = None
    for c in range(CYCLES):
        f = LEN * (c + i / N) / CYCLES
        s = sample(min(f, LEN - 0.001))
        s = {k: (p - vel * f, q) for k, (p, q) in s.items()}
        if acc is None:
            acc = s
        else:
            for k in s:
                q0, q1 = acc[k][1], s[k][1]
                if q0.dot(q1) < 0: q1 = -q1
                acc[k] = (acc[k][0].lerp(s[k][0], 1.0 / (c + 1)), q0.slerp(q1, 1.0 / (c + 1)))
    src.append(acc)
SRC_SPEED = vel.length * FPS
hip0 = sum((s['pelvis'][0] for s in src), Vector()) / N
src_leg = (rest['L_thigh'][0] - rest['L_calf'][0]).length + (rest['L_calf'][0] - rest['L_foot'][0]).length
src_ball = {s: rest[s + '_toe'][0].copy() for s in 'LR'}
src_hip_rest = rest['pelvis'][0].copy()

# ------------------------------------------------------------------------------------------------ the target
A = f'{ROOT}/art/{WHO}'
bpy.ops.wm.open_mainfile(filepath=f"{A}/blend/{CFG['blend']}")
sc = bpy.context.scene; sc.render.fps = FPS
rig = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
if rig.animation_data:
    for t in rig.animation_data.nla_tracks: t.mute = True
B = rig.data.bones
P = rig.pose.bones
for pb in P: pb.rotation_mode = 'QUATERNION'
leg = lambda s: (B[s + '_thigh'].head_local - B[s + '_calf'].head_local).length + (B[s + '_calf'].head_local - B[s + '_foot'].head_local).length
K = leg('L') / src_leg                                    # size of these legs against the preset's
upd = bpy.context.view_layer.update

# how the walk holds the weapon: the arms' mean pose over its cycle
wact = bpy.data.actions[CFG['walk']]
rig.animation_data.action = wact
if hasattr(rig.animation_data, 'action_slot') and rig.animation_data.action_slot is None: rig.animation_data.action_slot = wact.slots[0]
hold = {}
w1 = int(wact.frame_range[1])
for f in range(w1):
    sc.frame_set(f)
    for pb in P:
        q = pb.rotation_quaternion.copy()
        if pb.name in hold and hold[pb.name].dot(q) < 0: q.negate()
        hold[pb.name] = hold[pb.name] + q if pb.name in hold else q
hold = {k: q.normalized() for k, q in hold.items()}
rig.animation_data.action = None


def set_world(name, R, t=None):
    """turn bone `name` (armature space, 3x3); its place follows its parent unless given"""
    pb = P[name]
    M = R.to_4x4(); M.translation = t if t is not None else pb.matrix.translation
    pb.matrix = TA.clean(M); upd()


def turn(name, deg):
    """an extra turn about the armature's axes in the parent's frame, over whatever the bone has"""
    P[name].rotation_quaternion = TA.q_local(rig, name, deg) @ P[name].rotation_quaternion


# the ball of each foot: the preset's path about its hips, scaled; its lowest height is this foot's own rest height
path = {}
for s in 'LR':
    rel = [K * (f[s + '_toe'][0] - hip0) for f in src]
    zmin = min(v.z for v in rel)
    rb = B[s + '_toe'].head_local
    side = 1 if s == 'L' else -1
    xs = sum(v.x for v in rel) / N
    path[s] = [Vector((rb.x * 0.55 + (v.x - xs), v.y, v.z - zmin + rb.z)) for v in rel]
# while it carries (its ball within 1.5 cm of the ground) it goes back at one speed
step = SRC_SPEED * K / FPS
FRAME = (LEN / CYCLES) / N                                # preset frames a clip frame
step *= FRAME
down = {}
for s in 'LR':
    z0 = min(v.z for v in path[s])
    d = [v.z - z0 < 0.018 for v in path[s]]
    down[s] = d
    i0 = next(i for i in range(N) if d[i] and not d[i - 1])
    n = 0
    while d[(i0 + n) % N]: n += 1
    idx = [(i0 + j) % N for j in range(n)]
    ym = sum(path[s][i].y for i in idx) / n
    corr = {i: ym + step * (j - (n - 1) / 2) - path[s][i].y for j, i in enumerate(idx)}
    c0, c1 = corr[idx[0]], corr[idx[-1]]
    free = N - n
    for j in range(free):                                 # the correction fades over from lift to touch in the swing
        u = (j + 1) / (free + 1); u = u * u * (3 - 2 * u)
        corr[(i0 + n + j) % N] = c1 + (c0 - c1) * u
    for i in range(N):
        path[s][i].y += corr[i]
        if d[i]: path[s][i].z = B[s + '_toe'].head_local.z
print('RUN', WHO, 'leg ratio %.3f' % K, 'pace %.2f m/s' % (step * FPS), 'down', {s: [i for i in range(N) if down[s][i]] for s in 'LR'})

act = bpy.data.actions.new(CFG['clip'])
rig.animation_data.action = act
for k in list(TA._LASTQ): del TA._LASTQ[k]
pel_rest = B['pelvis'].head_local
worst = 0.0
hands = {s: [K * (f[s + '_hand'][0] - f['spine_03'][0]).y for f in src] for s in 'LR'}
swing = {s: [(v - sum(h) / N) / max(1e-6, max(abs(x - sum(h) / N) for x in h)) for v in h] for s, h in hands.items()}   # -1 forward .. 1 back
calm = {}
for b in ('L_clavicle', 'L_upperarm', 'L_forearm'):
    m = Quaternion((0, 0, 0, 0))
    for f in src: m = m + (f[b][1] if f[b][1].dot(src[0][b][1]) >= 0 else -f[b][1])
    calm[b] = m.normalized()
for i in range(N + 1):
    f = src[i % N]
    for pb in P:
        pb.rotation_quaternion = hold.get(pb.name, Quaternion()); pb.location = Vector(); pb.scale = Vector((1, 1, 1))
    upd()
    dp = K * (f['pelvis'][0] - src_hip_rest); mid = K * (hip0 - src_hip_rest)
    at = Vector((pel_rest.x + dp.x - mid.x, pel_rest.y + dp.y - mid.y, pel_rest.z + dp.z + CFG.get('up', 0.0)))
    for b in ('pelvis', 'spine_01', 'spine_02', 'spine_03', 'neck', 'head'):
        q = f[b][1]
        set_world(b, q.to_matrix() @ B[b].matrix_local.to_3x3(), at if b == 'pelvis' else None)
    # ---- legs
    for s in 'LR':
        yaw = {'L': f['L_foot'][1], 'R': f['R_foot'][1]}[s]
        Rf = yaw.to_matrix() @ B[s + '_foot'].matrix_local.to_3x3()
        if down[s][i % N] or path[s][i % N].z < B[s + '_toe'].head_local.z + 0.02:      # flat across: only the pitch of the preset
            fwd = Rf @ Vector((0, 1, 0))
            r0 = B[s + '_foot'].tail_local - B[s + '_foot'].head_local
            h0 = math.degrees(math.atan2(r0.z, math.hypot(r0.x, r0.y))); h1 = math.degrees(math.atan2(fwd.z, math.hypot(fwd.x, fwd.y)))
            flat = Vector((r0.x, r0.y, 0)).normalized(); lat = flat.cross(Vector((0, 0, 1)))
            Rf = Matrix.Rotation(math.radians(min(0.0, h1 - h0) if down[s][i % N] else h1 - h0), 3, lat) @ B[s + '_foot'].matrix_local.to_3x3()
        # the toes stay on the ground as the heel comes up, and never dip into it in the swing
        Rt = (B[s + '_toe'].matrix_local if down[s][i % N] else f[s + '_toe'][1].to_matrix().to_4x4() @ B[s + '_toe'].matrix_local).to_3x3()
        tip0 = B[s + '_toe'].tail_local
        dip = max(0.0, tip0.z - (path[s][i % N] + Rt @ Vector((0, B[s + '_toe'].length, 0))).z)
        ball_local = B[s + '_foot'].matrix_local.inverted() @ B[s + '_toe'].head_local
        a0 = B[s + '_foot'].head_local                    # nor the heel
        heel = B[s + '_foot'].matrix_local.inverted() @ Vector((a0.x, a0.y + 0.06, 0.0))
        dip = max(dip, -(path[s][i % N] + Rf @ (heel - ball_local)).z)
        ankle = path[s][i % N] + Vector((0, 0, dip)) - Rf @ ball_local
        hip = P[s + '_thigh'].matrix.translation.copy()
        reach = (ankle - hip).length
        most = leg(s) * 0.995
        if reach > most: worst = max(worst, reach - most)
        kn = f[s + '_calf'][0] - (f[s + '_thigh'][0] + f[s + '_foot'][0]) * 0.5
        pole = (hip + ankle) * 0.5 + Vector((0.0, -0.6, 0.0)) + Vector((kn.x * 0.3, kn.y * 0.5, 0))
        TA.ik_chain(rig, s + '_thigh', s + '_calf', tuple(ankle), tuple(pole)); upd()
        set_world(s + '_foot', Rf)
        set_world(s + '_toe', Rt)
    # ---- arms: swing -1 is the hand furthest forward
    p = 2 * math.pi * i / N
    if WHO == 'militia':
        sr, sl = swing['R'][i % N], swing['L'][i % N]
        turn('R_upperarm', (13 * sr - 4, 0, 0)); turn('R_forearm', (-6 * sr, 0, 0))
        turn('L_upperarm', (7 * sl, 0, 0)); upd()
        TA.aim_world(rig, 'weapon', Vector((0.03, -0.52 - 0.07 * sr, 1.0)), Vector((0, -1, -0.4)))
    else:
        sr, sl = swing['R'][i % N], swing['L'][i % N]
        for b in ('L_clavicle', 'L_upperarm', 'L_forearm', 'L_hand'):       # the free arm runs as the preset's does
            d0 = (B[b].tail_local - B[b].head_local).normalized()
            nxt = {'L_clavicle': 'L_upperarm', 'L_upperarm': 'L_forearm', 'L_forearm': 'L_hand'}.get(b)
            if nxt is None:
                P[b].rotation_quaternion = Quaternion(); continue
            d1 = (rest[nxt][0] - rest[b][0]).normalized()
            q = f[b][1].slerp(calm[b], 0.35)                                   # its elbow stays below the shoulder
            set_world(b, q.to_matrix() @ d0.rotation_difference(d1).to_matrix() @ B[b].matrix_local.to_3x3())
        turn('R_upperarm', (17 * sr + 2, 0, 0)); turn('R_forearm', (-22 - 8 * sr, 0, 0)); upd()
        TA.aim_world(rig, 'weapon', Vector((-0.10, 0.62 - 0.22 * sr, -1.0)), Vector((0, -1, 0)))   # the cords trail
    TA.key_all(rig, i)
for fc in TA._fcurves(act):
    for kp in fc.keyframe_points: kp.interpolation = 'LINEAR'
print('leg short of its foot by at most %.1f cm' % (worst * 100))
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
act.frame_range = (0, N); act.use_frame_range = True


def low(f):
    sc.frame_set(f); dg = bpy.context.evaluated_depsgraph_get(); z = 1e9
    for o in meshes:
        e = o.evaluated_get(dg); me = e.to_mesh(); c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c)
        M = np.array(o.matrix_world); z = min(z, float((c.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3])[:, 2].min())); e.to_mesh_clear()
    return z


print('lowest point of the mesh, cm:', [round(low(f) * 100, 1) for f in range(N)])
if os.environ.get('BLEND'): bpy.ops.wm.save_as_mainfile(filepath=os.environ['BLEND'], compress=True)

# ------------------------------------------------------------------------------------------------ into the GLB
for t in list(rig.animation_data.nla_tracks): rig.animation_data.nla_tracks.remove(t)
rig.animation_data.action = None
tr = rig.animation_data.nla_tracks.new(); tr.name = CFG['clip']; st = tr.strips.new(CFG['clip'], 0, act); st.name = CFG['clip']
for o in bpy.data.objects: o.select_set(o in meshes or o == rig)
tmp = os.path.join(tempfile.mkdtemp(), 'run.glb')
bpy.ops.export_scene.gltf(filepath=tmp, export_format='GLB', use_selection=True, export_yup=True, export_animations=True,
                          export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_frame_range=False,
                          export_image_format='NONE')


def read(p):
    d = open(p, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]
    j = json.loads(d[20:20 + n]); return j, bytearray(d[20 + n + 8:20 + n + 8 + struct.unpack('<I', d[20 + n:20 + n + 4])[0]])


dst = f"{A}/{CFG['glb']}"
j, b = read(dst); r, rb = read(tmp)
name = {n['name']: i for i, n in enumerate(j['nodes'])}
for n in r['nodes']:       # the same skeleton in both, or the turns would mean something else
    m = j['nodes'][name[n['name']]]
    for k, d0 in (('translation', [0, 0, 0]), ('rotation', [0, 0, 0, 1])):
        if n['name'] not in [x['name'] for x in r['nodes'] if 'mesh' in x]:
            assert max(abs(x - y) for x, y in zip(n.get(k, d0), m.get(k, d0))) < 1e-4, (n['name'], k)
anim = [a for a in r['animations'] if a['name'] == CFG['clip']][0]
j['animations'] = [a for a in j['animations'] if a['name'] != CFG['clip']]
got = {}


def take(i):
    if i not in got:
        a = dict(r['accessors'][i]); v = r['bufferViews'][a['bufferView']]
        size = {5126: 4}[a['componentType']] * {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']] * a['count']
        o = v.get('byteOffset', 0) + a.pop('byteOffset', 0)
        while len(b) % 4: b.append(0)
        j['bufferViews'].append({'buffer': 0, 'byteOffset': len(b), 'byteLength': size})
        b.extend(rb[o:o + size]); a['bufferView'] = len(j['bufferViews']) - 1
        j['accessors'].append(a); got[i] = len(j['accessors']) - 1
    return got[i]


for s in anim['samplers']: s['input'] = take(s['input']); s['output'] = take(s['output'])
for c in anim['channels']: c['target']['node'] = name[r['nodes'][c['target']['node']]['name']]
j['animations'].append(anim)
while len(b) % 4: b.append(0)
j['buffers'][0]['byteLength'] = len(b)
js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
out = os.environ.get('OUT', dst)
open(out, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(b)) + struct.pack('<II', len(js), 0x4E4F534A) + js
                      + struct.pack('<II', len(b), 0x004E4942) + bytes(b))
print('wrote', out, os.path.getsize(out), 'run pace %.3f' % (step * FPS))
