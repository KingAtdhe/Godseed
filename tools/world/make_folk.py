"""The people and beasts of the city and the map, modelled by hand in code: peasant, trader, guard, woman with a basket, child,
priest; horse, cow, sheep, chicken, dog, and the ox before its cart. No pictures: paint is in the vertices, clothes and hair take
their colour from palettes in the shader (folk.gdshader), so a few meshes make a crowd nobody can tell apart.
  vertex colour a = code: 1 own colour, .85 first cloth, .70 second cloth, .55 hair, .40 skin, .25 the player's colour, .10 glow
  UV2.x = bone (see BONES), UV2.y = how much of it follows the limb (skirts).
Everything faces +z, one unit is a metre.   python3 make_folk.py <project> [preview.jpg]"""
import sys, os
import numpy as np
from meshkit import Mesh, write_glb, rot

V = lambda *a: np.array(a, float)
OWN, CA, CB, HAIR, SKIN, HOUSE, GLOW = 1., .85, .70, .55, .40, .25, .10
# 0 body, 1 head, 2/3 left arm upper / fore, 4/5 right arm, 6/7 left leg thigh / shin, 8/9 right leg, 10 tail or skirt hem
BODY, HEAD, LA, LF, RA, RF, LT, LS, RT, RS, TAIL = range(11)


Q = .78      # sides of every limb: 1 for a close look


class F(Mesh):
    def add_grid(s, P, C, codes, bones, w=None, cap0=True, cap1=True, flip=False):
        """P: rings x n x 3 (closed round); C: rings x n x 3 colours; smooth normals from the grid."""
        P = np.asarray(P, float); r, n = P.shape[:2]
        du = np.roll(P, -1, 1) - np.roll(P, 1, 1); dv = np.empty_like(P)
        dv[1:-1] = P[2:] - P[:-2]; dv[0] = P[1] - P[0]; dv[-1] = P[-1] - P[-2]
        for k in range(1, r):   # doubled rings (a sharp change of colour) take their neighbours' slope
            if np.abs(P[k] - P[k - 1]).max() < 1e-6:
                a = P[max(k - 2, 0)]; b = P[min(k + 1, r - 1)]; dv[k] = dv[k - 1] = b - a
        N = np.cross(dv, du); N /= np.linalg.norm(N, axis=2, keepdims=True) + 1e-9
        cen = P.mean(1, keepdims=True); bad = np.linalg.norm(N, axis=2) < .5; o = P - P.reshape(-1, 3).mean(0); N[bad] = (o / (np.linalg.norm(o, axis=2, keepdims=True) + 1e-9))[bad]
        if ((P - cen) * N).sum() < 0: N = -N
        I = []
        for k in range(r - 1):
            for j in range(n):
                a, b, c, d = k * n + j, k * n + (j + 1) % n, (k + 1) * n + j, (k + 1) * n + (j + 1) % n
                I += [a, b, d, a, d, c]
        Q = P.reshape(-1, 3); I = np.array(I).reshape(-1, 3)
        fn = np.cross(Q[I[:, 1]] - Q[I[:, 0]], Q[I[:, 2]] - Q[I[:, 0]]); ok = np.linalg.norm(fn, axis=1) > 1e-10; I = I[ok]; fn = fn[ok]
        if (fn * N.reshape(-1, 3)[I[:, 0]]).sum() < 0: I = I[:, ::-1]
        col = np.concatenate([np.asarray(C, float).reshape(-1, 3), np.repeat(np.asarray(codes, float), n)[:, None]], 1)
        u2 = np.stack([np.repeat(np.asarray(bones, float), n), np.repeat(np.ones(r) if w is None else np.asarray(w, float), n)], 1)
        s.verts(Q, N.reshape(-1, 3), np.zeros((r * n, 2)), u2, col, I.ravel())
        for on, k in ((cap0, 0), (cap1, r - 1)):
            if not on: continue
            q = P[k]; c = q.mean(0); ax = c - P[1 if k == 0 else r - 2].mean(0); ax /= np.linalg.norm(ax) + 1e-9
            pts = np.concatenate([q, [c]]); t = []
            for j in range(n): t += [j, (j + 1) % n, n]
            t = np.array(t).reshape(-1, 3); f = np.cross(pts[t[:, 1]] - pts[t[:, 0]], pts[t[:, 2]] - pts[t[:, 0]]).sum(0)
            if f @ ax < 0: t = t[:, ::-1]
            cc = np.concatenate([np.asarray(C[k], float), [np.asarray(C[k], float).mean(0)]]); cc = np.concatenate([cc, np.full((n + 1, 1), codes[k])], 1)
            s.verts(pts, np.tile(ax, (n + 1, 1)), np.zeros((n + 1, 2)), np.tile([bones[k], 1 if w is None else w[k]], (n + 1, 1)), cc, t.ravel())

    def loft(s, rings, n=8, bone=BODY, code=OWN, col=(1, 1, 1), sq=2.0, paint=None, cap0=True, cap1=True, a0=0., shade=None):
        """rings: [(centre, (half width x, half depth), {col, code, bone, w, tilt, yaw})]; the ring lies across the way to its neighbours
        (or level when `level`). paint(angle from the front, height 0..1) -> brightness."""
        n = max(4 if n < 7 else 5, int(round(n * Q))); pts = [V(*r[0]) for r in rings]; R = len(rings); P = np.zeros((R, n, 3)); C = np.ones((R, n, 3)); codes, bones, w = [], [], []
        an = np.arange(n) * 2 * np.pi / n + a0
        for k, r in enumerate(rings):
            o = r[2] if len(r) > 2 else {}; d = pts[min(k + 1, R - 1)] - pts[max(k - 1, 0)]
            if "dir" in o: d = V(*o["dir"])
            L = np.linalg.norm(d); d = d / L if L > 1e-6 else V(0, 1, 0)
            f = V(0, 0, 1) if abs(d[2]) < .93 else V(0, 1, 0) * -np.sign(d[2])
            if "front" in o: f = V(*o["front"])
            x = np.cross(d if d[1] >= 0 or abs(d[2]) >= .93 else -d, f); x /= np.linalg.norm(x); z = np.cross(x, d); z /= np.linalg.norm(z)
            if z @ f < 0: z = -z
            rx, rz = r[1] if np.ndim(r[1]) else (r[1], r[1]); e = 2. / o.get("sq", sq)
            ca, sa = np.cos(an), np.sin(an)      # angle 0 = front (+z)
            px = np.sign(sa) * np.abs(sa) ** e * rx; pz = np.sign(ca) * np.abs(ca) ** e * rz
            P[k] = pts[k] + px[:, None] * x + pz[:, None] * z + o.get("off", 0) * z
            c = V(*o.get("col", col)); sh = np.ones(n) * o.get("sh", 1.)
            if paint is not None: sh = sh * np.array([paint(a if a <= np.pi else a - 2 * np.pi, k / max(R - 1, 1)) for a in an])
            C[k] = c * sh[:, None]
            codes.append(o.get("code", code)); bones.append(o.get("bone", bone)); w.append(o.get("w", 1.))
        s.add_grid(P, C, codes, bones, w, cap0, cap1); return s

    def ball(s, at, r, col=(1, 1, 1), code=OWN, bone=BODY, sq=(1, 1, 1), n=8, m=5, M=None, under=.7):
        n = max(4, int(round(n * Q))); m = max(3, int(round(m * Q))); t = np.linspace(0, np.pi, m + 1); an = np.arange(n) * 2 * np.pi / n; P = np.zeros((m + 1, n, 3))
        for k, a in enumerate(t): P[k] = np.stack([np.sin(a) * np.sin(an), np.full(n, -np.cos(a)), np.sin(a) * np.cos(an)], 1) * r * np.array(sq)
        C = np.ones((m + 1, n, 3)) * np.array(col) * np.linspace(under, 1.06, m + 1)[:, None, None]
        if M is not None: P = P @ M.T
        s.add_grid(P + V(*at), C, [code] * (m + 1), [bone] * (m + 1), None, False, False); return s

    def quadp(s, pts, col, code=OWN, bone=BODY, n=None, two=False, w=1.):
        """A flat polygon, seen from the side its normal points to."""
        p = np.array(pts, float); nn = np.zeros(3)
        for k in range(1, len(p) - 1): nn += np.cross(p[k] - p[0], p[k + 1] - p[0])
        nn /= np.linalg.norm(nn) + 1e-12
        idx = [q for k in range(1, len(p) - 1) for q in (0, k, k + 1)]
        for sg in ((1, -1) if two else (1,)):
            q = p if sg > 0 else p[::-1]
            c = np.array(col, float); c = np.tile(c, (len(p), 1)) if c.ndim == 1 else (c if sg > 0 else c[::-1])
            s.verts(q, np.tile(nn * sg if n is None else n, (len(p), 1)), np.zeros((len(p), 2)), np.tile([bone, w], (len(p), 1)), np.concatenate([c, np.full((len(p), 1), code)], 1), idx)
        return s

    def boxy(s, size, at, col, code=OWN, bone=BODY, M=None, foot=.8):
        x, y, z = np.array(size) / 2; M = np.eye(3) if M is None else M; q = lambda a, b, c: M @ V(a * x, b * y, c * z) + V(*at)
        for f in ([(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)], [(1, -1, -1), (-1, -1, -1), (-1, 1, -1), (1, 1, -1)], [(1, -1, 1), (1, -1, -1), (1, 1, -1), (1, 1, 1)],
                  [(-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)], [(-1, 1, 1), (1, 1, 1), (1, 1, -1), (-1, 1, -1)], [(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)]):
            s.quadp([q(*w) for w in f], [np.array(col) * (1 if w[1] > 0 else foot) for w in f], code, bone)
        return s

    def stick(s, a, b, r0, r1=None, col=(.42, .28, .17), code=OWN, bone=BODY, n=5):
        return s.loft([(a, r0), (b, r0 if r1 is None else r1)], n, bone, code, col)


# ------------------------------------------------------------------------------------------------ people
LEATHER = (.23, .135, .075); DARKL = (.12, .075, .05); STRAW = (.80, .60, .27); STEEL = (.52, .56, .62); BRASS = (.80, .56, .20); WOOD = (.40, .25, .14); LINEN = (.86, .79, .64)
FR = lambda k=.12: (lambda a, h: 1 - k + k * np.cos(a))      # the back a little darker than the front


def head(m, hair=None, beard=0, y=0., young=False, brow=(.16, .10, .07), fem=False):
    """A head on its neck: jaw, cheeks, nose, ears, eyes under brows. Chin at 1.485 + y."""
    b = dict(bone=HEAD, code=SKIN); W = .098 if not fem else .092
    m.loft([((0, 1.40 + y, -.015), (.062, .062), {"sh": .72}), ((0, 1.50 + y, -.005), (.055, .06), {"sh": .62})], 7, **b, cap0=False, cap1=False)
    prof = [(1.478, .035, .040, .062, .80), (1.500, .062, .072, .040, .92), (1.545, W * .90, .098, .018, 1.), (1.600, W, .108, .006, 1.05), (1.655, W * 1.02, .110, .0, 1.08), (1.705, W * .96, .104, -.006, 1.08), (1.745, W * .72, .080, -.012, 1.06), (1.768, .030, .034, -.014, 1.05)]
    m.loft([((0, h + y, o), (rx, rz), {"sh": s, "dir": (0, 1, 0)}) for h, rx, rz, o, s in prof], 12, **b, sq=2.25, paint=lambda a, h: (1.03 if abs(a) < 1.2 else .90) * (1. if not .30 < h < .52 or abs(abs(a) - .42) > .2 else .80))
    m.loft([((0, 1.645 + y, .108), (.010, .006)), ((0, 1.600 + y, .128), (.019, .016), {"sh": 1.12}), ((0, 1.583 + y, .116), (.021, .012), {"sh": .74})], 5, **b, cap1=False)   # nose
    for x in (1, -1):
        m.quadp([(x * .036 + d * x * .020, 1.632 + y + e, .1125 - abs(d) * .012 - .004 * (d > 0)) for d, e in ([(-1, -.002), (0, -.011), (1, -.002), (0, .010)] if x > 0 else [(1, -.002), (0, -.011), (-1, -.002), (0, .010)])], (.93, .90, .84), OWN, HEAD, n=(0, 0, 1))
        m.quadp([(x * .036 + d, 1.632 + y + e, .1145) for d, e in ((-.0085, -.010), (.0085, -.010), (.0085, .009), (-.0085, .009))], (.045, .03, .025), OWN, HEAD, n=(0, 0, 1))
        m.quadp([(x * .036 + d, 1.632 + y + e, .1175 - .008 * abs(d) / .025) for d, e in ((-.024, .013), (.024, .013), (.022, .024), (-.020, .025))], np.array(brow), OWN, HEAD, n=(0, 0, 1))   # brow
        m.loft([((x * (W + .002), 1.655 + y, -.005), (.010, .020)), ((x * (W + .016), 1.640 + y, -.012), (.007, .024)), ((x * (W + .010), 1.605 + y, -.004), (.006, .012))], 5, **b)
    m.quadp([(-.022, 1.549 + y, .1125), (.022, 1.549 + y, .1125), (.018, 1.560 + y, .1145), (-.018, 1.560 + y, .1145)], (.52, .22, .19), OWN, HEAD, n=(0, 0, 1))
    h = dict(bone=HEAD, code=HAIR)
    if beard:
        m.loft([((0, 1.585 + y, .035), (W * 1.04, .088), {"dir": (0, 1, 0)}), ((0, 1.545 + y, .040), (W * 1.03, .092), {"dir": (0, 1, 0)}), ((0, 1.50 + y, .050), (.074, .078), {"sh": .9, "dir": (0, 1, 0)}), ((0, 1.47 + y - .05 * beard, .062), (.026, .030), {"sh": .8, "dir": (0, 1, 0)})], 10, **h, cap0=False)
        m.loft([((-.045, 1.560 + y, .100), (.012, .010)), ((0, 1.572 + y, .122), (.015, .013)), ((.045, 1.560 + y, .100), (.012, .010))], 5, **h)
    if hair == "short":
        m.loft([((0, 1.60 + y, -.045), (W * .99, .080), {"sh": .8, "dir": (0, 1, 0)}), ((0, 1.68 + y, -.022), (W * 1.10, .112), {"dir": (0, 1, 0)}), ((0, 1.735 + y, -.010), (W * 1.02, .112), {"sh": 1.1, "dir": (0, 1, 0)}), ((0, 1.785 + y, -.014), (W * .60, .070), {"sh": 1.2, "dir": (0, 1, 0)}), ((0, 1.796 + y, -.014), (.012, .014), {"sh": 1.2, "dir": (0, 1, 0)})], 10, **h, cap0=False)
    if hair == "long":
        m.loft([((0, 1.42 + y, -.075), (.070, .040), {"sh": .72, "dir": (0, 1, 0)}), ((0, 1.52 + y, -.060), (W * 1.12, .070), {"sh": .85, "dir": (0, 1, 0)}), ((0, 1.64 + y, -.030), (W * 1.16, .108), {"dir": (0, 1, 0)}), ((0, 1.725 + y, -.010), (W * 1.06, .116), {"sh": 1.12, "dir": (0, 1, 0)}), ((0, 1.785 + y, -.014), (W * .62, .072), {"sh": 1.2, "dir": (0, 1, 0)}), ((0, 1.796 + y, -.014), (.012, .014), {"sh": 1.2, "dir": (0, 1, 0)})], 10, **h)


def legs(m, code=CB, boots=LEATHER, y=1., wide=1., high=.30):
    """Trousers and boots; y scales the length (children)."""
    for x, t, sh in ((.098, LT, LS), (-.098, RT, RS)):
        x *= wide; m.loft([((x * .9, .96 * y, 0), (.098, .105), {"bone": t, "sh": .8}), ((x, .75 * y, .004), (.088, .098), {"bone": t, "sh": .95}), ((x * 1.05, .52 * y, .006), (.068, .076), {"bone": t}), ((x * 1.05, .47 * y, .006), (.066, .076), {"bone": sh}), ((x * 1.07, high * y, -.008), (.072, .082), {"bone": sh, "sh": .92})], 7, code=code, cap0=False, cap1=False)
        b = dict(code=OWN, col=boots, bone=sh)
        m.loft([((x * 1.07, high * y + .035, -.008), (.080, .090), {"sh": 1.25}), ((x * 1.07, high * y - .03, -.008), (.074, .084)), ((x * 1.08, .12 * y, -.010), (.052, .062)), ((x * 1.09, .062, -.012), (.056, .068), {"sh": .85}), ((x * 1.09, .0, -.012), (.058, .072), {"sh": .6})], 7, **b, cap1=False)
        m.loft([((x * 1.09, .045, .02), (.055, .045), {"dir": (0, 0, 1)}), ((x * 1.12, .040, .105), (.060, .040), {"dir": (0, 0, 1)}), ((x * 1.13, .028, .165), (.038, .024), {"dir": (0, 0, 1), "sh": .9})], 7, **b)


def arm(m, sg, sleeve=CA, fore=None, hand=True, bend=(.03, .13), out=.0, cuff=None, puff=1., at=None, col=(1, 1, 1), fcol=(1, 1, 1), glove=None):
    """sg 1 left (+x), -1 right. bend = where the hand hangs, forward of the shoulder at the elbow and at the wrist. at = [shoulder, elbow, wrist]
    puts the arm somewhere fixed (it holds something): it then moves with the body."""
    U, L = (LA, LF) if sg > 0 else (RA, RF); fore = sleeve if fore is None else fore
    S, E, W = (V(sg * .195, 1.375, -.005), V(sg * (.245 + out), 1.115, bend[0] - .02), V(sg * (.235 + out), .885, bend[1])) if at is None else [V(*q) for q in at]
    if at is not None: U = L = BODY
    m.loft([(S + V(-sg * .035, .035, 0), (.058, .060), {"bone": U}), (S, (.072 * puff, .076 * puff), {"bone": U, "sh": 1.06}), (S * .45 + E * .55, (.062 * puff, .066 * puff), {"bone": U}), (E, (.052, .056), {"bone": U, "sh": .9})], 7, code=sleeve, col=col, cap1=False)
    m.loft([(E + (S - E) * .06, (.053, .056), {"bone": L, "sh": .9}), (E * .5 + W * .5, (.051 if fore != SKIN else .043, .053 if fore != SKIN else .046), {"bone": L}), (W, (.042 if fore != SKIN else .031, .044 if fore != SKIN else .034), {"bone": L, "sh": 1.05})], 7, code=fore, col=fcol, cap0=False)
    if cuff is not None: d = (W - E) / np.linalg.norm(W - E); m.loft([(W - d * .05, (.050, .053), {"bone": L}), (W + d * .004, (.047, .050), {"bone": L})], 7, code=cuff[1], col=cuff[0])
    if hand:
        d = (W - E) / np.linalg.norm(W - E); h = dict(code=SKIN, bone=L) if glove is None else dict(code=OWN, col=glove, bone=L)
        m.loft([(W, (.026, .030)), (W + d * .045, (.026, .043), {"sh": 1.05}), (W + d * .090, (.022, .038)), (W + d * .115, (.012, .020), {"sh": .85})], 6, **h)
        m.loft([(W + d * .02 + V(-sg * .012, 0, .028), (.012, .012)), (W + d * .068 + V(-sg * .022, 0, .045), (.011, .011))], 5, **h)
    return S, E, W


def torso(m, code=CA, hem=.70, flare=(.185, .150), belly=0., belt=LEATHER, col=(1, 1, 1), chest=(.185, .125), waist=(.150, .118), paint=None, sh0=.80, hw=.35, fem=0.):
    """A tunic from its hem to the collar. The hem follows the legs a little (skirt bone)."""
    P = paint or FR()
    R = [((0, hem, .002), flare, {"bone": TAIL, "w": hw, "sh": sh0}), ((0, (hem + .96) / 2, .002), ((flare[0] + waist[0]) / 2 + .004, (flare[1] + waist[1]) / 2 + .004), {"bone": TAIL, "w": hw * .5, "sh": .92}), ((0, 1.00, .004 + belly * .5), (waist[0] + belly * .4, waist[1] + belly), {}),
         ((0, 1.12, .006 + belly * .3), (waist[0] * .5 + chest[0] * .52, chest[1] + belly * .5), {"sh": 1.03}), ((0, 1.24, .008 + fem * .014), (chest[0], chest[1] + .008 + fem * .024), {"sh": 1.08}), ((0, 1.34, -.002), (chest[0] * .99, chest[1] * .94), {"sh": 1.06}), ((0, 1.405, -.012), (chest[0] * .74, .092), {}), ((0, 1.440, -.014), (.078, .076), {"sh": .92})]
    m.loft(R, 12, code=code, col=col, paint=P, sq=2.3, cap0=True)
    if belt is not None:
        bw, bd = waist[0] + belly * .4 + .010, waist[1] + belly + .010
        m.loft([((0, .965, .004 + belly * .5), (bw + .004, bd + .004), {"sh": .9}), ((0, 1.012, .004 + belly * .5), (bw, bd), {"sh": 1.2})], 12, code=OWN, col=belt, sq=2.3, cap0=False, cap1=False)
        m.boxy((.05, .055, .016), (0, .990, .004 + belly * 1.5 + waist[1] + .014), BRASS)


def straw_hat(m, y=0.):
    b = dict(bone=HEAD, col=STRAW, code=OWN)
    m.loft([((0, 1.712 + y, 0), (.245, .255), {"sh": .72, "dir": (0, 1, 0)}), ((0, 1.722 + y, 0), (.250, .262), {"sh": .95, "dir": (0, 1, 0)}), ((0, 1.735 + y, -.004), (.118, .128), {"sh": 1.02, "dir": (0, 1, 0)}), ((0, 1.735 + y, -.004), (.116, .126), {"col": (.45, .13, .10), "dir": (0, 1, 0)}), ((0, 1.768 + y, -.005), (.110, .120), {"col": (.45, .13, .10), "dir": (0, 1, 0)}),
            ((0, 1.768 + y, -.005), (.110, .120), {"dir": (0, 1, 0)}), ((0, 1.835 + y, -.008), (.085, .098), {"sh": 1.1, "dir": (0, 1, 0)}), ((0, 1.850 + y, -.008), (.030, .034), {"sh": 1.12, "dir": (0, 1, 0)})], 12, **b)


def peasant():
    m = F(); legs(m, CB); torso(m, CA, .72, paint=lambda a, h: (.88 + .12 * np.cos(a)) * (1.0 if abs(a) > .3 or h < .75 else .62))
    # a sleeveless jerkin over the tunic
    m.loft([((0, .90, .002), (.168, .134), {"sh": .8}), ((0, 1.02, .006), (.160, .128)), ((0, 1.24, .008), (.194, .140), {"sh": 1.1}), ((0, 1.36, -.004), (.184, .124), {"sh": 1.15})], 12, code=OWN, col=(.30, .19, .11), sq=2.3, paint=lambda a, h: .9 + .12 * np.cos(a), cap0=False, cap1=False)
    m.quadp([(-.045, .91, .139), (.045, .91, .139), (.075, 1.32, .138), (-.075, 1.32, .138)], [(.9, .9, .9)] * 4, CA, n=(0, 0, 1))
    for y in (1.02, 1.12, 1.22): m.boxy((.09, .012, .008), (0, y, .148 if y < 1.2 else .152), DARKL)
    head(m, "short", 1); straw_hat(m); arm(m, 1, CA, SKIN); arm(m, -1, CA, SKIN, at=[(-.195, 1.375, -.005), (-.270, 1.145, .06), (-.235, 1.215, .245)])
    m.stick((-.235, .62, .52), (-.225, 1.62, -.10), .016, col=WOOD)   # a hayfork on his shoulder
    for dx in (-.05, 0, .05): m.stick((-.225 + dx, 1.70, -.15), (-.225 + dx, 1.95, -.33), .009, .004, STEEL)
    m.stick((-.285, 1.68, -.14), (-.165, 1.68, -.14), .011, col=STEEL)
    m.loft([((.15, .93, -.02), (.035, .03)), ((.165, .86, -.02), (.055, .045)), ((.165, .78, -.02), (.045, .035))], 6, col=(.50, .36, .20))   # a pouch
    return m


def trader():
    m = F(); legs(m, CB, DARKL, wide=1.05)
    P = lambda a, h: (.90 + .10 * np.cos(a)) * (.60 if abs(a) < .16 else 1.)
    torso(m, CA, .50, (.230, .195), .045, LEATHER, chest=(.198, .140), waist=(.168, .130), paint=P, hw=.55)       # a long coat
    m.loft([((0, .505, .002), (.234, .199), {"bone": TAIL, "w": .55}), ((0, .560, .002), (.228, .193), {"bone": TAIL, "w": .52})], 12, code=OWN, col=(.72, .52, .22), sq=2.3, cap0=False, cap1=False)   # its trimmed hem
    m.loft([((0, 1.375, .0), (.160, .125), {"sh": .85, "dir": (0, 1, 0)}), ((0, 1.425, -.006), (.155, .128), {"dir": (0, 1, 0)}), ((0, 1.475, -.020), (.092, .092), {"sh": .9, "dir": (0, 1, 0)})], 10, code=OWN, col=(.58, .42, .30), cap0=False)  # fur collar
    head(m, "short", .6)
    h = dict(bone=HEAD, code=CB); m.loft([((0, 1.70, -.004), (.112, .122), {"dir": (0, 1, 0), "sh": .8}), ((0, 1.735, -.004), (.118, .128), {"dir": (0, 1, 0)}), ((0, 1.755, -.010), (.158, .160), {"dir": (0, 1, 0), "sh": 1.1}), ((.02, 1.800, -.016), (.140, .140), {"dir": (0, 1, 0), "sh": 1.15}), ((.03, 1.825, -.020), (.05, .05), {"dir": (0, 1, 0), "sh": 1.2})], 11, **h)     # a soft cap with a feather
    m.quadp([(-.10, 1.74, -.03), (-.118, 1.75, .02), (-.175, 1.93, -.13), (-.150, 1.90, -.16)], (.85, .80, .70), OWN, HEAD, two=True)
    arm(m, 1, CA, CA, cuff=((.72, .52, .22), OWN)); arm(m, -1, CA, CA, cuff=((.72, .52, .22), OWN))
    m.loft([((-.02, 1.02, -.20), (.150, .090), {"sh": .7}), ((-.02, 1.16, -.235), (.185, .125), {}), ((-.02, 1.34, -.225), (.165, .115), {"sh": 1.08}), ((-.02, 1.44, -.19), (.070, .055), {"sh": 1.1}), ((-.02, 1.50, -.185), (.085, .070), {"sh": 1.15})], 9, col=(.62, .47, .28), sq=2.6)   # his pack, a rolled blanket on top
    m.loft([((-.23, 1.52, -.21), (.062, .062)), ((.19, 1.52, -.21), (.062, .062))], 7, code=CB)
    for x in (.115, -.115): m.loft([((x, 1.02, -.13), (.016, .010)), ((x * 1.05, 1.42, -.05), (.016, .010)), ((x * 1.05, 1.36, .118), (.016, .010)), ((x, 1.05, .162), (.016, .010))], 4, col=LEATHER)
    return m


def guard():
    m = F(); legs(m, OWN, DARKL, high=.40)
    for x, s_ in ((.105, LS), (-.105, RS)): m.loft([((x, .42, .012), (.076, .086), {"sh": 1.1}), ((x, .16, .0), (.056, .068), {"sh": .9})], 7, bone=s_, col=STEEL, cap0=False, cap1=False)      # greaves
    torso(m, OWN, .60, (.205, .172), 0., LEATHER, (.42, .44, .48), chest=(.200, .142), waist=(.168, .132), hw=.45, paint=lambda a, h: (.9 + .1 * np.cos(a)) * (1. if int(h * 40) % 2 else .86))       # mail
    P = lambda s: [(-s[0], s[1], s[2]), (s[0], s[1], s[2]), (s[3], s[4], s[5]), (-s[3], s[4], s[5])]                     # the tabard, front and back, in the player's colour
    for z, sg in ((1, 1), (-1, -1)):
        q = [((.120, .66, .178), .82), ((.108, .96, .150), .95), ((.128, 1.24, .160), 1.08), ((.115, 1.38, .118), 1.0)]
        for (a, sa), (b, sb) in zip(q, q[1:]):
            p = [(-a[0], a[1], a[2] * sg), (a[0], a[1], a[2] * sg), (b[0], b[1], b[2] * sg), (-b[0], b[1], b[2] * sg)]; c = [V(1, 1, 1) * sa] * 2 + [V(1, 1, 1) * sb] * 2
            if sg < 0: p = p[::-1]; c = c[::-1]
            m.quadp(p, c, HOUSE, BODY)
    m.quadp([(0, 1.10, .1655), (.045, 1.17, .1655), (0, 1.25, .1665), (-.045, 1.17, .1655)], BRASS, n=(0, 0, 1))
    m.loft([((0, .965, .004), (.180, .160), {"sh": .9}), ((0, 1.01, .004), (.176, .156), {"sh": 1.3})], 12, col=LEATHER, sq=2.3, cap0=False, cap1=False)
    for x in (1, -1): m.ball((x * .200, 1.40, -.005), .098, STEEL, sq=(1., .82, 1.05), n=9, m=5, bone=BODY)
    head(m, None, .5 * 0, y=0)
    b = dict(bone=HEAD, col=STEEL); m.loft([((0, 1.560, -.030), (.120, .105), {"dir": (0, 1, 0), "sh": .7}), ((0, 1.665, -.006), (.118, .126), {"dir": (0, 1, 0), "sh": .95}), ((0, 1.672, -.004), (.138, .150), {"dir": (0, 1, 0), "sh": 1.2}), ((0, 1.690, -.006), (.120, .130), {"dir": (0, 1, 0), "sh": .9}), ((0, 1.765, -.010), (.096, .106), {"dir": (0, 1, 0), "sh": 1.15}), ((0, 1.835, -.014), (.030, .034), {"dir": (0, 1, 0), "sh": 1.35}), ((0, 1.880, -.014), (.008, .008), {"dir": (0, 1, 0), "sh": 1.5})], 12, **b, cap0=False)
    m.boxy((.022, .085, .012), (0, 1.625, .132), STEEL, bone=HEAD)          # the nose guard
    m.loft([((0, 1.47, -.01), (.105, .112), {"dir": (0, 1, 0), "sh": .9}), ((0, 1.56, -.03), (.110, .100), {"dir": (0, 1, 0), "sh": .75})], 10, col=(.36, .38, .42), cap0=False, cap1=False)
    arm(m, 1, OWN, OWN, col=(.42, .44, .48), fcol=STEEL, glove=LEATHER, at=[(.205, 1.375, -.005), (.275, 1.13, .03), (.215, 1.00, .22)]); arm(m, -1, OWN, OWN, col=(.42, .44, .48), fcol=STEEL, glove=LEATHER, at=[(-.205, 1.375, -.005), (-.300, 1.14, .05), (-.300, 1.18, .27)])
    m.stick((-.300, .03, .315), (-.300, 2.30, .315), .016, col=WOOD); m.loft([((-.300, 2.24, .315), (.022, .022), {"sh": .8}), ((-.300, 2.33, .315), (.048, .012), {"sh": 1.2}), ((-.300, 2.56, .315), (.004, .004), {"sh": 1.5})], 6, col=STEEL)
    m.quadp([(-.298, 2.22, .315), (-.298, 1.98, .315), (-.295, 2.02, .10), (-.295, 2.20, .06)], (1, 1, 1), HOUSE, two=True)
    # the round shield on his left arm
    n = 14; c = V(.255, 1.08, .285); d = V(.30, 0, .95) / np.linalg.norm(V(.30, 0, .95)); x = np.cross(V(0, 1, 0), d); x /= np.linalg.norm(x); y = V(0, 1, 0); ring = lambda r, z: np.array([c + x * np.cos(t) * r + y * np.sin(t) * r + d * z for t in np.arange(n) * 2 * np.pi / n])
    W = np.ones((n, 3)); half = np.array([1. if (int(k / (n / 4.))) % 2 else .0 for k in range(n)])
    m.add_grid([ring(.285, -.02), ring(.290, .012), ring(.262, .022)], [W * STEEL * .7, W * STEEL * 1.2, W * STEEL], [OWN] * 3, [BODY] * 3, None, True, False)
    m.add_grid([ring(.262, .020), ring(.16, .045), ring(.085, .055)], [W * .85, W * 1.05, W], [HOUSE] * 3, [BODY] * 3, None, False, False)
    m.add_grid([ring(.088, .050), ring(.070, .085), ring(.004, .110)], [np.array(BRASS) * W * .8, np.array(BRASS) * W * 1.1, np.array(BRASS) * W * 1.4], [OWN] * 3, [BODY] * 3, None, False, False)
    return m


def skirt(m, code=CB, hem=.05, col=(1, 1, 1), fold=.035, w0=.175, w1=.270, trim=None):
    n = 16; ys = [hem, hem + .05, .35, .62, .86, 1.0]; P, C, W = [], [], []
    for y in ys:
        t = (y - hem) / (1.0 - hem); r = w1 + (w0 * .86 - w1) * t ** .75; a = np.arange(n) * 2 * np.pi / n; f = 1 + fold * (1 - t) * 4 * np.where(np.arange(n) % 2, .5, -.5); P.append(np.stack([np.sin(a) * r * f, np.full(n, y), np.cos(a) * r * f * .92], 1))
        C.append(np.outer((np.where(np.arange(n) % 2, 1.12, .72) if t < .8 else np.ones(n)) * (.78 + .3 * t) * (.92 + .08 * np.cos(a)), V(*col))); W.append((1 - t) * .75)
    m.add_grid(P, C, [code] * 6, [TAIL] * 6, W, True, False)
    if trim: q = np.array(P[:2]) * [1.012, 1, 1.012]; m.add_grid(q, np.array(C[:2]) / np.array(col) * trim * 1.1, [OWN] * 2, [TAIL] * 2, W[:2], False, False)


def feet(m, col=DARKL, y=0.):
    for x, s in ((.07, LS), (-.07, RS)): m.loft([((x, .04, -.03), (.045, .038), {"dir": (0, 0, 1)}), ((x * 1.1, .040, .09), (.050, .036), {"dir": (0, 0, 1)}), ((x * 1.1, .03, .150), (.030, .020), {"dir": (0, 0, 1)})], 6, col=col, bone=s)


def woman():
    m = F(); feet(m); skirt(m, CB, .06, trim=(.86, .79, .64)); torso(m, CA, .90, (.165, .132), 0., None, chest=(.158, .112), waist=(.122, .100), hw=.1, fem=1.)
    m.loft([((0, .93, .004), (.142, .114), {"sh": .8}), ((0, 1.08, .006), (.128, .108)), ((0, 1.20, .010), (.150, .128), {"sh": 1.1})], 12, col=(.20, .12, .08), sq=2.2, cap0=False, cap1=False, paint=lambda a, h: 1.5 if abs(a) < .28 else 1.)       # bodice
    # apron
    q = [((.135, .18, .262), .84), ((.120, .55, .218), .95), ((.090, .92, .148), 1.05), ((.080, .98, .126), 1.)]
    for (a, sa), (b, sb) in zip(q, q[1:]): m.quadp([(-a[0], a[1], a[2]), (a[0], a[1], a[2]), (b[0], b[1], b[2]), (-b[0], b[1], b[2])], [V(*LINEN) * sa] * 2 + [V(*LINEN) * sb] * 2, bone=TAIL, w=.45)
    m.loft([((0, 1.36, -.002), (.150, .112), {"sh": .8, "dir": (0, 1, 0)}), ((0, 1.40, -.006), (.158, .118), {"dir": (0, 1, 0)}), ((0, 1.455, -.012), (.085, .080), {"sh": 1.05, "dir": (0, 1, 0)})], 10, col=LINEN, cap0=False)        # a kerchief on her shoulders
    head(m, "long", fem=True)
    h = dict(bone=HEAD, code=CA); m.loft([((0, 1.50, -.105), (.060, .025), {"dir": (0, 1, 0), "sh": .7}), ((0, 1.60, -.062), (.112, .084), {"dir": (0, 1, 0), "sh": .85}), ((0, 1.70, -.030), (.116, .110), {"dir": (0, 1, 0)}), ((0, 1.760, -.016), (.100, .104), {"dir": (0, 1, 0), "sh": 1.1}), ((0, 1.806, -.014), (.050, .055), {"dir": (0, 1, 0), "sh": 1.18}), ((0, 1.812, -.014), (.010, .010), {"dir": (0, 1, 0), "sh": 1.2})], 10, **h, cap0=False)
    arm(m, 1, CA, SKIN, at=[(.165, 1.365, -.005), (.260, 1.130, -.02), (.265, 1.02, .16)]); arm(m, -1, CA, SKIN, puff=.92)
    m.loft([((.285, .965, .05), (.105, .120), {"dir": (0, 1, 0), "sh": .6}), ((.290, 1.03, .05), (.138, .155), {"dir": (0, 1, 0), "sh": .9}), ((.290, 1.085, .05), (.150, .168), {"dir": (0, 1, 0), "sh": 1.1}), ((.290, 1.085, .05), (.128, .146), {"dir": (0, 1, 0), "sh": .4})], 12, col=(.62, .42, .20))        # basket on her hip, full of apples, bread and greens
    for x, z, c in ((.24, .00, (.72, .13, .08)), (.33, .02, (.80, .55, .15)), (.25, .11, (.76, .50, .24)), (.34, .12, (.70, .12, .08)), (.29, .06, (.28, .45, .12))): m.ball((x, 1.095, z), .052, c, n=6, m=4)
    return m


def scaled(m, k, headk, neck=1.47):
    """A child: the body by k, the head by headk round the neck."""
    for l, u in zip(m.p, m.u2):
        hd = u[:, 0] == HEAD; l[hd] = (l[hd] - V(0, neck, 0)) * headk + V(0, neck * k, 0); l[~hd] *= V(k * 1.04, k, k * 1.04) if k < 1 else 1.
    return m


def child():
    m = F(); legs(m, CB, LEATHER, high=.16); torso(m, CA, .66, (.205, .172), belt=(.42, .28, .14)); arm(m, 1, CA, SKIN, bend=(.05, .18)); arm(m, -1, CA, SKIN, bend=(.05, .18)); head(m, "short", 0, fem=True)
    m.loft([((0, 1.39, -.004), (.115, .108), {"dir": (0, 1, 0), "sh": .9}), ((0, 1.455, -.010), (.088, .088), {"dir": (0, 1, 0), "sh": 1.1})], 9, code=CB, cap0=False)      # a scarf
    m.quadp([(.03, 1.41, .108), (.085, 1.40, .098), (.075, 1.18, .150), (.035, 1.19, .155)], (.95, .95, .95), CB, two=True)
    return scaled(m, .60, .93)


def priest():
    m = F(); feet(m, LEATHER); WHITE = (.90, .86, .77)
    P = lambda a, h: (.90 + .10 * np.cos(a))
    n = 14; ys = [.04, .09, .40, .75, 1.02, 1.24, 1.36, 1.44]; rs = [(.255, .235), (.253, .233), (.215, .195), (.185, .158), (.165, .135), (.180, .135), (.165, .112), (.080, .078)]
    m.loft([((0, y, 0), r, {"bone": TAIL, "w": max(0, 1 - y / .95) * .7, "sh": .74 + .3 * min(y / 1.1, 1), "dir": (0, 1, 0)}) for y, r in zip(ys, rs)], n, col=WHITE, sq=2.2, paint=lambda a, h: P(a, h) * (1.06 if int((a + 3.2) * 7) % 2 or h > .6 else .84))
    for z0 in (1, -1):       # a long stole in the god's colour, gold ends
        for x in (.062, -.062):
            q = [((.036, .30, .225), .8), ((.034, .75, .172), .92), ((.034, 1.06, .150), 1.), ((.036, 1.26, .152), 1.06), ((.040, 1.40, .094), 1.)]
            for i, ((a, sa), (b, sb)) in enumerate(zip(q, q[1:])):
                p = [(x - a[0], a[1], a[2] * z0), (x + a[0], a[1], a[2] * z0), (x + b[0], b[1], b[2] * z0), (x - b[0], b[1], b[2] * z0)]; c = [V(1, 1, 1) * sa] * 2 + [V(1, 1, 1) * sb] * 2
                m.quadp(p if z0 > 0 else p[::-1], c if z0 > 0 else c[::-1], HOUSE, TAIL if i < 2 else BODY, w=.3 if i == 0 else (.12 if i == 1 else 1.))
            p = [(x - .040, .28, .232 * z0), (x + .040, .28, .232 * z0), (x + .040, .36, .222 * z0), (x - .040, .36, .222 * z0)]; m.quadp(p if z0 > 0 else p[::-1], BRASS, OWN, TAIL, w=.3)
    m.loft([((0, .97, .002), (.176, .150), {"sh": .9}), ((0, 1.01, .002), (.172, .146), {"sh": 1.2})], 12, col=BRASS, cap0=False, cap1=False)
    head(m, "long", 1.6)
    m.loft([((0, 1.735, -.012), (.100, .108), {"dir": (0, 1, 0), "sh": .9}), ((0, 1.752, -.014), (.092, .098), {"dir": (0, 1, 0)}), ((0, 1.795, -.016), (.055, .060), {"dir": (0, 1, 0), "sh": 1.1}), ((0, 1.804, -.016), (.010, .010), {"dir": (0, 1, 0), "sh": 1.1})], 10, bone=HEAD, code=HOUSE)
    # hood lying on his back, wide sleeves, a staff with a sun of brass
    m.loft([((0, 1.36, -.105), (.120, .040), {"dir": (0, 1, 0), "sh": .8}), ((0, 1.43, -.085), (.128, .070), {"dir": (0, 1, 0)}), ((0, 1.49, -.070), (.095, .055), {"dir": (0, 1, 0), "sh": .85})], 9, col=WHITE)
    for sg, at in ((1, [(.185, 1.37, -.005), (.245, 1.12, .05), (.105, 1.06, .235)]), (-1, [(-.185, 1.37, -.005), (-.275, 1.13, .06), (-.285, 1.20, .27)])):
        S, E, W = [V(*q) for q in at]; m.loft([(S + V(-sg * .03, .03, 0), .062), (S, .076, {"sh": 1.05}), (E, .070), (E * .35 + W * .65, (.085, .100), {"sh": 1.05}), (E * .1 + W * .9, (.088, .115), {"sh": .9})], 8, col=WHITE, cap1=False)
        m.loft([(E * .12 + W * .88, (.090, .117)), (E * .06 + W * .94, (.091, .119))], 8, col=BRASS, cap0=False, cap1=False); d = (W - E) / np.linalg.norm(W - E); m.loft([(W - d * .06, (.030, .034)), (W + d * .03, (.028, .040)), (W + d * .10, (.014, .022))], 6, code=SKIN)
    m.stick((-.285, .02, .315), (-.285, 2.02, .315), .015, col=(.62, .46, .26)); c = V(-.285, 2.10, .315); n = 10
    ring = lambda r, z: np.array([c + V(np.cos(t) * r, np.sin(t) * r, z) for t in np.arange(n) * 2 * np.pi / n]); O = np.ones((n, 3)) * BRASS
    m.add_grid([ring(.05, -.012), ring(.082, -.014), ring(.082, .014), ring(.05, .012), ring(.05, -.012)], [O, O * 1.2, O * 1.3, O, O], [OWN] * 5, [BODY] * 5, None, False, False); m.ball(c, .034, (1.0, .82, .45), GLOW, n=6, m=4)
    for k in range(6): a = k * np.pi / 3 + .52; m.stick(c + V(np.cos(a), np.sin(a), 0) * .08, c + V(np.cos(a), np.sin(a), 0) * .135, .010, .002, BRASS)
    return m


# ------------------------------------------------------------------------------------------------ beasts
def quad_leg(m, x, z, up, lo, prof, code=CA, hoof=(.10, .08, .07), sock=None, hind=False, n=7, points=False):
    """prof = [(height, z offset, half width, half depth)] from the shoulder down; `lo` starts at the knee."""
    k = len(prof) // 2; R = [((x * (1 - .10 * (i == 0)), y, z + dz), (w, d), {"bone": up if i < k else lo, "sh": (1.05 - .28 * i / len(prof)) * (1 if not points or i < k else (.62, .34, .26, .24, .24)[min(i - k, 4)])}) for i, (y, dz, w, d) in enumerate(prof)]
    R.insert(k, (R[k][0], R[k][1], {**R[k][2], "bone": up})); m.loft(R, n, code=code, cap0=False, cap1=False)
    y, dz, w, d = prof[-1]
    if sock is not None: y2, dz2, w2, d2 = prof[-2]; m.loft([((x, y2, z + dz2), (w2 * 1.05, d2 * 1.05), {"bone": lo}), ((x, y, z + dz), (w * 1.05, d * 1.05), {"bone": lo, "sh": .92})], n, col=sock, cap0=False, cap1=False)
    m.loft([((x, y + .01, z + dz + .005), (w * 1.0, d * 1.0)), ((x, .0, z + dz + .022), (w * 1.35, d * 1.38), {"sh": .7})], n, col=hoof, bone=lo, cap0=False)


def horse(saddle=False):
    """1.62 m at the withers. Coat = first cloth palette (coats), mane and tail = hair palette."""
    m = F(); T = lambda R, **k: m.loft(R, k.pop("n", 12), code=CA, **k)
    belly = lambda a, h: 1.06 - .34 * (1 - np.cos(a)) * .5 if False else 1.
    # barrel, along z: ring = (width, height), painted from above
    B = [(-.92, 1.33, .04, .05), (-.90, 1.32, .16, .19), (-.76, 1.30, .245, .275), (-.55, 1.28, .272, .315), (-.28, 1.235, .268, .310), (.02, 1.205, .275, .318), (.28, 1.215, .272, .330), (.48, 1.245, .245, .335), (.64, 1.27, .200, .285), (.74, 1.28, .12, .19)]
    n = 14; an = np.arange(n) * 2 * np.pi / n; P, C = [], []
    for z, y, w, h in B:
        up = np.cos(an); P.append(np.stack([np.sin(an) * w * (1 + .06 * (up < 0)), y + up * h, np.full(n, z)], 1)); C.append(np.outer(.80 + .26 * (up * .5 + .5), V(1, 1, 1)))
    m.add_grid(P, C, [CA] * len(B), [BODY] * len(B), None, False, False)
    # neck and head follow bone 1
    q = lambda *a: V(*a)
    T([(q(0, 1.20, .36), (.205, .330), {"bone": BODY, "sh": .98}), (q(0, 1.30, .56), (.170, .285), {"bone": BODY, "sh": 1.0}), (q(0, 1.49, .76), (.118, .215), {"bone": HEAD}), (q(0, 1.68, .93), (.088, .160), {"bone": HEAD, "sh": 1.05}), (q(0, 1.86, 1.05), (.078, .125), {"bone": HEAD, "sh": 1.08}), (q(0, 1.93, 1.10), (.055, .08), {"bone": HEAD, "sh": 1.08})], cap0=False, sq=2.0)
    H = [((0, 1.900, 1.055), (.060, .070)), ((0, 1.872, 1.130), (.090, .118)), ((0, 1.805, 1.215), (.092, .118)), ((0, 1.715, 1.320), (.070, .088)), ((0, 1.630, 1.415), (.056, .068)), ((0, 1.575, 1.475), (.060, .066)), ((0, 1.545, 1.505), (.040, .044))]
    m.loft([(a, r, {"sh": s, "dir": (0, -.66, .75), "front": (0, .75, .66)}) for (a, r), s in zip(H, (1.05, 1.08, 1.06, 1.0, .9, .62, .5))], 10, code=CA, bone=HEAD, sq=2.3)
    m.quadp([(-.022, 1.865, 1.245), (.022, 1.865, 1.245), (.016, 1.660, 1.452), (-.016, 1.660, 1.452)][::-1], (.93, .90, .84), OWN, HEAD, two=True)                # the blaze
    for x in (1, -1):
        m.ball((x * .080, 1.838, 1.215), .020, (.03, .02, .02), bone=HEAD, n=6, m=4); m.ball((x * .038, 1.572, 1.520), .013, (.05, .03, .03), bone=HEAD, n=5, m=3)
        m.loft([((x * .048, 1.955, 1.075), (.030, .022)), ((x * .062, 2.020, 1.085), (.028, .016), {"sh": 1.1}), ((x * .066, 2.095, 1.095), (.004, .004), {"sh": 1.1})], 5, code=CA, bone=HEAD)
    # mane: locks along the crest, a forelock; tail
    crest = [(1.955, 1.010), (1.900, .915), (1.800, .815), (1.690, .715), (1.580, .600), (1.490, .480)]
    for i, (y, z) in enumerate(crest):
        s = 1 if i % 2 else -1; m.loft([((0, y + .030, z + .02), (.030, .060)), ((s * .055, y - .020, z), (.040, .085), {"sh": 1.1}), ((.115, y - .150, z + .015), (.030, .080), {"sh": .9}), ((.125, y - .270, z + .035), (.006, .016), {"sh": .75})], 5, code=HAIR, bone=HEAD if i < 4 else BODY)
    m.loft([((0, 1.985, 1.060), (.034, .030)), ((.012, 1.930, 1.200), (.034, .022), {"sh": 1.15}), ((.016, 1.835, 1.285), (.010, .008))], 5, code=HAIR, bone=HEAD)
    m.loft([((0, 1.50, -.86), (.040, .040)), ((0, 1.47, -1.00), (.055, .055), {"sh": 1.1}), ((0, 1.25, -1.095), (.075, .070)), ((0, .95, -1.10), (.080, .070), {"sh": .92}), ((0, .66, -1.075), (.045, .04), {"sh": .8}), ((0, .52, -1.06), (.006, .006), {"sh": .7})], 7, code=HAIR, bone=TAIL)
    fr = [(1.30, 0, .110, .150), (1.08, .01, .095, .120), (.88, .02, .068, .080), (.74, .025, .056, .060), (.68, .02, .058, .062), (.52, .0, .038, .044), (.26, -.005, .034, .040), (.17, .0, .045, .050), (.09, .018, .040, .044)]
    hr = [(1.34, .02, .130, .200), (1.12, .03, .118, .180), (.92, .03, .080, .110), (.78, -.02, .056, .070), (.68, -.085, .052, .068), (.54, -.095, .040, .050), (.28, -.070, .036, .044), (.18, -.060, .046, .052), (.09, -.040, .041, .045)]
    for x, u, l in ((.150, LA, LF), (-.150, RA, RF)): quad_leg(m, x, .46, u, l, fr, points=True)
    for x, u, l in ((.150, LT, LS), (-.150, RT, RS)): quad_leg(m, x, -.58, u, l, hr, sock=(.88, .84, .78) if x > 0 else None, points=True)
    if saddle:
        m.loft([((0, 1.24, -.30), (.292, .335), {"dir": (0, 0, 1)}), ((0, 1.225, .22), (.292, .345), {"dir": (0, 0, 1)})], 14, code=HOUSE, cap0=False, cap1=False)
        m.loft([((0, 1.555, -.24), (.13, .05), {"dir": (0, 0, 1), "sh": 1.2}), ((0, 1.53, -.05), (.16, .035), {"dir": (0, 0, 1)}), ((0, 1.575, .14), (.09, .055), {"dir": (0, 0, 1), "sh": 1.2})], 9, col=LEATHER)
    return m


def cow(ox=False):
    m = F(); n = 14; an = np.arange(n) * 2 * np.pi / n; up = np.cos(an)
    B = [(-.98, 1.16, .06, .08), (-.96, 1.14, .20, .22), (-.80, 1.10, .285, .315), (-.55, 1.06, .320, .355), (-.20, 1.00, .345, .385), (.15, .995, .340, .385), (.45, 1.05, .300, .375), (.66, 1.09, .235, .315), (.78, 1.10, .13, .20)]
    patch = lambda x, y, z: 1.0 * (np.sin(x * 5.1 + z * 4.3 + 1.0) + np.sin(z * 6.1 - y * 4.7 + 2.) + np.sin(y * 7. + x * 3.) > .55)
    P, C = [], []
    for z, y, w, h in B: P.append(np.stack([np.sin(an) * w, y + up * h * np.where(up > 0, .92, 1), np.full(n, z)], 1)); C.append(np.outer(.78 + .28 * (up * .5 + .5), V(1, 1, 1)))
    P = np.array(P); C = np.array(C); m.add_grid(P, C, [CA] * len(B), [BODY] * len(B), None, False, False)
    if not ox:       # white patches, a hair above the coat
        for z0, x0, y0, rz, ry in ((-.55, 1, 1.18, .24, .17), (.12, -1, 1.12, .30, .20), (.22, 1, 1.02, .20, .20), (-.70, -1, 1.08, .20, .20), (-.1, 1, 1.32, .16, .10)):
            k = 9; ring = []; w = np.interp(z0, [b[0] for b in B], [b[2] for b in B]); yc = np.interp(z0, [b[0] for b in B], [b[1] for b in B]); hh = np.interp(z0, [b[0] for b in B], [b[3] for b in B])
            def on(z, y): ww, yy, h_ = [np.interp(z, [b[0] for b in B], [b[i] for b in B]) for i in (2, 1, 3)]; s = np.clip((y - yy) / h_, -.97, .97); return V(x0 * ww * np.sqrt(1 - s * s) * 1.018 + x0 * .004, y, z)
            pts = [on(z0 + np.cos(t) * rz * (1 + .25 * np.sin(t * 3 + z0 * 9)), y0 + np.sin(t) * ry * (1 + .2 * np.cos(t * 2))) for t in np.arange(k) * 2 * np.pi / k]; pts = pts if x0 < 0 else pts[::-1]; c = on(z0, y0) + V(x0 * .02, 0, 0)
            for i in range(k): a, b = pts[i], pts[(i + 1) % k]; nn = V(x0 * .9, .35, 0); m.quadp([c, a, b], (.92, .88, .80), n=nn / np.linalg.norm(nn), two=False)
    m.loft([((0, 1.08, .58), (.180, .300), {"bone": BODY}), ((0, 1.16, .84), (.140, .215), {"bone": HEAD}), ((0, 1.23, 1.02), (.115, .160), {"bone": HEAD, "sh": 1.05})], 11, code=CA, cap0=False, cap1=False)
    m.loft([((0, .88, .70), (.03, .12), {"dir": (0, 0, 1)}), ((0, .95, .92), (.022, .09), {"dir": (0, 0, 1), "sh": .9}), ((0, 1.08, 1.05), (.015, .03), {"dir": (0, 0, 1)})], 6, code=CA, bone=HEAD)          # dewlap
    H = [((0, 1.335, .985), (.085, .070)), ((0, 1.295, 1.075), (.125, .130)), ((0, 1.215, 1.180), (.110, .125)), ((0, 1.120, 1.300), (.088, .100)), ((0, 1.055, 1.375), (.096, .092)), ((0, 1.020, 1.420), (.070, .060))]
    m.loft([(a, r, {"sh": s, "code": c, "col": k, "dir": (0, -.62, .78), "front": (0, .78, .62)}) for (a, r), s, c, k in zip(H, (1.05, 1.08, 1.04, 1., 1., .9), (CA, CA, CA, CA, OWN, OWN), ((1, 1, 1),) * 4 + ((.72, .52, .45), (.62, .40, .35)))], 10, bone=HEAD, sq=2.4)
    for x in (1, -1):
        m.ball((x * .103, 1.262, 1.165), .020, (.03, .02, .02), bone=HEAD, n=6, m=4); m.ball((x * .045, 1.050, 1.440), .016, (.12, .06, .05), bone=HEAD, n=5, m=3)
        m.loft([((x * .095, 1.375, 1.020), (.032, .032), {"sh": .8}), ((x * .200, 1.410, 1.030), (.026, .026)), ((x * (.265 if not ox else .310), 1.490, 1.060), (.016, .016), {"sh": 1.1}), ((x * (.262 if not ox else .330), 1.585 if not ox else 1.64, 1.080), (.003, .003), {"sh": .4})], 6, col=(.86, .80, .66), bone=HEAD)
        m.loft([((x * .110, 1.330, 1.020), (.022, .030)), ((x * .205, 1.315, 1.005), (.018, .052), {"sh": .95}), ((x * .270, 1.280, 1.000), (.006, .010))], 6, code=CA, bone=HEAD)
    m.ball((0, .70, -.52), .13, (.80, .56, .48), sq=(1, .8, 1.05), n=8, m=5) if not ox else None
    m.loft([((0, 1.36, -.96), (.035, .035)), ((0, 1.24, -1.07), (.026, .026)), ((0, .80, -1.09), (.018, .018)), ((0, .72, -1.09), (.040, .036), {"code": HAIR}), ((0, .56, -1.08), (.006, .006), {"code": HAIR})], 6, code=CA, bone=TAIL)
    fr = [(1.08, 0, .115, .150), (.88, .01, .095, .115), (.68, .02, .070, .078), (.58, .02, .066, .070), (.44, .005, .050, .052), (.22, .0, .046, .050), (.15, .0, .056, .058), (.08, .012, .050, .054)]
    hr = [(1.10, .02, .140, .200), (.90, .03, .120, .165), (.72, .0, .078, .095), (.60, -.060, .058, .072), (.44, -.070, .050, .056), (.22, -.055, .047, .052), (.15, -.045, .057, .060), (.08, -.030, .051, .055)]
    for x, u, l in ((.185, LA, LF), (-.185, RA, RF)): quad_leg(m, x, .46, u, l, fr, sock=(.90, .86, .78) if not ox else None)
    for x, u, l in ((.185, LT, LS), (-.185, RT, RS)): quad_leg(m, x, -.62, u, l, hr, sock=(.90, .86, .78) if not ox else None)
    if ox: m.loft([((-.44, 1.40, .80), .045), ((0, 1.46, .80), .055), ((.44, 1.40, .80), .045)], 6, col=WOOD); m.loft([((0, 1.10, .74), (.255, .300), {"dir": (0, .25, 1)}), ((0, 1.10, .80), (.250, .295), {"dir": (0, .25, 1)})], 12, col=LEATHER, cap0=False, cap1=False)
    return m


def sheep():
    m = F(); g = np.random.default_rng(4); W = (.92, .87, .76)
    n = 12; an = np.arange(n) * 2 * np.pi / n; up = np.cos(an); P, C = [], []
    B = [(-.50, .62, .04, .05), (-.48, .62, .17, .18), (-.36, .62, .235, .240), (-.15, .61, .262, .265), (.08, .615, .262, .265), (.26, .635, .235, .245), (.38, .66, .16, .18), (.42, .67, .04, .05)]
    for i, (z, y, w, h) in enumerate(B): k = 1 + g.normal(size=n) * .055; P.append(np.stack([np.sin(an) * w * k, y + up * h * k, np.full(n, z) + g.normal(size=n) * .015], 1)); C.append(np.outer((.70 + .36 * (up * .5 + .5)) * (1 + g.normal(size=n) * .05), V(*W)))
    m.add_grid(P, C, [CA] * len(B), [BODY] * len(B), None, False, False)
    for i in range(24):      # curls of wool
        a = g.uniform(-2.0, 2.0); z = -.42 + .74 * i / 23; w = np.interp(z, [b[0] for b in B], [b[2] for b in B]); m.ball((np.sin(a) * w * .93, .62 + np.cos(a) * w * .95, z), g.uniform(.07, .10), W, CA, n=6, m=3, under=.82)
    fc = (.17, .13, .11); m.loft([((0, .74, .34), (.085, .095)), ((0, .80, .45), (.075, .085)), ((0, .77, .55), (.062, .070), {"sh": 1.2}), ((0, .71, .635), (.042, .046), {"sh": 1.15}), ((0, .69, .655), (.02, .02))], 8, col=fc, bone=HEAD)
    m.ball((0, .865, .42), .080, W, CA, HEAD, n=7, m=4)
    for x in (1, -1):
        m.loft([((x * .06, .83, .45), (.018, .018)), ((x * .135, .80, .44), (.014, .030), {"sh": 1.2}), ((x * .165, .775, .44), (.004, .006))], 5, col=fc, bone=HEAD); m.ball((x * .058, .805, .535), .012, (.75, .62, .25), bone=HEAD, n=5, m=3)
    L = [(.50, 0, .055, .060), (.36, .005, .045, .048), (.26, .005, .036, .038), (.14, 0, .030, .032), (.06, .0, .032, .034)]
    for x, z, u, l in ((.13, .24, LA, LF), (-.13, .24, RA, RF), (.13, -.30, LT, LS), (-.13, -.30, RT, RS)):
        k = 2; m.loft([((x, y, z + dz), (w, d), {"bone": u if i < k else l, "sh": 1.1 - .1 * i}) for i, (y, dz, w, d) in enumerate(L)], 6, col=fc, cap0=False); m.loft([((x, .05, z), (.034, .036)), ((x, 0, z + .008), (.040, .044))], 6, col=(.07, .05, .05), bone=l, cap0=False)
    m.ball((0, .66, -.52), .07, W, CA, TAIL, n=6, m=4)
    return m


def chicken():
    m = F(); m.loft([((0, .28, -.17), (.020, .020), {"dir": (0, 0, 1)}), ((0, .235, -.10), (.075, .080), {"dir": (0, 0, 1)}), ((0, .205, .0), (.095, .100), {"dir": (0, 0, 1), "sh": 1.05}), ((0, .225, .08), (.075, .085), {"dir": (0, 0, 1), "sh": 1.08}), ((0, .27, .125), (.045, .05), {"dir": (0, .5, .8)})], 9, code=CA)
    m.loft([((0, .25, .09), (.052, .052)), ((0, .32, .125), (.036, .038)), ((0, .375, .135), (.034, .040), {"sh": 1.1}), ((0, .405, .13), (.016, .018))], 7, code=CA, bone=HEAD)
    m.loft([((0, .372, .165), (.014, .014)), ((0, .362, .205), (.002, .002))], 4, col=(.85, .55, .12), bone=HEAD); m.quadp([(0, .395, .175), (0, .440, .165), (0, .432, .135), (0, .455, .120), (0, .432, .100), (0, .395, .100)], (.75, .07, .05), OWN, HEAD, two=True); m.ball((0, .340, .172), .016, (.75, .07, .05), bone=HEAD, n=5, m=3)
    for x in (1, -1):
        m.ball((x * .031, .383, .150), .007, (.02, .02, .02), bone=HEAD, n=5, m=3); m.loft([((x * .078, .255, .06), (.018, .045), {"dir": (0, 0, 1)}), ((x * .098, .225, -.03), (.018, .055), {"dir": (0, 0, 1), "sh": .85}), ((x * .075, .225, -.135), (.006, .012), {"dir": (0, 0, 1), "sh": .7})], 6, code=CA)
        m.stick((x * .038, .13, .01), (x * .042, .015, .012), .009, col=(.82, .55, .14), bone=LT if x > 0 else RT, n=4)
        for d in (-.028, 0, .028): m.stick((x * .042, .012, .010), (x * .042 + d, .004, .062), .007, .003, (.82, .55, .14), bone=LT if x > 0 else RT, n=3)
    for i, (dx, h) in enumerate(((-.03, .40), (0, .435), (.03, .40))): m.loft([((dx * .5, .27, -.14), (.022, .030)), ((dx, .35, -.215), (.018, .034), {"sh": .85}), ((dx * 1.3, h, -.235), (.004, .010), {"sh": .6})], 5, code=CA, bone=TAIL)
    return m


def dog():
    m = F(); m.loft([((0, .50, -.34), (.05, .06), {"dir": (0, 0, 1)}), ((0, .49, -.27), (.098, .115), {"dir": (0, 0, 1)}), ((0, .485, -.05), (.095, .115), {"dir": (0, 0, 1)}), ((0, .465, .14), (.115, .145), {"dir": (0, 0, 1), "sh": 1.04}), ((0, .50, .27), (.080, .105), {"dir": (0, 0, 1), "sh": 1.05})], 10, code=CA, paint=lambda a, h: 1.)
    m.loft([((0, .50, .20), (.085, .11)), ((0, .60, .30), (.065, .080)), ((0, .68, .36), (.055, .065))], 8, code=CA, bone=HEAD, cap0=False); m.loft([((0, .515, .285), (.055, .03), {"dir": (0, 1, .4)}), ((0, .60, .355), (.045, .02), {"dir": (0, 1, .4)})], 6, col=(.90, .86, .78), bone=HEAD)
    H = [((0, .735, .335), (.055, .05)), ((0, .725, .40), (.074, .075)), ((0, .695, .47), (.052, .052)), ((0, .670, .54), (.036, .036)), ((0, .660, .575), (.022, .022))]
    m.loft([(a, r, {"sh": s, "dir": (0, -.35, .94), "front": (0, .94, .35)}) for (a, r), s in zip(H, (1.05, 1.08, 1., .9, .3))], 9, code=CA, bone=HEAD); m.ball((0, .672, .582), .017, (.03, .02, .02), bone=HEAD, n=5, m=3)
    for x in (1, -1):
        m.ball((x * .050, .738, .460), .012, (.03, .02, .01), bone=HEAD, n=5, m=3); m.loft([((x * .045, .785, .375), (.020, .026)), ((x * .080, .775, .385), (.018, .034), {"sh": .8}), ((x * .098, .700, .400), (.006, .010), {"sh": .6})], 5, code=HAIR, bone=HEAD)
    L = [(.50, 0, .050, .070), (.36, .0, .036, .045), (.26, .0, .028, .032), (.12, -.01, .024, .028), (.05, .0, .026, .030)]
    for x, z, u, l, h in ((.075, .16, LA, LF, 0), (-.075, .16, RA, RF, 0), (.075, -.24, LT, LS, 1), (-.075, -.24, RT, RS, 1)):
        m.loft([((x, y, z + dz - h * (.05 if .2 < y < .3 else (.03 if y < .2 else 0))), (w * (1 + .3 * h * (i == 0)), d * (1 + .3 * h * (i == 0))), {"bone": u if i < 2 else l, "sh": 1 - .08 * i}) for i, (y, dz, w, d) in enumerate(L)], 6, code=CA, cap0=False); m.loft([((x, .03, z - h * .03), (.028, .026), {"dir": (0, 0, 1)}), ((x, .02, z + .05 - h * .03), (.024, .020), {"dir": (0, 0, 1)})], 5, col=(.88, .83, .74), bone=l)
    m.loft([((0, .55, -.32), (.026, .026)), ((0, .64, -.43), (.034, .034)), ((0, .74, -.46), (.028, .028)), ((0, .81, -.42), (.004, .004), {"code": OWN, "col": (.9, .86, .78)})], 6, code=CA, bone=TAIL)
    return m


big = lambda f: (lambda: scaled(f(), 1., 1.13))
FOLK = {"peasant": big(peasant), "trader": big(trader), "guard": big(guard), "woman": big(woman), "child": child, "priest": big(priest), "horse": horse, "cow": cow, "ox": lambda: cow(True), "sheep": sheep, "chicken": chicken, "dog": dog}


def shade(m, low=.46, reach=.55):
    from arch import bake
    return bake(m, 48, reach, low)


def main():
    root = sys.argv[1]; out = {}
    for k, f in FOLK.items():
        m = shade(f()); out[k] = m; a = m.arrays(); print(f"{k:9s} {m.tris:5d} tris {len(a['p']):5d} verts  {a['p'].min(0).round(2)} {a['p'].max(0).round(2)}")
    d = root + "/art/world/folk"; os.makedirs(d, exist_ok=True); write_glb(d + "/SM_Folk.glb", out)
    if len(sys.argv) > 2: preview(root, out, sys.argv[2])


def preview(root, out, path):
    import quickview as q; q.load(root); ims = []
    PAL = {.85: (.50, .16, .10), .70: (.22, .26, .36), .55: (.20, .10, .05), .40: (.78, .48, .33), .25: (.55, .05, .03), .10: (1, .9, .6)}
    BE = {"horse": ((.34, .15, .07), (.05, .03, .02)), "cow": ((.36, .17, .08), (.1, .06, .04)), "ox": ((.42, .24, .12), (.1, .06, .04)), "sheep": ((1, 1, 1), (1, 1, 1)), "chicken": ((.75, .60, .42), (.2, .1, .05)), "dog": ((.45, .28, .14), (.14, .08, .05))}
    for k, m in out.items():
        for yaw in (.5, 2.6):
            a = m.arrays(); c = a["c"].copy()
            for code, col in PAL.items():
                s = np.abs(c[:, 3] - code) < .05; cc = col if k not in BE or code not in (.85, .55) else BE[k][0 if code == .85 else 1]; c[s, :3] *= cc
            c[:, 3] = 1; h = a["p"][:, 1].max(); ims.append((k, q.shot({**a, "c": c, "u2": np.zeros_like(a["u2"]) + 6}, 330, 460, yaw, 14, at=(0, h * .5, 0), dist=max(h, np.ptp(a["p"][:, 2]) * .95) * 1.75)))
    q.sheet(ims, 8, path)


if __name__ == "__main__": main()
