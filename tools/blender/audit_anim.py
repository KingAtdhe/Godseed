"""Animation / deformation audit for an animated blend (all rigs' NLA tracks merged by clip name). Per clip:
  floor   : lowest mesh point per frame -> min (sinking) and, for non-death clips, max (whole unit floating)
  pops    : frames whose max vertex jump exceeds 3x the clip median and 6 cm (incl. the loop seam for cyclic clips)
  stretch : edges stretched > 1.8x or squashed < 0.45x vs rest (max count over frames) and the bones that own them
  twist   : humanoid joint twist (knee, ankle, elbow, wrist) max deg; hyper = knee/elbow straighter than rest by > 4 deg
  scale   : max pose-bone scale drift
python3 audit_anim.py -- <anim.blend> [mesh names to skip, comma]
"""
import sys, json, math, collections
import bpy
import numpy as np

a = sys.argv[sys.argv.index('--') + 1:]
blend = a[0]; skip = set(a[1].split(',')) if len(a) > 1 and a[1] else set()
bpy.ops.wm.open_mainfile(filepath=blend); sc = bpy.context.scene
rigs = [o for o in sc.objects if o.type == 'ARMATURE']
meshes = [o for o in sc.objects if o.type == 'MESH' and o.name not in skip and (o.find_armature() or any(m.type == 'ARMATURE' for m in o.modifiers))]
clips = collections.defaultdict(list)
for r in rigs:
    if not r.animation_data: continue
    for t in r.animation_data.nla_tracks:
        if t.strips: clips[t.name].append((r, t.strips[0].action))
    for t in r.animation_data.nla_tracks: t.mute = True
def ev_all():
    dg = bpy.context.evaluated_depsgraph_get(); out = []
    for o in meshes:
        e = o.evaluated_get(dg); me = e.to_mesh(); c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c)
        M = np.array(o.matrix_world); out.append(c.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]); e.to_mesh_clear()
    return out
rest_edges = []
for o in meshes:
    E = np.array([e.vertices[:] for e in o.data.edges]); C = np.array([list(v.co) for v in o.data.vertices])
    L = np.linalg.norm(C[E[:, 0]] - C[E[:, 1]], axis=1); vg = {g.index: g.name for g in o.vertex_groups}
    dom = [vg[max(v.groups, key=lambda g: g.weight).group] if v.groups else '-' for v in o.data.vertices]
    rest_edges.append((E, L, dom))
for r in rigs:
    r.animation_data.action = None
HUM = [r for r in rigs if 'L_thigh' in r.data.bones]
def twist(r, p, c):
    P = r.pose.bones[p].matrix.to_3x3(); C = r.pose.bones[c].matrix.to_3x3()
    Pr = r.data.bones[p].matrix_local.to_3x3(); Cr = r.data.bones[c].matrix_local.to_3x3()
    q = ((Pr.inverted() @ Cr).inverted() @ (P.inverted() @ C)).to_quaternion(); t = math.degrees(2 * math.atan2(q.y, q.w))
    return abs((t + 180) % 360 - 180)
def bend(r, p, c, rest=False):
    if rest:
        P, C = r.data.bones[p], r.data.bones[c]; v1 = (P.tail_local - P.head_local).normalized(); v2 = (C.tail_local - C.head_local).normalized()
    else:
        P, C = r.pose.bones[p], r.pose.bones[c]; v1 = (P.tail - P.head).normalized(); v2 = (C.tail - C.head).normalized()
    return math.degrees(math.acos(max(-1, min(1, v1.dot(v2)))))
report = {}
for name, pairs in clips.items():
    for r in rigs: r.animation_data.action = None
    for r, act in pairs: r.animation_data.action = act
    f0 = int(min(x.frame_range[0] for _, x in pairs)); f1 = int(max(x.frame_range[1] for _, x in pairs))
    cyc = any(x.use_cyclic for _, x in pairs)
    minz = []; jumps = []; prev = None; first = None; worst_st = (0, None, None); tw = {}; hyper = {}; scl = 0.0
    for f in range(f0, f1 + 1):
        sc.frame_set(f); V = ev_all(); allv = np.vstack(V)
        minz.append(float(allv[:, 2].min()))
        if prev is not None: jumps.append(float(np.abs(allv - prev).max()))
        if first is None: first = allv.copy()
        prev = allv
        if (f - f0) % 3 == 0:
            for (E, L, dom), P in zip(rest_edges, V):
                l = np.linalg.norm(P[E[:, 0]] - P[E[:, 1]], axis=1); ratio = l / np.maximum(L, 1e-6)
                badm = (ratio > 1.8) | (ratio < 0.45); n = int(badm.sum())
                if n > worst_st[0]:
                    bones = collections.Counter(dom[i] for i in E[badm][:, 0]).most_common(3)
                    worst_st = (n, f, bones)
            for r in HUM:
                for s in 'LR':
                    for p, c in ((s + '_thigh', s + '_calf'), (s + '_calf', s + '_foot'), (s + '_upperarm', s + '_forearm'), (s + '_forearm', s + '_hand')):
                        tw[c] = max(tw.get(c, 0), round(twist(r, p, c), 1))
                    for p, c in ((s + '_thigh', s + '_calf'), (s + '_upperarm', s + '_forearm')):
                        d = bend(r, p, c, True) - bend(r, p, c)
                        if d > 4: hyper[c] = max(hyper.get(c, 0), round(d, 1))
            for r in rigs:
                for pb in r.pose.bones: scl = max(scl, max(abs(x - 1) for x in pb.scale))
    seam = float(np.abs(prev - first).max()) if cyc else None
    med = float(np.median(jumps)) if jumps else 0
    pops = [(f0 + i + 1, round(j * 100, 1)) for i, j in enumerate(jumps) if j > max(0.06, 3 * med)]
    report[name] = {'frames': f1 - f0 + 1, 'minz_cm': round(min(minz) * 100, 1), 'lowest_point_max_cm': round(max(minz) * 100, 1),
                    'pops(frame,cm)': pops[:6], 'loop_seam_cm': round(seam * 100, 1) if seam is not None else None,
                    'stretch(edges,frame,bones)': [worst_st[0], worst_st[1], worst_st[2]], 'twist_max': {k: v for k, v in tw.items() if v > 15},
                    'hyperextend': hyper, 'scale_drift': round(scl, 4)}
print('AUDITANIM', json.dumps({blend.split('/')[-1]: report}))
