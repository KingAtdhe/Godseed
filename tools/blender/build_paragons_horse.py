"""Paragons' horse: a clean quadruped rig + an in-place trot whose hooves plant (18 Dec 2026, animator).

The Tripo rig (SK_ParagonsHorse.glb v1) had a front-left leg skinned to two chains that moved differently and a
hind-left leg with no bones below the hip, so its hooves shuffled (0.19 m/s at the hooves against a 1.15 pace).
This rebuilds the rig on the unrigged model (SM_ParagonsHorse.glb: same mesh, same BC / N / ORM / E textures):
  Root > Spine_0 (hips) > Spine_1 (saddle: the rider sits on its head) > Spine_2 > Neck > Head, Tail_0-2 on Spine_0,
  four legs of four bones each (upper, fore, cannon, hoof) on Spine_2 / Spine_0.
Weights: the caparison and body follow the spine (inverse distance), each leg below the hem is rigid per segment with
a short blend at each joint, the long tail (behind the hind legs) follows the tail chain.
Move clip ('walk', the name the game plays): a trot on diagonal pairs, 30 frames at 30 fps, each hoof down 38%; a planted fetlock moves back at
exactly PACE m/s; the upper bone follows the hoof, fore + cannon are a 2-bone IK to the fetlock (knees forward,
hocks back), the hoof stays flat in stance and folds in the swing.
Run (headless Blender as the Python module bpy; a script file crashes bpy's glog init, so exec it):
  python3 -c "import bpy; __file__='tools/blender/build_paragons_horse.py'; exec(open(__file__).read())"
"""
import os, math, json
import bpy
import numpy as np
from mathutils import Vector, Matrix, Quaternion

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
A = f'{ROOT}/art/troops/troop_paragons_horse'
FRAMES = 30            # one cycle, 30 fps
DUTY = 0.38            # share of the cycle a hoof is down (a trot: each diagonal pair, then a moment in the air)
TRAVEL = 0.58          # m the fetlock moves back while down
PACE = TRAVEL / (DUTY * FRAMES / 30.0)
LIFT = 0.16
PHASE = {'LF': 0.0, 'RB': 0.0, 'RF': 0.5, 'LB': 0.5}
HEM = 0.60             # the caparison's lower edge: legs below it, body above
FOLLOW = 1.0          # share of the hoof's swing the upper bone (shoulder / hip) takes

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = 30
bpy.ops.import_scene.gltf(filepath=f'{A}/SM_ParagonsHorse.glb')
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
horse = max(meshes, key=lambda o: len(o.data.vertices))
horse.name = 'SM_ParagonsHorse'
for o in list(bpy.data.objects):
    if o.type == 'EMPTY' and not o.children:
        bpy.data.objects.remove(o)
mw = horse.matrix_world.copy(); horse.parent = None; horse.matrix_world = mw
bpy.context.view_layer.objects.active = horse; horse.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
co = np.array([v.co[:] for v in horse.data.vertices])

# ---- leg columns (front legs y < -0.3, hind legs 0.1 < y < 0.74; the tail is behind y 0.74)
WIN = {'F': (-1.0, -0.3), 'B': (0.1, 0.74)}
def col(k, z):
    lo, hi = WIN[k[1]]; side = 1 if k[0] == 'L' else -1
    m = (np.abs(co[:, 2] - z) < 0.03) & (co[:, 0] * side > 0.05) & (co[:, 1] > lo) & (co[:, 1] < hi)
    c = co[m]
    return Vector((float(np.median(c[:, 0])), float((c[:, 1].min() + c[:, 1].max()) / 2), z))
LEGS = {}
for k in ('LF', 'RF', 'LB', 'RB'):
    toe = col(k, 0.03); fet = col(k, 0.10); knee = col(k, 0.30); elb = col(k, 0.52)
    top = Vector((elb.x * 0.8, elb.y, 0.88))
    LEGS[k] = {'top': top, 'elb': elb, 'knee': knee, 'fet': fet, 'toe': Vector((toe.x, toe.y, 0.0))}

arm = bpy.data.armatures.new('Armature'); rig = bpy.data.objects.new('Armature', arm); sc.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
E = arm.edit_bones
def bone(n, h, t, p=None, c=False):
    b = E.new(n); b.head = Vector(h); b.tail = Vector(t)
    if p: b.parent = E[p]; b.use_connect = c
    return b
bone('Root', (0, 0, 0), (0, 0, 0.3))
bone('Spine_0', (0, 0.45, 1.02), (0, 0.11, 1.05), 'Root')
bone('Spine_1', (0, 0.11, 1.05), (0, -0.14, 1.06), 'Spine_0', True)     # the saddle: v1's Spine_1 was at (0, 0.11, 1.05)
bone('Spine_2', (0, -0.14, 1.06), (0, -0.45, 1.10), 'Spine_1', True)
bone('Neck', (0, -0.45, 1.10), (0, -0.74, 1.48), 'Spine_2', True)
bone('Head', (0, -0.74, 1.48), (0, -1.22, 1.24), 'Neck', True)
bone('Tail_0', (0, 0.72, 1.16), (0, 0.95, 0.88), 'Spine_0')
bone('Tail_1', (0, 0.95, 0.88), (0, 1.08, 0.50), 'Tail_0', True)
bone('Tail_2', (0, 1.08, 0.50), (0, 1.12, 0.08), 'Tail_1', True)
CH = {}
for k, L in LEGS.items():
    par = 'Spine_2' if k[1] == 'F' else 'Spine_0'
    n = [f'{k}_upper', f'{k}_fore', f'{k}_cannon', f'{k}_hoof']
    bone(n[0], L['top'], L['elb'], par)
    bone(n[1], L['elb'], L['knee'], n[0], True)
    bone(n[2], L['knee'], L['fet'], n[1], True)
    bone(n[3], L['fet'], L['toe'], n[2], True)
    CH[k] = n
for b in E: b.roll = 0.0
bpy.ops.object.mode_set(mode='OBJECT')
REST = {b.name: (b.head_local.copy(), b.tail_local.copy(), b.matrix_local.copy()) for b in arm.bones}

# ---- weights
def segd(p, a, b):
    ab = b - a; t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - (a + np.outer(t, ab)), axis=1)
def ss(x): x = np.clip(x, 0, 1); return x * x * (3 - 2 * x)
W = {}
def add(name, idx, w):
    W.setdefault(name, np.zeros(len(co)))[idx] += w
nv = len(co); used = np.zeros(nv, bool)
# legs below the hem
for k, L in LEGS.items():
    lo, hi = WIN[k[1]]; side = 1 if k[0] == 'L' else -1
    m = (co[:, 2] < HEM + 0.04) & (co[:, 0] * side > 0.0) & (co[:, 1] > lo) & (co[:, 1] < hi)
    if k[1] == 'B':
        m &= co[:, 2] < HEM + 0.04
    idx = np.where(m & ~used)[0]; used[idx] = True
    z = co[idx, 2]
    jz = [L['knee'].z, L['fet'].z]      # knee/hock and fetlock heights
    up = ss((z - (L['elb'].z - 0.04)) / 0.08)               # upper above the elbow
    hoof = 1 - ss((z - (jz[1] - 0.03)) / 0.06)
    can = (1 - ss((z - (jz[0] - 0.03)) / 0.06)) - hoof
    fore = 1 - up - can - hoof
    body = ss((z - (HEM - 0.01)) / 0.05)                     # at the hem the leg blends into the body
    for n, w in zip(CH[k], (up, fore, can, hoof)):
        add(n, idx, np.clip(w, 0, 1) * (1 - body))
    add('Spine_2' if k[1] == 'F' else 'Spine_0', idx, body)
# the tail: behind the hind legs and below the croup
m = (co[:, 1] > 0.74) & (co[:, 2] < 1.18) & ~used
idx = np.where(m)[0]; used[idx] = True
tn = ['Tail_0', 'Tail_1', 'Tail_2']
d = np.stack([segd(co[idx], np.array(REST[n][0]), np.array(REST[n][1])) for n in tn], 1)
w = 1.0 / np.maximum(d, 0.02) ** 4; w /= w.sum(1, keepdims=True)
for i, n in enumerate(tn): add(n, idx, w[:, i])
# body, neck, head
idx = np.where(~used)[0]
bn = ['Spine_0', 'Spine_1', 'Spine_2', 'Neck', 'Head']
d = np.stack([segd(co[idx], np.array(REST[n][0]), np.array(REST[n][1])) for n in bn], 1)
w = 1.0 / np.maximum(d, 0.03) ** 4
w[co[idx, 2] < 1.15, 3:] *= np.where(co[idx, 1] > -0.6, 0.05, 1.0)[co[idx, 2] < 1.15, None]   # chest stays on the spine
w /= w.sum(1, keepdims=True)
for i, n in enumerate(bn): add(n, idx, w[:, i])
horse.vertex_groups.clear()
for n, wv in W.items():
    g = horse.vertex_groups.new(name=n)
    for i in np.where(wv > 1e-3)[0]:
        g.add([int(i)], float(wv[i]), 'REPLACE')
unweighted = int(sum(1 for v in horse.data.vertices if not v.groups))
horse.parent = rig
mod = horse.modifiers.new('Armature', 'ARMATURE'); mod.object = rig

# ---- walk
rig.animation_data_create(); act = bpy.data.actions.new('walk'); rig.animation_data.action = act
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='POSE')
P = rig.pose.bones
for pb in P: pb.rotation_mode = 'QUATERNION'
def put(name, head, direction):
    """pose bone `name` so its head is at `head` and it points along `direction` (armature space, shortest arc)."""
    h0, t0, m0 = REST[name]
    q = (t0 - h0).normalized().rotation_difference(direction.normalized())
    m = q.to_matrix().to_4x4() @ m0.to_3x3().to_4x4(); m.translation = head
    P[name].matrix = m; bpy.context.view_layer.update()
# each hoof steps about a spot between its rest spot and its shoulder / hip; the forelegs' arc a little behind it (straight legs cannot reach far ahead)
CEN = {k: (LEGS[k]['fet'].y + LEGS[k]['top'].y) / 2 + (0.04 if k[1] == 'F' else 0.02) for k in LEGS}
miss = 0.0; stance_y = {k: [] for k in LEGS}
for fr in range(FRAMES + 1):
    p = (fr % FRAMES) / FRAMES
    for pb in P:
        pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0)
    bob = -0.065 + 0.018 * (0.5 - 0.5 * math.cos(4 * math.pi * (p - DUTY / 2)))   # crouched: straight legs could not reach the stance ends; up in the air
    bpy.context.view_layer.update()
    m = P['Spine_0'].matrix.copy(); m.translation = m.translation + Vector((0, 0, bob)); P['Spine_0'].matrix = m
    P['Neck'].rotation_quaternion = Quaternion((1, 0, 0), math.radians(3.0 * math.sin(4 * math.pi * p)))
    P['Head'].rotation_quaternion = Quaternion((1, 0, 0), math.radians(-2.0 * math.sin(4 * math.pi * p - 0.6)))
    P['Tail_0'].rotation_quaternion = Quaternion((0, 0, 1), math.radians(4 * math.sin(2 * math.pi * p)))
    P['Tail_1'].rotation_quaternion = Quaternion((0, 0, 1), math.radians(6 * math.sin(2 * math.pi * p - 0.8)))
    P['Tail_2'].rotation_quaternion = Quaternion((0, 0, 1), math.radians(6 * math.sin(2 * math.pi * p - 1.6)))
    bpy.context.view_layer.update()
    for k, L in LEGS.items():
        q = (p - PHASE[k]) % 1.0
        if q < DUTY:                                   # stance: the fetlock moves back at PACE, flat on the ground
            t = q / DUTY; dy = -TRAVEL / 2 + TRAVEL * t; dz = 0.0; pitch = 0.0
        else:                                          # swing: folds up, comes forward
            t = (q - DUTY) / (1 - DUTY); e = 0.5 - 0.5 * math.cos(math.pi * t)
            dy = TRAVEL / 2 - TRAVEL * e; dz = LIFT * math.sin(math.pi * t) ** 0.8
            pitch = 55 * math.sin(math.pi * min(1.0, t * 1.25)) * (1 if k[1] == 'F' else 0.6)
        n = CH[k]
        F = Vector((L['fet'].x, CEN[k] + dy, L['fet'].z + dz))
        top = P[n[0]].head.copy()
        ang = math.atan2(F.y - L['fet'].y - (top.y - L['top'].y), L["top"].z - L["fet"].z) * FOLLOW
        rot = Quaternion((1, 0, 0), ang)
        elb = top + rot @ (L['elb'] - L['top'])
        put(n[0], top, elb - top)
        l1 = (L['knee'] - L['elb']).length; l2 = (L['fet'] - L['knee']).length
        dv = F - elb; dist = dv.length; reach = (l1 + l2) * 0.999
        if dist > reach:
            miss = max(miss, dist - reach) if q < DUTY else miss
            if q < DUTY and dist - reach > 0.01: print('MISS', k, fr, round(q, 2), round(dist - reach, 3), 'elb', tuple(round(c, 3) for c in elb), 'F', tuple(round(c, 3) for c in F))
            F = elb + dv.normalized() * reach; dv = F - elb; dist = reach
        u = dv.normalized()
        pole = Vector((0, -1 if k[1] == 'F' else 1, 0))
        nrm = (pole - u * pole.dot(u)).normalized()
        a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist); h = math.sqrt(max(l1 * l1 - a * a, 0.0))
        knee = elb + u * a + nrm * h
        put(n[1], elb, knee - elb)
        put(n[2], knee, F - knee)
        hv = Quaternion((1, 0, 0), math.radians(pitch)) @ (L['toe'] - L['fet'])   # + folds the sole back
        put(n[3], F, hv)
        if q < DUTY: stance_y[k].append(round(P[n[3]].head.y, 4))
    for pb in P:
        pb.keyframe_insert('rotation_quaternion', frame=fr)
        pb.keyframe_insert('location', frame=fr)
sc.frame_start = 0; sc.frame_end = FRAMES
bpy.ops.object.mode_set(mode='OBJECT')
for fc in (act.fcurves if hasattr(act, 'fcurves') else []):
    for kp in fc.keyframe_points: kp.interpolation = 'LINEAR'

out = f'{A}/SK_ParagonsHorse.glb'
for o in bpy.data.objects: o.select_set(o in (rig, horse))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_animations=True,
                          export_skins=True, export_yup=True, export_image_format='AUTO', export_tangents=False,
                          export_force_sampling=True, export_frame_range=True)
rep = {'source': 'SM_ParagonsHorse.glb (unrigged)', 'bones': len(arm.bones), 'unweighted_verts': unweighted,
       'verts': len(co), 'clips': ['walk'], 'frames': FRAMES, 'pace_m_s': round(PACE, 3), 'duty': DUTY,
       'stance_reach_miss_m': round(miss, 4), 'glb_mb': round(os.path.getsize(out) / 1e6, 2),
       'legs': {k: {j: [round(c, 3) for c in v] for j, v in L.items()} for k, L in LEGS.items()}}
json.dump(rep, open(f'{A}/SK_ParagonsHorse_rig_report.json', 'w'), indent=1)
print('PARAGONS', json.dumps(rep))
