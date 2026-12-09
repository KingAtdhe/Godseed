"""Fill retopology "pockets": where QuadriFlow closed a slit (e.g. a tunic hem notch) into a deep cavity, the low mesh's
visible surface sits far behind the source surface and renders as a black hole. Inside a region box, every forward-facing
low vertex that lies more than `depth` behind the source's first surface along the view axis is moved onto that surface,
the moved patch is relaxed, and its texels are re-sampled from the closest source point (colour), with a flat normal and
matte ORM.

python3 fix_pockets.py -- <low.glb> <high_src.glb> <BC.png> <xmin,xmax,zmin,zmax> [axis=-y] [depth=0.02] [size=1.7]
"""
import sys, math, os
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
from PIL import Image

a = sys.argv[sys.argv.index('--') + 1:]
LOW, HIGH, BC = a[0], a[1], a[2]
x0, x1, z0, z1 = [float(v) for v in a[3].split(',')]
DEPTH = float(a[5]) if len(a) > 5 else 0.02
SIZE = float(a[6]) if len(a) > 6 else 1.7
VIEW = Vector((0, 1, 0))                                     # looking from the front (-Y) toward +Y

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=HIGH)
hs = [o for o in bpy.data.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in hs: o.select_set(True)
bpy.context.view_layer.objects.active = hs[0]
if len(hs) > 1: bpy.ops.object.join()
high = bpy.context.view_layer.objects.active; high.parent = None; bpy.context.view_layer.update()
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
H = np.array([v.co for v in high.data.vertices]); lo, hi = H.min(0), H.max(0); s = SIZE / (hi[2] - lo[2])
high.data.transform(Matrix.Diagonal((s, s, s, 1)))
H = np.array([v.co for v in high.data.vertices]); lo, hi = H.min(0), H.max(0)
high.data.transform(Matrix.Translation(Vector((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2])))); high.data.update()
himg = None
for n in high.active_material.node_tree.nodes:
    if n.type == 'BSDF_PRINCIPLED' and n.inputs['Base Color'].links: himg = n.inputs['Base Color'].links[0].from_node.image
HW, HH = himg.size; HP = np.array(himg.pixels[:], dtype=np.float32).reshape(HH, HW, 4)
hme = high.data; hme.calc_loop_triangles(); huv = hme.uv_layers.active.data
tri_of_poly = {}
for t in hme.loop_triangles: tri_of_poly.setdefault(t.polygon_index, []).append(t)
hbvh = BVHTree.FromObject(high, bpy.context.evaluated_depsgraph_get())

before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=LOW)
low = [o for o in bpy.data.objects if o not in before and o.type == 'MESH'][0]
low.parent = None; bpy.context.view_layer.update()
Mw = low.matrix_world.copy(); Mi = Mw.inverted(); R3 = Mw.to_3x3().normalized()
me = low.data
# ---- move pocket vertices onto the source's front surface ----
moved = {}
for v in me.vertices:
    p = Mw @ v.co
    if not (x0 <= p.x <= x1 and z0 <= p.z <= z1): continue
    n = (R3 @ v.normal).normalized()
    if n.dot(VIEW) > 0.2: continue                           # faces away from the viewer: back of the leg, keep
    loc, nor, fi, d = hbvh.ray_cast(Vector((p.x, -2.0, p.z)), VIEW)
    if loc is None: continue
    if p.y - loc.y > DEPTH:
        moved[v.index] = Vector((p.x, loc.y + 0.002, p.z))
for i, p in moved.items(): me.vertices[i].co = Mi @ p
# relax the moved patch (2 passes, neighbours only), keeping it on the front surface
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
for _ in range(2):
    new = {}
    for i in moved:
        v = bm.verts[i]; nb = [e.other_vert(v).co for e in v.link_edges]
        if nb: new[i] = v.co * 0.5 + sum(nb, Vector()) / len(nb) * 0.5
    for i, c in new.items(): bm.verts[i].co = c
bm.to_mesh(me); bm.free(); me.update()
print('POCKET verts moved', len(moved))
# ---- re-sample texels of every face touching a moved vertex ----
img = Image.open(BC).convert('RGBA'); A = np.array(img).astype(np.float32) / 255.0; TH, TW = A.shape[:2]
NP = BC.replace('_BC.png', '_N.png'); OP = BC.replace('_BC.png', '_ORM.png')
Nn = np.array(Image.open(NP).convert('RGB')) if os.path.exists(NP) else None
O = np.array(Image.open(OP).convert('RGB')) if os.path.exists(OP) else None
me.calc_loop_triangles(); luv = me.uv_layers.active.data
mset = set(moved); done = np.zeros((TH, TW), bool); cnt = 0
for t in me.loop_triangles:
    if not (set(t.vertices) & mset): continue
    uv = np.array([luv[l].uv[:] for l in t.loops]); P = [Mw @ me.vertices[v].co for v in t.vertices]
    px = uv[:, 0] * TW; py = (1 - uv[:, 1]) * TH
    xa, xb = int(max(0, math.floor(px.min()) - 2)), int(min(TW - 1, math.ceil(px.max()) + 2))
    ya, yb = int(max(0, math.floor(py.min()) - 2)), int(min(TH - 1, math.ceil(py.max()) + 2))
    ys, xs = np.mgrid[ya:yb + 1, xa:xb + 1]; xs = xs.ravel() + 0.5; ys = ys.ravel() + 0.5
    (ax, ay), (bx, by), (cx, cy) = zip(px, py)
    den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if abs(den) < 1e-12: continue
    w0 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / den; w1 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / den; w2 = 1 - w0 - w1
    ins = (w0 >= -0.08) & (w1 >= -0.08) & (w2 >= -0.08)          # a little past the edges = bake margin
    for X, Y, b0, b1, b2 in zip(xs[ins], ys[ins], w0[ins], w1[ins], w2[ins]):
        xi, yi = int(X), int(Y)
        if done[yi, xi]: continue
        done[yi, xi] = True
        p = P[0] * b0 + P[1] * b1 + P[2] * b2
        loc, nor, fi, d = hbvh.find_nearest(p)
        if loc is None or fi not in tri_of_poly: continue
        ht = tri_of_poly[fi][0]; V = [hme.vertices[k].co for k in ht.vertices]
        u = barycentric_transform(loc, V[0], V[1], V[2], *[Vector(huv[l].uv[:] + (0,)) for l in ht.loops])
        hx = int(min(HW - 1, max(0, (u.x % 1.0) * HW))); hy = int(min(HH - 1, max(0, (u.y % 1.0) * HH)))
        A[yi, xi, :3] = np.clip(HP[hy, hx, :3], 0, 1)
        if Nn is not None: Nn[yi, xi] = (128, 128, 255)
        if O is not None: O[yi, xi] = (255, 240, 0)
        cnt += 1
Image.fromarray((np.clip(A, 0, 1) * 255).astype(np.uint8)).save(BC)
if Nn is not None: Image.fromarray(Nn).save(NP)
if O is not None: Image.fromarray(O).save(OP)
print('POCKET texels resampled', cnt)
for n in low.active_material.node_tree.nodes:
    if n.type == 'TEX_IMAGE' and n.image:
        for tag, path in (('_BC', BC), ('_N', NP), ('_ORM', OP)):
            if tag in n.image.name: n.image.filepath = path; n.image.reload(); break
bpy.data.objects.remove(high)
bpy.ops.object.select_all(action='DESELECT'); low.select_set(True)
bpy.ops.export_scene.gltf(filepath=LOW, export_format='GLB', use_selection=True, export_yup=True)
print('EXPORTED', LOW)
