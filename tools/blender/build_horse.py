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
import horse_gait as HG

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
            elif isinstance(v, dict):
                o.setdefault(k, {}); o[k] = dict(o[k]); o[k].update(v)
            else:
                a = o.get(k, (0, 0, 0)); o[k] = tuple(a[i] + v[i] for i in range(3))
    return o

# ---- STANCE blueprint (docs/blueprints/outrider.md): alert war-pony, square on four hooves, weight slightly forward,
# neck raised, ears/head forward, tail relaxed. All standing clips keep the hooves planted with IK.
def hooves(**o):
    spec = {'chains': {}, 'flat': {}}
    for k in HG.LEGS:
        rot, ch, fl = HG.leg_spec(rig, k, o.get(k + '_dy', 0.0), o.get(k + '_dz', 0.0), o.get(k + '_p', 0.0))
        spec.update(rot); spec['chains'].update(ch); spec['flat'].update(fl)
    return spec
STANCE = merge(hooves(), {'hips@loc': (0, -0.01, -0.015), 'neck_01': (-4, 0, 0), 'neck_02': (-2, 0, 0), 'head': (4, 0, 0)})

# H_Idle (90 f loop): breathing (barrel), slow head look, tail swish, one hind hoof rests/shifts; hooves planted
idle = []
for f in range(0, 91, 5):
    p = f / 90; br = math.sin(2 * math.pi * 3 * p)
    sp = merge(hooves(), {'hips@loc': (0, -0.01, -0.015 + 0.004 * br), 'spine_01': (0.6 * br, 0, 0),
                          'neck_01': (-4 + 3 * math.sin(2 * math.pi * p), 0, 4 * math.sin(2 * math.pi * p)),
                          'neck_02': (-2, 0, 3 * math.sin(2 * math.pi * p - 0.6)), 'head': (4 - 3 * math.sin(2 * math.pi * p), 0, 4 * math.sin(2 * math.pi * p - 1.0)),
                          'tail_01': (0, 0, 6 * math.sin(2 * math.pi * 2 * p)), 'tail_02': (0, 0, 9 * math.sin(2 * math.pi * 2 * p - 0.7)),
                          'tail_03': (0, 0, 12 * math.sin(2 * math.pi * 2 * p - 1.4))})
    idle.append((f, sp))
TA.make_clip_baked(rig, 'H_Idle', idle, loop=True)

# H_Move: in-place trot, 24 f, diagonal pairs, planted hooves, two bounces per cycle
tk, tinfo = HG.trot_keys(rig, frames=24, stride=0.70, lift=0.16, bob=0.035)
TA.make_clip(rig, 'H_Move', tk, loop=True, interp='LINEAR')

# H_Attack (charge strike): gather onto the hind legs (front hooves lift), drive forward and plant the forelegs
gather = merge(hooves(LF_dy=-0.10, LF_dz=0.30, LF_p=-40, RF_dy=-0.04, RF_dz=0.22, RF_p=-35),
               {'hips': (-9, 0, 0), 'hips@loc': (0, 0.06, -0.05), 'neck_01': (-12, 0, 0), 'head': (10, 0, 0), 'tail_01': (-12, 0, 0)})
drive = merge(hooves(LF_dy=-0.30, LF_dz=0.06, RF_dy=-0.26, RF_dz=0.10, LB_p=-18, RB_p=-15),
              {'hips': (4, 0, 0), 'hips@loc': (0, -0.16, 0.02), 'neck_01': (12, 0, 0), 'neck_02': (6, 0, 0), 'head': (-6, 0, 0), 'tail_01': (8, 0, 0)})
plant = merge(hooves(LF_dy=-0.30, RF_dy=-0.26), {'hips': (3, 0, 0), 'hips@loc': (0, -0.15, -0.02), 'neck_01': (10, 0, 0), 'head': (-4, 0, 0)})
lf_back = merge(hooves(LF_dy=-0.15, LF_dz=0.10, RF_dy=-0.26), {'hips@loc': (0, -0.09, -0.01)})
lf_down = merge(hooves(LF_dy=0.0, RF_dy=-0.26), {'hips@loc': (0, -0.06, -0.01)})
rf_back = merge(hooves(RF_dy=-0.12, RF_dz=0.10), {'hips@loc': (0, -0.03, -0.01)})
TA.make_clip_baked(rig, 'H_Attack', [(0, STANCE), (10, gather), (14, gather), (17, drive), (20, plant), (26, plant),
                                     (30, lf_back), (33, lf_down), (36, rf_back), (40, STANCE)])

# H_Death: hit (head throws up), forelegs buckle to the knees, the horse rolls onto its +X flank; grounded keys
hit = merge(hooves(LB_dy=0.06), {'hips@loc': (0, 0.04, -0.03), 'neck_01': (-16, 0, 6), 'head': (12, 0, 0), 'tail_01': (-10, 0, 0)})
kneel = merge(leg('L', 'F', 30, 0, -120, 0), leg('R', 'F', 24, 0, -100, 0), leg('L', 'B', 6, 0, 0, 0), leg('R', 'B', 6, 0, 0, 0),
              {'hips@loc': (0, 0, -0.07), 'hips': (10, 0, 0), 'neck_01': (20, 0, 0), 'head': (10, 0, 0)})
down = merge(leg('L', 'F', -10, 0, -20, 0), leg('R', 'F', -20, 0, -10, 0), leg('L', 'B', -20, 10, 0, 0), leg('R', 'B', -30, 20, 0, 0),
             {'hips': (0, 80, 0), 'hips@loc': (0.30, 0, -0.66), 'neck_01': (10, 10, 0), 'neck_02': (5, 5, 0), 'head': (-10, 0, 0), 'tail_01': (0, 0, 20)})
tip = merge(kneel, {'hips': (0, 30, 0), 'hips@loc': (0.12, 0, -0.02)}, leg('L', 'B', -30, 40, 0, 0), leg('R', 'B', -30, 40, 0, 0))
kneel = TA.grounded(rig, horse, kneel, None, 0.0); tip = TA.grounded(rig, horse, tip, None, 0.0); down = TA.grounded(rig, horse, down, None, 0.005)
k2t = TA.grounded(rig, horse, TA.blend_specs(kneel, tip, 0.5), None, 0.0); t2d = TA.grounded(rig, horse, TA.blend_specs(tip, down, 0.5), None, 0.0)
TA.make_clip_baked(rig, 'H_Death', [(0, STANCE), (6, hit), (16, kneel), (21, k2t), (26, tip), (31, t2d), (36, down), (46, down)])
print('TROT', json.dumps(tinfo))

TA.apply_pose(rig, {})
os.makedirs(f'{A}/blend', exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{A}/blend/horse_rig.blend', compress=True)
print('HORSE', json.dumps({'unweighted': unweighted, 'bones': len(arm.bones), 'legs': {k: {str(z): [round(float(x), 3) for x in v] for z, v in d.items()} for k, d in legs.items()}}))
