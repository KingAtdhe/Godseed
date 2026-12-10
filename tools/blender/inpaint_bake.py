"""Repair bake misses in place, generically (no source alignment needed): inside each UV island, texels with the miss
signature are refilled from their valid neighbours in UV space (iterative 8-neighbour averaging), per map:
  BC  : pure black (max < 0.012)
  ORM : roughness & metal ~0 (G < 0.03, B < 0.05) -> neighbours
  N   : flattened (0.5, 0.5, 1) where the texel is a BC or ORM miss, or the normal points into the surface (B < 0.5)
Writes the PNGs next to the GLB (art/<unit>/textures/T_<name>_*.png) and re-exports the GLB with them.
python3 inpaint_bake.py -- <SM_x.glb> [...]
"""
import sys, os, json
import bpy
import numpy as np
from PIL import Image, ImageDraw


def fill(img, bad, valid, iters=60):
    img = img.copy(); bad = bad.copy(); ok = valid & ~bad
    for _ in range(iters):
        if not bad.any(): break
        acc = np.zeros(img.shape, np.float32); cnt = np.zeros(bad.shape, np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0: continue
                o = np.roll(np.roll(ok, dy, 0), dx, 1); c = np.roll(np.roll(img, dy, 0), dx, 1)
                acc += c * o[..., None]; cnt += o
        g = bad & (cnt > 0)
        img[g] = acc[g] / cnt[g][:, None]; bad &= ~g; ok |= g
    return img, int(bad.sum())


files = sys.argv[sys.argv.index('--') + 1:]
res = {}
for f in files:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f)
    o = [o for o in bpy.data.objects if o.type == 'MESH'][0]
    me = o.data; me.calc_loop_triangles(); uv = me.uv_layers.active.data
    tex = {}
    for n in o.active_material.node_tree.nodes:
        if n.type == 'TEX_IMAGE' and n.image:
            nm = n.image.name
            k = 'BC' if '_BC' in nm else 'ORM' if 'ORM' in nm else 'N' if '_N' in nm else None
            if k and k not in tex: tex[k] = n.image
    W, H = tex['BC'].size
    mask = Image.new('L', (W, H), 0); dr = ImageDraw.Draw(mask)
    for t in me.loop_triangles:
        dr.polygon([(uv[l].uv[0] * W, (1 - uv[l].uv[1]) * H) for l in t.loops], fill=255)
    isl = np.array(mask.filter(__import__('PIL.ImageFilter', fromlist=['MaxFilter']).MaxFilter(5))) > 0   # islands + 2 px margin
    arr = {k: np.array(im.pixels[:], dtype=np.float32).reshape(im.size[1], im.size[0], 4)[::-1].copy() for k, im in tex.items()}
    bcm = isl & (arr['BC'][:, :, :3].max(2) < 0.012)
    ormm = isl & (arr['ORM'][:, :, 1] < 0.03) & (arr['ORM'][:, :, 2] < 0.05) if 'ORM' in arr else np.zeros_like(bcm)
    rep = {'bc_miss': int(bcm.sum()), 'orm_miss': int(ormm.sum())}
    arr['BC'][:, :, :3], left = fill(arr['BC'][:, :, :3], bcm, isl); rep['bc_left'] = left
    if 'ORM' in arr:
        arr['ORM'][:, :, :3], left = fill(arr['ORM'][:, :, :3], ormm, isl); rep['orm_left'] = left
    if 'N' in arr:
        nm_ = isl & (bcm | ormm | ((arr['N'][:, :, 2] < 0.5) if not os.environ.get('KEEP_N') else False)); rep['n_flat'] = int(nm_.sum())   # KEEP_N=1: deep sculpt detail, keep
        arr['N'][nm_, 0] = 0.5; arr['N'][nm_, 1] = 0.5; arr['N'][nm_, 2] = 1.0
    tdir = os.path.join(os.path.dirname(f), 'textures'); os.makedirs(tdir, exist_ok=True)
    for k, im in tex.items():
        p = os.path.join(tdir, f"{im.name.split('.')[0]}.png")
        Image.fromarray((np.clip(arr[k][::-1], 0, 1) * 255).astype(np.uint8)).save(p)
        im.filepath = p; im.source = 'FILE'; im.reload()
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', use_selection=True, export_yup=True)
    res[os.path.basename(f)] = rep
print('INPAINT', json.dumps(res))
