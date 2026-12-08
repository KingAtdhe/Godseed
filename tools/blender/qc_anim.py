"""Animation QC (pose/animation brief, phase 6): per clip and frame, for a humanoid rig built with humanoid_rig.
  - feet: lowest point of each foot's sole verts (floating / sinking), and sliding of a planted foot
    (planted = sole within 1.5 cm of the floor; sliding = horizontal speed minus the expected ground speed for walks)
  - clipping: prop vertices that are inside the body (BVH nearest + normal test)
  - stretch: count of edges stretched > 2x
python3 qc_anim.py <anim.blend> <body_mesh_name> [walk_clip=speed_m_s ...]
"""
import sys, json
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

blend, body_name = sys.argv[1], sys.argv[2]
walk_speed = {a.split('=')[0]: float(a.split('=')[1]) for a in sys.argv[3:]}
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene; fps = sc.render.fps
rigs = [o for o in sc.objects if o.type == 'ARMATURE']
body = bpy.data.objects[body_name]
props = [o for o in sc.objects if o.type == 'MESH' and o is not body and o.find_armature() is not None and len(o.vertex_groups) == 1]
clips = {}
for r in rigs:
    for t in r.animation_data.nla_tracks:
        if t.strips: clips.setdefault(t.name, []).append((r, t.strips[0].action))
        t.mute = True
gi = {g.index: g.name for g in body.vertex_groups}
sole = {s: [v.index for v in body.data.vertices if v.groups and gi[max(v.groups, key=lambda g: g.weight).group] in (f'{s}_foot', f'{s}_toe')] for s in 'LR'}
E = np.empty(len(body.data.edges) * 2, int); body.data.edges.foreach_get('vertices', E); E = E.reshape(-1, 2)

def world(o):
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
    c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c); c = c.reshape(-1, 3)
    M = np.array(o.matrix_world); c = c @ M[:3, :3].T + M[:3, 3]
    tris = [tuple(p.vertices) for p in me.polygons]
    ev.to_mesh_clear(); return c, tris

for r in rigs: r.animation_data.action = None
for r in rigs:
    for pb in r.pose.bones: pb.matrix_basis.identity()
sc.frame_set(0); R0, _ = world(body); L0 = np.linalg.norm(R0[E[:, 0]] - R0[E[:, 1]], axis=1) + 1e-6

out = {}
for name, pairs in clips.items():
    for r in rigs: r.animation_data.action = None
    for r, a in pairs: r.animation_data.action = a
    f0 = int(min(a.frame_range[0] for _, a in pairs)); f1 = int(max(a.frame_range[1] for _, a in pairs))
    v_exp = walk_speed.get(name, 0.0) / fps          # expected ground speed per frame (+Y, in-place walk)
    prev = {}; worst_slide = {'L': 0.0, 'R': 0.0}; zmin = {'L': [], 'R': []}; clip_max = 0; stretch_max = 0
    for f in range(f0, f1 + 1):
        sc.frame_set(f); C, tris = world(body)
        ratio = np.linalg.norm(C[E[:, 0]] - C[E[:, 1]], axis=1) / L0; stretch_max = max(stretch_max, int((ratio > 2.0).sum()))
        for s in 'LR':
            P = C[sole[s]]; z = float(P[:, 2].min()); zmin[s].append(round(z * 100, 1))
            if s in prev:
                Q = prev[s]
                on = (P[:, 2] < 0.012) & (Q[:, 2] < 0.012)          # the same sole verts touching the floor in both frames
                if on.sum() >= 3:
                    d = np.median(P[on, :2] - Q[on, :2], axis=0); slide = float(np.hypot(d[0], d[1] - v_exp))
                    worst_slide[s] = max(worst_slide[s], slide)
            prev[s] = P.copy()
        if props and f % 2 == 0:
            bvh = BVHTree.FromPolygons([tuple(v) for v in C], tris)
            for po in props:
                PC, _ = world(po); n_in = 0
                for v in PC[::3]:
                    hit = bvh.find_nearest(v)
                    if hit[0] is not None and (np.dot(np.array(v) - np.array(hit[0]), np.array(hit[1])) < -0.004): n_in += 1
                clip_max = max(clip_max, n_in * 3)
    out[name] = {'feet_min_z_cm': {s: [min(zmin[s]), max(zmin[s])] for s in 'LR'},
                 'planted_slide_cm_per_frame': {s: round(worst_slide[s] * 100, 2) for s in 'LR'},
                 'prop_verts_inside_body_max': clip_max, 'edges_stretched_2x_max': stretch_max}
for k, v in out.items(): print('QCA', k, json.dumps(v))
