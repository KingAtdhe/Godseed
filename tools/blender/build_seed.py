"""Ember Seed: rigid rig (root > seed) so it can bob/turn above the altar; clips Idle, Hit, Death. Export GLB.
The seed sits in the altar cup: place the seed's origin at the altar's cup height (SM_Ember_Altar top) in the scene.
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
import troop_anim as TA

A = '/home/claude/godseed/art/ember_seed'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = 30
bpy.ops.import_scene.gltf(filepath=f'{A}/SM_Ember_Seed.glb')
seed = [o for o in bpy.data.objects if o.type == 'MESH'][0]; seed.parent = None
arm = bpy.data.armatures.new('ARM_Ember_Seed'); rig = bpy.data.objects.new('ARM_Ember_Seed', arm); sc.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
r = arm.edit_bones.new('root'); r.head = (0, 0, 0); r.tail = (0, -0.2, 0)
b = arm.edit_bones.new('seed'); b.head = (0, 0, 0.25); b.tail = (0, 0, 0.55); b.parent = r
bpy.ops.object.mode_set(mode='OBJECT'); arm.bones['root'].use_deform = False
g = seed.vertex_groups.new(name='seed'); g.add(range(len(seed.data.vertices)), 1.0, 'REPLACE')
seed.parent = rig; am = seed.modifiers.new('Armature', 'ARMATURE'); am.object = rig

TA.make_clip(rig, 'AN_Ember_Seed_Idle', [(0, {}), (45, {'seed@loc': (0, 0, 0.04), 'seed': (2, 0, 6)}),
                           (90, {'seed@loc': (0, 0, 0.0), 'seed': (0, 2, 0)}), (135, {'seed@loc': (0, 0, 0.04), 'seed': (-2, 0, -6)}),
                           (180, {})], loop=True)   # bob + slow sway (a spin would pop when the loop wraps)
TA.make_clip(rig, 'AN_Ember_Seed_Hit', [(0, {}), (3, {'seed': (8, 0, 0), 'seed@loc': (0, 0.03, -0.01)}), (7, {'seed': (-5, 0, 0)}), (12, {'seed': (2, 0, 0)}), (18, {})])
TA.make_clip(rig, 'AN_Ember_Seed_Death', [(0, {}), (6, {'seed': (6, 4, 0), 'seed@loc': (0, 0, 0.03)}), (12, {'seed': (-6, -4, 0)}),
                            (30, {'seed': (14, 8, 20), 'seed@loc': (0, 0, -0.18)}), (45, {'seed': (24, 12, 25), 'seed@loc': (0, 0.02, -0.30)}),
                            (60, {'seed': (24, 12, 25), 'seed@loc': (0, 0.02, -0.30)})])
TA.apply_pose(rig, {})
for act in list(bpy.data.actions):
    tr = rig.animation_data.nla_tracks.new(); tr.name = act.name; st = tr.strips.new(act.name, int(act.frame_range[0]), act); st.name = act.name
rig.animation_data.action = None
os.makedirs(f'{A}/blend', exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{A}/blend/seed_anim.blend', compress=True)
bpy.ops.object.select_all(action='DESELECT'); rig.select_set(True); seed.select_set(True)
glb = f'{A}/Ember_Seed_anim.glb'
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=True,
                          export_animation_mode='NLA_TRACKS', export_force_sampling=True)
print('SEED', json.dumps({'glb_mb': round(os.path.getsize(glb) / 1e6, 2), 'clips': {a.name: list(a.frame_range) for a in bpy.data.actions}}))
