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


def q_local(rig, bname, rot_deg):
    B = rig.data.bones[bname].matrix_local.to_3x3()
    R = Euler([math.radians(a) for a in rot_deg], 'XYZ').to_matrix()
    return (B.inverted() @ R @ B).to_quaternion()


def apply_pose(rig, spec, base=None):
    """base: dict applied first (e.g. the idle 'arms down' pose), spec adds on top (component-wise sum)."""
    full = {}
    for d in (base or {}), spec:
        for k, v in d.items():
            if k in ('pelvis_loc', 'aim', 'ik', 'align'):
                full[k] = v; continue
            a = full.get(k, (0, 0, 0)); full[k] = tuple(a[i] + v[i] for i in range(3))
    for pb in rig.pose.bones:
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = q_local(rig, pb.name, full[pb.name]) if pb.name in full else Quaternion()
        pb.location = Vector()
    if 'pelvis_loc' in full:
        pel = rig.pose.bones['pelvis']; B = rig.data.bones['pelvis'].matrix_local.to_3x3()
        pel.location = B.inverted() @ Vector(full['pelvis_loc'])
    for k, v in full.items():   # generic '<bone>@loc' = translation in armature axes (metres)
        if k.endswith('@loc'):
            b = k[:-4]; B = rig.data.bones[b].matrix_local.to_3x3()
            rig.pose.bones[b].location = B.inverted() @ Vector(v)
    bpy.context.view_layer.update()
    for side, (tg, pole) in (full.get('ik') or {}).items():
        ik_arm(rig, side, tg, pole)
    for bname, (d, up) in (full.get('aim') or {}).items():
        aim_world(rig, bname, Vector(d), Vector(up))
    for bname, (vloc, target) in (full.get('align') or {}).items():
        # minimal extra rotation so that the bone-local vector `vloc` points along `target` (armature space)
        pb = rig.pose.bones[bname]; M = pb.matrix.copy(); R = M.to_3x3()
        cur = (R @ Vector(vloc)).normalized(); q = cur.rotation_difference(Vector(target).normalized())
        M2 = (q.to_matrix() @ R).to_4x4(); M2.translation = M.translation; pb.matrix = M2
        bpy.context.view_layer.update()
    return full


def aim_world(rig, bname, direction, up):
    """rotate a (prop) bone so its Y axis points along `direction` (armature space) with Z toward `up`."""
    pb = rig.pose.bones[bname]
    y = direction.normalized(); x = y.cross(up).normalized(); z = x.cross(y)
    M = Matrix((x, y, z)).transposed().to_4x4(); M.translation = pb.matrix.translation
    pb.matrix = M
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
    """2-bone IK for <side>_upperarm/_forearm: put the wrist at `target` (armature space) with the elbow toward `pole`.
    Solved with a temporary Blender IK constraint, then written back as plain FK rotations (no constraint is kept)."""
    up = rig.pose.bones[f'{side}_upperarm']; fa = rig.pose.bones[f'{side}_forearm']
    t = bpy.data.objects.new('_ikT', None); p = bpy.data.objects.new('_ikP', None)
    bpy.context.scene.collection.objects.link(t); bpy.context.scene.collection.objects.link(p)
    t.location = rig.matrix_world @ Vector(target); p.location = rig.matrix_world @ Vector(pole)
    c = fa.constraints.new('IK'); c.target = t; c.pole_target = p; c.chain_count = 2; c.pole_angle = math.radians(-90)
    bpy.context.view_layer.update()
    best = None
    for pa in (-90, 90, 0, 180):          # pick the pole angle that actually bends the elbow toward the pole
        c.pole_angle = math.radians(pa); bpy.context.view_layer.update()
        err = (fa.matrix.translation - Vector(pole)).length
        if best is None or err < best[0]: best = (err, pa)
    c.pole_angle = math.radians(best[1]); bpy.context.view_layer.update()
    mu, mf = up.matrix.copy(), fa.matrix.copy()
    fa.constraints.remove(c)
    bpy.data.objects.remove(t); bpy.data.objects.remove(p)
    bpy.context.view_layer.update()
    up.matrix = mu; bpy.context.view_layer.update()
    fa.matrix = mf; bpy.context.view_layer.update()
