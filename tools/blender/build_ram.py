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

# ---- regions ----
wheel_mask = (np.abs(co[:, 0]) > 0.72) & (co[:, 2] < 0.88)
ymid = float(np.median(co[wheel_mask, 1]))
wheels = {}
for nm, sx, front in [('wheel_FL', 1, True), ('wheel_FR', -1, True), ('wheel_BL', 1, False), ('wheel_BR', -1, False)]:
    m = wheel_mask & (np.sign(co[:, 0]) == sx) & ((co[:, 1] < ymid) if front else (co[:, 1] >= ymid))
    c = co[m]; ctr = np.array([np.mean(c[:, 0]), (c[:, 1].min() + c[:, 1].max()) / 2, (c[:, 2].min() + c[:, 2].max()) / 2])
    wheels[nm] = (m, ctr, (c[:, 2].max() - c[:, 2].min()) / 2)
# ram head + protruding log: everything in front of the frame's front posts, above the axle line
front_post_y = -0.66
ram_w = np.clip((front_post_y - co[:, 1]) / 0.10, 0, 1) * ((co[:, 2] > 0.80) & (co[:, 2] < 2.05))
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
idx = np.arange(len(co))
for nm, (m, c, r) in wheels.items():
    vg[nm].add(idx[m].tolist(), 1.0, 'REPLACE')
wm = np.zeros(len(co), bool)
for nm, (m, c, r) in wheels.items(): wm |= m
rw = np.where(wm, 0, ram_w)
for i in idx[rw > 0]:
    vg['ram'].add([int(i)], float(rw[i]), 'REPLACE')
for i in idx[(~wm) & (rw < 1)]:
    vg['body'].add([int(i)], float(1 - rw[i]), 'REPLACE')
body.parent = rig
am = body.modifiers.new('Armature', 'ARMATURE'); am.object = rig

# ---- clips ----
def wheels_rot(deg):
    return {n: (deg, 0, 0) for n in wheels}
Z = lambda **kw: kw
TA.make_clip(rig, 'Idle', [
    (0, {}), (30, {'ram': (2.5, 0, 0), 'body@loc': (0, 0, -0.008)}), (60, {}),
], loop=True)
keys = []
for f in range(0, 65, 8):
    a = -360 * f / 64   # rolling forward (-Y) = negative rotation about +X
    bob = 0.012 * math.sin(f / 64 * 2 * math.pi * 4)
    s = wheels_rot(a); s['body@loc'] = (0, 0, abs(bob)); s['ram'] = (3 * math.sin(f / 64 * 2 * math.pi * 2), 0, 0)
    keys.append((f, s))
mv = TA.make_clip(rig, 'Move', keys, loop=True, interp='LINEAR')
TA.make_clip(rig, 'Attack', [
    (0, {}),
    (12, {'ram': (24, 0, 0), 'body@loc': (0, 0.03, 0), 'body': (-1.5, 0, 0)}),     # crew hauls the log back (head toward the wagon)
    (16, {'ram': (27, 0, 0), 'body@loc': (0, 0.04, 0), 'body': (-2, 0, 0)}),
    (19, {'ram': (-20, 0, 0), 'body@loc': (0, -0.06, -0.01), 'body': (2.5, 0, 0)}),  # fast swing: slam forward
    (21, {'ram': (-15, 0, 0), 'body@loc': (0, -0.03, 0), 'body': (1, 0, 0)}),       # recoil from the impact
    (23, {'ram': (-17, 0, 0), 'body@loc': (0, -0.04, 0)}),
    (34, {'ram': (5, 0, 0)}), (40, {'ram': (-2, 0, 0)}), (48, {}),
])
TA.make_clip(rig, 'Death', [
    (0, {}),
    (10, {'body': (0, 6, 0), 'body@loc': (0, 0, -0.06), 'wheel_FL': (0, 0, 0)}),
    (24, {'body': (4, 22, 0), 'body@loc': (0.10, 0, -0.30), 'ram': (20, 0, 0), 'wheel_FR@loc': (-0.15, 0, -0.1)}),
    (40, {'body': (6, 18, 0), 'body@loc': (0.10, 0, -0.34), 'ram': (28, 0, 0), 'wheel_FR@loc': (-0.15, 0, -0.1)}),
    (60, {'body': (6, 18, 0), 'body@loc': (0.10, 0, -0.34), 'ram': (28, 0, 0), 'wheel_FR@loc': (-0.15, 0, -0.1)}),
])
for a in bpy.data.actions:
    if a.name == 'Move': a.use_cyclic = True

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
        'ram_verts': int((rw > 0).sum()), 'glb_mb': round(os.path.getsize(glb) / 1e6, 2),
        'clips': {a.name: list(a.frame_range) for a in bpy.data.actions}}
print('RAM', json.dumps(info))
