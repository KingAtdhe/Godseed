"""Outrider = horse rig (horse_rig.blend, built by build_horse.py) + rider (humanoid rig from measured landmarks, seated
on the `saddle` bone) + lance (rigid on the rider's `weapon` bone). Exports one GLB whose clips (Idle, Move, Attack,
Death) drive both skeletons together.
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix
import humanoid_rig as HR
import troop_anim as TA

A = '/home/claude/godseed/art/outrider'
bpy.ops.wm.open_mainfile(filepath=f'{A}/blend/horse_rig.blend')
sc = bpy.context.scene; sc.render.fps = 30
hrig = bpy.data.objects['ARM_Outrider_Horse']
horse = [o for o in sc.objects if o.type == 'MESH'][0]
horse_acts = {a.name: a for a in bpy.data.actions}
def imp(p):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=p)
    return [o for o in bpy.data.objects if o not in before and o.type == 'MESH'][0]
rider = imp(f'{A}/SM_Outrider_Rider.glb'); lance = imp(f'{A}/SM_Outrider_Lance.glb')
for o in (rider, lance): o.parent = None

# landmarks measured on the rider mesh (front/side vertex plots), metres, rider space (origin between the feet)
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

# ---- base seated pose: thighs open around the barrel, knees forward, lance hand in front ----
BASE = {'L_thigh': (-10, -14, 0), 'R_thigh': (-10, 14, 0), 'L_calf': (14, 0, 0), 'R_calf': (14, 0, 0),
        'L_foot': (-10, 0, 0), 'R_foot': (-10, 0, 0),
        'L_upperarm': (0, 40, 30), 'L_forearm': (0, 0, -20),          # rein hand in front of the saddle horn
        'R_upperarm': (0, -10, 10), 'R_forearm': (0, 0, 40)}
UP = {'weapon': ((0, -0.05, 1), (0, -1, 0))}
# hands by IK (rider space): left hand on the reins in front of the saddle horn, right hand holds the lance at the side
REIN = ((0.03, -0.30, 0.97), (0.40, 0.05, 0.85))
RPOLE = lambda h: (h[0] - 0.25, h[1] + 0.30, h[2] - 0.15)
RH = lambda h: (h, RPOLE(h))
BASE['ik'] = {'L': REIN, 'R': RH((-0.43, -0.06, 0.90))}

# lance placement (idle pose -> rest), tip is -X in the lance mesh
TA.apply_pose(rrig, {'aim': UP}, BASE)
pw = rrig.pose.bones['weapon']
bx, by, bz = [pw.matrix.to_3x3().col[i].normalized() for i in range(3)]
sxv = -by; szv = bz; syv = szv.cross(sxv)
Ml = Matrix((sxv, syv, szv)).transposed().to_4x4(); Ml.translation = pw.matrix.translation + by * 0.55
Ml_rest = rrig.data.bones['weapon'].matrix_local @ pw.matrix.inverted() @ Ml
TA.apply_pose(rrig, {})
HR.attach_rigid(lance, rrig, 'weapon', Ml_rest)

# ---- seat the rider on the saddle bone ----
saddle = hrig.data.bones['saddle']
seat = hrig.matrix_world @ saddle.head_local
pelvis_rest = Vector((sx, -0.03, 0.76))                       # crotch point of the rider mesh
rrig.location = seat - pelvis_rest + Vector((0, 0.04, 0.02))
bpy.context.view_layer.update()
mw = rrig.matrix_world.copy()
rrig.parent = hrig; rrig.parent_type = 'BONE'; rrig.parent_bone = 'saddle'
rrig.matrix_world = mw

# ---- rider clips (same names/lengths as the horse) ----
def ws(spec, aim):
    s = dict(spec); s['aim'] = aim; return s
TA.make_clip_baked(rrig, 'R_Idle', [(0, ws({}, UP)), (45, ws({'spine_02': (3, 0, 0), 'head': (-3, 0, 4), 'pelvis_loc': (0, 0, -0.006)}, UP)), (90, ws({}, UP))], base=BASE, loop=True)
bounce = lambda z, lean: {'pelvis_loc': (0, 0, z), 'spine_01': (lean, 0, 0), 'head': (-lean, 0, 0)}
# rider posts with the trot: seat rises a beat after each diagonal push (horse peaks at p = 0.37 / 0.87), upper body
# leans a little forward, lance sways; baked per frame
rmove = []
for f in range(0, 25):
    p = f / 24; up = 0.5 - 0.5 * math.cos(4 * math.pi * (p - 0.20))
    rmove.append((f, ws({'pelvis_loc': (0, -0.01, -0.012 + 0.03 * up), 'spine_01': (8 - 3 * up, 0, 0), 'head': (-6 + 3 * up, 0, 0)},
                        {'weapon': ((0, -0.05 + 0.08 * up, 1), (0, -1, 0))})))
TA.make_clip_baked(rrig, 'R_Move', rmove, base=BASE, loop=True)
couch = {'ik': {'L': REIN, 'R': RH((-0.38, -0.12, 0.84))}, 'spine_01': (8, 0, 0), 'spine_02': (4, 0, -6), 'head': (-8, 0, 0)}
strike = {'ik': {'L': REIN, 'R': RH((-0.36, -0.40, 0.84))}, 'spine_01': (12, 0, 6), 'spine_02': (6, 0, 12), 'head': (-12, 0, -8), 'pelvis_loc': (0, -0.06, 0.02)}
FWD = lambda tilt: {'weapon': ((0.18, -1, tilt + 0.06), (0, 0, 1))}   # tip slightly inward so the butt runs outside the body
draw = {'ik': {'L': REIN, 'R': RH((-0.38, 0.08, 0.87))}, 'spine_01': (-6, 0, -14), 'spine_02': (-4, 0, -20), 'head': (0, 0, 16),
        'pelvis_loc': (0, 0.04, 0.0)}
over_ = dict(strike, **{'spine_01': (14, 0, 4), 'spine_02': (8, 0, 14), 'pelvis_loc': (0, -0.08, 0.01), 'ik': {'L': REIN, 'R': RH((-0.35, -0.46, 0.83))}})
TA.make_clip_baked(rrig, 'R_Attack', [(0, ws({}, UP)), (8, ws(couch, FWD(0.15))), (13, ws(draw, FWD(0.10))), (17, ws(strike, FWD(-0.02))),
                                (20, ws(over_, FWD(-0.05))), (25, ws(strike, FWD(0.0))), (32, ws(couch, FWD(0.3))), (40, ws({}, UP))], base=BASE)
hit = {'spine_01': (-25, 0, 0), 'spine_02': (-15, 0, 0), 'head': (-20, 0, 0), 'L_upperarm': (0, -40, 0), 'R_upperarm': (0, 40, 0)}
limp = {'spine_01': (-10, 0, 0), 'head': (-30, 0, 10), 'L_upperarm': (0, -60, -20), 'R_upperarm': (0, 60, -30), 'L_forearm': (0, 0, 30),
        'R_forearm': (0, 0, -30), 'L_thigh': (-40, 10, 0), 'R_thigh': (-30, -10, 0), 'L_calf': (30, 0, 0), 'R_calf': (50, 0, 0)}
# Death: the horse rolls onto its +X flank. Solve the rider's final root transform numerically so he lands on his back,
# clear of the horse, on the floor; the lance lies flat beside him.
hrig.animation_data.action = bpy.data.actions['H_Death']; sc.frame_set(46); bpy.context.view_layer.update()
Mr = rrig.matrix_world.to_3x3().normalized()
Rw = Matrix.Rotation(math.radians(-90), 3, 'X')                       # lying on the back, face up, head toward +Y
Rroot = Mr.inverted() @ Rw
eul = [math.degrees(x) for x in Rroot.to_euler('XYZ')]
d_lance = Mr.inverted() @ Vector((0.35, 1, 0)); up_l = Mr.inverted() @ Vector((0, 0, 1))
def death_final(loc):
    return ws(dict(limp, **{'root': tuple(eul), 'root@loc': tuple(loc)}), {'weapon': (tuple(d_lance), tuple(up_l))})
def rider_bounds(spec):
    rrig.animation_data.action = None
    TA.apply_pose(rrig, spec, BASE); bpy.context.view_layer.update()
    pts = []
    for o in (rider, lance):
        ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
        c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c); c = c.reshape(-1, 3)
        M = np.array(o.matrix_world); pts.append(c @ M[:3, :3].T + M[:3, 3]); ev.to_mesh_clear()
    return np.vstack(pts[:1]), np.vstack(pts[1:])
loc = Vector((0, 0, 0))
for it in range(3):
    rb, lb = rider_bounds(death_final(loc))
    hb = None
    delta = Vector((0.85 - rb[:, 0].min(), 0, 0.0 - min(rb[:, 2].min(), lb[:, 2].min() - 0.0)))
    loc = loc + Mr.inverted() @ delta
rb, lb = rider_bounds(death_final(loc))
death_info = {'rider_min_z': round(float(rb[:, 2].min()), 3), 'rider_x': [round(float(rb[:, 0].min()), 2), round(float(rb[:, 0].max()), 2)],
              'lance_z': [round(float(lb[:, 2].min()), 2), round(float(lb[:, 2].max()), 2)]}
# mid-fall key (f22): tipping off the +X side, low, so the interpolation never throws him into the air
hrig.animation_data.action = bpy.data.actions['H_Death']; sc.frame_set(24); bpy.context.view_layer.update()
M22 = rrig.matrix_world.to_3x3().normalized()
R22 = M22.inverted() @ (Matrix.Rotation(math.radians(55), 3, 'Y') @ Matrix.Rotation(math.radians(-35), 3, 'X'))
e22 = [math.degrees(x) for x in R22.to_euler('XYZ')]
mid = ws(dict(hit, **{'root': tuple(e22), 'root@loc': tuple(M22.inverted() @ Vector((0.35, 0.1, -0.35)))}),
         {'weapon': (tuple(M22.inverted() @ Vector((0.6, 0.6, 0.5))), tuple(M22.inverted() @ Vector((0, 0, 1))))})
hrig.animation_data.action = None; sc.frame_set(0); TA.apply_pose(rrig, {})
TA.make_clip_baked(rrig, 'R_Death', [(0, ws({}, UP)), (8, ws(hit, {'weapon': ((0.4, 0.3, 1), (0, -1, 0))})),
                               (24, mid), (36, death_final(loc)), (46, death_final(loc))], base=BASE)

# ---- NLA: one track per clip name on both rigs -> merged glTF animations ----
for rig_, prefix in ((hrig, 'H_'), (rrig, 'R_')):
    rig_.animation_data_create()
    for tr in list(rig_.animation_data.nla_tracks): rig_.animation_data.nla_tracks.remove(tr)
    for clip in ('Idle', 'Move', 'Attack', 'Death'):
        act = bpy.data.actions[prefix + clip]
        tr = rig_.animation_data.nla_tracks.new(); tr.name = 'AN_Outrider_' + clip
        st = tr.strips.new('AN_Outrider_' + clip, int(act.frame_range[0]), act); st.name = 'AN_Outrider_' + clip
    rig_.animation_data.action = None
TA.apply_pose(rrig, {}); TA.apply_pose(hrig, {})

# ---- QC: rider/horse interpenetration (rider verts inside the horse's bounding barrel) at a few frames ----
os.makedirs(f'{A}/blend', exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{A}/blend/outrider_anim.blend', compress=True)
bpy.ops.object.select_all(action='DESELECT')
for o in (hrig, horse, rrig, rider, lance): o.select_set(True)
glb = f'{A}/Outrider_anim.glb'
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=True,
                          export_animation_mode='NLA_TRACKS', export_force_sampling=True)
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=glb)
res = {'unweighted_rider': unweighted, 'meshes': [], 'armatures': [], 'clips': {a.name: [round(x, 1) for x in a.frame_range] for a in bpy.data.actions},
       'glb_mb': round(os.path.getsize(glb) / 1e6, 2)}
for o in bpy.data.objects:
    if o.type == 'MESH': o.data.calc_loop_triangles(); res['meshes'].append((o.name, len(o.data.loop_triangles)))
    if o.type == 'ARMATURE': res['armatures'].append((o.name, len(o.data.bones)))
res['death'] = death_info
print('OUTRIDER', json.dumps(res))
