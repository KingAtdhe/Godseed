"""The four bosses Tripo never got right, sculpted by hand with sculpt.py (24-25 Dec 2026): the Bone Bell, the Drowned Choir, Rotroot, the
Tidelord. All face +z (the two old beasts faced +x and walked sideways). Same files, clip names and sizes as the models they replace.
  python3 tools/blender/sculpt_bosses.py bell|choir|rotroot|tidelord ... [--view out.jpg] [--draft]"""
import sys, os
import numpy as np
from sculpt import *
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
H = ROOT + "/art/hollow/"


def mats(P):
    m = P.mat
    m("bone", (.86, .79, .63), (.58, .50, .38), 1, .030, .30, .62); m("bone2", (.70, .62, .49), (.44, .37, .29), 1, .030, .26, .7); m("tooth", (.92, .86, .70), (.70, .58, .40), 1, .008, .2, .45)
    m("bronze", (.46, .34, .17), (.13, .30, .27), 3, .022, .32, .45, .75); m("gold", (.62, .44, .16), (.27, .27, .14), 3, .012, .22, .38, .85); m("iron", (.34, .33, .35), (.36, .20, .12), 3, .02, .2, .6, .6)
    m("void", (.035, .045, .06), (.02, .03, .045), 0, 0, 1, .95); m("glow", (.36, .95, 1.0), (.22, .72, .95), 0, 0, 1, .5, 0, 1.); m("ember", (.55, 1.0, .85), (.25, .80, .80), 0, 0, 1, .5, 0, .8)
    m("china", (.82, .80, .72), (.50, .57, .54), 12, .022, .34, .32); m("skin", (.38, .46, .45), (.17, .26, .29), 4, .030, .35, .5); m("scale", (.26, .37, .38), (.10, .17, .22), 5, .085, .52, .45); m("belly", (.52, .54, .48), (.30, .36, .37), 5, .035, .5, .5)
    m("coral", (.74, .34, .28), (.44, .17, .23), 6, .045, .20, .8); m("shell", (.70, .52, .45), (.40, .26, .29), 4, .02, .3, .4); m("fin", (.13, .32, .35), (.05, .15, .20), 9, .02, .3, .5); m("weed", (.20, .25, .10), (.07, .12, .08), 9, .035, .20, .5)
    m("shroud", (.60, .64, .58), (.24, .32, .33), 10, .075, .30, .38); m("flesh", (.55, .61, .58), (.27, .36, .39), 4, .030, .30, .42); m("drowned", (.52, .60, .57), (.24, .36, .38), 4, .020, .30, .40); m("chain", (.30, .24, .20), (.36, .18, .09), 11, .06, .24, .6, .5); m("tear", (.10, .17, .15), (.06, .11, .11))
    m("rag", (.40, .43, .41), (.13, .17, .19), 9, .035, .24, .7)
    m("bark", (.36, .31, .28), (.18, .17, .19), 2, .085, .34, .95); m("bark2", (.50, .42, .34), (.26, .23, .22), 2, .045, .22, .95); m("moss", (.40, .47, .20), (.24, .32, .14), 6, .05, .13, 1.); m("fungus", (.90, .78, .58), (.74, .44, .34), 4, .012, .2, .7)
    m("water", (.07, .27, .33), (.02, .10, .16), 7, .06, .5, .18); m("foam", (.84, .94, .95), (.50, .74, .80), 6, .05, .16, .6); m("barn", (.72, .70, .62), (.46, .46, .42), 6, .06, .11, .9); m("wood", (.40, .30, .21), (.22, .18, .16), 8, .02, .16, .9); m("steel", (.36, .44, .46), (.20, .30, .30), 3, .03, .3, .5, .7)
    return P


def skull(P, o, M, k, bone, mat="bone", jaw=.0, eyes=True, simple=False):
    """A man's skull, one unit high, looking along z."""
    P.at(o, M, k); b = bone
    P.egg((0, .20, -.08), (.35, .34, .42), mat, b, .05); P.egg((0, -.12, .20), (.19, .16, .17), mat, b, .08); P.limb([(-.27, .09, .20), (-.12, .09, .33), (0, .06, .35), (.12, .09, .33), (.27, .09, .20)], [.05, .07, .06, .07, .05], mat, b, .05)
    for s in (1, -1):
        P.limb([(s * .31, -.02, .05), (s * .26, -.09, .24), (s * .12, -.11, .33)], [.045, .055, .05], mat, b, .05); P.egg((s * .145, .005, .345), (.095, .085, .17), "void", b, .03, 1)
        if eyes: P.egg((s * .145, .0, .24), (.055, .05, .05), "glow", b, .01)
    P.egg((0, -.075, .37), (.045, .075, .10), "void", b, .025, 1)
    j = lambda x, y, z: (x, y - jaw * (.35 + z), z)
    P.limb([j(-.24, -.10, .0), j(-.20, -.34, .10), j(0, -.42, .27), j(.20, -.34, .10), j(.24, -.10, .0)], [.045, .055, .075, .055, .045], mat, b, .04)
    if not simple:
        for i in range(7): x = (i - 3) * .048; z = .36 - .9 * x * x; P.limb([(x, -.215, z), (x, -.285, z)], [.024, .019], "tooth", b, .008); P.limb([j(x * .95, -.36, z - .02), j(x * .95, -.295, z - .01)], [.022, .017], "tooth", b, .008)


def mask(P, o, M, k, bone, mat="china", mouth=1., sad=.35, glow="glow", crown=False):
    """A singer's face, one unit high: hollow eyes, a mouth wide open on one note."""
    P.at(o, M, k); b = bone
    P.egg((0, .02, -.02), (.37, .50, .25), mat, b, .04); P.egg((0, .26, .06), (.27, .20, .17), mat, b, .10)
    P.limb([(0, .20, .20), (0, .02, .29), (0, -.055, .315)], [.032, .046, .058], mat, b, .05)                             # nose
    for s in (1, -1):
        P.limb([(s * .06, .165, .225), (s * .17, .185 - .03 * sad, .20), (s * .29, .13 - .14 * sad, .11)], [.032, .036, .02], mat, b, .05); P.egg((s * .195, -.075, .155), (.105, .095, .085), mat, b, .08); P.limb([(s * .085, -.09, .24), (s * .165, -.25, .175), (s * .13, -.40, .13)], [.022, .026, .015], mat, b, .05)
        P.egg((s * .155, .075, .23), (.098, .048, .15), "void", b, .022, 1, rot("z", -s * .38 * sad)); P.egg((s * .155, .070, .125), (.070, .034, .05), glow, b, .01, 0, rot("z", -s * .38 * sad))
    h = .155 * mouth; P.egg((0, -.29, .17), (.155, h + .055, .095), mat, b, .04); P.egg((0, -.285, .24), (.098, h, .22), "void", b, .02, 1); P.egg((0, -.29, .05), (.10, h * .95, .06), glow, b, .01); P.egg((0, -.49, .10), (.105, .07, .085), mat, b, .07)
    for i in range(5): x = (i - 2) * .034; P.limb([(x, -.285 + h * .97 - abs(x) * .35, .205), (x, -.285 + h * .72 - abs(x) * .35, .205)], [.018, .013], "tooth", b, .006)


def femur(P, a, b, r, bone, mat="bone", knob=1.7):
    """A long bone with its two knuckles at each end."""
    a, b = V(*a), V(*b); d = norm(b - a); s = norm(np.cross(d, V(0, 1, .3))); L = np.linalg.norm(b - a); P.limb([a, a + d * L * .22, (a + b) / 2, b - d * L * .22, b], [r * 1.25, r * .95, r * .8, r * .95, r * 1.25], mat, bone, .08)
    for p in (a, b):
        for q in (1, -1): P.egg(p + s * q * r * .75, r * knob * .72, mat, bone, .06)


def ik(h, a, k0, l1, l2):
    """The knee between hip and ankle, bent the way it bends at rest."""
    d = a - h; L = min(np.linalg.norm(d), l1 + l2 - .02); d = norm(d); x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); y = np.sqrt(max(l1 * l1 - x * x, 1e-6)); o = k0 - h; o = norm(o - d * (o @ d)); return h + d * x + o * y


def turn(a, b):
    a, b = norm(a), norm(b); v = np.cross(a, b); c = a @ b; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)


ease = lambda u: u * u * (3 - 2 * u)
HOW = {"in": lambda u: u ** 2.2, "out": lambda u: 1 - (1 - u) ** 2.2}      # into a blow it gathers speed, out of one it spends it


def keys(t, rows):
    """Between rows [time, value, value..., "in" or "out" or nothing: soft both ends]."""
    for a, b in zip(rows, rows[1:]):
        if t <= b[0]: h = b[-1] if isinstance(b[-1], str) else None; u = HOW.get(h, ease)(min(max((t - a[0]) / (b[0] - a[0]), 0.), 1.)); return [x * (1 - u) + y * u for x, y in zip(a[1:], b[1:]) if not isinstance(y, str) and not isinstance(x, str)]
    return [x for x in rows[-1][1:] if not isinstance(x, str)]


Xr, Yr, Zr = (lambda a: rot("x", a)), (lambda a: rot("y", a)), (lambda a: rot("z", a))


# =================================================================================================================== the Bone Bell
def bell():
    P = mats(Parts()); C = V(0, 0, -.35)
    legs = [((1.55, 2.75, .75), (3.35, 5.0, 2.0), (4.35, 2.45, 3.0), (4.65, 0, 3.55)), ((1.95, 2.75, -.55), (4.25, 5.35, -.5), (5.25, 2.5, -.45), (5.70, 0, -.35)), ((1.45, 2.75, -1.75), (3.2, 4.85, -3.0), (4.10, 2.35, -4.2), (4.35, 0, -4.85))]
    B = [("root", -1, (0, 2.75, -.5)), ("bell", 0, (0, 6.75, -.35)), ("tongue", 1, (0, 5.0, -.35))]; L = []
    for i, l in enumerate(legs):
        for s in (1, -1): n = len(B); q = [V(p[0] * s, p[1], p[2]) for p in l]; B += [("hip%d%s" % (i, "LR"[s < 0]), 0, tuple(q[0])), ("knee%d%s" % (i, "LR"[s < 0]), n, tuple(q[1])), ("claw%d%s" % (i, "LR"[s < 0]), n + 1, tuple(q[2]))]; L.append((n, q, i, s))
    LIT = len(B); B.append(("light", 1, (0, 4.6, .3)))
    # ---- the bell is his head: eyes and nose broken through the bronze, the rim his jaw
    P.part("bell", .055, 3600)
    P.at(C); P.limb([(0, 4.9, 0), (0, 5.65, 0)], [1.16, .98], "bronze", 1, .10); P.limb([(0, 4.15, 0), (0, 4.9, 0)], [1.34, 1.16], "bronze", 1, .10); P.limb([(0, 3.45, 0), (0, 4.15, 0)], [1.78, 1.34], "bronze", 1, .12); P.egg((0, 6.05, 0), (.86, .62, .86), "bronze", 1, .12)
    X = rot("x", np.pi / 2)
    for y, R, r in ((3.36, 1.80, .115), (3.72, 1.64, .05), (3.86, 1.56, .04), (5.52, 1.03, .05), (5.66, 1.00, .06)): P.ring((0, y, 0), R, r, "bronze", 1, .03, 0, X)
    for s in (1, -1):    # brow, cheek
        P.limb([(s * .06, 4.74, 1.27), (s * .46, 5.02, 1.16), (s * .95, 5.22, .72)], [.12, .16, .05], "bronze", 1, .08); P.limb([(s * 1.02, 4.45, .82), (s * .66, 4.12, 1.24), (s * .24, 4.02, 1.40)], [.07, .11, .06], "bronze", 1, .10)
    P.slab((0, 2.6, 0), (3, .80, 3), "void", 1, .03, 1); P.limb([(0, 2.4, 0), (0, 3.9, 0)], [1.62, 1.22], "void", 1, .03, 1); P.limb([(0, 3.9, 0), (0, 5.6, 0)], [1.22, .80], "void", 1, .03, 1)
    for s in (1, -1): P.egg((s * .47, 4.66, 1.05), (.36, .235, .62), "void", 1, .05, 1, rot("z", s * .42)); P.egg((s * .12, 4.21, 1.38), (.095, .19, .42), "void", 1, .04, 1, rot("z", s * -.25))
    z = [(.62, 5.35), (.80, 5.02), (.98, 4.93)]
    for (a, b) in (((1.02, 3.45, 1.40), (.86, 3.82, 1.22)), ((.86, 3.82, 1.22), (1.08, 4.08, .98))): P.limb([a, b], [.055, .04], "void", 1, .02, 1)      # the crack
    P.part("light", .07, 420); P.at(C); [P.egg((s * .44, 4.62, .62), (.17, .13, .12), "glow", LIT, .03) for s in (1, -1)]; P.limb([(0, 3.5, 0), (0, 4.1, 0)], [.70, .45], "ember", LIT, .2)
    # teeth on the rim
    P.part("teeth", .035, 1300); P.at(C)
    for i in range(17): a = (i - 8) * .20; h = (.62 if abs(i - 8) in (3, 4) else .40) * (1. if i % 2 else .82); d = V(np.sin(a), 0, np.cos(a)); P.limb([d * 1.76 + V(0, 3.40, 0), d * 1.80 + V(0, 3.40 - h * .6, 0), d * 1.72 + V(0, 3.40 - h, 0)], [.105, .085, .012], "tooth", 1, .015)
    P.part("tongue", .06, 420); P.at(C); P.limb([(0, 5.0, 0), (0, 3.30, 0)], [.10, .13], "iron", 2, .05); P.egg((0, 2.98, 0), (.40, .44, .40), "bronze", 2, .08); P.ring((0, 2.98, 0), .40, .05, "ember", 2, .03, 0, X)
    # crown and horns
    P.part("crown", .05, 1700); P.at(C); P.ring((0, 6.42, 0), .66, .10, "gold", 1, .05, 0, X); P.ring((0, 7.05, 0), .24, .085, "iron", 1, .05)
    for i in range(9): a = i * 2 * np.pi / 9; d = V(np.sin(a), 0, np.cos(a)); P.limb([d * .64 + V(0, 6.45, 0), d * .74 + V(0, 6.85, 0), d * .70 + V(0, 7.25 + .22 * (i % 2 == 0), 0)], [.09, .07, .012], "gold", 1, .03)
    for s in (1, -1): P.limb([(s * .62, 5.95, .0), (s * 1.55, 6.55, -.15), (s * 2.35, 6.45, .25), (s * 2.65, 5.70, .85), (s * 2.35, 5.05, 1.35)], [.40, .36, .28, .17, .02], "bone2", 1, .10, cuts=4); [P.ring((0, 0, 0), .33 - .045 * k, .05, "gold", 1, .03, 0, np.eye(3)) if False else None for k in range(2)]
    # the frame that carries it: spine, ribs, hips
    P.part("ribs", .06, 4200); P.at(); P.limb([(0, 2.75, -2.05), (0, 4.4, -2.75), (0, 6.0, -2.45), (0, 7.15, -1.35), (0, 7.45, -.45)], [.30, .28, .26, .22, .14], "bone2", 0, .08, cuts=3)
    for t in np.linspace(.03, .97, 12): q = [V(0, 2.75, -2.05), V(0, 4.4, -2.75), V(0, 6.0, -2.45), V(0, 7.15, -1.35), V(0, 7.45, -.45)]; k = min(int(t * 4), 3); f = t * 4 - k; c = q[k] * (1 - f) + q[k + 1] * f; d = norm(q[k + 1] - q[k]); up = V(0, d[2], -d[1]); up = -up if up[2] > 0 else up; P.limb([c, c + up * .42, c + up * .72], [.20, .12, .03], "bone", 0, .05); P.egg(c, (.36, .16, .28), "bone", 0, .05, 0, look(d, (1, 0, 0)))
    for i, (y, w) in enumerate(((3.35, 2.32), (4.05, 2.46), (4.80, 2.46), (5.50, 2.24), (6.10, 1.82))):
        for s in (1, -1): P.limb([(s * .18, y + .15, -2.55 + .10 * i), (s * w * .72, y + .34, -2.05), (s * w, y + .05, -.75), (s * w * .97, y - .38, .32), (s * w * .74, y - .72, 1.02)], [.17, .19, .17, .14, .05], "bone", 0, .05, cuts=3)
    P.ring((0, 2.75, -.5), 1.62, .26, "bone2", 0, .12, 0, X); [P.egg((x, 2.75, z), (.42, .34, .42), "bone2", 0, .1) for x, z in ((1.55, .75), (-1.55, .75), (1.95, -.55), (-1.95, -.55), (1.45, -1.75), (-1.45, -1.75))]
    for i in range(14):      # rags of the shrouds
        a = i * 2 * np.pi / 14 + .2; d = V(np.sin(a), 0, np.cos(a)); h = 1.0 + .5 * ((i * 7) % 5) / 4
        if abs(d[0]) < .75 and d[2] > 0: continue
        P.limb([V(0, 2.62, -.5) + d * 1.62, V(0, 2.62 - h * .55, -.5) + d * 1.78, V(0, 2.62 - h, -.5) + d * 1.66], [.26, .22, .05], "rag", 0, .05, 0, .25, up=tuple(d))
    # legs: long bones bound with bronze, a small skull on every knee, scythes for feet
    for n, q, i, s in L:
        P.part("leg%d%d" % (i, s), .06, 1250); h, k, a, t = q; P.at(); femur(P, h, k, .23, n); femur(P, k, a, .20, n + 1); d = norm(a - k); [P.ring(a - d * o, .235, .07, "bronze", n + 1, .03, 0, look(d)) for o in (.35, .55)]
        o = norm(V(t[0] - a[0], 0, t[2] - a[2])); m = (a + t) / 2 + o * .42; P.limb([a + V(0, .25, 0), a + o * .22 - V(0, .35, 0), m + V(0, .15, 0), t - V(0, .06, 0)], [.27, .30, .20, .045], "bronze", n + 2, .06, 0, .55, 3, tuple(np.cross(o, V(0, 1, 0)))); P.egg(a, (.30, .26, .30), "bronze", n + 2, .06)
        f = norm(V(k[0], 0, k[2] * .6 + 1.2)); skull(P, k + f * .16 + V(0, .10, 0), look(f + V(0, -.12, 0)), .86, n + 1, simple=True); P.at()

    # ---- how it moves. Six feet stand on their points; the hips hang between them; the bell hangs in the cage and answers late, the tongue later still.
    r0 = V(*B[0][2]); I3 = np.eye(3); REST = V(0, -.20, 0); LEG = {(i, s): (n, q) for n, q, i, s in L}
    def stand(mv, tu, body, R0, feet=None, hint=None):
        """feet: {(leg, side): (metres the point has moved, how the claw is turned)}; a third entry "a": the metres are the ankle's."""
        mv[0] = body; tu[0] = R0
        for (i, s), (n, (h, k, a, f)) in LEG.items():
            v = (feet or {}).get((i, s), (V(0, 0, 0), I3)); Rc = v[1]; a2 = a + v[0] if len(v) > 2 else f + v[0] + Rc @ (a - f)
            hh = r0 + body + R0 @ (h - r0); k0 = k + body + (a2 - a) * .5 + ((hint or {}).get((i, s), V(0, 0, 0))); k2 = ik(hh, a2, k0, np.linalg.norm(k - h), np.linalg.norm(a - k)); R1 = turn(k - h, k2 - hh); R2 = turn(a - k, a2 - k2); tu[n] = R0.T @ R1; tu[n + 1] = R1.T @ R2; tu[n + 2] = R2.T @ Rc
    def ring(mv, tu, fwd, side, tx, tz=0., drop=0.):
        """The bell in its cage: fwd > 0 swings out before the ribs (at most .04 back: the spine is there), side; the tongue in the bell (.36 = it strikes the rim)."""
        tu[1] = Zr(np.clip(side, -.12, .12)) @ Xr(-max(fwd, -.04)); tu[2] = Xr(-np.clip(tx, -.36, .36)) @ Zr(np.clip(tz, -.36, .36)); mv[1] = V(0, -drop, 0)
    up = lambda u: np.sin(np.pi * min(max(u, 0.), 1.))
    def idle(t):      # it hangs between its legs and breathes; the bell never quite stops; once a round a foot feels for better ground
        w = 2 * np.pi * t; mv, tu = {}, {}; u = (t - .52) / .24; l = up(u) ** .8; stand(mv, tu, REST + V(.05 * np.sin(w), .09 * np.sin(2 * w), .04 * np.sin(w + .8)) + V(.10, .0, -.06) * up((t - .44) / .40), Zr(.016 * np.sin(w)) @ Xr(.020 * np.sin(2 * w + .5) - .02 * l), {(0, -1): (V(-.18 * l, .95 * l, .30 * l), Xr(-.42 * l))})
        ring(mv, tu, .05 + .075 * np.sin(2 * w - .9), .035 * np.sin(w - .7), .34 * np.sin(2 * w - 2.0), .16 * np.sin(w - 1.7)); return mv, tu
    def walk(t):      # three feet carry, three reach: each is lifted high, reaches and stabs; the bell tolls with every tread
        w = 2 * np.pi * t; mv, tu = {}, {}; duty = .61; feet = {}
        for (i, s) in LEG:
            ph = (t + (0. if (i + (s > 0)) % 2 else .5) - .045 * i) % 1.
            if ph < duty: z = STRIDE / 2 - STRIDE * ph / duty; feet[i, s] = (V(0, 0, z), Xr(-.17 * z / STRIDE * 2))
            else: u = (ph - duty) / (1 - duty); z = -STRIDE / 2 + STRIDE * ease(min(u * 1.12, 1.)); h = np.sin(np.pi * u ** .85) ** .9; feet[i, s] = (V(s * .30 * h, 1.15 * h, z), Xr(-.17 * z / STRIDE * 2 - .40 * h))
        side = np.sin(w - .35); stand(mv, tu, REST + V(.13 * side, -.10 + .085 * np.cos(2 * w - .9), .05 * np.sin(2 * w)), Zr(.035 * side) @ Xr(.05 + .025 * np.sin(2 * w - .4)) @ Yr(.03 * np.sin(w)), feet)
        ring(mv, tu, .11 + .12 * np.sin(2 * w - 1.5), .075 * np.sin(w - 1.3), .50 * np.sin(2 * w - 2.6), .30 * np.sin(w - 2.2)); return mv, tu
    def slash(t):     # up on its hind legs with both front scythes over the crown; then all of it comes down, the scythes land and the bell tolls in the same moment (.45)
        y, z, pit, fy, fz, fx, cl, bf, tg = keys(t, [[0., -.20, 0, 0, 0, 0, 0, 0, .05, -.10], [.09, -.50, -.15, .06, 0, 0, 0, 0, .16, .20], [.28, .62, -1.05, -.40, 4.55, 1.35, -.45, -1.15, .02, .30], [.34, .68, -1.12, -.43, 4.85, 1.25, -.50, -1.30, -.02, .34], [.45, -.78, 1.25, .27, 0, 3.25, -1.60, -.20, .52, .36, "in"], [.51, -.88, 1.34, .30, 0, 3.25, -1.60, -.22, .92, .36, "out"], [.62, -.80, 1.22, .27, 0, 3.25, -1.60, -.20, -.03, -.34], [.72, -.58, .85, .18, .35, 2.7, -1.2, -.30, .42, .10], [.82, -.34, .32, .06, 1.15, 1.2, -.4, -.38, -.02, -.30], [.91, -.20, .05, 0, .10, .1, 0, -.03, .16, .10], [1., -.20, 0, 0, 0, 0, 0, 0, .05, -.10]])
        mv, tu = {}, {}; a = V(0, 0, 0); stand(mv, tu, V(0, y, z), Xr(pit), {(0, s): (V(s * fx, fy, fz), Xr(cl)) for s in (1, -1)}); ring(mv, tu, bf, 0, tg); return mv, tu
    def hurt(t):      # the blow rings it: knocked back on its feet, the bell thrown to one side
        k = np.sin(np.pi * min(t / .8, 1.)) ** .8 * (1 - .4 * t); mv, tu = {}, {}; stand(mv, tu, REST + V(-.22 * k, -.16 * k, -.55 * k), Zr(.10 * k) @ Xr(-.12 * k) @ Yr(.08 * k)); ring(mv, tu, .05 + .30 * np.sin(np.pi * 2.0 * t) * (1 - t), -.12 * k, -.10 + .9 * np.sin(np.pi * 2 * t - .5) * (1 - t) + .10 * (1 - t) * 0, .5 * k); return mv, tu
    def cheer(t):     # it stands tall, scythes spread, and tolls: twice, then the great one, and the ground takes the scythes back
        y, pit, fy, fx, fz, cl = keys(t, [[0., -.20, 0, 0, 0, 0, 0], [.10, -.62, .06, 0, 0, 0, 0], [.27, .62, -.15, 3.0, .75, .75, -.80], [.62, .66, -.17, 3.35, .95, .90, -.95], [.72, .78, -.24, 3.70, .55, 1.0, -1.05], [.80, -.60, .10, 0, .10, .70, -.10, "in"], [.86, -.55, .08, 0, .10, .70, -.10], [.93, -.24, .0, .45, .05, .35, -.2], [1., -.20, 0, 0, 0, 0, 0]])
        bf, tg = keys(t, [[0., .05, -.10], [.12, -.03, .20], [.22, .42, .10], [.27, .46, .36], [.36, -.03, .10], [.40, -.03, -.36], [.48, .50, .15], [.52, .54, .36], [.61, -.03, .0], [.65, -.03, -.36], [.74, .30, .0], [.80, .66, .36, "in"], [.89, -.03, -.36], [.95, .20, .20], [1., .05, -.10]])
        mv, tu = {}, {}; stand(mv, tu, V(0, y, -.35 * max(-pit, 0) * 4), Xr(pit - .10 * (bf - .1)), {(0, s): (V(s * fx, fy, fz), Xr(cl) @ I3) for s in (1, -1)}); ring(mv, tu, bf, .02 * np.sin(9 * t), tg); return mv, tu
    def death(t):     # a leg gives, then another; the cage comes down on the ground and the bell, off its hook, down on the cage: one last toll
        x, y, z, pit, rol, a, b, c, dark = keys(t, [[0., 0, -.20, 0, 0, 0, 0, 0, 0, 0], [.09, -.15, -.10, -.50, -.16, -.07, 0, 0, 0, 0], [.22, .30, -.70, -.20, .02, -.17, .35, 0, .10, 0], [.32, .42, -.66, .0, .05, -.14, .45, .10, .2, 0], [.50, .15, -2.14, .55, .24, .16, 1., 1., 1., 0, "in"], [.55, .15, -2.00, .60, .20, .13, 1., 1., 1., .0, "out"], [.62, .15, -2.16, .62, .22, .20, 1., 1., 1., .0, "in"], [.68, .12, -2.18, .64, .25, .26, 1., 1., 1., .5], [.80, .12, -2.18, .64, .25, .26, 1., 1., 1., 1.], [1., .12, -2.20, .64, .25, .26, 1., 1., 1., 1.]])
        bf, sd, tg, tz, drop = keys(t, [[0., .05, 0, -.10, 0, 0], [.10, .30, -.08, .30, .2, 0], [.22, -.02, .10, -.36, .3, 0], [.34, .22, .11, .10, .36, 0], [.46, .02, .06, -.30, .2, 0], [.52, .30, .0, .36, 0, 0], [.62, .10, -.05, .36, .1, .0], [.67, .30, -.10, .30, .2, .50, "in"], [.71, .24, -.08, -.10, .3, .43, "out"], [.76, .36, -.12, .30, .36, .52, "in"], [1., .36, -.12, .33, .36, .52]])
        F = {(0, 1): (a, 1.7, .2, V(1.4, .1, 2.2)), (0, -1): (b, 1.5, .6, V(-.5, .3, 1.0)), (1, 1): (b, 1.3, .1, V(0, .2, -1.6)), (1, -1): (c, 1.5, -.3, V(0, .2, -2.4)), (2, 1): (c, 1.4, -.5, V(.6, 0, .8)), (2, -1): (b, 1.2, -.4, V(-1.2, .3, -1.6))}; feet, hint = {}, {}
        for (i, s), (e, out, fz, h) in F.items():      # the foot slides out from under it and the claw falls flat
            f = LEG[i, s][1][3]; o = norm(V(f[0], 0, f[2] + .5)); ax = np.cross(V(0, 1, 0), o); th = 1.42 * e; K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]]); Rc = I3 - np.sin(th) * K + (1 - np.cos(th)) * K @ K; an = LEG[i, s][1][2]; ank = V(o[0] * out * e + .0, -(an[1] - .30) * e ** .8, o[2] * out * e + fz * e); feet[i, s] = (ank, Rc, "a"); hint[i, s] = h * e * 1.6
            if e < 1e-3: feet[i, s] = (V(0, 0, 0), I3)
        mv, tu = {}, {}; stand(mv, tu, V(x, y, z), Zr(rol) @ Xr(pit), feet, hint); ring(mv, tu, bf, sd, tg, tz, drop); mv[LIT] = V(0, -5.5 * dark, -.4 * dark); return mv, tu      # and its light goes into the ground
    STRIDE = 2.45
    P.keep = ("leg", "ribs"); P.few = .62; return P, "behemoth_bonebell/SK_BehemothBoneBell.glb", "BehemothBoneBell", B, [("idle", 5.0, idle), ("walk", 2.4, walk), ("slash", 2.2, slash), ("hurt", .7, hurt), ("cheer", 3.6, cheer), ("death", 3.4, death)], .10


# ============================================================================================================= the Drowned Choir
def choir():
    P = mats(Parts()); S = [V(*p) for p in ((5.2, 2.5, -6.2), (3.9, 1.0, -5.3), (1.0, .95, -5.5), (-2.4, 1.1, -4.3), (-3.9, 1.2, -1.6), (-2.6, 1.3, 1.2), (.3, 1.35, 2.3), (2.9, 1.4, 1.2), (3.0, 2.2, -1.0), (1.3, 3.7, -2.1), (.05, 5.3, -1.6), (0, 6.6, -.35))]; R = [.10, .50, .85, 1.10, 1.25, 1.32, 1.34, 1.32, 1.24, 1.12, 1.00, .95]
    B = [("root", -1, (0, 1.2, 0))] + [("coil%d" % i, 0, tuple(S[i])) for i in range(1, 9)]; n0 = len(B); B += [("neck1", 8, tuple(S[9])), ("neck2", n0, tuple(S[10])), ("head", n0 + 1, tuple(S[11]))]; bo = [1, 1, 2, 3, 4, 5, 6, 7, 8, n0, n0 + 1, n0 + 2]; HD = n0 + 2
    more = lambda *b: B.append(b) or len(B) - 1; TAIL = more("tail", 1, tuple(S[0])); JAW = more("jaw", HD, (0, 6.75, .75)); HAIR = {q: more("hair" + "LR"[q < 0], HD, (q * 1.0, 7.7, .35)) for q in (1, -1)}; BEARD = more("beard", JAW, (0, 5.75, 1.1))
    cr = []      # the line down his middle, finely: (place, radius, along, bone index as a fraction)
    for i in range(11):
        q0, q1, q2, q3 = [S[min(max(k, 0), 11)] for k in (i - 1, i, i + 1, i + 2)]
        for f in np.arange(8) / 8: cr.append((.5 * (2 * q1 + (q2 - q0) * f + (2 * q0 - 5 * q1 + 4 * q2 - q3) * f * f + (3 * q1 - q0 - 3 * q2 + q3) * f ** 3), R[i] * (1 - f) + R[i + 1] * f, i + f))
    cp = np.array([c[0] for c in cr]); q = lambda i, f=0.: cr[min(int(round((i + f) * 8)), len(cr) - 1)][0]; rad = lambda i, f=0.: cr[min(int(round((i + f) * 8)), len(cr) - 1)][1]
    def hug(p, lift=0.):
        """The point laid on his skin."""
        k = int(np.argmin(((cp - p) ** 2).sum(1))); return cr[k][0] + norm(p - cr[k][0]) * (cr[k][1] + lift)
    # ---- the serpent, and the drowned pressed into him: shoulders, ribs, hips, knees under one skin
    P.part("body", .070, 5200); P.limb(S, R, "scale", bo, .15, cuts=5, up=(0, 1, 0))
    P.limb([S[8] + V(.1, .0, .75), S[9] + V(0, -.25, .62), S[10] + V(0, -.1, .60), S[11] + V(0, -.35, .45)], [.55, .72, .70, .55], "belly", [8, n0, n0 + 1, n0 + 2], .25, cuts=3)
    # (coil, along, outward, size, lean): the singers, as before; each has a body now
    singers = [(9, .75, (-.75, .10, .8), 1.45, .30), (9, .35, (.75, .15, .8), 1.40, -.35), (6, .0, (-.05, .30, 1), 2.05, .06), (5, .42, (-.35, .52, 1), 1.55, -.55), (6, .52, (.42, .48, 1), 1.70, .50), (7, .15, (.85, .30, .7), 1.75, -.28), (4, .92, (-.85, .28, .65), 1.80, .42), (4, .35, (-1, .45, .20), 1.45, -.50), (7, .75, (1, .45, .10), 1.35, .55), (3, .6, (-1, .55, -.25), 1.30, -.45)]; SING = []
    # which of their arms reach out: (singer, side, upper arm, forearm; right, up, out in the singer's frame)
    ARMS = [(2, 1, (.55, -.35, .75), (.20, .35, .95)), (2, -1, (-.65, -.15, .70), (-.25, .75, .60)), (3, -1, (-.55, .55, .65), (.0, .85, .50)), (4, 1, (.60, .40, .70), (.35, .65, .65)), (5, 1, (.60, -.25, .75), (.50, .45, .70)), (6, -1, (-.60, .10, .80), (-.30, .65, .70)), (7, -1, (-.5, .60, .60), (-.10, .90, .40)), (0, -1, (-.60, -.35, .70), (-.30, -.65, .70)), (1, 1, (.80, .30, .60), (.55, .75, .45))]; arms = []
    for k, (i, f, d, sz, lean) in enumerate(singers):
        o = q(i, f) + norm(V(*d)) * rad(i, f); d = norm(V(*d)); M = look(d + V(0, .05, 0)) @ rot("z", lean * .7); b = bo[i] if f < .7 else bo[min(i + 1, 11)]; n = more("singer%d" % k, b, tuple(o)); SING.append((n, b, o, M, sz)); L = lambda x, y, z=0.: hug(o + M @ V(x, y, z) * sz, -.04)
        P.limb([L(0, -.42), L(0, -.70)], [.17 * sz, .20 * sz], "flesh", b, .10)                                                                   # neck
        P.limb([L(-.46, -.80), L(-.18, -.66), L(.18, -.66), L(.46, -.80)], [.17 * sz, .10 * sz, .10 * sz, .17 * sz], "flesh", b, .10)             # collar bones, shoulders
        P.egg(L(0, -1.0) - d * .10 * sz, (.40 * sz, .36 * sz, .20 * sz), "flesh", b, .12, 0, M); [P.limb([L(e * .05, -.86 - .13 * h), L(e * .34, -.93 - .13 * h)], [.035 * sz, .045 * sz], "flesh", b, .06) for e in (1, -1) for h in range(3)]
        # one arm of each lies along him, the hand under the winding sheet
        e = -1 if any(a[0] == k and a[1] == 1 for a in ARMS) else 1; P.limb([L(e * .46, -.82), L(e * .74, -.62), L(e * .92, -.28), L(e * .86, .02)], [.12 * sz, .105 * sz, .08 * sz, .055 * sz], "flesh", b, .07, cuts=2)
    for i, f, a in ((3, .2, .5), (2, .5, .7), (4, .1, 1.1), (5, .0, 1.35), (6, .75, 1.3), (8, .1, .6), (8, .7, .9), (10, .3, 1.7), (2, .0, .4)):      # hips and knees that press from inside
        c = q(i, f); t = norm(q(i, f + .3) - q(i, f - .3) if i + f > .4 else V(1, 0, 0)); u = norm(V(0, 1, 0) - t * t[1]); w = np.cross(t, u); u = norm(u * np.cos(a) + w * np.sin(a) * (1 if w @ (c - V(0, 0, -1.8)) > 0 else -1)); r = rad(i, f); P.limb([c + u * r * .90 - t * .9, c + u * r * .98 - t * .15, c + u * r * 1.14 + t * .45, c + u * r * .90 + t * .95], [.24, .30, .26, .16], "flesh", bo[i], .16, cuts=2)
    # ---- the winding sheet: bands of wet cloth round him, hanging in rags at their ends; under some of them a face
    P.part("shroud", .050, 3300)
    def band(i, f, wide, a0, a1, slant, mat="shroud", th=.30, lift=.02):
        """From angle a0 to a1 round him (0 = his outer side, up is +), slanting along him."""
        pts = []
        for a in np.linspace(a0, a1, 9):
            x = f + slant * (a - a0) / (a1 - a0) + i; c = q(int(x), x % 1); t = norm(q(int(x + .25), (x + .25) % 1) - q(int(x - .25), (x - .25) % 1)); u = V(0, 1, 0) - t * t[1]; u = norm(u); w = np.cross(t, u); w = w if w @ (c - V(0, 0, -1.8)) > 0 or i > 8 else -w; pts.append((c + (w * np.cos(a) + u * np.sin(a)) * (rad(int(x), x % 1) + lift), norm(w * np.cos(a) + u * np.sin(a)), t))
        P.limb([p[0] for p in pts], [wide * (.75 + .25 * np.sin(np.pi * h / 8)) for h in range(9)], mat, bo[min(int(i + f + .5), 11)], .06, 0, th, 1, tuple(pts[4][2])) if False else [P.limb([pts[h][0], pts[h + 1][0]], [wide * (.8 + .2 * np.sin(h * 1.9)), wide * (.8 + .2 * np.sin(h * 1.9 + 1.9))], mat, bo[min(int(i + f + slant * h / 8 + .5), 11)], .09, 0, th, 1, tuple(pts[h][1])) for h in range(8)]
        return pts
    for i, f, wd, a0, a1, sl in ((2, .2, .34, -.7, 2.6, .5), (3, .1, .42, -.8, 2.5, -.4), (4, .0, .40, -.9, 2.4, .45), (5, .05, .44, -.9, 2.3, -.35), (5, .72, .36, -.8, 2.2, .30), (6, .25, .40, -.9, 2.3, .40), (7, .45, .44, -.9, 2.5, -.30), (8, .35, .46, -1.0, 3.6, .55), (9, .15, .34, -1.2, 4.2, .55), (10, .10, .30, -1.2, 4.4, .45)):
        pts = band(i, f, wd, a0, a1, sl); e, n_, t = pts[0]
        for h in range(3): x = (h - 1) * wd * .7; o = e + t * x; P.limb([o + n_ * .02, o + n_ * .10 - V(0, .35, 0), o + n_ * .04 - V(0, .75 + .25 * ((h * 2 + i) % 3), 0)], [.17, .14, .02], "rag", bo[min(int(i + f + .5), 11)], .05, 0, .4, 1, tuple(n_))
    def veiled(o, M, k, b):
        """A face that cries out against the wet cloth."""
        P.at(o, M, k); m = "shroud"; P.egg((0, .0, -.06), (.36, .48, .22), m, b, .10); P.limb([(-.24, .16, .13), (0, .19, .18), (.24, .16, .13)], [.05, .06, .05], m, b, .06); P.limb([(0, .16, .16), (0, -.07, .27)], [.035, .055], m, b, .05)
        for e in (1, -1): P.egg((e * .15, .05, .22), (.10, .07, .09), m, b, .05, 1); P.egg((e * .22, -.09, .11), (.09, .08, .06), m, b, .07)
        P.egg((0, -.28, .20), (.105, .15, .12), m, b, .06, 1); P.limb([(-.13, -.28, .12), (0, -.46, .14), (.13, -.28, .12)], [.04, .05, .04], m, b, .05); P.at()
    for i, f, d, sz, ln in ((5, .85, (-.05, .95, .55), 1.05, .9), (3, .95, (-.75, .85, -.1), 1.0, -.6), (7, .45, (.80, .95, .1), 1.0, .7), (2, .9, (-.5, .8, -.75), .95, .5), (8, .55, (.75, .35, -.45), 1.15, -.4), (10, .15, (-.95, .1, -.1), .95, .3), (8, .9, (.2, -.2, .9), .85, .2)): d = norm(V(*d)); veiled(q(i, f) + d * rad(i, f) * 1.0, look(d, (0, 1, .01)) @ rot("z", ln), sz, bo[min(int(i + f + .5), 11)])
    # ---- a ship's chain, twice about him, and weed over everything
    P.part("chain", .050, 1000)
    for i, f, a0, a1, sl in ((4, .45, -.9, 2.6, .9), (6, .65, -.9, 2.5, .8), (9, .5, -1.4, 4.4, .8)): band(i, f, .115, a0, a1, sl, "chain", 1., .17)
    P.part("drape", .050, 1300)
    for k, (i, f, a, l) in enumerate(((3, .35, .9, 1.2), (4, .60, 1.1, 1.3), (5, .22, .95, 1.25), (5, .62, 1.0, 1.0), (6, .28, 1.0, 1.35), (6, .85, .9, 1.1), (7, .55, .8, 1.3), (2, .4, 1.0, .9), (8, .75, .6, 1.4), (9, .9, .3, 1.2))):
        c = q(i, f); t = norm(q(i, f + .3) - q(i, f - .3)); u = norm(V(0, 1, 0) - t * t[1]); w = np.cross(t, u); w = w if w @ (c - V(0, 0, -1.8)) > 0 else -w; r = rad(i, f); at = lambda an, up_: c + (w * np.cos(an) + u * np.sin(an)) * (r + up_)
        for h in (-1, 0, 1): P.limb([at(a + .5, .05) + t * h * .16, at(a, .12) + t * h * .24, at(a - .45, .16) + t * h * .30, at(a - .5, .18) + t * h * .34 - V(0, l * (.45 + .2 * ((h + k) % 3)), 0)], [.13, .14, .11, .02], "weed", bo[min(int(i + f + .5), 11)], .05, 0, .5, 2, tuple(w))
    # the sail along his back, torn
    P.part("sail", .055, 1700)
    for i in range(1, 11):
        for f in (0, .5):
            if i == 10 and f: continue
            c = q(i, f); d = norm(S[min(i + 1, 11)] - S[max(i - 1, 0)]); r = R[i] * (1 - f) + R[min(i + 1, 11)] * f; back = norm(V(0, 1, 0) - d * d[1]) if i < 8 else norm(V(.15, .25, -1) - d * (V(.15, .25, -1) @ d)); h = r * (.95 + .5 * np.sin(i * .9)) * (1.15 if f == 0 else .75); P.limb([c + back * r * .80, c + back * (r + h * .55) - d * h * .22, c + back * (r + h) - d * h * .62], [.20, .13, .015], "fin", bo[i], .16, 0, .45, 2, tuple(np.cross(d, back))); nx = q(i, f + .5) if f == 0 else S[min(i + 1, 11)]; P.limb([c + back * (r + h * .12) , nx + back * (r + h * .10)], [.30, .30], "fin", bo[i], .16, 0, .16, 1, tuple(np.cross(d, back)))
    for a, l in ((.9, 2.2), (.35, 2.6), (-.25, 2.3), (-.8, 1.7)): d = norm(V(.75, np.sin(a) * 1.1 + .35, -.65)); P.limb([S[0], S[0] + d * l * .5, S[0] + d * l + V(0, .3, 0)], [.24, .22, .015], "fin", TAIL, .22, 0, .22, 2, (.5, 0, .6))
    # the shell of coral behind the great face
    P.part("shell", .06, 2000); c = V(0, 6.2, -.55)
    for i in range(11):
        a = (i - 5) * .30; l = 3.05 - .55 * abs(i - 5) / 5; d = V(np.sin(a), np.cos(a), -.10); P.at(); P.limb([c + d * .55, c + d * l * .55 + V(0, 0, -.35), c + d * l * .86 + V(0, 0, -.18), c + d * l + V(0, 0, .10)], [.26, .34, .33, .20], "shell", HD, .10, 0, .42, 3, tuple(np.cross(d, V(0, 0, 1)) * 0 + V(0, 0, 1)))
    P.limb([c + V(-1.4, .7, -.35), c + V(0, 1.1, -.45), c + V(1.4, .7, -.35)], [.4, .5, .4], "shell", HD, .3, 0, .3)
    # coral: a crown of it, and growths down his neck and coils
    P.part("coral", .045, 1900)
    def bush(o, d, h, b, seed, w=.12, n=3):
        g = np.random.default_rng(seed); o, d = V(*o), norm(V(*d)); m = o + d * h * .45 + g.normal(size=3) * h * .06; P.limb([o, m], [w, w * .85], "coral", b, .05)
        for k in range(n):
            e = norm(d + g.normal(size=3) * .55); t = m + e * h * .38; P.limb([m, t], [w * .85, w * .62], "coral", b, .05); P.egg(t, w * .80, "coral", b, .04)
            for _ in range(2): f = norm(e + g.normal(size=3) * .6); u = t + f * h * .24; P.limb([t, u], [w * .6, w * .45], "coral", b, .04); P.egg(u, w * .58, "coral", b, .03)
    for x, y, h, sd in ((0, 8.0, 1.5, 1), (.62, 7.95, 1.45, 2), (-.62, 7.95, 1.45, 3), (1.15, 7.65, 1.2, 4), (-1.15, 7.65, 1.2, 5)): bush((x, y - .2, .25), (x * .55, 1, .10), h, HD, sd)
    for i, f, d, h, sd in ((9, .3, (1, .3, -.2), .8, 11), (4, .5, (-1, .7, .1), 1.0, 13), (3, .2, (-.3, 1, -.6), .8, 14)): d = norm(V(*d)); bush(S[i] * (1 - f) + S[i + 1] * f + d * R[i] * .9, d, h, bo[i], sd, .10)
    # the great face, with the water that ran down it
    FO, FM, FK = V(0, 6.95, .55), rot("x", .14), 2.75; P.part("face", .045, 2500); mask(P, FO, FM, FK, HD, "china", 1.15, .55)
    for s in (1, -1): P.limb([(s * .165, .015, .215), (s * .19, -.10, .235), (s * .165, -.27, .185), (s * .15, -.43, .13)], [.011, .014, .011, .005], "tear", HD, .010, 2, cuts=2); P.limb([(s * .09, .0, .235), (s * .085, -.13, .245), (s * .115, -.24, .205)], [.007, .008, .004], "tear", HD, .008, 2, cuts=2)
    P.at()
    # weed for hair, both sides, and a beard of it under the chin
    P.part("weed", .06, 1500)
    for s in (1, -1):
        for k in range(4): x = s * (.92 + .17 * k); P.limb([(x * .80, 7.9 - .2 * k, .45 - .12 * k), (x * 1.18, 6.7, .55 - .15 * k), (x * 1.12, 5.5 - .25 * (k % 2), .70 - .12 * k), (x * .98, 4.6 - .45 * ((k * 2) % 3), .72 - .1 * k)], [.16, .20, .17, .03], "weed", [HD, HAIR[s], HAIR[s], HAIR[s]], .06, 0, .45, 3)
    for k in range(5): x = (k - 2) * .22; P.limb([(x, 5.72, 1.0), (x * 1.2, 5.1, 1.05), (x * 1.1, 4.5 - .2 * (k % 2), .85)], [.12, .11, .02], "weed", [JAW, BEARD, BEARD], .05, 0, .5, 2)
    # the choir, on tiers
    P.part("choir", .042, 4300)
    for k, (n, b, o, M, sz) in enumerate(SING): mask(P, o, M, sz, n, "china" if k % 2 == 0 else "drowned", .85 + .35 * ((k * 5) % 3) / 2, .3 + .15 * (k % 3), "glow")
    P.at()
    # arms that reach out of him
    for a, (k, e, u, l) in enumerate(ARMS):
        n, b, o, M, sz = SING[k]; u, l = norm(M @ V(*u)), norm(M @ V(*l)); h = hug(o + M @ V(e * .50, -.80, 0) * sz, -.10); el = h + u * .74 * sz; wr = el + l * .66 * sz; U = more("arm%d" % a, b, tuple(h)); F = more("fore%d" % a, U, tuple(el)); up_ = norm(np.cross(u, np.cross(V(0, 1, 0), u)) + V(0, .01, 0)); arms.append((U, F, k, norm(np.cross(u, V(0, 1, 0)))))
        P.part("arm%d" % a, .038, 470); P.limb([h - u * .15, h + u * .28 * sz, el], [.150 * sz, .125 * sz, .085 * sz], "flesh", U, .06); P.egg(el, .088 * sz, "flesh", F, .04); P.limb([el, el + l * .22 * sz, wr], [.085 * sz, .092 * sz, .055 * sz], "flesh", F, .05); x = norm(np.cross(l, V(0, 1, 0))); y = np.cross(x, l); P.egg(wr + l * .10 * sz, (.095 * sz, .050 * sz, .12 * sz), "flesh", F, .05, 0, np.stack([x, y, l], 1))
        for g in range(4): p0 = wr + l * .17 * sz + x * (g - 1.5) * .050 * sz; P.limb([p0, p0 + (l + x * (g - 1.5) * .16 + y * .18) * .13 * sz, p0 + (l + x * (g - 1.5) * .20 - y * .15) * .25 * sz], [.030 * sz, .027 * sz, .014 * sz], "flesh", F, .02)
        P.limb([wr + l * .06 * sz + x * .07 * sz, wr + (l * .16 + x * .17) * sz], [.030 * sz, .016 * sz], "flesh", F, .02)
        P.limb([h + u * .10, h + u * .30 * sz, el - V(0, .28 * sz, 0) - u * .12], [.17 * sz, .15 * sz, .03], "rag", [U, U, U], .05, 0, .55, 1, tuple(np.cross(u, up_)))      # what is left of a sleeve
    def paint(w, pos, part):      # the great face's chin and lower lip go with the jaw
        m = part == "face"; y = ((pos[m] - FO) @ FM)[:, 1] / FK; u = ease(np.clip((-.20 - y) / .17, 0, 1)); w[m] *= (1 - u)[:, None]; w[m, JAW] += u; return w
    P.paint = paint; P.keep = ("body", "arm", "shroud")

    # ---- how it moves. The line down his middle is posed, point by point, on the ground; everybody on him goes along.
    N = len(SING); T0 = [None] + [norm(S[min(i + 1, 11)] - S[i - 1]) for i in range(1, 12)]; bp = [V(*b[2]) for b in B]; I3 = np.eye(3)
    def pose(D, head, jaw=0., sing=None, arm=None, hair=0., tail=V(0, 0, 0), beard=None, lie=0., tread=False):
        """D: twelve points' metres from rest; head: how the great face is turned; sing: how far each face stands out of him (1 = on the note); arm: (raise, bend) of each; tread: a coil keeps lying flat while its neighbours are lifted."""
        mv, tu, W = {}, {}, {0: I3}; Q = [S[i] + D[i] for i in range(12)]; Q[0] = Q[0] + tail
        for i in range(1, 12):
            W[bo[i] if i > 1 else 1] = head if i == 11 else turn(T0[i], norm((Q[min(i + 1, 11)] - Q[i - 1]) * V(1, 1 if not tread or i > 7 else 0, 1) + (V(0, (S[i + 1] - S[i - 1])[1], 0) if tread and i < 8 else 0)))
        for i in range(1, 9): mv[i] = Q[i] - S[i]; tu[i] = W[i]
        for n, i in ((n0, 9), (n0 + 1, 10), (HD, 11)): p = n - 1; Rp = W[p]; tu[n] = Rp.T @ W[n]; mv[n] = Rp.T @ (Q[i] - Q[i - 1]) - (S[i] - S[i - 1])
        r = turn(norm(S[1] - S[0]), norm(Q[1] - Q[0])); tu[TAIL] = W[1].T @ r; mv[TAIL] = W[1].T @ (Q[0] - Q[1]) - (S[0] - S[1])
        tu[JAW] = Xr(.42 * jaw); mv[JAW] = V(0, -.16 * jaw, -.02 * jaw)
        for s in (1, -1): tu[HAIR[s]] = head.T @ turn(V(0, 1, 0), norm(V(0, 1, 0) * 1.6 + head @ V(0, 1, 0))) @ Xr(hair) @ Zr(s * (.05 + 1.25 * lie))
        tu[BEARD] = Xr(-.42 * jaw * .6 + (hair if beard is None else beard))
        for k, (n, b, o, M, sz) in enumerate(SING): v = sing[k] if sing is not None else 0.; mv[n] = M @ V(0, .05 * v, .20 * v) * sz; tu[n] = M @ Xr(-.20 * v) @ M.T
        for a, (U, F, k, ax) in enumerate(arms):
            r_, b_ = arm[a] if arm is not None else (0., 0.); K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]]); q_ = lambda th: I3 + np.sin(th) * K + (1 - np.cos(th)) * K @ K; tu[U] = q_(r_); tu[F] = q_(b_)
        return mv, tu
    mid = V(-.3, 0, -1.8); ring = [norm(V(1, 0, 1) * (S[i] - mid)) for i in range(12)]; zero = lambda: [V(0, 0, 0) for _ in range(12)]
    def neck(D, d8, d9, d10, d11): D[8] = D[8] + V(*d8); D[9] = D[9] + V(*d9); D[10] = D[10] + V(*d10); D[11] = D[11] + V(*d11); D[7] = D[7] + V(*d8) * .25
    def idle(t):      # one breath through the whole ring; the faces take the note from each other; the great one listens round
        w = 2 * np.pi * t; D = zero()
        for i in range(1, 8): D[i] = ring[i] * .07 * np.sin(w * 2 - i * .8) + V(0, .03 + .03 * np.sin(2 * w - i * .8), 0)
        a, b = np.sin(w), np.sin(2 * w - .6); neck(D, (.05 * a, .05 * b, 0), (.14 * a, .07 * b, .05 * b), (.26 * np.sin(w - .3), .09 * b, .08 * b), (.34 * np.sin(w - .6), .11 * np.sin(2 * w - .9), .12 * np.sin(2 * w - .8))); hd = Yr(.16 * np.sin(w - 1.1)) @ Xr(.04 - .05 * np.sin(2 * w - 1.2)) @ Zr(-.06 * np.sin(w - .9))
        return pose(D, hd, .16 + .14 * np.sin(2 * w - .7), [.35 + .45 * np.sin(2 * w - k * 2 * np.pi / N * 2) for k in range(N)], [(.10 * np.sin(2 * w - a * 1.3), .16 * np.sin(2 * w - a * 1.3 - .7)) for a in range(len(arms))], .05 * np.sin(2 * w - 1.6), V(.25 * np.sin(w), .15 * np.sin(2 * w), .2 * np.cos(w)))
    def step(i, t):
        """Where a coil is in its step: on the ground it stays where it lies while the rest goes on over it, then it is lifted and set down ahead."""
        ph = (t - i / 8. + .5) % 1.
        if ph < DUTY: return V(0, 0, STRIDE / 2 - STRIDE * ph / DUTY), 0., ph
        u = (ph - DUTY) / (1 - DUTY); h = np.sin(np.pi * u); return V(0, .62 * h ** .9, -STRIDE / 2 + STRIDE * ease(u)) , h, ph
    def walk(t):      # a wave of lifting goes round the ring, coil after coil; the hands reach as their coil comes up and press as it lies down; the great face rides steadily over it
        w = 2 * np.pi * t; D = zero(); H = {}
        for i in range(1, 8): D[i], H[i], _ = step(i, t); D[i] = D[i] + ring[i] * .10 * H[i]
        D[0] = D[1] * .5; H[8] = 0.; e = step(8, t)[0]; D[8] = V(0, .05, .10) + e * .45; neck(D, (0, 0, 0), (.16 * np.sin(w), .02 + .06 * np.sin(2 * w), .28 + e[2] * .22), (.24 * np.sin(w - .4), -.12 + .08 * np.sin(2 * w - .3), .62 + e[2] * .10), (.26 * np.sin(w - .8), -.34 + .10 * np.sin(2 * w - .6), .95)); D[7] = step(7, t)[0] + ring[7] * .1 * H[7]
        hd = Yr(-.08 * np.sin(w - .8)) @ Xr(.10 + .05 * np.sin(2 * w - 1.0)) @ Zr(.06 * np.sin(w - .5)); hh = lambda k: np.sin(w - singers[k][0] * 2 * np.pi / 8 + 1.2)
        return pose(D, hd, .30 + .14 * np.sin(2 * w - .4), [.4 + .4 * hh(k) for k in range(N)], [(.10 + .38 * hh(k), -.10 + .40 * np.sin(w - singers[k][0] * 2 * np.pi / 8 + .5)) for _, _, k, _ in arms], -.10 + .08 * np.sin(2 * w - 1.4), V(.55 * np.sin(w - .5), .10, .35 * np.cos(w)), tread=True)
    def slash(t):     # every mouth draws breath, the neck goes up and back like a drawn bow; then one note, and the great face comes down with it (.45)
        v = keys(t, [[0.] + [0] * 12 + [0, 0, 0, .1, .2, 0, 0, 0, 0], [.27, -.05, .15, -.35, -.20, .30, -.85, .10, .50, -1.30, .15, .62, -1.75, -.04, .12, .05, -.15, -.55, -.55, .5, -.16, .10], [.33, -.05, .17, -.40, -.22, .33, -.95, .12, .52, -1.45, .18, .66, -1.95, .02, .14, .06, -.20, -.70, -.62, .6, -.18, .12], [.45, -.55, .60, 1.15, .10, .55, 4.20, .38, -.62, 5.70, 0., -2.75, 6.35, -.12, 0, 0, 1.30, 1.25, .75, -.35, .30, -.55, "in"], [.51, -.58, .56, 1.22, .10, .40, 4.35, .38, -.95, 5.85, 0., -3.15, 6.55, -.04, -.05, .03, 1.45, 1.35, .85, -.45, .36, .40, "out"], [.64, -.52, .52, 1.10, .08, .40, 4.00, .34, -.85, 5.35, 0., -3.00, 5.95, .06, -.04, .02, 1.0, 1.0, .6, -.2, .24, .15], [.85, -.14, .22, .20, -.05, .22, .95, .05, .10, 1.10, 0, -.05, .85, .06, .04, 0, .2, .3, .15, .05, -.04, -.12], [1.] + [0] * 12 + [0, 0, 0, .1, .2, 0, 0, 0, 0]])
        D = zero(); pit, yaw, rol, jaw, sg, ar, be, sq, ha = v[12:]
        for i in range(1, 8): D[i] = -ring[i] * abs(min(sq, 0)) * 1.6 + V(0, 0, 1) * max(sq, 0) * (1.3 if i in (5, 6, 7) else .5) + ring[i] * max(sq, 0) * .4
        neck(D, v[0:3], v[3:6], v[6:9], v[9:12]); return pose(D, Yr(yaw) @ Xr(pit) @ Zr(rol), jaw, [sg] * N, [(ar, be)] * len(arms), ha, V(0, .8 * max(-sq, 0) * 3, .3 * sq))
    def hurt(t):
        k = np.sin(np.pi * min(t / .8, 1.)) ** .8 * (1 - .35 * t); D = zero()
        for i in range(1, 8): D[i] = -ring[i] * .14 * k
        neck(D, (.05 * k, 0, -.2 * k), (.20 * k, .05 * k, -.55 * k), (.40 * k, .05 * k, -.90 * k), (.55 * k, -.10 * k, -1.25 * k)); return pose(D, Yr(-.28 * k) @ Xr(-.28 * k) @ Zr(-.16 * k), .1 + .9 * k, [.2 - 1.0 * k] * N, [(.55 * k, .5 * k)] * len(arms), .25 * np.sin(np.pi * 2 * t) * (1 - t))
    def cheer(t):     # the note: he rises to his full height, face to the sky, every singer out and every arm up, and it holds
        g, a = keys(t, [[0, 0, 0], [.17, -.35, -.55], [.38, 1., 1.], [.74, 1.04, 1.06], [1., 0, 0]]); q_ = np.exp(-((t - .56) / .16) ** 4); vb = .035 * np.sin(2 * np.pi * 11 * t) * q_; p = max(g, 0); D = zero()
        for i in range(1, 8): D[i] = -ring[i] * (.22 * p + .3 * max(-g, 0)) + V(0, .06 * p * (1 + np.sin(6 * np.pi * t - i)), 0)
        neck(D, (-.25 * g, .35 * g, .15 * g), (-.35 * g, .75 * g, .55 * g), (-.05 * g, 1.10 * g, .55 * g), (.0, 1.40 * g + vb, .10 * g)); return pose(D, Yr(vb) @ Xr(-.62 * p + .20 * max(-g, 0)), .1 + 1.15 * p - .2 * max(-g, 0) + vb * 2, [.2 + (1.15 * a if a > 0 else a * .8) + 2 * vb * (-1) ** k for k in range(N)], [(1.05 * max(a, 0) - .35 * max(-a, 0) + .10 * np.sin(4 * np.pi * t + n) * q_, .15 * a) for n in range(len(arms))], .10 * np.sin(4 * np.pi * t) * p, V(0, 1.3 * p, 0))
    def death(t):     # the note breaks; he rears, sways, and the whole neck comes down across his own coils; then the coils let go
        v = keys(t, [[0.] + [0] * 12 + [0, 0, 0, .1, .2, 0, 0, 0], [.13, 0, .2, -.2, -.1, .5, -.5, .1, .9, -.7, .25, 1.15, -1.0, -.42, -.15, .12, 1.0, 1.1, .9, .3, 0], [.28, -.1, .1, .1, -.3, .2, .3, -.5, .3, .2, -1.05, .35, .3, -.05, .22, .26, .5, .3, .4, .5, 0], [.36, -.15, .0, .2, -.35, .1, .5, -.5, .1, .7, -.95, .1, 1.0, .05, .20, .22, .4, .0, .3, .5, .08], [.56, -.5, .05, 1.0, .25, -.15, 3.6, .40, -2.20, 5.0, -.45, -4.55, 5.60, .42, .12, .10, 1.0, -.6, -.35, -.3, .55, "in"], [.62, -.5, .10, 1.0, .25, .0, 3.6, .40, -2.0, 5.0, -.45, -4.30, 5.65, .30, .12, .14, .8, -.6, -.2, -.3, .60, "out"], [.70, -.5, -.05, 1.0, .25, -.30, 3.6, .40, -2.45, 5.0, -.45, -4.75, 5.70, .34, .16, .24, 1.1, -.8, -.5, -.4, .75, "in"], [1., -.5, -.30, 1.0, .25, -.60, 3.6, .40, -2.75, 5.0, -.48, -4.98, 5.75, .32, .20, .34, 1.2, -1.0, -.6, -.4, 1.]])
        D = zero(); pit, yaw, rol, jaw, sg, ar, be, sk = v[12:]
        for i in range(1, 8): D[i] = V(0, -.62 * sk * (.8 + .2 * np.sin(i * 2.)), 0) + ring[i] * .30 * sk
        neck(D, v[0:3], v[3:6], v[6:9], v[9:12]); return pose(D, Yr(yaw) @ Xr(pit) @ Zr(rol), jaw, [sg] * N, [(ar * (.8 + .3 * (n % 3)), be) for n in range(len(arms))], .1 * np.sin(4 * np.pi * t) * (1 - t), V(0, -1.9 * sk, 0), -1.2 * min(sk * 1.6, 1.), min(sk * 1.6, 1.))
    STRIDE, DUTY = 1.9, .60
    P.few = .50; return P, "behemoth_drownedchoir/SK_BehemothDrownedChoir.glb", "BehemothDrownedChoir", B, [("idle", 5.0, idle), ("walk", 2.4, walk), ("slash", 2.2, slash), ("hurt", .7, hurt), ("cheer", 3.4, cheer), ("death", 3.4, death)], .22


# ====================================================================================================================== Rotroot
def rotroot():
    P = mats(Parts()); g = np.random.default_rng(7)
    PEL, SPI, CHE, HEA = 0, 1, 2, 3; B = [("pelvis", -1, (0, 2.95, -.05)), ("spine", 0, (0, 4.0, .02)), ("chest", 1, (0, 5.3, .10)), ("head", 2, (0, 6.75, .05))]
    ARM, LEG = {}, {}      # the first bone of each limb: upper arm, forearm, hand; thigh, shin, foot
    for s in (1, -1):
        n = "LR"[s < 0]; k = len(B); ARM[s] = k; B += [("arm" + n, CHE, (s * 1.45, 5.95, .0)), ("fore" + n, k, (s * 4.18, 4.18, .69)), ("hand" + n, k + 1, (s * 4.50, 2.95, 1.08))]
        k = len(B); LEG[s] = k; B += [("thigh" + n, PEL, (s * .62, 2.85, -.08)), ("shin" + n, k, (s * 1.22, 1.62, .03)), ("foot" + n, k + 1, (s * 1.46, .60, .11))]
    P.part("trunk", .07, 4200); P.limb([(0, 2.6, -.1), (0, 3.7, .0), (0, 5.0, .10), (0, 6.3, .15)], [.95, 1.18, 1.42, 1.30], "bark", [PEL, PEL, SPI, CHE], .3, cuts=2); P.limb([(-1.3, 5.9, 0), (0, 6.25, -.1), (1.3, 5.9, 0)], [.85, .95, .85], "bark", CHE, .4); P.limb([(0, 6.3, .0), (0, 7.3, .05), (0, 8.0, -.05)], [1.10, 1.02, .72], "bark", [CHE, HEA, HEA], .3)
    for s in (1, -1):   # strands that wind round the body
        P.limb([(-1.0 + .35 * s, 2.6 + .4 * s, .55), (.1 + .35 * s, 3.05 + .5 * s, 1.02), (1.15, 3.9 + .55 * s, .72), (1.35, 5.0 + .4 * s, -.15)], [.24, .24, .24, .16], "bark2", [PEL, PEL, SPI, SPI], .10, cuts=4); P.limb([(s * 1.0, 2.8, -.3), (s * 1.35, 4.0, .2), (s * 1.25, 5.2, .65), (s * .75, 6.0, .95)], [.30, .26, .22, .16], "bark2", [PEL, PEL, SPI, CHE], .10, cuts=4)
    # the wound with its heart
    P.egg((0, 4.45, 1.15), (.56, .82, .80), "void", SPI, .10, 1); P.part("heart", .06, 500); P.egg((0, 4.40, .78), (.40, .52, .34), "glow", SPI, .1); P.egg((.12, 4.85, .72), (.22, .26, .22), "ember", SPI, .12)
    P.part("bars", .045, 900); [P.limb([(x, 5.25, 1.15), (x * 1.5 + dx, 4.7, 1.36), (x * 1.2 - dx, 4.0, 1.34), (x * .7, 3.5, 1.08)], [.10, .075, .08, .11], "bark2", [SPI, SPI, SPI, PEL], .05, cuts=3) for x, dx in ((-.38, .08), (-.08, -.12), (.26, .10), (.48, -.05))]
    # the face: a mask of splintered wood, two units high
    P.part("face", .045, 4200); P.at((0, 7.05, 1.30), rot("x", .10), 1.62); b = HEA
    P.egg((0, -.02, -.22), (.62, .74, .44), "bark2", b, .10); P.limb([(0, .30, .22), (0, .02, .40), (0, -.16, .43)], [.085, .115, .135], "bark2", b, .08)
    for s in (1, -1):
        P.limb([(s * .07, .235, .27), (s * .33, .36, .22), (s * .66, .58, -.02), (s * .88, .86, -.16)], [.115, .135, .10, .02], "bark", b, .06, cuts=2); P.limb([(s * .13, -.16, .30), (s * .38, -.06, .24), (s * .60, .10, .02)], [.075, .10, .07], "bark2", b, .07); P.limb([(s * .50, .0, .06), (s * .50, -.40, .06), (s * .28, -.76, .12)], [.12, .13, .09], "bark2", b, .08)
        P.egg((s * .30, .125, .28), (.185, .095, .26), "void", b, .035, 1, rot("z", s * .42)); P.egg((s * .30, .115, .10), (.13, .062, .08), "glow", b, .02, 0, rot("z", s * .42))
    P.egg((0, -.47, .24), (.40, .20, .34), "void", b, .05, 1); P.egg((0, -.47, .0), (.36, .17, .10), "ember", b, .02); P.limb([(-.34, -.62, .16), (0, -.76, .28), (.34, -.62, .16)], [.09, .12, .09], "bark2", b, .06)
    for i in range(9): x = (i - 4) * .088; P.limb([(x, -.27 + abs(x) * .08, .30 - x * x * .5), (x * .96, -.27 - (.20 if i % 2 else .13), .32 - x * x * .5)], [.045, .008], "tooth", b, .012); x *= .95; P.limb([(x, -.69 + abs(x) * .22, .28 - x * x * .5), (x, -.69 + (.12 if i % 2 else .20), .30 - x * x * .5)], [.042, .008], "tooth", b, .012)
    P.at(); P.part("beard", .05, 1700)
    for i in range(11): x = (i - 5) * .17; l = 1.35 - .10 * abs(i - 5) + .25 * (i % 2); P.limb([(x * 1.1, 6.0 + abs(x) * .4, 1.72 - abs(x) * .30), (x * 1.25 + .05 * np.sin(i * 2.), 6.0 - l * .5, 1.86 - abs(x) * .3), (x * 1.1 + .10 * np.cos(i * 3.), 6.0 - l, 1.72 - abs(x) * .3)], [.11, .085, .015], "moss" if i % 3 == 1 else "bark2", [HEA, HEA, CHE], .05, cuts=2)
    # a crown of dead boughs
    P.part("boughs", .05, 3300)
    def bough(o, d, l, r, depth, seed):
        h = np.random.default_rng(seed); o, d = V(*o), norm(V(*d)); m = o + d * l * .5 + h.normal(size=3) * l * .07; e = o + d * l + V(0, l * .12, 0); P.limb([o, m, e], [r, r * .78, r * .5], "bark", HEA, .05)
        if depth: [bough(p, d * .75 + h.normal(size=3) * .55 + V(0, .35, 0), l * .62, r * .55, depth - 1, seed * 3 + k) for k, p in enumerate((m, e, e))]
    for s in (1, -1): bough((s * .55, 7.9, 0), (s * .95, .75, -.05), 1.35, .27, 2, 5 if s > 0 else 9); bough((s * .25, 8.1, -.1), (s * .30, 1, -.10), .95, .20, 1, 21 + s)
    for k in range(6): a = k * 1.05; P.limb([(np.cos(a) * .42, 7.8, .05 + np.sin(a) * .42), (np.cos(a) * .50, 8.35 + .25 * (k % 2), .05 + np.sin(a) * .50)], [.17, .012], "bark2", HEA, .05)
    for s in (1, -1):
        U, E, W = ARM[s], ARM[s] + 1, ARM[s] + 2; TH, SH, FO = LEG[s], LEG[s] + 1, LEG[s] + 2
        # arms like fallen trunks, hands of root
        P.part("arm%d" % s, .06, 2700); A = [V(s * 1.35, 6.0, .0), V(s * 2.75, 6.30, .10), V(s * 3.95, 4.95, .45), V(s * 4.45, 3.35, .95), V(s * 4.55, 2.55, 1.20)]; P.limb(A, [.80, .74, .52, .56, .50], "bark", [U, U, U, E, W], .18, cuts=3)
        P.limb([A[0] + V(0, .5, .4), A[1] + V(0, .1, .62), A[2] + V(s * .45, .2, .2), A[3] + V(0, .3, -.5), A[4] + V(s * -.4, 0, .1)], [.22, .24, .22, .20, .10], "bark2", [U, U, U, E, W], .08, cuts=4)
        for k, (dx, dz) in enumerate(((.55, .15), (.28, .75), (-.18, .85), (-.62, .35))): h = A[4]; P.limb([h + V(s * dx * .45, -.10, dz * .45), h + V(s * dx * 1.35, -.85, dz * 1.15), h + V(s * dx * 1.45, -1.65, dz * 1.35), h + V(s * dx * .85, -2.40, dz * .95)], [.27, .22, .15, .015], "bark2", W, .10, cuts=3)
        for (p, r, t, q) in ((A[1] + V(s * .1, .60, .25), .62, .1, U), (A[1] + V(s * -.45, .62, .35), .46, -.1, U), (A[1] + V(s * .62, .28, .42), .48, .25, U), (A[2] + V(s * .36, .42, .18), .44, .4, U), (A[3] + V(s * .45, .30, .05), .36, .3, E)): P.egg(p, (r, r * .16, r * .80), "fungus", q, .03, 0, rot("z", -s * t) @ rot("x", .18)); P.egg(p - V(0, r * .16, 0), (r * .6, r * .16, r * .5), "fungus", q, .05, 0, rot("z", -s * t))
        P.part("moss%d" % s, .05, 700)
        for k in range(8): f = .5 + k * .36; i = int(f); c = A[i] * (1 - f + i) + A[i + 1] * (f - i); l = .75 + .55 * ((k * 3) % 4) / 3; P.limb([c + V(0, -.35, .12), c + V(.05, -.45 - l * .5, .12), c + V(0, -.45 - l, .10)], [.15, .12, .015], "moss", U if f < 2.5 else E, .05, 0, .5)
        # legs that are half a thicket
        P.part("leg%d" % s, .065, 2600); P.limb([(s * .55, 3.0, -.1), (s * 1.15, 1.9, .0), (s * 1.45, .75, .10), (s * 1.50, .15, .15)], [.82, .66, .66, .80], "bark", [TH, TH, SH, FO], .2, cuts=2)
        for k in range(8):
            a = k * .785 + .3 * s; d = V(np.cos(a), 0, np.sin(a)); l = 1.25 + .55 * ((k * 5) % 3) / 2; o = V(s * 1.48, .60, .12); cu = k % 3 == 0
            P.limb([o + d * .35 + V(0, .35, 0), o + d * l * .62 - V(0, .28, 0), o + d * l - V(0, .50, 0)] + ([o + d * (l + .35) - V(0, .10, 0), o + d * (l + .10) + V(0, .28, 0)] if cu else [o + d * (l + .55) - V(0, .62, 0)]), [.30, .24, .17] + ([.10, .015] if cu else [.02]), "bark2", FO, .10, cuts=3)
        P.floor()
    bp = [V(*b[2]) for b in B]; X, Z = (lambda a: rot("x", a)), (lambda a: rot("z", a)); Y = lambda a: rot("y", a)
    def stand(mv, tu, body, R0, feet):
        """The pelvis at `body` turned by R0, each foot at its offset {side: (metres, pitch)}: hips and knees follow."""
        mv[PEL] = body; tu[PEL] = R0
        for s in (1, -1):
            k = LEG[s]; h, n, a = bp[k], bp[k + 1], bp[k + 2]; o, pitch = feet.get(s, (V(0, 0, 0), 0.)); hh = bp[0] + body + R0 @ (h - bp[0]); a2 = a + o; n2 = ik(hh, a2, n + body + V(s * .25, 0, 1.3), np.linalg.norm(n - h), np.linalg.norm(a - n)); R1 = turn(n - h, n2 - hh); R2 = turn(a - n, a2 - n2); tu[k] = R0.T @ R1; tu[k + 1] = R1.T @ R2; tu[k + 2] = R2.T @ X(pitch)
    def arms(tu, L, R):
        """[swing forward, lift outward, elbow, wrist] of either arm (radians)."""
        for s, (a, o, e, w) in ((1, L), (-1, R)): k = ARM[s]; tu[k] = X(-a) @ Z(s * o); tu[k + 1] = X(-e); tu[k + 2] = X(-w)
    def idle(t):      # a tree in slow wind: he breathes, the crown answers late, the hands open and close
        w = 2 * np.pi * t; mv, tu = {}, {}; stand(mv, tu, V(.05 * np.sin(w), -.14 + .035 * np.cos(2 * w), 0), Z(-.015 * np.sin(w)), {}); tu[SPI] = X(.02 + .02 * np.sin(2 * w)) @ Z(.03 * np.sin(w - .4)); tu[CHE] = X(.03 * np.sin(2 * w - .5)) @ Y(.05 * np.sin(w - .3)); tu[HEA] = Y(.12 * np.sin(w - 1.0)) @ X(.05 + .03 * np.sin(2 * w - 1.2)) @ Z(.03 * np.sin(w - 1.3))
        arms(tu, (.06 + .05 * np.sin(w - .8), .03 * np.sin(2 * w), .10 + .05 * np.sin(w - 1.2), .08 + .08 * np.sin(2 * w - 1.)), (.06 - .05 * np.sin(w - .8), .03 * np.sin(2 * w - .4), .10 - .05 * np.sin(w - 1.2), .08 + .08 * np.sin(2 * w - 1.6))); return mv, tu
    def walk(t):      # each root foot is torn out of the ground, carried, and set down with all his weight
        w = 2 * np.pi * t; mv, tu = {}, {}; duty = .62; feet = {}
        for s in (1, -1):
            ph = (t + (0 if s > 0 else .5)) % 1.
            if ph < duty: feet[s] = (V(0, 0, STRIDE / 2 - STRIDE * ph / duty), 0.)
            else: u = (ph - duty) / (1 - duty); feet[s] = (V(s * .10 * np.sin(np.pi * u), .72 * np.sin(np.pi * u) ** .85, -STRIDE / 2 + STRIDE * ease(u)), .30 * np.sin(np.pi * u) * (1 - 1.6 * u))
        side = np.cos(w - 2 * np.pi * .31); drop = -.40 + .07 * np.cos(2 * w - 1.0); stand(mv, tu, V(.22 * side, drop, 0), Z(-.035 * side) @ Y(-.09 * np.sin(w + .6)) @ X(.07), feet); tu[SPI] = X(.06) @ Z(.05 * side) @ Y(.06 * np.sin(w + .4)); tu[CHE] = X(.05 + .03 * np.cos(2 * w - 1.6)) @ Y(.11 * np.sin(w + .2)); tu[HEA] = X(-.10 + .05 * np.cos(2 * w - 2.2)) @ Y(-.08 * np.sin(w)) @ Z(-.04 * np.cos(w - 2.4))
        sw = np.sin(w + .5); arms(tu, (.08 - .34 * sw, .05, .22 - .16 * np.sin(w), .10 - .12 * np.sin(w - .5)), (.08 + .34 * sw, .05, .22 + .16 * np.sin(w), .10 + .12 * np.sin(w - .5))); return mv, tu
    def slash(t):     # both arms up over the crown, then down on whoever stands before him; lands at .45
        lean, twist, up, out, el, wr, low, fwd = keys(t, [[0., .02, 0, .06, 0, .10, .08, -.14, 0], [.27, -.24, .05, 2.35, .10, .55, .30, -.10, -.18], [.33, -.25, .04, 2.45, .10, .60, .35, -.12, -.20], [.45, .46, 0, 1.38, -.14, .10, -.10, -.80, .46], [.52, .48, 0, 1.34, -.14, .08, -.06, -.82, .47], [.68, .42, 0, 1.36, -.12, .14, .0, -.70, .40], [1., .02, 0, .06, 0, .10, .08, -.14, 0]])
        mv, tu = {}, {}; stand(mv, tu, V(0, low, fwd), X(lean * .30), {}); tu[SPI] = X(lean * .55); tu[CHE] = X(lean * .60) @ Y(twist); tu[HEA] = X(-lean * .75 + .05); arms(tu, (up, out, el, wr), (up * .97, out, el, wr)); return mv, tu
    def hurt(t):
        k = np.sin(np.pi * min(t / .75, 1.)) * (1 - t * .3) ; mv, tu = {}, {}; stand(mv, tu, V(-.10 * k, -.14 - .10 * k, -.22 * k), X(-.07 * k), {}); tu[SPI] = X(.02 - .10 * k) @ Y(.10 * k); tu[CHE] = X(-.10 * k) @ Y(.16 * k); tu[HEA] = X(.05 + .20 * k) @ Z(.12 * k); arms(tu, (.06 - .30 * k, .16 * k, .10 + .35 * k, .08), (.06 + .22 * k, .12 * k, .10 + .30 * k, .08)); return mv, tu
    def cheer(t):     # the arms spread, the crown thrown back: a whole forest creaks
        a, o, e, c, h = keys(t, [[0, .06, 0, .10, .02, .05], [.25, -.20, -.10, .45, .28, .25], [.50, .55, .55, .55, -.26, -.38], [.72, .60, .58, .50, -.28, -.42], [1., .06, 0, .10, .02, .05]]); q = .04 * np.sin(2 * np.pi * t * 9) * np.exp(-((t - .60) / .13) ** 2); mv, tu = {}, {}; stand(mv, tu, V(0, -.14 - .25 * max(c, 0), 0), np.eye(3), {}); tu[SPI] = X(c * .5); tu[CHE] = X(c * .6) @ Y(q); tu[HEA] = X(h) @ Y(-q * 2); arms(tu, (a, o, e, .2 + q), (a, o, e, .2 - q)); return mv, tu
    def death(t):     # the heart goes out: he stands, sways, the knees give way and the trunk comes down over them
        low, fwd, lean, sp, hd, roll, up, out, el = keys(t, [[0, -.14, 0, .02, .02, .05, 0, .06, 0, .10], [.16, -.22, -.20, -.12, -.12, -.30, .05, -.25, .22, .45], [.34, -.45, .02, .05, .06, .15, .02, .10, .12, .30], [.54, -1.20, .10, .34, .34, .20, -.05, 1.75, .30, .45], [.68, -1.62, .25, .62, .46, -.10, -.09, 2.16, .16, .16], [.76, -1.58, .25, .58, .44, -.16, -.08, 2.12, .16, .18], [1., -1.66, .25, .64, .47, -.04, -.10, 2.16, .16, .16]])
        mv, tu = {}, {}; stand(mv, tu, V(0, low, fwd), X(lean) @ Z(roll), {}); tu[SPI] = X(sp) @ Z(roll); tu[CHE] = X(sp * .8); tu[HEA] = X(hd) @ Y(roll * 2); arms(tu, (up + .08, out, el, .1 + .7 * max(lean, 0)), (up - .02 - .20 * max(lean, 0), out * .8, el * 1.2, .1 + .8 * max(lean, 0))); return mv, tu
    STRIDE = 1.46
    P.few = .60; P.at(); return P, "behemoth_rotroot/SK_BehemothRotroot.glb", "BehemothRotroot", B, [("idle", 4.6, idle), ("walk", 2.2, walk), ("slash", 2.2, slash, True), ("hurt", .7, hurt), ("cheer", 2.6, cheer), ("death", 3.2, death, True)], .22


# ===================================================================================================================== the Tidelord
def tidelord():
    P = mats(Parts()); X = rot("x", np.pi / 2)
    WAV, FOA, HIP, CHE, HEA, CL1, CL2 = 0, 1, 2, 3, 4, 5, 6; B = [("sea", -1, (0, 0, 0)), ("foam", 0, (0, 0, 0)), ("waist", 0, (0, 2.60, .02)), ("chest", 2, (0, 3.60, .02)), ("head", 3, (0, 5.15, .10)), ("cloak1", 3, (0, 4.60, -.55)), ("cloak2", 5, (0, 2.95, -.95)), ("swell", 0, (0, 0, 0))]; SWE = 7
    ARM = {1: 8, -1: 11}; B += [("armL", CHE, (1.15, 4.62, -.02)), ("foreL", 8, (2.10, 3.75, .10)), ("handL", 9, (2.43, 2.70, .66)), ("armR", CHE, (-1.15, 4.62, -.02)), ("foreR", 11, (-2.15, 3.95, .10)), ("handR", 12, (-2.45, 3.55, .95))]
    # what he stands on: a wave that never breaks
    P.part("water", .055, 3000); P.limb([(0, .05, 0), (0, .9, 0), (0, 1.9, 0), (0, 2.6, .02)], [1.45, 1.05, .74, .66], "water", [SWE, SWE, SWE, HIP], .2)
    for k in range(6): a0 = k * 1.047; pts = [(np.sin(a0 + t * 2.3) * (1.62 - .98 * t ** .7), .10 + 2.45 * t, np.cos(a0 + t * 2.3) * (1.62 - .98 * t ** .7)) for t in np.linspace(0, 1, 7)]; P.limb(pts, [.34, .32, .28, .25, .22, .18, .10], "water", SWE, .12, cuts=2)
    P.floor(); P.part("foam", .045, 2300)
    for k in range(9):
        a = k * .698 + .2; d = V(np.sin(a), 0, np.cos(a)); t = V(d[2], 0, -d[0]); r = 1.55 + .15 * (k % 2); h = .75 + .5 * ((k * 4) % 3) / 2; P.limb([d * (r - .25) + V(0, .1, 0) - t * .3, d * (r + .10) + V(0, h * .7, 0), d * (r + .38) + V(0, h, 0) + t * .18, d * (r + .60) + V(0, h * .78, 0) + t * .28], [.26, .20, .13, .03], "water", FOA, .10, cuts=3); P.limb([d * (r + .10) + V(0, h * .92, 0), d * (r + .40) + V(0, h * 1.10, 0) + t * .18, d * (r + .64) + V(0, h * .80, 0) + t * .28], [.09, .11, .05], "foam", FOA, .05, cuts=2)
        P.limb([d * (r + .18) - t * .5 + V(0, .06, 0), d * (r + .30) + V(0, .10, 0), d * (r + .18) + t * .5 + V(0, .06, 0)], [.10, .13, .10], "foam", FOA, .08)
    # the body of a king: breastplate, belly of old steel, shoulders of shell
    P.part("body", .05, 3300); P.limb([(0, 2.45, 0), (0, 3.1, .02)], [.70, .80], "skin", [HIP, HIP], .15, up=(0, 0, 1)); P.egg((0, 4.10, .02), (1.18, .92, .76), "steel", CHE, .12); P.egg((0, 3.30, .06), (.86, .52, .64), "steel", HIP, .10); P.limb([(-1.05, 4.62, -.05), (0, 4.85, -.10), (1.05, 4.62, -.05)], [.46, .52, .46], "steel", CHE, .20); P.limb([(0, 4.8, 0), (0, 5.35, .12)], [.40, .34], "skin", [CHE, HEA], .12)
    for s in (1, -1): P.egg((s * .46, 4.30, .52), (.50, .42, .26), "steel", CHE, .10); P.limb([(s * .10, 3.60, .72), (s * .42, 3.42, .62), (s * .74, 3.44, .36)], [.05, .06, .04], "gold", HIP, .03)
    P.ring((0, 2.78, .03), .80, .11, "gold", HIP, .04, 0, X); P.egg((0, 2.78, .82), (.24, .24, .10), "gold", HIP, .03); P.egg((0, 2.78, .90), (.11, .11, .06), "glow", HIP, .01)
    for k in range(11): a = (k - 5) * .52; d = V(np.sin(a), 0, np.cos(a)); l = .85 + .3 * (k % 2); P.limb([d * .80 + V(0, 2.72, .02), d * .98 + V(0, 2.72 - l * .6, .02), d * .94 + V(0, 2.72 - l, .02)], [.20, .20, .03], "weed", HIP, .04, 0, .3, 1, tuple(d))
    P.egg((0, 4.08, .74), (.20, .26, .12), "gold", CHE, .04); P.egg((0, 4.08, .84), (.12, .17, .07), "glow", CHE, .01)
    # the head
    P.part("head", .034, 3300); P.at((0, 5.90, .30), rot("x", .10), 1.55); b = HEA; mt = "skin"
    P.egg((0, .10, -.06), (.36, .42, .36), mt, b, .05); P.limb([(-.26, .125, .20), (-.10, .10, .32), (.10, .10, .32), (.26, .125, .20)], [.06, .075, .075, .06], mt, b, .06); P.limb([(0, .10, .30), (0, -.06, .40), (0, -.10, .40)], [.045, .062, .07], mt, b, .05)
    for s in (1, -1): P.limb([(s * .31, .0, .08), (s * .25, -.07, .24), (s * .11, -.12, .31)], [.05, .07, .05], mt, b, .06); P.egg((s * .15, .02, .30), (.105, .062, .16), "void", b, .03, 1, rot("z", s * .22)); P.egg((s * .15, .015, .19), (.07, .04, .05), "glow", b, .01, 0, rot("z", s * .22)); P.limb([(s * .10, -.13, .31), (s * .19, -.30, .22)], [.03, .025], mt, b, .04)
    P.egg((0, -.24, .22), (.17, .09, .16), mt, b, .05); P.egg((0, -.245, .34), (.12, .045, .14), "void", b, .02, 1); [P.limb([(x, -.215, .29), (x, -.262, .29)], [.016, .010], "tooth", b, .006) for x in (-.07, -.035, 0, .035, .07)]
    P.part("beard", .04, 2300)
    for i in range(13): x = (i - 6) * .062; l = 1.05 - .055 * abs(i - 6) + .16 * (i % 2); sw = .16 * np.sin(i * 1.9); P.limb([(x * 1.0, -.27 + abs(x) * .40, .31 - abs(x) * .5), (x * 1.35 + sw * .3, -.27 - l * .45, .42 - abs(x) * .4), (x * 1.55 + sw, -.27 - l * .8, .40 - abs(x) * .3), (x * 1.45 + sw * 1.6, -.27 - l, .46 - abs(x) * .3)], [.066, .060, .046, .010], "weed" if i % 3 else "skin", b, .035, cuts=2)
    for s in (1, -1): [P.limb([(s * .30, .28 - .06 * k, .04 - .10 * k), (s * (.47 + .03 * k), -.10, .02 - .10 * k), (s * (.44 + .06 * k), -.62 - .10 * k, .05 - .08 * k)], [.075, .08, .015], "weed", b, .04, 0, .6, 2) for k in range(4)]
    # all the crowns he has taken, one on the other
    P.part("crowns", .036, 3000)
    for j, (y, R, h, n, m) in enumerate(((.34, .40, .30, 8, "gold"), (.56, .33, .27, 7, "steel"), (.77, .25, .36, 6, "gold"))):
        o = rot("z", (.07, -.10, .06)[j]) @ rot("x", -.10); P.at(V(0, 5.90, .30) + rot("x", .10) @ V(0, y, -.05) * 1.55, rot("x", .10) @ o, 1.55); P.ring((0, 0, 0), R, .050, m, b, .02, 0, X); P.ring((0, .085, 0), R * 1.0, .030, m, b, .02, 0, X)
        for k in range(n): a = k * 2 * np.pi / n + j * .4; d = V(np.sin(a), 0, np.cos(a)); P.limb([d * R + V(0, .03, 0), d * R * 1.12 + V(0, h * .6, 0), d * R * 1.05 + V(0, h, 0)], [.060, .046, .010], m, b, .025); P.egg(d * R * 1.16 + V(0, h * .30, 0), .035, "glow" if j == 0 and k % 2 == 0 else "coral", b, .008)
    P.at()
    for s in (1, -1):
        U, E, W = ARM[s], ARM[s] + 1, ARM[s] + 2
        # shells on his shoulders, arms of a drowned smith, great hands
        P.part("arm%d" % s, .05, 2300); A = [V(s * 1.22, 4.62, -.02), V(s * 2.10, 3.75, .10), V(s * 2.42, 2.80, .62), V(s * 2.45, 2.35, .86)] if s > 0 else [V(-1.22, 4.62, -.02), V(-2.15, 3.95, .10), V(-2.45, 3.55, .85), V(-2.50, 3.50, 1.10)]
        P.limb(A[:2], [.44, .37], "skin", [U, U], .12); P.egg((A[0] * .4 + A[1] * .6) + V(0, 0, .10), (.36, .42, .34), "skin", U, .12); P.limb([A[1], A[2]], [.38, .27], "skin", E, .10); d = norm(A[2] - A[1]); [P.ring(A[1] + (A[2] - A[1]) * f, .35 - .06 * f, .07, "gold", E, .03, 0, look(d)) for f in (.45, .95)]; P.limb([A[1] + (A[2] - A[1]) * .5, A[1] + (A[2] - A[1]) * .9], [.38, .33], "steel", E, .04)
        P.egg(A[3], (.30, .27, .30), "skin", W, .10)
        if s > 0:
            for k, (dx, dz) in enumerate(((.24, .10), (.10, .30), (-.10, .32), (-.26, .16))): h = A[3]; P.limb([h + V(dx * .7, -.12, dz * .7), h + V(dx * 1.6, -.45, dz * 1.5), h + V(dx * 1.5, -.80, dz * 1.4), h + V(dx * .9, -1.08, dz * .9)], [.115, .10, .08, .012], "skin", W, .04, cuts=2)
        else:
            for k in range(4): y = 3.68 - k * .13; P.limb([(-2.62, y, .98), (-2.60, y, 1.34), (-2.34, y, 1.36), (-2.26, y, 1.16)], [.085, .085, .08, .06], "skin", W, .03, cuts=2)
        P.part("shell%d" % s, .042, 1500); c = V(s * 1.02, 4.72, -.02)
        for k in range(7): a = (k - 3) * .33; d = norm(V(s * (.95 - .05 * abs(k - 3)), .42 - .10 * abs(k - 3), np.sin(a) * 1.05)); P.limb([c + d * .10 + V(0, .10, 0), c + d * .52 + V(0, .16, 0), c + d * .92 - V(0, .08, 0)], [.15, .21, .13], "shell", CHE, .06, 0, .55, 2, (0, 1, 0))
        for k in range(5): P.limb([c + V(s * (.25 + .22 * k), .30 - .06 * k, -.30 + .15 * k), c + V(s * (.36 + .30 * k), .72 - .10 * k, -.42 + .17 * k)], [.13, .06], "barn", CHE, .05)
    # his spear was a ship's mast
    W = ARM[-1] + 2; P.part("trident", .04, 1700); x, z = -2.45, 1.18; P.limb([(x, .25, z), (x, 6.0, z)], [.095, .085], "wood", W, .02); [P.ring((x, y, z), .115, .045, "gold", W, .02, 0, X) for y in (2.9, 4.2, 5.75, 5.95)]
    P.limb([(x, 5.9, z), (x, 6.5, z), (x, 7.15, z)], [.12, .10, .01], "gold", W, .03); [P.limb([(x, 5.95, z), (x + q * .34, 6.05, z), (x + q * .40, 6.45, z), (x + q * .36, 6.98, z)], [.10, .10, .085, .01], "gold", W, .04, cuts=3) for q in (1, -1)]; [P.limb([(x + q * .05, 5.6, z + .05), (x + q * .22, 5.0, z + .12), (x + q * .12, 4.5, z + .10)], [.10, .11, .015], "weed", W, .03, 0, .4) for q in (1, -1)]
    # a cloak of nets and weed
    P.part("cloak", .06, 1300)
    for k in range(9): x = (k - 4) * .27; l = 2.6 + .35 * (k % 2); P.limb([(x, 4.75 - abs(x) * .1, -.55), (x * 1.25, 3.5, -.88), (x * 1.5, 2.3, -1.05), (x * 1.6, 4.75 - l, -1.18)], [.20, .22, .22, .04], "weed" if k % 2 else "fin", [CHE, CL1, CL2, CL2], .10, 0, .30, 2)
    Y, Z = (lambda a: rot("y", a)), (lambda a: rot("z", a)); X = lambda a: rot("x", a)
    def sea(mv, tu, t, turns, lift=0.):      # the wave turns under him, the foam a little slower the other hand's way
        w = 2 * np.pi * t; tu[SWE] = Y(w * turns); tu[FOA] = Y(w * turns); mv[SWE] = V(0, lift, 0); mv[FOA] = V(0, lift - .06 + .05 * np.sin(2 * w), 0)
    def cloak(tu, w, blow, k=1.): tu[CL1] = X(blow * .6 + .05 * k * np.sin(w - .6)) @ Z(.04 * k * np.sin(w - .9)); tu[CL2] = X(blow + .10 * k * np.sin(w - 1.5)) @ Z(.07 * k * np.sin(w - 1.9))
    def body(tu, mv, low, fwd, lean, tw, hd, ra, rf, rh, la, lo, lf, lh):
        """Waist down / forward, lean, twist, head; right arm (swing, elbow, how far the trident tips forward from upright), left arm (swing, out, elbow, hand)."""
        mv[HIP] = V(0, low, fwd); tu[HIP] = X(lean * .45) @ Y(tw * .4); tu[CHE] = X(lean * .55) @ Y(tw * .6); tu[HEA] = X(hd) @ Y(-tw * .7)
        tu[11] = X(-ra); tu[12] = X(-rf); tu[13] = (tu[HIP] @ tu[CHE] @ tu[11] @ tu[12]).T @ Y(tw) @ X(rh)      # the shaft stands as told, whatever the arm does
        tu[8] = X(-la) @ Z(lo); tu[9] = X(-lf); tu[10] = X(-lh)
    def idle(t):
        w = 2 * np.pi * t; mv, tu = {}, {}; sea(mv, tu, t, 1); q = np.sin(w); body(tu, mv, .06 * np.sin(2 * w), 0, .02 + .025 * np.sin(2 * w - .4), .05 * q, .04 + .04 * np.sin(2 * w - .9), .02 + .03 * np.sin(2 * w - .3), .03, .02 * q, .06 + .07 * np.sin(w - .6), .05 + .04 * np.sin(2 * w - .8), .12 + .08 * np.sin(w - 1.1), .10 + .14 * np.sin(2 * w - 1.6)); tu[HEA] = tu[HEA] @ Y(.10 * np.sin(w - 1.2)); cloak(tu, 2 * w, .05); return mv, tu
    def walk(t):      # the wave carries him: he leans into it, trident levelled, the cloak streaming
        w = 2 * np.pi * t; mv, tu = {}, {}; sea(mv, tu, t, 1); body(tu, mv, .05 + .10 * np.sin(2 * w), .22, .20 + .03 * np.sin(2 * w), .04 * np.sin(w), -.14, .10 + .04 * np.sin(2 * w - .5), .14, .36 + .03 * np.sin(2 * w - .4), -.18 + .05 * np.sin(2 * w), .16, .26 + .06 * np.sin(2 * w - .8), .10); cloak(tu, 2 * w, .42, 1.4); return mv, tu
    def slash(t):     # the mast goes up and back, then comes down points first; lands at .45
        v = keys(t, [[0., 0, 0, .02, 0, .04, .02, .03, 0, .06, .05, .12, .10], [.27, .22, -.22, -.24, -.40, -.05, .55, .75, -.62, .55, .20, .30, .10], [.32, .24, -.24, -.26, -.44, -.06, .60, .80, -.68, .60, .20, .30, .10], [.45, -.16, .62, .50, .34, -.18, 1.05, .10, 1.62, -.50, .30, .50, .20], [.54, -.20, .66, .52, .34, -.16, 1.00, .10, 1.68, -.52, .30, .50, .20], [.68, -.12, .52, .42, .28, -.10, .85, .12, 1.45, -.40, .24, .40, .18], [1., 0, 0, .02, 0, .04, .02, .03, 0, .06, .05, .12, .10]])
        mv, tu = {}, {}; sea(mv, tu, t, 1, .0); body(tu, mv, *v); q = np.sin(np.pi * t); cloak(tu, 2 * np.pi * t * 2, .05 + .55 * q * (.3 + .7 * (t > .3)) if False else .05 + .45 * q * q); return mv, tu
    def hurt(t):
        k = np.sin(np.pi * min(t / .75, 1.)) * (1 - t * .3); mv, tu = {}, {}; sea(mv, tu, t, 0); body(tu, mv, -.05 * k, -.25 * k, .02 - .26 * k, .20 * k, .04 + .22 * k, .02 + .10 * k, .03, -.14 * k, .06 + .35 * k, .05 + .15 * k, .12 + .4 * k, .10); cloak(tu, 0, .05 - .12 * k); return mv, tu
    def cheer(t):     # the trident lifted to the sky, the other hand calling the water
        up, le, hd, la = keys(t, [[0, 0, .02, .04, .06], [.22, -.15, .14, .16, .0], [.48, 1., -.20, -.30, 1.], [.74, 1., -.22, -.33, 1.05], [1., 0, .02, .04, .06]]); mv, tu = {}, {}; sea(mv, tu, t, 1, 0.); k = max(up, 0); body(tu, mv, .22 * k, 0, le, 0, hd, .02 + 1.15 * k, .03 + .45 * k, -.06 * k, .06 + .9 * la, .05 + .45 * k, .12 + .5 * k, .1); cloak(tu, 4 * np.pi * t, .05 + .15 * k); return mv, tu
    def death(t):     # the sea lets go of him: the wave falls, the king folds over his trident and goes under
        low, fwd, lean, tw, hd, ra, rf, rh, la, lo, lf, sink = keys(t, [[0, 0, 0, .02, 0, .04, .02, .03, 0, .06, .05, .12, 0], [.16, .10, -.30, -.30, .25, -.30, .20, .30, -.25, .5, .4, .3, 0], [.36, -.25, .0, .10, .10, .25, .25, .20, .10, .1, .15, .3, -.25], [.62, -1.35, .35, .62, -.15, .50, .55, .10, .95, .35, .15, .2, -1.15], [.78, -2.25, .45, .95, -.25, .60, .60, .05, 1.62, .55, .20, .1, -1.95], [1., -2.55, .45, 1.10, -.28, .66, .55, .05, 1.72, .60, .22, .08, -2.35]])
        mv, tu = {}, {}; sea(mv, tu, t * .6, 1, sink); tu[SWE] = Y(2.6 * ease(t)); tu[FOA] = tu[SWE]; mv[FOA] = V(0, sink * .30, 0); body(tu, mv, low, fwd, lean, tw, hd, ra, rf, rh, la, lo, lf, .1); cloak(tu, 0, .05 - .5 * max(lean, 0) * .6); return mv, tu
    P.few = .42; return P, "hollow_tidelord/SK_HollowTidelord.glb", "HollowTidelord", B, [("idle", 4.0, idle), ("walk", 2.4, walk), ("slash", 2.0, slash), ("hurt", .7, hurt), ("cheer", 2.4, cheer), ("death", 2.8, death)], .12


if __name__ == "__main__":
    a = [x for x in sys.argv[1:] if not x.startswith("--")]; vw = None
    if "--view" in sys.argv: vw = sys.argv[sys.argv.index("--view") + 1]; a.remove(vw)
    dr = "--draft" in sys.argv
    for n in a:
        P, path, name, B, clip, soft = globals()[n](); P.at(); out = H + path if not dr else "/tmp/look50-orig/draft_" + n + ".glb"; print(n)
        r = build(P, out, B, clip, 512 if dr else 1024, name, 1.0, soft, None, 1.5 if dr else 1.); (picture(r, vw % n if vw and "%s" in vw else vw), poses(r, (vw % n if "%s" in vw else vw).replace(".jpg", "_poses.jpg")) if clip else None) if vw else None
