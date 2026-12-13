"""make_far_lod.py <in.glb> <out.glb> <target_tris>
A far-view LOD of a game model: the mesh decimated to target_tris, UVs kept, exported WITHOUT images (the game
puts the near model's material on it, so no texture is loaded twice)."""
import sys, bpy
src, out, target = sys.argv[-3], sys.argv[-2], int(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in obs:
    o.select_set(True)
bpy.context.view_layer.objects.active = obs[0]
if len(obs) > 1:
    bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
m = o.modifiers.new('dec', 'DECIMATE')
m.ratio = min(1.0, target / max(tris, 1))
bpy.ops.object.modifier_apply(modifier='dec')
after = sum(len(p.vertices) - 2 for p in o.data.polygons)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_image_format='NONE',
                          export_animations=False)
print('FARLOD', src, tris, '->', after)
