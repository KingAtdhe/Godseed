"""Quadruped (horse) leg IK + in-place trot for the Outrider horse rig (Z-up, head toward -Y).
Each leg: upper bone (shoulder/thigh) FK follows the hoof; the next two bones (forearm+cannon / gaskin+cannon) are a 2-bone
IK chain to the fetlock; the hoof keeps its rest orientation (+ pitch). Trot = diagonal pairs (LF+RB, RF+LB).
"""
import math
from mathutils import Vector

LEGS = {'LF': ('L_F_upper', 'L_F_fore', 'L_F_cannon', 'L_F_hoof'), 'RF': ('R_F_upper', 'R_F_fore', 'R_F_cannon', 'R_F_hoof'),
        'LB': ('L_B_thigh', 'L_B_shin', 'L_B_cannon', 'L_B_hoof'), 'RB': ('R_B_thigh', 'R_B_shin', 'R_B_cannon', 'R_B_hoof')}


def rest(rig):
    out = {}
    for k, (u, a, b, h) in LEGS.items():
        out[k] = {'fetlock': Vector(rig.data.bones[b].tail_local), 'top': Vector(rig.data.bones[u].head_local)}
    return out


def leg_spec(rig, k, dy=0.0, dz=0.0, pitch=0.0, upper_follow=0.45):
    """returns (rotation entry for the upper bone, chain entry, flat entry) for leg k with the hoof moved by dy/dz."""
    u, a, b, h = LEGS[k]
    r = rest(rig)[k]
    f = r['fetlock'] + Vector((0, dy, dz))
    L = (r['top'] - r['fetlock']).length
    ang = math.degrees(math.atan2(dy, L)) * upper_follow          # + dy (hoof back) -> + X rotation swings the leg back
    # the middle joint points where it bends: the front KNEE (carpus) sits forward of the line when the leg flexes (the
    # cannon folds back under it), the HOCK points backward. (v1 put both poles behind: the near-straight forelegs were
    # then twisted 140-160 deg about their own axis to bend the wrong way - the 'deformed, glitched' front legs.)
    fwd = -1.0 if k.endswith('F') else 1.0
    # pole = the rest middle joint pushed further along its OWN rest bend direction (from the modelled leg), so a hoof at
    # its rest spot gives exactly the rest pose (no twist), and the joint keeps bending in the modelled plane
    hA = Vector(rig.data.bones[a].head_local); mid = Vector(rig.data.bones[a].tail_local)
    line = (r['fetlock'] - hA).normalized(); off = (mid - hA) - line * (mid - hA).dot(line)
    bend = off.normalized() if off.length > 1e-3 else Vector((0, fwd, 0))
    if bend.y * fwd < 0: bend = Vector((0, fwd, 0))
    p_ = mid + bend * 0.6 + Vector((0, dy, dz)) * 0.5
    pole = tuple(p_)
    return {u: (ang, 0, 0)}, {k: (a, b, tuple(f), pole)}, {h: pitch}


def trot_keys(rig, frames=24, stride=0.70, lift=0.16, bob=0.035, extra=None):
    """in-place trot: diagonal pairs; stance hooves move back at ground speed. Returns [(frame, spec)], info."""
    keys = []
    for fr in range(0, frames + 1):
        p = (fr % frames) / frames
        spec = {'chains': {}, 'flat': {}}
        for k, ph0 in (('LF', 0.0), ('RB', 0.0), ('RF', 0.5), ('LB', 0.5)):
            q = (p - ph0) % 1.0
            if q < 0.5:                                   # stance
                t = q / 0.5; dy = -stride / 2 + stride * t; dz = 0.0
                pitch = -18 * max(0.0, (t - 0.75) / 0.25)                   # break-over at the end of stance
                if pitch < 0: dz = 0.06 * math.sin(math.radians(-pitch))
            else:                                         # swing: hoof folds up and comes forward
                t = (q - 0.5) / 0.5; e = 0.5 - 0.5 * math.cos(math.pi * t)
                dy = stride / 2 - stride * e; dz = lift * math.sin(math.pi * t)
                pitch = -30 * math.sin(math.pi * min(1.0, t * 1.4))
            rot, ch, fl = leg_spec(rig, k, dy, dz, pitch)
            spec.update(rot); spec['chains'].update(ch); spec['flat'].update(fl)
        up = 0.5 - 0.5 * math.cos(4 * math.pi * (p - 0.12))           # two bounces per cycle (one per diagonal)
        spec['hips@loc'] = (0, 0, -0.02 + bob * up)
        spec['neck_01'] = (4 - 6 * up, 0, 0); spec['head'] = (-2 + 4 * up, 0, 0)
        spec['tail_01'] = (-6 * up, 0, 3 * math.sin(2 * math.pi * p)); spec['tail_02'] = (0, 0, 5 * math.sin(2 * math.pi * p - 0.8))
        if extra: spec.update(extra(p, up))
        keys.append((fr, spec))
    return keys, {'speed_m_s': round(2 * stride / frames * 30, 3)}
