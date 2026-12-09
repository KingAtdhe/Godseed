"""Close-up renders of suspect spots on a game mesh (rest pose), looking at each spot along its surface normal.
python3 render_spots.py -- <mesh.glb> <out.png> x,y,z [x,y,z ...]
"""
import sys, math
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageDraw
a = sys.argv[sys.argv.index('--') + 1:]
glb, out, spots = a[0], a[1], [Vector([float(v) for v in s.split(',')]) for s in a[2:]]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=glb)
sc = bpy.context.scene; dg = bpy.context.evaluated_depsgraph_get()
obs = [o for o in bpy.data.objects if o.type == 'MESH']
sc.render.engine = 'CYCLES'; sc.cycles.samples = 10; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'AgX'
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.62, 0.62, 0.64, 1)
w.node_tree.nodes['Background'].inputs[1].default_value = 1.2
sc.render.resolution_x = 320; sc.render.resolution_y = 320
tiles = []
for i, p in enumerate(spots):
    best = None
    for o in obs:
        bvh = BVHTree.FromObject(o, dg); loc, nor, fi, d = bvh.find_nearest(o.matrix_world.inverted() @ p)
        if loc is not None and (best is None or d < best[0]): best = (d, o.matrix_world.to_3x3() @ nor)
    n = best[1].normalized() if best else Vector((0, -1, 0))
    for k, dirv in enumerate((n, (n + Vector((0, 0, 0.6))).normalized())):
        c = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(c); c.data.type = 'ORTHO'; c.data.ortho_scale = 0.22
        c.location = p + dirv * 1.5; c.rotation_euler = (p - c.location).to_track_quat("-Z", "Y").to_euler(); c.data.clip_start = 0.05
        sc.camera = c; sc.render.filepath = f'/tmp/claude-0/sp_{i}_{k}.png'; bpy.ops.render.render(write_still=True)
        im = Image.open(sc.render.filepath).convert('RGB'); ImageDraw.Draw(im).text((4, 4), f'{i}:{tuple(round(v,2) for v in p)}', fill=(255, 255, 0)); tiles.append(im)
        bpy.data.objects.remove(c)
cols = 4; rows = (len(tiles) + cols - 1) // cols
S = Image.new('RGB', (320 * cols, 320 * rows))
for j, im in enumerate(tiles): S.paste(im, ((j % cols) * 320, (j // cols) * 320))
S.save(out); print('saved', out)
