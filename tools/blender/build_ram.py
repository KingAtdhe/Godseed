"""Ram: mechanical rig (constraints-free, rigid weights): root > body > 4 wheels + ram (log & ram head).
Clips: Idle, Move (in place, wheels roll 1 rev per 64 f = 1.2 m/s), Attack, Death. Export GLB.
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector
import troop_anim as TA

A = '/home/claude/godseed/art/ram'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = 30
bpy.ops.import_scene.gltf(filepath=f'{A}/SM_Ram.glb')
body = [o for o in bpy.data.objects if o.type == 'MESH'][0]; body.parent = None
co = np.empty(len(body.data.vertices) * 3); body.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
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
bpy.ops.armature.select_all(action='SELECT'); bpy.ops.armature.calculate_roll(type='GLOBAL_POS_Z')
bpy.ops.object.mode_set(mode='OBJECT')
arm.bones['root'].use_deform = False

vg = {n: body.vertex_groups.new(name=n) for n in ['body', 'ram'] + list(wheels)}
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
    a = -360 * f / 64   # rolling forward (-Y) = negative rotation about +X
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
# AN_Ram_Death: the front-right wheel breaks off, the wagon tips onto that corner and the log noses into the ground.
# Every key is grounded (was: the body dropped 34 cm straight down and sank the wheels into the floor).
_RM = [body]
def _g(sp):
    return TA.grounded(rig, _RM[0], sp, None, 0.0)
_k10 = _g({'body': (0, 4, 0), 'wheel_FR': (0, 0, 0)})
_k24 = _g({'body': (4, 14, 0), 'ram': (16, 0, 0), 'wheel_FR@loc': (-0.18, 0, -0.12), 'wheel_FR': (0, -60, 0)})
_k32 = _g({'body': (6, 17, 0), 'ram': (24, 0, 0), 'wheel_FR@loc': (-0.22, 0, -0.16), 'wheel_FR': (0, -82, 0)})
_k40 = _g({'body': (5, 16, 0), 'ram': (22, 0, 0), 'wheel_FR@loc': (-0.22, 0, -0.16), 'wheel_FR': (0, -82, 0)})
TA.make_clip(rig, 'AN_Ram_Death', [(0, {}), (10, _k10), (24, _k24), (32, _k32), (40, _k40), (60, _k40)])
for a in bpy.data.actions:
    if a.name == 'AN_Ram_Move': a.use_cyclic = True

# no frame may push the unit through the floor
_fl = {a.name: TA.clamp_floor(rig, [body], a, 'body') for a in list(bpy.data.actions)}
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
print('RAM', json.dumps(info))
