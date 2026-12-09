"""Bake-miss audit: for each baked game mesh, find texels INSIDE the UV islands that carry the bake-miss signature
(ORM roughness & metal ~0 = a ray that hit nothing; tangent normal pointing into the surface; pure black colour), and
report where on the model they are (clusters of faces, world position, area in texels).
python3 audit_bake.py -- <SM_x.glb> [...]
"""
import sys, os, json
import bpy
import numpy as np
from PIL import Image, ImageDraw

files = sys.argv[sys.argv.index('--') + 1:]
out = {}
for f in files:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f)
    obs = [o for o in bpy.data.objects if o.type == 'MESH']
    rep = {}
    for o in obs:
        me = o.data; me.calc_loop_triangles(); uv = me.uv_layers.active.data; M = o.matrix_world
        imgs = {}
        for n in o.active_material.node_tree.nodes:
            if n.type == 'TEX_IMAGE' and n.image:
                nm = n.image.name
                key = 'BC' if '_BC' in nm else 'N' if nm.endswith('_N') or '_N.' in nm or nm.endswith('_N.png') else 'ORM' if 'ORM' in nm else None
                if key and key not in imgs:
                    im = n.image; w, h = im.size
                    px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]   # top row first
                    imgs[key] = px
        if 'BC' not in imgs: continue
        H, W = imgs['BC'].shape[:2]
        mask = Image.new('L', (W, H), 0); dr = ImageDraw.Draw(mask)
        tri_px = []
        for t in me.loop_triangles:
            p = [(uv[l].uv[0] * W, (1 - uv[l].uv[1]) * H) for l in t.loops]
            dr.polygon(p, fill=255); tri_px.append(p)
        isl = np.array(mask) > 0
        bad = np.zeros((H, W), bool); why = {}
        bc = imgs['BC'][:, :, :3]
        k = isl & (bc.max(2) < 0.012); why['bc_black'] = int(k.sum()); bad |= k
        if 'ORM' in imgs:
            o_ = imgs['ORM']; k = isl & (o_[:, :, 1] < 0.03) & (o_[:, :, 2] < 0.05); why['orm_rough0'] = int(k.sum()); bad |= k
        if 'N' in imgs:
            n_ = imgs['N']; k = isl & (n_[:, :, 2] < 0.55); why['normal_inward'] = int(k.sum()); bad |= k
        # locate: faces whose UV centroid texel is bad
        locs = []
        for t, p in zip(me.loop_triangles, tri_px):
            cx = int(sum(a for a, _ in p) / 3); cy = int(sum(b for _, b in p) / 3)
            if 0 <= cx < W and 0 <= cy < H and bad[cy, cx]:
                c = M @ ((me.vertices[t.vertices[0]].co + me.vertices[t.vertices[1]].co + me.vertices[t.vertices[2]].co) / 3)
                locs.append([round(c.x, 2), round(c.y, 2), round(c.z, 2)])
        # cluster face locations on a 6 cm grid
        cl = {}
        for l in locs:
            key = tuple(round(v / 0.06) for v in l); cl.setdefault(key, []).append(l)
        clusters = sorted(([len(v), np.round(np.mean(v, 0), 2).tolist()] for v in cl.values()), reverse=True)[:8]
        rep[o.name] = {'island_texels': int(isl.sum()), 'bad_texels': int(bad.sum()), 'bad_pct': round(100 * bad.sum() / max(1, isl.sum()), 3),
                       'why': why, 'bad_faces': len(locs), 'clusters(faces,xyz)': clusters}
    out[os.path.basename(f)] = rep
print('AUDIT', json.dumps(out))
