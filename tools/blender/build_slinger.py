"""Slinger: humanoid rig (A-pose landmarks measured from the mesh) + sling on the right hand.
Clips: Idle, Walk, Attack (two whirls overhead, then an overarm release), Death. Export GLB + QC report.
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix
import humanoid_rig as HR
import troop_anim as TA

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
    LM[f'{s}_hip'] = J(sg * 0.11, 0.62, 0.06); LM[f'{s}_knee'] = J(sg * 0.15, 0.32, 0.06)
    a = J(sg * 0.15, 0.085, 0.05); LM[f'{s}_ankle'] = a
    ty = toe_y(sg); LM[f'{s}_ball'] = np.array([a[0], ty + 0.06, 0.025]); LM[f'{s}_toe'] = np.array([a[0], ty, 0.012])
rig, lm, unweighted = HR.build(body, 'Slinger', props={'weapon': 1}, lm=LM)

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
    s = dict(spec); s['aim'] = aim; return s
TA.make_clip(rig, 'Idle', [(0, ws({}, HANG)),
                           (30, ws({'spine_02': (2, 0, 0), 'head': (-2, 0, 2), 'pelvis_loc': (0, 0, -0.006), 'L_upperarm': (0, -2, 0)},
                                   {'weapon': ((0.08, -0.12, -1), (0, -1, 0))})),
                           (60, ws({}, HANG))], base=BASE, loop=True)
contact = {'L_thigh': (-26, 0, 0), 'L_calf': (6, 0, 0), 'L_foot': (14, 0, 0), 'R_thigh': (20, 0, 0), 'R_calf': (14, 0, 0), 'R_foot': (-12, 0, 0),
           'pelvis_loc': (0, 0, 0.012), 'spine_01': (4, 0, 2), 'pelvis': (0, 0, -4), 'L_upperarm': (16, 0, 0), 'R_upperarm': (-16, 0, 0)}
passing = {'L_thigh': (-2, 0, 0), 'L_calf': (4, 0, 0), 'R_thigh': (-14, 0, 0), 'R_calf': (52, 0, 0), 'R_foot': (-6, 0, 0),
           'pelvis_loc': (0, 0, 0.035), 'spine_01': (4, 0, 0)}
SW = lambda a: {'weapon': ((0.05, a, -1), (0, -1, 0))}
TA.make_clip(rig, 'Walk', [(0, ws(contact, SW(0.25))), (8, ws(passing, SW(0.05))), (16, ws(TA.mirror(contact), SW(-0.2))),
                           (24, ws(TA.mirror(passing), SW(0.05))), (32, ws(contact, SW(0.25)))], base=BASE, loop=True)

# Attack: hand goes above the head and the sling whirls (2 turns, speeding up), then an overarm release forward
def rh(h): return {'R': (h, (h[0] - 0.35, h[1] + 0.25, h[2] - 0.30))}
stance = {'L_thigh': (-16, 0, 0), 'L_calf': (14, 0, 0), 'R_thigh': (10, 0, 0), 'R_calf': (10, 0, 0), 'pelvis_loc': (0, 0.02, 0.03),
          'spine_02': (-6, 0, -16), 'spine_03': (-4, 0, -6), 'head': (4, 0, 14), 'L_upperarm': (0, -10, -30), 'L_forearm': (0, 0, -30)}
keys = [(0, ws({}, HANG))]
over = (-0.22, 0.02, 1.72)
whirl = list(range(6, 31, 3))
for i, f in enumerate(whirl):
    ang = math.radians(-90 + i * (720 / (len(whirl) - 1)))       # two full turns
    d = (math.cos(ang), math.sin(ang), 0.15)
    hand = (over[0] + 0.06 * math.cos(ang), over[1] + 0.06 * math.sin(ang), over[2])
    keys.append((f, ws(dict(stance, ik=rh(hand)), {'weapon': (d, (0, 0, 1))})))
release = {'L_thigh': (-36, 0, 0), 'L_calf': (30, 0, 0), 'R_thigh': (26, 0, 0), 'R_calf': (6, 0, 0), 'R_foot': (-14, 0, 0),
           'pelvis_loc': (0, -0.14, -0.015), 'spine_01': (8, 0, 10), 'spine_02': (12, 0, 22), 'head': (-10, 0, -20),
           'L_upperarm': (0, 30, 20), 'ik': rh((-0.12, -0.50, 1.38))}
keys += [(34, ws(release, {'weapon': ((0.05, -1, 0.35), (0, 0, 1))})),
         (38, ws(dict(release, ik=rh((-0.08, -0.52, 1.10))), {'weapon': ((0.0, -0.6, -1), (0, -1, 0))})),
         (50, ws({}, HANG))]
TA.make_clip(rig, 'Attack', keys, base=BASE)

hit = {'spine_02': (-14, 0, 6), 'spine_03': (-8, 0, 0), 'head': (-14, 0, 8), 'pelvis_loc': (0, 0.05, -0.02),
       'L_upperarm': (0, -24, 0), 'R_upperarm': (0, 28, 0), 'L_thigh': (6, 0, 0), 'R_thigh': (-10, 0, 0), 'R_calf': (16, 0, 0)}
kneel = {'spine_02': (12, 0, 4), 'spine_01': (10, 0, 0), 'head': (12, 0, 0), 'pelvis_loc': (0, 0.07, -0.08),
         'L_thigh': (-70, 0, 0), 'L_calf': (110, 0, 0), 'L_foot': (-30, 0, 0), 'R_thigh': (-40, 0, 0), 'R_calf': (120, 0, 0), 'R_foot': (-40, 0, 0)}
lying = {'pelvis': (-84, 0, 0), 'pelvis_loc': (0, 0.08, -0.41), 'spine_02': (-4, 0, 0), 'head': (-10, 0, 14),
         'L_thigh': (-8, 0, 6), 'L_calf': (22, 0, 0), 'R_thigh': (-14, 0, -8), 'R_calf': (10, 0, 0),
         'L_upperarm': (0, -30, 20), 'L_forearm': (0, 0, 40), 'R_upperarm': (0, 30, -25), 'R_forearm': (0, 0, -40)}
TA.make_clip(rig, 'Death', [(0, ws({}, HANG)), (8, ws(hit, {'weapon': ((-0.3, 0.3, -1), (0, -1, 0))})),
                            (26, ws(kneel, {'weapon': ((-0.4, 0.2, -1), (0, -1, 0))})),
                            (36, ws(dict(lying, pelvis=(-55, 0, 0), pelvis_loc=(0, 0.1, -0.06)), {'weapon': ((-1, 0.3, -0.3), (0, 0, 1))})),
                            (44, ws(lying, {'weapon': ((-1, 0.4, 0.0), (0, 0, 1))})), (60, ws(lying, {'weapon': ((-1, 0.4, 0.0), (0, 0, 1))}))], base=BASE)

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
print('SLINGER', json.dumps({'unweighted': unweighted, 'floor_cm': qc, 'glb_mb': round(os.path.getsize(glb) / 1e6, 2)}))
