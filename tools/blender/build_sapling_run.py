"""AN_Ember_Sapling_Run and, with KIND=walk, AN_Ember_Sapling_Walk (23 Dec 2026): the scamper and the waddle of the Ember
Sapling, added to Ember_Sapling_anim.glb as one more
animation (mesh, textures, weights and the other clips stay as they are; run it again after build_sapling.py).

  python3 -c "import bpy; __file__='tools/blender/build_sapling_run.py'; exec(open(__file__).read())"   (OUT=<glb> writes elsewhere)
  KIND=walk ...the same line...      only the walk is replaced (build_sapling.py's own trod on the spot: 0 m/s)

It has no legs but four roots. The left and the right one are its feet: each reaches ahead, stands (its tip goes back on a
straight line at PACE, as the ground does) and is flung forward again while the little trunk bounds over it, twisting and
rolling onto the standing side; front and back root flick clear of the ground, crown and branches lag behind like hair.
A root is one bone, so it turns towards its tip and slides along itself for the last centimetres (`stretch` below).
"""
import math, os, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
sys.path.insert(0, os.path.join(ROOT, 'tools', 'blender'))
import bpy
import numpy as np
from mathutils import Matrix, Vector
import troop_anim as TA
import glb_clip

A = f'{ROOT}/art/ember_sapling'
WALK = os.environ.get('KIND') == 'walk'
CLIP = 'AN_Ember_Sapling_Walk' if WALK else 'AN_Ember_Sapling_Run'
FPS, N = 30, 28 if WALK else 16      # 0.93 s for a left and a right step, 0.53 s for two bounds
PACE = 0.75 if WALK else 3.0  # m/s
STAND = 16 if WALK else 5     # frames a root carries: 0.53 s, 0.40 m; 0.17 s, 0.5 m
OUT_X = 0.40                  # where the feet stand beside the middle line (their rest is 0.55)

bpy.ops.wm.open_mainfile(filepath=f'{A}/blend/sapling_anim.blend')
sc = bpy.context.scene; sc.render.fps = FPS
rig = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
tree = [o for o in bpy.data.objects if o.type == 'MESH'][0]
for t in rig.animation_data.nla_tracks: t.mute = True
rig.animation_data.action = None
B, P = rig.data.bones, rig.pose.bones
upd = bpy.context.view_layer.update
co = np.empty(len(tree.data.vertices) * 3); tree.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)


def tip_of(bone):
    """the lowest point near a root's end: what touches the ground"""
    e = B[bone].tail_local; gi = tree.vertex_groups[bone].index
    mine = np.array([any(g.group == gi and g.weight > 0.6 for g in v.groups) for v in tree.data.vertices])
    out = (co[:, :2] - np.array(B[bone].head_local[:2])) @ np.array((e - B[bone].head_local)[:2])
    m = mine & (out > np.percentile(out[mine], 60))
    p = co[m]; low = p[p[:, 2] < p[:, 2].min() + 0.015]
    return Vector((float(low[:, 0].mean()), float(low[:, 1].mean()), float(low[:, 2].min())))


TIP = {b: tip_of(b) for b in ('L_root', 'R_root', 'F_root', 'B_root')}
print('TIPS', {k: tuple(round(x, 3) for x in v) for k, v in TIP.items()})
step = PACE / FPS
# along the ground for each frame a tip stands; `measure` corrects it until what touches the ground (the root's side shoots
# too, further out than its tip) goes back at PACE
WAY = {s: [step * (k - STAND / 2) for k in range(STAND + 1)] for s in 'LR'}


def smooth(u): return u * u * (3 - 2 * u)


def foot(side, i):
    """where the tip of this root is in frame i (place, on the ground?)"""
    s = 1 if side == 'L' else -1
    k = (i - (0 if side == 'L' else N // 2)) % N
    if k <= STAND:
        return Vector((s * OUT_X, WAY[side][k], 0.0)), True
    u = (k - STAND) / (N - STAND)
    # leaves the ground at its speed and meets it at its speed (a cubic through both ends), out and up in between
    d = (N - STAND) * step
    h00, h10, h01, h11 = 2*u**3 - 3*u**2 + 1, u**3 - 2*u**2 + u, -2*u**3 + 3*u**2, u**3 - u**2
    y = h00 * WAY[side][-1] + h10 * d * 0.6 + h01 * WAY[side][0] + h11 * d * 0.6
    return Vector((s * (OUT_X + 0.10 * math.sin(math.pi * u)), y, (0.15 if WALK else 0.24) * math.sin(math.pi * u) ** 0.9)), False


def pose_all(act):
    """keys every frame of the run into `act`; how far a standing root slid along itself, how much the body was raised"""
    rig.animation_data.action = act
    TA._LASTQ.clear()
    stretch = 0.0
    for i in range(N + 1):
        p = 2 * math.pi * i / N                                 # left root stands from 0 to STAND / N
        mid = 2 * math.pi * (STAND / 2) / N                     # the middle of its stand
        side = math.cos(p - mid)                                # 1: over the left root, -1: over the right one
        bound = -math.cos(2 * (p - mid))                        # -1 pressed down on a root, 1 in the air
        lag = math.cos(p - mid - 0.9); lagb = -math.cos(2 * (p - mid) - 1.1)
        yaw = (13 if WALK else 20) * math.sin(p - mid)          # the hip goes with the root that reaches
        if WALK:                                                # a waddle: over each root in turn, highest in the middle of it
            TA.apply_pose(rig, {
                'trunk_01': (5 - 1.5 * lagb, 8 * side, yaw), 'trunk_01@loc': (0.05 * side, 0, 0.035 - 0.022 * bound),
                'trunk_02': (1 - 2 * lagb, -5 * side, -0.6 * yaw), 'trunk_03': (-2 - 2 * lagb, -6 * lag, -0.6 * yaw), 'crown': (-3 - 4 * lagb, -7 * lag, 0),
                'L_branch_01': (0, 3 - 4 * lagb, 7 * math.sin(p - mid) - 3), 'R_branch_01': (0, -3 + 4 * lagb, 7 * math.sin(p - mid) + 3),
                'L_branch_02': (0, 2 - 6 * lagb, -4), 'R_branch_02': (0, -2 + 6 * lagb, 4)})
        else: TA.apply_pose(rig, {
            'trunk_01': (13 - 3 * lagb, 9 * side, yaw), 'trunk_01@loc': (0.035 * side, 0, 0.125 + 0.075 * bound),
            'trunk_02': (4 - 4 * lagb, -6 * side, -0.6 * yaw), 'trunk_03': (-4 - 4 * lagb, -6 * lag, -0.6 * yaw), 'crown': (-9 - 9 * lagb, -7 * lag, 0),
            'L_branch_01': (0, 6 - 9 * lagb, 9 * math.sin(p - mid) - 8), 'R_branch_01': (0, -6 + 9 * lagb, 9 * math.sin(p - mid) + 8),
            'L_branch_02': (0, 4 - 11 * lagb, -8), 'R_branch_02': (0, -4 + 11 * lagb, 8)})
        upd()
        body = P['trunk_01'].matrix @ B['trunk_01'].matrix_local.inverted()
        for b in TIP:
            if b[0] in 'LR':
                want, _ = foot(b[0], i)
            else:                                               # carried a hand above the ground, swinging with each bound
                f = -1 if b[0] == 'F' else 1
                want = Vector((0.01 + 0.04 * lag, f * (0.42 + 0.06 * lagb), 0.15 + 0.08 * lagb))
                if WALK: want = Vector((0.01 + 0.05 * lag, f * (0.46 + 0.04 * lagb), 0.07 + 0.03 * lagb))
            r = B[b].matrix_local
            head = body @ B[b].head_local
            d0 = body.to_3x3() @ (TIP[b] - B[b].head_local)
            d1 = want - head
            R = d0.rotation_difference(d1).to_matrix() @ body.to_3x3() @ r.to_3x3()
            M = R.to_4x4(); M.translation = head + d1.normalized() * (d1.length - d0.length)
            if b[0] in 'LR': stretch = max(stretch, abs(d1.length - d0.length))
            P[b].matrix = TA.clean(M); upd()
        TA.key_all(rig, i)
    for fc in TA._fcurves(act):
        for kp in fc.keyframe_points: kp.interpolation = 'LINEAR'
    act.frame_range = (0, N); act.use_frame_range = True
    up = TA.clamp_floor(rig, [tree], act, 'trunk_01', 0.004)
    rig.animation_data.action = act
    return stretch, up


def measure():
    """lowest point of the mesh in each frame, and how fast (m/s) what stands on the ground left and right goes back up to
    the next one"""
    low, slip, prev = [], {'L': [], 'R': []}, None
    for i in range(N + 1):
        sc.frame_set(i); e = tree.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = e.to_mesh()
        c = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', c); c = c.reshape(-1, 3); e.to_mesh_clear()
        low.append(float(c[:, 2].min()))
        if prev is not None:
            for s, at in (('L', c[:, 0] > 0), ('R', c[:, 0] < 0)):
                on = (c[:, 2] < 0.015) & (prev[:, 2] < 0.015) & at
                slip[s].append(float(np.median((c - prev)[on, 1])) * FPS if on.any() else None)
        prev = c
    return low, slip


for turn in range(6):
    act = bpy.data.actions.new(CLIP)
    stretch, up = pose_all(act)
    low, slip = measure()
    if turn == 5: break
    for s, first in (('L', 0), ('R', N // 2)):
        d = [WAY[s][k + 1] - WAY[s][k] + 0.8 * (PACE - (slip[s][(first + k) % N] or PACE)) / FPS for k in range(STAND)]
        WAY[s] = [sum(d[:k]) - sum(d) / 2 for k in range(STAND + 1)]
    bpy.data.actions.remove(act)
print('a standing root slides along itself by at most %.1f cm; the body raised by at most %.1f cm' % (stretch * 100, up * 100))
print('what stands on the ground goes back at', {s: [round(v, 2) if v is not None else '-' for v in slip[s]] for s in slip}, 'm/s')
print('lowest point of the mesh, cm:', [round(z * 100, 1) for z in low])
if os.environ.get('BLEND'): bpy.ops.wm.save_as_mainfile(filepath=os.environ['BLEND'], compress=True)
dst = f'{A}/Ember_Sapling_anim.glb'
glb_clip.add(rig, [tree], act, CLIP, dst, os.environ.get('OUT', dst))
print(CLIP, 'pace %.2f' % PACE)
