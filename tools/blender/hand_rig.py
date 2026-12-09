"""Per-digit finger rig for generated (Tripo/decimated) hands, so a hand can close into a clean fist.

build_fist(rig, body, side='R', palm=(1,0,0)) -> (FIST spec, grip point (armature space, rest hand))
  1. digits = connected pieces of the hand mesh beyond the knuckle line (coincident seam verts merged); the piece that
     separates first (closest to the wrist) is the thumb
  2. each digit gets its own axis (PCA) and joints measured along it: fingers 3 bones (knuckle, ~45 %, ~75 % of length),
     thumb 2 bones
  3. weights: every hand vertex is shared between the digits by distance to each digit's axis (gaussian, so fused
     finger webs split softly), then along the digit by smoothstep bands at the joints; the palm keeps the rest
  4. FIST: each digit curls about its OWN hinge (perpendicular to its axis and the palm normal) toward the palm and the
     splayed fingers are drawn in toward the hand axis so they don't cut into each other; the thumb wraps over
"""
import math
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
from mathutils import kdtree


def _sm(x):
    x = min(1.0, max(0.0, x)); return x * x * (3 - 2 * x)


def build_fist(rig, body, side='R', palm=(1.0, 0.0, 0.0), curl=(55, 75, 35), thumb=(25, 35), adduct=0.5):
    hb = rig.data.bones[f'{side}_hand']
    hw = np.array(hb.head_local); ht = np.array(hb.tail_local); hl = float(np.linalg.norm(ht - hw)); hax = (ht - hw) / hl
    pn = np.array(palm, float); pn = pn - hax * (pn @ hax); pn /= np.linalg.norm(pn); sa = np.cross(hax, pn)
    gH = body.vertex_groups[f'{side}_hand']
    me = body.data
    wH = np.zeros(len(me.vertices))
    for v in me.vertices:
        for g in v.groups:
            if g.group == gH.index: wH[v.index] = g.weight
    CO = np.array([list(v.co) for v in me.vertices])
    hand = np.nonzero(wH > 0.3)[0]
    tpar = (CO - hw) @ hax / hl
    # connectivity with seam splits merged
    kd = kdtree.KDTree(len(me.vertices))
    for i in hand: kd.insert(Vector(CO[i]), int(i))
    kd.balance()
    rep = {}
    for i in hand:
        if i in rep: continue
        for (_, j, _) in kd.find_range(Vector(CO[i]), 1e-5): rep[j] = i
    adj = {}
    for e in me.edges:
        a, b = e.vertices
        if a in rep and b in rep:
            ra, rb = rep[a], rep[b]
            adj.setdefault(ra, set()).add(rb); adj.setdefault(rb, set()).add(ra)
    def comps(T0):
        sel = {rep[i] for i in hand if tpar[i] > T0}
        seen, out = set(), []
        for s in sel:
            if s in seen: continue
            st, c = [s], []; seen.add(s)
            while st:
                x = st.pop(); c.append(x)
                for y in adj.get(x, ()):
                    if y in sel and y not in seen: seen.add(y); st.append(y)
            out.append(c)
        return [c for c in sorted(out, key=len, reverse=True) if len(c) >= 6]
    # thumb = first piece to split off; fingers = pieces at the level where the fingers separate
    th = None
    for T0 in np.arange(0.30, 0.60, 0.025):
        cs = comps(T0)
        if len(cs) >= 2: th = set(cs[-1]) if len(cs[-1]) < 0.4 * sum(len(c) for c in cs) else None; break
    fingers = []
    for T0 in np.arange(0.45, 0.75, 0.025):
        cs = [c for c in comps(T0) if not (th and set(c) & th)]
        if len(cs) >= 3: fingers = cs; break
    digits = [('thumb', sorted(th))] if th else []
    digits += [(f'f{k}', c) for k, c in enumerate(sorted(fingers, key=lambda c: float(((CO[c] - hw) @ sa).mean())))]
    knuckle_t = 0.47
    chains = []
    for name, c in digits:
        Q = CO[c]; mu = Q.mean(0); _, _, vt = np.linalg.svd(Q - mu, full_matrices=False); d = vt[0]
        if d @ hax < 0: d = -d
        s = (Q - mu) @ d
        tip = mu + d * s.max()
        if name == 'thumb':
            base = mu + d * s.min(); fr = (0.0, 0.5, 1.0)
        else:
            base = mu + d * ((knuckle_t - (mu - hw) @ hax / hl) * hl / max(1e-4, d @ hax)); fr = (0.0, 0.45, 0.75, 1.0)
        L = float(np.linalg.norm(tip - base)); d = (tip - base) / L
        pts = [base + d * L * f for f in fr]
        chains.append((name, d, pts))
    # bones
    bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
    E = rig.data.edit_bones; roll = E[f'{side}_hand'].roll
    names = {}
    for name, d, pts in chains:
        par = E[f'{side}_hand']; ns = []
        for k in range(len(pts) - 1):
            bn = f'{side}_{name}_{k + 1}'; b = E.new(bn); b.head = Vector(pts[k]); b.tail = Vector(pts[k + 1]); b.roll = roll
            b.parent = par; b.use_connect = k > 0; par = b; ns.append(bn)
        names[name] = ns
    bpy.ops.object.mode_set(mode='OBJECT')
    for ns in names.values():
        for bn in ns: rig.data.bones[bn].use_deform = True
    # weights
    groups = {bn: body.vertex_groups.get(bn) or body.vertex_groups.new(name=bn) for ns in names.values() for bn in ns}
    ring = 0.014; band = 0.0055
    member = {}                                                  # rep vertex -> digit name (its own mesh piece)
    if th:
        for r_ in th: member[r_] = 'thumb'
    for k, c in enumerate(sorted(fingers, key=lambda c: float(((CO[c] - hw) @ sa).mean()))):
        for r_ in c: member[r_] = f'f{k}'
    for i in np.nonzero(wH > 0.001)[0]:
        p = CO[i]; probs = []; mine = member.get(rep.get(int(i)))
        for name, d, pts in chains:
            s = float((p - pts[0]) @ d); L = float(np.linalg.norm(pts[-1] - pts[0]))
            r = float(np.linalg.norm((p - pts[0]) - d * s))
            g = _sm((s + band) / (2 * band))                    # leaves the palm at the knuckle
            if mine is not None:                                # on a separated finger piece: that finger only
                pr = 1.0 if name == mine else 0.0
            else:                                               # fused web / knuckle area: shared by distance
                pr = math.exp(-(r / ring) ** 2) if s > -band else 0.0
            probs.append((name, s, L, pr, pts, g))
        tot = sum(x[3] for x in probs)
        if tot < 1e-6: continue
        keep = wH[i]
        for name, s, L, pr, pts, g in probs:
            if pr <= 0: continue
            share = wH[i] * g * pr / tot; keep -= share
            js = [float(np.linalg.norm(q - pts[0])) for q in pts[1:-1]]   # joint distances along the digit
            # segment k weight = smoothstep(past joint k-1) - smoothstep(past joint k)
            bounds = [-1e9] + js + [1e9]
            ws = []
            for k in range(len(js) + 1):
                lo = 1.0 if k == 0 else _sm((s - bounds[k] + band) / (2 * band))
                hi = 0.0 if k == len(js) else _sm((s - bounds[k + 1] + band) / (2 * band))
                ws.append(max(0.0, lo - hi))
            for k, w in enumerate(ws):
                if w * share > 1e-4: groups[names[name][k]].add([int(i)], float(w * share), 'ADD')
        keep = max(0.0, keep)
        gH.add([int(i)], float(keep), 'REPLACE')
        if keep < 1e-4: gH.remove([int(i)])
    # fist pose
    FIST = {}
    hax_v = Vector(hax); pn_v = Vector(pn)
    for name, d, pts in chains:
        dv = Vector(d); a = dv.cross(pn_v).normalized()
        if (Matrix.Rotation(math.radians(10), 3, a) @ dv).dot(pn_v) < dv.dot(pn_v): a = -a
        if name == 'thumb':
            angs = thumb; add = Matrix.Identity(3)
        else:
            angs = curl
            dp = (dv - pn_v * dv.dot(pn_v)).normalized(); hp = (hax_v - pn_v * hax_v.dot(pn_v)).normalized()
            phi = math.atan2(hp.cross(dp).dot(pn_v), hp.dot(dp))
            add = Matrix.Rotation(-adduct * phi, 3, pn_v)
        for k, bn in enumerate(names[name]):
            R = Matrix.Rotation(math.radians(angs[k]), 3, a)
            if k == 0: R = R @ add
            FIST[bn] = tuple(math.degrees(x) for x in R.to_euler('XYZ'))
    return FIST, names, chains
