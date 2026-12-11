# Inspect an incoming generator mesh and render quick preview views.
# Usage: python3 inspect_preview.py <in.glb> <out_dir>
import sys, os, json, math
import bpy, bmesh
from mathutils import Vector

src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
name = os.path.splitext(os.path.basename(src))[0].replace(' 3d model', '').replace(' ', '_')

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obj = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
me = obj.data

# ---------- inspection ----------
bm = bmesh.new(); bm.from_mesh(me)
bm.verts.ensure_lookup_table()
nm = sum(1 for e in bm.edges if not e.is_manifold)
boundary = sum(1 for e in bm.edges if e.is_boundary)
wire = sum(1 for e in bm.edges if e.is_wire)
loose_v = sum(1 for v in bm.verts if not v.link_edges)
zero_f = sum(1 for f in bm.faces if f.calc_area() < 1e-12)
# connected islands
seen = set(); islands = []
for f in bm.faces:
    if f.index in seen: continue
    stack = [f]; seen.add(f.index); cnt = 0
    while stack:
        g = stack.pop(); cnt += 1
        for e in g.edges:
            for h in e.link_faces:
                if h.index not in seen:
                    seen.add(h.index); stack.append(h)
    islands.append(cnt)
islands.sort(reverse=True)
# duplicate verts (dry run on a copy)
bm2 = bm.copy()
before = len(bm2.verts)
bmesh.ops.remove_doubles(bm2, verts=bm2.verts, dist=1e-6)
dups = before - len(bm2.verts); bm2.free()
# normals consistency: fraction of faces whose normal points away from centroid (rough outward check)
c = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
outward = sum(1 for f in bm.faces if f.normal.dot(f.calc_center_median() - c) > 0) / len(bm.faces)
bm.free()

mw = obj.matrix_world
bb = [mw @ Vector(v) for v in obj.bound_box]
mn = Vector((min(p.x for p in bb), min(p.y for p in bb), min(p.z for p in bb)))
mx = Vector((max(p.x for p in bb), max(p.y for p in bb), max(p.z for p in bb)))
me.calc_loop_triangles()
report = dict(
    name=name, tris=len(me.loop_triangles), verts=len(me.vertices),
    dims=[round(x, 3) for x in (mx - mn)], min_z=round(mn.z, 3),
    location=[round(x, 3) for x in obj.location], rotation=[round(math.degrees(x), 1) for x in obj.rotation_euler],
    scale=[round(x, 3) for x in obj.scale],
    non_manifold_edges=nm, boundary_edges=boundary, wire_edges=wire, loose_verts=loose_v,
    zero_area_faces=zero_f, duplicate_verts=dups, islands=len(islands), largest_islands=islands[:6],
    outward_face_ratio=round(outward, 3), uv_layers=len(me.uv_layers), materials=len(me.materials),
)
json.dump(report, open(os.path.join(out, name + '.json'), 'w'), indent=1)
print('REPORT', json.dumps(report))

# ---------- preview render ----------
sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.device = 'CPU'
sc.cycles.use_denoising = True
sc.render.resolution_x = 640; sc.render.resolution_y = 640
# Standard view + -2 EV: AgX and the bright area lights washed the colours out (models looked pale while their
# textures matched the source images). Reviewed against the reference images 2026-12-11.
sc.view_settings.view_transform = 'Standard'; sc.view_settings.exposure = -2.0
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.42, 0.42, 0.44, 1)
w.node_tree.nodes['Background'].inputs[1].default_value = 0.6
center = (mn + mx) / 2; size = max(mx - mn)
def light(n, loc, e, s=2.0):
    L = bpy.data.lights.new(n, 'AREA'); L.energy = e * size * size; L.size = s * size
    o = bpy.data.objects.new(n, L); sc.collection.objects.link(o)
    o.location = center + Vector(loc) * size
    d = center - o.location; o.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
light('key', (1.2, -1.6, 1.4), 400); light('fill', (-1.6, -1.0, 0.6), 150); light('rim', (0, 1.8, 1.2), 300)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 50
for tag, az, el in [('front', 0, 8), ('34', 40, 15), ('back', 180, 8)]:
    a, e = math.radians(az), math.radians(el)
    dist = size * 2.4
    cam.location = center + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * dist
    cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(out, f'{name}_{tag}.png')
    bpy.ops.render.render(write_still=True)
