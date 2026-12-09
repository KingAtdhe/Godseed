"""Keyframe helpers for the shared humanoid rig.

Poses are written as rotations about the ARMATURE axes (X = character's left, -Y = forward, Z = up), in degrees,
applied in each bone's parent frame, so a spec reads naturally:
  L_upperarm (0, 70, 0)  -> left arm swings down from T-pose      R_upperarm (0, -70, 0) -> right arm down
  *_thigh (-25, 0, 0)    -> leg swings forward                    *_calf (+40, 0, 0)     -> knee bends
  spine (+10, 0, 0)      -> lean forward                          L_forearm (0,0,-40) / R_forearm (0,0,+40) -> elbows bend forward
`pelvis_loc` = (x, y, z) offset in metres. Prop bones can be aimed in world space with `aim` = {bone: (dir, up)}.
"""
import math
import bpy
from mathutils import Vector, Matrix, Euler, Quaternion


def clean(M):
    """pose matrices written back from IK/aim can carry a little scale/shear (unreachable targets, accumulated float
    error). Bone scale is not keyed, so it would silently persist into every clip and the export (seen on the Slinger:
    shin 0.66 x 1.23). Keep rotation + translation only."""
    return Matrix.LocRotScale(M.translation, M.to_quaternion().normalized(), (1.0, 1.0, 1.0))


def q_local(rig, bname, rot_deg):
    B = rig.data.bones[bname].matrix_local.to_3x3()
    R = Euler([math.radians(a) for a in rot_deg], 'XYZ').to_matrix()
    return (B.inverted() @ R @ B).to_quaternion()


def apply_pose(rig, spec, base=None):
    """base: dict applied first (e.g. the idle 'arms down' pose), spec adds on top (component-wise sum)."""
    full = {}
    for d in (base or {}), spec:
        for k, v in d.items():
            if k in ('pelvis_loc', 'aim', 'ik', 'ikrel', 'align', 'legs', 'chains', 'flat'):
                full[k] = v; continue
            a = full.get(k, (0, 0, 0)); full[k] = tuple(a[i] + v[i] for i in range(3))
    for pb in rig.pose.bones:
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = q_local(rig, pb.name, full[pb.name]) if pb.name in full else Quaternion()
        pb.location = Vector(); pb.scale = Vector((1.0, 1.0, 1.0))
    if 'pelvis_loc' in full:
        pel = rig.pose.bones['pelvis']; B = rig.data.bones['pelvis'].matrix_local.to_3x3()
        pel.location = B.inverted() @ Vector(full['pelvis_loc'])
    for k, v in full.items():   # generic '<bone>@loc' = translation in armature axes (metres)
        if k.endswith('@loc'):
            b = k[:-4]; B = rig.data.bones[b].matrix_local.to_3x3()
            rig.pose.bones[b].location = B.inverted() @ Vector(v)
    bpy.context.view_layer.update()
    for side, (tg, pole, pitch, yaw) in (full.get('legs') or {}).items():
        ik_chain(rig, f'{side}_thigh', f'{side}_calf', tg, pole)
        import locomotion as LOC
        # foot = its rest orientation turned by pitch (about the foot's lateral axis) and yaw (about world Z):
        # keeps the sole level side-to-side (no roll), unlike a minimal 'aim' rotation
        rf = LOC.rest_feet(rig)[side]
        flat = Vector((rf['dir'].x, rf['dir'].y, 0)).normalized(); lateral = flat.cross(Vector((0, 0, 1))).normalized()
        sgn = 1 if side == 'L' else -1
        Rw = Matrix.Rotation(math.radians(sgn * yaw), 3, 'Z') @ Matrix.Rotation(math.radians(pitch), 3, lateral)
        for bn, use in ((f'{side}_foot', True), (f'{side}_toe', True)):
            pb = rig.pose.bones[bn]; Rrest = rig.data.bones[bn].matrix_local.to_3x3()
            Rd = (Rw if bn.endswith('_foot') or pitch >= 0 else Matrix.Rotation(math.radians(sgn * yaw), 3, 'Z')) @ Rrest
            M2 = Rd.to_4x4(); M2.translation = pb.matrix.translation; pb.matrix = clean(M2)
            bpy.context.view_layer.update()
    for nm, (upper, lower, tg, pole) in (full.get('chains') or {}).items():      # generic 2-bone IK chains (quadruped legs)
        ik_chain(rig, upper, lower, tg, pole)
    for bn, pitch in (full.get('flat') or {}).items():                           # hooves: rest orientation pitched about X
        pb = rig.pose.bones[bn]; Rrest = rig.data.bones[bn].matrix_local.to_3x3()
        M2 = (Matrix.Rotation(math.radians(pitch), 3, 'X') @ Rrest).to_4x4(); M2.translation = pb.matrix.translation
        pb.matrix = clean(M2); bpy.context.view_layer.update()
    for side, (tg, pole) in (full.get('ik') or {}).items():
        ik_arm(rig, side, tg, pole)
    for side, (bn, tg, pole) in (full.get('ikrel') or {}).items():   # IK target given in the rest frame of a body bone:
        M = rig.pose.bones[bn].matrix @ rig.data.bones[bn].matrix_local.inverted()   # it rides along with that bone
        ik_arm(rig, side, tuple(M @ Vector(tg)), tuple(M @ Vector(pole)))
    for bname, (d, up) in (full.get('aim') or {}).items():
        aim_world(rig, bname, Vector(d), Vector(up))
    for bname, (vloc, target) in (full.get('align') or {}).items():
        # minimal extra rotation so that the bone-local vector `vloc` points along `target` (armature space)
        pb = rig.pose.bones[bname]; M = pb.matrix.copy(); R = M.to_3x3()
        cur = (R @ Vector(vloc)).normalized(); q = cur.rotation_difference(Vector(target).normalized())
        M2 = (q.to_matrix() @ R).to_4x4(); M2.translation = M.translation; pb.matrix = clean(M2)
        bpy.context.view_layer.update()
    return full


def aim_world(rig, bname, direction, up):
    """rotate a (prop) bone so its Y axis points along `direction` (armature space) with Z toward `up`."""
    pb = rig.pose.bones[bname]
    y = direction.normalized(); x = y.cross(up).normalized(); z = x.cross(y)
    M = Matrix((x, y, z)).transposed().to_4x4(); M.translation = pb.matrix.translation
    pb.matrix = clean(M)
    bpy.context.view_layer.update()


_LASTQ = {}


def key_all(rig, frame):
    for pb in rig.pose.bones:
        # keep consecutive keys in the same quaternion hemisphere, otherwise the curve interpolates through a flip
        k = (rig.name, pb.name); q = pb.rotation_quaternion.copy()
        if k in _LASTQ and _LASTQ[k].dot(q) < 0:
            q.negate(); pb.rotation_quaternion = q
        _LASTQ[k] = q.copy()
        pb.keyframe_insert('rotation_quaternion', frame=frame)
        pb.keyframe_insert('location', frame=frame)


def make_clip(rig, name, keys, base=None, loop=False, interp='BEZIER'):
    """keys: list of (frame, spec). For loops the first key is repeated at the end automatically if absent."""
    act = bpy.data.actions.new(name); rig.animation_data_create(); rig.animation_data.action = act
    for k in [k for k in _LASTQ if k[0] == rig.name]: del _LASTQ[k]
    if loop and keys[-1][1] is not keys[0][1]:
        pass
    for f, spec in keys:
        apply_pose(rig, spec, base); key_all(rig, f)
    for fc in _fcurves(act):
        for kp in fc.keyframe_points:
            kp.interpolation = interp
    act.use_fake_user = True
    act.frame_range = (keys[0][0], keys[-1][0]); act.use_frame_range = True
    if loop: act.use_cyclic = True
    return act


def _fcurves(act):
    if hasattr(act, 'fcurves') and len(getattr(act, 'fcurves', [])):
        return list(act.fcurves)
    out = []
    for layer in getattr(act, 'layers', []):
        for strip in layer.strips:
            for cb in strip.channelbags:
                out.extend(cb.fcurves)
    return out


def mirror(spec):
    """swap L/R and mirror rotations (about X stays, Y/Z flip sign) for walk cycles."""
    out = {}
    for k, v in spec.items():
        if k in ('pelvis_loc', 'aim'):
            out[k] = v; continue
        k2 = k.replace('L_', '#').replace('R_', 'L_').replace('#', 'R_')
        out[k2] = (v[0], -v[1], -v[2])
    if 'pelvis_loc' in spec:
        x, y, z = spec['pelvis_loc']; out['pelvis_loc'] = (-x, y, z)
    return out


def ik_arm(rig, side, target, pole):
    ik_chain(rig, f'{side}_upperarm', f'{side}_forearm', target, pole)


_POLE = {}


def ik_chain(rig, upper, lower, target, pole):
    """2-bone IK (upper, lower): put the end of `lower` at `target` (armature space) with the middle joint toward `pole`.
    Solved with a temporary Blender IK constraint, then written back as plain FK rotations (no constraint is kept)."""
    up = rig.pose.bones[upper]; fa = rig.pose.bones[lower]
    t = bpy.data.objects.new('_ikT', None); p = bpy.data.objects.new('_ikP', None)
    bpy.context.scene.collection.objects.link(t); bpy.context.scene.collection.objects.link(p)
    t.location = rig.matrix_world @ Vector(target); p.location = rig.matrix_world @ Vector(pole)
    c = fa.constraints.new('IK'); c.target = t; c.pole_target = p; c.chain_count = 2; c.pole_angle = math.radians(-90)
    bpy.context.view_layer.update()
    key = (rig.name, upper)
    if key not in _POLE:
        # calibrate once per chain: with the target pulled 25 % toward the chain root (forces a clear bend), find the pole
        # angle whose middle joint lands closest to the pole side; a straight chain would make every angle look equal
        root = up.matrix.translation.copy(); tgt = Vector(target)
        t.location = rig.matrix_world @ (root + (tgt - root) * 0.75)
        best = None
        for pa in range(-180, 180, 10):
            c.pole_angle = math.radians(pa); bpy.context.view_layer.update()
            mid = fa.matrix.translation; line = (tgt - root).normalized()
            off = (mid - root) - line * (mid - root).dot(line)                  # bend direction of the middle joint
            want = (Vector(pole) - root) - line * (Vector(pole) - root).dot(line)
            score = off.normalized().dot(want.normalized()) if off.length > 1e-4 and want.length > 1e-4 else -1
            if best is None or score > best[0]: best = (score, pa)
        _POLE[key] = best[1]
        t.location = rig.matrix_world @ Vector(target)
    c.pole_angle = math.radians(_POLE[key]); bpy.context.view_layer.update()
    mu, mf = up.matrix.copy(), fa.matrix.copy()
    fa.constraints.remove(c)
    bpy.data.objects.remove(t); bpy.data.objects.remove(p)
    bpy.context.view_layer.update()
    up.matrix = clean(mu); bpy.context.view_layer.update()
    fa.matrix = clean(mf); bpy.context.view_layer.update()


# ---------------- baked clips: interpolate the *spec* every frame and solve IK per frame ----------------
def _lerp(a, b, t):
    """interpolate two spec values of the same shape (numbers, tuples, Vectors, dicts of those)."""
    if isinstance(a, dict) and isinstance(b, dict):
        out = {}
        for k in set(a) | set(b):
            if k in a and k in b: out[k] = _lerp(a[k], b[k], t)
            else: out[k] = a.get(k, b.get(k)) if t < 0.5 else b.get(k, a.get(k))
        return out
    if isinstance(a, (tuple, list, Vector)) and isinstance(b, (tuple, list, Vector)) and len(a) == len(b):
        return tuple(_lerp(x, y, t) for x, y in zip(a, b))
    if isinstance(a, (int, float)) and isinstance(b, (int, float)):
        return a + (b - a) * t
    return a if t < 0.5 else b


def _norm(spec):
    """rotation keys missing on one side interpolate from/to 0; structural keys (legs/ik/aim/align) are kept as given."""
    return spec


def make_clip_baked(rig, name, keys, base=None, loop=False, ease='smooth'):
    """Like make_clip, but every frame is posed from an eased interpolation of the neighbouring key *specs*, so IK feet
    stay exactly planted and hands follow their targets between keys. Keys are written per frame (linear)."""
    act = bpy.data.actions.new(name); rig.animation_data_create(); rig.animation_data.action = act
    for k in [k for k in _LASTQ if k[0] == rig.name]: del _LASTQ[k]
    rotkeys = set()
    for _, sp in keys:
        rotkeys |= {k for k, v in sp.items() if k not in ('pelvis_loc', 'aim', 'ik', 'ikrel', 'align', 'legs', 'chains', 'flat') and not k.endswith('@loc')}
    def filled(sp):
        s = dict(sp)
        for k in rotkeys: s.setdefault(k, (0, 0, 0))
        return s
    STRUCT = ('ik', 'ikrel', 'legs', 'chains', 'flat', 'align', 'aim')
    def sig(sp):
        return tuple(sorted((k, tuple(sorted(sp[k].keys())) if isinstance(sp[k], dict) else ()) for k in STRUCT if k in sp))
    def snapshot():
        return {pb.name: (pb.rotation_quaternion.copy(), pb.location.copy()) for pb in rig.pose.bones}
    for i in range(len(keys) - 1):
        (fa, sa), (fb, sb) = keys[i], keys[i + 1]
        A, B = filled(sa), filled(sb)
        last = (i == len(keys) - 2)
        if sig(A) != sig(B):
            # the two keys use different constraint sets (e.g. IK hands -> free arms, aligned shield -> none): a spec
            # lerp would switch them in ONE frame (a pop). Blend the two finished poses joint by joint instead.
            apply_pose(rig, A, base); PA = snapshot(); apply_pose(rig, B, base); PB = snapshot()
            for f in range(fa, fb + (1 if last else 0)):
                t = (f - fa) / (fb - fa)
                if ease == 'smooth': t = t * t * (3 - 2 * t)
                for pb in rig.pose.bones:
                    qa, la = PA[pb.name]; qb, lb = PB[pb.name]
                    if qa.dot(qb) < 0: qb = -qb
                    pb.rotation_quaternion = qa.slerp(qb, t); pb.location = la.lerp(lb, t)
                bpy.context.view_layer.update(); key_all(rig, f)
            continue
        for f in range(fa, fb + (1 if last else 0)):
            t = (f - fa) / (fb - fa)
            if ease == 'smooth': t = t * t * (3 - 2 * t)
            apply_pose(rig, _lerp(A, B, t), base); key_all(rig, f)
    for fc in _fcurves(act):
        for kp in fc.keyframe_points: kp.interpolation = 'LINEAR'
    act.use_fake_user = True
    act.frame_range = (keys[0][0], keys[-1][0]); act.use_frame_range = True
    if loop: act.use_cyclic = True
    return act


def grounded(rig, mesh, spec, base=None, floor=0.0):
    """return `spec` with pelvis_loc z shifted so the posed mesh's lowest point sits on `floor` (for lying/kneeling keys)."""
    import numpy as np
    keep = rig.animation_data.action if rig.animation_data else None
    if keep: rig.animation_data.action = None              # an assigned action would override the pose on update
    apply_pose(rig, spec, base)
    ev = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
    c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c); ev.to_mesh_clear()
    M = np.array(mesh.matrix_world); z = (c.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3])[:, 2].min()
    lk = 'pelvis_loc' if 'pelvis' in rig.pose.bones else next(k for k in ('hips@loc', 'body@loc', 'trunk_01@loc', 'seed@loc') if k[:-4] in rig.pose.bones)
    s = dict(spec); x, y, zz = s.get(lk, (0, 0, 0)); s[lk] = (x, y, float(zz + (floor - z)))
    apply_pose(rig, {})
    if keep: rig.animation_data.action = keep
    return s


def blend_specs(a, b, t):
    """halfway (or t) pose between two specs; rotation keys missing on one side count as (0, 0, 0)."""
    keys = {k for k in set(a) | set(b) if k not in ('pelvis_loc', 'aim', 'ik', 'ikrel', 'align', 'legs', 'chains', 'flat') and not k.endswith('@loc')}
    A = dict(a); B = dict(b)
    for k in keys: A.setdefault(k, (0, 0, 0)); B.setdefault(k, (0, 0, 0))
    return _lerp(A, B, t)


def clamp_floor(rig, meshes, act, bone, tol=0.002, every=1):
    """No frame may push the unit through the floor: wherever the lowest mesh point of `act` is below -tol, the given
    root-ish bone is raised by exactly that much (location keyed on that frame). Returns the worst correction (m)."""
    import numpy as np
    sc = bpy.context.scene; keep = rig.animation_data.action; rig.animation_data.action = act
    pb = rig.pose.bones[bone]; Bi = rig.data.bones[bone].matrix_local.to_3x3().inverted()
    worst = 0.0; fixes = {}
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    for f in range(f0, f1 + 1, every):
        sc.frame_set(f); dg = bpy.context.evaluated_depsgraph_get(); mz = 1e9
        for o in meshes:
            e = o.evaluated_get(dg); me = e.to_mesh(); c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c)
            M = np.array(o.matrix_world); mz = min(mz, float((c.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3])[:, 2].min())); e.to_mesh_clear()
        if mz < -tol: fixes[f] = (pb.location.copy(), -mz); worst = max(worst, -mz)
    for f, (loc, dz) in fixes.items():
        pb.location = loc + Bi @ Vector((0, 0, dz)); pb.keyframe_insert('location', frame=f)
    rig.animation_data.action = keep
    return round(worst, 4)
