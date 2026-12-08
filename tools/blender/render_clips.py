"""Render animation QC for a rigged asset .blend (NLA tracks or actions named by clip).
python3 render_clips.py <file.blend> <out_dir> sheet|video [clip,clip..] [step]
sheet: one PNG per clip with every `step`-th frame side by side (3/4 view). video: MP4 per clip (30 fps, 3/4 view + floor).
"""
import sys, os, math, subprocess
import bpy
from mathutils import Vector

blend, out, mode = sys.argv[1], sys.argv[2], sys.argv[3]
only = sys.argv[4].split(',') if len(sys.argv) > 4 and sys.argv[4] != 'all' else None
step = int(sys.argv[5]) if len(sys.argv) > 5 else 4
os.makedirs(out, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
rigs = [o for o in sc.objects if o.type == 'ARMATURE']
meshes = [o for o in sc.objects if o.type == 'MESH']
class Clip:
    def __init__(s, name, pairs):
        s.name = name; s.pairs = pairs
        s.frame_range = (min(a.frame_range[0] for _, a in pairs), max(a.frame_range[1] for _, a in pairs))
        s.use_cyclic = any(a.use_cyclic for _, a in pairs)
    def apply(s):
        for r in rigs: r.animation_data.action = None
        for r, a in s.pairs: r.animation_data.action = a
clips = {}
for r in rigs:
    r.animation_data_create()
    tracks = [(t.name, t.strips[0].action) for t in r.animation_data.nla_tracks if t.strips]
    if not tracks:
        tracks = [(a.name, a) for a in bpy.data.actions]
    for n, a in tracks: clips.setdefault(n, []).append((r, a))
    for t in list(r.animation_data.nla_tracks): r.animation_data.nla_tracks.remove(t)
acts = [Clip(n, p) for n, p in clips.items() if (only is None or n in only)]

# scene: floor, lights, camera
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 12; sc.cycles.use_denoising = True
sc.view_settings.view_transform = 'AgX'
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.36, 0.37, 0.4, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 0.7
bpy.ops.mesh.primitive_plane_add(size=30); fl = bpy.context.object
fm = bpy.data.materials.new('floor'); fm.use_nodes = True
fm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.08, 0.075, 0.07, 1); fl.data.materials.append(fm)
# frame size from the first frame of the first clip (dimensions saved in the file can be from any pose, e.g. a death)
if acts:
    acts[0].apply(); sc.frame_set(int(acts[0].frame_range[0])); bpy.context.view_layer.update()
H = max(o.dimensions.z for o in meshes if 'Spear' not in o.name and 'Lance' not in o.name and 'Reins' not in o.name)
def light(n, loc, e, s):
    L = bpy.data.lights.new(n, 'AREA'); L.energy = e; L.size = s
    o = bpy.data.objects.new(n, L); sc.collection.objects.link(o); o.location = Vector(loc)
    o.rotation_euler = (Vector((0, 0, H * 0.5)) - o.location).to_track_quat('-Z', 'Y').to_euler()
light('key', (2.5 * H, -3 * H, 3 * H), 450 * H * H, 2 * H); light('fill', (-3 * H, -2 * H, 1.5 * H), 250 * H * H, 3 * H)
light('rim', (0, 3 * H, 2.5 * H), 500 * H * H, 2 * H)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 50
tgt = Vector((0, 0, H * 0.45)); a = math.radians(35)
cam.location = tgt + Vector((math.sin(a) * 2.6 * H, -math.cos(a) * 2.6 * H, 0.45 * H))
cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()

import numpy as np
def frame_clip(act, f0, f1):
    """keep the standard 3/4 camera, but if anything in the clip (a thrown rider, a dropped weapon) leaves the standard
    view, re-aim at the clip's overall bounding box and back off until it all fits."""
    pts = []
    for f in range(f0, f1 + 1, 3):
        sc.frame_set(f); dg = bpy.context.evaluated_depsgraph_get()
        for o in meshes:
            ev = o.evaluated_get(dg); me = ev.to_mesh(); c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c)
            M = np.array(o.matrix_world); pts.append(c.reshape(-1, 3)[::7] @ M[:3, :3].T + M[:3, 3]); ev.to_mesh_clear()
    P = np.vstack(pts)
    ctr = Vector(((P.min(0) + P.max(0)) / 2).tolist())
    fwd = (ctr - (ctr + Vector((math.sin(a), -math.cos(a), 0.17)))).normalized()
    from bpy_extras.object_utils import world_to_camera_view
    Q = [Vector(p.tolist()) for p in P[::4]]
    def fits(dd):
        cam.location = ctr - fwd * dd; cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
        bpy.context.view_layer.update()
        for q in Q:
            v = world_to_camera_view(sc, cam, q)
            if not (0.04 < v.x < 0.96 and 0.04 < v.y < 0.96): return False
        return True
    d0 = 2.6 * H * math.sqrt(1 + 0.17 ** 2)
    cam.matrix_world = STD; bpy.context.view_layer.update()
    if all(0.02 < world_to_camera_view(sc, cam, q).x < 0.98 and 0.02 < world_to_camera_view(sc, cam, q).y < 0.98 for q in Q):
        return False
    lo, hi = d0 * 0.6, d0 * 4
    for _ in range(14):
        mid = (lo + hi) / 2
        if fits(mid): hi = mid
        else: lo = mid
    d = hi
    cam.location = ctr - fwd * d
    cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler(); return True

STD = cam.matrix_world.copy()
for act in acts:
    act.apply()
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    cam.matrix_world = STD
    if mode != 'sheet': sc.render.resolution_x = 540; sc.render.resolution_y = 540
    if frame_clip(act, f0, f1): print('CLIP', act.name, 'reframed to fit')
    if mode == 'sheet':
        sc.render.resolution_x = 360; sc.render.resolution_y = 420; sc.cycles.samples = 8
        frames = list(range(f0, f1 + 1, step))
        if frames[-1] != f1: frames.append(f1)
        paths = []
        for f in frames:
            sc.frame_set(f); p = os.path.join(out, f'_{act.name}_{f:03d}.png'); sc.render.filepath = p
            bpy.ops.render.render(write_still=True); paths.append(p)
        from PIL import Image, ImageDraw
        ims = [Image.open(p) for p in paths]
        sheet = Image.new('RGB', (360 * len(ims), 440), (25, 25, 25)); d = ImageDraw.Draw(sheet)
        for i, im in enumerate(ims):
            sheet.paste(im.convert('RGB'), (i * 360, 20)); d.text((i * 360 + 6, 4), f'{act.name} f{frames[i]}', fill=(255, 255, 255))
        sheet.save(os.path.join(out, f'sheet_{act.name}.png'))
        for p in paths: os.remove(p)
    else:
        sc.render.resolution_x = 540; sc.render.resolution_y = 540; sc.cycles.samples = 6
        fdir = os.path.join(out, f'_frames_{act.name}')
        import shutil; shutil.rmtree(fdir, ignore_errors=True); os.makedirs(fdir)   # no stale frames from older, longer renders
        reps = 2 if (act.use_cyclic and f1 - f0 <= 40) else 1
        n = 0
        for r in range(reps):
            for f in range(f0, f1 + (0 if act.use_cyclic else 1)):
                sc.frame_set(f); sc.render.filepath = os.path.join(fdir, f'{n:04d}.png'); bpy.ops.render.render(write_still=True); n += 1
        if not act.use_cyclic:  # hold last frame ~0.7 s
            for k in range(20):
                sc.render.filepath = os.path.join(fdir, f'{n:04d}.png'); bpy.ops.render.render(write_still=True); n += 1
        name = os.path.splitext(os.path.basename(blend))[0].split('_')[0].capitalize()
        mp4 = os.path.join(out, (act.name[3:] if act.name.startswith('AN_') else f'{name}_{act.name}') + '.mp4')
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', '30', '-i', os.path.join(fdir, '%04d.png'),
                        '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20', '-pix_fmt', 'yuv420p', mp4], check=True)
    print('CLIP', act.name, 'done')
