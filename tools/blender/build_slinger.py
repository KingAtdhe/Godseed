"""Slinger (v2, blender-skills pipeline + pose/animation brief): quad-retopo body, humanoid rig (A-pose landmarks measured
from the mesh), sling on the right hand. STANCE blueprint first (side-on skirmisher), then AN_Slinger_Idle / _Walk /
_Attack (2 whirls + stepping overarm release) / _Death with IK-planted feet. Export GLB + QC.
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix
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
co = np.empty(len(body.data.vertices) * 3); body.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)

def J(x, z, r=0.05):
    m = (np.abs(co[:, 0] - x) < r) & (np.abs(co[:, 2] - z) < r)
    return np.array([x, float((co[m, 1].min() + co[m, 1].max()) / 2) if m.any() else 0.0, z])
def toe_y(side):
    f = co[(co[:, 2] < 0.05) & (co[:, 0] * side > 0.03)]
    return float(f[:, 1].min())
# landmarks measured on the front vertex plot of the A-pose mesh (metres)
LM = {'H': 1.70, 'spine_x': 0.0, 'pelvis_z': 0.66, 'neck_z': 1.31, 'arm_z': 1.21}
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
rig, lm, unweighted = HR.build(body, 'Slinger', props={'weapon': 1}, lm=LM)
knees_fixed = HR.sharpen_knees(body, LM)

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
HR.unify_seam_weights(body)

# weapon bone onto the real right-fist centre
gidx = body.vertex_groups['R_hand'].index
pts = [v.co for v in body.data.vertices if any(g.group == gidx and g.weight > 0.6 for g in v.groups)]
fR = sum(pts, Vector()) / len(pts)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
eb = rig.data.edit_bones; d = eb['weapon'].tail - eb['weapon'].head; eb['weapon'].head = fR; eb['weapon'].tail = fR + d
bpy.ops.object.mode_set(mode='OBJECT')

BASE = {'L_upperarm': (0, 26, 4), 'R_upperarm': (0, -26, -4), 'L_forearm': (0, 0, -14), 'R_forearm': (0, 0, 16)}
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

def ws(spec, aim):
    s_ = dict(spec); s_['aim'] = aim; return s_

# ---------------- STANCE blueprint (docs/blueprints/slinger.md) ----------------
# Light skirmisher: side-on (left shoulder to the target), knees bent and springy, sling arm loose, left hand up to aim.
def SL(ly=0.0, lz=0.0, lp=0.0, ry=0.0, rz=0.0, rp=0.0):
    # feet about hip width (ankles under the hip line, not splayed), front foot pointing at the target, back foot turned
    # out ~35 deg total (mesh 12 + yaw 22) so the back knee can bend over it; knees track the toes (pole from foot dir)
    return {'L': LOC.leg(rig, 'L', tuple(LOC.rolled(rig, 'L', -0.02, -0.15 + ly, lz, lp)), lp, -6),
            'R': LOC.leg(rig, 'R', tuple(LOC.rolled(rig, 'R', 0.0, 0.12 + ry, rz, rp)), rp, 22)}
AIM_L = lambda h: {'L': (h, (h[0] + 0.30, h[1] + 0.20, h[2] - 0.35))}
STANCE = {'legs': SL(), 'pelvis_loc': (0.01, 0.0, -0.025), 'pelvis': (0, 0, -22), 'spine_01': (3, 0, -6), 'spine_02': (2, 0, -6),
          'spine_03': (0, 0, 4), 'neck': (0, 0, 12), 'head': (-3, 0, 14), 'ik': AIM_L((0.12, -0.28, 1.05))}
def st(**kw):
    s_ = dict(STANCE); s_.update(kw); return s_

# AN_Slinger_Idle (60 f loop): springy on the balls of the feet (2 small bounces), sling sways, eyes scan
idle_keys = []
for f in range(0, 61, 5):
    p = f / 60
    b = math.sin(2 * math.pi * 2 * p)
    idle_keys.append((f, ws(st(pelvis_loc=(0.01 + 0.006 * math.sin(2 * math.pi * p), 0.0, -0.025 - 0.008 * (0.5 + 0.5 * b)),
                               head=(-3, 0, 14 + 6 * math.sin(2 * math.pi * p)), spine_03=(1.0 * b, 0, 4)),
                            {'weapon': ((0.10 * math.sin(2 * math.pi * p), -0.10, -1), (0, -1, 0))})))
TA.make_clip_baked(rig, 'AN_Slinger_Idle', idle_keys, base=BASE, loop=True)

# AN_Slinger_Walk: brisk 24 f, 0.45 m steps (1.13 m/s), free arms swing, sling trails the hand
wk, winfo = LOC.walk_keys(rig, frames=24, stride=0.45, lift=0.08, bob=0.02, sway=0.015, arm_swing=18, toe_out=-4,
                          extra=lambda p: {'aim': {'weapon': ((0.05, 0.20 * math.cos(2 * math.pi * p), -1), (0, -1, 0))},
                                           'spine_01': (6, 0, 0)})
TA.make_clip(rig, 'AN_Slinger_Walk', wk, base=BASE, loop=True, interp='LINEAR')

# AN_Slinger_Attack: whirl overhead (2 turns, knees pumping with the rhythm) -> front foot steps in, hips open,
# overarm release (3-frame action) -> follow-through across the body -> recover and step back
def rh(h): return {'R': (h, (h[0] - 0.35, h[1] + 0.25, h[2] - 0.30))}
keys = [(0, ws(STANCE, HANG))]
over = (-0.27, 0.04, 1.64)
whirl = list(range(4, 27, 2))
for i, f in enumerate(whirl):
    ang = math.radians(-90 + i * (720 / (len(whirl) - 1)))
    d = (math.cos(ang), math.sin(ang), 0.55 + 0.6 * max(0.0, math.cos(ang)))   # cone tilts up, steeper over the head
    hand = (over[0] + 0.07 * math.cos(ang), over[1] + 0.07 * math.sin(ang), over[2])
    pump = 0.012 * math.cos(ang)
    keys.append((f, ws(st(pelvis_loc=(0.01, 0.02, -0.06 + pump), spine_02=(-4, 0, -8), spine_03=(-3, 0, -5), head=(2, 0, 16),
                         ik={**AIM_L((0.16, -0.32, 1.12)), **rh(hand)}), {'weapon': (d, (0, 0, 1))})))
step = st(legs=SL(ly=-0.12, lz=0.06), pelvis_loc=(0.0, -0.06, -0.06), spine_02=(-4, 0, -10), head=(2, 0, 16),
          ik={**AIM_L((0.18, -0.34, 1.12)), **rh((-0.26, 0.12, 1.66))})
release = st(legs=SL(ly=-0.24, rp=-24), pelvis_loc=(0.0, -0.17, -0.08), pelvis=(0, 0, 14), spine_01=(8, 0, 6), spine_02=(10, 0, 8), spine_03=(4, 0, 6),
             head=(-10, 0, -6), ik={**AIM_L((0.26, 0.0, 0.95)), **rh((-0.20, -0.46, 1.50))})
follow = st(legs=SL(ly=-0.24, rp=-20), pelvis_loc=(0.0, -0.18, -0.09), pelvis=(0, 0, 20), spine_01=(12, 0, 8), spine_02=(12, 0, 10), spine_03=(4, 0, 6),
            head=(-8, 0, -12), ik={**AIM_L((0.28, 0.05, 0.92)), **rh((0.10, -0.34, 0.92))})
keys += [(28, ws(step, {'weapon': ((-0.5, 0.5, 0.75), (0, 0, 1))})),
         (31, ws(release, {'weapon': ((0.05, -1, 0.30), (0, 0, 1))})),
         (36, ws(follow, {'weapon': ((0.3, -0.2, -1), (0, -1, 0))})),
         (40, ws(st(legs=SL(ly=-0.24), pelvis_loc=(0.0, -0.14, -0.07)), {'weapon': ((0.1, -0.1, -1), (0, -1, 0))})),
         (43, ws(st(legs=SL(ly=-0.12, lz=0.05), pelvis_loc=(0.0, -0.06, -0.06)), HANG)),
         (46, ws(STANCE, HANG)), (52, ws(STANCE, HANG))]
TA.make_clip_baked(rig, 'AN_Slinger_Attack', keys, base=BASE)

# AN_Slinger_Death: the hit spins him (hips turn), legs fold, he drops onto his left side
hit = st(legs=SL(ry=0.08), pelvis_loc=(0.02, 0.06, -0.05), pelvis=(0, 0, 10), spine_02=(-16, 0, 18), head=(-14, 0, 20),
         ik={'L': ((0.34, 0.05, 1.20), (0.6, 0.2, 0.9)), 'R': ((-0.40, 0.05, 1.10), (-0.7, 0.2, 0.9))})
fold = {'spine_02': (14, 0, 10), 'spine_01': (10, 0, 6), 'head': (14, 0, 10), 'pelvis_loc': (0.04, 0.08, -0.12), 'pelvis': (0, -10, 25),
        'L_thigh': (-60, 0, 0), 'L_calf': (100, 0, 0), 'L_foot': (-30, 0, 0), 'R_thigh': (-35, 0, 0), 'R_calf': (110, 0, 0), 'R_foot': (-40, 0, 0)}
side = {'pelvis': (0, 80, 30), 'pelvis_loc': (0.18, 0.06, -0.42), 'spine_02': (6, 0, 0), 'head': (0, 14, 8),
        'L_thigh': (-18, 0, 0), 'L_calf': (30, 0, 0), 'R_thigh': (-58, 0, 0), 'R_calf': (78, 0, 0), 'R_foot': (-20, 0, 0),
        'L_upperarm': (0, -50, 30), 'L_forearm': (0, 0, -40), 'R_upperarm': (0, 10, 40), 'R_forearm': (0, 0, 30)}
side = TA.grounded(rig, body, side, BASE, 0.005)
fold = TA.grounded(rig, body, fold, BASE, 0.0)
side_mid = TA.grounded(rig, body, dict(side, pelvis=(0, 45, 28)), BASE, 0.0)
fall_mid = TA.grounded(rig, body, TA.blend_specs(fold, side_mid, 0.5), BASE, 0.0)
TA.make_clip_baked(rig, 'AN_Slinger_Death', [(0, ws(STANCE, HANG)), (7, ws(hit, {'weapon': ((-0.5, 0.3, -1), (0, -1, 0))})),
                            (24, ws(fold, {'weapon': ((-0.6, 0.3, -1), (0, -1, 0))})),
                            (28, ws(fall_mid, {'weapon': ((-0.8, 0.3, -0.7), (0, -1, 0))})),
                            (31, ws(TA.grounded(rig, body, TA.blend_specs(fall_mid, side_mid, 0.5), BASE, 0.0), {'weapon': ((-0.9, 0.3, -0.55), (0, -1, 0))})),
                            (34, ws(side_mid, {'weapon': ((-1, 0.3, -0.4), (0, 0, 1))})),
                            (38, ws(TA.grounded(rig, body, TA.blend_specs(side_mid, side, 0.5), BASE, 0.002), {'weapon': ((-1, 0.4, -0.2), (0, 0, 1))})),
                            (42, ws(side, {'weapon': ((-1, 0.5, 0.0), (0, 0, 1))})), (60, ws(side, {'weapon': ((-1, 0.5, 0.0), (0, 0, 1))}))], base=BASE)

# death: exact floor contact every frame once he is going down (no float between keys, never below the floor)
dact = bpy.data.actions['AN_Slinger_Death']; rig.animation_data.action = dact
pel = rig.pose.bones['pelvis']; Bp = rig.data.bones['pelvis'].matrix_local.to_3x3().inverted()
for f in range(0, int(dact.frame_range[1]) + 1):
    sc.frame_set(f); ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
    c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c); mz = float(c.reshape(-1, 3)[:, 2].min()); ev.to_mesh_clear()
    if mz < -0.002 or (f >= 26 and mz > 0.002):
        pel.location = pel.location + Bp @ Vector((0, 0, -mz)); pel.keyframe_insert('location', frame=f)
rig.animation_data.action = None
# QC: floor contact
qc = {}
for act in [a for a in bpy.data.actions]:
    rig.animation_data.action = act; zs = []
    for f in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1, 4):
        sc.frame_set(f); ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
        c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c); zs.append(round(float(c.reshape(-1, 3)[:, 2].min()) * 100, 1)); ev.to_mesh_clear()
    qc[act.name] = zs
TA.apply_pose(rig, {})
for act in list(bpy.data.actions):
    tr = rig.animation_data.nla_tracks.new(); tr.name = act.name; st = tr.strips.new(act.name, int(act.frame_range[0]), act); st.name = act.name
rig.animation_data.action = None
os.makedirs(f'{A}/blend', exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{A}/blend/slinger_anim.blend', compress=True)
bpy.ops.object.select_all(action='DESELECT')
for o in (rig, body, sling): o.select_set(True)
glb = f'{A}/Slinger_anim.glb'
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=True,
                          export_animation_mode='NLA_TRACKS', export_force_sampling=True)
print('SLINGER', json.dumps({'unweighted': unweighted, 'knee_verts': knees_fixed, 'floor_cm': qc, 'walk': winfo, 'glb_mb': round(os.path.getsize(glb) / 1e6, 2)}))
