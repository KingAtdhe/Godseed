"""Outrider (v3) = horse rig (horse_rig.blend, built by build_horse.py) + rider (humanoid rig from measured landmarks,
seated on the `saddle` bone) + lance (rigid on the rider's `weapon` bone) + reins (new mesh, skinned to the horse:
bit rings on the head -> along the neck -> `rein_hand` bone that sits in the rider's left fist).
Exports one GLB whose clips (AN_Outrider_Idle / _Move / _Attack / _Death) drive both skeletons together.

v3 fixes (Saba review): the lance pivot was ~21 cm off the shaft, so the fist never closed on it -> the lance is now
re-centred on its fitted shaft axis with the grip point in the fist centre; the horse had no reins -> modelled reins;
the death was a stiff side-slide -> rider is thrown forward over the stumbling horse's neck, lands, rolls onto his back;
the lance is released and falls on its own path; the reins drop onto the neck.
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.kdtree import KDTree
import humanoid_rig as HR
import troop_anim as TA

A = '/home/claude/godseed/art/outrider'
bpy.ops.wm.open_mainfile(filepath=f'{A}/blend/horse_rig.blend')
sc = bpy.context.scene; sc.render.fps = 30
hrig = bpy.data.objects['ARM_Outrider_Horse']
horse = [o for o in sc.objects if o.type == 'MESH'][0]
def imp(p):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=p)
    return [o for o in bpy.data.objects if o not in before and o.type == 'MESH'][0]
rider = imp(f'{A}/SM_Outrider_Rider.glb'); lance = imp(f'{A}/SM_Outrider_Lance.glb')
for o in (rider, lance): o.parent = None
def wverts(o, evaluated=True):
    if evaluated:
        ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
    else:
        me = o.data
    c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c); c = c.reshape(-1, 3)
    if evaluated: ev.to_mesh_clear()
    M = np.array(o.matrix_world); return c @ M[:3, :3].T + M[:3, 3]

# ---------------- rider rig ----------------
sx = -0.09
LM = {'H': 1.45, 'spine_y': -0.01, 'spine_x': sx, 'pelvis_z': 0.82, 'neck_z': 1.17, 'arm_z': 1.10,
      'L_clav': np.array([sx + 0.04, -0.01, 1.11]), 'L_shoulder': np.array([0.17, -0.03, 1.10]), 'L_elbow': np.array([0.35, -0.08, 1.01]),
      'L_wrist': np.array([0.47, -0.12, 0.99]), 'L_handtip': np.array([0.58, -0.12, 0.98]),
      'R_clav': np.array([sx - 0.04, -0.01, 1.11]), 'R_shoulder': np.array([-0.30, -0.03, 1.09]), 'R_elbow': np.array([-0.42, -0.07, 0.95]),
      'R_wrist': np.array([-0.51, -0.10, 0.85]), 'R_handtip': np.array([-0.57, -0.10, 0.78]),
      'L_hip': np.array([sx + 0.11, -0.03, 0.80]), 'L_knee': np.array([0.24, -0.09, 0.51]), 'L_ankle': np.array([0.31, -0.05, 0.11]),
      'L_ball': np.array([0.34, -0.15, 0.03]), 'L_toe': np.array([0.35, -0.22, 0.015]),
      'R_hip': np.array([sx - 0.11, -0.03, 0.80]), 'R_knee': np.array([-0.37, -0.09, 0.49]), 'R_ankle': np.array([-0.43, -0.05, 0.11]),
      'R_ball': np.array([-0.45, -0.15, 0.03]), 'R_toe': np.array([-0.46, -0.22, 0.015])}
rrig, _, unweighted = HR.build(rider, 'Outrider_Rider', props={'weapon': 1}, lm=LM)

def fist(side):
    gi = rider.vertex_groups[f'{side}_hand'].index
    pts = [v.co for v in rider.data.vertices if any(g.group == gi and g.weight > 0.6 for g in v.groups)]
    return sum(pts, Vector()) / len(pts)
fR, fL = fist('R'), fist('L')
bpy.context.view_layer.objects.active = rrig; bpy.ops.object.mode_set(mode='EDIT')
eb = rrig.data.edit_bones; d = eb['weapon'].tail - eb['weapon'].head; eb['weapon'].head = fR; eb['weapon'].tail = fR + d
bpy.ops.object.mode_set(mode='OBJECT')

# ---------------- lance: re-centre on the fitted shaft axis, grip point in the fist ----------------
P = wverts(lance, evaluated=False)
mu = P.mean(0); _, _, vt = np.linalg.svd(P - mu, full_matrices=False); d0 = vt[0]
if d0 @ np.array([-1.0, 0, 0]) < 0: d0 = -d0                       # tip is -X in the source mesh
t = (P - mu) @ d0; t0 = t.min()
def ring_centre(a, b):
    m = (t > t0 + a) & (t < t0 + b); Q = P[m] - mu; Q = Q - np.outer(Q @ d0, d0)
    return mu + np.median(Q, 0) + d0 * ((t0 + (a + b) / 2) - 0.0)
c1, c2 = ring_centre(0.75, 1.15), ring_centre(1.55, 1.95)            # bare-shaft stretches (r ~ 3 cm)
dax = (c2 - c1) / np.linalg.norm(c2 - c1)
tt = (P - c1) @ dax; butt = tt.min()
r = np.linalg.norm((P - c1) - np.outer(tt, dax), axis=1)
pen = ((P - c1) - np.outer(tt, dax))[(r > 0.2) & (tt < butt + 0.45)].mean(0)   # the stiff pennant near the butt
Z = -(pen - dax * (pen @ dax)); Z /= np.linalg.norm(Z); Y = dax; X = np.cross(Y, Z)
GRIP = 0.40                                                           # m from the butt: on the carved grip section, so only rings,
                                                                      # pennant and butt spike sit behind the fist (nothing to drive into the arm)
g = c1 + dax * (butt + GRIP)
Mc = Matrix([list(X) + [0], list(Y) + [0], list(Z) + [0], [0, 0, 0, 1]]).transposed(); Mc.translation = Vector(g)
lance.data.transform(Mc.inverted() @ lance.matrix_world); lance.matrix_world = Matrix.Identity(4)
LANCE_LEN = float(tt.max() - butt)
HR.attach_rigid(lance, rrig, 'weapon', rrig.matrix_world @ rrig.data.bones['weapon'].matrix_local)

# ---------------- seat the rider on the saddle bone ----------------
saddle = hrig.data.bones['saddle']
seat = hrig.matrix_world @ saddle.head_local
pelvis_rest = Vector((sx, -0.03, 0.76))                       # crotch point of the rider mesh
rrig.location = seat - pelvis_rest + Vector((0, 0.04, 0.02))
bpy.context.view_layer.update()
mw = rrig.matrix_world.copy()
rrig.parent = hrig; rrig.parent_type = 'BONE'; rrig.parent_bone = 'saddle'
bpy.context.view_layer.update()                               # evaluate the new parent FIRST, or the next line keeps a
rrig.matrix_world = mw                                        # stale parent matrix and the rider ends up tilted 23 deg
bpy.context.view_layer.update()
_up = rrig.matrix_world.to_3x3().col[2].normalized().z; assert _up > 0.999, ('rider not upright', _up)

# ---------------- seated base + hand targets (rider armature space) ----------------
BASE = {'L_thigh': (-10, -14, 0), 'R_thigh': (-10, 14, 0), 'L_calf': (14, 0, 0), 'R_calf': (14, 0, 0),
        'L_foot': (-10, 0, 0), 'R_foot': (-10, 0, 0),
        'L_upperarm': (0, 40, 30), 'L_forearm': (0, 0, -20), 'R_upperarm': (0, -10, 10), 'R_forearm': (0, 0, 40)}
UP = {'weapon': ((0.12, -0.05, 1), (1, 0, 0))}                   # pennant (-Z) points outward, away from leg and flank
REIN = ((-0.07, -0.33, 1.03), (0.40, 0.05, 0.85))   # rein hand centred over the withers, above the mane              # left fist in front of the saddle horn
RH = lambda h, pole=None: (h, pole or (h[0] - 0.25, h[1] + 0.30, h[2] - 0.15))
IDLE_R = (-0.50, -0.06, 0.92)
# ---- feet in the stirrups: solve the seated legs once so the ball of each foot rests on its stirrup tread (heels a
# little down), then store the result as plain FK rotations in BASE (used by every clip, incl. the death's first frames)
import locomotion as LOC
TREAD = {'L': Vector((0.335, -0.14, 0.765)), 'R': Vector((-0.335, -0.14, 0.765))}   # horse rest (world), measured on the mesh
bpy.context.view_layer.update()
_Mi = rrig.matrix_world.inverted(); _rf = LOC.rest_feet(rrig); _legs = {}
for s_ in 'LR':
    tr_ = _Mi @ TREAD[s_]; a_ = tr_ + (_rf[s_]['ankle'] - _rf[s_]['ball']) + Vector((0, 0, 0.015))
    kn = rrig.data.bones[f'{s_}_calf'].head_local
    pole = (kn.x + (0.25 if s_ == 'L' else -0.25), kn.y - 0.45, kn.z)
    _legs[s_] = (tuple(a_ - Vector((0, 0, 0.035))), pole, 12.0, 0.0)                       # +12 deg = heel down, toes up
_b = {k: v for k, v in BASE.items() if k not in ('ik',)}
for k in [k for k in _b if any(k.startswith(f'{s_}_{n}') for s_ in 'LR' for n in ('thigh', 'calf', 'foot'))]: _b.pop(k)
TA.apply_pose(rrig, dict(_b, legs=_legs)); bpy.context.view_layer.update()
for s_ in 'LR':
    for n in ('thigh', 'calf', 'foot'):
        bn = f'{s_}_{n}'; B3 = rrig.data.bones[bn].matrix_local.to_3x3(); q = rrig.pose.bones[bn].rotation_quaternion
        R = B3 @ q.to_matrix() @ B3.inverted()
        BASE[bn] = tuple(math.degrees(x) for x in R.to_euler('XYZ'))
_ft = {s_: tuple(round(x, 3) for x in (rrig.matrix_world @ rrig.pose.bones[f'{s_}_foot'].tail)) for s_ in 'LR'}
TA.apply_pose(rrig, {})
BASE['ik'] = {'L': REIN, 'R': RH(IDLE_R)}
def ws(spec, aim):
    s = dict(spec); s['aim'] = aim; return s

# ---------------- reins (horse mesh, rest pose) ----------------
rrig.animation_data_create(); rrig.animation_data.action = None; hrig.animation_data.action = None
TA.apply_pose(hrig, {}); rrig.matrix_world = mw; bpy.context.view_layer.update()
TA.apply_pose(rrig, {'aim': UP}, BASE); bpy.context.view_layer.update()
assert rrig.matrix_world.to_3x3().col[2].normalized().z > 0.999
pbL = rrig.pose.bones['L_hand']
fistL_w = rrig.matrix_world @ (pbL.matrix @ rrig.data.bones['L_hand'].matrix_local.inverted() @ fL)
hand_h = hrig.matrix_world.inverted() @ fistL_w
bpy.context.view_layer.objects.active = hrig; bpy.ops.object.mode_set(mode='EDIT')
rb = hrig.data.edit_bones.new('rein_hand'); rb.head = hand_h; rb.tail = hand_h + Vector((0, 0.08, 0)); rb.parent = hrig.data.edit_bones['saddle']
bpy.ops.object.mode_set(mode='OBJECT'); hrig.data.bones['rein_hand'].use_deform = True
# editing the horse armature re-evaluates the BONE parenting and tilted the rider ~23 deg sideways (head looking off to
# the side): put him back upright on the saddle
rrig.matrix_world = mw; bpy.context.view_layer.update()
hco = wverts(horse, evaluated=False)
BIT = {1: np.array([0.095, -1.075, 1.235]), -1: np.array([-0.095, -1.075, 1.235])}   # bit rings at the mouth corners
def rein_path(sg, n=70):
    a = BIT[sg]; b = np.array(fistL_w) + np.array([sg * 0.012, 0.0, -0.005])
    pts = []
    for i in range(n + 1):
        u = i / n; p = a + (b - a) * u; p[2] -= 0.035 * math.sin(math.pi * u)      # light slack
        pts.append(p)
    pts = np.array(pts)
    # side clearance: required |x| at each sample = local neck/head half-width + 1.6 cm; take a smooth upper envelope of
    # it (running max, then a wide gaussian) so the rein bends in one clean curve instead of kinking around every bump
    req = np.zeros(len(pts))
    for k, p in enumerate(pts):
        m = (np.abs(hco[:, 1] - p[1]) < 0.025) & (np.abs(hco[:, 2] - p[2]) < 0.045) & (hco[:, 0] * sg > -0.01)
        req[k] = float(np.abs(hco[m, 0]).max()) + 0.016 if m.any() else 0.0
    w = 6; env = np.array([req[max(0, k - w):k + w + 1].max() for k in range(len(req))])
    g = np.exp(-0.5 * (np.arange(-10, 11) / 4.0) ** 2); g /= g.sum()
    sm = np.convolve(np.pad(env, 10, mode='edge'), g, mode='same')[10:-10]
    sm = np.maximum(sm, req)
    for k, p in enumerate(pts):
        p[0] = sg * max(abs(p[0]), sm[k])
    # final light smoothing of all coordinates (ends fixed)
    for _ in range(3):
        q = pts.copy(); q[1:-1] = (pts[:-2] + 2 * pts[1:-1] + pts[2:]) / 4; pts = q
    return pts
paths = [rein_path(1), rein_path(-1)]
cu = bpy.data.curves.new('Reins', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = 0.008; cu.bevel_resolution = 1
cu.use_fill_caps = True
for pts in paths:
    sp = cu.splines.new('POLY'); sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts): sp.points[i].co = (float(p[0]), float(p[1]), float(p[2]), 1)
co_ = bpy.data.objects.new('Reins_tmp', cu); sc.collection.objects.link(co_)
bpy.context.view_layer.update()
me = bpy.data.meshes.new_from_object(co_.evaluated_get(bpy.context.evaluated_depsgraph_get()))
bpy.data.objects.remove(co_); bpy.data.curves.remove(cu)
reins = bpy.data.objects.new('SM_Outrider_Reins', me); sc.collection.objects.link(reins)
mat = bpy.data.materials.new('M_Reins_Leather'); mat.use_nodes = True
bs = mat.node_tree.nodes['Principled BSDF']; bs.inputs['Base Color'].default_value = (0.085, 0.045, 0.025, 1); bs.inputs['Roughness'].default_value = 0.65
me.materials.append(mat)
# weights by position along the rein (u: 0 = bit, 1 = fist)
allp = np.vstack(paths); allu = np.concatenate([np.linspace(0, 1, len(p)) for p in paths])
kd = KDTree(len(allp))
for i, p in enumerate(allp): kd.insert(Vector(p), i)
kd.balance()
SCHED = [(0.0, 'head'), (0.10, 'head'), (0.30, 'neck_02'), (0.48, 'neck_01'), (0.64, 'spine_02'), (0.84, 'rein_hand'), (1.0, 'rein_hand')]
vgs = {n: reins.vertex_groups.new(name=n) for n in {b for _, b in SCHED}}
for v in me.vertices:
    _, idx, _ = kd.find(v.co); u = allu[idx]
    for (ua, ba), (ub, bb) in zip(SCHED, SCHED[1:]):
        if ua <= u <= ub:
            k = (u - ua) / (ub - ua) if ub > ua else 0.0
            if ba == bb: vgs[ba].add([v.index], 1.0, 'REPLACE')
            else:
                vgs[ba].add([v.index], 1 - k, 'REPLACE'); vgs[bb].add([v.index], k, 'ADD')
            break
reins.parent = hrig; am = reins.modifiers.new('Armature', 'ARMATURE'); am.object = hrig
TA.apply_pose(rrig, {})

# ---------------- rider clips ----------------
TA.make_clip_baked(rrig, 'R_Idle', [(0, ws({}, UP)), (45, ws({'spine_02': (3, 0, 0), 'head': (-3, 0, 4), 'pelvis_loc': (0, 0, -0.006)}, UP)), (90, ws({}, UP))], base=BASE, loop=True)
rmove = []
for f in range(0, 25):
    p = f / 24; up = 0.5 - 0.5 * math.cos(4 * math.pi * (p - 0.20))
    rmove.append((f, ws({'pelvis_loc': (0, -0.01, -0.012 + 0.03 * up), 'spine_01': (8 - 3 * up, 0, 0), 'head': (-6 + 3 * up, 0, 0)},
                        {'weapon': ((0.12, -0.05 + 0.08 * up, 1), (1, 0, 0))})))
TA.make_clip_baked(rrig, 'R_Move', rmove, base=BASE, loop=True)

# AN_Outrider_Attack, couched-lance charge (blueprint): lower the lance (anticipation 1) -> couch it under the right arm,
# tip across the horse's neck -> draw the shoulder back (anticipation 2) -> drive: lean in, fist punches forward with
# the horse's lunge (impact f18-21) -> withdraw -> raise the lance back to upright. The right fist always holds the grip.
AT = lambda h, pole=None: {'L': REIN, 'R': RH(h, pole)}
lower = {'ik': AT((-0.40, -0.14, 0.97)), 'spine_01': (4, 0, 0), 'head': (-4, 0, 0)}
couch = {'ik': AT((-0.39, -0.16, 0.93), (-0.65, 0.20, 0.75)), 'spine_01': (8, 0, 0), 'spine_02': (4, 0, -6), 'head': (-8, 0, 4)}
draw = {'ik': AT((-0.40, -0.04, 0.94), (-0.65, 0.30, 0.75)), 'spine_01': (-4, 0, -10), 'spine_02': (-2, 0, -14), 'head': (0, 0, 12),
        'pelvis_loc': (0, 0.03, 0.0)}
strike = {'ik': AT((-0.37, -0.36, 0.92), (-0.65, 0.05, 0.75)), 'spine_01': (14, 0, 6), 'spine_02': (8, 0, 10), 'head': (-14, 0, -8),
          'pelvis_loc': (0, -0.06, 0.02)}
extend = dict(strike, **{'ik': AT((-0.36, -0.42, 0.91), (-0.65, 0.0, 0.75)), 'spine_01': (16, 0, 6), 'spine_02': (10, 0, 12),
                         'pelvis_loc': (0, -0.08, 0.015)})
withdraw = dict(couch, **{'ik': AT((-0.39, -0.20, 0.93), (-0.65, 0.20, 0.75))})
raise_ = {'ik': AT((-0.41, -0.12, 0.95)), 'spine_01': (3, 0, 0)}
FWD = lambda dz, dx=0.0: {'weapon': ((dx, -1, dz), (0.8, 0, 1))}   # parallel to the neck, pennant out and down
TA.make_clip_baked(rrig, 'R_Attack', [(0, ws({}, UP)), (7, ws(lower, {'weapon': ((0.0, -0.75, 0.66), (1, 0, 0.6))})),
                                      (12, ws(couch, FWD(0.05))), (15, ws(draw, FWD(0.07))), (18, ws(strike, FWD(-0.07, -0.03))),
                                      (21, ws(extend, FWD(-0.09, -0.03))), (26, ws(withdraw, FWD(0.0))),
                                      (33, ws(raise_, {'weapon': ((0.0, -0.6, 0.8), (1, 0, 0.6))})), (40, ws({}, UP))], base=BASE)

# ---------------- death ----------------
# Horse (H_Death, 60 f): hit 5, stagger 10, front knees 16, sternal 23, roll 29, impact 35, rebound 38, settle 43-60.
# Rider: jolt at the hit (5), lance released (6), pitched onto the neck as the forelegs fold (9-12), thrown forward and
# up out of the saddle (13), dives past the lowered head (17), hits the ground chest/shoulder first (21), rolls onto his
# side (26) and back (31), settles limp (36-60). From f10 on his root is driven in WORLD space (independent of the horse),
# each frame grounded so he never sinks or floats once down; hands are IK targets relative to his root.
FR = rrig.pose.bones['root']
REST_ROOT = rrig.data.bones['root'].matrix_local.copy()
PEL = Vector((sx, -0.03, 0.82))                                # rider-space pelvis centre (rotation pivot)
def pose_rider(spec, rootW=None):
    """rootW: desired WORLD matrix of the rider's pelvis frame (rotation about PEL); None = seated (follows the saddle)."""
    s = {k: v for k, v in spec.items() if k not in ('ik', 'aim')}
    TA.apply_pose(rrig, s)
    if rootW is not None:
        Mroot_world = rootW @ Matrix.Translation(-PEL)
        FR.matrix = rrig.matrix_world.inverted() @ Mroot_world @ REST_ROOT
        bpy.context.view_layer.update()
    R = FR.matrix @ REST_ROOT.inverted()
    for side, (tg, pole) in (spec.get('ik') or {}).items():
        TA.ik_arm(rrig, side, tuple(R @ Vector(tg)), tuple(R @ Vector(pole)))
    for bn, (dd, up) in (spec.get('aim') or {}).items():
        TA.aim_world(rrig, bn, R.to_3x3() @ Vector(dd), R.to_3x3() @ Vector(up))
def rider_min_z():
    return float(wverts(rider)[:, 2].min())
def armsT(lh, rh, lp=None, rp=None):
    return {'L': (lh, lp or (lh[0] + 0.3, lh[1] + 0.2, lh[2] - 0.3)), 'R': (rh, rp or (rh[0] - 0.3, rh[1] + 0.2, rh[2] - 0.3))}
seated = dict(BASE); seated.pop('ik')
LIMB = [  # (frame, limb spec in rider space; rotations about the rider armature axes)
    (0, dict(seated, ik={'L': REIN, 'R': RH(IDLE_R)})),
    (5, dict(seated, ik=armsT((0.20, -0.20, 1.12), (-0.45, -0.02, 1.05)), spine_01=(-14, 0, 0), spine_02=(-10, 0, 0), head=(-16, 0, 0))),
    (10, dict(seated, ik=armsT((0.16, -0.42, 0.95), (-0.34, -0.42, 0.95)), spine_01=(24, 0, 0), spine_02=(14, 0, 0), head=(-10, 0, 0))),
    (15, {'ik': armsT((0.22, -0.55, 1.22), (-0.40, -0.55, 1.22)), 'spine_01': (8, 0, 0), 'spine_02': (4, 0, 0), 'head': (-20, 0, 0),
          'L_thigh': (8, 8, 0), 'R_thigh': (14, -8, 0), 'L_calf': (24, 0, 0), 'R_calf': (14, 0, 0)}),
    (20, {'ik': armsT((0.25, -0.62, 0.98), (-0.42, -0.60, 0.98)), 'spine_01': (10, 0, 0), 'spine_02': (4, 0, 0), 'head': (-12, 0, 0),
          'L_thigh': (16, 10, 0), 'R_thigh': (12, -12, 0), 'L_calf': (6, 0, 0), 'R_calf': (8, 0, 0)}),
    (24, {'ik': armsT((0.34, -0.44, 1.00), (-0.48, -0.40, 0.98)), 'spine_01': (-4, 0, 0), 'head': (-18, 0, 10),
          'L_thigh': (-4, 22, 0), 'R_thigh': (2, -22, 0), 'L_calf': (14, 0, 0), 'R_calf': (24, 0, 0)}),
    (29, {'ik': armsT((0.42, -0.20, 1.02), (-0.40, -0.30, 0.86)), 'spine_01': (4, 0, -6), 'head': (0, 0, 16),
          'L_thigh': (10, 16, 0), 'R_thigh': (25, -14, 0), 'L_calf': (60, 0, 0), 'R_calf': (40, 0, 0)}),
    (34, {'ik': armsT((0.55, -0.05, 1.00), (-0.55, -0.02, 1.02)), 'spine_01': (0, 0, 0), 'head': (-6, 0, 22),
          'L_thigh': (-35, 14, 0), 'R_thigh': (14, -14, 0), 'L_calf': (75, 0, 0), 'R_calf': (14, 0, 0), 'L_foot': (-10, 0, 0)}),
    (40, {'ik': armsT((0.58, 0.02, 0.96), (-0.58, 0.04, 0.98)), 'spine_01': (0, 0, 0), 'head': (-4, 0, 30),
          'L_thigh': (-30, 12, 0), 'R_thigh': (16, -14, 0), 'L_calf': (70, 0, 0), 'R_calf': (10, 0, 0), 'L_foot': (-10, 0, 0)}),
    (60, {'ik': armsT((0.58, 0.02, 0.96), (-0.58, 0.04, 0.98)), 'spine_01': (0, 0, 0), 'head': (-4, 0, 32),
          'L_thigh': (-28, 12, 0), 'R_thigh': (16, -14, 0), 'L_calf': (68, 0, 0), 'R_calf': (10, 0, 0), 'L_foot': (-10, 0, 0)}),
]
def E(rx=0, ry=0, rz=0):
    """world orientation of the rider's pelvis frame: forward pitch rx (head toward -Y), then roll ry about world Y, yaw rz."""
    return (Matrix.Rotation(math.radians(rz), 3, 'Z') @ Matrix.Rotation(math.radians(ry), 3, 'Y') @ Matrix.Rotation(math.radians(rx), 3, 'X')).to_quaternion()
WKEYS = [  # (frame, world pelvis position (z None = grounded), world orientation)
    (10, None, None),                                   # = where the saddle has carried him (computed)
    (14, (-0.05, -0.66, 1.70), E(40)),
    (19, (-0.27, -1.52, 1.60), E(74, 0, 6)),
    (24, (-0.32, -2.12, None), E(88, 0, 8)),
    (29, (-0.34, -2.24, None), E(90, 90, 8)),
    (34, (-0.50, -2.28, None), E(90, 180, 8)),
    (39, (-0.52, -2.28, None), E(90, 180, 8)),
    (60, (-0.52, -2.28, None), E(90, 180, 8)),
]
LAND = 24
hd = bpy.data.actions['H_Death']
def horse_at(f):
    hrig.animation_data.action = hd; sc.frame_set(f); hrig.animation_data.action = None
    # keep the evaluated horse pose (pose bones keep values after unassigning the action)
def limb_at(f):
    for (fa, sa), (fb, sb) in zip(LIMB, LIMB[1:]):
        if fa <= f <= fb:
            u = (f - fa) / (fb - fa); u = u * u * (3 - 2 * u)
            return TA.blend_specs(sa, sb, u) | {'ik': TA._lerp(sa['ik'], sb['ik'], u)}
    return LIMB[-1][1]
smooth = lambda u: u * u * (3 - 2 * u)
# world pose of the pelvis frame when the override starts (f10), from the seated evaluation
horse_at(10); pose_rider(limb_at(10)); bpy.context.view_layer.update()
W10 = rrig.matrix_world @ FR.matrix @ REST_ROOT.inverted() @ Matrix.Translation(PEL)
WKEYS[0] = (10, tuple(W10.translation), W10.to_quaternion())
# lance: released at f6, falls outward (-X) and lands flat at f19, small bounce at f22
LREL, LLAND = 6, 25
LFINAL_DIR = Vector((-0.60, -1.0, 0.0)).normalized(); LGRIP = (-1.55, -0.55, 0.0)
lance_final = None
rrig.animation_data.action = None
act = bpy.data.actions.new('R_Death'); rrig.animation_data.action = None
death_log = []
frames = {}
for f in range(0, 61):
    horse_at(f)
    spec = limb_at(f)
    if f <= LREL:
        u_ = min(1.0, f / LREL); u_ = u_ * u_ * (3 - 2 * u_)            # the grip loosens: lance tips outward smoothly
        d_ = Vector(UP['weapon'][0]).lerp(Vector((-0.25, -0.15, 1)), u_)
        spec = dict(spec, aim={'weapon': (tuple(d_), (1, 0, 0))})
    if f < 10:
        pose_rider(spec)
    else:
        for (fa, pa, qa), (fb, pb_, qb) in zip(WKEYS, WKEYS[1:]):
            if fa <= f <= fb:
                u = smooth((f - fa) / (fb - fa)); break
        q = qa.slerp(qb, u)
        pa_ = Vector(pa) if pa[2] is not None else Vector((pa[0], pa[1], 0.4))
        pb2 = Vector(pb_) if pb_[2] is not None else Vector((pb_[0], pb_[1], 0.4))
        loc = pa_.lerp(pb2, u)
        if fa < LAND <= fb and f < LAND:                # falling: gravity-like ease into the ground contact
            loc.z = pa_.z + (pb2.z - pa_.z) * ((f - fa) / (fb - fa)) ** 2
        W = q.to_matrix().to_4x4(); W.translation = loc
        pose_rider(spec, W); bpy.context.view_layer.update()
        mz = rider_min_z()
        if f >= LAND or mz < 0.0:                       # on the ground: lowest point exactly on the floor
            W.translation.z -= mz; pose_rider(spec, W)
    bpy.context.view_layer.update()
    frames[f] = {b.name: (b.location.copy(), b.rotation_quaternion.copy()) for b in rrig.pose.bones}
    # lance world matrix
    pw = rrig.pose.bones['weapon']
    if f <= LREL:
        Mw = rrig.matrix_world @ pw.matrix
        if f == LREL: M_rel = Mw.copy()
    else:
        if lance_final is None:
            y = LFINAL_DIR; zup = Vector((0, 0, 1)); Zc = -y.cross(zup).normalized()   # pennant (-Z) flat on the ground, outward
            Xc = y.cross(Zc); R_ = Matrix((Xc, y, Zc)).transposed()
            grip = Vector(LGRIP)
            Mf = R_.to_4x4(); Mf.translation = grip
            pw.matrix = rrig.matrix_world.inverted() @ Mf; bpy.context.view_layer.update()
            grip.z -= float(wverts(lance)[:, 2].min()); Mf.translation = grip
            lance_final = Mf
        u = min(1.0, (f - LREL) / (LLAND - LREL))
        qL = M_rel.to_quaternion().slerp(lance_final.to_quaternion(), u * u)
        tL = M_rel.translation.lerp(lance_final.translation, u)
        tL.z = M_rel.translation.z + (lance_final.translation.z - M_rel.translation.z) * u * u
        if LLAND < f <= LLAND + 6:                       # little bounce
            tL.z += 0.035 * math.sin(math.pi * (f - LLAND) / 6)
        Mw = qL.to_matrix().to_4x4(); Mw.translation = tL
        pw.matrix = rrig.matrix_world.inverted() @ Mw; bpy.context.view_layer.update()
        lz = float(wverts(lance)[:, 2].min())
        if lz < 0:
            Mw.translation.z -= lz; pw.matrix = rrig.matrix_world.inverted() @ Mw; bpy.context.view_layer.update()
    frames[f]['weapon'] = (pw.location.copy(), pw.rotation_quaternion.copy())
    death_log.append((f, round(rider_min_z(), 3), round(float(wverts(lance)[:, 2].min()), 3)))
# write the R_Death keys
rrig.animation_data.action = act
TA._LASTQ.clear()
for f in range(0, 61):
    for bn, (l, q) in frames[f].items():
        pb = rrig.pose.bones[bn]; pb.rotation_mode = 'QUATERNION'; pb.location = l; pb.rotation_quaternion = q
    TA.key_all(rrig, f)
for fc in TA._fcurves(act):
    for kp in fc.keyframe_points: kp.interpolation = 'LINEAR'
act.use_fake_user = True; act.frame_range = (0, 60); act.use_frame_range = True
rrig.animation_data.action = None

# reins: rein_hand is baked every frame onto the rider's left fist in the live clips (the IK hand drifts a few cm when
# the torso leans); in the death it follows the fist until the hit (f6), slips out and drops onto the withers (f14)
crest = Vector((0.0, -0.42, 1.60))
Bm = hrig.data.bones['rein_hand'].matrix_local
def fist_in_horse():
    pbL = rrig.pose.bones['L_hand']
    fw = rrig.matrix_world @ (pbL.matrix @ rrig.data.bones['L_hand'].matrix_local.inverted() @ fL)
    return hrig.matrix_world.inverted() @ fw
for nm in ('Idle', 'Move', 'Attack', 'Death'):
    ha = bpy.data.actions['H_' + nm]; ra = bpy.data.actions['R_' + nm]
    f0, f1 = [int(x) for x in ra.frame_range]
    locs = {}
    for f in range(f0, f1 + 1):
        hrig.animation_data.action = ha; rrig.animation_data.action = ra; sc.frame_set(f)
        # rein_hand's parent (saddle) pose at this frame -> local offset that puts the bone head on the fist
        par = hrig.pose.bones['saddle'].matrix @ hrig.data.bones['saddle'].matrix_local.inverted()
        if nm == 'Death' and f > 6:
            u = min(1.0, (f - 6) / 8.0); u = u * u * (3 - 2 * u)
            tgt_rest = locs_rest6.lerp(crest, u)
            locs[f] = Bm.to_3x3().inverted() @ (tgt_rest - Bm.translation)
        else:
            tgt = fist_in_horse(); tgt_rest = par.inverted() @ tgt
            if nm == 'Death' and f == 6: locs_rest6 = tgt_rest.copy()
            locs[f] = Bm.to_3x3().inverted() @ (tgt_rest - Bm.translation)
    rrig.animation_data.action = None; hrig.animation_data.action = ha
    pb = hrig.pose.bones['rein_hand']; pb.rotation_mode = 'QUATERNION'
    for f, l in locs.items():
        pb.location = l; pb.rotation_quaternion = Quaternion()
        pb.keyframe_insert('location', frame=f); pb.keyframe_insert('rotation_quaternion', frame=f)
    for fc in TA._fcurves(ha):
        if 'rein_hand' in fc.data_path:
            for kp in fc.keyframe_points: kp.interpolation = 'LINEAR'
hrig.animation_data.action = None

# ---------------- QC ----------------
def kd_of(P_):
    k = KDTree(len(P_))
    for i, p in enumerate(P_): k.insert(Vector(p), i)
    k.balance(); return k
rider_hand_mask = None
gis = [rider.vertex_groups[n].index for n in ('R_hand', 'R_forearm', 'L_hand')]
rider_hand_mask = np.array([any(g.group in gis and g.weight > 0.3 for g in v.groups) for v in rider.data.vertices])
qc = {}
for clip in ('Idle', 'Move', 'Attack', 'Death'):
    ha = bpy.data.actions['H_' + clip]; ra = bpy.data.actions['R_' + clip]
    hrig.animation_data.action = ha; rrig.animation_data.action = ra
    f0, f1 = [int(x) for x in ra.frame_range]
    worst = {'lance_horse_cm': 99.0, 'lance_body_cm': 99.0, 'rider_horse_inside': 0, 'rein_fist_cm': 0.0, 'fist_grip_cm': 0.0}
    for f in range(f0, f1 + 1, 2):
        sc.frame_set(f); bpy.context.view_layer.update()
        H_ = wverts(horse); L_ = wverts(lance); R_ = wverts(rider)
        kh = kd_of(H_[::3])
        sub = L_[::4]
        dl = min(kh.find(Vector(p))[2] for p in sub)
        body = R_[~rider_hand_mask][::3]; kb = kd_of(body)
        db = min(kb.find(Vector(p))[2] for p in sub)
        if not (clip == 'Death' and f > LREL):
            worst['lance_horse_cm'] = min(worst['lance_horse_cm'], round(dl * 100, 1))
            worst['lance_body_cm'] = min(worst['lance_body_cm'], round(db * 100, 1))
        if clip != 'Death' or f <= 6:
            pbL = rrig.pose.bones['L_hand']
            fw = rrig.matrix_world @ (pbL.matrix @ rrig.data.bones['L_hand'].matrix_local.inverted() @ fL)
            rw = hrig.matrix_world @ hrig.pose.bones['rein_hand'].matrix.translation
            worst['rein_fist_cm'] = max(worst['rein_fist_cm'], round((fw - rw).length * 100, 1))
        if clip != 'Death' or f <= LREL:
            pbR = rrig.pose.bones['R_hand']
            fw = rrig.matrix_world @ (pbR.matrix @ rrig.data.bones['R_hand'].matrix_local.inverted() @ fR)
            gw = rrig.matrix_world @ rrig.pose.bones['weapon'].matrix.translation
            worst['fist_grip_cm'] = max(worst['fist_grip_cm'], round((fw - gw).length * 100, 1))
    qc[clip] = worst
# rider vs horse interpenetration during the fall (rider verts closer than 2 cm to horse verts), per frame
pen = []
hrig.animation_data.action = hd; rrig.animation_data.action = bpy.data.actions['R_Death']
for f in range(8, 61, 2):
    sc.frame_set(f); kh = kd_of(wverts(horse)[::2]); R_ = wverts(rider)[::3]
    n = sum(1 for p in R_ if kh.find(Vector(p))[2] < 0.02)
    if n: pen.append((f, n))
qc['death_rider_touching_horse'] = pen
ld = []
for f in range(LLAND, 61, 4):
    sc.frame_set(f); kh = kd_of(wverts(horse)[::2]); ld.append((f, round(min(kh.find(Vector(p))[2] for p in wverts(lance)[::4]) * 100, 1)))
qc['death_lance_horse_cm'] = ld
qc['death_minz'] = death_log
hrig.animation_data.action = None; rrig.animation_data.action = None

# ---------------- NLA: one track per clip name on both rigs -> merged glTF animations ----------------
for rig_, prefix in ((hrig, 'H_'), (rrig, 'R_')):
    rig_.animation_data_create()
    for tr in list(rig_.animation_data.nla_tracks): rig_.animation_data.nla_tracks.remove(tr)
    for clip in ('Idle', 'Move', 'Attack', 'Death'):
        act_ = bpy.data.actions[prefix + clip]
        tr = rig_.animation_data.nla_tracks.new(); tr.name = 'AN_Outrider_' + clip
        st = tr.strips.new('AN_Outrider_' + clip, int(act_.frame_range[0]), act_); st.name = 'AN_Outrider_' + clip
    rig_.animation_data.action = None
TA.apply_pose(rrig, {}); TA.apply_pose(hrig, {})
os.makedirs(f'{A}/blend', exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{A}/blend/outrider_anim.blend', compress=True)
bpy.ops.object.select_all(action='DESELECT')
for o in (hrig, horse, rrig, rider, lance, reins): o.select_set(True)
glb = f'{A}/Outrider_anim.glb'
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=True,
                          export_animation_mode='NLA_TRACKS', export_force_sampling=True)
res = {'feet_on_treads': _ft, 'unweighted_rider': unweighted, 'lance_len': round(LANCE_LEN, 2), 'glb_mb': round(os.path.getsize(glb) / 1e6, 2), 'qc': qc}
print('OUTRIDER', json.dumps(res))
# --- diagnostic: which rider bones touch the horse during the fall
if os.environ.get('DIAG'):
    vg = {g.index: g.name for g in rider.vertex_groups}
    dom = [vg[max(v.groups, key=lambda g: g.weight).group] if v.groups else '-' for v in rider.data.vertices]
    hrig.animation_data.action = None; rrig.animation_data.action = None
    for tr in rrig.animation_data.nla_tracks: tr.mute = True
    for tr in hrig.animation_data.nla_tracks: tr.mute = True
    hrig.animation_data.action = hd; rrig.animation_data.action = bpy.data.actions['R_Death']
    hv = {g.index: g.name for g in horse.vertex_groups}
    hdom = [hv[max(v.groups, key=lambda g: g.weight).group] if v.groups else '-' for v in horse.data.vertices]
    for f in range(12, 26, 2):
        sc.frame_set(f); H_ = wverts(horse); kh = kd_of(H_); R_ = wverts(rider)
        hits = {}
        for i in range(0, len(R_), 2):
            dd, j = kh.find(Vector(R_[i]))[2], kh.find(Vector(R_[i]))[1]
            if dd < 0.02: hits[(dom[i], hdom[j])] = hits.get((dom[i], hdom[j]), 0) + 1
        print('DIAG', f, sorted(hits.items(), key=lambda kv: -kv[1])[:5])
if os.environ.get('DIAG2'):
    vg = {g.index: g.name for g in rider.vertex_groups}
    dom = [vg[max(v.groups, key=lambda g: g.weight).group] if v.groups else '-' for v in rider.data.vertices]
    hv = {g.index: g.name for g in horse.vertex_groups}
    hdom = [hv[max(v.groups, key=lambda g: g.weight).group] if v.groups else '-' for v in horse.data.vertices]
    Bw = rrig.data.bones['weapon'].matrix_local; Lrest = np.array([list(Bw.inverted() @ v.co) for v in lance.data.vertices])
    tl = Lrest[:, 1]
    for t_ in rrig.animation_data.nla_tracks: t_.mute = True
    for t_ in hrig.animation_data.nla_tracks: t_.mute = True
    for clip, fr in (('Idle', [0, 44]), ('Move', [0, 6, 12, 18]), ('Attack', [0, 7, 12, 15, 18, 21, 26, 33])):
        hrig.animation_data.action = bpy.data.actions['H_' + clip]; rrig.animation_data.action = bpy.data.actions['R_' + clip]
        for f in fr:
            sc.frame_set(f); H_ = wverts(horse); R_ = wverts(rider); L_ = wverts(lance)
            kh = kd_of(H_); kr = kd_of(R_)
            hh = {}; rr = {}
            for i in range(0, len(L_), 2):
                d1, j1 = kh.find(Vector(L_[i]))[2], kh.find(Vector(L_[i]))[1]
                if d1 < 0.02: k = (round(float(tl[i]), 1), hdom[j1]); hh[k] = hh.get(k, 0) + 1
                d2, j2 = kr.find(Vector(L_[i]))[2], kr.find(Vector(L_[i]))[1]
                if d2 < 0.02 and dom[j2] not in ('R_hand', 'R_forearm'): k = (round(float(tl[i]), 1), dom[j2]); rr[k] = rr.get(k, 0) + 1
            print('DIAG2', clip, f, 'horse', sorted(hh.items(), key=lambda kv: -kv[1])[:4], 'rider', sorted(rr.items(), key=lambda kv: -kv[1])[:4])
