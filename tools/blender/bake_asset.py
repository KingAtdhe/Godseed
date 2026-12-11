"""Generator mesh (high, ~2M tris, Tripo/Rodin GLB) -> game-ready low-poly GLB with baked PBR maps.

Usage: python3 bake_asset.py '<json config>'
config keys:
  src         input .glb (high poly, textured)
  name        asset name, e.g. "Militia" -> SM_Militia, MAT_Militia, T_Militia_BC.png
  out         output folder (gets <name>.glb, <name>_high_fixed.blend, textures/)
  tris        target triangle count for the low mesh
  res         bake resolution (1024 / 2048)
  size        target size in metres along `size_axis` (x|y|z|max)
  size_axis   which dimension `size` refers to (default z)
  rot_z       degrees to rotate about Z first so the asset faces -Y (glTF +Z forward)
  origin      "floor" (bottom centre) or "center"
  island      optional: keep only the n-th largest connected part (0 = largest)  -> for cutting one copy out
  island_side optional: keep the connected part whose centre has the largest ("+y") or smallest ("-y") value on that axis
  emissive    true -> derive an emission map from the bright orange lava cracks in the colour map;
              "cyan" -> from the Hollow's pale-cyan glow instead
  method      "decimate" (default), "quadriflow" (quad topology for deforming characters) or
              "voxdec" (voxel-fuse then decimate: for props made of many tiny loose parts, e.g. wheat fields)
  voxel       optional voxel size in metres for quadriflow / voxdec (default: largest size / 300 or / 400)
Pipeline: import -> merge seam splits -> orient/scale/apply -> low = decimate/quadriflow -> smooth by angle -> UV (smart project + pack)
-> bake BC (emission swap), RM (emission swap), N (tangent, selected->active incl. the high's normal map), AO -> ORM pack -> E map
-> MAT_<name> -> export GLB (+Y up) -> reimport validation report.
"""
import sys, os, json, math, colorsys
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix

C = json.loads(sys.argv[-1])
NAME = C['name']; OUT = C['out']; RES = C.get('res', 2048)
TEX = os.path.join(OUT, 'textures'); os.makedirs(TEX, exist_ok=True)
log = {}

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=C['src'])
hi = [o for o in sc.objects if o.type == 'MESH'][0]
for o in list(sc.objects):
    if o is not hi and o.type != 'MESH':
        pass
hi.name = 'HI_' + NAME
bpy.context.view_layer.objects.active = hi
hi.select_set(True)
# clear parent (importer may add nothing, but be safe) and apply transforms
if hi.parent:
    mw = hi.matrix_world.copy(); hi.parent = None; hi.matrix_world = mw

# ---- cleanup on high: merge UV-seam splits so the shape is one watertight surface for decimation ----
bm = bmesh.new(); bm.from_mesh(hi.data)
n0 = len(bm.verts)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
log['high_merged_verts'] = n0 - len(bm.verts)
# optional: keep one connected part
if 'island' in C or 'island_side' in C:
    bm.faces.ensure_lookup_table()
    seen = set(); parts = []
    for f in bm.faces:
        if f.index in seen: continue
        st = [f]; seen.add(f.index); fs = []
        while st:
            g = st.pop(); fs.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index); st.append(h)
        parts.append(fs)
    if 'island_side' in C:
        ax = 'xyz'.index(C['island_side'][1]); sgn = 1 if C['island_side'][0] == '+' else -1
        keep = max(parts, key=lambda fs: sgn * sum(f.calc_center_median()[ax] for f in fs) / len(fs))
    else:
        parts.sort(key=len, reverse=True); keep = parts[C['island']]
    keep = set(f.index for f in keep)
    dead = [f for f in bm.faces if f.index not in keep]
    bmesh.ops.delete(bm, geom=dead, context='FACES')
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context='VERTS')
    log['parts_found'] = len(parts)
# optional: delete unwanted geometry inside boxes [xmin,xmax,ymin,ymax,zmin,zmax] (import space), then close the holes
if C.get('cut_boxes'):
    dead = []
    for f in bm.faces:
        c = f.calc_center_median()
        for b in C['cut_boxes']:
            if b[0] <= c.x <= b[1] and b[2] <= c.y <= b[3] and b[4] <= c.z <= b[5]:
                dead.append(f); break
    bmesh.ops.delete(bm, geom=dead, context='FACES')
    loose = [v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm, geom=loose, context='VERTS')
    bnd = [e for e in bm.edges if e.is_boundary]
    if bnd: bmesh.ops.holes_fill(bm, edges=bnd, sides=0)
    log['cut_faces'] = len(dead)
bm.to_mesh(hi.data); bm.free()

# ---- orientation, scale, origin ----
if C.get('rot_z'):
    hi.rotation_mode = 'XYZ'; hi.rotation_euler.z = math.radians(C['rot_z'])
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
co = np.empty(len(hi.data.vertices) * 3); hi.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
if C.get('align_long'):
    # long thin props (spear, lance) often come out lying diagonally: rotate the longest principal axis onto `align_long` (x|y|z)
    c0 = co.mean(0); u, sv, vt = np.linalg.svd(co[::max(1, len(co) // 200000)] - c0, full_matrices=False)
    a = vt[0] / np.linalg.norm(vt[0]); tgt = np.eye(3)['xyz'.index(C['align_long'])]
    if a @ tgt < 0: a = -a
    R = np.array(Vector(a).rotation_difference(Vector(tgt)).to_matrix())
    co = (co - c0) @ R.T + c0
    # second axis: put the widest cross direction (pennant / blade flat) onto Z for weapons lying along X
    log['align_deg'] = round(math.degrees(math.acos(min(1, abs(float(vt[0] @ tgt))))), 1)
if C.get('round_shaft'):
    # generator shafts of long props come out flattened (elliptic); make the cross-section round between the fittings
    lo_f, hi_f = C['round_shaft']; x0, x1 = co[:, 0].min(), co[:, 0].max(); L = x1 - x0
    edges = np.linspace(x0 + lo_f * L, x0 + hi_f * L, int((hi_f - lo_f) * L / 0.004) + 1)
    for a_, b_ in zip(edges[:-1], edges[1:]):
        m = (co[:, 0] >= a_) & (co[:, 0] < b_)
        if m.sum() < 8: continue
        s = co[m]; yc = (s[:, 1].min() + s[:, 1].max()) / 2; zc = (s[:, 2].min() + s[:, 2].max()) / 2
        ry = np.ptp(s[:, 1]) / 2; rz = np.ptp(s[:, 2]) / 2
        # shrink the wide axis to the narrow one (keeps a slim shaft; widening would turn it into a club)
        if rz < ry * 0.9:
            co[m, 1] = yc + (co[m, 1] - yc) * (rz / max(ry, 1e-5))
        elif ry < rz * 0.9:
            co[m, 2] = zc + (co[m, 2] - zc) * (ry / max(rz, 1e-5))
    log['round_shaft'] = [lo_f, hi_f]
mn, mx = co.min(0), co.max(0); dims = mx - mn
ax = C.get('size_axis', 'z')
ref = dims.max() if ax == 'max' else dims['xyz'.index(ax)]
s = C['size'] / ref
piv = np.array([(mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2, mn[2] if C.get('origin', 'floor') == 'floor' else (mn[2] + mx[2]) / 2])
co = (co - piv) * s
hi.data.vertices.foreach_set('co', co.ravel()); hi.data.update()
log['dims_m'] = [round(float(x), 3) for x in dims * s]

# ---- low poly ----
lo = hi.copy(); lo.data = hi.data.copy(); lo.name = 'SM_' + NAME; lo.data.name = 'SM_' + NAME
sc.collection.objects.link(lo)
lo.data.materials.clear()
while lo.data.uv_layers: lo.data.uv_layers.remove(lo.data.uv_layers[0])
for a in list(lo.data.attributes):
    if a.name.startswith('Col') or a.domain == 'CORNER' and a.name not in ('.corner_vert', '.corner_edge'):
        try: lo.data.attributes.remove(a)
        except Exception: pass
bpy.ops.object.select_all(action='DESELECT'); lo.select_set(True); bpy.context.view_layer.objects.active = lo
lo.data.calc_loop_triangles(); cur = len(lo.data.loop_triangles)
method = C.get('method', 'decimate')
if method == 'quadriflow':
    # retopology (blender-skills "Quad Remesh + cleanup" for troop/background assets):
    # 1) pre-reduce a copy to ~150k tris so QuadriFlow can solve it, 2) quad remesh to the budget (quads = tris/2),
    # 3) shrinkwrap the new quads back onto the original high-poly surface, 4) cleanup (tris->quads, degenerate, normals)
    try:
        # watertight voxel shell -> light decimate -> merge/normals (QuadriFlow refuses raw voxel output) -> drop specks
        vs = C.get('voxel', float(max(dims * s)) / 300.0)
        r = lo.modifiers.new('vox', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = vs; bpy.ops.object.modifier_apply(modifier='vox')
        m = lo.modifiers.new('pre', 'DECIMATE'); m.ratio = 0.5; bpy.ops.object.modifier_apply(modifier='pre')
        bm = bmesh.new(); bm.from_mesh(lo.data); bm.faces.ensure_lookup_table(); seen = set(); small = []
        for f in bm.faces:
            if f.index in seen: continue
            st = [f]; seen.add(f.index); comp = [f]
            while st:
                g = st.pop()
                for e in g.edges:
                    for h in e.link_faces:
                        if h.index not in seen: seen.add(h.index); st.append(h); comp.append(h)
            if len(comp) < 200: small += comp
        bmesh.ops.delete(bm, geom=small, context='FACES'); bm.to_mesh(lo.data); bm.free()
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.remove_doubles(threshold=vs * 0.05); bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode='OBJECT')
        n_before = len(lo.data.polygons)
        res = bpy.ops.object.quadriflow_remesh(target_faces=int(C['tris'] / 2), use_preserve_sharp=False, use_preserve_boundary=False,
                                               use_mesh_symmetry=bool(C.get('symmetry', False)), seed=1)
        if 'FINISHED' not in res or len(lo.data.polygons) == n_before: raise RuntimeError('quadriflow cancelled')
        sw = lo.modifiers.new('sw', 'SHRINKWRAP'); sw.target = hi; sw.wrap_method = 'NEAREST_SURFACEPOINT'
        bpy.ops.object.modifier_apply(modifier='sw')
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.tris_convert_to_quads(); bpy.ops.object.mode_set(mode='OBJECT')
        q = sum(1 for p_ in lo.data.polygons if len(p_.vertices) == 4); log['quad_ratio'] = round(q / len(lo.data.polygons), 3)
    except Exception as e:
        log['quadriflow_failed'] = str(e); method = 'decimate'
        old = lo.data; lo.data = hi.data.copy(); lo.data.name = 'SM_' + NAME; bpy.data.meshes.remove(old)   # start the fallback from the clean high
        lo.data.materials.clear()
        while lo.data.uv_layers: lo.data.uv_layers.remove(lo.data.uv_layers[0])
if method == 'voxdec':
    # props made of hundreds of tiny parts (wheat bundles, fence rails) stall plain decimation, which can't merge separate
    # pieces: fuse everything into one watertight voxel shell first, then decimate that (the texture is baked back anyway)
    vs = C.get('voxel', float(max(dims * s)) / 400.0)
    r = lo.modifiers.new('vox', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = vs; r.use_smooth_shade = False
    bpy.ops.object.modifier_apply(modifier='vox')
    log['voxel_m'] = round(vs, 4)
    method = 'decimate'
if method == 'decimate':
    # two-stage collapse keeps the silhouette better than one giant step
    for ratio in (min(1.0, C['tris'] * 8 / cur), None):
        lo.data.calc_loop_triangles(); cur = len(lo.data.loop_triangles)
        r = ratio if ratio else C['tris'] / cur
        if r >= 1: continue
        m = lo.modifiers.new('dec', 'DECIMATE'); m.decimate_type = 'COLLAPSE'; m.ratio = r; m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier='dec')
log['method'] = method
# cleanup low
bm = bmesh.new(); bm.from_mesh(lo.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6)
loose = [v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm, geom=loose, context='VERTS')
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(lo.data); bm.free()
bpy.ops.object.shade_smooth()
try:
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(60))
except Exception:
    pass

# ---- UVs ----
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.002, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
bpy.ops.uv.pack_islands(rotate=True, margin=4.0 / RES * 2)
bpy.ops.object.mode_set(mode='OBJECT')

# ---- bake setup ----
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'
sc.render.bake.use_selected_to_active = True
size = float(max(dims * s))
sc.render.bake.cage_extrusion = 0.012 * size
sc.render.bake.max_ray_distance = 0.04 * size
sc.render.bake.margin = 16; sc.render.bake.margin_type = 'EXTEND'

def new_img(n, noncolor):
    im = bpy.data.images.new(n, RES, RES, alpha=False, float_buffer=False)
    if noncolor: im.colorspace_settings.name = 'Non-Color'
    return im

lmat = bpy.data.materials.new('MAT_' + NAME); lmat.use_nodes = True; lo.data.materials.append(lmat)
LN = lmat.node_tree.nodes; LL = lmat.node_tree.links
bake_node = LN.new('ShaderNodeTexImage')

hmat = hi.data.materials[0]; HN = hmat.node_tree.nodes; HL = hmat.node_tree.links
hout = [n for n in HN if n.type == 'OUTPUT_MATERIAL'][0]
hbsdf = [n for n in HN if n.type == 'BSDF_PRINCIPLED'][0]
imgs = {n.image.name.lower(): n for n in HN if n.type == 'TEX_IMAGE' and n.image}
bc_node = next(v for k, v in imgs.items() if 'basecolor' in k or 'color' in k)
rm_node = next((v for k, v in imgs.items() if '_rm' in k or 'metallic' in k or 'roughness' in k), None)
emi = HN.new('ShaderNodeEmission')

def bake(img, btype, src_node=None):
    bake_node.image = img
    for n in LN: n.select = False
    bake_node.select = True; LN.active = bake_node
    if src_node is not None:
        HL.new(src_node.outputs['Color'], emi.inputs['Color']); HL.new(emi.outputs[0], hout.inputs['Surface'])
    else:
        HL.new(hbsdf.outputs[0], hout.inputs['Surface'])
    bpy.ops.object.select_all(action='DESELECT'); hi.select_set(True); lo.select_set(True)
    bpy.context.view_layer.objects.active = lo
    bpy.ops.object.bake(type=btype)

def px(img):
    a = np.empty(RES * RES * 4, np.float32); img.pixels.foreach_get(a); return a.reshape(RES, RES, 4)

def save(img, fname):
    img.filepath_raw = os.path.join(TEX, fname); img.file_format = 'PNG'; img.save()

sc.cycles.samples = 4
I_BC = new_img(f'T_{NAME}_BC', False); bake(I_BC, 'EMIT', bc_node)
I_RM = new_img(f'T_{NAME}_RM_tmp', True)
if rm_node: bake(I_RM, 'EMIT', rm_node)
sc.cycles.samples = 8
I_N = new_img(f'T_{NAME}_N', True); bake(I_N, 'NORMAL')
sc.cycles.samples = 32
I_AO = new_img(f'T_{NAME}_AO_tmp', True); bake(I_AO, 'AO')

# optional: clean wood on the shaft. Generator shafts are often painted/normal-mapped as two strands with a groove
# ("double shaft"). Bake each texel's position on the LOW mesh, then repaint shaft texels between the fittings with a
# straight-grain wood made from the shaft's own average colour, and flatten the normal map there.
if C.get('clean_shaft'):
    lo_f, hi_f = C['clean_shaft']
    sc.render.bake.use_selected_to_active = False
    pn = LN.new('ShaderNodeNewGeometry'); em = LN.new('ShaderNodeEmission'); lout = LN.new('ShaderNodeOutputMaterial')
    LL.new(pn.outputs['Position'], em.inputs['Color']); LL.new(em.outputs[0], lout.inputs['Surface']); lout.is_active_output = True
    I_P = bpy.data.images.new('pos_tmp', RES, RES, alpha=False, float_buffer=True); I_P.colorspace_settings.name = 'Non-Color'
    bake_node.image = I_P
    for n_ in LN: n_.select = False
    bake_node.select = True; LN.active = bake_node
    bpy.ops.object.select_all(action='DESELECT'); lo.select_set(True); bpy.context.view_layer.objects.active = lo
    sc.cycles.samples = 1; bpy.ops.object.bake(type='EMIT')
    sc.render.bake.use_selected_to_active = True
    P = px(I_P)[..., :3]
    bc = px(I_BC); nn = px(I_N); valid = (np.abs(P[..., 1]) + np.abs(P[..., 2]) > 1e-6)
    ranges = [(lo_f, hi_f, 'wood')] + [tuple(r) for r in C.get('clean_wraps', [])]
    log['clean_texels'] = {}
    for a_, b_, kind in ranges:
        x0, x1 = -size / 2 + a_ * size, -size / 2 + b_ * size
        m = valid & (P[..., 0] > x0) & (P[..., 0] < x1)
        col = np.median(bc[m][:, :3], axis=0)
        if kind == 'wood':
            pat = 0.88 + 0.12 * np.sin(P[..., 0] * 90 + 6 * np.sin(P[..., 0] * 7 + P[..., 2] * 40)) * np.cos(P[..., 1] * 25)
        else:   # leather wrap: diagonal spiral bands
            ang = np.arctan2(P[..., 2], P[..., 1])
            pat = 0.80 + 0.22 * (0.5 + 0.5 * np.sin(P[..., 0] * 160 + ang * 2))
        bc[m, :3] = np.clip(col[None] * pat[m][:, None], 0, 1)
        nn[m, 0] = 0.5; nn[m, 1] = 0.5; nn[m, 2] = 1.0
        log['clean_texels'][kind + str(a_)] = int(m.sum())
    I_BC.pixels.foreach_set(bc.ravel()); I_N.pixels.foreach_set(nn.ravel())

# ORM pack: R = AO, G = roughness, B = metallic
ao = px(I_AO); rm = px(I_RM) if rm_node else np.zeros((RES, RES, 4), np.float32)
orm = np.ones((RES, RES, 4), np.float32)
orm[..., 0] = np.clip(ao[..., 0] * 0.85 + 0.15, 0, 1)      # soften AO a little; full-strength AO reads dirty on stylized assets
orm[..., 1] = rm[..., 1] if rm_node else 0.6
orm[..., 2] = rm[..., 2] if rm_node else 0.0
I_ORM = new_img(f'T_{NAME}_ORM', True); I_ORM.pixels.foreach_set(orm.ravel())

# Emission from bright orange/yellow lava cracks in the colour map
I_E = None
if C.get('emissive'):
    bc = px(I_BC)[..., :3]
    mxc = bc.max(-1); mnc = bc.min(-1); sat = (mxc - mnc) / np.maximum(mxc, 1e-4)
    r, g, b = bc[..., 0], bc[..., 1], bc[..., 2]
    if C.get('emissive') == 'cyan':
        # the Hollow's cold pale-cyan glow (chest cavities, eyes, crystals)
        orange = (g > 0.5) & (b > 0.5) & (r < g * 0.82) & (sat > 0.28)
        mxc = np.maximum(mxc, 0.85) * (g > 0.5)
    else:
        orange = (r > 0.55) & (r > g * 1.25) & (g > b * 1.4) & (sat > 0.55)
    m = np.clip((mxc - 0.55) / 0.3, 0, 1) * orange
    e = np.zeros((RES, RES, 4), np.float32); e[..., :3] = bc * m[..., None]; e[..., 3] = 1
    log['emissive_pixel_pct'] = round(float(orange.mean() * 100), 2)
    I_E = new_img(f'T_{NAME}_E', False); I_E.pixels.foreach_set(e.ravel())

for im, fn in [(I_BC, f'T_{NAME}_BC.png'), (I_N, f'T_{NAME}_N.png'), (I_ORM, f'T_{NAME}_ORM.png')] + ([(I_E, f'T_{NAME}_E.png')] if I_E else []):
    save(im, fn)

# ---- final low material (exports as glTF metallic-roughness + occlusion) ----
LN.clear()
out = LN.new('ShaderNodeOutputMaterial'); bs = LN.new('ShaderNodeBsdfPrincipled'); LL.new(bs.outputs[0], out.inputs[0])
def tex(img, noncolor):
    t = LN.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(img.filepath_raw, check_existing=False)
    if noncolor: t.image.colorspace_settings.name = 'Non-Color'
    return t
tbc = tex(I_BC, False); LL.new(tbc.outputs['Color'], bs.inputs['Base Color'])
torm = tex(I_ORM, True); sep = LN.new('ShaderNodeSeparateColor'); LL.new(torm.outputs['Color'], sep.inputs['Color'])
LL.new(sep.outputs['Green'], bs.inputs['Roughness']); LL.new(sep.outputs['Blue'], bs.inputs['Metallic'])
tn = tex(I_N, True); nmap = LN.new('ShaderNodeNormalMap'); LL.new(tn.outputs['Color'], nmap.inputs['Color']); LL.new(nmap.outputs['Normal'], bs.inputs['Normal'])
# glTF occlusion via the exporter's "glTF Material Output" group
grp = bpy.data.node_groups.get('glTF Material Output') or bpy.data.node_groups.new('glTF Material Output', 'ShaderNodeTree')
if not grp.interface.items_tree:
    grp.interface.new_socket('Occlusion', in_out='INPUT', socket_type='NodeSocketFloat')
gn = LN.new('ShaderNodeGroup'); gn.node_tree = grp; LL.new(sep.outputs['Red'], gn.inputs['Occlusion'])
if I_E:
    te = tex(I_E, False); LL.new(te.outputs['Color'], bs.inputs['Emission Color']); bs.inputs['Emission Strength'].default_value = C.get('emit_strength', 3.0)

# ---- stats + export ----
lo.data.calc_loop_triangles()
log['low_tris'] = len(lo.data.loop_triangles)
bm = bmesh.new(); bm.from_mesh(lo.data)
log['low_non_manifold_edges'] = sum(1 for e in bm.edges if not e.is_manifold)
bm.free()
bpy.data.objects.remove(hi, do_unlink=True)
for o in list(sc.objects):
    if o is not lo: bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.object.select_all(action='DESELECT'); lo.select_set(True); bpy.context.view_layer.objects.active = lo
glb = os.path.join(OUT, f'SM_{NAME}.glb')
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
for im in list(bpy.data.images):
    if im.name.endswith('_tmp'): bpy.data.images.remove(im)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, f'SM_{NAME}.blend'), compress=True)

# ---- validation: reimport ----
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
o = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
o.data.calc_loop_triangles()
m = o.data.materials[0]
log['reimport'] = dict(tris=len(o.data.loop_triangles), dims=[round(x, 3) for x in o.dimensions],
                       material=m.name, textures=sorted(n.image.name for n in m.node_tree.nodes if n.type == 'TEX_IMAGE'),
                       glb_mb=round(os.path.getsize(glb) / 1e6, 2))
json.dump(log, open(os.path.join(OUT, f'SM_{NAME}_report.json'), 'w'), indent=1)
print('BAKELOG', json.dumps(log))
