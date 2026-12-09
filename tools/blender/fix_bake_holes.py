"""Repair bake misses on a baked low-poly asset: texels inside the UV islands that came out pure black (the bake ray
found no high-poly surface, e.g. where retopology closed a slit or notch) are re-coloured from the CLOSEST point on the
high-poly source instead of a ray hit. Also writes a QC image of the repaired texels.

python3 fix_bake_holes.py <low.glb> <high_src.glb> <BC.png> [size_m=1.7]
The low GLB is re-exported with the repaired base-colour texture (same path), and the PNG is overwritten.
"""
import sys, math
import bpy, bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
from PIL import Image

a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
LOW, HIGH, BC = a[0], a[1], a[2]
SIZE = float(a[3]) if len(a) > 3 else 1.7

bpy.ops.wm.read_factory_settings(use_empty=True)
# ---- high: normalise exactly like bake_asset (height SIZE, centred in xy, feet on the floor) ----
bpy.ops.import_scene.gltf(filepath=HIGH)
hs = [o for o in bpy.data.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in hs: o.select_set(True)
bpy.context.view_layer.objects.active = hs[0]
if len(hs) > 1: bpy.ops.object.join()
high = bpy.context.view_layer.objects.active
high.parent = None; bpy.context.view_layer.update()
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
H = np.array([v.co for v in high.data.vertices]); lo, hi = H.min(0), H.max(0)
s = SIZE / (hi[2] - lo[2])
high.data.transform(__import__('mathutils').Matrix.Diagonal((s, s, s, 1)))
H = np.array([v.co for v in high.data.vertices]); lo, hi = H.min(0), H.max(0)
high.data.transform(__import__('mathutils').Matrix.Translation(Vector((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2]))))
high.data.update()
# high texture
himg = None
for n in high.active_material.node_tree.nodes:
    if n.type == 'BSDF_PRINCIPLED':
        l = n.inputs['Base Color'].links
        if l: himg = l[0].from_node.image
HW, HH = himg.size; HP = np.array(himg.pixels[:], dtype=np.float32).reshape(HH, HW, 4)
hme = high.data; hme.calc_loop_triangles()
huv = hme.uv_layers.active.data
tri_of_poly = {}
for t in hme.loop_triangles: tri_of_poly.setdefault(t.polygon_index, []).append(t)
bvh = BVHTree.FromObject(high, bpy.context.evaluated_depsgraph_get())

# ---- low ----
before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=LOW)
low = [o for o in bpy.data.objects if o not in before and o.type == 'MESH'][0]
low.parent = None; bpy.context.view_layer.update()
Mlow = low.matrix_world.copy()
lme = low.data; lme.calc_loop_triangles(); luv = lme.uv_layers.active.data
img = Image.open(BC).convert('RGBA'); A = np.array(img).astype(np.float32) / 255.0   # top row first
TH, TW = A.shape[:2]
black = A[:, :, :3].max(2) < 0.012

fixed = 0; seen = np.zeros_like(black)
for t in lme.loop_triangles:
    uv = np.array([luv[l].uv[:] for l in t.loops]); P = [Mlow @ lme.vertices[v].co for v in t.vertices]
    px = uv[:, 0] * TW; py = (1 - uv[:, 1]) * TH
    x0, x1 = int(max(0, math.floor(px.min()))), int(min(TW - 1, math.ceil(px.max())))
    y0, y1 = int(max(0, math.floor(py.min()))), int(min(TH - 1, math.ceil(py.max())))
    if x1 < x0 or y1 < y0: continue
    sub = black[y0:y1 + 1, x0:x1 + 1]
    if not sub.any(): continue
    ys, xs = np.nonzero(sub); xs = xs + x0 + 0.5; ys = ys + y0 + 0.5
    (ax, ay), (bx, by), (cx, cy) = zip(px, py)
    den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if abs(den) < 1e-12: continue
    w0 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / den
    w1 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / den
    w2 = 1 - w0 - w1
    inside = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
    for X, Y, b0, b1, b2 in zip(xs[inside], ys[inside], w0[inside], w1[inside], w2[inside]):
        xi, yi = int(X), int(Y)
        if seen[yi, xi]: continue
        seen[yi, xi] = True
        p = P[0] * b0 + P[1] * b1 + P[2] * b2
        loc, nor, fi, d = bvh.find_nearest(p)
        if loc is None: continue
        best = None
        for ht in tri_of_poly.get(fi, []):
            V = [hme.vertices[v].co for v in ht.vertices]
            u = barycentric_transform(loc, V[0], V[1], V[2], Vector(huv[ht.loops[0]].uv[:] + (0,)),
                                      Vector(huv[ht.loops[1]].uv[:] + (0,)), Vector(huv[ht.loops[2]].uv[:] + (0,)))
            best = u; break
        if best is None: continue
        hx = int(min(HW - 1, max(0, (best.x % 1.0) * HW))); hy = int(min(HH - 1, max(0, (best.y % 1.0) * HH)))
        c = HP[hy, hx, :3]                                   # blender pixels: bottom row first, linear float
        A[yi, xi, :3] = np.clip(c, 0, 1) ** (1 / 2.2) if himg.colorspace_settings.name != 'sRGB' else np.clip(c, 0, 1)
        fixed += 1
# blender's image.pixels for an sRGB image are already display-space-ish floats in [0,1]: written back as is
# grow the repair into any black texels right next to it (bake margin around the fixed area), 4 px
rep = seen & black & (A[:, :, :3].max(2) >= 0.012)
for _ in range(4):
    still = A[:, :, :3].max(2) < 0.012
    acc = np.zeros(A[:, :, :3].shape, np.float32); cnt = np.zeros(still.shape, np.float32)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        r_ = np.roll(np.roll(rep, dy, 0), dx, 1); c_ = np.roll(np.roll(A[:, :, :3], dy, 0), dx, 1)
        acc += c_ * r_[..., None]; cnt += r_
    g = still & (cnt > 0)
    A[g, :3] = acc[g] / cnt[g][:, None]; rep = rep | g
Image.fromarray((np.clip(A, 0, 1) * 255).astype(np.uint8)).save(BC)
q = np.zeros((TH, TW, 3), np.uint8); q[seen & black] = (255, 0, 0); Image.fromarray(q).resize((512, 512)).save(BC.replace('.png', '_fixQC.png'))
print('FIXED', fixed, 'texels')
# normal + ORM misses: a missed ray leaves roughness 0 (renders as a black mirror) and tangent normals that point INTO
# the surface (renders black). Repair: flat normal, matte non-metal roughness from the surrounding texels.
import os
NP = BC.replace('_BC.png', '_N.png'); OP = BC.replace('_BC.png', '_ORM.png')
if os.path.exists(NP):
    Nn = np.array(Image.open(NP).convert('RGB')); badn = Nn[:, :, 2] < 140
    Nn[badn] = (128, 128, 255); Image.fromarray(Nn).save(NP); print('N fixed', int(badn.sum()))
if os.path.exists(OP):
    O = np.array(Image.open(OP).convert('RGB')); bado = (O[:, :, 1] < 25) & (O[:, :, 2] < 40)
    good = (~bado) & (O.max(2) > 0)
    rough = int(np.median(O[good][:, 1])) if good.any() else 230
    O[bado] = (255, rough, 0); Image.fromarray(O).save(OP); print('ORM fixed', int(bado.sum()), 'rough ->', rough)

# ---- swap the image in the low GLB and re-export ----
for im in bpy.data.images:
    if im.name.startswith(BC.split('/')[-1].replace('.png', '')) or im.filepath.endswith(BC.split('/')[-1]):
        im.filepath = BC; im.reload()
mat = low.active_material
for n in mat.node_tree.nodes:
    if n.type == 'TEX_IMAGE' and n.image:
        for tag, path in (('_BC', BC), ('_N', BC.replace('_BC.png', '_N.png')), ('_ORM', BC.replace('_BC.png', '_ORM.png'))):
            if tag in n.image.name:
                n.image.filepath = path; n.image.reload(); print('swapped', n.image.name); break
bpy.data.objects.remove(high)
bpy.ops.object.select_all(action='DESELECT'); low.select_set(True)
bpy.ops.export_scene.gltf(filepath=LOW, export_format='GLB', use_selection=True, export_yup=True)
print('EXPORTED', LOW)
