"""Outrider horse: quadruped rig (spine, neck, head, tail, 4 legs, saddle socket) + Idle / Move (trot) / Attack (charge lunge) / Death.
Mesh: SM_Outrider_Horse.glb, Z-up, head toward -Y, hooves on the floor. Saves blend + GLB.
Run: python3 build_horse.py
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector
import troop_anim as TA

A = '/home/claude/godseed/art/outrider'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = 30
bpy.ops.import_scene.gltf(filepath=f'{A}/SM_Outrider_Horse.glb')
horse = [o for o in bpy.data.objects if o.type == 'MESH'][0]; horse.parent = None
co = np.empty(len(horse.data.vertices) * 3); horse.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)

def leg_col(z, front, side):
    m = (np.abs(co[:, 2] - z) < 0.03) & (co[:, 0] * side > 0.08) & ((co[:, 1] < 0) if front else ((co[:, 1] > 0.3) & (co[:, 1] < 0.92)))
    c = co[m]
    return np.array([np.median(c[:, 0]), (c[:, 1].min() + c[:, 1].max()) / 2, z]) if len(c) else None

legs = {}
for tag, front in (('F', True), ('B', False)):
    for s, side in (('L', 1), ('R', -1)):
        legs[f'{s}{tag}'] = {z: leg_col(z, front, side) for z in (0.06, 0.18, 0.48, 0.80)}

arm = bpy.data.armatures.new('ARM_Outrider_Horse'); rig = bpy.data.objects.new('ARM_Outrider_Horse', arm); sc.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
E = arm.edit_bones
def bone(n, h, t, p=None, c=False):
    b = E.new(n); b.head = Vector(h); b.tail = Vector(t)
    if p: b.parent = E[p]; b.use_connect = c
    return b
bone('root', (0, 0, 0), (0, -0.5, 0))
bone('hips', (0, 0.62, 1.20), (0, 0.18, 1.24), 'root')
bone('spine_01', (0, 0.18, 1.24), (0, -0.22, 1.26), 'hips', True)
bone('spine_02', (0, -0.22, 1.26), (0, -0.40, 1.30), 'spine_01', True)
bone('neck_01', (0, -0.40, 1.30), (0, -0.66, 1.52), 'spine_02', True)
bone('neck_02', (0, -0.66, 1.52), (0, -0.88, 1.66), 'neck_01', True)
bone('head', (0, -0.88, 1.66), (0, -1.15, 1.30), 'neck_02', True)
bone('tail_01', (0, 0.84, 1.18), (0, 1.00, 0.95), 'hips')
bone('tail_02', (0, 1.00, 0.95), (0, 1.10, 0.62), 'tail_01', True)
bone('tail_03', (0, 1.10, 0.62), (0, 1.14, 0.34), 'tail_02', True)
bone('saddle', (0, 0.08, 1.36), (0, -0.12, 1.36), 'spine_01')
for s in 'LR':
    F = legs[f'{s}F']; B = legs[f'{s}B']; x = (F[0.48][0] + F[0.80][0]) / 2; xb = (B[0.48][0] + B[0.80][0]) / 2
    sh = Vector((x * 0.9, F[0.80][1] + 0.04, 1.14))
    bone(f'{s}_F_upper', sh, F[0.80] * [1, 1, 1] + np.array([0, 0.02, 0.06]), 'spine_02')
    bone(f'{s}_F_fore', E[f'{s}_F_upper'].tail, F[0.48], f'{s}_F_upper', True)
    bone(f'{s}_F_cannon', F[0.48], F[0.18], f'{s}_F_fore', True)
    bone(f'{s}_F_hoof', F[0.18], F[0.06] + np.array([0, -0.06, -0.06]), f'{s}_F_cannon', True)
    hp = Vector((xb * 0.9, B[0.80][1] - 0.02, 1.12))
    bone(f'{s}_B_thigh', hp, B[0.80] + np.array([0, -0.08, 0]), 'hips')
    bone(f'{s}_B_shin', E[f'{s}_B_thigh'].tail, B[0.48] + np.array([0, 0.06, 0]), f'{s}_B_thigh', True)
    bone(f'{s}_B_cannon', E[f'{s}_B_shin'].tail, B[0.18], f'{s}_B_shin', True)
    bone(f'{s}_B_hoof', B[0.18], B[0.06] + np.array([0, -0.06, -0.06]), f'{s}_B_cannon', True)
bpy.ops.armature.select_all(action='SELECT'); bpy.ops.armature.calculate_roll(type='GLOBAL_POS_X')
bpy.ops.object.mode_set(mode='OBJECT')
arm.bones['root'].use_deform = False; arm.bones['saddle'].use_deform = False

# weights: bone heat fails on this mesh (thin straps/reins), so use distance-to-bone-segment weights with side masks,
# inverse-distance^6 (rigid segments, soft joints), top-4, normalised, then two smoothing passes.
defb = [b for b in arm.bones if b.use_deform]
H0 = np.array([list(b.head_local) for b in defb]); T0 = np.array([list(b.tail_local) for b in defb])
d = T0 - H0; L2 = (d * d).sum(1)
t = np.clip((((co[:, None, :] - H0[None]) * d[None]).sum(2)) / L2[None], 0, 1)
P = H0[None] + t[..., None] * d[None]
D = np.sqrt(((co[:, None, :] - P) ** 2).sum(2)) + 1e-3
for j, b in enumerate(defb):
    n = b.name
    if n.startswith('L_'): D[co[:, 0] < 0.02, j] = 9
    if n.startswith('R_'): D[co[:, 0] > -0.02, j] = 9
    if '_F_' in n or '_B_' in n:
        top = b.head_local.z - (0.04 if n.endswith(('_upper', '_thigh')) else -0.12)
        D[co[:, 2] > top, j] = 9                             # legs never grab the barrel/saddle above their top joint
        D[np.abs(co[:, 0]) < 0.07, j] = 9                    # the belly/chest midline stays with the spine
    if n.startswith('neck'): D[co[:, 2] < 1.08, j] = 9       # the chest under the neck belongs to the spine
    if n == 'head': D[co[:, 1] > -0.72, j] = 9
    if n.startswith('tail'): D[co[:, 1] < 0.80, j] = 9
W = 1.0 / D ** 4
idx = np.argsort(-W, 1)[:, 4:]; np.put_along_axis(W, idx, 0, 1)
W /= W.sum(1, keepdims=True)
for j, b in enumerate(defb):
    g = horse.vertex_groups.new(name=b.name)
    nz = np.nonzero(W[:, j] > 0.01)[0]
    for i in nz: g.add([int(i)], float(W[i, j]), 'REPLACE')
bpy.ops.object.select_all(action='DESELECT'); horse.select_set(True); bpy.context.view_layer.objects.active = horse
bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
bpy.ops.object.vertex_group_smooth(group_select_mode='ALL', factor=0.5, repeat=4)
bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL', limit=4)
bpy.ops.object.vertex_group_normalize_all(group_select_mode='ALL', lock_active=False)
bpy.ops.object.mode_set(mode='OBJECT')
import humanoid_rig as HR; HR.unify_seam_weights(horse)
horse.parent = rig; am = horse.modifiers.new('Armature', 'ARMATURE'); am.object = rig
unweighted = sum(1 for v in horse.data.vertices if not any(g.weight > 1e-4 for g in v.groups))

# ---------------- clips (rotations about armature axes; legs: -X swings the lower end forward) ----------------
def leg(s, fb, up, mid, low, hoof=0):
    if fb == 'F':
        return {f'{s}_F_upper': (up, 0, 0), f'{s}_F_fore': (mid, 0, 0), f'{s}_F_cannon': (low, 0, 0), f'{s}_F_hoof': (hoof, 0, 0)}
    return {f'{s}_B_thigh': (up, 0, 0), f'{s}_B_shin': (mid, 0, 0), f'{s}_B_cannon': (low, 0, 0), f'{s}_B_hoof': (hoof, 0, 0)}
def merge(*ds):
    o = {}
    for d in ds:
        for k, v in d.items():
            if k.endswith('@loc') or k == 'aim':
                o[k] = v
            else:
                a = o.get(k, (0, 0, 0)); o[k] = tuple(a[i] + v[i] for i in range(3))
    return o

TA.make_clip(rig, 'Idle', [
    (0, {}),
    (30, {'neck_01': (4, 0, 0), 'neck_02': (3, 0, 2), 'head': (-4, 0, 3), 'tail_02': (0, 0, 8), 'tail_03': (0, 0, 10), 'hips@loc': (0, 0, -0.008)}),
    (60, {'neck_01': (-2, 0, 0), 'head': (2, 0, -2), 'tail_02': (0, 0, -6), 'tail_03': (0, 0, -8)}),
    (90, {}),
], loop=True)

# trot: diagonal pairs (LF+RB, RF+LB), 24 f loop. reach = lower end forward (-X rotation), push = back (+X)
reach_F = lambda s: leg(s, 'F', -24, 0, -10, 10); push_F = lambda s: leg(s, 'F', 16, 0, 4, -10)
lift_F = lambda s: leg(s, 'F', -8, 0, 70, 30)
reach_B = lambda s: leg(s, 'B', -20, 10, -12, 8); push_B = lambda s: leg(s, 'B', 18, -8, 6, -8)
lift_B = lambda s: leg(s, 'B', -6, 24, -48, 30)
body_up = {'hips@loc': (0, 0, 0.05), 'neck_01': (-3, 0, 0), 'head': (3, 0, 0), 'tail_01': (-6, 0, 0)}
body_dn = {'hips@loc': (0, 0, -0.03), 'neck_01': (4, 0, 0), 'head': (-2, 0, 0), 'tail_01': (4, 0, 0)}
k0 = merge(reach_F('L'), reach_B('R'), push_F('R'), push_B('L'), body_dn)
k6 = merge(push_F('L'), push_B('R'), lift_F('R'), lift_B('L'), body_up)
k12 = merge(reach_F('R'), reach_B('L'), push_F('L'), push_B('R'), body_dn)
k18 = merge(push_F('R'), push_B('L'), lift_F('L'), lift_B('R'), body_up)
TA.make_clip(rig, 'Move', [(0, k0), (6, k6), (12, k12), (18, k18), (24, k0)], loop=True)

charge = merge(leg('L', 'F', -30, 0, 60, 20), leg('R', 'F', -10, 0, 30, 10), leg('L', 'B', 14, -6, 0, 0), leg('R', 'B', 6, 0, 0, 0),
               {'hips': (-8, 0, 0), 'hips@loc': (0, -0.10, 0.10), 'neck_01': (-10, 0, 0), 'head': (8, 0, 0), 'tail_01': (-15, 0, 0)})
lunge = merge(leg('L', 'F', -16, 0, -6, 0), leg('R', 'F', -8, 0, 4, 0), leg('L', 'B', 12, -4, 4, -4), leg('R', 'B', 8, -2, 2, -4),
              {'hips': (3, 0, 0), 'hips@loc': (0, -0.15, 0.01), 'neck_01': (14, 0, 0), 'neck_02': (6, 0, 0), 'head': (-6, 0, 0), 'tail_01': (8, 0, 0)})
TA.make_clip(rig, 'Attack', [(0, {}), (11, charge), (17, lunge), (25, lunge), (40, {})])

kneel = merge(leg('L', 'F', 30, 0, -120, 0), leg('R', 'F', 24, 0, -100, 0), leg('L', 'B', 6, 0, 0, 0), leg('R', 'B', 6, 0, 0, 0),
              {'hips@loc': (0, 0, -0.07), 'hips': (10, 0, 0), 'neck_01': (20, 0, 0), 'head': (10, 0, 0)})
down = merge(leg('L', 'F', -10, 0, -20, 0), leg('R', 'F', -20, 0, -10, 0), leg('L', 'B', -20, 10, 0, 0), leg('R', 'B', -30, 20, 0, 0),
             {'hips': (0, 80, 0), 'hips@loc': (0.30, 0, -0.66), 'neck_01': (10, 10, 0), 'neck_02': (5, 5, 0), 'head': (-10, 0, 0), 'tail_01': (0, 0, 20)})
tip = merge(kneel, {'hips': (0, 30, 0), 'hips@loc': (0.12, 0, -0.02)}, leg('L', 'B', -30, 40, 0, 0), leg('R', 'B', -30, 40, 0, 0))
TA.make_clip(rig, 'Death', [(0, {}), (14, kneel), (24, tip), (34, down), (46, down)])

TA.apply_pose(rig, {})
os.makedirs(f'{A}/blend', exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{A}/blend/horse_rig.blend', compress=True)
print('HORSE', json.dumps({'unweighted': unweighted, 'bones': len(arm.bones), 'legs': {k: {str(z): [round(float(x), 3) for x in v] for z, v in d.items()} for k, d in legs.items()}}))
