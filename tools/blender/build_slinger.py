"""Slinger (v2, blender-skills pipeline + pose/animation brief): quad-retopo body, humanoid rig (A-pose landmarks measured
from the mesh), sling on the right hand. STANCE blueprint first (side-on skirmisher), then AN_Slinger_Idle / _Walk /
_Attack (2 whirls + stepping overarm release) / _Death with IK-planted feet. Export GLB + QC.
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix, Quaternion
import humanoid_rig as HR
import troop_anim as TA
import locomotion as LOC

A = '/home/claude/godseed/art/slinger'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = 30
def imp(p):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=p)
    return [o for o in bpy.data.objects if o not in before and o.type == 'MESH'][0]
body = imp(f'{A}/SM_Slinger.glb'); sling = imp(f'{A}/SM_Slinger_Sling.glb')
for o in (body, sling): o.parent = None

# ---- hold the sling the real way (Saba: "he isn't holding the sling correctly") ----
# The source sling lies straight: finger loop (-X) .. cord .. pouch (x ~ -0.075..0.105) .. cord .. release knot (+X).
# Held by the loop alone it hung as one long rod with the pouch halfway and the second cord sticking out past it.
# A slinger holds BOTH ends in the same fist (loop on a finger, knot pinched by the thumb) so the pouch hangs at the
# bottom of a V. Fold the mesh once into that held shape: pouch bent into a U cradle (radius from its length), both
# cords run straight from the U tips to the hand point H (sling-local -0.43, 0, 0 = where the fist holds the loop).
bpy.context.view_layer.update()
_Mw = sling.matrix_world.copy(); _Mi = _Mw.inverted()
SC = np.array([list(_Mw @ v.co) for v in sling.data.vertices])
PC, PH = 0.015, 0.09                                   # pouch centre and half-length along x
R_U = (2 * PH) / math.pi                               # pouch length bent into a half circle
Hh = np.array([-0.43, 0.0, 0.0])
P0 = np.array([Hh[0] + math.sqrt(max(0.325 ** 2 - R_U ** 2, 1e-4)), 0.0, 0.0])   # U centre: cords ~0.325 m long
new = np.empty_like(SC)
for i, (x, y, z) in enumerate(SC):
    if abs(x - PC) <= PH:                               # pouch -> U cradle in the x-z plane, open toward the hand
        th = (x - PC) / PH * (math.pi / 2)
        n_ = np.array([math.cos(th), 0.0, math.sin(th)])
        new[i] = P0 + n_ * (R_U - z) + np.array([0.0, y, 0.0])
    else:
        side = -1.0 if x < PC else 1.0                   # -1: loop cord (U tip at -z), +1: knot cord (U tip at +z)
        s = (PC - PH - x) if side < 0 else (x - PC - PH)  # distance along the cord from the pouch edge
        T = P0 + np.array([0.0, 0.0, side * R_U])
        Hk = Hh + np.array([0.0, 0.0, side * 0.008])
        d = (Hk - T) / np.linalg.norm(Hk - T)
        zp = np.array([d[2], 0.0, -d[0]]) * side          # cord thickness axis, perpendicular in the x-z plane
        Lc = float(np.linalg.norm(Hk - T)) + 0.015     # cord reaches into the fist; the loop / knot ends are tucked
        if s > Lc:                                       # inside it (compressed, narrowed) instead of poking out the top
            s = Lc + (s - Lc) * 0.12; y *= 0.3; z *= 0.5
        dend = (x + 0.45) if side < 0 else (0.45 - x)  # taper the last 8 cm (finger loop / flat release knot) so they
        if dend < 0.08:                                 # sit inside the closed fist instead of sticking out of it
            k_ = 0.25 + 0.75 * dend / 0.08; y *= k_; z *= k_
        new[i] = T + d * s + np.array([0.0, y, 0.0]) + zp * z
for i, v in enumerate(sling.data.vertices): v.co = _Mi @ Vector(new[i])
sling.data.update()
co = np.empty(len(body.data.vertices) * 3); body.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)

def J(x, z, r=0.05):
    m = (np.abs(co[:, 0] - x) < r) & (np.abs(co[:, 2] - z) < r)
    return np.array([x, float((co[m, 1].min() + co[m, 1].max()) / 2) if m.any() else 0.0, z])
def toe_y(side):
    f = co[(co[:, 2] < 0.05) & (co[:, 0] * side > 0.03)]
    return float(f[:, 1].min())
# landmarks measured on the front vertex plot of the A-pose mesh (metres)
LM = {'H': 1.70, 'spine_x': 0.0, 'pelvis_z': 0.66, 'neck_z': 1.31, 'arm_z': 1.21}
LM['crotch_w'] = 0.6     # short legs: only the tunic cloth between the legs follows the pelvis, not half of each thigh
LM['spine_y'] = float(J(0, 1.0, 0.08)[1])
for s, sg in (('L', 1), ('R', -1)):
    LM[f'{s}_clav'] = J(sg * 0.05, 1.24); LM[f'{s}_shoulder'] = J(sg * 0.255, 1.21)
    LM[f'{s}_elbow'] = J(sg * 0.425, 1.02); LM[f'{s}_wrist'] = J(sg * 0.53, 0.855); LM[f'{s}_handtip'] = J(sg * 0.585, 0.755)
    LM[f'{s}_hip'] = J(sg * 0.11, 0.62, 0.06); LM[f'{s}_knee'] = J(sg * 0.15, 0.35, 0.06)
    a = J(sg * 0.16, 0.17, 0.03); a[2] = 0.09; LM[f'{s}_ankle'] = a      # ankle y from the shin above it (the foot slice would pull it forward)
    # the shoes point ~12 deg outward in the source mesh: lay the foot/toe bones along the real heel->toe axis so foot yaw
    # in the clips is measured from where the shoe actually points (otherwise the toe-out is added twice = duck feet)
    f_ = co[(co[:, 2] < 0.06) & (co[:, 0] * sg > 0.02)]
    toe = f_[f_[:, 1] < f_[:, 1].min() + 0.03].mean(0); heel = f_[f_[:, 1] > f_[:, 1].max() - 0.03].mean(0)
    ax = (toe - heel) * np.array([1, 1, 0]); ax /= np.linalg.norm(ax)
    LM[f'{s}_toe'] = np.array([toe[0], toe[1], 0.012]); LM[f'{s}_ball'] = LM[f'{s}_toe'] - ax * 0.07 + np.array([0, 0, 0.013])
# v4: the knee landmark came out ~2 cm BEHIND the hip-ankle line (the slice centre is pulled back by the thick calf
# wrapping), i.e. a backward-bent rest knee. Every forward knee bend then made the IK roll the whole leg about its own
# axis, twisting the ankle 50-100 deg against the foot (pinched ankles, bulbous bowed shins). Put the knee on the
# hip-ankle line, 1.2 cm in front of it, so the rest bend points the way the knee really bends.
for s_ in 'LR':
    h_, a_ = np.array(LM[f'{s_}_hip'], float), np.array(LM[f'{s_}_ankle'], float); kz = float(LM[f'{s_}_knee'][2])
    t_ = (h_[2] - kz) / (h_[2] - a_[2]); k_ = h_ + (a_ - h_) * t_; k_[1] -= 0.012; LM[f'{s_}_knee'] = k_
LOC.POLE_MODE = 'forward'
rig, lm, unweighted = HR.build(body, 'Slinger', props={'weapon': 1}, lm=LM)
knees_fixed = HR.sharpen_knees(body, LM, band=0.045)

# the short cape on the back hangs from the shoulders: keep it on the spine so a raised arm (whirl, throw) does not drag it up
gi = {g.name: g for g in body.vertex_groups}
sy = LM['spine_y']
for v in body.data.vertices:
    x, y, z = v.co
    ox = min(1.0, max(0.0, (abs(x) - 0.25) / 0.17))           # 0 at the back centre .. 1 at the sleeve line
    if y > sy + 0.05 + 0.10 * ox and abs(x) < 0.42 and 0.70 < z < 1.26:
        k = 0.9 * (1 - ox)
        w = {body.vertex_groups[g.group].name: g.weight for g in v.groups}
        moved = 0.0
        for n in list(w):
            if any(kk in n for kk in ('upperarm', 'forearm', 'clavicle', 'hand')):
                moved += w[n] * k; w[n] *= (1 - k)
        tgt = 'spine_03' if z > 1.05 else 'spine_02'
        w[tgt] = w.get(tgt, 0) + moved
        tot = sum(w.values()) or 1
        for n, val in w.items(): gi[n].add([v.index], val / tot, 'REPLACE')
# ---- right hand: per-digit finger rig + fist (v8). v6 bent all splayed fingers with ONE bone about ONE axis (pinched,
# folded through each other); v7 left the hand open. Now every digit has its own measured joints and hinge
# (hand_rig.build_fist), so the hand closes into a clean fist around the sling cords.
import hand_rig as HAND
FIST, DIGITS, _chains = HAND.build_fist(rig, body, 'R', palm=(1.0, 0.0, 0.0))
TA.apply_pose(rig, FIST); bpy.context.view_layer.update()
_ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get()); _me = _ev.to_mesh()
_P = np.array([list(v.co) for v in _me.vertices]); _ev.to_mesh_clear()
_gi = {g.name: g.index for g in body.vertex_groups}
_fing = [n for k, ns in DIGITS.items() if k != 'thumb' for n in ns]
_fm = np.array([any(body.vertex_groups[g.group].name in _fing and g.weight > 0.5 for g in v.groups) for v in body.data.vertices])
_hm = np.array([any(g.group == _gi['R_hand'] and g.weight > 0.8 for g in v.groups) for v in body.data.vertices])
_palm = _P[_hm]; _palm = _palm[_palm[:, 0] > np.percentile(_palm[:, 0], 75)].mean(0)       # palm surface (+X side)
GRIP = Vector(((_P[_fm].mean(0) + _palm) / 2).tolist())                                    # hollow of the fist
TA.apply_pose(rig, {})
HR.unify_seam_weights(body)

# weapon bone onto the real right-fist centre
gidx = body.vertex_groups['R_hand'].index
fR = GRIP
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
eb = rig.data.edit_bones; d = eb['weapon'].tail - eb['weapon'].head; eb['weapon'].head = fR; eb['weapon'].tail = fR + d
bpy.ops.object.mode_set(mode='OBJECT')

BASE = {'L_upperarm': (0, 26, 4), 'R_upperarm': (0, -26, -4), 'L_forearm': (0, 0, -14), 'R_forearm': (0, 0, 16), **FIST}
HANG = {'weapon': ((0.02, -0.08, -1), (0, -1, 0))}

# sling placement: the finger loop (-X end of the sling mesh) in the fist, cords hanging along the weapon bone's Y axis
TA.apply_pose(rig, {'aim': HANG}, BASE)
pw = rig.pose.bones['weapon']
bx, by, bz = [pw.matrix.to_3x3().col[i].normalized() for i in range(3)]
sx = by; sz = bz; sy = sz.cross(sx)
Ms = Matrix((sx, sy, sz)).transposed().to_4x4(); Ms.translation = pw.matrix.translation + by * 0.43
Ms_rest = rig.data.bones['weapon'].matrix_local @ pw.matrix.inverted() @ Ms
TA.apply_pose(rig, {})
HR.attach_rigid(sling, rig, 'weapon', Ms_rest)

# ---- the stone (Saba: "attack does not throw any rock"): a small rough river stone sits in the sling pouch, rides
# along with the sling (child of `weapon`), flies off at the release and is reloaded at the end of the attack
STONE_REST = Ms_rest @ (_Mi @ Vector((P0[0] + R_U - 0.045, 0.0, 0.0)))
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=0.042, location=STONE_REST)
stone = bpy.context.object; stone.name = 'SM_Slinger_Stone'
import random; random.seed(7)
for v in stone.data.vertices:
    d = v.co.copy(); n = d.normalized()                      # primitive verts are local (around its own origin)
    v.co = STONE_REST + Vector((n.x * 1.15, n.y * 0.95, n.z * 0.8)) * d.length * (0.92 + 0.12 * random.random())
stone.location = Vector()
smat = bpy.data.materials.new('M_Slinger_Stone'); smat.use_nodes = True
_bs = smat.node_tree.nodes['Principled BSDF']; _bs.inputs['Base Color'].default_value = (0.30, 0.28, 0.25, 1); _bs.inputs['Roughness'].default_value = 0.9
stone.data.materials.append(smat)
for pl in stone.data.polygons: pl.use_smooth = True
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
_sb = rig.data.edit_bones.new('stone'); _sb.head = STONE_REST; _sb.tail = STONE_REST + Vector((0, 0, 0.05)); _sb.parent = rig.data.edit_bones['weapon']
bpy.ops.object.mode_set(mode='OBJECT')
HR.attach_rigid(stone, rig, 'stone', Matrix.Identity(4))

def ws(spec, aim):
    s_ = dict(spec); s_['aim'] = aim; return s_

# ---------------- STANCE blueprint (docs/blueprints/slinger.md) ----------------
# Light skirmisher: side-on (left shoulder to the target), knees bent and springy, sling arm loose, left hand up to aim.
def SL(ly=0.0, lz=0.0, lp=0.0, ry=0.0, rz=0.0, rp=0.0):
    # v4 (Saba: "the model legs look okay"): the legs stand as modelled - feet where the mesh has them (hip width, shoes
    # 12 deg out), only a 3 cm front/back hint; the side-on read comes from the upper body, not from twisted hips/knees
    return {'L': LOC.leg(rig, 'L', tuple(LOC.rolled(rig, 'L', 0.0, 0.0 + ly, lz, lp)), lp, 0),
            'R': LOC.leg(rig, 'R', tuple(LOC.rolled(rig, 'R', 0.0, 0.0 + ry, rz, rp)), rp, 0)}
AIM_L = lambda h: {'L': (h, (h[0] + 0.30, h[1] + 0.20, h[2] - 0.35))}
# left hand resting on the stone bag at his left hip (Saba: "his other hand is frozen"); target rides with the pelvis
POUCH = {'L': ('pelvis', (0.235, -0.255, 0.925), (0.60, 0.10, 1.00))}
STANCE = {'legs': SL(), 'pelvis_loc': (0.0, 0.0, -0.005), 'pelvis': (0, 0, -5), 'spine_01': (3, 0, -8), 'spine_02': (2, 0, -9),
          'spine_03': (0, 0, 0), 'neck': (0, 0, 10), 'head': (-3, 0, 12), 'ikrel': POUCH}
REST_BEND = {}
for s_ in 'LR':
    b_ = rig.data.bones[s_ + '_thigh']; c_ = rig.data.bones[s_ + '_calf']
    REST_BEND[s_] = math.degrees(math.acos(max(-1, min(1, (b_.tail_local - b_.head_local).normalized().dot((c_.tail_local - c_.head_local).normalized())))))
def knee_bends(spec):
    TA.apply_pose(rig, spec, BASE); out = []
    for s_ in 'LR':
        th = rig.pose.bones[s_ + '_thigh']; ca = rig.pose.bones[s_ + '_calf']
        v1 = (th.tail - th.head).normalized(); v2 = (ca.tail - ca.head).normalized()
        out.append(math.degrees(math.acos(max(-1, min(1, v1.dot(v2))))))
    return out
def fit_knees(spec, limit):
    """the source legs are almost straight (~10 deg); this rig's legs are short, so 1-2 cm of pelvis drop already bends
    the knee 30 deg and folds the wrappings. Raise/lower the pelvis so the most-bent knee sits at `limit` degrees."""
    x, y, z0 = spec.get('pelvis_loc', (0, 0, 0)); lo, hi = z0 - 0.06, z0 + 0.03
    for _ in range(18):
        m = (lo + hi) / 2; b = max(knee_bends(dict(spec, pelvis_loc=(x, y, m))))
        if b > limit: lo = m
        else: hi = m
    z_hi = hi; lo, hi = z0 - 0.08, z0 + 0.04                    # and no knee straighter than the mesh's own (~11 deg)
    for _ in range(18):
        m = (lo + hi) / 2; kb = knee_bends(dict(spec, pelvis_loc=(x, y, m))); b = min(kb[0] - REST_BEND['L'], kb[1] - REST_BEND['R'])
        if b > 1.5: lo = m
        else: hi = m
    TA.apply_pose(rig, {})
    return dict(spec, pelvis_loc=(x, y, min(z_hi, lo)))
STANCE = fit_knees(STANCE, 15)
assert all(b > REST_BEND[s_] + 1.0 for b, s_ in zip(knee_bends(STANCE), 'LR'))   # legs as modelled: soft, never locked or over-straight
def st(**kw):
    s_ = dict(STANCE); s_.update(kw); return s_

# AN_Slinger_Idle (60 f loop): springy on the balls of the feet (2 small bounces), sling sways, eyes scan
idle_keys = []
IDLE_UP = {k: v for k, v in STANCE.items() if k not in ('legs', 'pelvis_loc', 'pelvis')}
for f in range(0, 61, 5):
    p = f / 60
    b = math.sin(2 * math.pi * 2 * p)
    sp = dict(IDLE_UP, spine_01=(3 + 0.8 * b, 0, -10), spine_02=(2 + 0.6 * b, 0, -10), spine_03=(0.5 * b, 0, 0),
              head=(-3, 0, 12 + 6 * math.sin(2 * math.pi * p)))
    idle_keys.append((f, ws(sp, {'weapon': ((0.10 * math.sin(2 * math.pi * p), -0.10, -1), (0, -1, 0))})))
TA.make_clip_baked(rig, 'AN_Slinger_Idle', idle_keys, base=BASE, loop=True)

# AN_Slinger_Walk: brisk 24 f, 0.45 m steps (1.13 m/s), free arms swing, sling trails the hand
wk, winfo = LOC.walk_keys(rig, frames=18, stride=0.34, lift=0.05, bob=0.014, sway=0.012, arm_swing=18, toe_out=-4, soft=0.0,
                          extra=lambda p: {'aim': {'weapon': ((0.05, 0.20 * math.cos(2 * math.pi * p), -1), (0, -1, 0))},
                                           'spine_01': (6, 0, 0), 'ikrel': POUCH})
# pelvis height per frame from the planted leg(s): highest pelvis at which every planted foot still reaches, capped so the
# weight-bearing knee is ~20 deg (incl. the mesh's own ~10). Then a circular smooth. Only the swing leg folds more.
rest_ank = {s_: LOC.rest_feet(rig)[s_]['ankle'].z for s_ in 'LR'}
def bend_of(spec, side):
    TA.apply_pose(rig, spec, BASE); th = rig.pose.bones[side + '_thigh']; ca = rig.pose.bones[side + '_calf']
    return math.degrees(math.acos(max(-1, min(1, (th.tail - th.head).normalized().dot((ca.tail - ca.head).normalized())))))
zs = []
for f, sp in wk:
    x, y, z0 = sp['pelvis_loc']; cands = []
    for side in 'LR':
        if sp['legs'][side][0][2] > rest_ank[side] + 0.03: continue          # swing foot: no constraint
        lo, hi = -0.06, 0.03
        for _ in range(16):
            m = (lo + hi) / 2
            if bend_of(dict(sp, pelvis_loc=(x, y, m)), side) > 20: lo = m
            else: hi = m
        cands.append(hi)
    for side in 'LR':                                                     # never straighter than the mesh's own knee
        lo, hi = -0.08, 0.04
        for _ in range(16):
            m = (lo + hi) / 2
            if bend_of(dict(sp, pelvis_loc=(x, y, m)), side) > REST_BEND[side] + 1.5: lo = m
            else: hi = m
        cands.append(lo)
    zs.append(min(cands) if cands else z0)
n = len(zs) - 1; zz = zs[:n]
zsm = [sum(zz[(i + k) % n] * w for k, w in ((-2, 1), (-1, 2), (0, 3), (1, 2), (2, 1))) / 9 for i in range(n)] + [None]
zsm[-1] = zsm[0]
wk = [(f, dict(sp, pelvis_loc=(sp['pelvis_loc'][0], sp['pelvis_loc'][1], zsm[i]))) for i, (f, sp) in enumerate(wk)]
TA.apply_pose(rig, {})
TA.make_clip(rig, 'AN_Slinger_Walk', wk, base=BASE, loop=True, interp='LINEAR')


# AN_Slinger_Attack: whirl overhead (2 turns, knees pumping with the rhythm) -> front foot steps in, hips open,
# overarm release (3-frame action) -> follow-through across the body -> recover and step back
def rh(h): return {'R': (h, (h[0] - 0.35, h[1] + 0.25, h[2] - 0.30))}
keys = [(0, ws(STANCE, HANG))]
over = (-0.27, 0.04, 1.64)
whirl = list(range(8, 31, 2))     # first whirl key at f8 (was f4: the sling flew from hanging to overhead in 4 frames)
WZ = fit_knees(st(pelvis_loc=(0.01, 0.02, -0.035)), 26)['pelvis_loc'][2]       # whirl crouch: knees ~26 deg
for i, f in enumerate(whirl):
    ang = math.radians(-90 + i * (720 / (len(whirl) - 1)))
    d = (math.cos(ang), math.sin(ang), 0.55 + 0.6 * max(0.0, math.cos(ang)))   # cone tilts up, steeper over the head
    hand = (over[0] + 0.07 * math.cos(ang), over[1] + 0.07 * math.sin(ang), over[2])
    pump = 0.008 * math.cos(ang)
    keys.append((f, ws(st(pelvis_loc=(0.01, 0.02, WZ + pump), spine_02=(-4, 0, -8), spine_03=(-3, 0, -5), head=(2, 0, 16),
                         ikrel={}, ik={**AIM_L((0.16, -0.32, 1.12)), **rh(hand)}), {'weapon': (d, (0, 0, 1))})))
step = st(ikrel={}, legs=SL(ly=-0.10, lz=0.05), pelvis_loc=(0.0, -0.05, -0.04), spine_02=(-4, 0, -10), head=(2, 0, 16),
          ik={**AIM_L((0.18, -0.34, 1.12)), **rh((-0.26, 0.12, 1.66))})
release = st(ikrel={}, legs=SL(ly=-0.18, rp=-24), pelvis_loc=(0.0, -0.13, -0.05), pelvis=(0, 0, 14), spine_01=(8, 0, 6), spine_02=(10, 0, 8), spine_03=(4, 0, 6),
             head=(-10, 0, -6), ik={**AIM_L((0.26, 0.0, 0.95)), **rh((-0.20, -0.46, 1.50))})
release = fit_knees(release, 34)                 # front-knee lunge, kept within what the wrapped legs can show
follow = st(ikrel={}, legs=SL(ly=-0.18, rp=-20), pelvis_loc=(0.0, -0.14, -0.055), pelvis=(0, 0, 20), spine_01=(12, 0, 8), spine_02=(12, 0, 10), spine_03=(4, 0, 6),
            head=(-8, 0, -12), ik={**AIM_L((0.28, 0.05, 0.92)), **rh((0.10, -0.34, 0.92))})
follow = fit_knees(follow, 34)
keys += [(32, ws(step, {'weapon': ((-0.5, 0.5, 0.75), (0, 0, 1))})),
         (35, ws(release, {'weapon': ((0.05, -1, 0.30), (0, 0, 1))})),
         (40, ws(follow, {'weapon': ((0.3, -0.2, -1), (0, -1, 0))})),
         (44, ws(fit_knees(st(legs=SL(ly=-0.18), pelvis_loc=(0.0, -0.11, -0.045)), 28), {'weapon': ((0.1, -0.1, -1), (0, -1, 0))})),
         (47, ws(st(legs=SL(ly=-0.10, lz=0.04), pelvis_loc=(0.0, -0.05, -0.04)), HANG)),
         (50, ws(STANCE, HANG)), (56, ws(STANCE, HANG))]
TA.make_clip_baked(rig, 'AN_Slinger_Attack', keys, base=BASE)

# stone flight: in the pouch until the release (f35), then it leaves along the throw (forward, slightly up, with a
# little gravity), ~25 m/s, out of frame after 6 frames; hidden (scale 0) until the sling hangs again, then reloaded
_act = bpy.data.actions['AN_Slinger_Attack']; rig.animation_data.action = _act
pbS = rig.pose.bones['stone']; pbS.rotation_mode = 'QUATERNION'; R0 = rig.data.bones['stone'].matrix_local.to_3x3()
REL = 35
sc.frame_set(REL); p_rel = pbS.matrix.translation.copy()
VEL = Vector((0.02, -0.55, 0.08))
f_end = int(_act.frame_range[1])
for f in range(0, f_end + 1):
    sc.frame_set(f)
    if f <= REL:
        sc_ = 1.0
    elif f <= REL + 9:
        k = f - REL; pos = p_rel + VEL * k + Vector((0, 0, -0.004 * k * k))
        spin = Matrix.Rotation(math.radians(40 * k), 3, 'X')
        M = (spin @ R0).to_4x4(); M.translation = pos; pbS.matrix = M; bpy.context.view_layer.update()
        pbS.keyframe_insert('location', frame=f); pbS.keyframe_insert('rotation_quaternion', frame=f)
        sc_ = 1.0 if f < REL + 9 else 0.0                       # vanishes out there, never streaks back to the hand
    else:
        pbS.location = Vector(); pbS.rotation_quaternion = Quaternion()
        pbS.keyframe_insert('location', frame=f); pbS.keyframe_insert('rotation_quaternion', frame=f)
        sc_ = 0.0 if f < f_end - 5 else (f - (f_end - 5)) / 5.0            # reloaded into the hanging pouch at the end
    pbS.scale = Vector((sc_, sc_, sc_)) if sc_ > 0 else Vector((1e-4, 1e-4, 1e-4)); pbS.keyframe_insert('scale', frame=f)
for fc in TA._fcurves(_act):
    if '"stone"' in fc.data_path:
        for kp in fc.keyframe_points: kp.interpolation = 'LINEAR'
rig.animation_data.action = None; pbS.scale = Vector((1, 1, 1))


# AN_Slinger_Death: the hit spins him (hips turn), legs fold, he drops onto his left side
hit = st(ikrel={}, legs=SL(ry=0.08), pelvis_loc=(0.02, 0.06, -0.05), pelvis=(0, 0, 10), spine_02=(-16, 0, 18), head=(-14, 0, 20),
         ik={'L': ((0.34, 0.05, 1.20), (0.6, 0.2, 0.9)), 'R': ((-0.40, 0.05, 1.10), (-0.7, 0.2, 0.9))})
# v9 (Saba: "stays in the air and gets stuck sideways"): the old end pose lay on his side propped up on a stiff arm
# and leg, so the body hovered. Now: hit -> knees buckle, he drops to his knees -> topples forward and lands flat on his
# front, arms out, head turned to the side, legs straight; chest, hips, hands and feet all within a few cm of the floor.
kneel = {'pelvis_loc': (0, -0.05, -0.30), 'pelvis': (8, 0, 0), 'spine_01': (10, 0, 0), 'spine_02': (8, 0, 0), 'head': (10, 0, 0),
         'L_thigh': (-15, 0, 0), 'L_calf': (105, 0, 0), 'L_foot': (-40, 0, 0), 'R_thigh': (-10, 0, 0), 'R_calf': (110, 0, 0), 'R_foot': (-40, 0, 0),
         'L_upperarm': (0, 30, 10), 'R_upperarm': (0, -30, -10)}
prone = {'pelvis': (86, 0, 0), 'pelvis_loc': (0, -0.6, -0.6), 'spine_01': (4, 0, 0), 'head': (0, 0, 55), 'neck': (0, 0, 20),
         'L_thigh': (-9, 0, 4), 'R_thigh': (-12, 0, -8), 'L_calf': (4, 0, 0), 'R_calf': (8, 0, 0), 'L_foot': (40, 0, 0), 'R_foot': (40, 0, 0),
         'L_upperarm': (-14, -64, 10), 'L_forearm': (0, 0, 20), 'R_upperarm': (-14, 64, -10), 'R_forearm': (0, 0, -20)}
kneel = TA.grounded(rig, body, kneel, BASE, 0.0)
prone = TA.grounded(rig, body, prone, BASE, 0.0)
topple = TA.grounded(rig, body, dict(TA.blend_specs(kneel, prone, 0.45), pelvis=(45, 0, 0)), BASE, 0.0)
bounce = TA.grounded(rig, body, dict(prone, head=(-8, 0, 45), spine_01=(-4, 0, 0)), BASE, 0.012)
LYING = {'weapon': ((-1, 0.25, -0.02), (0, 0, 1))}
TA.make_clip_baked(rig, 'AN_Slinger_Death', [(0, ws(STANCE, HANG)), (7, ws(hit, {'weapon': ((-0.5, 0.3, -1), (0, -1, 0))})),
                            (18, ws(kneel, {'weapon': ((-0.4, 0.2, -1), (0, -1, 0))})),
                            (24, ws(topple, {'weapon': ((-0.8, 0.1, -0.6), (0, -1, 0))})),
                            (29, ws(prone, LYING)), (32, ws(bounce, LYING)), (36, ws(prone, LYING)), (60, ws(prone, LYING))], base=BASE)

# death: exact floor contact every frame once he is going down (no float between keys, never below the floor)
dact = bpy.data.actions['AN_Slinger_Death']; rig.animation_data.action = dact
pel = rig.pose.bones['pelvis']; Bp = rig.data.bones['pelvis'].matrix_local.to_3x3().inverted()
for f in range(0, int(dact.frame_range[1]) + 1):
    sc.frame_set(f); ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
    c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c); mz = float(c.reshape(-1, 3)[:, 2].min()); ev.to_mesh_clear()
    if mz < -0.002 or (f >= 22 and mz > 0.002):
        pel.location = pel.location + Bp @ Vector((0, 0, -mz)); pel.keyframe_insert('location', frame=f)
rig.animation_data.action = None

# no frame may push the unit through the floor
_fl = {a.name: TA.clamp_floor(rig, [body], a, 'pelvis') for a in list(bpy.data.actions)}
print('FLOORFIX', _fl)
# QC: floor contact
qc = {}
for act in [a for a in bpy.data.actions]:
    rig.animation_data.action = act; zs = []
    for f in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1, 4):
        sc.frame_set(f); ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
        c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c); zs.append(round(float(c.reshape(-1, 3)[:, 2].min()) * 100, 1)); ev.to_mesh_clear()
    qc[act.name] = zs
knee = {}
for act in [a for a in bpy.data.actions if 'Death' not in a.name]:
    rig.animation_data.action = act; mx = [0, 0]
    for f in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1):
        sc.frame_set(f)
        for i, s_ in enumerate('LR'):
            th = rig.pose.bones[s_ + '_thigh']; v1 = (th.tail - th.head).normalized(); ca = rig.pose.bones[s_ + '_calf']; v2 = (ca.tail - ca.head).normalized()
            mx[i] = max(mx[i], round(math.degrees(math.acos(max(-1, min(1, v1.dot(v2))))), 1))
    knee[act.name] = mx
qc['knee_bend_max_deg'] = knee
def _tw(parent, child):
    P = rig.pose.bones[parent].matrix.to_3x3(); C = rig.pose.bones[child].matrix.to_3x3()
    Pr = rig.data.bones[parent].matrix_local.to_3x3(); Cr = rig.data.bones[child].matrix_local.to_3x3()
    q = ((Pr.inverted() @ Cr).inverted() @ (P.inverted() @ C)).to_quaternion(); t = math.degrees(2 * math.atan2(q.y, q.w))
    return abs((t + 180) % 360 - 180)
tw = {}
for act in [a for a in bpy.data.actions if 'Death' not in a.name]:
    rig.animation_data.action = act; m = 0
    for f in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1, 2):
        sc.frame_set(f); m = max(m, *[_tw(a_, b_) for s_ in 'LR' for a_, b_ in ((s_ + '_thigh', s_ + '_calf'), (s_ + '_calf', s_ + '_foot'))])
    tw[act.name] = round(m, 1)
qc['leg_twist_max_deg'] = tw
qc['bone_scale_drift_max'] = round(max(max(abs(x - 1) for x in pb.scale) for pb in rig.pose.bones), 4)
TA.apply_pose(rig, {})
for act in list(bpy.data.actions):
    tr = rig.animation_data.nla_tracks.new(); tr.name = act.name; st = tr.strips.new(act.name, int(act.frame_range[0]), act); st.name = act.name
rig.animation_data.action = None
os.makedirs(f'{A}/blend', exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{A}/blend/slinger_anim.blend', compress=True)
bpy.ops.object.select_all(action='DESELECT')
for o in (rig, body, sling, stone): o.select_set(True)
glb = f'{A}/Slinger_anim.glb'
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=True,
                          export_animation_mode='NLA_TRACKS', export_force_sampling=True)
print('SLINGER', json.dumps({'grip': [round(x, 3) for x in GRIP], 'digits': {k: len(v) for k, v in DIGITS.items()}, 'unweighted': unweighted, 'knee_verts': knees_fixed, 'floor_cm': qc, 'walk': winfo, 'glb_mb': round(os.path.getsize(glb) / 1e6, 2)}))
