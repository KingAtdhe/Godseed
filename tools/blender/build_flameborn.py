"""Flameborn (v2, hero) on the shared troop pipeline: humanoid rig from the old measured landmarks (knee on the real bend
line), rigid helm on the head, greatsword on a `weapon` bone that is driven per frame between two states:
  back : rides on spine_03 exactly where the concept sheet carries it (handle over the right shoulder)
  hand : two-handed grip - right fist just under the guard, left fist on the handle below it (both arms IK-solved
         to the sword, fists turned so the handle runs through them)
Clips (30 fps, in place): AN_Flameborn_Idle, _Walk (sword on back), _Draw, _CombatIdle, _Attack, _Sheathe (sword in
hand), _Cast, _Death (sword on back). STANCE blueprint: docs/blueprints/flameborn.md.
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix, Quaternion
import humanoid_rig as HR
import troop_anim as TA
import locomotion as LOC

A = '/home/claude/godseed/art/flameborn'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = 30
def imp(p):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=p)
    return [o for o in bpy.data.objects if o not in before and o.type == 'MESH'][0]
body = imp(f'{A}/SM_Flameborn.glb'); helm = imp(f'{A}/SM_Flameborn_Helm.glb'); sword = imp(f'{A}/SM_Flameborn_Greatsword.glb')
for o in (body, helm, sword):
    o.parent = None; o.name = {body: 'SM_Flameborn', helm: 'SM_Flameborn_Helm', sword: 'SM_Flameborn_Greatsword'}[o]
bpy.context.view_layer.update()

# ---------------- landmarks (the v1 rig was measured on this mesh; knee checked to sit 4 cm forward of the hip-ankle
# line, i.e. it bends the real way) ----------------
OLD = {'L_clavicle': ((0.05, 0.02, 1.76), (0.28, 0.04, 1.74)), 'L_upperarm': ((0.29, 0.04, 1.73), (0.405, 0.05, 1.39)),
       'L_forearm': ((0.405, 0.05, 1.39), (0.45, -0.02, 1.13)), 'L_hand': ((0.45, -0.02, 1.13), (0.46, -0.06, 0.94)),
       'L_thigh': ((0.14, 0.0, 0.97), (0.19, -0.015, 0.56)), 'L_calf': ((0.19, -0.015, 0.56), (0.26, 0.05, 0.13)),
       'L_foot': ((0.26, 0.05, 0.13), (0.28, -0.1, 0.04)), 'L_toe': ((0.28, -0.1, 0.04), (0.285, -0.19, 0.03))}
def mir(p): return np.array([-p[0], p[1], p[2]])
LM = {'H': 2.12, 'spine_y': 0.01, 'spine_x': 0.0, 'pelvis_z': 0.98, 'neck_z': 1.80, 'arm_z': 1.73}
for s, f in (('L', np.array), ('R', mir)):
    LM[f'{s}_clav'] = f(OLD['L_clavicle'][0]); LM[f'{s}_shoulder'] = f(OLD['L_upperarm'][0]); LM[f'{s}_elbow'] = f(OLD['L_forearm'][0])
    LM[f'{s}_wrist'] = f(OLD['L_hand'][0]); LM[f'{s}_handtip'] = f(OLD['L_hand'][1])
    LM[f'{s}_hip'] = f(OLD['L_thigh'][0]); LM[f'{s}_knee'] = f(OLD['L_calf'][0]); LM[f'{s}_ankle'] = f(OLD['L_foot'][0])
    LM[f'{s}_ball'] = f(OLD['L_toe'][0]); LM[f'{s}_toe'] = f(OLD['L_toe'][1])
LM['crotch_w'] = 0.8               # the tabard between the legs follows the pelvis, the armoured thighs keep their shape
rig, _, unweighted = HR.build(body, 'Flameborn', props={'weapon': 1}, lm=LM, voxel=0.018)
# bone heat cannot solve this heavy layered armour (Blender: 'failed to find solution'), so take the v1 weights - made
# on this exact mesh for the same bone layout - and run the v2 clean-up passes on them
with bpy.data.libraries.load(f'{A}/blend/flameborn_game_anim.blend') as (src, dst):
    dst.objects = ['SM_Char_Flameborn']
old = dst.objects[0]; sc.collection.objects.link(old); old.parent = None; old.modifiers.clear()
old.matrix_world = Matrix.Identity(4)
for g in list(body.vertex_groups): body.vertex_groups.remove(g)
for g in old.vertex_groups:
    if g.name not in body.vertex_groups: body.vertex_groups.new(name=g.name)
bpy.ops.object.select_all(action='DESELECT'); body.select_set(True); bpy.context.view_layer.objects.active = body
dt = body.modifiers.new('dt', 'DATA_TRANSFER'); dt.object = old; dt.use_vert_data = True; dt.data_types_verts = {'VGROUP_WEIGHTS'}
dt.vert_mapping = 'NEAREST'; dt.layers_vgroup_select_src = 'ALL'; dt.layers_vgroup_select_dst = 'NAME'
bpy.ops.object.modifier_apply(modifier='dt'); bpy.data.objects.remove(old, do_unlink=True)
for o in [o for o in bpy.data.objects if o not in (body, helm, sword, rig)]: bpy.data.objects.remove(o, do_unlink=True)
for a_ in list(bpy.data.actions): bpy.data.actions.remove(a_)          # v1 clips came along with the library load
for ar in [ar for ar in bpy.data.armatures if ar != rig.data]: bpy.data.armatures.remove(ar)
if 'weapon' in body.vertex_groups: body.vertex_groups.remove(body.vertex_groups['weapon'])
HR.fix_humanoid_weights(body, LM)
unweighted = sum(1 for v in body.data.vertices if not any(g.weight > 1e-4 for g in v.groups))
knees = HR.sharpen_knees(body, LM, band=0.04)
HR.unify_seam_weights(body)

# fists (modelled closed): centre of each fist = grip point
def fist(side):
    gi = body.vertex_groups[f'{side}_hand'].index
    P = [v.co for v in body.data.vertices if any(g.group == gi and g.weight > 0.6 for g in v.groups)]
    return sum(P, Vector()) / len(P)
FIST = {'L': fist('L'), 'R': fist('R')}
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
eb = rig.data.edit_bones['weapon']; eb.head = FIST['R']; eb.tail = FIST['R'] + Vector((0, 0, 0.25))
bpy.ops.object.mode_set(mode='OBJECT')

# ---------------- helm: rigid on the head; fire-crown socket on top of it ----------------
HR.attach_rigid(helm, rig, 'head', Matrix.Identity(4))
fx = bpy.data.objects.new('FX_FireCrown', None); sc.collection.objects.link(fx); fx.empty_display_size = 0.1
fx.parent = rig; fx.parent_type = 'BONE'; fx.parent_bone = 'head'
fx.matrix_world = Matrix.Translation((0.0, 0.02, float(np.array([list(v.co) for v in helm.data.vertices])[:, 2].max()) - 0.03))

# ---------------- greatsword: local frame Y = pommel -> tip, Z = edge, origin = right-hand grip ----------------
SC = np.array([list(v.co) for v in sword.data.vertices])
mu = SC.mean(0); _, _, vt = np.linalg.svd(SC - mu, full_matrices=False); ax = vt[0]
t = (SC - mu) @ ax
if SC[np.argmax(t), 2] > SC[np.argmin(t), 2]: ax = -ax          # pommel is the high end on the back, tip the low end
t = (SC - mu) @ ax; pommel = mu + ax * t.min(); LEN = float(t.max() - t.min())
GRIP_R, GRIP_L = 0.245, 0.125                    # m from the pommel: right fist under the guard, left fist below it
edge = vt[1] - ax * (vt[1] @ ax); edge /= np.linalg.norm(edge)
Y = Vector(ax.tolist()); Z = Vector(edge.tolist()); X = Y.cross(Z)
W_BACK = Matrix((X, Y, Z)).transposed().to_4x4(); W_BACK.translation = Vector((pommel + ax * GRIP_R).tolist())
# snug on the back: push the sword toward the armour until it is 1 cm off the nearest body surface (v1 hung it ~6 cm off)
from mathutils.kdtree import KDTree
_BV = np.array([list(v.co) for v in body.data.vertices]); _kd = KDTree(len(_BV))
for i, p_ in enumerate(_BV): _kd.insert(Vector(p_), i)
_kd.balance()
def _gap(dy): return min(_kd.find(Vector((p_[0], p_[1] - dy, p_[2])))[2] for p_ in SC[::3])
_s = 0.0
for _ in range(30):
    if _gap(_s + 0.004) < 0.010: break
    _s += 0.004
W_BACK.translation.y -= _s; SC[:, 1] -= _s
sword.data.transform(Matrix.Translation((0, -_s, 0)))
SNUG_CM = round(_s * 100, 1)
sword.data.transform(W_BACK.inverted()); sword.data.update()
HR.attach_rigid(sword, rig, 'weapon', rig.data.bones['weapon'].matrix_local)
SP3 = rig.data.bones['spine_03'].matrix_local

# ---------------- STANCE blueprint ----------------
# Arms: from the A-pose, hang relaxed by the thighs (upper arms in, a soft elbow, fists beside the thighs).
BASE = {'L_upperarm': (0, 18, 2), 'R_upperarm': (0, -18, -2), 'L_forearm': (-10, 0, -6), 'R_forearm': (-10, 0, 6)}
RFEET = LOC.rest_feet(rig)
def legs(ly=0.0, lz=0.0, lp=0.0, ry=0.0, rz=0.0, rp=0.0, lx=0.0, rx=0.0, lyaw=6, ryaw=10):
    return {'L': LOC.leg(rig, 'L', tuple(LOC.rolled(rig, 'L', lx, ly, lz, lp)), lp, lyaw),
            'R': LOC.leg(rig, 'R', tuple(LOC.rolled(rig, 'R', rx, ry, rz, rp)), rp, ryaw)}
ARMKEYS = ('rfist', 'lfist', 'sdir', 'sup', 'held', 'lgrip', 'reach', 'slide')
def strip(sp): return {k: v for k, v in sp.items() if k not in ARMKEYS}
def knee_bend(spec):
    TA.apply_pose(rig, strip(spec), BASE); out = []
    for s_ in 'LR':
        th = rig.pose.bones[s_ + '_thigh']; ca = rig.pose.bones[s_ + '_calf']
        out.append(math.degrees(math.acos(max(-1, min(1, (th.tail - th.head).normalized().dot((ca.tail - ca.head).normalized()))))))
    return out
REST_BEND = [math.degrees(math.acos(max(-1, min(1, (rig.data.bones[s_ + '_thigh'].tail_local - rig.data.bones[s_ + '_thigh'].head_local).normalized()
             .dot((rig.data.bones[s_ + '_calf'].tail_local - rig.data.bones[s_ + '_calf'].head_local).normalized()))))) for s_ in 'LR']
def fit(spec, extra):
    """pelvis height so the most-bent knee is `extra` deg past its modelled bend, and no knee straighter than modelled"""
    x, y, z0 = spec.get('pelvis_loc', (0, 0, 0)); lo, hi = z0 - 0.25, z0 + 0.05
    for _ in range(20):
        m = (lo + hi) / 2; kb = knee_bend(dict(spec, pelvis_loc=(x, y, m)))
        if max(kb[0] - REST_BEND[0], kb[1] - REST_BEND[1]) > extra: lo = m
        else: hi = m
    TA.apply_pose(rig, {}); return dict(spec, pelvis_loc=(x, y, hi))
# Idle: a towering god at ease - feet under the hips, left foot a little ahead, toes out, chest high, shoulders back,
# chin slightly down, fists loose beside the thighs. Weight 50/50.
IDLE = fit({'legs': legs(ly=-0.04, ry=0.03), 'pelvis_loc': (0.0, 0.0, -0.01), 'pelvis': (0, 0, -4), 'spine_01': (-1, 0, 2),
            'spine_02': (-2, 0, 1), 'spine_03': (-2, 0, 1), 'neck': (3, 0, 0), 'head': (3, 0, 0)}, 6)
# Combat guard: wide braced stance, left foot forward and pointing at the enemy, right foot back and turned out, knees
# bent, hips turned a little right, chest squared, greatsword two-handed in front, tip up at the enemy's head height.
GUARD_LEGS = dict(ly=-0.20, lx=0.04, ry=0.18, rx=-0.04, lyaw=4, ryaw=32)
GUARD = fit({'legs': legs(**GUARD_LEGS), 'pelvis_loc': (0.0, 0.0, -0.05), 'pelvis': (0, 0, -12), 'spine_01': (4, 0, 4),
             'spine_02': (3, 0, 5), 'spine_03': (2, 0, 3), 'neck': (2, 0, 0), 'head': (2, 0, 0)}, 24)

# ---------------- per-frame solver for arms + sword ----------------
def solve_fist(side, target, pole, hole_dir=None, k_align=1.0):
    """IK the arm so the fist centre lands on `target`; optionally turn the fist so its grip hole (rest: the forward
    axis of a fist hanging at the side) runs along `hole_dir`."""
    tg = Vector(target)
    hb = rig.data.bones[f'{side}_hand']; hole_rest = hb.matrix_local.to_3x3().inverted() @ Vector((0, -1, 0))
    for _ in range(8):
        pb = rig.pose.bones[f'{side}_hand']; pb.rotation_quaternion = Quaternion(); bpy.context.view_layer.update()   # fresh wrist each pass
        TA.ik_arm(rig, side, tuple(tg), pole)
        pb = rig.pose.bones[f'{side}_hand']
        if hole_dir is not None and k_align > 0:
            R = pb.matrix.to_3x3(); cur = (R @ hole_rest).normalized()
            q = cur.rotation_difference(Vector(hole_dir).normalized())
            cap = math.radians(40)                              # a wrist turns ~40 deg; the rest is done by the elbow/pole
            if q.angle > cap: q = Quaternion().slerp(q, cap / q.angle)
            q = Quaternion().slerp(q, k_align)
            M = (q.to_matrix() @ R).to_4x4(); M.translation = pb.matrix.translation; pb.matrix = TA.clean(M); bpy.context.view_layer.update()
        f_ = pb.matrix @ hb.matrix_local.inverted() @ FIST[side]
        err = Vector(target) - f_
        if err.length < 0.004: break
        tg = tg + err
def pole_for(side, fist_p):
    # elbow aims out to its own side (and a little back/down) from the shoulder-fist midpoint: stable at any fist height
    # (the v2 first pass hung the pole off the fist, so the elbow flipped as the fist passed over the head)
    sg = 1 if side == 'L' else -1
    sh = rig.pose.bones[f'{side}_upperarm'].head; m = (sh + Vector(fist_p)) / 2
    return (m.x + sg * 0.60, m.y + 0.20, m.z - 0.20)
def back_matrix(slide=0.0):
    M = rig.pose.bones['spine_03'].matrix @ SP3.inverted() @ W_BACK
    if slide: M = M.copy(); M.translation = M.translation - M.to_3x3().col[1].normalized() * slide   # pulled up out of the strap
    return M
def sword_held_matrix(sdir, sup):
    w = rig.pose.bones['weapon']; y = Vector(sdir).normalized(); x = y.cross(Vector(sup)).normalized(); z = x.cross(y)
    M = Matrix((x, y, z)).transposed().to_4x4(); M.translation = w.matrix.translation.copy(); return M
def blend_m(Ma, Mb, u):
    q = Ma.to_quaternion().slerp(Mb.to_quaternion(), u); M = q.to_matrix().to_4x4(); M.translation = Ma.translation.lerp(Mb.translation, u)
    return M
def pose_frame(spec):
    body_spec = {k: v for k, v in spec.items() if k not in ARMKEYS}
    TA.apply_pose(rig, body_spec, BASE)
    held = spec.get('held', 0.0); lgrip = spec.get('lgrip', 0.0); reach = spec.get('reach', 0.0)
    Wb = back_matrix(spec.get('slide', 0.0))
    if 'rfist' in spec:                                       # right fist placed (IK); grip hole along the sword when held
        rf = Vector(spec['rfist'])
        if reach > 0:                                         # reaching for the handle on the back
            gb = Wb.translation; rf = rf.lerp(gb, reach)
        sdir = Vector(spec.get('sdir', (0, -1, 0)))
        hole = sdir.lerp(Wb.to_3x3().col[1], 1 - held) if (held > 0 or reach > 0) else None
        solve_fist('R', tuple(rf), pole_for('R', rf), hole, min(1.0, held + reach))
    w = rig.pose.bones['weapon']
    if held <= 0:
        M = Wb
    else:
        Mh = sword_held_matrix(spec.get('sdir', (0, -1, 0)), spec.get('sup', (0, 0, 1)))
        M = Mh if held >= 1 else blend_m(Wb, Mh, held * held * (3 - 2 * held))
    w.matrix = TA.clean(M); bpy.context.view_layer.update()
    if lgrip > 0 or 'lfist' in spec:                          # left fist on the handle below the right one
        Mw = w.matrix; gl = Mw.translation - Mw.to_3x3().col[1].normalized() * (GRIP_R - GRIP_L)
        free = Vector(spec['lfist']) if 'lfist' in spec else Vector(fist_now('L'))   # where the free left fist is now
        lf = free.lerp(gl, lgrip)                                                     # eases onto the handle
        solve_fist('L', tuple(lf), pole_for('L', lf), Mw.to_3x3().col[1] if lgrip > 0.5 else None, lgrip)
def fist_now(side):
    hb = rig.data.bones[f'{side}_hand']; return tuple(rig.pose.bones[f'{side}_hand'].matrix @ hb.matrix_local.inverted() @ FIST[side])

def bake(name, keys, loop=False):
    act = bpy.data.actions.new(name); rig.animation_data_create(); rig.animation_data.action = act
    for k in [k for k in TA._LASTQ if k[0] == rig.name]: del TA._LASTQ[k]
    rot = set()
    for _, sp in keys: rot |= {k for k in sp if k not in ('pelvis_loc', 'legs', 'aim', 'ik', 'align') + ARMKEYS and not k.endswith('@loc')}
    for i in range(len(keys) - 1):
        (fa, sa), (fb, sb) = keys[i], keys[i + 1]
        A_ = dict(sa); B_ = dict(sb)
        for k in rot: A_.setdefault(k, (0, 0, 0)); B_.setdefault(k, (0, 0, 0))
        for k in ('held', 'lgrip', 'reach', 'slide'): A_.setdefault(k, 0.0); B_.setdefault(k, 0.0)
        last = i == len(keys) - 2
        for f in range(fa, fb + (1 if last else 0)):
            u = (f - fa) / (fb - fa); u = u * u * (3 - 2 * u)
            sp = TA._lerp(A_, B_, u)
            if 'sdir' in sp: sp['sdir'] = tuple(Vector(sp['sdir']).normalized())
            pose_frame(sp); TA.key_all(rig, f)
    for fc in TA._fcurves(act):
        for kp in fc.keyframe_points: kp.interpolation = 'LINEAR'
    act.use_fake_user = True; act.frame_range = (keys[0][0], keys[-1][0]); act.use_frame_range = True
    if loop: act.use_cyclic = True
    rig.animation_data.action = None
    return act

# resting fist positions (idle pose) = where the IK-driven clips start/end so FK idle and IK clips meet exactly
TA.apply_pose(rig, IDLE, BASE); IDLE_RF = fist_now('R'); IDLE_LF = fist_now('L'); TA.apply_pose(rig, {})

# ---------------- AN_Flameborn_Idle (96 f loop): slow heavy breathing, shoulders rise, a slow look around ----------------
keys = []
for f in range(0, 97, 8):
    p = f / 96; b = math.sin(2 * math.pi * 2 * p); look = math.sin(2 * math.pi * p)
    keys.append((f, dict(IDLE, pelvis_loc=(0.006 * look, 0.0, IDLE['pelvis_loc'][2] - 0.004 * (0.5 + 0.5 * b)),
                        spine_02=(-2 - 1.2 * b, 0, 1), spine_03=(-2 - 1.0 * b, 0, 1 + 2 * look), head=(3 + 1.5 * b, 0, 8 * look),
                        L_clavicle=(0, 0, 1.5 * b), R_clavicle=(0, 0, -1.5 * b), held=0.0)))
bake('AN_Flameborn_Idle', keys, loop=True)

# ---------------- AN_Flameborn_Walk: heavy, deliberate (36 f, 0.56 m steps = 0.93 m/s), sword on back ----------------
wk, winfo = LOC.walk_keys(rig, frames=36, stride=0.56, lift=0.08, bob=0.022, sway=0.02, arm_swing=12, toe_out=8,
                          extra=lambda p: {'spine_01': (3, 0, 0), 'head': (2, 0, 0)})
wk = [(f, dict(sp, held=0.0)) for f, sp in wk]
bake('AN_Flameborn_Walk', wk, loop=True)

# ---------------- sword-in-hand poses ----------------
G_RF = (0.04, -0.40, 1.26); G_DIR = (0.10, -0.55, 0.83); G_UP = (0, -0.8, -0.5)   # guard: tip up at head height
def guard(**kw):
    s_ = dict(GUARD, rfist=G_RF, sdir=G_DIR, sup=G_UP, held=1.0, lgrip=1.0); s_.update(kw); return s_

# AN_Flameborn_Draw (26 f): right hand reaches over the right shoulder (anticipation: shoulder rolls back), grips,
# pulls the blade up out of the strap, swings it over the head, left hand joins, settles into the guard
d0 = dict(IDLE, rfist=IDLE_RF, held=0.0)
d_reach = dict(IDLE, rfist=(-0.22, 0.10, 1.86), reach=1.0, held=0.0, spine_03=(-6, 0, -8), head=(0, 0, -10), R_clavicle=(0, 0, 8))
d_pull = dict(IDLE, rfist=(-0.30, 0.02, 2.12), reach=0.0, held=1.0, sdir=(0.35, 0.45, 0.82), sup=(1, 0, 0), spine_03=(-8, 0, -6), head=(-4, 0, -6))
d_over = dict(fit(dict(IDLE, legs=legs(**{k: v * 0.6 if isinstance(v, float) else v for k, v in GUARD_LEGS.items()})), 14),
              rfist=(0.0, -0.14, 2.12), held=1.0, sdir=(0.05, -0.30, 0.95), sup=(0, -1, 0), lgrip=0.6, spine_03=(-4, 0, 0))
d_slide = dict(d_reach, slide=0.48, spine_03=(-8, 0, -6), head=(-2, 0, -8))      # pulls the blade straight up out of the strap
d_behind = dict(IDLE, rfist=(-0.30, 0.08, 2.02), held=1.0, sdir=(0.25, 0.92, -0.15), sup=(1, 0, 0.2), spine_03=(-8, 0, -8), head=(-4, 0, -8))
bake('AN_Flameborn_Draw', [(0, d0), (9, d_reach), (11, d_reach), (16, d_slide), (21, d_behind), (25, d_pull), (29, d_over), (34, guard())])

# AN_Flameborn_CombatIdle (60 f loop): breathing in the guard, the blade tip drawing a slow small circle
keys = []
for f in range(0, 61, 6):
    p = f / 60; b = math.sin(2 * math.pi * p); c = math.cos(2 * math.pi * p)
    keys.append((f, guard(pelvis_loc=(GUARD['pelvis_loc'][0], 0.0, GUARD['pelvis_loc'][2] - 0.006 * (0.5 + 0.5 * b)),
                          spine_03=(2 - 1.5 * b, 0, 3), rfist=(G_RF[0] + 0.01 * c, G_RF[1], G_RF[2] + 0.012 * b),
                          sdir=(G_DIR[0] + 0.04 * c, G_DIR[1], G_DIR[2] + 0.03 * b))))
bake('AN_Flameborn_CombatIdle', keys, loop=True)

# AN_Flameborn_Attack (44 f): weight back + sword raised behind the head (anticipation, 10 f) -> hold -> front foot
# drives forward, hips then chest then arms: two-handed overhead chop down to knee height (4 f action) -> impact
# overshoot -> hold -> recover the blade to the guard while the front foot steps back
windup = fit(dict(GUARD, legs=legs(**dict(GUARD_LEGS, ly=-0.17)), pelvis_loc=(0.0, 0.05, -0.04), pelvis=(0, 0, -16),
                  spine_01=(-6, 0, -4), spine_02=(-6, 0, -6), spine_03=(-4, 0, -4), head=(4, 0, 2)), 22)
windup.update(rfist=(0.02, 0.08, 2.08), sdir=(0.08, 0.80, -0.30), sup=(0, 0.4, 1.0), held=1.0, lgrip=1.0)
strike_legs = legs(**dict(GUARD_LEGS, ly=-0.38, lp=0, rp=-18))
strike = fit({'legs': strike_legs, 'pelvis_loc': (0.0, -0.14, -0.10), 'pelvis': (0, 0, -2), 'spine_01': (12, 0, 4),
              'spine_02': (14, 0, 4), 'spine_03': (8, 0, 2), 'neck': (-4, 0, 0), 'head': (-6, 0, 0)}, 34)
strike.update(rfist=(0.04, -0.58, 1.06), sdir=(0.05, -0.55, -0.83), sup=(0, -0.83, 0.55), held=1.0, lgrip=1.0)
over = dict(strike, spine_02=(18, 0, 4), rfist=(0.04, -0.58, 0.99), sdir=(0.05, -0.42, -0.90))
recov = fit(dict(GUARD, legs=legs(**dict(GUARD_LEGS, ly=-0.30, lz=0.05)), pelvis_loc=(0.0, -0.06, -0.06)), 26)
recov.update(rfist=(0.04, -0.36, 1.18), sdir=(0.08, -0.65, 0.35), sup=(0, -0.6, -0.8), held=1.0, lgrip=1.0)
bake('AN_Flameborn_Attack', [(0, guard()), (14, windup), (18, dict(windup, spine_03=(-6, 0, -5), rfist=(0.02, 0.11, 2.10))),
                             (22, strike), (25, over), (31, over), (39, recov), (48, guard())])

# AN_Flameborn_Sheathe (26 f): the draw in reverse, a beat slower at the end
bake('AN_Flameborn_Sheathe', [(0, guard()), (5, d_over), (9, d_pull), (13, d_behind), (18, d_slide), (23, d_reach), (25, d_reach), (34, d0)])

# AN_Flameborn_Cast (52 f, sword on back): gathers the fire into his fists at the chest (crouch, chin down), then throws
# both arms up and wide, chest open and head back as the crown flares; holds; settles
gather = fit(dict(IDLE, pelvis_loc=(0, 0.02, -0.06), spine_01=(8, 0, 0), spine_02=(10, 0, 0), spine_03=(6, 0, 0), head=(10, 0, 0),
                  rfist=(-0.14, -0.30, 1.40), lfist=(0.14, -0.30, 1.40), held=0.0), 16)
burst = dict(IDLE, pelvis_loc=(0, 0.0, 0.0), spine_01=(-6, 0, 0), spine_02=(-8, 0, 0), spine_03=(-8, 0, 0), head=(-14, 0, 0),
             rfist=(-0.62, -0.18, 2.20), lfist=(0.62, -0.18, 2.20), held=0.0)
idle_arms = dict(IDLE, rfist=IDLE_RF, lfist=IDLE_LF, held=0.0)
bake('AN_Flameborn_Cast', [(0, idle_arms), (12, gather), (16, dict(gather, spine_02=(12, 0, 0))), (21, burst),
                           (34, dict(burst, rfist=(-0.60, -0.16, 2.24), lfist=(0.60, -0.16, 2.24))), (52, idle_arms)])

# AN_Flameborn_Death (72 f, sword on back): the blow staggers him back (head snaps back) -> knees give, he drops onto
# both knees -> sways -> topples forward onto his front, arms limp at his sides; every key grounded
hit = dict(IDLE, legs=legs(ly=-0.04, ry=0.12, rz=0.02), pelvis_loc=(0, 0.06, -0.03), spine_02=(-12, 0, 6), spine_03=(-10, 0, 4), head=(-18, 0, 6),
           L_upperarm=(-18, -8, 0), R_upperarm=(-18, 8, 0), L_forearm=(0, 0, -10), R_forearm=(0, 0, 10), held=0.0)   # arms thrown back (FK, like the fall)
def G(sp, fl=0.0):
    arm = {k: v for k, v in sp.items() if k in ARMKEYS}; g_ = TA.grounded(rig, body, strip(sp), BASE, fl); g_.update(arm); return g_
kneel = G({'pelvis_loc': (0, -0.05, -0.45), 'pelvis': (6, 0, 0), 'spine_01': (8, 0, 0), 'spine_02': (8, 0, 0), 'head': (16, 0, 0),
           'L_thigh': (-10, 0, 0), 'L_calf': (110, 0, 0), 'L_foot': (-45, 0, 0), 'R_thigh': (-8, 0, 0), 'R_calf': (112, 0, 0),
           'R_foot': (-45, 0, 0), 'L_upperarm': (0, 16, 0), 'R_upperarm': (0, -16, 0), 'held': 0.0})
sway = G(dict(kneel, spine_02=(14, 0, 4), head=(22, 0, 6)))
prone = G({'pelvis': (86, 0, 0), 'pelvis_loc': (0, -0.6, -0.6), 'spine_01': (2, 0, 0), 'neck': (0, 0, 18), 'head': (0, 0, 50),
           'L_thigh': (-8, 0, 3), 'R_thigh': (-10, 0, -6), 'L_calf': (6, 0, 0), 'R_calf': (10, 0, 0), 'L_foot': (40, 0, 0), 'R_foot': (40, 0, 0),
           'L_upperarm': (-10, -10, 0), 'R_upperarm': (-10, 10, 0), 'held': 0.0})
topple = G(dict(TA.blend_specs(strip(kneel), strip(prone), 0.45), pelvis=(46, 0, 0), held=0.0))
bounce = G(dict(prone, head=(-6, 0, 42), spine_01=(-3, 0, 0)), 0.015)
bake('AN_Flameborn_Death', [(0, dict(IDLE, held=0.0)), (6, hit), (20, kneel), (28, sway), (36, topple), (42, prone), (45, bounce),
                            (49, prone), (72, prone)])

# ---------------- floor: no frame below the floor (body, helm, sword); deaths exactly on it once down ----------------
fl = {a.name: TA.clamp_floor(rig, [body, helm, sword], a, 'pelvis') for a in list(bpy.data.actions)}
dact = bpy.data.actions['AN_Flameborn_Death']; rig.animation_data.action = dact
pel = rig.pose.bones['pelvis']; Bp = rig.data.bones['pelvis'].matrix_local.to_3x3().inverted()
for f in range(36, 73):
    sc.frame_set(f); mz = 1e9
    for o in (body, helm, sword):
        ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
        c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c); M = np.array(o.matrix_world)
        mz = min(mz, float((c.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3])[:, 2].min())); ev.to_mesh_clear()
    if abs(mz) > 0.002: pel.location = pel.location + Bp @ Vector((0, 0, -mz)); pel.keyframe_insert('location', frame=f)
rig.animation_data.action = None

# ---------------- QC ----------------
def kd_of(P_):
    from mathutils.kdtree import KDTree
    k = KDTree(len(P_))
    for i, p in enumerate(P_): k.insert(Vector(p), i)
    k.balance(); return k
def wv(o):
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh(); c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c)
    M = np.array(o.matrix_world); r_ = c.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]; ev.to_mesh_clear(); return r_
qc = {}
for act in bpy.data.actions:
    rig.animation_data.action = act; g = {'fistR_grip_cm': 0.0, 'fistL_grip_cm': 0.0}
    for f in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1, 3):
        sc.frame_set(f); w = rig.pose.bones['weapon']
        if act.name in ('AN_Flameborn_CombatIdle', 'AN_Flameborn_Attack') or (act.name == 'AN_Flameborn_Draw' and f >= 32):
            g['fistR_grip_cm'] = max(g['fistR_grip_cm'], round((Vector(fist_now('R')) - w.matrix.translation).length * 100, 1))
            gl = w.matrix.translation - w.matrix.to_3x3().col[1].normalized() * (GRIP_R - GRIP_L)
            g['fistL_grip_cm'] = max(g['fistL_grip_cm'], round((Vector(fist_now('L')) - gl).length * 100, 1))
    qc[act.name] = g
rig.animation_data.action = None

# ---------------- NLA + export ----------------
TA.apply_pose(rig, {})
for act in list(bpy.data.actions):
    tr = rig.animation_data.nla_tracks.new(); tr.name = act.name; st = tr.strips.new(act.name, int(act.frame_range[0]), act); st.name = act.name
    tr.mute = False
os.makedirs(f'{A}/blend', exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{A}/blend/flameborn_anim.blend', compress=True)
bpy.ops.object.select_all(action='DESELECT')
for o in (rig, body, helm, sword, fx): o.select_set(True)
glb = f'{A}/Flameborn_anim.glb'
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=True,
                          export_animation_mode='NLA_TRACKS', export_force_sampling=True)
print('FLAMEBORN', json.dumps({'sword_snug_cm': SNUG_CM, 'unweighted': unweighted, 'knee_verts': knees, 'sword_len': round(LEN, 2), 'walk': winfo, 'floor': fl,
                               'grip_qc': qc, 'clips': {a.name: list(a.frame_range) for a in bpy.data.actions},
                               'glb_mb': round(os.path.getsize(glb) / 1e6, 2)}))
