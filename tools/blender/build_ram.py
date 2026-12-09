"""Ram: mechanical rig (constraints-free, rigid weights): root > body > 4 wheels + ram (log & ram head).
Clips: Idle, Move (in place, wheels roll 1 rev per 64 f = 1.2 m/s), Attack, Death. Export GLB.
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix, Euler
import troop_anim as TA

A = '/home/claude/godseed/art/ram'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = 30
bpy.ops.import_scene.gltf(filepath=f'{A}/SM_Ram.glb')
body = [o for o in bpy.data.objects if o.type == 'MESH'][0]; body.parent = None
co = np.empty(len(body.data.vertices) * 3); body.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
# ---- level the wagon (Saba: "Ram is floating"): the source mesh is tilted, the back wheels hung 10-12 cm above the floor.
# Fit the plane through the four wheel bottoms, rotate it flat and put the wheels on the floor.
from mathutils import Matrix as _M
_bot = []
for sx_, (lo_, hi_) in ((1, (-1.0, 0.3)), (-1, (-1.0, 0.3)), (1, (0.3, 1.9)), (-1, (0.3, 1.9))):
    c_ = co[(co[:, 0] * sx_ > 0.80) & (co[:, 2] < 0.98) & (co[:, 1] > lo_) & (co[:, 1] < hi_)]
    _bot.append([float(c_[:, 0].mean()), float((c_[:, 1].min() + c_[:, 1].max()) / 2), float(c_[:, 2].min())])
_bot = np.array(_bot); _A = np.c_[np.ones(4), _bot[:, 0], _bot[:, 1]]; _a, _b, _c = np.linalg.lstsq(_A, _bot[:, 2], rcond=None)[0]
_R = Vector((-_b, -_c, 1.0)).normalized().rotation_difference(Vector((0, 0, 1))).to_matrix().to_4x4()
body.data.transform(_R)
co = np.empty(len(body.data.vertices) * 3); body.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
_wb = []
for sx_, (lo_, hi_) in ((1, (-1.0, 0.3)), (-1, (-1.0, 0.3)), (1, (0.3, 1.9)), (-1, (0.3, 1.9))):
    c_ = co[(co[:, 0] * sx_ > 0.80) & (co[:, 2] < 0.98) & (co[:, 1] > lo_) & (co[:, 1] < hi_)]; _wb.append(float(c_[:, 2].min()))
body.data.transform(_M.Translation((0, 0, -float(np.mean(_wb)))))
co = np.empty(len(body.data.vertices) * 3); body.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
LEVEL = {'tilt_deg': round(math.degrees(math.acos(min(1.0, Vector((-_b, -_c, 1.0)).normalized().z))), 2), 'wheel_bottoms_cm_before': [round(z * 100, 1) for z in _bot[:, 2]]}
mn, mx = co.min(0), co.max(0)

# ---- regions: every FACE belongs to exactly one rigid part; the mesh is split along part borders so a spinning
# wheel or swinging log never drags stretched faces of the frame with it ----
import bmesh
WHEELS = {}   # centre (x, y, z) and radius, measured from the outer wheel verts (|x| > 0.8) per side and axle
for nm, sx, (lo, hi) in [('wheel_FL', 1, (-1.0, 0.3)), ('wheel_FR', -1, (-1.0, 0.3)), ('wheel_BL', 1, (0.3, 1.9)), ('wheel_BR', -1, (0.3, 1.9))]:
    c = co[(co[:, 0] * sx > 0.80) & (co[:, 2] < 0.98) & (co[:, 1] > lo) & (co[:, 1] < hi)]
    ctr = np.array([sx * 1.0, (c[:, 1].min() + c[:, 1].max()) / 2, (c[:, 2].min() + c[:, 2].max()) / 2])
    WHEELS[nm] = (ctr, (c[:, 1].max() - c[:, 1].min()) / 2)
bm = bmesh.new(); bm.from_mesh(body.data); bm.faces.ensure_lookup_table()
part = {}
for f in bm.faces:
    c = f.calc_center_median(); p_ = 'body'
    for nm, (ctr, r) in WHEELS.items():
        if c.x * np.sign(ctr[0]) > 0.88 and math.hypot(c.y - ctr[1], c.z - ctr[2]) < r * 1.06:
            p_ = nm; break
    if p_ == 'body' and c.y < -0.70 and c.z > 0.80 and not (c.y > -1.08 and c.z < 1.35):   # head + chains; the log stub stays on the wagon
        p_ = 'ram'
    if p_ == 'body' and c.z > 1.42:                     # roof: its own rigid part so it can come off in the death
        p_ = 'roof'
    part[f.index] = p_
cut = [e for e in bm.edges if len(e.link_faces) == 2 and part[e.link_faces[0].index] != part[e.link_faces[1].index]]
bmesh.ops.split_edges(bm, edges=cut)
bm.faces.ensure_lookup_table()
vpart = {}
for f in bm.faces:
    for v in f.verts: vpart[v.index] = part[f.index]
bm.to_mesh(body.data); bm.free()
wheels = {nm: (None, WHEELS[nm][0], WHEELS[nm][1]) for nm in WHEELS}
ram_pivot = Vector((0, -0.60, 2.25))  # chains hang from the front roof beam

arm = bpy.data.armatures.new('ARM_Ram'); rig = bpy.data.objects.new('ARM_Ram', arm); sc.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
E = arm.edit_bones
def bone(n, h, t, p=None):
    b = E.new(n); b.head = Vector(h); b.tail = Vector(t)
    if p: b.parent = E[p]
root = bone('root', (0, 0, 0), (0, 0.6, 0))
bone('body', (0, 0, 0.9), (0, 0, 1.6), 'root')
for nm, (m, c, r) in wheels.items():
    bone(nm, c, c + np.array([0.25 * np.sign(c[0]), 0, 0]), 'body')
bone('ram', ram_pivot, ram_pivot + Vector((0, -0.9, 0)), 'body')
bone('roof', (0, 0.4, 1.45), (0, 0.4, 2.0), 'body')
bpy.ops.armature.select_all(action='SELECT'); bpy.ops.armature.calculate_roll(type='GLOBAL_POS_Z')
bpy.ops.object.mode_set(mode='OBJECT')
arm.bones['root'].use_deform = False

vg = {n: body.vertex_groups.new(name=n) for n in ['body', 'ram', 'roof'] + list(wheels)}
for vi, p_ in vpart.items():
    vg[p_].add([vi], 1.0, 'REPLACE')
body.parent = rig
am = body.modifiers.new('Armature', 'ARMATURE'); am.object = rig

# ---- clips ----
def wheels_rot(deg):
    return {n: (deg, 0, 0) for n in wheels}
Z = lambda **kw: kw
TA.make_clip(rig, 'AN_Ram_Idle', [
    (0, {}), (30, {'ram': (2.5, 0, 0), 'body@loc': (0, 0, -0.008)}), (60, {}),
], loop=True)
keys = []
for f in range(0, 65, 8):
    a = 360 * f / 64    # rolling forward (-Y): top of the wheel moves forward = positive rotation about +X (was reversed)
    bob = 0.012 * math.sin(f / 64 * 2 * math.pi * 4)
    s = wheels_rot(a); s['body@loc'] = (0, 0, abs(bob)); s['ram'] = (3 * math.sin(f / 64 * 2 * math.pi * 2), 0, 0)
    keys.append((f, s))
mv = TA.make_clip(rig, 'AN_Ram_Move', keys, loop=True, interp='LINEAR')
TA.make_clip(rig, 'AN_Ram_Attack', [
    (0, {}),
    (12, {'ram': (24, 0, 0), 'body@loc': (0, 0.03, 0), 'body': (-1.5, 0, 0)}),     # crew hauls the log back (head toward the wagon)
    (16, {'ram': (27, 0, 0), 'body@loc': (0, 0.04, 0), 'body': (-2, 0, 0)}),
    (19, {'ram': (-20, 0, 0), 'body@loc': (0, -0.06, -0.01), 'body': (2.5, 0, 0)}),  # fast swing: slam forward
    (21, {'ram': (-15, 0, 0), 'body@loc': (0, -0.03, 0), 'body': (1, 0, 0)}),       # recoil from the impact
    (23, {'ram': (-17, 0, 0), 'body@loc': (0, -0.04, 0)}),
    (34, {'ram': (5, 0, 0)}), (40, {'ram': (-2, 0, 0)}), (48, {}),
])
# AN_Ram_Death (Saba: "should fall apart"): hit jolt -> the front-right wheel snaps off and falls flat -> the chains
# break and the ram head drops nose-first -> the front-left wheel goes -> the wagon crashes onto its belly -> the back
# wheels topple outward -> the roof slides off sideways onto the ground. Every part is rigid and kept on/above the floor
# every frame; every landing puts that part's lowest point exactly on the floor.
VERTS = {}
for n_ in vg:
    gi_ = vg[n_].index
    VERTS[n_] = np.array([list(v.co) for v in body.data.vertices if any(g.group == gi_ and g.weight > 0.5 for g in v.groups)])
CEN = {n_: Vector(VERTS[n_].mean(0).tolist()) for n_ in VERTS}
def T_of(n_, eul, d):
    R = Euler([math.radians(x) for x in eul], 'XYZ').to_matrix().to_4x4()
    return Matrix.Translation(CEN[n_] + Vector(d)) @ R @ Matrix.Translation(-CEN[n_])
def minz(n_, T):
    M = np.array(T); return float((VERTS[n_] @ M[:3, :3].T + M[:3, 3])[:, 2].min())
G = None                                                   # "on the ground" marker for a key's z
PLAN = {   # part: [(frame, (rx, ry, rz) deg, (dx, dy, dz or G))]
    'body':     [(0, (0, 0, 0), (0, 0, 0)), (4, (1.5, 0, 0), (0, 0.04, 0.01)), (8, (0, 0, 0), (0, 0, 0)),
                 (14, (2, -6, 0), (0, 0, -0.10)), (22, (4, -9, 2), (0.02, 0, G)), (25, (3, -7, 2), (0.02, 0, 0.03)),
                 (28, (4, -8, 2), (0.02, 0, G)), (60, (4, -8, 2), (0.02, 0, G))],
    'wheel_FR': [(0, (0, 0, 0), (0, 0, 0)), (8, (0, 0, 0), (0, 0, 0)), (12, (0, -25, 8), (-0.18, -0.05, 0.02)),
                 (19, (0, -88, 14), (-0.45, -0.10, G)), (23, (0, -84, 14), (-0.47, -0.10, 0.02)), (26, (0, -90, 15), (-0.48, -0.10, G)), (60, (0, -90, 15), (-0.48, -0.10, G))],
    'ram':      [(0, (0, 0, 0), (0, 0, 0)), (12, (4, 0, 0), (0, 0, 0.01)), (17, (-12, 0, 3), (0, -0.06, -0.22)),
                 (25, (-48, 0, 10), (0.05, -0.25, G)), (31, (-55, 0, 12), (0.06, -0.29, G)), (60, (-55, 0, 12), (0.06, -0.29, G))],
    'wheel_FL': [(0, (0, 0, 0), (0, 0, 0)), (14, (0, 0, 0), (0, 0, 0)), (18, (0, 25, -8), (0.18, -0.04, 0.0)),
                 (25, (0, 88, -12), (0.45, -0.08, G)), (29, (0, 84, -12), (0.47, -0.08, 0.02)), (32, (0, 90, -12), (0.48, -0.08, G)), (60, (0, 90, -12), (0.48, -0.08, G))],
    'wheel_BR': [(0, (0, 0, 0), (0, 0, 0)), (20, (0, 0, 0), (0, 0, 0)), (26, (0, -30, -6), (-0.20, 0.05, G)),
                 (33, (0, -86, -10), (-0.42, 0.10, G)), (60, (0, -86, -10), (-0.42, 0.10, G))],
    'wheel_BL': [(0, (0, 0, 0), (0, 0, 0)), (22, (0, 0, 0), (0, 0, 0)), (28, (30, 20, 6), (0.16, 0.25, G)),
                 (36, (60, 86, 10), (0.40, 0.45, G)), (60, (60, 86, 10), (0.40, 0.45, G))],
    'roof':     [(0, (0, 0, 0), (0, 0, 0)), (22, (0, 0, 0), (0, 0, 0)), (26, (0, 6, 0), (0.06, 0, 0.02)),
                 (31, (0, 22, 4), (0.42, 0.05, -0.50)), (37, (0, 33, 6), (0.78, 0.08, G)), (60, (0, 33, 6), (0.78, 0.08, G))],
}
def zground(n_, eul, dxy):
    T = T_of(n_, eul, (dxy[0], dxy[1], 0.0)); return -minz(n_, T)
def part_at(n_, f):
    ks = PLAN[n_]
    for (fa, ea, da), (fb, eb, db) in zip(ks, ks[1:]):
        if fa <= f <= fb: break
    else:
        fa, ea, da = fb, eb, db = ks[-1]
    u = 0.0 if fb == fa else (f - fa) / (fb - fa)
    falling = db[2] is G and (da[2] is not G)              # gravity: accelerate into a landing
    us = u * u if falling else u * u * (3 - 2 * u)
    e = [a_ + (b_ - a_) * us for a_, b_ in zip(ea, eb)]
    xy = [da[k] + (db[k] - da[k]) * us for k in (0, 1)]
    za = zground(n_, ea, da) if da[2] is G else da[2]; zb = zground(n_, eb, db) if db[2] is G else db[2]
    z = za + (zb - za) * us
    T = T_of(n_, e, (xy[0], xy[1], z)); mz = minz(n_, T)
    if mz < 0: T = T_of(n_, e, (xy[0], xy[1], z - mz))   # never through the floor
    return T
dact = bpy.data.actions.new('AN_Ram_Death'); rig.animation_data.action = dact
for k_ in [k_ for k_ in TA._LASTQ if k_[0] == rig.name]: del TA._LASTQ[k_]
ORDER = ['body', 'roof', 'ram', 'wheel_FL', 'wheel_FR', 'wheel_BL', 'wheel_BR']
TA.apply_pose(rig, {})
for f in range(0, 61):
    for n_ in ORDER:
        pb = rig.pose.bones[n_]; pb.matrix = part_at(n_, f) @ rig.data.bones[n_].matrix_local; bpy.context.view_layer.update()
    TA.key_all(rig, f)
for fc in TA._fcurves(dact):
    for kp in fc.keyframe_points: kp.interpolation = 'LINEAR'
dact.use_fake_user = True; dact.frame_range = (0, 60); dact.use_frame_range = True
rig.animation_data.action = None; TA.apply_pose(rig, {})
for a in bpy.data.actions:
    if a.name == 'AN_Ram_Move': a.use_cyclic = True

# no frame may push the unit through the floor
_fl = {a.name: TA.clamp_floor(rig, [body], a, 'body') for a in list(bpy.data.actions) if a.name != 'AN_Ram_Death'}
print('FLOORFIX', _fl)
# ---- export ----
TA.apply_pose(rig, {})
for act in [a for a in bpy.data.actions]:
    tr = rig.animation_data.nla_tracks.new(); tr.name = act.name; st = tr.strips.new(act.name, int(act.frame_range[0]), act); st.name = act.name
rig.animation_data.action = None
bpy.ops.object.select_all(action='DESELECT'); rig.select_set(True); body.select_set(True)
glb = f'{A}/Ram_anim.glb'
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=True,
                          export_animation_mode='NLA_TRACKS', export_force_sampling=True)
os.makedirs(f'{A}/blend', exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{A}/blend/ram_anim.blend', compress=True)
info = {'wheels': {k: [round(float(x), 3) for x in v[1]] + [round(float(v[2]), 3)] for k, v in wheels.items()},
        'parts': {k: sum(1 for v in vpart.values() if v == k) for k in set(vpart.values())}, 'glb_mb': round(os.path.getsize(glb) / 1e6, 2),
        'clips': {a.name: list(a.frame_range) for a in bpy.data.actions}}
info['level'] = LEVEL
print('RAM', json.dumps(info))
