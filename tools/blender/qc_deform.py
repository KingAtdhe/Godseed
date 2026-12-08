"""Deformation QC: for every clip and frame, measure how much each mesh edge stretches/compresses vs the rest pose.
python3 qc_deform.py <anim.blend> [threshold_hi=1.5] [threshold_lo=0.6]
Prints, per mesh+clip: worst stretch, worst squash, the frames where they happen, and the bones that own the bad verts.
"""
import sys, json, collections
import bpy
import numpy as np

blend = sys.argv[1]; HI = float(sys.argv[2]) if len(sys.argv) > 2 else 1.5; LO = float(sys.argv[3]) if len(sys.argv) > 3 else 0.6
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
rigs = [o for o in sc.objects if o.type == 'ARMATURE']
meshes = [o for o in sc.objects if o.type == 'MESH' and o.find_armature()]
clips = collections.defaultdict(list)
for r in rigs:
    r.animation_data_create()
    tr = [(t.name, t.strips[0].action) for t in r.animation_data.nla_tracks if t.strips] or [(a.name, a) for a in bpy.data.actions]
    for n, a in tr: clips[n].append((r, a))
    for t in r.animation_data.nla_tracks: t.mute = True

def coords(o):
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
    c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c); ev.to_mesh_clear(); return c.reshape(-1, 3)

for r in rigs: r.animation_data.action = None
for r in rigs:
    for pb in r.pose.bones: pb.matrix_basis.identity()
bpy.context.view_layer.update()
rest = {o.name: coords(o) for o in meshes}
edges = {}
owner = {}
for o in meshes:
    e = np.empty(len(o.data.edges) * 2, int); o.data.edges.foreach_get('vertices', e); edges[o.name] = e.reshape(-1, 2)
    gi = {g.index: g.name for g in o.vertex_groups}
    owner[o.name] = [gi[max(v.groups, key=lambda g: g.weight).group] if len(v.groups) else '-' for v in o.data.vertices]

report = {}
for name, pairs in clips.items():
    for r in rigs: r.animation_data.action = None
    for r, a in pairs: r.animation_data.action = a
    f0 = int(min(a.frame_range[0] for _, a in pairs)); f1 = int(max(a.frame_range[1] for _, a in pairs))
    for o in meshes:
        E = edges[o.name]; R = rest[o.name]; L0 = np.linalg.norm(R[E[:, 0]] - R[E[:, 1]], axis=1) + 1e-6
        worst_hi = (1, None, None); worst_lo = (1, None, None); bad = collections.Counter()
        for f in range(f0, f1 + 1):
            sc.frame_set(f); C = coords(o)
            ratio = np.linalg.norm(C[E[:, 0]] - C[E[:, 1]], axis=1) / L0
            i, j = ratio.argmax(), ratio.argmin()
            if ratio[i] > worst_hi[0]: worst_hi = (float(ratio[i]), f, owner[o.name][E[i, 0]])
            if ratio[j] < worst_lo[0]: worst_lo = (float(ratio[j]), f, owner[o.name][E[j, 0]])
            for k in np.nonzero((ratio > HI) | (ratio < LO))[0]:
                bad[owner[o.name][E[k, 0]]] += 1
        report[f'{name}/{o.name}'] = {'max_stretch': [round(worst_hi[0], 2), worst_hi[1], worst_hi[2]],
                                      'max_squash': [round(worst_lo[0], 2), worst_lo[1], worst_lo[2]],
                                      'bad_edges_by_bone': dict(bad.most_common(6))}
for k, v in report.items():
    print('QC', k, json.dumps(v))
