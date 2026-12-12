"""Put a Tripo rig + animations onto our baked low-poly model.

Usage: python3 rig_transfer.py '<json config>'
config keys:
  rig    Tripo rigged GLB (meshopt-decoded) with skin + animation clips
  low    our baked SM_<Name>.glb (game scale, faces -Y, floor origin, full PBR material)
  out    output GLB path (e.g. art/troops/troop_spearmen/SK_Spearmen.glb)
  rot_z  same rot_z that bake_asset.py used for this model (degrees), default 0
  axis   which bbox dimension fits the rig to the low mesh: z (default) or max
  preview optional folder: renders a 4x? strip of frames from each clip (true-colour preview settings)
Pipeline: import rig -> fit armature (rotate, uniform scale, move) so its mesh lands on the low mesh ->
copy skin weights from the rig mesh onto the low mesh (nearest face, interpolated) -> normalise, limit 4 ->
parent low mesh to the armature -> drop the rig mesh -> export armature + low mesh + all clips as GLB.
"""
import sys, os, json, math
import bpy
import numpy as np
from mathutils import Matrix, Vector

C = json.loads(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
log = {}

bpy.ops.import_scene.gltf(filepath=C['rig'])
arm = [o for o in sc.objects if o.type == 'ARMATURE'][0]
rmesh = [o for o in sc.objects if o.type == 'MESH'][0]
rig_objs = set(sc.objects)
arm.data.pose_position = 'REST'; bpy.context.view_layer.update()

bpy.ops.import_scene.gltf(filepath=C['low'])
low = [o for o in sc.objects if o.type == 'MESH' and o not in rig_objs][0]
for o in list(sc.objects):
    if o not in rig_objs and o is not low and o.type != 'MESH':
        bpy.data.objects.remove(o, do_unlink=True)
if low.parent:
    mw = low.matrix_world.copy(); low.parent = None; low.matrix_world = mw

def world_co(o):
    dg = bpy.context.evaluated_depsgraph_get(); e = o.evaluated_get(dg); m = e.to_mesh()
    co = np.empty(len(m.vertices) * 3); m.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    M = np.array(o.matrix_world); co = co @ M[:3, :3].T + M[:3, 3]; e.to_mesh_clear(); return co

lco = world_co(low); lmn, lmx = lco.min(0), lco.max(0)
R = Matrix.Rotation(math.radians(C.get('rot_z', 0)), 4, 'Z')
arm.matrix_world = R @ arm.matrix_world; bpy.context.view_layer.update()
rco = world_co(rmesh); rmn, rmx = rco.min(0), rco.max(0)
ax = C.get('axis', 'z')
rd, ld = rmx - rmn, lmx - lmn
s = (ld.max() / rd.max()) if ax == 'max' else (ld[2] / rd[2])
arm.matrix_world = Matrix.Scale(s, 4) @ arm.matrix_world; bpy.context.view_layer.update()
rco = world_co(rmesh); rmn, rmx = rco.min(0), rco.max(0)
t = Vector(((lmn[0] + lmx[0]) / 2 - (rmn[0] + rmx[0]) / 2, (lmn[1] + lmx[1]) / 2 - (rmn[1] + rmx[1]) / 2, lmn[2] - rmn[2]))
arm.matrix_world = Matrix.Translation(t) @ arm.matrix_world; bpy.context.view_layer.update()
rco = world_co(rmesh); rmn, rmx = rco.min(0), rco.max(0)
log['fit_scale'] = round(s, 4)
log['bbox_err_m'] = [round(float(x), 3) for x in np.abs(np.r_[rmn - lmn, rmx - lmx])]

# ---- skin weights: rig mesh -> low mesh ----
bpy.ops.object.select_all(action='DESELECT')
low.select_set(True); bpy.context.view_layer.objects.active = low
dt = low.modifiers.new('wt', 'DATA_TRANSFER'); dt.object = rmesh; dt.use_object_transform = True
dt.use_vert_data = True; dt.data_types_verts = {'VGROUP_WEIGHTS'}; dt.vert_mapping = 'POLYINTERP_NEAREST'
dt.layers_vgroup_select_src = 'ALL'; dt.layers_vgroup_select_dst = 'NAME'
bpy.ops.object.datalayout_transfer(modifier='wt')
bpy.ops.object.modifier_apply(modifier='wt')
bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL', limit=4)
bpy.ops.object.vertex_group_normalize_all(group_select_mode='ALL', lock_active=False)
w = np.zeros(len(low.data.vertices))
for v in low.data.vertices: w[v.index] = sum(g.weight for g in v.groups)
log['unweighted_verts'] = int((w < 1e-4).sum()); log['low_verts'] = len(w); log['bones'] = len(arm.data.bones)

# parent to armature, keep world placement
bpy.ops.object.select_all(action='DESELECT'); low.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.object.parent_set(type='OBJECT', keep_transform=True)
am = low.modifiers.new('Armature', 'ARMATURE'); am.object = arm
bpy.data.objects.remove(rmesh, do_unlink=True)
arm.data.pose_position = 'POSE'
REN = {'hit_to_body_01': 'hurt', 'fall': 'death', 'cast_a_spell': 'cast'}
for a in bpy.data.actions:
    b = a.name.split(':')[-1]; a.name = REN.get(b, b)
acts = [a.name for a in bpy.data.actions]; log['clips'] = acts

bpy.ops.object.select_all(action='DESELECT'); low.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm
os.makedirs(os.path.dirname(C['out']), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=C['out'], export_format='GLB', use_selection=True, export_yup=True,
                          export_animations=True, export_animation_mode='ACTIONS', export_skins=True,
                          export_force_sampling=True, export_optimize_animation_size=True, export_def_bones=False)
log['glb_mb'] = round(os.path.getsize(C['out']) / 1e6, 2)

# ---- optional preview strip (reimport the exported file so we check what the game gets) ----
if C.get('preview'):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=C['out'])
    arm = [o for o in sc.objects if o.type == 'ARMATURE'][0]; mesh = [o for o in sc.objects if o.type == 'MESH'][0]
    sc.render.engine = 'BLENDER_WORKBENCH'   # fast check render: albedo texture + studio light
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'TEXTURE'; sh.show_object_outline = False
    sh.background_type = 'VIEWPORT'; sh.background_color = (0.27, 0.27, 0.27)
    sc.view_settings.view_transform = 'Standard'
    sc.render.resolution_x = sc.render.resolution_y = 320
    co = world_co(mesh); mn, mx = co.min(0), co.max(0); ctr = (mn + mx) / 2; ext = float((mx - mn).max())
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = ext * 1.6
    d = Vector((0.9, -1.6, 0.6)).normalized() * ext * 4; cam.location = Vector(ctr) + d
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    os.makedirs(C['preview'], exist_ok=True); frames = []
    for act in bpy.data.actions:
        arm.animation_data_create(); arm.animation_data.action = act
        f0, f1 = act.frame_range
        for k in range(4):
            sc.frame_set(int(f0 + (f1 - f0) * k / 4))
            p = os.path.join(C['preview'], f'{act.name}_{k}.png'); sc.render.filepath = p; bpy.ops.render.render(write_still=True); frames.append(p)
    log['preview_frames'] = len(frames)
print('RIGLOG', json.dumps(log))
json.dump(log, open(os.path.splitext(C['out'])[0] + '_rig_report.json', 'w'), indent=1)
