"""Humanoid rig for a baked troop mesh (T- or A-pose, Z-up, facing -Y, origin on the floor).

Same 24-bone layout and names as Flameborn (root, pelvis, spine_01-03, neck, head, L/R clavicle-upperarm-forearm-hand,
L/R thigh-calf-foot-toe) so clips and Godot retargeting are shared, plus optional prop bones (`weapon` on R_hand,
`shield` on L_forearm).

Landmarks are measured from the mesh (leg/arm cross-sections), then weights come from bone heat on a closed voxel proxy
and are transferred to the game mesh (limit 4 influences, normalised).

import as module:  rig = build(mesh_obj, name, props={...})
"""
import math
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix


def verts_np(obj):
    co = np.empty(len(obj.data.vertices) * 3); obj.data.vertices.foreach_get('co', co)
    co = co.reshape(-1, 3)
    M = np.array(obj.matrix_world)
    return co @ M[:3, :3].T + M[:3, 3]


def slice_centers(co, z, dz, side):
    """centre of the mesh slice at height z on one side (side=+1 -> +X / character left)."""
    s = co[(np.abs(co[:, 2] - z) < dz) & (co[:, 0] * side > 0.01)]
    if len(s) == 0: return None
    return np.array([np.median(s[:, 0]), (s[:, 1].min() + s[:, 1].max()) / 2, z])


def landmarks(co):
    H = co[:, 2].max()
    lm = {'H': H}
    # arms: verts far out on X. T-pose: arm is horizontal -> take the arm band height
    span = co[:, 0].max() - co[:, 0].min(); half = span / 2
    for side, tag in [(1, 'L'), (-1, 'R')]:
        arm = co[(co[:, 0] * side > half * 0.55) & (co[:, 2] > 0.5 * H)]
        z_arm = float(np.median(arm[:, 2])); y_arm = float((arm[:, 1].min() + arm[:, 1].max()) / 2)
        # radius profile along the arm, from the body outwards, to find wrist (narrowest before the fist)
        xs = np.linspace(half * 0.3, half * 0.99, 60)
        prof = []
        for x in xs:
            s = co[(np.abs(co[:, 0] * side - x) < half * 0.012) & (np.abs(co[:, 2] - z_arm) < 0.12 * H)]
            prof.append(np.ptp(s[:, 2]) if len(s) > 3 else 0)
        prof = np.array(prof)
        tip = half * 0.995
        # shoulder: where the vertical extent of the slice drops below 2.2x the arm thickness (leaving the torso)
        arm_thick = np.median(prof[(xs > half * 0.55) & (xs < half * 0.8)])
        sh_i = np.argmax(prof < arm_thick * 1.9)
        sh_x = xs[sh_i] + half * 0.03
        # wrist: minimum thickness in the outer 30% before the fist
        outer = (xs > half * 0.70) & (xs < half * 0.92)
        wr_x = xs[outer][np.argmin(prof[outer])]
        lm[tag + '_shoulder'] = np.array([side * sh_x, y_arm, z_arm])
        lm[tag + '_wrist'] = np.array([side * wr_x, y_arm, z_arm])
        lm[tag + '_elbow'] = np.array([side * (sh_x + wr_x) / 2, y_arm + 0.01 * H, z_arm])
        lm[tag + '_handtip'] = np.array([side * tip, y_arm, z_arm])
        lm[tag + '_clav'] = np.array([side * 0.025 * H, y_arm + 0.01 * H, z_arm - 0.005 * H])
        lm['arm_z'] = z_arm
        # legs: slices at knee and ankle height
        hip = slice_centers(co, 0.47 * H, 0.01 * H, side)
        knee = slice_centers(co, 0.275 * H, 0.01 * H, side)
        ank = slice_centers(co, 0.055 * H, 0.008 * H, side)
        foot = co[(co[:, 2] < 0.05 * H) & (co[:, 0] * side > 0.01)]
        toe_y = foot[:, 1].min()
        hip[2] = 0.53 * H
        lm[tag + '_hip'] = np.array([hip[0] * 0.85, hip[1], 0.525 * H])
        lm[tag + '_knee'] = np.array([knee[0], knee[1] - 0.012 * H, knee[2]])
        shin = slice_centers(co, 0.10 * H, 0.008 * H, side)          # ankle depth from the shin above it (the foot slice pulls it forward)
        lm[tag + '_ankle'] = np.array([ank[0], shin[1], 0.06 * H])
        lm[tag + '_ball'] = np.array([ank[0], toe_y + 0.06 * H, 0.02 * H])
        lm[tag + '_toe'] = np.array([ank[0], toe_y, 0.015 * H])
    torso = co[(np.abs(co[:, 0]) < 0.05 * H) & (co[:, 2] > 0.5 * H) & (co[:, 2] < 0.75 * H)]
    yc = float((torso[:, 1].min() + torso[:, 1].max()) / 2)
    lm['spine_y'] = yc
    return lm


def build(mesh, name, props=None, voxel=0.012, lm=None):
    props = props or {}
    sc = bpy.context.scene
    co = verts_np(mesh)
    lm = lm or landmarks(co); H = lm['H']; y = lm['spine_y']; sx = lm.get('spine_x', 0.0)
    arm = bpy.data.armatures.new('ARM_' + name); rig = bpy.data.objects.new('ARM_' + name, arm)
    sc.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig
    bpy.ops.object.select_all(action='DESELECT'); rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    E = arm.edit_bones

    def bone(n, h, t, parent=None, connect=False, roll=0.0):
        b = E.new(n); b.head = Vector(h); b.tail = Vector(t); b.roll = roll
        if parent: b.parent = E[parent]; b.use_connect = connect
        return b
    V = lambda *a: Vector(a)
    z_pel = lm.get('pelvis_z', 0.53 * H); z_neck = lm.get('neck_z', lm['arm_z'] + 0.035 * H)
    zs = [z_pel + (z_neck - z_pel) * f for f in (0, 0.22, 0.5, 0.78, 1.0)]
    bone('root', (0, 0, 0), (0, 0.17 * H, 0))
    bone('pelvis', (sx, y, zs[0]), (sx, y, zs[1]), 'root')
    bone('spine_01', (sx, y, zs[1]), (sx, y, zs[2]), 'pelvis', True)
    bone('spine_02', (sx, y, zs[2]), (sx, y, zs[3]), 'spine_01', True)
    bone('spine_03', (sx, y, zs[3]), (sx, y, zs[4]), 'spine_02', True)
    bone('neck', (sx, y, z_neck), (sx, y, z_neck + 0.05 * H), 'spine_03', True)
    bone('head', (sx, y, z_neck + 0.05 * H), (sx, y, H * 1.0), 'neck', True)
    for s, sg in [('L', 1), ('R', -1)]:
        bone(f'{s}_clavicle', lm[f'{s}_clav'], lm[f'{s}_shoulder'], 'spine_03')
        bone(f'{s}_upperarm', lm[f'{s}_shoulder'], lm[f'{s}_elbow'], f'{s}_clavicle', True)
        bone(f'{s}_forearm', lm[f'{s}_elbow'], lm[f'{s}_wrist'], f'{s}_upperarm', True)
        bone(f'{s}_hand', lm[f'{s}_wrist'], lm[f'{s}_handtip'], f'{s}_forearm', True)
        bone(f'{s}_thigh', lm[f'{s}_hip'], lm[f'{s}_knee'], 'pelvis')
        bone(f'{s}_calf', lm[f'{s}_knee'], lm[f'{s}_ankle'], f'{s}_thigh', True)
        bone(f'{s}_foot', lm[f'{s}_ankle'], lm[f'{s}_ball'], f'{s}_calf', True)
        bone(f'{s}_toe', lm[f'{s}_ball'], lm[f'{s}_toe'], f'{s}_foot', True)
    # consistent rolls: spine/legs local Z forward (-Y), arms local Z up (+Z)
    bpy.ops.armature.select_all(action='SELECT')
    bpy.ops.armature.calculate_roll(type='GLOBAL_NEG_Y')
    bpy.ops.armature.select_all(action='DESELECT')
    for s in 'LR':
        for b in (f'{s}_clavicle', f'{s}_upperarm', f'{s}_forearm', f'{s}_hand'):
            E[b].select = True
    bpy.ops.armature.calculate_roll(type='GLOBAL_POS_Z')
    # prop bones (rigid)
    if 'weapon' in props:
        hand = E['R_hand']; c = (hand.head + hand.tail) / 2
        bone('weapon', c, c + V(0, 0, 0.12 * H), 'R_hand')
    if 'shield' in props:
        fa = E['L_forearm']; c = fa.head.lerp(fa.tail, 0.55)
        bone('shield', c, c + V(0.08 * H, 0, 0), 'L_forearm')
    bpy.ops.object.mode_set(mode='OBJECT')
    for b in arm.bones: b.use_deform = b.name != 'root'

    # ---- weights: bone heat on a closed voxel proxy, transferred to the game mesh ----
    prox = mesh.copy(); prox.data = mesh.data.copy(); prox.name = 'PROXY'; sc.collection.objects.link(prox)
    prox.data.materials.clear()
    bpy.ops.object.select_all(action='DESELECT'); prox.select_set(True); bpy.context.view_layer.objects.active = prox
    r = prox.modifiers.new('vox', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = voxel
    bpy.ops.object.modifier_apply(modifier='vox')
    for b in arm.bones:
        if b.name in ('weapon', 'shield'): b.use_deform = False
    bpy.ops.object.select_all(action='DESELECT'); prox.select_set(True); rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    # transfer
    for b in arm.bones:
        if b.use_deform and b.name not in mesh.vertex_groups: mesh.vertex_groups.new(name=b.name)
    bpy.ops.object.select_all(action='DESELECT'); mesh.select_set(True); bpy.context.view_layer.objects.active = mesh
    dt = mesh.modifiers.new('dt', 'DATA_TRANSFER'); dt.object = prox
    dt.use_vert_data = True; dt.data_types_verts = {'VGROUP_WEIGHTS'}; dt.vert_mapping = 'POLYINTERP_NEAREST'
    dt.layers_vgroup_select_src = 'ALL'; dt.layers_vgroup_select_dst = 'NAME'
    bpy.ops.object.modifier_apply(modifier='dt')
    fix_humanoid_weights(mesh, lm)
    bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
    bpy.ops.object.vertex_group_smooth(group_select_mode='ALL', factor=0.5, repeat=4)
    bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL', limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode='ALL', lock_active=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.data.objects.remove(prox, do_unlink=True)
    for b in arm.bones:
        if b.name in ('weapon', 'shield'): b.use_deform = True
    unify_seam_weights(mesh)
    mesh.parent = rig; mesh.matrix_parent_inverse = rig.matrix_world.inverted()
    am = mesh.modifiers.new('Armature', 'ARMATURE'); am.object = rig
    # unweighted verts check
    unw = sum(1 for v in mesh.data.vertices if not any(g.weight > 1e-4 for g in v.groups))
    return rig, lm, unw


def attach_rigid(prop, rig, bone_name, world_matrix):
    """skin a prop mesh 100% to one bone, placed at `world_matrix` in the rest pose."""
    prop.matrix_world = world_matrix
    bpy.ops.object.select_all(action='DESELECT'); prop.select_set(True); bpy.context.view_layer.objects.active = prop
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    vg = prop.vertex_groups.new(name=bone_name); vg.add(range(len(prop.data.vertices)), 1.0, 'REPLACE')
    prop.parent = rig; prop.matrix_parent_inverse = rig.matrix_world.inverted()
    am = prop.modifiers.new('Armature', 'ARMATURE'); am.object = rig


def unify_seam_weights(obj, eps=1e-5):
    """glTF splits vertices along UV seams. Smoothing treats the two sides separately, so their weights drift apart and the
    seam cracks open when the mesh deforms. Give every set of coincident vertices the same (averaged, top-4, normalised) weights."""
    from mathutils import kdtree
    me = obj.data; n = len(me.vertices)
    kd = kdtree.KDTree(n)
    for v in me.vertices: kd.insert(v.co, v.index)
    kd.balance()
    gi = {g.index: g for g in obj.vertex_groups}
    seen = set(); fixed = 0
    for v in me.vertices:
        if v.index in seen: continue
        cl = [j for (_, j, _) in kd.find_range(v.co, eps)]
        seen.update(cl)
        if len(cl) < 2: continue
        acc = {}
        for j in cl:
            for g in me.vertices[j].groups:
                acc[g.group] = acc.get(g.group, 0.0) + g.weight / len(cl)
        top = sorted(acc.items(), key=lambda kv: -kv[1])[:4]; s = sum(w for _, w in top) or 1.0
        for j in cl:
            for g in list(me.vertices[j].groups):
                gi[g.group].remove([j])
            for gidx, w in top:
                gi[gidx].add([j], w / s, 'REPLACE')
        fixed += 1
    return fixed


def sharpen_knees(mesh, lm, band=0.03):
    """Bone heat spreads the thigh/calf blend over most of the leg, so a bent knee reads as a soft rubber-hose curve.
    Re-split each vertex's leg share between thigh and calf(+foot) by height: a narrow smoothstep band around the knee
    joint, everything above it on the thigh, everything below it on the shin. Pelvis/other shares are untouched."""
    gi = {g.name: g for g in mesh.vertex_groups}
    n = 0
    for v in mesh.data.vertices:
        w = {mesh.vertex_groups[g.group].name: g.weight for g in v.groups}
        if not w: continue
        z = v.co.z; changed = False
        for s in 'LR':
            kz = lm[f'{s}_knee'][2]
            th = w.get(f'{s}_thigh', 0.0); low = {b: w.get(f'{s}_{b}', 0.0) for b in ('calf', 'foot', 'toe')}
            lo = sum(low.values()); S = th + lo
            if S < 0.05 or z > lm[f'{s}_hip'][2] - 0.06: continue
            t = min(1.0, max(0.0, (kz + band - z) / (2 * band))); k = t * t * (3 - 2 * t)     # share that goes below the knee
            w[f'{s}_thigh'] = S * (1 - k)
            if lo > 1e-6:
                for b, val in low.items(): w[f'{s}_{b}'] = S * k * val / lo
            else:
                w[f'{s}_calf'] = S * k
            changed = True
        if changed:
            n += 1
            for nm in list(w):
                if nm in gi:
                    if w[nm] > 1e-4: gi[nm].add([v.index], w[nm], 'REPLACE')
                    else: gi[nm].remove([v.index])
    return n


def fix_humanoid_weights(mesh, lm):
    """Clean up bone-heat bleed: (1) clavicles only drive the shoulder area, never the chest/waist below it;
    (2) the crotch / tunic front-back between the legs follows the pelvis more than either thigh, so it does not tear
    when the legs split (walk, lunge, kneel)."""
    H = lm['H']; sx = lm.get('spine_x', 0.0)
    gi = {g.name: g for g in mesh.vertex_groups}
    hip_dx = abs(lm['L_hip'][0] - lm['R_hip'][0]) / 2
    pel_z = lm.get('pelvis_z', 0.53 * H); knee_z = (lm['L_knee'][2] + lm['R_knee'][2]) / 2
    for v in mesh.data.vertices:
        w = {mesh.vertex_groups[g.group].name: g.weight for g in v.groups}
        if not w: continue
        x, y, z = v.co
        for s_ in 'LR':
            c = f'{s_}_clavicle'
            if c in w and z < lm[f'{s_}_shoulder'][2] - 0.02 * H:
                k = min(1.0, (lm[f'{s_}_shoulder'][2] - 0.02 * H - z) / (0.04 * H))
                w['spine_03'] = w.get('spine_03', 0) + w[c] * k; w[c] *= (1 - k)
        cw = lm.get('crotch_w', 1.1)                         # half-width of the crotch zone, in hip half-widths
        if knee_z + 0.02 * H < z < pel_z + 0.02 * H and abs(x - sx) < hip_dx * cw:
            f = 0.85 * min(1.0, 1.4 * (1 - abs(x - sx) / (hip_dx * cw)))
            for t in ('L_thigh', 'R_thigh'):
                if t in w:
                    w['pelvis'] = w.get('pelvis', 0) + w[t] * f; w[t] *= (1 - f)
        for s_ in 'LR':                                      # the sole belongs to the foot only (no calf pull on the sole edge)
            c = f'{s_}_calf'
            if c in w and z < lm[f'{s_}_ankle'][2] - 0.01 and (x - sx) * (1 if s_ == 'L' else -1) > 0:
                w[f'{s_}_foot'] = w.get(f'{s_}_foot', 0) + w[c]; w[c] = 0.0
        tot = sum(w.values()) or 1
        for n_, val in w.items():
            if n_ in gi: gi[n_].add([v.index], val / tot, 'REPLACE')
