"""Ember Sapling: creature rig (trunk spine, crown, two branch arms, four root feet) with distance weights + masks,
clips Idle / Walk / Attack / Cast / Death, export GLB.
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector
import troop_anim as TA

A = '/home/claude/godseed/art/ember_sapling'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = 30
bpy.ops.import_scene.gltf(filepath=f'{A}/SM_Ember_Sapling.glb')
tree = [o for o in bpy.data.objects if o.type == 'MESH'][0]; tree.parent = None
co = np.empty(len(tree.data.vertices) * 3); tree.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)

def J(x, z, r=0.07):
    """joint at (x, z) on the front plot; y = median depth of the surface around it."""
    m = (np.abs(co[:, 0] - x) < r) & (np.abs(co[:, 2] - z) < r)
    return Vector((x, float(np.median(co[m, 1])) if m.any() else 0.0, z))

tx = 0.01
arm = bpy.data.armatures.new('ARM_Ember_Sapling'); rig = bpy.data.objects.new('ARM_Ember_Sapling', arm); sc.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT'); E = arm.edit_bones
def bone(n, h, t, p=None, c=False):
    b = E.new(n); b.head = Vector(h); b.tail = Vector(t)
    if p: b.parent = E[p]; b.use_connect = c
bone('root', (0, 0, 0), (0, -0.3, 0))
bone('trunk_01', J(tx, 0.18, 0.1), J(tx, 0.50, 0.1), 'root')
bone('trunk_02', E['trunk_01'].tail, J(tx, 0.85, 0.1), 'trunk_01', True)
bone('trunk_03', E['trunk_02'].tail, J(tx, 1.12, 0.1), 'trunk_02', True)
bone('crown', E['trunk_03'].tail, J(tx, 1.58, 0.1), 'trunk_03', True)
bone('L_branch_01', J(0.12, 0.74), J(0.44, 0.73), 'trunk_02')
bone('L_branch_02', E['L_branch_01'].tail, J(0.57, 1.17), 'L_branch_01', True)
bone('R_branch_01', J(-0.08, 0.76), J(-0.34, 0.74), 'trunk_02')
bone('R_branch_02', E['R_branch_01'].tail, J(-0.60, 1.14), 'R_branch_01', True)
for n, d in (('L_root', (1, 0)), ('R_root', (-1, 0)), ('F_root', (0, -1)), ('B_root', (0, 1))):
    bone(n, (tx + 0.10 * d[0], 0.10 * d[1], 0.26), (tx + 0.55 * d[0], 0.50 * d[1], 0.03), 'trunk_01')
bpy.ops.armature.select_all(action='SELECT'); bpy.ops.armature.calculate_roll(type='GLOBAL_NEG_Y')
bpy.ops.object.mode_set(mode='OBJECT'); arm.bones['root'].use_deform = False

# ---- weights: distance to bone segments, region masks, inverse-distance^5, top 4, smoothed ----
defb = [b for b in arm.bones if b.use_deform]
H0 = np.array([list(b.head_local) for b in defb]); T0 = np.array([list(b.tail_local) for b in defb])
d = T0 - H0; L2 = (d * d).sum(1)
t = np.clip((((co[:, None, :] - H0[None]) * d[None]).sum(2)) / L2[None], 0, 1)
D = np.sqrt(((co[:, None, :] - (H0[None] + t[..., None] * d[None])) ** 2).sum(2)) + 1e-3
ang = np.arctan2(co[:, 1], co[:, 0] - tx)
for j, b in enumerate(defb):
    n = b.name
    if 'branch' in n:
        side = 1 if n.startswith('L') else -1
        D[(co[:, 0] - tx) * side < 0.12, j] = 9; D[co[:, 2] < 0.58, j] = 9
    if n.endswith('_root'):
        D[co[:, 2] > 0.34, j] = 9
        a0 = {'L_root': 0, 'F_root': -math.pi / 2, 'R_root': math.pi, 'B_root': math.pi / 2}[n]
        da = np.abs((ang - a0 + math.pi) % (2 * math.pi) - math.pi)
        D[da > 1.2, j] = 9
    if n == 'crown': D[co[:, 2] < 1.0, j] = 9
W = 1.0 / D ** 3
idx = np.argsort(-W, 1)[:, 4:]; np.put_along_axis(W, idx, 0, 1); W /= W.sum(1, keepdims=True)
for j, b in enumerate(defb):
    g = tree.vertex_groups.new(name=b.name)
    for i in np.nonzero(W[:, j] > 0.01)[0]: g.add([int(i)], float(W[i, j]), 'REPLACE')
bpy.ops.object.select_all(action='DESELECT'); tree.select_set(True); bpy.context.view_layer.objects.active = tree
bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
bpy.ops.object.vertex_group_smooth(group_select_mode='ALL', factor=0.5, repeat=5)
bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL', limit=4)
bpy.ops.object.vertex_group_normalize_all(group_select_mode='ALL', lock_active=False)
bpy.ops.object.mode_set(mode='OBJECT')
import humanoid_rig as HR; HR.unify_seam_weights(tree)
tree.parent = rig; am = tree.modifiers.new('Armature', 'ARMATURE'); am.object = rig

# ---- clips (rotations about armature axes: X+ = lean back... see troop_anim) ----
TA.make_clip(rig, 'AN_Ember_Sapling_Idle', [
    (0, {}),
    (45, {'trunk_02': (0, 3, 0), 'trunk_03': (0, 3, 0), 'crown': (0, 4, 2), 'L_branch_01': (0, -6, 0), 'R_branch_01': (0, -4, 0),
          'L_branch_02': (0, -6, 0), 'R_branch_02': (0, -6, 0), 'trunk_01@loc': (0, 0, 0.01)}),
    (90, {}),
], loop=True)
def step(side):   # waddle: lift one root, rock the trunk over the other
    s = 1 if side == 'L' else -1
    return {f'{side}_root': (0, -s * 28, 0), 'trunk_01': (0, -s * 7, 0), 'trunk_02': (0, s * 4, 0), 'crown': (0, s * 4, 0),
            'L_branch_01': (0, -s * 6, 0), 'R_branch_01': (0, -s * 6, 0), 'F_root': (-12, 0, 0), 'B_root': (12, 0, 0),
            'trunk_01@loc': (0, 0, 0.05)}
plant = {'trunk_01@loc': (0, 0, 0.0), 'trunk_02': (6, 0, 0), 'crown': (-4, 0, 0)}
TA.make_clip(rig, 'AN_Ember_Sapling_Walk', [(0, plant), (8, step('L')), (16, plant), (24, step('R')), (32, plant)], loop=True)
raise_ = {'R_branch_01': (0, 30, 20), 'R_branch_02': (0, 20, 30), 'trunk_02': (-8, 0, -12), 'trunk_03': (-6, 0, -6), 'crown': (-6, 0, 0)}
slam = {'R_branch_01': (0, -35, 60), 'R_branch_02': (0, -15, 25), 'trunk_02': (18, 0, 14), 'trunk_03': (10, 0, 8), 'crown': (8, 0, 0),
        'F_root': (-10, 0, 0), 'trunk_01@loc': (0, -0.05, -0.03)}
raise_ = {'R_branch_01': (0, 55, 15), 'R_branch_02': (0, 35, 20), 'L_branch_01': (0, 15, 0), 'trunk_01': (-6, 0, 0), 'trunk_02': (-14, 0, -18),
          'trunk_03': (-8, 0, -10), 'crown': (-10, 0, 0), 'trunk_01@loc': (0, 0.05, 0.04)}
slam_over = dict(slam, **{'trunk_02': (24, 0, 18), 'R_branch_01': (0, -45, 65), 'trunk_01@loc': (0, -0.07, -0.05)})
TA.make_clip(rig, 'AN_Ember_Sapling_Attack', [(0, {}), (11, raise_), (14, raise_), (19, slam_over), (22, slam), (28, slam), (40, {})])   # 5-frame slam (was 3: a 1 m/frame pop)
arms_up = {'L_branch_01': (0, -32, 0), 'L_branch_02': (0, -40, 0), 'R_branch_01': (0, 32, 0), 'R_branch_02': (0, 40, 0),
           'trunk_02': (-8, 0, 0), 'trunk_03': (-6, 0, 0), 'crown': (-10, 0, 0), 'trunk_01@loc': (0, 0, 0.06)}
TA.make_clip(rig, 'AN_Ember_Sapling_Cast', [(0, {}), (14, arms_up), (30, dict(arms_up, crown=(-14, 0, 6))), (48, {})])
# AN_Ember_Sapling_Death (Saba: "needs to fall on the floor"): hit shudder -> it leans, the front roots tear up ->
# the whole tree topples forward -> crashes flat on the ground, branches whip and settle. Root ball, trunk and crown
# all rest on the floor (trunk base 0 cm, mid-trunk ~6 cm, crown ~2 cm); every key grounded.
DOWN = {'trunk_01': (88, 0, 6), 'trunk_02': (-2, 0, 0), 'trunk_03': (-2, 0, 0), 'crown': (8, 0, 0),
        'F_root': (90, 0, 0), 'B_root': (-70, 0, 0), 'L_root': (70, 0, 0), 'R_root': (70, 0, 0),
        'L_branch_01': (0, 25, 10), 'R_branch_01': (0, -25, -10), 'L_branch_02': (0, 15, 0), 'R_branch_02': (0, -15, 0)}
_g = lambda sp, fl=0.0: TA.grounded(rig, tree, sp, None, fl)
_hit = _g({'trunk_02': (-12, 0, 0), 'trunk_03': (-6, 0, 0), 'crown': (-14, 0, 0), 'L_branch_01': (0, -10, 0), 'R_branch_01': (0, 10, 0)})
_lean = _g({'trunk_01': (16, 0, 2), 'trunk_02': (6, 0, 0), 'crown': (6, 0, 0), 'F_root': (14, 0, 0), 'B_root': (-12, 0, 0)})
_fall = _g(dict(TA.blend_specs(_lean, DOWN, 0.55), trunk_01=(55, 0, 4), crown=(-10, 0, 0), trunk_03=(-8, 0, 0)))
_down = _g(DOWN)
_bounce = _g(dict(DOWN, trunk_01=(84, 0, 6), crown=(-6, 0, 0), L_branch_01=(0, 10, 18), R_branch_01=(0, -10, -18)), 0.015)
TA.make_clip_baked(rig, 'AN_Ember_Sapling_Death', [(0, {}), (8, _hit), (16, _lean), (23, _fall), (28, _down), (31, _bounce),
                                                   (35, _down), (60, _down)])

# no frame may push the unit through the floor
_fl = {a.name: TA.clamp_floor(rig, [tree], a, 'trunk_01') for a in list(bpy.data.actions)}
print('FLOORFIX', _fl)
TA.apply_pose(rig, {})
for act in list(bpy.data.actions):
    tr = rig.animation_data.nla_tracks.new(); tr.name = act.name; st = tr.strips.new(act.name, int(act.frame_range[0]), act); st.name = act.name
rig.animation_data.action = None
os.makedirs(f'{A}/blend', exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{A}/blend/sapling_anim.blend', compress=True)
bpy.ops.object.select_all(action='DESELECT'); rig.select_set(True); tree.select_set(True)
glb = f'{A}/Ember_Sapling_anim.glb'
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=True,
                          export_animation_mode='NLA_TRACKS', export_force_sampling=True)
unw = sum(1 for v in tree.data.vertices if not any(g.weight > 1e-4 for g in v.groups))
print('SAPLING', json.dumps({'unweighted': unw, 'bones': len(arm.bones), 'glb_mb': round(os.path.getsize(glb) / 1e6, 2),
                             'clips': {a.name: list(a.frame_range) for a in bpy.data.actions}}))
