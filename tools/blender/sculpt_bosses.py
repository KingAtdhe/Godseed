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
    m("china", (.84, .82, .74), (.56, .62, .60), 1, .014, .45, .4); m("skin", (.38, .46, .45), (.17, .26, .29), 4, .030, .35, .5); m("scale", (.26, .37, .38), (.10, .17, .22), 5, .085, .52, .45); m("belly", (.52, .54, .48), (.30, .36, .37), 5, .035, .5, .5)
    m("coral", (.74, .34, .28), (.44, .17, .23), 6, .045, .20, .8); m("shell", (.70, .52, .45), (.40, .26, .29), 4, .02, .3, .4); m("fin", (.13, .32, .35), (.05, .15, .20), 9, .02, .3, .5); m("weed", (.21, .28, .13), (.08, .14, .09), 9, .03, .22, .85)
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


# =================================================================================================================== the Bone Bell
def bell():
    P = mats(Parts()); C = V(0, 0, -.35)
    legs = [((1.55, 2.75, .75), (3.35, 5.0, 2.0), (4.35, 2.45, 3.0), (4.65, 0, 3.55)), ((1.95, 2.75, -.55), (4.25, 5.35, -.5), (5.25, 2.5, -.45), (5.70, 0, -.35)), ((1.45, 2.75, -1.75), (3.2, 4.85, -3.0), (4.10, 2.35, -4.2), (4.35, 0, -4.85))]
    B = [("root", -1, (0, 2.75, -.5)), ("bell", 0, (0, 6.75, -.35)), ("tongue", 1, (0, 5.0, -.35))]; L = []
    for i, l in enumerate(legs):
        for s in (1, -1): n = len(B); q = [V(p[0] * s, p[1], p[2]) for p in l]; B += [("hip%d%s" % (i, "LR"[s < 0]), 0, tuple(q[0])), ("knee%d%s" % (i, "LR"[s < 0]), n, tuple(q[1])), ("claw%d%s" % (i, "LR"[s < 0]), n + 1, tuple(q[2]))]; L.append((n, q, i, s))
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
    P.part("light", .05, 500); P.at(C); [P.egg((s * .44, 4.62, .62), (.17, .13, .12), "glow", 1, .03) for s in (1, -1)]; P.limb([(0, 3.5, 0), (0, 4.1, 0)], [.70, .45], "ember", 1, .2)
    # teeth on the rim
    P.part("teeth", .035, 1300); P.at(C)
    for i in range(17): a = (i - 8) * .20; h = (.62 if abs(i - 8) in (3, 4) else .40) * (1. if i % 2 else .82); d = V(np.sin(a), 0, np.cos(a)); P.limb([d * 1.76 + V(0, 3.40, 0), d * 1.80 + V(0, 3.40 - h * .6, 0), d * 1.72 + V(0, 3.40 - h, 0)], [.105, .085, .012], "tooth", 1, .015)
    P.part("tongue", .06, 420); P.at(C); P.limb([(0, 5.0, 0), (0, 2.95, 0)], [.10, .13], "iron", 2, .05); P.egg((0, 2.62, 0), (.40, .44, .40), "bronze", 2, .08); P.ring((0, 2.62, 0), .40, .05, "ember", 2, .03, 0, X)
    # crown and horns
    P.part("crown", .05, 1700); P.at(C); P.ring((0, 6.42, 0), .66, .10, "gold", 1, .05, 0, X); P.ring((0, 7.05, 0), .24, .085, "iron", 1, .05)
    for i in range(9): a = i * 2 * np.pi / 9; d = V(np.sin(a), 0, np.cos(a)); P.limb([d * .64 + V(0, 6.45, 0), d * .74 + V(0, 6.85, 0), d * .70 + V(0, 7.25 + .22 * (i % 2 == 0), 0)], [.09, .07, .012], "gold", 1, .03)
    for s in (1, -1): P.limb([(s * .62, 5.95, .0), (s * 1.55, 6.55, -.15), (s * 2.35, 6.45, .25), (s * 2.65, 5.70, .85), (s * 2.35, 5.05, 1.35)], [.40, .36, .28, .17, .02], "bone2", 1, .10, cuts=4); [P.ring((0, 0, 0), .33 - .045 * k, .05, "gold", 1, .03, 0, np.eye(3)) if False else None for k in range(2)]
    # the frame that carries it: spine, ribs, hips
    P.part("ribs", .06, 4200); P.at(); P.limb([(0, 2.75, -2.05), (0, 4.4, -2.75), (0, 6.0, -2.45), (0, 7.15, -1.35), (0, 7.45, -.45)], [.30, .28, .26, .22, .14], "bone2", 0, .08, cuts=3)
    for t in np.linspace(.03, .97, 12): q = [V(0, 2.75, -2.05), V(0, 4.4, -2.75), V(0, 6.0, -2.45), V(0, 7.15, -1.35), V(0, 7.45, -.45)]; k = min(int(t * 4), 3); f = t * 4 - k; c = q[k] * (1 - f) + q[k + 1] * f; d = norm(q[k + 1] - q[k]); up = V(0, d[2], -d[1]); up = -up if up[2] > 0 else up; P.limb([c, c + up * .42, c + up * .72], [.20, .12, .03], "bone", 0, .05); P.egg(c, (.36, .16, .28), "bone", 0, .05, 0, look(d, (1, 0, 0)))
    for i, (y, w) in enumerate(((3.35, 1.95), (4.05, 2.20), (4.80, 2.28), (5.50, 2.10), (6.10, 1.75))):
        for s in (1, -1): P.limb([(s * .18, y + .15, -2.55 + .10 * i), (s * w * .72, y + .34, -2.05), (s * w, y + .05, -.75), (s * w * .97, y - .38, .32), (s * w * .74, y - .72, 1.02)], [.17, .19, .17, .14, .05], "bone", 0, .05, cuts=3)
    P.ring((0, 2.75, -.5), 1.62, .26, "bone2", 0, .12, 0, X); [P.egg((x, 2.75, z), (.42, .34, .42), "bone2", 0, .1) for x, z in ((1.55, .75), (-1.55, .75), (1.95, -.55), (-1.95, -.55), (1.45, -1.75), (-1.45, -1.75))]
    for i in range(14):      # rags of the shrouds
        a = i * 2 * np.pi / 14 + .2; d = V(np.sin(a), 0, np.cos(a)); h = 1.0 + .5 * ((i * 7) % 5) / 4
        if abs(d[0]) < .75 and d[2] > 0: continue
        P.limb([V(0, 2.62, -.5) + d * 1.62, V(0, 2.62 - h * .55, -.5) + d * 1.78, V(0, 2.62 - h, -.5) + d * 1.66], [.26, .22, .05], "weed", 0, .05, 0, .25, up=tuple(d))
    # legs: long bones bound with bronze, a small skull on every knee, scythes for feet
    for n, q, i, s in L:
        P.part("leg%d%d" % (i, s), .06, 1250); h, k, a, t = q; P.at(); femur(P, h, k, .23, n); femur(P, k, a, .20, n + 1); d = norm(a - k); [P.ring(a - d * o, .235, .07, "bronze", n + 1, .03, 0, look(d)) for o in (.35, .55)]
        o = norm(V(t[0] - a[0], 0, t[2] - a[2])); m = (a + t) / 2 + o * .42; P.limb([a + V(0, .25, 0), a + o * .22 - V(0, .35, 0), m + V(0, .15, 0), t], [.27, .30, .20, .012], "bronze", n + 2, .06, 0, .55, 3, tuple(np.cross(o, V(0, 1, 0)))); P.egg(a, (.30, .26, .30), "bronze", n + 2, .06)
        f = norm(V(k[0], 0, k[2] * .6 + 1.2)); skull(P, k + f * .16 + V(0, .10, 0), look(f + V(0, -.12, 0)), .86, n + 1, simple=True); P.at()

    def clip(t):
        mv, tu = {}, {}; w = 2 * np.pi * t; body = V(.07 * np.sin(w), .06 * np.cos(2 * w), 0); mv[0] = body; Rb = rot("z", .025 * np.sin(w)) @ rot("x", .02 * np.sin(2 * w)); tu[0] = Rb
        tu[1] = rot("z", -.13 * np.sin(w - .5)) @ rot("x", .035 * np.sin(2 * w)); tu[2] = rot("z", .30 * np.sin(w - 1.5)); duty = .64; S = 1.15; r0 = V(*B[0][2])
        for n, q, i, s in L:
            ph = (t + (0 if (i + (s > 0)) % 2 else .5)) % 1.; h, k, a, f = q; off = V(0, 0, S / 2 - S * ph / duty) if ph < duty else V(0, .85 * np.sin(np.pi * (ph - duty) / (1 - duty)) ** .8, -S / 2 + S * (.5 - .5 * np.cos(np.pi * (ph - duty) / (1 - duty))))
            hh = r0 + body + Rb @ (h - r0); a2 = a + off; k2 = ik(hh, a2, k + body, np.linalg.norm(k - h), np.linalg.norm(a - k)); R1 = turn(k - h, k2 - hh); R2 = turn(a - k, a2 - k2); tu[n] = Rb.T @ R1; tu[n + 1] = R1.T @ R2; tu[n + 2] = R2.T
        return mv, tu
    P.few = .62; return P, "behemoth_bonebell/SK_BehemothBoneBell.glb", "BehemothBoneBell", B, ("walk", 2.54, clip), .10


# ============================================================================================================= the Drowned Choir
def choir():
    P = mats(Parts()); S = [V(*p) for p in ((5.2, 2.5, -6.2), (3.9, 1.0, -5.3), (1.0, .95, -5.5), (-2.4, 1.1, -4.3), (-3.9, 1.2, -1.6), (-2.6, 1.3, 1.2), (.3, 1.35, 2.3), (2.9, 1.4, 1.2), (3.0, 2.2, -1.0), (1.3, 3.7, -2.1), (.05, 5.3, -1.6), (0, 6.6, -.35))]; R = [.10, .50, .85, 1.10, 1.25, 1.32, 1.34, 1.32, 1.24, 1.12, 1.00, .95]
    B = [("root", -1, (0, 1.2, 0))] + [("coil%d" % i, 0, tuple(S[i])) for i in range(1, 9)]; n0 = len(B); B += [("neck1", 8, tuple(S[9])), ("neck2", n0, tuple(S[10])), ("head", n0 + 1, tuple(S[11]))]; bo = [1, 1, 2, 3, 4, 5, 6, 7, 8, n0, n0 + 1, n0 + 2]; HD = n0 + 2
    P.part("body", .085, 3600); P.limb(S, R, "scale", bo, .15, cuts=5, up=(0, 1, 0))
    q = lambda i, f=0.: S[i] * (1 - f) + S[min(i + 1, 11)] * f
    # a softer belly down the front of the neck
    P.limb([S[8] + V(.1, .0, .75), S[9] + V(0, -.25, .62), S[10] + V(0, -.1, .60), S[11] + V(0, -.35, .45)], [.55, .72, .70, .55], "belly", [8, n0, n0 + 1, n0 + 2], .25, cuts=3)
    # the sail along his back
    P.part("sail", .055, 2200)
    for i in range(1, 11):
        for f in (0, .5):
            if i == 10 and f: continue
            c = q(i, f); d = norm(S[min(i + 1, 11)] - S[max(i - 1, 0)]); r = R[i] * (1 - f) + R[min(i + 1, 11)] * f; back = norm(V(0, 1, 0) - d * d[1]) if i < 8 else norm(V(.15, .25, -1) - d * (V(.15, .25, -1) @ d)); h = r * (.95 + .5 * np.sin(i * .9)) * (1.15 if f == 0 else .75); P.limb([c + back * r * .80, c + back * (r + h * .55) - d * h * .22, c + back * (r + h) - d * h * .62], [.20, .13, .015], "fin", bo[i], .16, 0, .45, 2, tuple(np.cross(d, back))); nx = q(i, f + .5) if f == 0 else S[min(i + 1, 11)]; P.limb([c + back * (r + h * .12) , nx + back * (r + h * .10)], [.30, .30], "fin", bo[i], .16, 0, .16, 1, tuple(np.cross(d, back)))
    for a, l in ((.9, 2.2), (.35, 2.6), (-.25, 2.3), (-.8, 1.7)): d = norm(V(.75, np.sin(a) * 1.1 + .35, -.65)); P.limb([S[0], S[0] + d * l * .5, S[0] + d * l + V(0, .3, 0)], [.24, .22, .015], "fin", 1, .22, 0, .22, 2, (.5, 0, .6))
    # the shell of coral behind the great face
    P.part("shell", .06, 2600); c = V(0, 6.2, -.55)
    for i in range(11):
        a = (i - 5) * .30; l = 3.05 - .55 * abs(i - 5) / 5; d = V(np.sin(a), np.cos(a), -.10); P.at(); P.limb([c + d * .55, c + d * l * .55 + V(0, 0, -.35), c + d * l * .86 + V(0, 0, -.18), c + d * l + V(0, 0, .10)], [.26, .34, .33, .20], "shell", HD, .10, 0, .42, 3, tuple(np.cross(d, V(0, 0, 1)) * 0 + V(0, 0, 1)))
    P.limb([c + V(-1.4, .7, -.35), c + V(0, 1.1, -.45), c + V(1.4, .7, -.35)], [.4, .5, .4], "shell", HD, .3, 0, .3)
    # coral: a crown of it, and growths down his neck and coils
    P.part("coral", .045, 3000)
    def bush(o, d, h, b, seed, w=.12, n=3):
        g = np.random.default_rng(seed); o, d = V(*o), norm(V(*d)); m = o + d * h * .45 + g.normal(size=3) * h * .06; P.limb([o, m], [w, w * .85], "coral", b, .05)
        for k in range(n):
            e = norm(d + g.normal(size=3) * .55); t = m + e * h * .38; P.limb([m, t], [w * .85, w * .62], "coral", b, .05); P.egg(t, w * .80, "coral", b, .04)
            for _ in range(2): f = norm(e + g.normal(size=3) * .6); u = t + f * h * .24; P.limb([t, u], [w * .6, w * .45], "coral", b, .04); P.egg(u, w * .58, "coral", b, .03)
    for x, y, h, sd in ((0, 8.0, 1.5, 1), (.62, 7.95, 1.45, 2), (-.62, 7.95, 1.45, 3), (1.15, 7.65, 1.2, 4), (-1.15, 7.65, 1.2, 5)): bush((x, y - .2, .25), (x * .55, 1, .10), h, HD, sd)
    for i, f, d, h, sd in ((9, .3, (1, .3, -.2), .8, 11), (7, .4, (1, .6, .3), .9, 12), (4, .5, (-1, .7, .1), 1.0, 13), (3, .2, (-.3, 1, -.6), .8, 14), (10, .1, (-1, .2, -.2), .7, 15)): d = norm(V(*d)); bush(q(i, f) + d * R[i] * .9, d, h, bo[i], sd, .10)
    # the great face
    P.part("face", .045, 3400); mask(P, V(0, 6.95, .55), rot("x", .14), 2.75, HD, "china", 1.15, .55)
    P.at(); 
    # weed for hair, both sides, and a beard of it under the chin
    P.part("weed", .06, 1500)
    for s in (1, -1):
        for k in range(4): x = s * (.92 + .17 * k); P.limb([(x * .80, 7.9 - .2 * k, .45 - .12 * k), (x * 1.18, 6.7, .55 - .15 * k), (x * 1.12, 5.5 - .25 * (k % 2), .70 - .12 * k), (x * .98, 4.6 - .45 * ((k * 2) % 3), .72 - .1 * k)], [.16, .20, .17, .03], "weed", [HD, HD, HD, n0 + 1], .06, 0, .45, 3)
    for k in range(5): x = (k - 2) * .22; P.limb([(x, 5.72, 1.0), (x * 1.2, 5.1, 1.05), (x * 1.1, 4.5 - .2 * (k % 2), .85)], [.12, .11, .02], "weed", [HD, HD, n0 + 1], .05, 0, .5, 2)
    # the choir, on tiers
    singers = [(9, .75, (-.75, .10, .8), 1.45), (9, .35, (.75, .15, .8), 1.40), (6, .0, (-.05, .30, 1), 2.05), (5, .42, (-.35, .52, 1), 1.55), (6, .52, (.42, .48, 1), 1.70), (7, .15, (.85, .30, .7), 1.75), (4, .92, (-.85, .28, .65), 1.80), (4, .35, (-1, .45, .20), 1.45), (7, .75, (1, .45, .10), 1.35), (3, .6, (-1, .55, -.25), 1.30)]
    P.part("choir", .042, 5200)
    for k, (i, f, d, sz) in enumerate(singers): r = R[i] * (1 - f) + R[min(i + 1, 11)] * f; d = norm(V(*d)); mask(P, q(i, f) + d * r * 1.0, look(d + V(0, .05, 0)) @ rot("z", .16 * np.sin(k * 2.3)), sz, bo[i], "china" if k % 2 == 0 else "skin", .85 + .35 * ((k * 5) % 3) / 2, .3 + .15 * (k % 3), "glow")
    P.at()

    def clip(t):
        w = 2 * np.pi * t; mv, tu = {}, {}
        for i in range(1, 9): d = norm(S[min(i + 1, 11)] - S[i - 1]); side = norm(np.cross(d, V(0, 1, 0))); a = w - i * .95; mv[i] = side * .20 * np.sin(a) + V(0, .09 * max(0, np.sin(a + .8)), 0) + d * .10 * np.cos(a)
        tu[n0] = rot("y", .09 * np.sin(w - .3)) @ rot("x", .05 * np.sin(w + .6)); tu[n0 + 1] = rot("y", .10 * np.sin(w - 1.1)) @ rot("z", .05 * np.sin(w - .4)); tu[HD] = rot("y", -.12 * np.sin(w - 1.5)) @ rot("x", .07 * np.sin(2 * w)) @ rot("z", -.05 * np.sin(w - .9)); return mv, tu
    P.few = .68; return P, "behemoth_drownedchoir/SK_BehemothDrownedChoir.glb", "BehemothDrownedChoir", B, ("march", 2.5, clip), .22


# ====================================================================================================================== Rotroot
def rotroot():
    P = mats(Parts()); g = np.random.default_rng(7)
    P.part("trunk", .07, 4200); P.limb([(0, 2.6, -.1), (0, 3.7, .0), (0, 5.0, .10), (0, 6.3, .15)], [.95, 1.18, 1.42, 1.30], "bark", 0, .3, cuts=2); P.limb([(-1.3, 5.9, 0), (0, 6.25, -.1), (1.3, 5.9, 0)], [.85, .95, .85], "bark", 0, .4); P.limb([(0, 6.3, .0), (0, 7.3, .05), (0, 8.0, -.05)], [1.10, 1.02, .72], "bark", 0, .3)
    for s in (1, -1):   # strands that wind round the body
        P.limb([(-1.0 + .35 * s, 2.6 + .4 * s, .55), (.1 + .35 * s, 3.05 + .5 * s, 1.02), (1.15, 3.9 + .55 * s, .72), (1.35, 5.0 + .4 * s, -.15)], [.24, .24, .24, .16], "bark2", 0, .10, cuts=4); P.limb([(s * 1.0, 2.8, -.3), (s * 1.35, 4.0, .2), (s * 1.25, 5.2, .65), (s * .75, 6.0, .95)], [.30, .26, .22, .16], "bark2", 0, .10, cuts=4)
    # the wound with its heart
    P.egg((0, 4.45, 1.15), (.56, .82, .80), "void", 0, .10, 1); P.part("heart", .06, 500); P.egg((0, 4.40, .78), (.40, .52, .34), "glow", 0, .1); P.egg((.12, 4.85, .72), (.22, .26, .22), "ember", 0, .12)
    P.part("bars", .045, 900); [P.limb([(x, 5.25, 1.15), (x * 1.5 + dx, 4.7, 1.36), (x * 1.2 - dx, 4.0, 1.34), (x * .7, 3.5, 1.08)], [.10, .075, .08, .11], "bark2", 0, .05, cuts=3) for x, dx in ((-.38, .08), (-.08, -.12), (.26, .10), (.48, -.05))]
    # the face: a mask of splintered wood, two units high
    P.part("face", .045, 4200); P.at((0, 7.05, 1.30), rot("x", .10), 1.62); b = 0
    P.egg((0, -.02, -.22), (.62, .74, .44), "bark2", b, .10); P.limb([(0, .30, .22), (0, .02, .40), (0, -.16, .43)], [.085, .115, .135], "bark2", b, .08)
    for s in (1, -1):
        P.limb([(s * .07, .235, .27), (s * .33, .36, .22), (s * .66, .58, -.02), (s * .88, .86, -.16)], [.115, .135, .10, .02], "bark", b, .06, cuts=2); P.limb([(s * .13, -.16, .30), (s * .38, -.06, .24), (s * .60, .10, .02)], [.075, .10, .07], "bark2", b, .07); P.limb([(s * .50, .0, .06), (s * .50, -.40, .06), (s * .28, -.76, .12)], [.12, .13, .09], "bark2", b, .08)
        P.egg((s * .30, .125, .28), (.185, .095, .26), "void", b, .035, 1, rot("z", s * .42)); P.egg((s * .30, .115, .10), (.13, .062, .08), "glow", b, .02, 0, rot("z", s * .42))
    P.egg((0, -.47, .24), (.40, .20, .34), "void", b, .05, 1); P.egg((0, -.47, .0), (.36, .17, .10), "ember", b, .02); P.limb([(-.34, -.62, .16), (0, -.76, .28), (.34, -.62, .16)], [.09, .12, .09], "bark2", b, .06)
    for i in range(9): x = (i - 4) * .088; P.limb([(x, -.27 + abs(x) * .08, .30 - x * x * .5), (x * .96, -.27 - (.20 if i % 2 else .13), .32 - x * x * .5)], [.045, .008], "tooth", b, .012); x *= .95; P.limb([(x, -.69 + abs(x) * .22, .28 - x * x * .5), (x, -.69 + (.12 if i % 2 else .20), .30 - x * x * .5)], [.042, .008], "tooth", b, .012)
    P.at(); P.part("beard", .05, 1700)
    for i in range(11): x = (i - 5) * .17; l = 1.35 - .10 * abs(i - 5) + .25 * (i % 2); P.limb([(x * 1.1, 6.0 + abs(x) * .4, 1.72 - abs(x) * .30), (x * 1.25 + .05 * np.sin(i * 2.), 6.0 - l * .5, 1.86 - abs(x) * .3), (x * 1.1 + .10 * np.cos(i * 3.), 6.0 - l, 1.72 - abs(x) * .3)], [.11, .085, .015], "moss" if i % 3 == 1 else "bark2", 0, .05, cuts=2)
    # a crown of dead boughs
    P.part("boughs", .05, 3300)
    def bough(o, d, l, r, depth, seed):
        h = np.random.default_rng(seed); o, d = V(*o), norm(V(*d)); m = o + d * l * .5 + h.normal(size=3) * l * .07; e = o + d * l + V(0, l * .12, 0); P.limb([o, m, e], [r, r * .78, r * .5], "bark", 0, .05)
        if depth: [bough(p, d * .75 + h.normal(size=3) * .55 + V(0, .35, 0), l * .62, r * .55, depth - 1, seed * 3 + k) for k, p in enumerate((m, e, e))]
    for s in (1, -1): bough((s * .55, 7.9, 0), (s * .95, .75, -.05), 1.35, .27, 2, 5 if s > 0 else 9); bough((s * .25, 8.1, -.1), (s * .30, 1, -.10), .95, .20, 1, 21 + s)
    for k in range(6): a = k * 1.05; P.limb([(np.cos(a) * .42, 7.8, .05 + np.sin(a) * .42), (np.cos(a) * .50, 8.35 + .25 * (k % 2), .05 + np.sin(a) * .50)], [.17, .012], "bark2", 0, .05)
    for s in (1, -1):
        # arms like fallen trunks, hands of root
        P.part("arm%d" % s, .06, 2700); A = [V(s * 1.35, 6.0, .0), V(s * 2.75, 6.30, .10), V(s * 3.95, 4.95, .45), V(s * 4.45, 3.35, .95), V(s * 4.55, 2.55, 1.20)]; P.limb(A, [.80, .74, .52, .56, .50], "bark", 0, .18, cuts=3)
        P.limb([A[0] + V(0, .5, .4), A[1] + V(0, .1, .62), A[2] + V(s * .45, .2, .2), A[3] + V(0, .3, -.5), A[4] + V(s * -.4, 0, .1)], [.22, .24, .22, .20, .10], "bark2", 0, .08, cuts=4)
        for k, (dx, dz) in enumerate(((.55, .15), (.28, .75), (-.18, .85), (-.62, .35))): h = A[4]; P.limb([h + V(s * dx * .45, -.10, dz * .45), h + V(s * dx * 1.35, -.85, dz * 1.15), h + V(s * dx * 1.45, -1.65, dz * 1.35), h + V(s * dx * .85, -2.40, dz * .95)], [.27, .22, .15, .015], "bark2", 0, .10, cuts=3)
        for (p, r, t) in ((A[1] + V(s * .1, .60, .25), .62, .1), (A[1] + V(s * -.45, .62, .35), .46, -.1), (A[1] + V(s * .62, .28, .42), .48, .25), (A[2] + V(s * .36, .42, .18), .44, .4), (A[3] + V(s * .45, .30, .05), .36, .3)): P.egg(p, (r, r * .16, r * .80), "fungus", 0, .03, 0, rot("z", -s * t) @ rot("x", .18)); P.egg(p - V(0, r * .16, 0), (r * .6, r * .16, r * .5), "fungus", 0, .05, 0, rot("z", -s * t))
        P.part("moss%d" % s, .05, 700)
        for k in range(8): f = .5 + k * .36; i = int(f); c = A[i] * (1 - f + i) + A[i + 1] * (f - i); l = .75 + .55 * ((k * 3) % 4) / 3; P.limb([c + V(0, -.35, .12), c + V(.05, -.45 - l * .5, .12), c + V(0, -.45 - l, .10)], [.15, .12, .015], "moss", 0, .05, 0, .5)
        # legs that are half a thicket
        P.part("leg%d" % s, .065, 2600); P.limb([(s * .55, 3.0, -.1), (s * 1.15, 1.9, .0), (s * 1.45, .75, .10), (s * 1.50, .15, .15)], [.82, .66, .66, .80], "bark", 0, .2, cuts=2)
        for k in range(8):
            a = k * .785 + .3 * s; d = V(np.cos(a), 0, np.sin(a)); l = 1.25 + .55 * ((k * 5) % 3) / 2; o = V(s * 1.48, .60, .12); cu = k % 3 == 0
            P.limb([o + d * .35 + V(0, .35, 0), o + d * l * .62 - V(0, .28, 0), o + d * l - V(0, .50, 0)] + ([o + d * (l + .35) - V(0, .10, 0), o + d * (l + .10) + V(0, .28, 0)] if cu else [o + d * (l + .55) - V(0, .62, 0)]), [.30, .24, .17] + ([.10, .015] if cu else [.02]), "bark2", 0, .10, cuts=3)
        P.floor()
    P.few = .60; P.at(); return P, "behemoth_rotroot/SM_BehemothRotroot.glb", "BehemothRotroot", None, None, .1


# ===================================================================================================================== the Tidelord
def tidelord():
    P = mats(Parts()); X = rot("x", np.pi / 2)
    # what he stands on: a wave that never breaks
    P.part("water", .055, 3000); P.limb([(0, .05, 0), (0, .9, 0), (0, 1.9, 0), (0, 2.6, .02)], [1.45, 1.05, .74, .66], "water", 0, .2)
    for k in range(6): a0 = k * 1.047; pts = [(np.sin(a0 + t * 2.3) * (1.62 - .98 * t ** .7), .10 + 2.45 * t, np.cos(a0 + t * 2.3) * (1.62 - .98 * t ** .7)) for t in np.linspace(0, 1, 7)]; P.limb(pts, [.34, .32, .28, .25, .22, .18, .10], "water", 0, .12, cuts=2)
    P.floor(); P.part("foam", .045, 2300)
    for k in range(9):
        a = k * .698 + .2; d = V(np.sin(a), 0, np.cos(a)); t = V(d[2], 0, -d[0]); r = 1.55 + .15 * (k % 2); h = .75 + .5 * ((k * 4) % 3) / 2; P.limb([d * (r - .25) + V(0, .1, 0) - t * .3, d * (r + .10) + V(0, h * .7, 0), d * (r + .38) + V(0, h, 0) + t * .18, d * (r + .60) + V(0, h * .78, 0) + t * .28], [.26, .20, .13, .03], "water", 0, .10, cuts=3); P.limb([d * (r + .10) + V(0, h * .92, 0), d * (r + .40) + V(0, h * 1.10, 0) + t * .18, d * (r + .64) + V(0, h * .80, 0) + t * .28], [.09, .11, .05], "foam", 0, .05, cuts=2)
        P.limb([d * (r + .18) - t * .5 + V(0, .06, 0), d * (r + .30) + V(0, .10, 0), d * (r + .18) + t * .5 + V(0, .06, 0)], [.10, .13, .10], "foam", 0, .08)
    # the body of a king: breastplate, belly of old steel, shoulders of shell
    P.part("body", .05, 3300); P.limb([(0, 2.45, 0), (0, 3.1, .02)], [.70, .80], "skin", 0, .15, up=(0, 0, 1)); P.egg((0, 4.10, .02), (1.18, .92, .76), "steel", 0, .12); P.egg((0, 3.30, .06), (.86, .52, .64), "steel", 0, .10); P.limb([(-1.05, 4.62, -.05), (0, 4.85, -.10), (1.05, 4.62, -.05)], [.46, .52, .46], "steel", 0, .20); P.limb([(0, 4.8, 0), (0, 5.35, .12)], [.40, .34], "skin", 0, .12)
    for s in (1, -1): P.egg((s * .46, 4.30, .52), (.50, .42, .26), "steel", 0, .10); P.limb([(s * .10, 3.60, .72), (s * .42, 3.42, .62), (s * .74, 3.44, .36)], [.05, .06, .04], "gold", 0, .03)
    P.ring((0, 2.78, .03), .80, .11, "gold", 0, .04, 0, X); P.egg((0, 2.78, .82), (.24, .24, .10), "gold", 0, .03); P.egg((0, 2.78, .90), (.11, .11, .06), "glow", 0, .01)
    for k in range(11): a = (k - 5) * .52; d = V(np.sin(a), 0, np.cos(a)); l = .85 + .3 * (k % 2); P.limb([d * .80 + V(0, 2.72, .02), d * .98 + V(0, 2.72 - l * .6, .02), d * .94 + V(0, 2.72 - l, .02)], [.20, .20, .03], "weed", 0, .04, 0, .3, 1, tuple(d))
    P.egg((0, 4.08, .74), (.20, .26, .12), "gold", 0, .04); P.egg((0, 4.08, .84), (.12, .17, .07), "glow", 0, .01)
    # the head
    P.part("head", .034, 3300); P.at((0, 5.90, .30), rot("x", .10), 1.55); b = 0; mt = "skin"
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
        # shells on his shoulders, arms of a drowned smith, great hands
        P.part("arm%d" % s, .05, 2300); A = [V(s * 1.22, 4.62, -.02), V(s * 2.10, 3.75, .10), V(s * 2.42, 2.80, .62), V(s * 2.45, 2.35, .86)] if s > 0 else [V(-1.22, 4.62, -.02), V(-2.15, 3.95, .10), V(-2.45, 3.55, .85), V(-2.50, 3.50, 1.10)]
        P.limb(A[:2], [.44, .37], "skin", 0, .12); P.egg((A[0] * .4 + A[1] * .6) + V(0, 0, .10), (.36, .42, .34), "skin", 0, .12); P.limb([A[1], A[2]], [.38, .27], "skin", 0, .10); d = norm(A[2] - A[1]); [P.ring(A[1] + (A[2] - A[1]) * f, .35 - .06 * f, .07, "gold", 0, .03, 0, look(d)) for f in (.45, .95)]; P.limb([A[1] + (A[2] - A[1]) * .5, A[1] + (A[2] - A[1]) * .9], [.38, .33], "steel", 0, .04)
        P.egg(A[3], (.30, .27, .30), "skin", 0, .10)
        if s > 0:
            for k, (dx, dz) in enumerate(((.24, .10), (.10, .30), (-.10, .32), (-.26, .16))): h = A[3]; P.limb([h + V(dx * .7, -.12, dz * .7), h + V(dx * 1.6, -.45, dz * 1.5), h + V(dx * 1.5, -.80, dz * 1.4), h + V(dx * .9, -1.08, dz * .9)], [.115, .10, .08, .012], "skin", 0, .04, cuts=2)
        else:
            for k in range(4): y = 3.68 - k * .13; P.limb([(-2.62, y, .98), (-2.60, y, 1.34), (-2.34, y, 1.36), (-2.26, y, 1.16)], [.085, .085, .08, .06], "skin", 0, .03, cuts=2)
        P.part("shell%d" % s, .042, 1500); c = V(s * 1.02, 4.72, -.02)
        for k in range(7): a = (k - 3) * .33; d = norm(V(s * (.95 - .05 * abs(k - 3)), .42 - .10 * abs(k - 3), np.sin(a) * 1.05)); P.limb([c + d * .10 + V(0, .10, 0), c + d * .52 + V(0, .16, 0), c + d * .92 - V(0, .08, 0)], [.15, .21, .13], "shell", 0, .06, 0, .55, 2, (0, 1, 0))
        for k in range(5): P.limb([c + V(s * (.25 + .22 * k), .30 - .06 * k, -.30 + .15 * k), c + V(s * (.36 + .30 * k), .72 - .10 * k, -.42 + .17 * k)], [.13, .06], "barn", 0, .05)
    # his spear was a ship's mast
    P.part("trident", .04, 1700); x, z = -2.45, 1.18; P.limb([(x, .25, z), (x, 6.0, z)], [.095, .085], "wood", 0, .02); [P.ring((x, y, z), .115, .045, "gold", 0, .02, 0, X) for y in (2.9, 4.2, 5.75, 5.95)]
    P.limb([(x, 5.9, z), (x, 6.5, z), (x, 7.15, z)], [.12, .10, .01], "gold", 0, .03); [P.limb([(x, 5.95, z), (x + q * .34, 6.05, z), (x + q * .40, 6.45, z), (x + q * .36, 6.98, z)], [.10, .10, .085, .01], "gold", 0, .04, cuts=3) for q in (1, -1)]; [P.limb([(x + q * .05, 5.6, z + .05), (x + q * .22, 5.0, z + .12), (x + q * .12, 4.5, z + .10)], [.10, .11, .015], "weed", 0, .03, 0, .4) for q in (1, -1)]
    # a cloak of nets and weed
    P.part("cloak", .06, 1300)
    for k in range(9): x = (k - 4) * .27; l = 2.6 + .35 * (k % 2); P.limb([(x, 4.75 - abs(x) * .1, -.55), (x * 1.25, 3.5, -.88), (x * 1.5, 2.3, -1.05), (x * 1.6, 4.75 - l, -1.18)], [.20, .22, .22, .04], "weed" if k % 2 else "fin", 0, .10, 0, .30, 2)
    P.few = .42; return P, "hollow_tidelord/SM_HollowTidelord.glb", "HollowTidelord", None, None, .1


if __name__ == "__main__":
    a = [x for x in sys.argv[1:] if not x.startswith("--")]; vw = None
    if "--view" in sys.argv: vw = sys.argv[sys.argv.index("--view") + 1]; a.remove(vw)
    dr = "--draft" in sys.argv
    for n in a:
        P, path, name, B, clip, soft = globals()[n](); P.at(); out = H + path if not dr else "/tmp/look50-orig/draft_" + n + ".glb"; print(n)
        r = build(P, out, B, clip, 512 if dr else 1024, name, 1.0, soft, None, 1.5 if dr else 1.); picture(r, vw % n if vw and "%s" in vw else vw) if vw else None
