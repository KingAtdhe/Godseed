"""Militia (v2, blender-skills pipeline + pose/animation brief): quad-retopo body, rig, spear (R hand) + shield (L hand),
STANCE blueprint validated first, then AN_Militia_Idle / _Walk / _Attack / _Death built from it with IK-planted feet.
python3 build_militia.py
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix
import humanoid_rig as HR
import troop_anim as TA
import locomotion as LOC

A = '/home/claude/godseed/art/militia'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = 30
def imp(p):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=p)
    return [o for o in bpy.data.objects if o not in before and o.type == 'MESH'][0]
body = imp(f'{A}/SM_Militia.glb'); spear = imp(f'{A}/SM_Militia_Spear.glb'); shield = imp(f'{A}/SM_Militia_Shield.glb')
for o in (body, spear, shield):
    o.parent = None
rig, lm, unweighted = HR.build(body, 'Militia', props={'weapon': 1, 'shield': 1})
# move the prop bones onto the real fist centres (mean of the verts each hand bone owns), so the spear shaft runs
# through the closed right fist and the shield grip sits in the left fist
def fist(side):
    gidx = body.vertex_groups[f'{side}_hand'].index
    pts = [v.co for v in body.data.vertices if any(g.group == gidx and g.weight > 0.6 for g in v.groups)]
    return sum(pts, Vector()) / len(pts)
fR, fL = fist('R'), fist('L')
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
eb = rig.data.edit_bones
d = eb['weapon'].tail - eb['weapon'].head; eb['weapon'].head = fR; eb['weapon'].tail = fR + d
d = eb['shield'].tail - eb['shield'].head; eb['shield'].head = fL; eb['shield'].tail = fL + d
eb['shield'].parent = eb['L_hand']
bpy.ops.object.mode_set(mode='OBJECT')
info = {'unweighted_verts': unweighted, 'landmarks': {k: [round(float(x), 3) for x in v] if hasattr(v, '__len__') else round(float(v), 3) for k, v in lm.items()}}

# ---------------- poses ----------------
BASE = {  # relaxed stance from the T-pose: shield arm bent forward, spear hand in front of the hip
    'L_upperarm': (0, 74, 8), 'L_forearm': (0, 0, -75), 'L_hand': (0, 0, 0),
    'R_upperarm': (0, -72, -6), 'R_forearm': (0, 0, 70), 'R_hand': (0, 0, 0),
    'L_clavicle': (0, 6, 0), 'R_clavicle': (0, -6, 0),
}
SPEAR_UP = {'weapon': ((0, -0.08, 1), (0, -1, 0))}
SPEAR_FWD = lambda tilt=0.05: {'weapon': ((0, -1, -tilt), (0, 0, 1))}

# place the props in the IDLE pose, then map back to the rest pose so they are rigid children of their bones
TA.apply_pose(rig, {'aim': {'weapon': SPEAR_UP['weapon']}}, BASE)
pw = rig.pose.bones['weapon']; ps = rig.pose.bones['shield']
def to_rest(pb, M_world):
    return rig.data.bones[pb.name].matrix_local @ pb.matrix.inverted() @ M_world
# spear: tip is -X in the spear mesh; grip ~0.3 m below the spear's centre
g = pw.matrix.translation; ydir = pw.matrix.to_3x3().col[1].normalized()
# spear frame: spear local -X (tip) -> bone Y (aim direction), spear local Z -> bone Z, Y = Z x X
bx, by, bz = [pw.matrix.to_3x3().col[i].normalized() for i in range(3)]
sx = -by; sz = bz; sy = sz.cross(sx)
SPEAR_SCALE = 1.9 / 2.2   # 1.9 m spear reads better next to a 1.75 m soldier
Ms = Matrix((sx, sy, sz)).transposed().to_4x4() @ Matrix.Scale(SPEAR_SCALE, 4); Ms.translation = g + by * 0.50   # hand on the leather grip wrap
SHIELD_OFF = 0.16   # board back plane ~6 cm in front of the fist centre, so the fist stays behind the board
# shield: face (-Y in mesh) looks forward-left, centred just outside the forearm
# shield: boss in front of the left fist (the fist holds the grip behind the boss), face looking forward-left
grip = ps.matrix.translation
n = Vector((0.45, -0.89, 0)).normalized(); up = Vector((0, 0, 1))
yax = -n; xax = yax.cross(up).normalized(); zax = xax.cross(yax)
Mh = Matrix((xax, yax, zax)).transposed().to_4x4(); Mh.translation = grip + n * SHIELD_OFF
Ms_rest = to_rest(pw, Ms); Mh_rest = to_rest(ps, Mh)
SHIELD_N_LOCAL = tuple(ps.matrix.to_3x3().inverted() @ n)   # shield face normal in the shield bone's frame
TA.apply_pose(rig, {})  # back to rest
HR.attach_rigid(spear, rig, 'weapon', Ms_rest)
HR.attach_rigid(shield, rig, 'shield', Mh_rest)

# ---------------- STANCE blueprint (docs/blueprints/militia.md) ----------------
# Peasant levy, defensive: shield side (left) leads, spear side (right) back; weight ~55 % on the front foot.
RF = LOC.rest_feet(rig)
def ank(side, dx=0, dy=0, dz=0):
    a = RF[side]['ankle']; return (a.x + dx, a.y + dy, a.z + dz)
STANCE_LEGS = lambda **o: {'L': LOC.leg(rig, 'L', tuple(LOC.rolled(rig, 'L', 0.03, -0.14 + o.get('ly', 0), o.get('lz', 0), o.get('lp', 0))), o.get('lp', 0), 8),
                           'R': LOC.leg(rig, 'R', tuple(LOC.rolled(rig, 'R', -0.03, 0.12 + o.get('ry', 0), o.get('rz', 0), o.get('rp', 0))), o.get('rp', 0), 22)}
STANCE = {'legs': STANCE_LEGS(), 'pelvis_loc': (0.008, -0.01, -0.035), 'pelvis': (0, 0, -8), 'spine_01': (4, 0, 4),
          'spine_02': (2, 0, 3), 'head': (-2, 0, 1)}
def ws(spec, aim):
    s_ = dict(spec); s_['aim'] = aim; return s_
def st(**kw):
    s_ = dict(STANCE); s_.update(kw); return s_

# AN_Militia_Idle: breathing (2 breaths), small weight shift over the front foot, head glance; feet stay planted (IK)
idle_keys = []
for f in range(0, 91, 6):
    p = f / 90
    br = math.sin(2 * math.pi * 2 * p)
    idle_keys.append((f, ws(st(pelvis_loc=(0.008 + 0.010 * math.sin(2 * math.pi * p), -0.01 - 0.008 * math.sin(2 * math.pi * p), -0.035 - 0.004 * br),
                               spine_03=(1.2 * br, 0, 0), head=(-2, 0, 1 + 5 * math.sin(2 * math.pi * p + 1.0))),
                            {'weapon': ((0.02 * math.sin(2 * math.pi * p), -0.08, 1), (0, -1, 0))})))
idle = TA.make_clip_baked(rig, 'AN_Militia_Idle', idle_keys, base=BASE, loop=True)

# AN_Militia_Walk: in place, 32 f, 0.5 m steps (engine moves the unit at the reported speed); gear arms swing little
wk, winfo = LOC.walk_keys(rig, frames=32, stride=0.50, lift=0.09, arm_swing=6, toe_out=8,
                          extra=lambda p: {'aim': {'weapon': ((0.0, -0.10 - 0.05 * math.cos(2 * math.pi * p), 1), (0, -1, 0))},
                                           'spine_01': (5, 0, 0)})
walk = TA.make_clip(rig, 'AN_Militia_Walk', wk, base=BASE, loop=True, interp='LINEAR')   # baked every frame: linear keeps the ground speed exact

# AN_Militia_Attack: guard -> wind-up (weight back) -> 4-frame lunge thrust (front foot steps 22 cm, back leg drives,
# torso uncoils, arm extends) -> overshoot -> hold -> step back -> stance. Hands by IK, feet by IK.
POLE = lambda h: (h[0] - 0.35, h[1] + 0.30, h[2] - 0.45)
def hand(h): return {'R': (h, POLE(h))}
guard = st(legs=STANCE_LEGS(), pelvis_loc=(0.01, 0.0, -0.06), spine_02=(4, 0, -6), L_upperarm=(0, 0, -8), ik=hand((-0.28, -0.20, 0.98)))
windup = st(legs=STANCE_LEGS(), pelvis_loc=(0.0, 0.07, -0.08), pelvis=(0, 0, -14), spine_01=(-4, 0, -12), spine_02=(-4, 0, -22),
            spine_03=(0, 0, -6), head=(0, 0, 20), L_upperarm=(0, 0, -14), ik=hand((-0.33, 0.12, 0.98)))
step_mid = st(legs=STANCE_LEGS(ly=-0.11, lz=0.06, lp=8), pelvis_loc=(0.0, -0.10, -0.08), pelvis=(0, 0, -4), spine_01=(4, 0, 0),
              spine_02=(4, 0, 4), ik=hand((-0.27, -0.25, 1.0)))
strike = st(legs=STANCE_LEGS(ly=-0.22, rp=-22), pelvis_loc=(0.0, -0.24, -0.11), pelvis=(0, 0, 6), spine_01=(10, 0, 10),
            spine_02=(10, 0, 20), spine_03=(4, 0, 6), head=(-8, 0, -24), L_upperarm=(0, 6, -4), ik=hand((-0.26, -0.56, 1.02)))
over = dict(strike, spine_02=(12, 0, 24), pelvis_loc=(0.0, -0.27, -0.12), ik=hand((-0.25, -0.62, 1.0)))
back_mid = st(legs=STANCE_LEGS(ly=-0.10, lz=0.05), pelvis_loc=(0.0, -0.08, -0.07), ik=hand((-0.27, -0.25, 1.0)))
attack = TA.make_clip_baked(rig, 'AN_Militia_Attack', [
    (0, ws(STANCE, {'weapon': SPEAR_UP['weapon']})),
    (10, ws(guard, {'weapon': ((0.16, -1, 0.2), (0, 0, 1))})),
    (17, ws(windup, {'weapon': ((0.18, -1, 0.10), (0, 0, 1))})),
    (19, ws(step_mid, {'weapon': ((0.18, -1, 0.10), (0, 0, 1))})),
    (21, ws(strike, {'weapon': ((0.16, -1, 0.08), (0, 0, 1))})),
    (24, ws(over, {'weapon': ((0.16, -1, 0.06), (0, 0, 1))})),
    (30, ws(strike, {'weapon': ((0.16, -1, 0.10), (0, 0, 1))})),
    (32, ws(dict(strike, legs=STANCE_LEGS(ly=-0.22, lz=0.04, rp=-10)), {'weapon': ((0.16, -1, 0.12), (0, 0, 1))})),   # lift first
    (35, ws(back_mid, {'weapon': ((0.16, -1, 0.2), (0, 0, 1))})),
    (37, ws(dict(guard, legs=STANCE_LEGS(lz=0.03)), {'weapon': ((0.16, -1, 0.2), (0, 0, 1))})),                       # then set down
    (39, ws(guard, {'weapon': ((0.16, -1, 0.2), (0, 0, 1))})),
    (48, ws(STANCE, {'weapon': SPEAR_UP['weapon']})),
], base=BASE)

# AN_Militia_Death: hit (stagger, back foot steps back) -> knees buckle -> falls onto his back; spear and shield clear
hit = st(legs=STANCE_LEGS(ry=0.10), pelvis_loc=(0, 0.08, -0.05), spine_02=(-14, 0, 6), spine_03=(-8, 0, 0), head=(-14, 0, 8),
         L_upperarm=(0, -20, 0), R_upperarm=(0, 24, 0))
hit_mid = st(legs=STANCE_LEGS(ry=0.05, rz=0.05), pelvis_loc=(0, 0.05, -0.04), spine_02=(-8, 0, 4))
kneel = {'spine_02': (12, 0, 4), 'spine_01': (10, 0, 0), 'head': (12, 0, 0), 'pelvis_loc': (0, 0.10, -0.25),
         'L_thigh': (-70, 0, 0), 'L_calf': (110, 0, 0), 'L_foot': (-30, 0, 0), 'R_thigh': (-40, 0, 0), 'R_calf': (120, 0, 0), 'R_foot': (-40, 0, 0),
         'L_upperarm': (0, 6, 0), 'R_upperarm': (0, 10, 0)}
lying = {'pelvis': (-84, 0, 0), 'pelvis_loc': (0, 0.10, -0.66), 'spine_02': (-4, 0, 0), 'head': (-10, 0, 14),
         'L_thigh': (-8, 0, 6), 'L_calf': (22, 0, 0), 'R_thigh': (-14, 0, -8), 'R_calf': (10, 0, 0),
         'L_upperarm': (0, -50, 20), 'L_forearm': (0, 0, 55), 'R_upperarm': (0, 40, -25), 'R_forearm': (0, 0, -40)}
kneel = TA.grounded(rig, body, kneel, BASE, 0.0)
lying = TA.grounded(rig, body, lying, BASE, 0.004)
# from the kneel he sits back onto his heels (31), then rolls onto his back with the knees still bent (36) and the legs
# slide out straight (44). (The old in-between averaged kneel + lying: legs straightened and he stood back up at f31.)
fall_mid = TA.grounded(rig, body, dict(kneel, pelvis=(-28, 0, 0), spine_01=(-6, 0, 0), spine_02=(-4, 0, 4), head=(10, 0, 0),
                                       L_thigh=(-78, 0, 6), L_calf=(108, 0, 0), R_thigh=(-62, 0, -6), R_calf=(112, 0, 0),   # less extreme fold: no crotch tear
                                       L_upperarm=(0, -20, 0), R_upperarm=(0, 26, 0)), BASE, 0.0)
lying_mid = TA.grounded(rig, body, dict(lying, pelvis=(-62, 0, 0), L_thigh=(-75, 0, 4), L_calf=(95, 0, 0), R_thigh=(-60, 0, -6),
                                        R_calf=(85, 0, 0), head=(-4, 0, 8)), BASE, 0.0)
death = TA.make_clip_baked(rig, 'AN_Militia_Death', [
    (0, ws(STANCE, {'weapon': SPEAR_UP['weapon']})),
    (4, ws(hit_mid, {'weapon': ((-0.15, 0.1, 1), (0, -1, 0))})),
    (8, ws(hit, {'weapon': ((-0.25, 0.15, 1), (0, -1, 0))})),
    (26, ws(kneel, {'weapon': ((-0.75, -0.25, 0.6), (0, 0, 1))})),
    (31, ws(fall_mid, {'weapon': ((-0.9, 0.0, 0.45), (0, 0, 1))})),
    (36, ws(lying_mid, {'weapon': ((-1, 0.2, 0.3), (0, 0, 1))})),
    (44, ws(dict(lying, align={'shield': (SHIELD_N_LOCAL, (0.15, 0, 1))}), {'weapon': ((-1, 0.35, -0.04), (0, 0, 1))})),
    (60, ws(dict(lying, align={'shield': (SHIELD_N_LOCAL, (0.15, 0, 1))}), {'weapon': ((-1, 0.35, -0.04), (0, 0, 1))})),
], base=BASE)
info['walk'] = winfo; info['root_motion'] = 'none (in place); engine moves the unit'

# ---------------- QC: floor contact per clip ----------------
deps = bpy.context.evaluated_depsgraph_get
def min_z(frame, act):
    rig.animation_data.action = act; sc.frame_set(frame)
    ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); ev.to_mesh_clear()
    return float(co.reshape(-1, 3)[:, 2].min())
qc = {}
for act in (idle, walk, attack, death):
    fr = range(int(act.frame_range[0]), int(act.frame_range[1]) + 1, 4)
    qc[act.name] = {'body_min_z_cm': [round(min_z(f, act) * 100, 1) for f in fr]}
info['qc'] = qc

# ---------------- export ----------------
for o in (body, spear, shield):
    o.data.name = o.name
rig.animation_data.action = idle; sc.frame_set(0)
# no frame may push the unit through the floor
_fl = {a.name: TA.clamp_floor(rig, [body, spear, shield], a, 'pelvis') for a in list(bpy.data.actions)}   # props too
print('FLOORFIX', _fl)

TA.apply_pose(rig, {})
for t in [rig.animation_data]:
    pass
# push each action to an NLA track so the exporter writes all clips
for act in (idle, walk, attack, death):
    tr = rig.animation_data.nla_tracks.new(); tr.name = act.name; st = tr.strips.new(act.name, int(act.frame_range[0]), act); st.name = act.name
    tr.mute = False
rig.animation_data.action = None
bpy.ops.object.select_all(action='DESELECT')
for o in (rig, body, spear, shield): o.select_set(True)
glb = f'{A}/Militia_anim.glb'
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=True,
                          export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_frame_range=False)
os.makedirs(f'{A}/blend', exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{A}/blend/militia_anim.blend', compress=True)

# validation reimport
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
meshes = []
for o in bpy.data.objects:
    if o.type == 'MESH':
        o.data.calc_loop_triangles(); meshes.append((o.name, len(o.data.loop_triangles)))
info['reimport'] = {'meshes': meshes, 'bones': [len(o.data.bones) for o in bpy.data.objects if o.type == 'ARMATURE'],
                    'clips': {a.name: [round(x, 1) for x in a.frame_range] for a in bpy.data.actions},
                    'glb_mb': round(os.path.getsize(glb) / 1e6, 2)}
json.dump(info, open(f'{A}/Militia_report.json', 'w'), indent=1)
print('MILITIA', json.dumps({k: v for k, v in info.items() if k != 'landmarks'}))
