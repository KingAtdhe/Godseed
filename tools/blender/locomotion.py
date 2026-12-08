"""Leg IK, foot planting and procedural in-place walk keys for the shared humanoid rig (Z-up, character faces -Y).

Specs consumed by troop_anim.apply_pose (see there):
  'legs': {'L': (ankle_xyz, pole_xyz, pitch_deg, yaw_deg), 'R': ...}
      thigh/calf solved by IK so the ankle sits exactly on ankle_xyz (armature space); then the foot bone is turned so
      its direction is the rest direction pitched by pitch_deg (+ = toes up, heel strike) and yawed by yaw_deg (+ = toes out).
walk_keys() returns per-frame specs for an in-place cycle in which the stance foot moves back at constant ground speed
(no sliding relative to the ground the engine moves at), the swing foot arcs forward, and pelvis, chest and arms follow
the classic contact / down / passing / up rhythm.
"""
import math
from mathutils import Vector, Matrix


POLE_MODE = 'classic'


def rest_feet(rig):
    out = {}
    for s in 'LR':
        b = rig.data.bones[f'{s}_foot']; t = rig.data.bones[f'{s}_thigh']
        out[s] = {'ankle': Vector(b.head_local), 'ball': Vector(b.tail_local), 'hip': Vector(t.head_local),
                  'dir': (Vector(b.tail_local) - Vector(b.head_local)).normalized()}
    return out


def foot_dir(rest_dir, pitch, yaw, side):
    """rest foot direction pitched (+ toes up) about the lateral axis and yawed (+ toes out)."""
    flat = Vector((rest_dir.x, rest_dir.y, 0)).normalized()
    lateral = flat.cross(Vector((0, 0, 1))).normalized()
    d = Matrix.Rotation(math.radians(pitch), 3, lateral) @ rest_dir
    sgn = 1 if side == 'L' else -1
    return (Matrix.Rotation(math.radians(sgn * yaw), 3, 'Z') @ d).normalized()


def rolled(rig, side, dx=0.0, dy=0.0, dz=0.0, pitch=0.0, heel=0.06):
    """ankle position for a foot placed flat at (rest + dx, dy, dz) and then rolled by `pitch` about the right pivot:
    toes down (pitch < 0) rolls over the ball, toes up (pitch > 0) rolls on the heel, so the contact point never slides."""
    rf = rest_feet(rig)[side]
    a = rf['ankle'] + Vector((dx, dy, dz))
    flat = Vector((rf['dir'].x, rf['dir'].y, 0)).normalized()
    lateral = flat.cross(Vector((0, 0, 1))).normalized()
    if pitch < 0:
        piv = rf['ball'] + Vector((dx, dy, dz)); piv.z = dz
    elif pitch > 0:
        piv = a - flat * heel; piv.z = dz
    else:
        return a
    return piv + Matrix.Rotation(math.radians(pitch), 3, lateral) @ (a - piv)


def leg(rig, side, ankle, pitch=0.0, yaw=0.0, pole=None):
    """convenience: build a 'legs' entry for one side; pole defaults to 0.6 m in front of the knee line, along the
    direction the (yawed) foot points, so the knee always tracks over the toes."""
    rf = rest_feet(rig)[side]
    a = Vector(ankle)
    if pole is None:
        mid = (rf['hip'] + a) / 2
        if POLE_MODE == 'foot':                       # knee over the toes (feet modelled pointing forward)
            fd = foot_dir(rf['dir'], 0.0, yaw, side); fd = Vector((fd.x, fd.y, 0)).normalized()
            pole = tuple(mid + fd * 0.6)
        elif POLE_MODE == 'forward':                  # knee straight ahead (shoes modelled toed-out: no bow legs)
            pole = (mid.x, mid.y - 0.6, mid.z)
        else:                                         # classic (Militia v2): ahead, 6 cm outward
            out = 0.06 if side == 'L' else -0.06
            pole = (mid.x + out, mid.y - 0.6, mid.z)
    return (tuple(a), tuple(pole), pitch, yaw)


def walk_keys(rig, frames=32, stride=0.55, lift=0.10, bob=0.022, sway=0.018, step=1, arm_swing=14, toe_out=6,
              extra=None, soft=0.012):
    """In-place walk. `stride` = one step length (m); speed = 2*stride per cycle. Returns [(frame, spec), ...]."""
    rf = rest_feet(rig)
    L = (rf['L']['hip'] - rf['L']['ankle']).length
    drop = L - math.sqrt(max(L * L - (stride / 2) ** 2, 1e-4)) + soft      # pelvis lowering needed to reach the step (+ soft knee)
    keys = []
    for f in range(0, frames + 1, step):
        p = (f % frames) / frames
        spec = {'legs': {}}
        for side, ph0 in (('L', 0.0), ('R', 0.5)):
            q = (p - ph0) % 1.0                       # 0 = heel strike of this foot
            base = rf[side]['ankle']
            if q < 0.5:                               # stance: moves back at constant speed (ground speed)
                t = q / 0.5
                y = -stride / 2 + stride * t
                z = 0.0
                pitch = 14 * max(0.0, 1 - t / 0.12) - 26 * max(0.0, (t - 0.72) / 0.28)   # heel strike -> flat -> heel off
            else:                                     # swing: forward arc, eased
                t = (q - 0.5) / 0.5
                e = 0.5 - 0.5 * math.cos(math.pi * t)
                y = stride / 2 - stride * e
                z = lift * math.sin(math.pi * t)
                pitch = -26 * (1 - min(1.0, t / 0.35)) + 14 * max(0.0, (t - 0.6) / 0.4)
            # roll about the real contact pivot (ball / heel) so the contact point stays put on the moving ground
            if q < 0.5:
                pos = rolled(rig, side, 0.0, y, 0.0, pitch)
            else:
                pos = rolled(rig, side, 0.0, y, z, pitch)
            spec['legs'][side] = leg(rig, side, tuple(pos), pitch, toe_out)
        # pelvis: lowest just after each contact (down), highest at passing/up; sways over the stance foot
        dz = -drop + bob * (0.5 - 0.5 * math.cos(4 * math.pi * (p - 0.08)))
        dx = sway * math.sin(2 * math.pi * p)          # + toward L while L is the stance foot (p in 0..0.5)
        spec['pelvis_loc'] = (dx, 0.0, dz)
        yaw = -5 * math.cos(2 * math.pi * p)           # hips turn with the forward leg; chest counter-rotates
        spec['pelvis'] = (0, 0, yaw)
        spec['spine_02'] = (3, 0, -yaw * 1.4)
        spec['head'] = (0, 0, yaw * 0.4)
        sw = arm_swing * math.cos(2 * math.pi * p)     # left leg forward at p=0 -> right arm forward
        spec['L_upperarm'] = (sw, 0, 0); spec['R_upperarm'] = (-sw, 0, 0)
        if extra: spec.update(extra(p))
        keys.append((f, spec))
    return keys, {'speed_m_s': round(2 * stride / frames * 30, 3), 'pelvis_drop_m': round(drop, 3)}
