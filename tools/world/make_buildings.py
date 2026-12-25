"""Every building of the city and every place on the world map, built from the kit (arch.py) after the pictures in
docs/reference (city_buildings, city_grand, city_walls, world_props): clean shapes, worn edges, real courses of tiles, props of the trade. One
shared texture (T_PropArray), light baked into the vertices, no pictures of their own.
  python tools/world/make_buildings.py <project or out folder> [name part ...]    writes SM_*.glb (and SM_*_far.glb for the map)
Front = local +Z, origin on the floor, metres (a storey 2.4)."""
import sys, os
import numpy as np
from meshkit import Mesh, rot, write_glb
import arch
from arch import *

PI = np.pi; WARM = (1.02, .93, .80); PLAS = (1.06, .99, .88); BRICK = (.92, .80, .70); ORANGE = (.98, .80, .70); BLUES = (.95, .98, 1.05); MARB = (.90, .875, .82); SHUT = (.62, .78, .72)
B = {}; far_ok = set()


def bld(name, dir_, world=False):
    def deco(f): B[(name, world)] = (f, dir_); return f
    return deco


def base(m, w, d, h=.35, at=(0, 0, 0), sl="stone", col=GREY, n=None):
    """A footing of cut stone under a wall line."""
    m.cb((w, h, d), at, sl, col, b=.07, tile=1.5, foot=.8); return m


def body(m, w, h, d, at, sl="plaster", col=PLAS, timber=None, q=True, tile=2.2, bays=(3, 3), sides="fbrl", brace=True, foot=.82, post=.19):
    """Walls (no lid). timber = colour of a frame laid over them, bays across x and z."""
    x, y, z = at; m.box((w, h, d), at, sl, col, tile=tile, foot=foot, skip="bt")
    if q and not arch.LOD:     # dressed corner stones
        n = max(2, int(h / .42))
        for sx in (1, -1):
            for sz in (1, -1):
                for k in range(n): a = .46 if (k + (sx > 0)) % 2 else .32; b = .78 - a; m.cb((a, h / n - .02, b), (x + sx * (w / 2 - a / 2 + .05), y + k * h / n, z + sz * (d / 2 - b / 2 + .05)), "ashlar", np.array(CREAM) * m.r.uniform(.90, 1.06), 0, .035, 1.7)
    if timber is not None:
        c = np.array(timber); o = .045
        def side(ax, s, L, nb):
            P = (lambda u, v, e=0.: V(x + u, y + v, z + s * (d / 2 + o + e))) if ax == "x" else (lambda u, v, e=0.: V(x + s * (w / 2 + o + e), y + v, z + u)); th = lambda a, b, ww: m.beam(a, b, ww, "beam", c * m.r.uniform(.92, 1.06), .10, tile=.9)
            for v in (.07, h - .09): m.beam(P(-L / 2 - .02, v, .02), P(L / 2 + .02, v, .02), post, "beam", c, .13, tile=.9)
            for k in range(nb + 1): u = -L / 2 + L * k / nb; m.beam(P(u, .1), P(u, h - .1), post if k in (0, nb) else .14, "beam", c * m.r.uniform(.92, 1.06), .11, tile=.9)
            if brace:
                for k in (0, nb - 1): u0, u1 = -L / 2 + L * (k + .08) / nb, -L / 2 + L * (k + .92) / nb; th(P(u0 if k else u1, h * .94), P(u1 if k else u0, .16), .11)
        if "f" in sides: side("x", 1, w, bays[0])
        if "b" in sides: side("x", -1, w, bays[0])
        if "r" in sides: side("z", 1, d, bays[1])
        if "l" in sides: side("z", -1, d, bays[1])
    return m


def chimney(m, at, h, w=.62, sl="stone", col=BRICK, pots=1):
    at = V(*at); m.cb((w, h, w), at, sl, col, b=.04, tile=1.1); m.cb((w * 1.3, .16, w * 1.3), at + [0, h, 0], sl, np.array(col) * .9, b=.04, tile=1.1, under=True)
    for k in range(pots): m.cyl(.13, .11, .32, at + [(k - (pots - 1) / 2) * .3, h + .15, 0], "roof", (.9, .8, .75), 7, cap="planks", capcol=(.1, .1, .1))
    return m


def dormer(m, at, ry, w=1.0, h=.8, sl="roof", col=RED, wall="plaster"):
    if arch.LOD: return m
    a = A(5); a.box((w, h, 1.3), (0, 0, -.5), wall, PLAS, tile=2.2, skip="btk"); a.roof(w, 1.5, .62, (0, h, -.55), 0, sl, col, .16, .34, wall=wall, seg=1, barge=.12); a.win((0, .14, .16), 0, .46, .52); m.put(a, at, ry); return m


# ================================================================================================= the city
@bld("Academy", "academy")
def academy(g):
    m = A(11); L = 8.8
    base(m, L + .5, 5.0, .45, (0, 0, -.6)); body(m, L, 3.5, 4.4, (0, .4, -.6), "ashlar", CREAM, tile=1.9); m.roof(4.4, L, 2.5, (0, 3.9, -.6), PI / 2, "slate", (1.05, 1.02, 1.0), .22, wall="ashlar", wcol=CREAM, trim=MARB, tsl="marble", barge=.24, finial=(.55,))
    for k in range(5):
        x = -3.3 + k * 1.65
        if k == 2: continue
        for z, r in ((1.6, 0), (-2.8, PI)): m.lancet((x, 1.15, z), r, .92, 2.35)
    for k in range(6):
        x = -4.1 + k * 1.64
        for z, s in ((1.66, 1), (-2.86, -1)):
            m.cb((.42, 2.5, .62), (x, 0, z + s * .16), "ashlar", CREAM, b=.05, tile=1.7); m.cb((.34, 1.1, .36), (x, 2.5, z + s * .06), "ashlar", CREAM, b=.05, tile=1.7)
            if g or s > 0: m.finial((x, 3.55, z + s * .06), .42, MARB, "marble")
    # the porch
    m.box((2.4, 3.9, 1.3), (0, 0, 2.0), "ashlar", CREAM, tile=1.9, skip="bt", foot=.8); m.roof(2.4, 1.6, 1.7, (0, 3.9, 1.95), 0, "slate", (1.05, 1.02, 1.0), .16, wall="ashlar", wcol=CREAM, trim=MARB, tsl="marble", seg=1, finial=(.6,), barge=.24); m.arch((0, .42, 2.66), 0, 1.25, 1.55, CREAM, key="gold"); m.stairs(2.3, 3, (0, 0, 3.75), 0, .15, .32); m.lancet((0, 3.55, 2.66), 0, .55, 1.15); m.hang((-.95, 3.7, 2.66), 0, .42, 1.7); m.hang((.95, 3.7, 2.66), 0, .42, 1.7)
    for x in (-3.0, 3.0): dormer(m, (x, 4.5, .55), 0, sl="slate", col=(1.05, 1.02, 1.0))
    # the observatory
    tx, tz = (3.9, 1.1) if not g else (4.4, .8); r = 1.55; H = 6.0 if not g else 7.0
    m.cyl(r * 1.15, r * 1.05, .6, (tx, 0, tz), "ashlar", GREY, 16, tile=1.7, cap=None); m.cyl(r, r * .97, H - .6, (tx, .6, tz), "ashlar", CREAM, 16, tile=1.9, cap=None); m.ring(r * .9, r * 1.12, H * .55, .22, (tx, 0, tz), "marble", MARB, 16); m.ring(.01, r * 1.18, H, .3, (tx, 0, tz), "marble", MARB, 16)
    for k in range(5): a = -.2 + k * .85; m.lancet((tx + np.cos(a) * r * .98, H * .62, tz + np.sin(a) * r * .98), PI / 2 - a, .6, 1.5)
    m.dome(r * 1.04, r * 1.0, (tx, H + .3, tz), "copper" if not g else "gold", WHITE if g else (1.5, .72, .42), 18, 6, 1.5, 8); m.finial((tx, H + .25 + r, tz), .5)
    M = rot("y", .7) @ rot("x", .9); m.cyl(.22, .30, 2.2, (tx + .3, H + .9, tz + .3), "gold", (.8, .72, .6), 10, M=M, foot=1, cap="iron")
    # the great armillary before the door
    at = V(-2.6, 0, 3.5); m.cb((.8, .5, .8), at, "marble", MARB); m.cyl(.1, .06, .55, at + [0, .5, 0], "gold", WHITE, 6, cap=None)
    for a, b in ((0, .4), (1.3, -.5), (.6, 1.57)):
        Mx = rot("y", a) @ rot("x", b)
        for k in range(14): u, v = k * PI / 7, (k + 1) * PI / 7; m.beam(at + [0, 1.6, 0] + Mx @ V(np.cos(u) * .62, 0, np.sin(u) * .62), at + [0, 1.6, 0] + Mx @ V(np.cos(v) * .62, 0, np.sin(v) * .62), .07, "gold")
    m.lump(at + [0, 1.6, 0], .24, "copper", (.8, 1, 1.2), 20)
    m.hedge((2.0, 3.4), (4.4, 3.4)); m.tree((-4.3, 0, 3.4), .95); m.tree((4.9, 0, 3.2), .8)
    if g:
        for s in (1, -1): m.tower(.85, 6.8, (s * 1.75, 0, 1.7), "ashlar", CREAM, 10, ("copper", (1.5, .72, .42), 1.6), win=2, bat=False)
        m.cb((11.2, .5, 7.6), (0, -.02, .4), "ashlar", GREY); m.hang((2.9, 3.7, 1.66), 0, .5, 1.9); m.hang((-2.9, 3.7, 1.66), 0, .5, 1.9)
    return m


def target(m, at, ry=0., s=1.):
    Q = m.frame(at, ry); R = rot("y", ry) @ rot("x", -PI / 2 + .16 + PI)
    m.bm(Q(-.45 * s, 0, -.35), Q(0, 1.7 * s, 0), .09); m.bm(Q(.45 * s, 0, -.35), Q(0, 1.7 * s, 0), .09); m.bm(Q(0, 0, -.8), Q(0, 1.4 * s, -.05), .08); c = Q(0, .95 * s, 0); n = rot("y", ry) @ V(0, .16, .987); u = rot("y", ry) @ V(1, 0, 0); v = np.cross(n, u)
    for k, (r, col) in enumerate(((.72, (.98, .92, .78)), (.56, (.92, .18, .12)), (.40, (.98, .92, .78)), (.24, (.92, .18, .12)), (.09, (1.3, 1.0, .3)))): o = c + n * (.10 + .018 * k); a = np.arange(14) * PI / 7; m.face([o + (u * np.cos(q) + v * np.sin(q)) * r * s for q in a], "hay" if k in (0, 2) else "cloth", col, tile=.9, n=n)
    a = np.arange(15) * PI / 7
    for k in range(14): p, q = u * np.cos(a[k]) + v * np.sin(a[k]), u * np.cos(a[k + 1]) + v * np.sin(a[k + 1]); m.face([c + q * .72 * s + n * .1, c + p * .72 * s + n * .1, c + p * .72 * s - n * .08, c + q * .72 * s - n * .08][::-1], "hay", (.95, .8, .6), tile=.9)
    for k in range(3): p = c + (u * m.r.normal() + v * m.r.normal()) * .2 * s; m.beam(p + n * .1, p + n * .75 + [0, .1, 0], .035, "beam", PINE); m.lump(p + n * .72 + [0, .1, 0], .06, "cloth", (1, .3, .25), 6)
    return m


@bld("ArcheryRange", "archeryrange")
def archery(g):
    m = A(12)
    m.box((10, .10, 7.0), (0, 0, 1.6), "leaf", (.70, .72, .50), tile=2.4); zf = 5.15
    for x in (-3.3, -1.1, 1.1, 3.3): m.box((.95, .03, 5.4), (x, .09, 1.9), "soil", (1.7, 1.45, 1.1), tile=1.6); m.box((1.7, .035, .9), (x, .09, 4.2), "soil", (1.55, 1.32, 1.0), tile=1.6)      # lanes worn to the marks
    for a, b in (((-5.1, -1.8), (-5.1, zf)), ((5.1, zf), (5.1, -1.8)), ((-5.1, zf), (-1.1, zf)), ((1.1, zf), (5.1, zf))): m.fence(a, b, 1.0)
    for x in (-1.1, 1.1): m.post((x, 0, zf), 1.7, .22); m.flag((x, 1.6, zf), 1.5, .7, .4)
    if not g:
        for x in (-4.2, -1.4, 1.4, 4.2):
            for z in (-4.4, -1.7): m.post((x, 0, z), 2.7, .28); m.braces(x, 2.65, z, (1, -1) if abs(x) < 2 else (-np.sign(x),))
        m.bm((-4.7, 2.75, -1.7), (4.7, 2.75, -1.7), .28); m.bm((-4.7, 2.75, -4.4), (4.7, 2.75, -4.4), .28); m.box((8.6, 2.6, .16), (0, 0, -4.4), "planks", (.95, .82, .68), tile=1.5, foot=.7); m.roof(3.4, 8.8, 1.6, (0, 2.8, -3.05), PI / 2, "roof", RED, .45, wall="planks", wcol=OAK, finial=(.45,)); m.hang((0, 3.95, -.95), 0, .9, 1.5)
        m.box((9.0, .18, 3.2), (0, 0, -3.0), "planks", (1.0, .86, .7), tile=1.5, foot=.8)
    else:
        base(m, 7.4, 4.4, .4, (1.0, 0, -3.6)); body(m, 7.0, 2.9, 4.0, (1.0, .35, -3.6), "ashlar", CREAM, tile=1.9); m.roof(4.0, 7.2, 2.3, (1.0, 3.2, -3.6), PI / 2, "roof", ORANGE, .4, wall="plaster", wcol=PLAS, finial=(.5,)); m.arch((1.0, .3, -1.56), 0, 1.5, 1.35, CREAM, key="gold")
        for x in (-1.3, 3.3): m.arch((x, 1.2, -1.58), 0, .8, .7, CREAM, fill="window", step=False); m.hang((x, 3.3, -1.5), 0, .5, 1.5)
        m.tower(1.35, 6.2, (-3.9, 0, -3.9), "ashlar", CREAM, 12, ("roof", ORANGE, 1.25)); m.flag((-3.9, 9.3, -3.9), 1.7, 1.0, .3); dormer(m, (-1.0, 3.8, -2.4), 0, .9, .7, col=ORANGE); dormer(m, (3.0, 3.8, -2.4), 0, .9, .7, col=ORANGE)
    # bows on their rack, arrows in barrels
    z = -4.2 if not g else -1.25
    for x in ((-2.8, -2.2, -1.6, -1.0, 1.0, 1.6, 2.2, 2.8) if not g else (-.6, -.2, 4.0, 4.4)):
        pts = [V(x + .30 * np.sin(t) - .1, .45 + (t / PI) * 1.7, z + .16) for t in np.linspace(0, PI, 6)]
        for p, q in zip(pts, pts[1:]): m.beam(p, q, .07, "beam", (1.1, .62, .36))
        m.beam(pts[0], pts[-1], .02, "cloth")
    for x, zz in ((-3.9, -1.2), (3.9, -1.2)):
        m.barrel((x, .1, zz), 1.0)
        for k in range(6): a = k; p = V(x + .14 * np.cos(a), .7, zz + .14 * np.sin(a)); m.beam(p, p + [.06 * np.cos(a), .72, .06 * np.sin(a)], .04, "beam", PINE); m.lump(p + [.06 * np.cos(a), .72, .06 * np.sin(a)], .06, "cloth", (1, .3, .25), 6)
    for i, x in enumerate((-3.3, -1.1, 1.1, 3.3)): target(m, (x, .1, 1.1 + .5 * (i % 2)), 0 if i % 2 else .12, 1.05)
    m.crate((4.4, .1, 3.9), .7, .3); m.lump((-4.3, .4, 4.2), .45, "hay", PINE, 14)
    return m


def dummy(m, at, ry=0.):
    if arch.LOD: return m
    Q = m.frame(at, ry); m.bm(Q(0, 0, 0), Q(0, 1.75, 0), .13); m.bm(Q(-.62, 1.22, 0), Q(.62, 1.22, 0), .12); m.lump(Q(0, 1.02, .02), .33, "hay", PINE, 14, (1, 1.35, .85)); m.lump(Q(0, 1.78, 0), .20, "hay", (1.05, .9, .7), 12); m.bm(Q(-.35, .85, 0), Q(.35, .95, 0), .08, (.8, .3, .24), sl="cloth"); return m


def shield(m, at, ry=0., r=.40, col=HOUSE):
    if arch.LOD: return m
    Q = m.frame(at, ry); a = np.arange(13) * PI / 6
    for k in range(12): m.face([Q(np.cos(a[k]) * r, np.sin(a[k]) * r, .03), Q(np.cos(a[k + 1]) * r, np.sin(a[k + 1]) * r, .03), Q(0, 0, .13)], "cloth", col if (k // 3) % 2 else (.95, .9, .8), tile=1, n=rot("y", ry) @ V(np.cos(a[k]) * .3, np.sin(a[k]) * .3, .95)); m.beam(Q(np.cos(a[k]) * r, np.sin(a[k]) * r, .03), Q(np.cos(a[k + 1]) * r, np.sin(a[k + 1]) * r, .03), .07, "iron")
    m.lump(Q(0, 0, .13), .09, "gold", WHITE, 10); return m


def rack(m, at, ry=0., n=6, w=2.2):
    if arch.LOD: return m
    Q = m.frame(at, ry)
    for s in (1, -1): m.bm(Q(s * w / 2, 0, 0), Q(s * w / 2, 1.3, 0), .13); m.bm(Q(s * w / 2, 0, .4), Q(s * w / 2, .8, 0), .1)
    for y in (.45, 1.15): m.bm(Q(-w / 2, y, .06), Q(w / 2, y, .06), .1)
    for k in range(n):
        x = (k + .5) / n * w * .92 - w * .46
        if k % 3 != 2: m.bm(Q(x, .05, .32), Q(x + .04, 2.0, .02), .05, PINE); m.cyl(.07, .0, .34, Q(x + .04, 1.98, .02), "iron", (1.3, 1.3, 1.4), 4, cap=None, foot=1)
        else: m.box((.09, .95, .03), Q(x, .35, .16), "iron", (1.35, 1.35, 1.45), ry); m.box((.30, .06, .07), Q(x, 1.28, .16), "gold", WHITE, ry)
    return m


@bld("Barracks", "barracks")
def barracks(g):
    m = A(13); W = 11.2; zc = -2.6
    base(m, W + .4, 4.2, .5, (0, 0, zc)); body(m, W, 2.7, 3.8, (0, .4, zc), "stone", STONE, tile=1.7); col = RED if not g else ORANGE
    if g: body(m, W * .72, 1.9, 3.7, (1.5, 3.1, zc), "plaster", PLAS, OAK, False, bays=(6, 2)); m.roof(3.8, W * .74, 2.0, (1.5, 4.95, zc), PI / 2, "roof", col, .4, wall="plaster", wcol=PLAS, trim=DARK, finial=(.5,))
    else: m.roof(3.8, W + .1, 2.15, (0, 3.1, zc), PI / 2, "roof", col, .38, wall="planks", wcol=DARK, trim=DARK)
    # the gate house in the middle
    if not g: m.box((2.7, 3.5, 1.1), (0, 0, -.35), "stone", STONE, tile=1.7, skip="bt", foot=.8); m.roof(2.7, 2.2, 1.5, (0, 3.5, -.7), 0, "roof", col, .25, wall="planks", wcol=OAK, trim=DARK, seg=1, finial=(.5,)); m.arch((0, .3, .2), 0, 1.35, 1.35, STONE, "stone", key="gold"); m.hang((-.98, 3.1, .22), 0, .40, 1.5); m.hang((.98, 3.1, .22), 0, .40, 1.5)
    else:
        m.tower(1.5, 6.6, (-4.5, 0, -1.7), "stone", STONE, 12, ("roof", col, 1.15)); m.flag((-4.5, 9.6, -1.7), 1.6, 1.0, .4); m.arch((1.2, .3, zc + 1.92), 0, 1.45, 1.35, STONE, key="gold")
        for x in (-1.0, 3.4): m.hang((x, 4.8, zc + 1.95), 0, .6, 2.1)
        for x in (.2, 2.4, 4.6): m.win((x, 3.65, zc + 1.88), 0, .6, .8, OAK, SHUT)
    for x in ((-4.4, -2.7, 2.7, 4.4) if not g else (-1.2, 3.2, 4.8)): m.win((x, 1.25, zc + 1.92), 0, .7, .85, DARK, (.62, .34, .26))
    if g: m.roof(1.6, 3.4, .9, (4.9, 2.4, .1), 0, "roof", col, .15, one=1, ridge=False, barge=0)
    m.box((11.2, .08, 5.6), (0, 0, 2.6), "soil", (1.55, 1.40, 1.18), tile=2.4)
    if not g:
        for a, b in (((-5.6, -.4), (-5.6, 5.4)), ((5.6, 5.4), (5.6, -.4)), ((-5.6, 5.4), (-1.2, 5.4)), ((1.2, 5.4), (5.6, 5.4))): m.fence(a, b, 1.05, DARK)
        for x in (-1.2, 1.2): m.post((x, 0, 5.4), 2.0, .26, DARK); m.brazier((x * 1.9, 0, 5.0), 1.0, .8)
    else:
        for (x0, z0), (x1, z1) in (((-5.6, -.2), (-5.6, 5.4)), ((5.6, -.2), (5.6, 5.4)), ((-5.6, 5.4), (-1.6, 5.4)), ((1.6, 5.4), (5.6, 5.4))):
            L = abs(x1 - x0) + abs(z1 - z0); al = x0 != x1; m.cb((L if al else .5, 1.1, .5 if al else L), ((x0 + x1) / 2, 0, (z0 + z1) / 2), "stone", STONE, tile=1.6); m.cb((L + .1 if al else .66, .18, .66 if al else L + .1), ((x0 + x1) / 2, 1.1, (z0 + z1) / 2), "ashlar", CREAM, tile=1.7)
        for x in (-1.6, 1.6): m.cb((.8, 2.4, .8), (x, 0, 5.4), "stone", STONE, tile=1.6); m.cb((1.0, .2, 1.0), (x, 2.4, 5.4), "ashlar", CREAM, tile=1.7); m.brazier((x, 2.6, 5.4), .1, .75, stem=False); m.hang((x, 2.2, 5.82), 0, .5, 1.3)
    for x, z in ((-3.4, 2.2), (-1.0, 3.2), (1.2, 1.9), (3.4, 3.4)): dummy(m, (x, .05, z), m.r.normal() * .5)
    rack(m, (4.2, 0, .1), 0, 7); rack(m, (-4.2 if not g else -2.2, 0, .1), 0, 6, 1.9)
    for k in range(3): shield(m, (-2.95 + k * .85 if not g else 2.4 + k * .85, 1.0 if not g else 2.5, .02 if not g else -.66), 0, .36)
    m.barrel((5.0, 0, 4.7)); m.crate((-5.0, 0, 4.6), .75, .3); m.crate((-4.9, .75, 4.6), .5, .8)
    return m


@bld("Embassy", "embassy")
def embassy(g):
    m = A(14); W = 9.0; D = 4.6; z = -2.2
    m.cb((11.4, .45, 10.2), (0, 0, .1), "flag", CREAM, tile=2., b=.08); y = .45
    body(m, W, 2.6, D, (0, y, z), "ashlar", CREAM, tile=1.9); m.cb((W + .3, .22, D + .3), (0, y + 2.6, z), "marble", MARB, tile=2.2, under=True); body(m, W - .1, 2.3, D - .1, (0, y + 2.8, z), "plaster", PLAS); m.cb((W + .5, .28, D + .5), (0, y + 5.1, z), "marble", MARB, tile=2.2, under=True)
    col = RED if not g else ORANGE; m.hip(D, W, 1.9, (0, y + 5.35, z), PI / 2, "roof", col, .25, finial=(.5,))
    for x in (-3.6, -2.3, 2.3, 3.6):
        m.win((x, y + .85, z + D / 2 + .02), 0, .72, 1.25, MARB, None, True, "marble"); m.win((x, y + 3.35, z + D / 2 - .03), 0, .72, 1.15, MARB, SHUT, True, "marble")
        m.win((x, y + .85, z - D / 2 - .02), PI, .72, 1.25, MARB, None, True, "marble"); m.win((x, y + 3.35, z - D / 2 + .03), PI, .72, 1.15, MARB, SHUT, True, "marble")
    for s in (1, -1):
        for zz in (z - 1.1, z + 1.1): m.win((s * (W / 2 + .02), y + .85, zz), s * PI / 2, .72, 1.25, MARB, None, True, "marble"); m.win((s * (W / 2 - .03), y + 3.35, zz), s * PI / 2, .72, 1.15, MARB, SHUT, True, "marble")
        dormer(m, (s * 2.6, y + 5.75, z + 1.5), 0, .9, .7, col=col); chimney(m, (s * 3.3, y + 5.6, z - .5), 1.7, .55, "ashlar", CREAM)
    # portico
    zp = z + D / 2 + 1.3; m.cb((4.0, .3, 2.9), (0, y, zp - .6), "marble", MARB, tile=2.2)
    for x in (-1.6, -.62, .62, 1.6): m.column((x, y + .3, zp + .35), 4.3, .21, "marble", MARB)
    m.cb((4.1, .42, 2.4), (0, y + 4.6, zp - .4), "marble", MARB, tile=2.2, under=True); m.roof(4.1, 2.5, 1.15, (0, y + 5.0, zp - .4), 0, "roof", col, .12, wall="marble", wcol=MARB, trim=MARB, tsl="marble", barge=.2, seg=1, finial=(.5,)); m.box((3.3, .42, .06), (0, y + 4.66, zp + .8), "frieze", WHITE, tile=.42 / 1.0); shield(m, (0, y + 5.42, zp + .88), 0, .36); m.arch((0, y + .3, z + D / 2 + .05), 0, 1.3, 1.6, MARB, "marble", key="gold"); m.win((0, y + 3.3, z + D / 2), 0, 1.1, 1.3, MARB, None, True, "marble"); m.stairs(3.2, 3, (0, y, zp + 1.75), 0, .1, .3, "marble", MARB)
    # the garden court
    m.stairs(2.6, 3, (0, -.02, 6.05), 0, .15, .32, "marble", MARB)
    for s in (1, -1):
        for a, b in (((s * 1.6, 5.0), (s * 5.4, 5.0)), ((s * 5.4, 5.0), (s * 5.4, .3))):
            q = V((a[0] + b[0]) / 2, y, (a[1] + b[1]) / 2); L = abs(a[0] - b[0]) + abs(a[1] - b[1]); al = a[0] != b[0]; m.cb((L if al else .3, .62, .3 if al else L), q, "marble", MARB, tile=2.2); m.cb((L + .1 if al else .44, .12, .44 if al else L + .1), q + [0, .62, 0], "marble", MARB, tile=2.2)
        for p in ((1.6, 5.0), (5.4, 5.0), (5.4, .3)): m.cb((.55, .95, .55), (s * p[0], y, p[1]), "marble", MARB, tile=2.); m.lump((s * p[0], y + 1.2, p[1]), .30, "leaf", (.5, .8, .36), 12)
        m.hedge((s * 2.4, 4.3), (s * 4.7, 4.3), .5 + y, .5); m.hedge((s * 4.7, 3.7), (s * 4.7, 1.2), .5 + y, .5); m.tree((s * 2.3, y, 1.0), 1.15); m.tree((s * 4.9, y, .4), 1.0); m.flag((s * 1.6, y + .95, 5.0), 3.2, 1.2, .3); m.bed((s * 3.3, y, 3.2), 1.9, .7, "mix")
    c = V(0, y, 3.25); m.ring(.95, 1.25, 0, .42, c, "marble", MARB, 16, 2.); m.cyl(.95, .95, .02, c + [0, .28, 0], "plaster", (.16, .42, .52), 16, cap="plaster", capcol=(.20, .52, .62)); m.cyl(.20, .13, .8, c, "marble", MARB, 8, cap=None); m.cyl(.18, .55, .18, c + [0, .8, 0], "marble", MARB, 10, cap="plaster", capcol=(.20, .52, .62)); m.cyl(.09, .05, .4, c + [0, .95, 0], "marble", MARB, 6, cap=None); m.lump(c + [0, 1.42, 0], .16, "cloth", (.8, 1.1, 1.3), 10)
    if g:
        m.cyl(1.5, 1.5, 1.2, (0, y + 6.3, z), "marble", MARB, 14, cap=None, tile=2.2); m.ring(.01, 1.7, y + 7.4, .2, (0, 0, z), "marble", MARB, 14); m.dome(1.55, 1.5, (0, y + 7.6, z), "gold", WHITE, 16, 6, 1.5, 8); m.finial((0, y + 9.0, z), .7)
        for s in (1, -1): m.tower(.95, 6.6, (s * 4.6, y, z + 1.9), "ashlar", CREAM, 10, ("roof", col, 1.35), win=2, bat=False); m.hang((s * 2.95, y + 5.0, z + D / 2 + .02), 0, .5, 1.9)
    return m


def sails_static(m, at, ry, L=2.6):
    Q = m.frame(at, ry)
    for k in range(4):
        a = k * PI / 2 + .5; d = V(np.cos(a), np.sin(a), 0); s = V(-d[1], d[0], 0); P = lambda v: Q(*v); m.beam(P(d * .1), P(d * L), .11, col=DARK, sl="beam"); q = [d * .5 + s * .05, d * L * .97 + s * .05, d * L * .97 + s * .66, d * .5 + s * .52]
        for o, qq in ((.05, q), (.04, q[::-1])): m.face([P(p + [0, 0, o]) for p in qq], "cloth", (1.02, .94, .80, .62), tile=1.2)
        for t in np.linspace(.5, L * .97, 5): m.beam(P(d * t + [0, 0, .07]), P(d * t + s * .62 + [0, 0, .07]), .05, "beam", OAK)
    return m


@bld("Farm", "farm")
def farm(g):
    m = A(15); col = RED if not g else ORANGE
    hx, hz = (-2.2, -2.6)
    base(m, 5.0, 4.2, .55, (hx, 0, hz)); body(m, 4.7, 2.3, 3.8, (hx, .45, hz), "plaster", PLAS, OAK, False, bays=(3, 3)); m.roof(3.9, 4.9, 2.7, (hx, 2.75, hz), PI / 2, "roof", col, .5, wall="plaster", wcol=PLAS, finial=None); chimney(m, (hx - 1.5, 3.6, hz - .5), 2.6)
    dormer(m, (hx + .9, 3.35, hz + 1.1), 0, 1.0, .8, col=col); dormer(m, (hx - 1.0, 3.35, hz + 1.1), 0, 1.0, .8, col=col); m.arch((hx + .1, .4, hz + 1.95), 0, .95, 1.25, STONE, "stone"); m.roof(1.7, 1.2, .55, (hx + .1, 2.15, hz + 2.4), 0, "roof", col, .12, seg=1, barge=.12)
    for x in (-.75, .95): m.post((hx + .1 + x * .8 / .85 * .85, .1, hz + 3.0), 2.0, .13)
    for x in (-1.6, 1.6): m.win((hx + x, 1.25, hz + 1.95), 0, .72, .8, OAK, SHUT, box=True)
    for zz in (-.9, .9): m.win((hx + 2.4, 1.25, hz + zz), PI / 2, .7, .8, OAK, SHUT, box=True); m.win((hx - 2.4, 1.25, hz + zz), -PI / 2, .7, .8, OAK, SHUT)
    # the mill
    mx, mz = 2.9, -3.2; r = 1.45 if not g else 1.7; H = 4.6 if not g else 5.4
    m.cyl(r * 1.18, r * 1.08, .9, (mx, 0, mz), "stone", STONE, 12, tile=1.5, cap=None, foot=.7); m.cyl(r * 1.05, r * .74, H - .9, (mx, .9, mz), "plaster", PLAS, 12, tile=2.4, cap=None, foot=.9); m.ring(r * .6, r * 1.0, H - .25, .16, (mx, 0, mz), "planks", OAK, 12); m.rcone(r * 1.02, r * 1.15, (mx, H - .1, mz), "roof", col, 12, finial=(.45,)); m.arch((mx, .1, mz + r * 1.02), 0, .8, 1.1, STONE, "stone", d=.25); m.win((mx + .1, 2.6, mz + r * .92), 0, .5, .6); m.bm((mx, H + .25, mz), (mx, H + .35, mz + r * 1.35), .22, DARK); sails_static(m, (mx, H + .35, mz + r * 1.36), 0, 2.5 if not g else 3.0)
    # beds and corn
    for x, z, w, d, k in ((-3.6, 1.7, 2.9, 1.5, "green"), (-3.6, 3.9, 2.9, 1.6, "mix"), (3.2, 1.1, 3.6, 1.9, "wheat"), (3.2, 3.9, 3.6, 2.2, "wheat")): m.bed((x, 0, z), w, d, k)
    for a, b in (((-5.6, .5), (-5.6, 5.5)), ((-5.6, 5.5), (-.9, 5.5)), ((.9, 5.5), (5.6, 5.5)), ((5.6, 5.5), (5.6, -.4))): m.fence(a, b, .85)
    m.well_ = None; w = V(.1, 0, 1.4); m.ring(.55, .8, 0, .7, w, "stone", STONE, 12, 1.2); m.cyl(.56, .56, .01, w + [0, .45, 0], "plaster", (.16, .42, .52), 10, cap="plaster", capcol=(.20, .52, .62))
    for s in (1, -1): m.post(w + [s * .75, 0, 0], 1.9, .12, OAK, False)
    m.bm(w + [-.8, 1.5, 0], w + [.8, 1.5, 0], .11, DARK); m.roof(1.4, 1.5, .6, w + [0, 1.85, 0], PI / 2, "roof", col, .15, seg=1, barge=.1); m.barrel(w + [.05, .95, 0], .4)
    for x, z in ((5.0, -1.6), (4.9, -.6)): m.lump((x, .5, z), .62, "hay", (1.08, .95, .72), 16, (1, 1.05, 1), 1.1)
    m.barrel((hx + 2.9, 0, hz + 1.5)); m.crate((hx + 3.0, 0, hz + .6), .6); m.sacks((hx - 2.0, 0, hz + 2.4), 4)
    if g:
        bx, bz = -4.2, 0; m.tree((5.2, 0, -5.2), 1.3, "oak"); m.tree((-5.3, 0, -5.2), 1.3, "oak"); m.hang((hx + .1, 4.9, hz + 2.45), 0, .5, 1.3, pole=False); m.flag((mx, H + 1.6, mz), 1.6, .9, .4)
        for k in range(4): m.lump((-5.2 + k * .5, .25 + (.4 if k in (1, 2) else 0), .1), .22, "plaster", (1.3, .62, .15), 12, (1, .8, 1))
    return m


def anvil(m, at, ry=0., s=1.):
    if arch.LOD and s < 1.5: return m
    Q = m.frame(at, ry); m.cyl(.32 * s, .28 * s, .5 * s, V(*at), "bark", WHITE, 8, foot=.8); m.cb((.34 * s, .16 * s, .26 * s), Q(0, .5 * s, 0), "iron", (1.1, 1.1, 1.2), ry, .02); m.cb((.78 * s, .18 * s, .30 * s), Q(.04 * s, .66 * s, 0), "iron", (1.35, 1.35, 1.45), ry, .03, under=True); return m


@bld("Forge", "forge")
def forge(g):
    m = A(16); col = RED if not g else ORANGE; W, D = (7.0, 6.6) if not g else (7.6, 7.0); z = -1.4; zf = z + D / 2
    m.cb((W + 1.6, .26, D + 2.6), (0, 0, z + .7), "ashlar", GREY, tile=2.0)
    for s in (1, -1): m.box((.5, 2.7, D - 2.2), (s * (W / 2 - .25), .2, z - .8), "stone", STONE, tile=1.6, skip="b", foot=.7); m.cb((.85, 1.3, .85), (s * (W / 2 - .3), .2, zf - .4), "stone", STONE, tile=1.4); m.post((s * (W / 2 - .3), 1.5, zf - .4), 1.6, .38, OAK, False); m.bm((s * (W / 2 - .3), 3.05, zf + .1), (s * (W / 2 - .3), 3.05, z - D / 2), .36)
    m.box((W, 2.8, .5), (0, .2, z - D / 2 + .25), "stone", STONE, tile=1.6, skip="b"); h = 2.7
    for zz in (zf - .35, z + .4): m.bm((-W / 2, 3.1, zz), (W / 2, 3.1, zz), .34, DARK); m.bm((0, 3.1, zz), (0, 3.0 + h, zz), .24); [m.bm((s * W / 2, 3.1, zz), (0, 3.05 + h, zz), .26) for s in (1, -1)]; [m.bm((s * W / 4, 3.1, zz), (s * W / 4, 3.1 + h / 2, zz), .18) for s in (1, -1)]
    m.roof(W, D, h, (0, 3.2, z), 0, "slate", (.92, .88, .88) if not g else (1.1, 1.05, 1.0), .55, trim=DARK, finial=(.55,), seg=3)
    zz = z - 1.4; m.cb((3.0, 1.0, 2.2), (0, .25, zz), "stone", STONE, tile=1.4); m.cb((2.3, .16, 1.5), (0, 1.2, zz + .2), "magma", (1.5, 1.2, .9, .5)); m.arch((0, 1.3, zz - .8), 0, 1.7, .5, STONE, "stone", "fire", step=False); m.cyl(1.5, .55, 1.3, (0, 2.6, zz - .1), "iron", (.8, .72, .66), 8, cap=None)
    for k in range(6): m.flame((-.85 + k * .34, 1.32, zz + .3 + .22 * (k % 2)), .55 + .18 * (k % 3))
    for s in ((1,) if not g else (1, -1)):
        cx = s * (W / 2 + .15); cz = z - 1.5; m.cb((1.35, 5.0, 1.5), (cx, 0, cz), "stone", GREY, tile=1.4); m.cb((1.0, 2.4 if s > 0 else 1.6, 1.1), (cx, 5.0, cz), "stone", GREY, tile=1.4); m.cb((1.35, .26, 1.45), (cx, 7.4 if s > 0 else 6.6, cz), "stone", STONE, tile=1.4, under=True); m.cb((.7, .1, .7), (cx, 7.64 if s > 0 else 6.84, cz), "magma", (.9, .7, .5, .5))
    anvil(m, (-.7, .26, zf - .6), .2, 1.25); anvil(m, (1.9, .26, zf + .7), -.4, 1.0); m.barrel((-2.4, .26, zf + .5), 1.2); m.cyl(.3, .3, .02, (-2.4, 1.22, zf + .5), "plaster", (.16, .42, .52), 9, cap="plaster", capcol=(.20, .52, .62))
    rack(m, (3.0, .25, zf + 1.4), -.3, 6, 1.9); m.wheel((-W / 2 - .1, .85, zf + 1.0), .58, .5, .22, GREY, 0, 12, .75); m.bm((-W / 2 - .5, .0, zf + 1.0), (-W / 2 - .4, .9, zf + .9), .12); m.rockpile((-3.0, .28, z + .6), .7, 9, "rock", (.34, .32, .36), (.14, .26)); m.logs((W / 2 + 1.0, .05, z + 1.4), PI / 2, 2, 1.8, .16)
    s = V(0, 4.35, zf + .05); m.cb((1.5, .95, .10), s, "planks", OAK, 0, .03); m.lump(s + [0, .48, .10], .26, "iron", (1.5, 1.5, 1.6), 10, (1.4, .7, .3)); shield(m, (-2.3, 1.6, zf + .02), 0, .34)
    if g: m.waterwheel((-W / 2 - 1.35, 1.5, z + .8), 1.5, .7, PI / 2); m.hang((-1.9, 2.95, zf + .05), 0, .55, 1.6); m.hang((1.9, 2.95, zf + .05), 0, .55, 1.6); m.box((2.2, 2.0, D - 1.5), (W / 2 + 1.2, .2, z + .2), "stone", STONE, tile=1.6, skip="b") if False else None
    return m


@bld("GreatForge", "greatforge")
def greatforge(g):
    if g: return greatforge_grand()
    m = A(17); BA = (1.05, 1.0, 1.0); GO = (1.0, .82, .6)
    m.cb((11.6, .8, 10.6), (0, 0, 0), "basalt", BA, b=.14, tile=1.8); m.cb((9.4, 1.3, 7.2), (0, .8, -1.2), "basalt", BA, b=.14, tile=1.8); m.cb((7.0, 2.4, 4.4), (0, 2.1, -2.0), "basalt", BA, b=.16, tile=1.8); m.cb((4.4, 1.6, 3.2), (0, 4.5, -2.2), "basalt", BA, b=.16, tile=1.8)
    for y, w, d, z in ((.48, 11.72, 10.72, 0), (1.76, 9.52, 7.32, -1.2), (4.1, 7.12, 4.52, -2.0)): m.cb((w, .14, d), (0, y, z), "gold", GO, b=.03, tile=1.6)
    hs = ((-2.0, 3.0, -2.6), (0, 4.2, -2.9), (2.0, 3.0, -2.6)) + (((-3.8, 2.6, -3.0), (3.8, 2.6, -3.0)) if g else ())
    for x, h, z in hs:
        y = 5.6 if abs(x) < 3 else 3.2; m.cyl(.72, .56, h, (x, y, z), "basalt", BA, 10, tile=1.6, cap=None); m.ring(.4, .74, y + h - .1, .3, (x, 0, z), "gold", GO, 10); m.ring(.4, .80, y + h * .45, .2, (x, 0, z), "iron", WHITE, 10); m.cyl(.44, .44, .02, (x, y + h + .1, z), "magma", (1.5, 1.2, 1, .5), 10, cap="magma", capcol=(1.5, 1.2, 1, .5)) if False else m.cb((.72, .1, .72), (x, y + h + .1, z), "magma", (1.5, 1.2, 1, .5))
    m.arch((0, 2.1, .28), 0, 2.4, 1.5, BA, "basalt", "fire", d=.6, n=9, t=.5, step=False, key="gold"); m.flame((-.5, 2.2, .5), 1.1); m.flame((.4, 2.2, .6), 1.3); m.flame((0, 2.2, .8), .9)
    # molten channels down the terraces, stairs between them
    for s in (1, -1):
        for (a, b) in (((s * 1.0, 2.13, 1.0), (s * 2.6, 2.13, 1.6)), ((s * 2.6, 2.13, 1.6), (s * 2.6, 2.13, 2.45)), ((s * 2.6, 2.13, 2.45), (s * 2.6, .84, 2.5)), ((s * 2.6, .84, 2.5), (s * 2.6, .84, 5.3)), ((s * 2.6, .84, 5.35), (s * 2.6, .05, 5.36))): m.beam(a, b, .8, "magma", (1.5, 1.2, .9), .10, tile=1.2); m.c[-1][:, 3] = .5
        for q in range(1, 40):
            if len(m.c) > q and m.c[-q][0, 3] == 1 and np.allclose(m.c[-q][:, 0].max(), 1.5, atol=.4) and m.u2[-q][0, 0] == SL["magma"]: m.c[-q][:, 3] = .5
        m.cb((.45, 1.0, .45), (s * 1.75, .8, 5.0), "basalt", BA); m.brazier((s * 1.75, 1.8, 5.0), .1, .9, stem=False); m.cb((.9, 3.0, .9), (s * 4.9, .8, 1.0), "basalt", BA, tile=1.6); m.cb((1.1, .25, 1.1), (s * 4.9, 3.8, 1.0), "basalt", BA, under=True); m.cb((1.0, .10, 1.0), (s * 4.9, 3.72, 1.0), "gold", GO); m.brazier((s * 4.9, 4.05, 1.0), .1, 1.0, stem=False); m.hang((s * 2.75, 4.2, .24), 0, .9, 2.0); m.hang((s * 4.9, 3.6, 1.48), 0, .55, 1.7)
        m.hoist((s * 5.0, .8, -3.2), 3.6, 1.0, 0 if s > 0 else PI, "crate"); m.cb((.5, .7, 5.0), (s * 1.75, .8, 3.0 - .2), "basalt", BA) if False else None
        for k in range(5): m.bm((s * 3.9, 2.1 + k * .02, -.2 - k * .5), (s * 3.9, 3.8, -.2 - k * .5), .24, (1, .9, .8), sl="gold") if k % 2 == 0 else None
    m.stairs(2.6, 5, (0, 0, 5.95), 0, .16, .3, "basalt", BA); m.stairs(2.4, 8, (0, .8, 4.4), 0, .162, .25, "basalt", BA, .3, "basalt")
    m.cb((1.9, .5, 1.2), (0, 2.1, 1.9), "basalt", BA, tile=1.6); anvil(m, (0, 2.3, 1.95), 0, 1.9); m.lump((.1, 3.75, 1.95), .2, "magma", (1.6, 1.3, .9, .5), 10, (2, .5, 1)); shield(m, (0, 5.4, -.55), 0, .62)
    if g:
        for s in (1, -1): m.cb((1.5, 4.6, 1.5), (s * 4.7, .8, -3.6), "basalt", BA, tile=1.8); m.rcone(1.15, 1.6, (s * 4.7, 5.4, -3.6), "slate", (.8, .5, .45), 8)
    return m


def lava(m, pts, w=.8):
    """A channel of molten metal along points; it falls where they go straight down."""
    for a, b in zip(pts, pts[1:]): k = len(m.c); m.beam(a, b, w, "magma", (1.5, 1.2, .9), .10, tile=1.2); [c.__setitem__((slice(None), 3), .5) for c in m.c[k:]]


def greatforge_grand():
    """The Grand forge: a mountain of basalt with a furnace for a heart. One great stack banded with gold, a mouth two storeys high under a
    crossed pair of hammers, lava falling down three terraces into basins, colossal smiths of gold beside the stairs."""
    m = A(17); BA = (1.05, 1.0, 1.0); GO = (1.0, .82, .6); D2 = (.80, .74, .76)
    for (w, h, d), y, z in (((12.0, .8, 11.0), 0, 0), ((10.4, 1.5, 7.8), .8, -1.3), ((8.6, 2.9, 5.4), 2.3, -2.1), ((6.0, 2.6, 4.2), 5.2, -2.3)): m.cb((w, h, d), (0, y, z), "basalt", BA, b=.16, tile=1.8); m.cb((w + .14, .16, d + .14), (0, y + h - .30, z), "gold", GO, b=.03, tile=1.6)
    # the great stack, windows of fire round it, four lesser ones
    m.cyl(2.05, 1.55, 3.6, (0, 7.8, -2.4), "basalt", BA, 14, tile=1.8, cap=None); m.cyl(1.55, 1.75, 1.2, (0, 11.4, -2.4), "basalt", BA, 14, tile=1.8, cap=None)
    for y, r, h in ((8.0, 2.16, .30), (9.9, 1.92, .30), (12.4, 1.96, .34)): m.ring(.9, r, y, h, (0, 0, -2.4), "gold", GO, 14)
    m.cb((2.3, .12, 2.3), (0, 12.62, -2.4), "magma", (1.5, 1.2, 1, .5)); [m.flame((np.cos(k * 1.26) * .7, 12.65, -2.4 + np.sin(k * 1.26) * .7), 1.5) for k in range(5)]
    for k in range(8): a = k * PI / 4 + PI / 8; m.arch((np.cos(a) * 1.86, 8.5, -2.4 + np.sin(a) * 1.86), PI / 2 - a, .62, .7, GO, "gold", "fire", d=.22, n=5, t=.13, step=False)
    for x, h, z in ((-2.55, 3.4, -3.3), (2.55, 3.4, -3.3), (-3.9, 3.0, -3.6), (3.9, 3.0, -3.6)):
        y = 7.8 if abs(x) < 3 else 5.2; m.cyl(.62, .48, h, (x, y, z), "basalt", BA, 9, tile=1.6, cap=None); m.ring(.3, .70, y + h - .1, .3, (x, 0, z), "gold", GO, 9); m.ring(.3, .70, y + h * .4, .2, (x, 0, z), "iron", WHITE, 9); m.cb((.62, .1, .62), (x, y + h + .1, z), "magma", (1.5, 1.2, 1, .5))
    # buttresses like the ribs of a bellows
    for s in (1, -1):
        for z in (-3.4, -1.9, -.4):
            for (a, b, w) in (((s * 5.0, .8, z), (s * 4.3, 5.4, z), .62), ((s * 4.3, 5.4, z), (s * 3.0, 7.5, z), .50)): m.bm(a, b, w, BA, sl="basalt")
            m.cb((.8, .3, .8), (s * 4.35, 5.3, z), "gold", GO, b=.05)
    # the mouth
    m.arch((0, 2.3, .72), 0, 3.4, 2.5, BA, "basalt", "fire", d=.9, n=11, t=.62, step=False, key="gold"); m.arch((0, 2.3, .98), 0, 3.2, 2.35, GO, "gold", None, d=.24, n=11, t=.16, step=False) if False else None
    for x, z, h in ((-1.0, 1.0, 1.7), (.0, 1.1, 2.3), (.95, 1.0, 1.8), (-.45, 1.4, 1.2), (.5, 1.4, 1.3)): m.flame((x, 2.4, z), h)
    # crossed hammers over it
    for s in (1, -1): m.bm((s * 1.75, 5.7, 1.0), (-s * 1.25, 8.6, .55), .26, OAK); m.bm((-s * 1.62, 8.30, .60), (-s * .72, 9.10, .50), .80, (1.3, 1.3, 1.4), sl="iron"); m.bm((-s * 1.68, 8.24, .61), (-s * 1.50, 8.40, .59), .88, GO, sl="gold"); m.bm((-s * .84, 9.0, .51), (-s * .66, 9.16, .49), .88, GO, sl="gold")
    m.lump((0, 7.25, .85), .55, "gold", GO, 18, (1, 1, .45)); shield(m, (0, 7.25, 1.02), 0, .48)
    for s in (1, -1):
        lava(m, [(s * 1.2, 2.34, 1.5), (s * 3.2, 2.34, 1.9), (s * 3.2, 2.34, 2.72), (s * 3.2, .84, 2.76), (s * 3.2, .84, 4.3)], .95); lava(m, [(s * 3.35, 5.24, -.35), (s * 3.35, 5.24, .72), (s * 3.35, 2.34, .76), (s * 3.35, 2.34, 1.7)], .7)
        m.ring(.75, 1.25, .8, .45, (s * 3.2, 0, 4.5), "basalt", BA, 12); m.ring(0, .80, .8, .30, (s * 3.2, 0, 4.5), "magma", (1.5, 1.2, .9, .5), 12); m.ring(1.15, 1.32, 1.16, .12, (s * 3.2, 0, 4.5), "gold", GO, 12)
        # the smiths
        m.cb((1.5, 1.5, 1.5), (s * 5.05, .8, 4.0), "basalt", BA, tile=1.6); m.cb((1.62, .14, 1.62), (s * 5.05, 2.16, 4.0), "gold", GO, b=.03); smith(m, (s * 5.05, 2.3, 4.0), 1.55, s)
        m.hang((s * 2.62, 4.9, .64), 0, .85, 2.3); m.hang((s * 4.2, 2.2, 2.64), 0, .9, 1.35); m.cb((.45, 1.0, .45), (s * 1.75, .8, 5.0), "basalt", BA); m.brazier((s * 1.75, 1.8, 5.0), .1, .9, stem=False); m.brazier((s * 4.7, 2.3, 1.9), .7, 1.0)
        m.cb((1.5, 5.6, 1.5), (s * 5.1, .0, -4.3), "basalt", BA, tile=1.8); m.cb((1.7, .2, 1.7), (s * 5.1, 5.3, -4.3), "gold", GO, b=.03); m.rcone(1.15, 1.9, (s * 5.1, 5.6, -4.3), "slate", (.8, .5, .45), 8)
    m.stairs(2.6, 5, (0, 0, 6.15), 0, .16, .3, "basalt", BA); m.stairs(2.4, 9, (0, .8, 4.75), 0, .166, .23, "basalt", BA, .3, "basalt")
    m.cb((2.1, .5, 1.3), (0, 2.3, 2.2), "basalt", BA, tile=1.6); anvil(m, (0, 2.5, 2.2), 0, 2.1); m.lump((.1, 4.1, 2.2), .24, "magma", (1.6, 1.3, .9, .5), 10, (2, .5, 1))
    return m


def smith(m, at, s=1., side=1, col=(1.0, .82, .6)):
    """A colossus of bronze leaning on his hammer: broad, bare-armed, an apron, a beard."""
    Q = m.frame(at, 0); q = lambda *p: Q(*(np.array(p, float) * s)); T = lambda P, R, sl="gold", c=col, n=8: m.tube([q(*p) for p in P], [np.array(r) * s if np.ndim(r) else r * s for r in R], sl, c, n)
    for x in (.17, -.17): T([(x, 0, .04), (x, .45, .02), (x * .9, .85, 0)], [.13, .12, .16]); T([(x, .06, .0), (x, .06, .2)], [.10, .08])
    T([(0, .78, 0), (0, 1.1, 0), (0, 1.45, 0), (0, 1.62, 0)], [(.27, .19), (.25, .18), (.37, .22), (.20, .15)]); T([(0, .38, .17), (0, 1.0, .20), (0, 1.35, .22)], [(.22, .03), (.21, .04), (.13, .03)], "iron", (.8, .7, .62), 6)
    m.lump(q(0, 1.78, .03), .155 * s, "gold", np.array(col) * 1.08, 14, (.9, 1.12, 1)); m.lump(q(0, 1.68, .12), .11 * s, "gold", np.array(col) * .8, 10, (1, 1.2, .7))
    for k in (1, -1): T([(k * .36, 1.50, 0), (k * .48, 1.22, .10), (k * .14, 1.05, .42)], [.14, .12, .09])
    T([(0, .05, .45), (0, 1.12, .45)], [.045, .045], "beam", OAK, 6); m.cb((.52 * s, .26 * s, .28 * s), q(0, 0, .45), "iron", (1.35, 1.35, 1.45), 0, .03); return m


@bld("HallOfLaw", "hall_of_law")
def hall_of_law(g):
    if g: return hall_grand()
    m = A(18); W, D = 8.4, 6.2; z = -1.3
    for k in range(4): m.cb((W + 3.0 - k * .5, .24, D + 4.4 - k * .55), (0, k * .24, .3), "marble", MARB, tile=2.2)
    y = .96; body(m, W, 4.2, D, (0, y, z), "marble", MARB, tile=2.2, q=False); m.cb((W + .4, .35, D + .4), (0, y + 4.2, z), "marble", MARB, tile=2.2, under=True); m.box((W + .2, .5, D + .2), (0, y + 3.7, z), "frieze", (.95, .95, .95), tile=.5, foot=1); m.cb((W + .1, .55, D + .1), (0, y + 4.5, z), "marble", MARB, tile=2.2)
    zp = z + D / 2 + 1.0
    for k in range(6): x = -3.5 + k * 1.4; m.column((x, y, zp + .4), 4.2, .27, "marble", MARB, 12, gild=True)
    m.cb((W + .3, .5, 2.4), (0, y + 4.2, zp - .3), "marble", MARB, tile=2.2, under=True); m.box((W, .34, .05), (0, y + 4.28, zp + .92), "frieze", WHITE, tile=.34); m.roof(W + .3, 2.6, 1.7, (0, y + 4.7, zp - .3), 0, "marble", MARB, .15, wall="marble", wcol=MARB, trim=(1, 1, 1), tsl="gold", seg=1, barge=.2, ridge=False, finial=None)
    m.finial((0, y + 6.5, zp + .9), .7)
    for k in range(12): a = k * PI / 6; c = V(0, y + 5.35, zp + 1.06); m.face([c + V(np.cos(a - .12) * .28, np.sin(a - .12) * .28, 0), c + V(np.cos(a + .12) * .28, np.sin(a + .12) * .28, 0), c + V(np.cos(a) * .62, np.sin(a) * .62, 0)], "gold", WHITE)
    m.lump((0, y + 5.35, zp + 1.05), .26, "gold", WHITE, 16, (1, 1, .4))
    m.cyl(2.35, 2.3, 1.7, (0, y + 5.0, z), "marble", MARB, 18, tile=2.2, cap=None); m.ring(.01, 2.6, y + 6.6, .25, (0, 0, z), "marble", MARB, 18)
    for k in range(10): a = k * 2 * PI / 10; m.lancet((np.cos(a) * 2.34, y + 5.15, np.sin(a) * 2.34 + z), PI / 2 - a, .55, 1.25)
    m.dome(2.35, 2.15, (0, y + 6.85, z), "gold", WHITE, 20, 7, 1.6, 10); m.cyl(.4, .34, .6, (0, y + 8.9, z), "marble", MARB, 8, cap=None); m.finial((0, y + 9.45, z), .75)
    for s in (1, -1):
        m.cb((2.3, 6.0, 2.6), (s * (W / 2 + .2), 0, z - 1.2), "marble", MARB, tile=2.2, b=.1); m.cb((2.6, .3, 2.9), (s * (W / 2 + .2), 6.0, z - 1.2), "marble", MARB, tile=2.2, under=True); m.cb((1.7, .5, 2.0), (s * (W / 2 + .2), 6.3, z - 1.2), "marble", MARB, tile=2.2); statue(m, (s * (W / 2 + .2), 6.8, z - 1.2), .9); m.lancet((s * (W / 2 + .2), 2.0, z + .12), 0, .9, 2.6)
        m.cb((1.1, 1.7, 1.1), (s * 4.7, 0, 5.0), "marble", MARB, tile=2.); m.brazier((s * 4.7, 1.7, 5.0), .1, 1.2, "gold", stem=False)
        if g: m.cb((1.0, 2.2, 1.0), (s * 3.1, 0, 5.3), "marble", MARB, tile=2.); statue(m, (s * 3.1, 2.2, 5.3)); m.hang((s * 2.1, y + 4.0, z + D / 2 + .05), 0, .7, 2.6)
    m.arch((0, y, z + D / 2 + .05), 0, 1.6, 2.0, MARB, "marble", key="gold", step=False); m.stairs(6.4, 5, (0, 0, 5.95), 0, .19, .30, "marble", MARB)
    return m


def hall_grand():
    """The Grand hall: a court between two colonnades, the scales of Solenne twice a man's height on the pediment, and a dome on a ring of
    columns between four small ones."""
    m = A(18); W, D = 7.4, 5.4; z = -2.4; AU = WHITE; H = 5.2
    for k in range(4): m.cb((12.2 - k * .5, .24, 11.4 - k * .55), (0, k * .24, .0), "marble", MARB, tile=2.2)
    m.box((3.0, .02, 6.6), (0, .965, 1.4), "flag", (1.0, .92, .80), tile=1.6); y = .96
    body(m, W, H, D, (0, y, z), "marble", MARB, tile=2.2, q=False); m.box((W + .2, .5, D + .2), (0, y + H - .5, z), "frieze", (.95, .95, .95), tile=.5, foot=1); m.cb((W + .5, .35, D + .5), (0, y + H, z), "marble", MARB, tile=2.2, under=True); m.cb((W + .1, .55, D + .1), (0, y + H + .3, z), "marble", MARB, tile=2.2)
    zp = z + D / 2 + 1.0
    for k in range(6): x = -3.0 + k * 1.2; m.column((x, y, zp + .4), H, .30, "marble", MARB, 12, gild=True)
    m.cb((W + .3, .5, 2.4), (0, y + H, zp - .3), "marble", MARB, tile=2.2, under=True); m.box((W, .34, .05), (0, y + H + .08, zp + .92), "frieze", WHITE, tile=.34); m.roof(W + .3, 2.6, 1.9, (0, y + H + .5, zp - .3), 0, "marble", MARB, .15, wall="marble", wcol=MARB, trim=(1, 1, 1), tsl="gold", seg=1, barge=.2, ridge=False, finial=None)
    # the scales over the pediment: a figure that holds them
    b = y + H + 2.35; statue(m, (0, b, zp + .55), 1.35, sword=False); m.beam((0, b + 1.6, zp + .75), (0, b + 3.3, zp + .75), .10, "gold", WHITE); m.beam((-1.5, b + 3.1, zp + .75), (1.5, b + 3.1, zp + .75), .13, "gold", WHITE); m.lump((0, b + 3.4, zp + .75), .18, "gold", WHITE, 12)
    for s in (1, -1):
        for q in (-.38, .38): m.beam((s * 1.45, b + 3.05, zp + .75), (s * 1.45 + q, b + 2.0, zp + .75), .035, "gold", WHITE)
        m.dome(.48, -.24, (s * 1.45, b + 2.02, zp + .75), "gold", WHITE, 12, 3, 1.6) if False else m.cyl(.16, .50, .22, (s * 1.45, b + 1.82, zp + .75), "gold", WHITE, 12, cap="gold")
    for k in range(12): a = k * PI / 6; c = V(0, y + H + 1.22, zp + 1.06); m.face([c + V(np.cos(a - .12) * .30, np.sin(a - .12) * .30, 0), c + V(np.cos(a + .12) * .30, np.sin(a + .12) * .30, 0), c + V(np.cos(a) * .70, np.sin(a) * .70, 0)], "gold", WHITE)
    m.lump((0, y + H + 1.22, zp + 1.05), .30, "gold", WHITE, 16, (1, 1, .4))
    # the dome on its ring of columns, four small domes
    Y = y + H + .8; m.cb((5.4, .5, 5.0), (0, Y, z), "marble", MARB, tile=2.2); m.cyl(1.95, 1.9, 2.6, (0, Y + .5, z), "marble", MARB, 16, tile=2.2, cap=None)
    for k in range(12): a = k * PI / 6 + PI / 12; m.column((np.cos(a) * 2.35, Y + .5, z + np.sin(a) * 2.35), 2.3, .16, "marble", MARB, 8, base=False)
    for k in range(6): a = k * PI / 3 + PI / 6; m.lancet((np.cos(a) * 1.93, Y + .8, np.sin(a) * 1.93 + z), PI / 2 - a, .6, 1.6)
    m.ring(.01, 2.72, Y + 2.8, .32, (0, 0, z), "marble", MARB, 18); m.ring(2.2, 2.60, Y + 3.1, .16, (0, 0, z), "gold", AU, 18); m.dome(2.35, 2.55, (0, Y + 3.2, z), "gold", WHITE, 20, 7, 1.6, 10); m.cyl(.44, .38, .75, (0, Y + 5.6, z), "marble", MARB, 8, cap=None); m.dome(.46, .5, (0, Y + 6.35, z), "gold", WHITE, 8, 3, 1.6); m.finial((0, Y + 6.8, z), .9)
    for sx in (1, -1):
        for sz in (1, -1): c = (sx * 2.75, 0, z + sz * 2.05); m.cyl(.72, .70, .9, (c[0], Y, c[2]), "marble", MARB, 10, cap=None); m.dome(.76, .9, (c[0], Y + .9, c[2]), "gold", WHITE, 10, 4, 1.6); m.finial((c[0], Y + 1.75, c[2]), .4)
        # the wings: six columns a side under a flat roof with urns, banners between
        X = sx * 5.0; m.cb((1.7, .30, 8.8), (X, y - .1, .3), "marble", MARB, tile=2.2)
        for k in range(6): m.column((X - sx * .45, y + .2, -3.6 + k * 1.56), 3.2, .22, "marble", MARB, 9, gild=True)
        m.box((.35, 3.2, 8.4), (X + sx * .55, y + .2, .3), "marble", np.array(MARB) * .95, tile=2.2, skip="b"); m.cb((1.75, .45, 8.9), (X, y + 3.4, .3), "marble", MARB, tile=2.2, under=True); m.box((.05, .30, 8.6), (X - sx * .90, y + 3.48, .3), "frieze", WHITE, tile=.34, skip="")
        for k in range(5): m.hang((X + sx * .34, y + 2.9, -2.8 + k * 1.56), -sx * PI / 2, .55, 1.9)
        for zz in (-3.6, .3, 4.2): m.lump((X, y + 4.15, zz), .26, "gold", WHITE, 12, (1, 1.2, 1))
        m.cb((1.9, 1.5, 1.7), (X, y, 4.7), "marble", MARB, tile=2.2) if False else None
        m.cb((1.5, 2.6, 1.5), (sx * 4.95, 0, 5.35), "marble", MARB, tile=2.); m.cb((1.65, .2, 1.65), (sx * 4.95, 2.6, 5.35), "gold", WHITE, b=.04); statue(m, (sx * 4.95, 2.8, 5.35), 1.75)
        m.cb((1.5, .35, 3.6), (sx * 2.7, y, 2.6), "marble", MARB, tile=2.2); m.box((1.15, .02, 3.25), (sx * 2.7, y + .36, 2.6), "plaster", (.16, .42, .52)); m.brazier((sx * 1.9, y, 5.0), .9, 1.0, "gold")
        m.hang((sx * 1.9, y + 4.6, z + D / 2 + .05), 0, .8, 3.0)
    m.arch((0, y, z + D / 2 + .05), 0, 1.9, 2.5, MARB, "marble", key="gold", step=False); m.stairs(5.4, 5, (0, 0, 6.1), 0, .19, .30, "marble", MARB); return m


def statue(m, at, s=1., sl="gold", col=WHITE, sword=True, ry=0.):
    """A robed figure, plain and solid: it reads from the game's distance."""
    Q = m.frame(at, ry); y = lambda v: v * s
    m.cyl(.34 * s, .20 * s, y(1.0), Q(0, 0, 0), sl, col, 8, cap=None, foot=.8); m.cyl(.20 * s, .30 * s, y(.55), Q(0, y(1.0), 0), sl, col, 8, cap=None); m.lump(Q(0, y(1.55), 0), .30 * s, sl, col, 14, (1.15, .5, .8)); m.lump(Q(0, y(1.90), .02), .17 * s, sl, np.array(col) * 1.08, 14, (.9, 1.1, 1)); m.beam(Q(-.32 * s, y(1.5), 0), Q(-.40 * s, y(.95), .22 * s), .13 * s, sl, col); m.beam(Q(.32 * s, y(1.5), 0), Q(.44 * s, y(1.1), .25 * s), .13 * s, sl, col)
    if sword: m.beam(Q(.44 * s, y(0), .30 * s), Q(.44 * s, y(2.35), .24 * s), .06 * s, sl, np.array(col) * 1.1); m.beam(Q(.26 * s, y(1.2), .26 * s), Q(.62 * s, y(1.2), .26 * s), .07 * s, sl, col)
    return m


@bld("Hospital", "hospital")
def hospital(g):
    m = A(19); col = RED if not g else ORANGE; W = 10.4; z = -2.3
    base(m, W + .4, 4.4, .45, (0, 0, z)); body(m, W, 2.5, 4.0, (0, .4, z), "plaster", (1.10, 1.06, .98), OAK, False, bays=(6, 3)); m.roof(4.0, W + .1, 2.4, (0, 2.9, z), PI / 2, "roof", col, .4, wall="plaster", wcol=(1.10, 1.06, .98), sag=.03)
    # the veranda with its beds and curtains
    m.cb((W - .4, .4, 2.2), (0, 0, z + 3.0), "planks", (1, .86, .7), tile=1.4); n = 6
    for k in range(n): x = -W / 2 + .5 + k * (W - 1.0) / (n - 1); m.post((x, .4, z + 3.9), 1.95, .18, OAK, False); m.braces(x, 2.3, z + 3.9, (1, -1), l=.4)
    m.bm((-W / 2 + .2, 2.4, z + 3.9), (W / 2 - .2, 2.4, z + 3.9), .2); Q = lambda x, y, zz: V(x, y, z + zz)
    nc = 5
    for c in range(nc):
        t0, t1 = c / nc, (c + 1) / nc; f = lambda t, l=0.: (4.35 - 2.3 * t, 2.38 + .85 * t + l + .1); (z0, y0), (z1, y1) = f(t0, .05), f(t1)
        for i in range(4): x0, x1 = -W / 2 + W * i / 4, -W / 2 + W * (i + 1) / 4; m.strip(Q(x0, y0, z0), Q(x1, y0, z0), Q(x1, y1, z1), Q(x0, y1, z1), "roof", col, c, 1.55, V(0, .06 + (.1 if c == 0 else 0), 0))
    for x in (-3.9, -2.0, 2.0, 3.9): m.box((.95, .30, 1.6), (x, .42, z + 2.95), "planks", OAK, tile=1); m.cb((.9, .16, 1.55), (x, .72, z + 2.95), "cloth", (1.05, 1.02, .96), b=.05, tile=1); m.cb((.92, .06, .95), (x, .86, z + 3.2), "cloth", (.62, .78, .92), b=.02, tile=1); m.lump((x, .92, z + 2.4), .20, "cloth", (1.1, 1.08, 1.02), 10, (1.4, .5, .8))
    for x in (-4.9, -.98, .98, 4.9): m.face([V(x - .30, .5, z + 3.8), V(x + .30, .5, z + 3.8), V(x + .16, 2.3, z + 3.8), V(x - .16, 2.3, z + 3.8)], "cloth", (1.1, 1.06, .98, .62), tile=1.)
    m.arch((0, .4, z + 2.05), 0, 1.2, 1.35, CREAM, step=False); m.stairs(1.9, 2, (0, 0, z + 4.75), 0, .2, .32)
    for x in (-3.0, 3.0): dormer(m, (x, 3.55, z + 1.2), 0, 1.0, .8, col=col)
    chimney(m, (3.9, 3.9, z - .8), 1.9)
    for zz in (-1.0, 1.0): m.win((W / 2 + .05, 1.2, z + zz), PI / 2, .7, .9, OAK, SHUT, box=True); m.win((-W / 2 - .05, 1.2, z + zz), -PI / 2, .7, .9, OAK, SHUT, box=True)
    for x in (-3.9, -1.3, 1.3, 3.9): m.win((x, 1.2, z - 2.05), PI, .7, .9, OAK, SHUT)
    c = V(0, 4.15, z + 2.35) if not g else V(0, 5.5, z + 2.62); m.cb((1.5, 1.5, .1), c, "cloth", (1.1, 1.06, .98), b=.05) if not g else None
    for a, b in ((.95, .30), (.30, .95)): m.cb((a, b, .08), c + [0, .75 - b / 2, .08], "leaf", (.5, 1.1, .55), b=.03)
    # herbs, a well, washing
    for x in (-3.9, -1.9, 1.9): m.bed((x, 0, 4.0), 1.6, 2.2, "mix" if x < 0 else "green")
    w = V(4.2, 0, 4.2); m.ring(.55, .8, 0, .7, w, "stone", STONE, 12, 1.2); m.cyl(.56, .56, .01, w + [0, .45, 0], "plaster", (.16, .42, .52), 10, cap="plaster", capcol=(.20, .52, .62))
    for s in (1, -1): m.post(w + [s * .75, 0, 0], 1.9, .12, OAK, False)
    m.bm(w + [-.8, 1.5, 0], w + [.8, 1.5, 0], .11, DARK); m.roof(1.4, 1.5, .6, w + [0, 1.85, 0], PI / 2, "roof", col, .15, seg=1, barge=.1); m.barrel(w + [.05, .95, 0], .4)
    for a, b in (((-5.4, 2.6), (-5.4, 5.4)), ((-5.4, 5.4), (-.9, 5.4)), ((.9, 5.4), (3.0, 5.4))): m.fence(a, b, .7)
    if g:
        body(m, 3.4, 5.0, 4.4, (0, .4, z + .15), "plaster", (1.10, 1.06, .98), OAK, False, bays=(3, 3)); m.roof(3.4, 4.8, 1.9, (0, 5.4, z + .15), 0, "roof", col, .35, wall="plaster", wcol=(1.10, 1.06, .98)); m.win((0, 3.7, z + 2.4), 0, .8, 1.0, OAK, SHUT, box=True); m.cb((.9, 1.2, .9), (0, 7.0, z + .6), "ashlar", CREAM); m.arch((0, 7.2, z + 1.07), 0, .4, .4, CREAM, fill="dark", step=False, d=.12, t=.12); m.lump((0, 7.45, z + 1.1), .17, "gold", WHITE, 14); m.hip(1.0, 1.0, .9, (0, 8.2, z + .6), 0, "roof", col, .15, finial=(.45,))
        for s in (1, -1): body(m, 2.9, 2.1, 4.2, (s * 4.3, 2.9, z), "plaster", (1.10, 1.06, .98), OAK, False, bays=(3, 3)); m.roof(2.9, 4.4, 1.6, (s * 4.3, 5.0, z), 0, "roof", col, .3, wall="plaster", wcol=(1.10, 1.06, .98), finial=(.4,)); m.win((s * 4.3, 3.6, z + 2.15), 0, .7, .9, OAK, SHUT, box=True)
    return m


@bld("LumberCamp", "lumbercamp")
def lumber(g):
    m = A(20); z = -1.6; W = 8.6
    if g: body(m, W - 1.2, 2.6, 4.4, (.5, 3.1, z), "planks", (1.0, .86, .70), OAK, False, bays=(5, 3)); m.roof(4.4, W - .8, 2.5, (.5, 5.7, z), PI / 2, "roof", ORANGE, .45, wall="planks", wcol=(1.0, .86, .70)); dormer(m, (-1.0, 6.4, z + 1.1), 0, col=ORANGE); dormer(m, (2.0, 6.4, z + 1.1), 0, col=ORANGE)
    for x in (-3.9, -1.3, 1.3, 3.9):
        for zz in (z - 1.9, z + 1.9): m.post((x, 0, zz), 2.9, .32); m.braces(x, 2.85, zz, (1, -1) if abs(x) < 2 else (-np.sign(x),), l=.8)
    for zz in (z - 1.9, z + 1.9): m.bm((-4.5, 3.0, zz), (4.5, 3.0, zz), .3)
    if not g: m.roof(4.2, W, 1.9, (0, 3.1, z), PI / 2, "shingle", (1.12, 1.0, .86), .55, wall="planks", wcol=PINE, trim=OAK, course=.46, per=1.9)
    else:
        for x in (-2.6, 0, 2.6): m.win((x + .5, 3.9, z + 2.25), 0, .8, .9, OAK, SHUT)
        m.box((W, .2, 6.0), (0, 2.95, z), "planks", PINE, tile=1.4, skip=""); m.hoist((3.9, 0, 3.0), 4.6, 1.6, .5, "logs")
    m.box((8.8, .22, 4.4), (0, 0, z), "planks", PINE, tile=1.5, foot=.8); m.waterwheel((-5.0, 1.45, z), 1.55, .75, PI / 2); m.cb((.7, 1.2, 2.6), (-4.45, 0, z), "stone", STONE, tile=1.4)
    # the saw and its log
    m.cb((3.4, .8, .9), (.2, .2, z + .2), "planks", OAK, tile=1.2); c = V(.2, 1.15, z + .2); an = np.arange(25) * PI / 12
    for s in (1, -1):
        P = [c + V(np.cos(a) * (.62 if k % 2 else .54), np.sin(a) * (.62 if k % 2 else .54), s * .03) for k, a in enumerate(an[:-1])]; m.face(P if s > 0 else P[::-1], "iron", (1.6, 1.6, 1.7), tile=1.2)
    M = rot("z", PI / 2); m.cyl(.30, .28, 1.9, (2.5, 1.32, z + .2), "bark", (1, .86, .72), 9, M=M, foot=1.); m.cyl(.30, .28, 1.2, (-.5, 1.32, z + .2), "bark", (1, .86, .72), 9, M=M, foot=1.)
    m.logs((-2.4, .05, 3.0), .06, 4, 3.0, .28); m.logs((-2.6, .05, 5.0), .0, 2, 2.6, .24); m.planks((2.2, .05, 2.6), .12, 7, 2.6, 1.3); m.planks((2.9, .05, 4.4), -.1, 4, 2.4, 1.1); m.planks((3.0, .24, z), PI / 2, 6, 2.2, 1.2)
    for x, zz in ((.4, 4.4), (4.9, 1.4), (-5.0, 1.4)): m.cyl(.40, .30, .5, (x, 0, zz), "bark", WHITE, 8, foot=.8)
    m.beam((.4, .5, 4.4), (.75, 1.35, 4.7), .07, "beam", PINE); m.cb((.10, .34, .30), (.42, .42, 4.42), "iron", (1.5, 1.5, 1.6), .3, .02)
    for k in range(9): m.lump((m.r.uniform(-1, 1.4), .06, m.r.uniform(1.2, 4.8)), .10, "planks", (1.4, 1.1, .8), 7, (1.6, .4, 1))
    return m


def awning(m, at, ry, w, d, h, col, posts=True, n=7):
    """A striped market roof on four posts, sagging, its edge cut in tongues."""
    Q = m.frame(at, ry); wh = (1.12, 1.06, .96, .62); col = (*col, .62); hb = h + .55
    if posts:
        for sx in (1, -1): m.post(Q(sx * w / 2, 0, d / 2), h, .15, OAK, False); m.post(Q(sx * w / 2, 0, -d / 2), hb, .15, OAK, False); m.finial(Q(sx * w / 2, hb, -d / 2), .26); m.bm(Q(sx * w / 2, h - .05, d / 2), Q(sx * w / 2, hb - .05, -d / 2), .11)
        m.bm(Q(-w / 2, h - .05, d / 2), Q(w / 2, h - .05, d / 2), .12); m.bm(Q(-w / 2, hb - .05, -d / 2), Q(w / 2, hb - .05, -d / 2), .12)
    if arch.LOD: m.face([Q(-w / 2, h, d / 2 + .3), Q(w / 2, h, d / 2 + .3), Q(w / 2, hb, -d / 2 - .2), Q(-w / 2, hb, -d / 2 - .2)], 'cloth', (*(np.array(col[:3]) * .5 + .5), 1), tile=1.2); return m
    ys = lambda t: h + (hb - h) * t - .16 * np.sin(PI * t) + .10; N = rot("y", ry) @ V(0, .95, .3)
    for k in range(n):
        x0, x1 = -w / 2 - .18 + (w + .36) * k / n, -w / 2 - .18 + (w + .36) * (k + 1) / n; c = col if k % 2 == 0 else wh
        for j in range(3):
            t0, t1 = j / 3, (j + 1) / 3; z0, z1 = d / 2 + .3 - (d + .5) * t0, d / 2 + .3 - (d + .5) * t1; q = [Q(x0, ys(t0), z0), Q(x1, ys(t0), z0), Q(x1, ys(t1), z1), Q(x0, ys(t1), z1)]; m.face(q, "cloth", c, tile=1.2, n=N, shade=[1.02 - .10 * (j == 1)] * 4); m.face(q[::-1], "cloth", (*np.array(c[:3]) * .6, .62), tile=1.2)
        z0 = d / 2 + .31; y0 = ys(0); m.face([Q((x0 + x1) / 2, y0 - .36, z0), Q(x1, y0 - .2, z0), Q(x1, y0, z0), Q(x0, y0, z0), Q(x0, y0 - .2, z0)], "cloth", (*np.array(c[:3]) * .92, .62), tile=1.2)
    return m


GOODS = [[(1.15, .22, .14), (1.2, .62, .12), (.55, .95, .30)], [(.35, .55, 1.15), (.95, .35, .62), (1.15, .85, .35)], [(1.1, .80, .45), (.85, .55, .32), (1.15, 1.05, .85)], [(.62, .35, .85), (1.15, .75, .15), (.92, .20, .16)]]


def stall(m, at, ry, col, goods=0, w=2.6):
    Q = m.frame(at, ry); awning(m, at, ry, w, 1.9, 2.05, col); m.cb((w - .1, .78, .8), Q(0, 0, .55), "planks", PINE, ry, .03, 1.2); m.cb((w + .1, .08, 1.0), Q(0, .78, .55), "planks", np.array(PINE) * 1.1, ry, .02, 1.2); m.hang(Q(0, .86, .98), ry, .7, .55, (*col, .75) if False else HOUSE, True, False)
    if arch.LOD: return m
    m.cb((w - .2, .1, .45), Q(0, 1.25, -.6), "planks", PINE, ry, .02, 1.2)
    for s in (1, -1): m.box((.08, 1.3, .4), Q(s * (w / 2 - .2), 0, -.6), "planks", OAK, ry)
    for k in range(3):
        x = (k - 1) * w * .31; c = GOODS[goods % 4][k]; m.cb((w * .27, .16, .62), Q(x, .86, .52), "planks", OAK, ry, .02, .8)
        for i in range(8): m.lump(Q(x + ((i % 4) - 1.5) * w * .062, 1.04 + .07 * (i > 3) * (i % 2), .36 + .30 * (i // 4)), .095, "plaster", np.array(c) * m.r.uniform(.85, 1.1), 8)
        m.lump(Q(x, 1.47, -.6), .17, "roof" if k % 2 else "cloth", [(1.1, .8, .7), (.5, .7, 1.1), (1.1, .9, .6)][k], 12, (1, 1.15, 1))
    return m


def wagon(m, at, ry=0., cover=True, load=None):
    Q = m.frame(at, ry); m.box((2.9, .16, 1.35), Q(0, .72, 0), "planks", OAK, ry, tile=1.2, skip="", grain=(1, 0, 0))
    for s in (1, -1): m.box((2.9, .5, .09), Q(0, .8, s * .68), "planks", np.array(PINE) * .95, ry, tile=1.2, grain=(1, 0, 0)); m.bm(Q(-1.5, 1.32, s * .69), Q(1.5, 1.32, s * .69), .1)
    for s in (1, -1): m.box((.09, .5, 1.35), Q(s * 1.45, .8, 0), "planks", PINE, ry, tile=1.2)
    for x, r in ((-.95, .58), (1.0, .50)):
        for s in (1, -1): m.wheel(Q(x, r, s * .86), r, ry, .12)
        m.bm(Q(x, r, -.8), Q(x, r, .8), .12, DARK)
    m.bm(Q(1.5, .7, .3), Q(3.1, .35, .3), .1); m.bm(Q(1.5, .7, -.3), Q(3.1, .35, -.3), .1)
    if cover:
        n = 7; a = np.linspace(0, PI, n + 1); r = .82
        for k in range(n):
            for j in range(4): x0, x1 = -1.6 + 3.2 * j / 4, -1.6 + 3.2 * (j + 1) / 4; b0, b1 = [.10 * (1 if q % 2 else 0) for q in (j, j + 1)]; f = lambda q, x, b: Q(x, 1.25 + np.sin(a[q]) * (1.35 + b), np.cos(a[q]) * (r + b * .4)); q = [f(k, x0, b0), f(k, x1, b1), f(k + 1, x1, b1), f(k + 1, x0, b0)]; nn = rot("y", ry) @ V(0, np.sin(a[k] + .22), np.cos(a[k] + .22)); m.face(q[::-1] if False else q, "cloth", (1.12, 1.04, .90, 1), tile=1.2, n=nn); m.face(q[::-1], "cloth", (.62, .55, .45), tile=1.2)
        for j in (0, 1, 2, 3, 4):
            for k in range(n): x = -1.6 + .8 * j; b = .10 * (j % 2) + .03; f = lambda q: Q(x, 1.25 + np.sin(a[q]) * (1.35 + b), np.cos(a[q]) * (r + b * .4)); m.beam(f(k), f(k + 1), .06, "cloth", (.85, .72, .55)) if j % 2 else None
    if load == "coal": m.rockpile(Q(0, .95, 0), .8, 14, "rock", (.32, .30, .34), (.16, .30), h=.35)
    elif load == "stone":
        for k in range(3): m.cb((.8, .6, .7), Q(-.9 + k * .88, .85, .1 * (k - 1)), "plaster", (1.02, 1.0, .97), ry + .06 * k, .05, 1.6)
    m.sacks(Q(-1.0, .85, 0), 3) if cover else None
    return m


def well(m, w, col=RED, s=1.):
    w = V(*w); m.ring(.62 * s, .95 * s, 0, .8, w, "stone", STONE, 12, 1.2); m.cyl(.64 * s, .64 * s, .01, w + [0, .5, 0], "plaster", (.16, .42, .52), 10, cap="plaster", capcol=(.20, .52, .62))
    for q in (1, -1): m.post(w + [q * .86 * s, 0, 0], 2.2, .16, OAK, False)
    m.bm(w + [-.95 * s, 1.7, 0], w + [.95 * s, 1.7, 0], .14, DARK); m.roof(1.7 * s, 1.8 * s, .8, w + [0, 2.15, 0], PI / 2, "roof", col, .2, seg=1, barge=.13); m.barrel(w + [.05, 1.05, 0], .45); m.rope(w + [.05, 1.4, 0], w + [.05, 1.7, 0]); return m


CR, CB, CY, CG = (1.0, .20, .13), (.22, .46, .92), (1.12, .74, .14), (.34, .70, .34)


@bld("Market", "market")
def market(g):
    m = A(21); m.box((11.6, .08, 11.0), (0, 0, 0), "cobble", (.95, .90, .84), tile=2.6)
    if not g:
        well(m, (0, 0, .2)); S = ((-3.5, -3.0, .5, CR, 0), (3.4, -3.1, -.5, CY, 1), (-3.7, 2.9, PI - .55, CB, 1), (.2, 4.2, PI, CR, 3), (0, -4.3, 0, CG, 2)); wagon(m, (4.2, 0, 2.2), 1.9)
    else:
        z = -3.0; base(m, 7.4, 4.6, .4, (-.6, 0, z)); body(m, 7.0, 2.6, 4.2, (-.6, .35, z), "ashlar", CREAM, tile=1.9); body(m, 7.0, 1.9, 4.2, (-.6, 3.0, z), "plaster", PLAS, OAK, False, bays=(6, 3)); m.roof(4.2, 7.2, 2.4, (-.6, 4.9, z), PI / 2, "roof", ORANGE, .4, wall="plaster", wcol=PLAS, finial=(.5,))
        for k in range(4): m.arch((-3.2 + k * 1.75, .3, z + 2.14), 0, 1.1, 1.05, CREAM, fill="dark" if k != 1 else "door", step=k == 1); m.win((-3.2 + k * 1.75, 3.55, z + 2.15), 0, .7, .85, OAK, SHUT, box=True)
        dormer(m, (-2.0, 5.5, z + 1.2), 0, col=ORANGE); dormer(m, (.9, 5.5, z + 1.2), 0, col=ORANGE); tx = 4.0; m.cb((2.2, 8.0, 2.2), (tx, 0, z + .5), "ashlar", CREAM, tile=1.9, b=.1); m.cb((2.6, .3, 2.6), (tx, 8.0, z + .5), "marble", MARB, under=True); m.hip(2.4, 2.4, 2.6, (tx, 8.3, z + .5), 0, "roof", ORANGE, .2, finial=(.6,)); c = V(tx, 6.5, z + 1.64); a = np.arange(16) * PI / 8; m.face([c + V(np.cos(q) * .78, np.sin(q) * .78, 0) for q in a], "marble", MARB, tile=2); m.beam(c + [0, 0, .05], c + [0, .58, .05], .08, "iron"); m.beam(c + [0, 0, .05], c + [.4, -.1, .05], .08, "iron"); [m.beam(c + V(np.cos(a[k]) * .8, np.sin(a[k]) * .8, .03), c + V(np.cos(a[(k + 1) % 16]) * .8, np.sin(a[(k + 1) % 16]) * .8, .03), .12, "gold") for k in range(16)]; m.hang((tx, 5.4, z + 1.62), 0, .8, 2.4); m.flag((tx, 11.4, z + .5), 1.8, 1.1, .3)
        w = V(0, 0, 1.6); m.ring(.9, 1.2, 0, .5, w, "marble", MARB, 14, 2.); m.cyl(.9, .9, .01, w + [0, .32, 0], "plaster", (.16, .42, .52), 14, cap="plaster", capcol=(.20, .52, .62)); m.cyl(.25, .16, 1.0, w, "marble", MARB, 8, cap=None); statue(m, w + [0, 1.0, 0], .55, "marble", MARB, False); S = ((-3.9, 1.6, 1.2, CR, 0), (3.6, 2.2, -1.1, CB, 1), (-2.6, 4.5, PI - .3, CY, 2), (1.6, 4.5, PI + .2, CG, 3)); wagon(m, (4.7, 0, 4.6), 2.8, .95)
    for x, z, a, c, k in S: stall(m, (x, .06, z), a, c, k)
    for x, z in ((-5.2, -.4), (-1.9, -1.0), (2.0, 1.9), (-5.0, 4.8)): m.barrel((x, .05, z), 1.05); m.crate((x + .8, .05, z + .2), .7, x)
    m.sacks((1.9, .05, -1.9), 5); m.crate((5.0, .05, -.8), .8, .3); m.crate((5.0, .85, -.8), .55, .9); m.lamp((-1.6, .05, 2.2)); m.lamp((2.3, .05, .2)) if not g else None
    # little flags from post to post
    P = [V(-4.8, 3.0, -2.6), V(0, 3.9, .2) if not g else V(-3.2, 4.6, -.7), V(4.6, 3.0, -2.6) if not g else V(3.0, 4.4, -1.5)]
    for a, b in zip(P, P[1:]):
        n = 9; q = [a + (b - a) * k / n - [0, .7 * np.sin(PI * k / n), 0] for k in range(n + 1)]
        for k in range(n):
            m.beam(q[k], q[k + 1], .03, "cloth", (.8, .7, .5)); c = (q[k] + q[k + 1]) / 2; d = (q[k + 1] - q[k]) * .32; t = [c - d, c + d, c - [0, .42, 0]]; cc = (*[CR, CY, CB, CG][k % 4], .62); m.face(t[::-1], "cloth", cc, tile=1); m.face(t, "cloth", cc, tile=1)
    return m


def rails(m, pts, w=.62):
    if arch.LOD: return m
    pts = [V(*p) for p in pts]
    for a, b in zip(pts, pts[1:]):
        d = (b - a) / np.linalg.norm(b - a); s = np.cross(d, [0, 1, 0]); s /= np.linalg.norm(s); L = np.linalg.norm(b - a)
        for q in (1, -1): m.beam(a + s * q * w / 2 + [0, .16, 0], b + s * q * w / 2 + [0, .16, 0], .08, "iron", (1.3, 1.25, 1.2), .10)
        for k in range(int(L / .5)): p = a + d * (k + .5) * .5; m.beam(p - s * w * .75 + [0, .06, 0], p + s * w * .75 + [0, .06, 0], .18, "beam", DARK, .10)
    return m


def minecart(m, at, ry=0., load=(.34, .32, .36)):
    Q = m.frame(at, ry); m.box((1.1, .55, .8), Q(0, .34, 0), "planks", (.9, .74, .6), ry, tile=1., taper=1.15, foot=.7)
    for s in (1, -1):
        for x in (-.32, .32): m.wheel(Q(x, .30, s * .40), .19, ry, .07, IRON, 2, 8, .4)
        m.bm(Q(-.65, .88, s * .47), Q(.65, .88, s * .47), .08, IRON, sl="iron"); m.bm(Q(s * .62, .88, -.47), Q(s * .62, .88, .47), .08, IRON, sl="iron")
    m.rockpile(Q(0, .72, 0), .36, 9, "rock", load, (.12, .22), h=.2); return m


ORE = (.50, .44, .48); COAL = (.34, .32, .36)


def ores(m, at, r, n=8, s=(.16, .36), hot=.2):
    if arch.LOD: return m
    for i in range(n):
        a = m.r.random() * 6.28; q = r * np.sqrt(m.r.random()); k = m.r.uniform(*s); p = V(*at) + [np.cos(a) * q, (1 - q / r) * .4 + k * .3, np.sin(a) * q]
        if m.r.random() < hot: m.lump(p, k * .8, "gold", (1.2, .55, .28), 10, (1, 1.1, 1), cut=True)
        else: m.lump(p, k, "rock", np.array(COAL) * m.r.uniform(.8, 1.2), 10, (1, .8, 1), 1.2, .6)
    return m


@bld("Mine", "mine")
def mine(g):
    m = A(22); z = -2.2
    m.mound((0, 0, z + .5), 3.9 if not g else 4.3, 4.2 if not g else 5.2, 18, "rock", (.72, .68, .70), 2.6, 5, .16, 5, .13)
    m.mound((-3.2, 0, z + .6), 2.4, 2.4, 12, "rock", (.66, .62, .66), 2.4, 8, .2, 4); m.mound((3.4, 0, z - .2), 2.5, 2.7, 12, "rock", (.70, .66, .68), 2.4, 9, .2, 4)
    for a, h, r in ((.9, 1.6, 3.9), (2.0, 1.2, 4.3), (2.6, 2.6, 3.1), (.4, 2.4, 3.3)): m.lump((np.cos(a) * r, h, z + np.sin(a) * r), .30, "gold", (1.2, .55, .28), 12, cut=True)
    # the portal
    pz = z + 3.7
    for zz in (pz, pz - 1.0):
        for s in (1, -1): m.cb((.42, 2.5, .42), (s * 1.15, 0, zz), "beam", OAK, b=.05, tile=1.0)
        m.cb((3.1, .45, .5), (0, 2.45, zz), "beam", OAK, b=.05, tile=1.0, under=True)
    for k in range(6): m.box((.46, .10, 1.5), (-1.25 + k * .5, 2.9, pz - .5), "planks", PINE, skip="", tile=1.2, foot=.8)
    m.face([V(-1, 0, pz - .7), V(1, 0, pz - .7), V(1, 2.5, pz - .7), V(-1, 2.5, pz - .7)], "planks", (.07, .06, .06)); m.lamp((-1.6, 0, pz + .3), 2.3); m.hang((0, 2.86, pz + .28), 0, .55, .75)
    for s in (1, -1): m.bm((s * 1.15, 1.7, pz), (s * .55, 2.45, pz), .16)
    rails(m, [(0, 0, pz - .6), (0, 0, pz + 1.6), (.5, 0, pz + 2.6), (1.5, 0, pz + 3.3)]); minecart(m, (0, .04, pz + 1.1), PI / 2)
    # the winding tower
    ty = 3.7 if not g else 4.6; tz = z - .1; H = 3.6 if not g else 4.4
    for sx in (1, -1):
        for sz in (1, -1): m.bm((sx * 1.35, ty - 1.2, tz + sz * 1.1), (sx * .55, ty + H, tz + sz * .35), .30)
        m.bm((sx * 1.0, ty + H * .4, tz - .8), (sx * 1.0, ty + H * .4, tz + .8), .2)
    for sz in (1, -1): m.bm((-1.05, ty + H * .4, tz + sz * .7), (1.05, ty + H * .4, tz + sz * .7), .2); m.bm((-1.3, ty + .1, tz + sz * 1.0), (.75, ty + H * .75, tz + sz * .5), .14)
    m.cb((1.9, .22, 1.5), (0, ty + H, tz), "planks", PINE, tile=1.2, under=True); m.wheel((0, ty + H + .95, tz), .95, 0, .2, OAK, 4, 16, .16); m.rope((.95, ty + H + .95, tz), (.95, ty - .4, tz + .4), .06)
    for s in (1, -1): m.bm((-.3, ty + H + .2, tz + s * .25), (0, ty + H + .95, tz + s * .2), .14); m.bm((.3, ty + H + .2, tz + s * .25), (0, ty + H + .95, tz + s * .2), .14)
    # the furnace
    fx, fz = 4.0, 2.2; m.cb((1.9, 1.7, 1.7), (fx, 0, fz), "stone", BRICK, tile=1.3); m.cb((1.3, 1.0, 1.2), (fx, 1.7, fz), "stone", BRICK, tile=1.3, b=.2); m.cyl(.45, .34, 2.4, (fx, 2.5, fz - .1), "stone", BRICK, 8, tile=1.2, cap=None); m.ring(.2, .46, 4.8, .2, (fx, 0, fz - .1), "stone", GREY, 8); m.arch((fx, .3, fz + .87), 0, .8, .4, STONE, "stone", "fire", step=False, d=.2, t=.2); m.flame((fx, .4, fz + .95), .5)
    if g: m.cb((3.2, .2, 2.6), (-3.6, 2.3, z + .8), "planks", PINE, tile=1.3, under=True); body(m, 2.6, 1.7, 2.0, (-3.6, 2.5, z + .6), "plaster", PLAS, OAK, False, bays=(2, 2)); m.roof(2.0, 2.8, 1.3, (-3.6, 4.2, z + .6), PI / 2, "roof", ORANGE, .3, wall="plaster", wcol=PLAS); m.win((-3.6, 2.9, z + 1.65), 0, .6, .7); m.arch((3.0, 0, z + 3.0), .5, 1.2, .9, OAK, "beam", "dark", step=False); m.roof(2.4, 2.4, 1.0, (fx, 2.6, fz), 0, "roof", ORANGE, .1, seg=1) if False else None; minecart(m, (1.3, .04, pz + 3.1), .6); m.hoist((-5.0, 0, 1.0), 3.4, 1.4, -.6, "crate")
    # bins of ore and coal
    for x, zz, h in ((-3.6, 3.2, .1), (-1.9, 4.5, .55)):
        for a, b in (((-1.2, -.8), (1.2, -.8)), ((-1.2, .8), (1.2, .8)), ((-1.2, -.8), (-1.2, .8)), ((1.2, -.8), (1.2, .8))): m.bm((x + a[0], .28, zz + a[1]), (x + b[0], .28, zz + b[1]), .14, OAK, .5)
        ores(m, (x, .1, zz), 1.0, 16, hot=h)
    ores(m, (4.6, 0, 4.4), .9, 9, hot=.7); m.barrel((2.7, 0, 1.2)); m.crate((5.1, 0, .6), .7); m.bm((1.9, 0, 1.6), (2.2, 1.3, 1.1), .07, PINE)
    return m


@bld("Ossuary", "ossuary")
def ossuary(g):
    m = A(23); BL = (.92, .86, 1.05); SC = (.72, .66, .92); z = -1.2; VIO = (.9, .55, 1.5); h = 4.2 if not g else 5.2; W, D = 4.4, 7.0
    m.cb((9.6, .4, 10.6), (0, 0, 0), "basalt", BL, tile=1.8, b=.1); m.cb((W + 1.4, .5, D + 1.2), (0, .4, z), "basalt", BL, tile=1.8, b=.1); body(m, W, h, D, (0, .9, z), "basalt", BL, tile=1.8, q=False); m.roof(W, D, 3.4, (0, .9 + h, z), 0, "slate", SC, .25, wall="basalt", wcol=BL, trim=(.6, .55, .7), tsl="iron", barge=.22, finial=(.7, IRON, "iron"))
    for k in range(4):
        zz = z - 2.6 + k * 1.75
        for s in (1, -1):
            m.cb((.9, h - .6, .42), (s * (W / 2 + .35), .9, zz), "basalt", BL, tile=1.8); m.cb((.5, 1.0, .36), (s * (W / 2 + .35), h + .3, zz), "basalt", BL, tile=1.8); m.rcone(.26, 1.2, (s * (W / 2 + .35), h + 1.3, zz), "slate", SC, 6, .4, finial=(.3, IRON, "iron"))
            if k < 3: m.lancet((s * (W / 2 + .03), 1.9, zz + .88), s * PI / 2, .8, 2.3, VIO, frame=BL)
    zf = z + D / 2; m.arch((0, .9, zf + .1), 0, 1.4, 1.7, BL, "basalt", d=.5, fcol=(.6, .5, .75), key="iron"); m.roof(2.2, .9, 1.3, (0, 3.2, zf + .35), 0, "slate", SC, .1, seg=1, wall="basalt", wcol=BL, trim=(.6, .55, .7), tsl="iron", finial=(.4, IRON, "iron"))
    c = V(0, h + 1.1, zf + .05); a = np.arange(16) * PI / 8; m.face([c + V(np.cos(q) * .85, np.sin(q) * .85, 0) for q in a], "lancet", (1.3, .7, 2.1), uv=[(.5 + .3 * np.cos(q), .62 + .26 * np.sin(q)) for q in a])
    for k in range(16): m.beam(c + V(np.cos(a[k]) * .9, np.sin(a[k]) * .9, .04), c + V(np.cos(a[(k + 1) % 16]) * .9, np.sin(a[(k + 1) % 16]) * .9, .04), .16, "marble", (.95, .90, .82))
    for k in range(8): m.beam(c + [0, 0, .04], c + V(np.cos(a[2 * k]) * .85, np.sin(a[2 * k]) * .85, .04), .06, "iron", (.7, .6, .8))
    m.cb((1.5, 1.6, 1.5), (0, .9 + h + 2.3, z - .4), "basalt", BL, tile=1.8); m.rcone(1.0, 4.0, (0, h + 4.8, z - .4), "slate", SC, 8, .5, finial=(.7, IRON, "iron"))
    for s in (1, -1): m.lancet((s * .76, h + 3.4, z - .4), s * PI / 2, .6, 1.2, VIO, frame=BL)
    for s in (1, -1):
        m.cb((1.1, h + 1.6 + (1.6 if g else 0), 1.1), (s * (W / 2 + .1), .4, zf - .1), "basalt", BL, tile=1.8); m.rcone(.8, 2.6, (s * (W / 2 + .1), h + 2.0 + (1.6 if g else 0), zf - .1), "slate", SC, 8, .45, finial=(.55, IRON, "iron")); m.lancet((s * (W / 2 + .1), h - .4, zf + .47), 0, .55, 1.5, VIO, frame=BL)
        m.cyl(.12, .09, 1.5, (s * 1.9, .4, 4.3), "iron", (.7, .65, .8), 6, cap=None); m.lump((s * 1.9, 2.1, 4.3), .24, "cloth", (1.1, .45, 1.9, .3), 12, (1, 1.4, 1)); m.hang((s * 1.35, 3.6, zf + .06), 0, .45, 1.9)
    m.stairs(2.6, 4, (0, 0, 5.4), 0, .22, .33, "basalt", BL)
    # graves and railings
    for x, zz in ((-3.6, 2.4), (3.6, 2.4), (-3.7, .4), (3.7, .4), (3.7, 3.9), (-3.7, 3.9)): m.cb((.7, 1.0, .2), (x, .4, zz), "ashlar", (.72, .70, .80), m.r.normal() * .12, .08, 1.4); m.cb((.9, .1, 1.1), (x, .4, zz + .5), "soil", (.6, .55, .6)); m.lump((x, .55, zz + .45), .11, "marble", (1, .95, .85), 8)
    P = [(-4.7, 5.2), (-1.7, 5.2)], [(1.7, 5.2), (4.7, 5.2)], [(-4.7, 5.2), (-4.7, -5.1)], [(4.7, 5.2), (4.7, -5.1)]
    for a, b in P:
        a, b = V(a[0], .4, a[1]), V(b[0], .4, b[1]); L = np.linalg.norm(b - a); n = int(L / .42)
        for k in range(n + 1): p = a + (b - a) * k / n; big = k % 6 == 0; m.box((.20 if big else .06, 1.25 if big else 1.0, .20 if big else .06), p, "basalt" if big else "iron", (.8, .75, .9) if big else (.55, .5, .62), foot=.8); m.cyl(.09 if big else .05, 0, .22, p + [0, 1.24 if big else 1.0, 0], "iron", (.8, .7, .95), 4, cap=None)
        for y in (.25, .85): m.beam(a + [0, y, 0], b + [0, y, 0], .05, "iron", (.55, .5, .62))
    return m


def crane_stone(m, at, h, reach, ry): return m.hoist(at, h, reach, ry, "stone")


@bld("Quarry", "quarry")
def quarry(g):
    m = A(24); LI = (1.12, 1.06, .96)
    if g:   # benches cut into the hill
        for k, (y, d) in enumerate(((0, 5.0), (1.5, 3.8), (3.0, 2.6), (4.5, 1.5))):
            x = -5.6
            while x < 5.4: w = m.r.uniform(1.3, 2.3); w = min(w, 5.6 - x); m.cb((w - .04, 1.5 + m.r.uniform(-.1, .15), d + m.r.uniform(-.3, .3)), (x + w / 2, y, -5.6 + d / 2), "rock", np.array((1.42, 1.36, 1.24)) * m.r.uniform(.90, 1.08), 0, .12, 3.4); x += w
        m.hoist((-3.4, 4.5, -4.2), 2.8, 2.2, -PI / 2 + .5, "stone", 2.0); m.hoist((3.6, 3.0, -3.4), 3.2, 2.2, -PI / 2 - .4, "stone", 1.8); m.stairs(1.2, 9, (0, 0, .9), 0, .33, .30, "ashlar", LI); m.tree((-5.0, 6.0, -5.2), .7, "oak"); m.tree((4.8, 6.0, -5.2), .8, "oak"); x0, z0, sw = 2.6, 2.4, 4.4
    else: x0, z0, sw = -1.2, -3.0, 7.0
    zs = (z0 - 1.6, z0 + 1.6)
    for x in np.linspace(-sw / 2 + .3, sw / 2 - .3, 3 if g else 4):
        for zz in zs: m.post((x0 + x, 0, zz), 2.6, .30); m.braces(x0 + x, 2.55, zz, (1, -1), l=.5)
    for zz in zs: m.bm((x0 - sw / 2, 2.7, zz), (x0 + sw / 2, 2.7, zz), .28)
    m.roof(3.5, sw, 1.6, (x0, 2.8, z0), PI / 2, "slate", (1.0, 1.0, 1.02), .5, wall="planks", wcol=OAK)
    if not g:
        for s in (1, -1): m.cb((.7, 5.0 if False else 4.6, .8), (x0 + s * (sw / 2 + .1), 0, z0), "stone", STONE, tile=1.4) if s > 0 else None
        m.hoist((3.9, 0, -1.8), 4.4, 2.0, -.9, "stone"); m.box((sw, 2.5, .15), (x0, 0, zs[0]), "planks", OAK, tile=1.4)
    # blocks in rows, a column being cut
    for bx, bz, n, l in ((-3.6, 2.6, 4, 2), (1.0, 3.9, 3, 2) if not g else (-1.2, 4.2, 3, 2), (4.0, 2.6, 3, 3) if not g else (-3.6, 4.6, 2, 1)):
        m.box((n * 1.05 + .3, .16, 1.6), (bx, 0, bz), "planks", OAK, tile=1.2)
        for lv in range(l):
            for k in range(n - lv):
                for q in (0, 1):
                    if m.r.random() > .12: m.cb((.96, .72, .70), (bx + (k - (n - lv - 1) / 2) * 1.03, .16 + lv * .74, bz + (q - .5) * .76), "plaster", np.array((1.04, 1.02, 1.0)) * m.r.uniform(.90, 1.08), m.r.normal() * .03, .06, 1.6)
    p = V(x0 - .4, 0, z0 + .3); m.cb((2.2, .6, .7), p, "planks", OAK, tile=1.2); m.cyl(.36, .32, 1.8, p + [.9, 1.0, 0], "marble", MARB, 12, M=rot("z", PI / 2), foot=1., cap="marble", tile=2.4); m.column((x0 + 1.9, 0, z0 - .2), 1.7, .32, "marble", MARB)
    m.rockpile((-5.0, 0, -.2), 1.0, 12, "rock", (1.35, 1.28, 1.18), (.18, .42)); m.rockpile((.2, 0, 1.6), .7, 9, "rock", (1.35, 1.28, 1.18), (.12, .28)); wagon(m, (.6, 0, .6) if not g else (-2.6, 0, 2.0), .4, False, "stone"); m.barrel((4.9, 0, 4.7)); m.bm((-1.8, 0, 1.3), (-1.4, 1.2, 1.1), .08, PINE)
    return m


def drum(m, at, ry=0., r=.75):
    Q = m.frame(at, ry); a = np.arange(17) * PI / 8; w = .5
    for k in range(16): p, q = [V(np.cos(a[i]) * r, np.sin(a[i]) * r, 0) for i in (k, k + 1)]; m.face([Q(*(p + [0, 0, w])), Q(*(p - [0, 0, w])), Q(*(q - [0, 0, w])), Q(*(q + [0, 0, w]))], "planks", (1.0, .42, .30), tile=1.); [m.beam(Q(*(p * 1.03 + [0, 0, z])), Q(*(q * 1.03 + [0, 0, z])), .10, "gold") for z in (w, -w)]
    for s in (1, -1): f = [Q(np.cos(b) * r * .96, np.sin(b) * r * .96, s * w * 1.02) for b in a[:-1]]; m.face(f if s > 0 else f[::-1], "cloth", (1.08, .96, .76), tile=1.4)
    for s in (1, -1): m.bm(Q(s * .7, -r - .35, -.4), Q(s * .5, -.2, -.4), .14, DARK); m.bm(Q(s * .7, -r - .35, .4), Q(s * .5, -.2, .4), .14, DARK)
    m.lump(Q(0, 0, w * 1.03), .2, "gold", WHITE, 12, (1, 1, .3)); return m


@bld("RallyHall", "rallyhall")
def rally(g):
    m = A(25); W, D = 8.2, 6.4; z = -1.6; col = (.92, .62, .58) if not g else ORANGE; S1 = (.90, .86, .84)
    m.cb((11.4, 1.0, 9.4), (0, 0, -.6), "stone", S1, tile=1.7, b=.1); m.cb((11.7, .16, 9.7), (0, .92, -.6), "ashlar", CREAM, tile=1.8); y = 1.05
    body(m, W, 2.7, D, (0, y, z), "stone", S1, tile=1.7); m.hip(D, W, 1.3, (0, y + 2.7, z), PI / 2, "roof", col, .75, top=.46, hips=True); body(m, W - 3.6, 1.2, D - 3.6, (0, y + 3.7, z), "planks", (1.0, .5, .38), DARK, False, bays=(4, 2), brace=False); m.roof(D - 3.4, W - 3.2, 1.9, (0, y + 4.85, z), PI / 2, "roof", col, .5, wall="planks", wcol=(1.0, .5, .38), trim=(.62, .30, .24), finial=(.8,), flare=.3)
    # the porch
    m.box((3.0, 3.2, .9), (0, y, z + D / 2 + .3), "stone", S1, tile=1.7, skip="b"); m.roof(3.2, 2.4, 1.3, (0, y + 3.1, z + D / 2 + .1), 0, "roof", col, .35, wall="planks", wcol=(1.0, .5, .38), trim=(.62, .30, .24), seg=1, finial=(.6,)); m.arch((0, y, z + D / 2 + .77), 0, 1.7, 1.4, CREAM, key="gold", step=False); shield(m, (0, y + 3.65, z + D / 2 + 1.36), 0, .45)
    for x in (-3.3, -2.2, 2.2, 3.3): m.win((x, y + 1.1, z + D / 2 + .02), 0, .55, 1.1, DARK); 
    for s in (1, -1):
        m.hang((s * 2.75, y + 2.6, z + D / 2 + .06), 0, .5, 1.9); drum(m, (s * 3.6, y + 1.05, 2.5), 0, .8)
        for zz in (3.5, -4.6):
            H = 3.4 if not g else 4.6; m.cb((1.15, H, 1.15), (s * 5.0, 0, zz), "stone", S1, tile=1.6, b=.09); m.cb((1.45, .28, 1.45), (s * 5.0, H, zz), "ashlar", CREAM, under=True); m.cb((.9, .4, .9), (s * 5.0, H + .28, zz), "stone", S1); m.brazier((s * 5.0, H + .68, zz), .15, 1.15, stem=False); m.hang((s * 5.0, H - .3, zz + .6), 0, .6, 1.8 if not g else 2.6)
        m.cb((.5, 1.5, 2.2), (s * 1.95, 0, 5.0), "stone", S1, tile=1.6); m.cb((.65, .16, 2.4), (s * 1.95, 1.5, 5.0), "ashlar", CREAM)
    m.stairs(3.3, 6, (0, 0, 5.95), 0, .17, .30, "flag", CREAM)
    if g: m.box((3.2, 1.6, .06), (0, y + 3.0, z + D / 2), "frieze", WHITE, tile=1.6) if False else None; [statue(m, (s * 1.95, 1.66, 5.6), .95, "ashlar", CREAM) for s in (1, -1)]
    return m


@bld("Sanctum", "sanctum")
def sanctum(g):
    m = A(26); R0 = 6.8; IV = (.92, .89, .82); GO = WHITE
    for k in range(5): m.ring(0 if k == 4 else R0 - .5 - k * .52, R0 - k * .48, k * .24, .26, (0, 0, 0), "marble", np.array(IV) * (.94 + .015 * k), 40, 2.4, top="marble")
    y = 1.2; r = 3.35; H = 4.6 if not g else 5.2; rc = 4.35
    m.cyl(r, r, H, (0, y, 0), "marble", np.array(IV) * .97, 28, tile=2.4, cap=None, foot=.8); m.ring(r * .9, r + .14, y, .5, (0, 0, 0), "marble", IV, 28, 2.4)
    n = 16
    for k in range(n):
        a = (k + .5) * 2 * PI / n; p = V(np.cos(a) * rc, y, np.sin(a) * rc); m.column(p, H - .1, .235, "marble", IV, 12, cap="marble", gild=True)
    for k in range(n):
        a = k * 2 * PI / n
        if k in (4,): continue    # the door
        if k % 2 == 0: m.lancet((np.cos(a) * r, y + 1.0, np.sin(a) * r), PI / 2 - a, .85, 2.7, WHITE, frame=IV)
        else: m.hang((np.cos(a) * r, y + 3.9, np.sin(a) * r), PI / 2 - a, .62, 2.3)
    m.arch((0, y, r - .05), 0, 1.7, 2.1, IV, "marble", fcol=(1.5, 1.1, .7), d=.5, key="gold", step=False)
    # the entablature, the gallery, the drum and the golden dome
    t = y + H; m.ring(r * .8, rc + .42, t - .12, .50, (0, 0, 0), "marble", IV, 32, 2.4); m.cyl(rc + .45, rc + .45, .30, (0, t, 0), "frieze", WHITE, 32, tile=.30 * 4 / 1.0, cap=None, foot=1); fix_frieze(m, .30); m.ring(r * .8, rc + .62, t + .36, .26, (0, 0, 0), "marble", IV, 32, 2.4)
    for k in range(32):
        a = k * 2 * PI / 32; b = (k + 1) * 2 * PI / 32; q = rc + .36
        if k % 4 == 0: m.cb((.42, .85, .42), (np.cos(a) * q, t + .6, np.sin(a) * q), "marble", IV, PI / 2 - a, .04, 2.4); m.lump((np.cos(a) * q, t + 1.62, np.sin(a) * q), .19, "gold", GO, 14); 
        else: m.cyl(.10, .08, .6, (np.cos(a) * q, t + .6, np.sin(a) * q), "marble", IV, 6, cap=None)
        m.beam((np.cos(a) * q, t + 1.24, np.sin(a) * q), (np.cos(b) * q, t + 1.24, np.sin(b) * q), .24, "marble", IV, .14, tile=2.4)
    rd = 3.0; hd = 1.9 if not g else 2.5; m.cyl(rd, rd, hd, (0, t + .6, 0), "marble", IV, 28, tile=2.4, cap=None, foot=.75)
    for k in range(12): a = k * 2 * PI / 12 + PI / 12; m.lancet((np.cos(a) * (rd - .02), t + .85, np.sin(a) * (rd - .02)), PI / 2 - a, .72, hd - .45, WHITE, frame=IV); b = a + PI / 12; m.cyl(.15, .14, hd, (np.cos(b) * (rd + .08), t + .6, np.sin(b) * (rd + .08)), "marble", IV, 8, cap=None)
    u = t + .6 + hd; m.ring(rd * .7, rd + .40, u - .05, .32, (0, 0, 0), "marble", IV, 32, 2.4); m.ring(rd * .7, rd + .22, u + .27, .16, (0, 0, 0), "gold", GO, 32); dh = 2.75 if not g else 3.1; m.dome(rd + .06, dh, (0, u + .40, 0), "gold", GO, 32, 9, 1.5, 12, (1.12, 1.05, .95), ribw=.17)
    v = u + .40 + dh; m.ring(.01, .72, v - .12, .22, (0, 0, 0), "marble", IV, 14, 2.4)
    for k in range(6): a = k * PI / 3; m.cyl(.09, .08, .8, (np.cos(a) * .5, v + .1, np.sin(a) * .5), "marble", IV, 6, cap=None)
    m.lump((0, v + .5, 0), .30, "magma", (1.6, 1.3, .9, .5), 12); m.ring(.01, .68, v + .88, .16, (0, 0, 0), "marble", IV, 14, 2.4); m.dome(.62, .62, (0, v + 1.04, 0), "gold", GO, 12, 4, 1.2); m.finial((0, v + 1.58, 0), .95, (1.15, 1.1, 1))
    # the great stair and its fires
    m.stairs(3.0, 7, (0, 0, R0 + .12), 0, .172, .34, "marble", IV, .55, "marble")
    for s in (1, -1): m.cb((.85, 1.75, .85), (s * 1.8, 0, R0 - .35), "marble", IV, b=.06, tile=2.4); m.brazier((s * 1.8, 1.75, R0 - .35), .1, 1.0, "gold", stem=False)
    for a in ((.25, PI - .25, -.9, PI + .9) if not g else (.25, PI - .25, -.9, PI + .9, -PI / 2, .65, PI - .65)):
        p = V(np.cos(a) * (R0 - .7), .45, np.sin(a) * (R0 - .7)); m.cb((.9, 1.2, .9), p, "marble", IV, PI / 2 - a, .06, 2.4)
        if g: statue(m, p + [0, 1.2, 0], .95, "gold", GO, True, PI / 2 - a)
        else: m.lump(p + [0, 1.55, 0], .42, "leaf", (.75, 1.1, .55), 12, (1, .9, 1))
    return m


def fix_frieze(m, h):
    """The last cylinder wears the frieze band: its picture runs once from foot to head."""
    u = m.u[-1]; n = len(u) // 2; u[:n, 1] = 1.; u[n:, 1] = 0.; return m


@bld("SiegeWorkshop", "siegeworkshop")
def siege(g):
    if g: return siege_grand()
    m = A(27); col = RED if not g else ORANGE; W, D = 8.4, 7.0; z = -1.4
    m.cb((W + .6, .2, D + .4), (0, 0, z), "planks", PINE, tile=1.5)
    xs = (-W / 2 + .3, -W / 6, W / 6, W / 2 - .3)
    for x in xs:
        for zz in (z - D / 2 + .3, z, z + D / 2 - .3):
            if abs(x) < 2 and zz > z - 2: continue
            m.post((x, .1, zz), 3.3, .40); m.braces(x, 3.4, zz, (-np.sign(x),), l=.9); m.braces(x, 3.4, zz, (1, -1) if zz == z else (-1 if zz > z else 1,), ax="z", l=.9)
    for x in (xs[0], xs[-1]): m.bm((x, 3.5, z - D / 2 - .3), (x, 3.5, z + D / 2 + .3), .40)
    # trusses: the open gable shows its timber
    h = 3.1
    for zz in (z - D / 2 + .3, z, z + D / 2 - .3):
        m.bm((-W / 2, 3.55, zz), (W / 2, 3.55, zz), .34); m.bm((0, 3.6, zz), (0, 3.6 + h - .2, zz), .28)
        for s in (1, -1): m.bm((s * W / 2, 3.6, zz), (0, 3.6 + h - .1, zz), .30); m.bm((0, 4.0, zz), (s * W / 4, 3.6 + h / 2 - .1, zz), .2); m.bm((s * W / 4, 3.6, zz), (s * W / 4, 3.6 + h / 2, zz), .18)
    m.roof(W, D, h, (0, 3.75, z), 0, "shingle" if not g else "roof", (.86, .72, .60) if not g else col, .6, trim=OAK, finial=(.6,), seg=3); m.box((W - .4, 3.1, .15), (0, .15, z - D / 2 + .25), "planks", (.95, .8, .65), tile=1.5, foot=.7)
    if g:
        for s in (1, -1): m.box((.5, 2.4, D - 1.5), (s * (W / 2 - .1), .1, z - .4), "stone", STONE, tile=1.6, skip="b"); m.win((s * (W / 2 + .17), 1.0, z - .4), s * PI / 2, .7, .8)
        m.roof(2.2, D - 1.6, 1.3, (-W / 2 - .4, 2.2, z - .4), 0, "roof", col, .1, one=-1, ridge=False, barge=.12); m.hang((-1.8, 4.6, z + D / 2 + .1), 0, .7, 2.2); m.hang((1.8, 4.6, z + D / 2 + .1), 0, .7, 2.2)
    # a trebuchet on the bench, half dressed
    c = V(-.4, .2, z + 1.3)
    for s in (1, -1): m.bm(c + [s * .9, .15, -1.7], c + [s * .9, .15, 1.7], .26); m.bm(c + [s * .9, .2, -1.2], c + [s * .75, 2.4, 0], .2); m.bm(c + [s * .9, .2, 1.2], c + [s * .75, 2.4, 0], .2); [m.wheel(c + [s * 1.15, .38, q], .44, PI / 2, .14) for q in (-1.3, 1.3)]
    for q in (-1.6, 0, 1.6): m.bm(c + [-.95, .2, q], c + [.95, .2, q], .2)
    m.bm(c + [-.95, 2.4, 0], c + [.95, 2.4, 0], .2, DARK); m.bm(c + [0, 1.5, -1.3], c + [0, 3.35, 2.5], .22, PINE); m.cb((.9, .8, .7), c + [0, .75, -1.35], "iron", IRON); 
    # wheels on the wall, balls, timber, the crane
    for k in range(3): m.wheel((-3.0 + k * 1.35 + (3.3 if k == 2 else 0), 1.3 + .0 * k, z - D / 2 + .45), .60, 0, .14)
    n = 0
    for lv in range(3):
        for i in range(4 - lv):
            for j in range(3 - lv): m.lump((3.0 + (i + lv * .5) * .52, .3 + lv * .42, 3.6 + (j + lv * .5) * .52), .27, "stone", np.array(GREY) * m.r.uniform(.8, 1.05), 18, tile=1.2)
    m.logs((-3.6, .05, 4.4), .1, 3, 3.0, .24); m.planks((.4, .05, 4.6), -.15, 5, 2.4, 1.0); m.hoist((4.9, 0, .8), 5.0, 1.9, -PI / 2 + .5, "ball", 2.6); m.wheel((-5.0, .62, 2.0), .62, 1.2, .14); m.wheel((-4.75, .60, 2.35), .60, 1.0, .14); m.barrel((1.9, .05, 3.0)); m.crate((2.6, .05, 2.6), .7, .4); anvil(m, (-1.9, .06, 3.3), .3)
    return m


def siege_grand():
    """The Grand workshop: a stone arsenal with a gate a siege tower can roll through, two crowned towers, and the tower itself waiting outside
    with a trebuchet, wound and ready."""
    m = A(27); col = ORANGE; W, D = 7.0, 6.4; z = -2.2; zf = z + D / 2; H = 4.6
    m.cb((12.0, .24, 11.4), (0, 0, 0), "flag", CREAM, tile=2.0); base(m, W + .5, D + .5, .6, (0, .2, z)); body(m, W, H, D, (0, .7, z), "stone", STONE, tile=1.7)
    m.roof(W, D, 3.0, (0, .7 + H, z), 0, "roof", col, .5, wall="planks", wcol=OAK, trim=OAK, finial=(.7,), seg=3)
    m.cb((2.0, 1.5, 2.0), (0, 7.4, z - .3), "planks", OAK, tile=1.2); m.hip(2.2, 2.2, 1.7, (0, 8.9, z - .3), 0, "roof", col, .25, finial=(.8,)); [m.arch((0, 7.75, z - .3 + 1.03), 0, .8, .5, OAK, "beam", "dark", step=False, d=.12, t=.14)]
    m.arch((0, .3, zf + .12), 0, 3.0, 2.6, CREAM, "ashlar", "dark", d=.6, n=11, t=.52, key="gold", step=False)
    for s in (1, -1):   # the gate leaves stand open
        m.cb((1.35, 3.1, .16), (s * 2.25, .3, zf + 1.05), "planks", PINE, -s * .95, .03, tile=1.1); [m.bm((s * 1.72, .3 + h, zf + .42), (s * 2.78, .3 + h, zf + 1.78), .12, IRON, sl="iron") for h in (.6, 2.3)]
        m.tower(1.45, 7.0, (s * 4.15, .2, zf - .35), "ashlar", CREAM, 14, ("roof", col, 1.35), bat=True, win=3); m.hang((s * 4.15, 5.7, zf + 1.12), 0, .9, 2.8)
        m.box((1.5, 2.6, 3.6), (s * (W / 2 + .7), .2, z - .8), "stone", STONE, tile=1.6, skip="b"); m.roof(1.7, 3.8, 1.2, (s * (W / 2 + .7), 2.8, z - .8), 0, "roof", col, .15, one=s, ridge=False, barge=.12); [m.win((s * (W / 2 + 1.47), 1.1, z - .8 + q), s * PI / 2, .7, .8) for q in (-1.0, 1.0)]
    chimney(m, (W / 2 - .7, 4.2, z - 1.8), 4.4, .9)
    # the siege tower: three storeys on wheels, hides on its face, a drawbridge
    c = V(-3.4, .24, 3.7); w = 1.0
    for a in (-1, 1):
        for b in (-1, 1): m.bm(c + [a * w, .3, b * w], c + [a * w * .82, 6.0, b * w * .82], .24, OAK)
        for q in (-.75, .75): m.wheel(c + [a * 1.28, .48, q], .50, PI / 2, .18)
    for k, h in enumerate((.55, 2.2, 3.9, 5.6)):
        e = w * (1 - .03 * h) + .12; m.cb((e * 2, .16, e * 2), c + [0, h, 0], "planks", PINE, tile=1.1, under=True)
        if k < 3: m.box((e * 1.9, 1.3, .10), c + [0, h + .18, e * .92], "planks", (.95, .74, .56), tile=1.0, skip="", foot=.8); [m.box((.10, 1.3, e * 1.8), c + [a * e * .92, h + .18, 0], "planks", (.88, .70, .54), tile=1.0, skip="", foot=.8) for a in (1, -1)]; m.hang(c + [0, h + 1.35, e * .92 + .08], 0, .62, 1.15, pole=False)
    m.cb((1.5, 1.7, .12), c + [0, 5.7, .92], "planks", OAK, tile=1.); [m.cb((.42, .5, .14), c + [q, 7.4, .92], "planks", OAK, tile=1.) for q in (-.54, 0, .54)]; m.flag(c + [0, 7.4, -.3], 1.7, 1.2)
    # the trebuchet, its arm drawn down
    t = V(2.9, .24, 3.5)
    for s in (1, -1): m.bm(t + [s * .95, .2, -1.9], t + [s * .95, .2, 1.9], .28); m.bm(t + [s * .95, .3, -1.3], t + [s * .7, 3.6, 0], .24); m.bm(t + [s * .95, .3, 1.3], t + [s * .7, 3.6, 0], .24); [m.wheel(t + [s * 1.22, .44, q], .50, PI / 2, .16) for q in (-1.5, 1.5)]
    for q in (-1.8, 0, 1.8): m.bm(t + [-1, .25, q], t + [1, .25, q], .22)
    m.bm(t + [-.95, 3.6, 0], t + [.95, 3.6, 0], .24, DARK); m.bm(t + [0, 5.1, -1.5], t + [0, .9, 2.7], .28, PINE); m.cb((1.3, 1.2, 1.0), t + [0, 3.6, -1.7], "iron", IRON); m.bm(t + [0, 5.0, -1.5], t + [0, 4.6, -1.7], .2, DARK); m.lump(t + [0, .55, 1.4], .34, "stone", np.array(GREY), 18)
    n = 0
    for lv in range(3):
        for i in range(3 - lv):
            for j in range(3 - lv): m.lump((5.2 + (i + lv * .5) * .46 - .5, .5 + lv * .38, 5.0 - (j + lv * .5) * .46), .25, "stone", np.array(GREY) * m.r.uniform(.8, 1.05), 18, tile=1.2)
    m.logs((-.2, .24, 5.0), PI / 2 + .1, 2, 2.2, .2); m.wheel((-1.35, .8, 2.3), .60, .5, .14); m.barrel((1.0, .24, 2.6)); m.crate((.6, .24, 4.4), .7, .4); anvil(m, (-1.0, .24, 3.3), .3); return m


@bld("Stables", "stables")
def stables(g):
    m = A(28); W = 11.4; z = -2.7; col = RED if not g else ORANGE
    base(m, W + .3, 4.0, .4, (0, 0, z)); body(m, W, 2.5, 3.7, (0, .3, z), "planks" if not g else "plaster", (1.0, .86, .70) if not g else PLAS, OAK, bool(g), bays=(6, 2), brace=False); m.roof(3.7, W + .1, 2.3, (0, 2.8, z), PI / 2, "thatch" if not g else "roof", (1.0, .93, .84) if not g else col, .6, wall="planks", wcol=(1.0, .86, .70), sag=.04)
    for k in range(6):
        x = -4.7 + k * 1.88
        m.face([V(x - .68, .4, z + 1.95), V(x + .68, .4, z + 1.95), V(x + .68, 2.3, z + 1.95), V(x - .68, 2.3, z + 1.95)], "planks", (.12, .09, .07)); m.cb((1.4, 1.0, .12), (x, .35, z + 2.0), "planks", (1.12, .84, .58), b=.03, tile=1.); m.bm((x - .62, .42, z + 2.08), (x + .62, 1.28, z + 2.08), .10); m.bm((x - .68, 1.32, z + 2.06), (x + .68, 1.32, z + 2.06), .10)
        if k in (1, 4): horse_head(m, (x, 1.5, z + 1.9), [(.46, .24, .13), (.86, .80, .72)][k == 4])
    dormer(m, (0, 3.5, z + 1.1), 0, 1.6, 1.0, sl="thatch" if not g else "roof", col=(1.0, .93, .84) if not g else col, wall="planks"); m.lump((0, 3.75, z + 1.5), .5, "hay", PINE, 14, (1.2, .7, .7)); m.bm((0, 5.0, z + 1.0), (0, 5.0, z + 2.6), .14)
    if g: m.cb((1.6, 1.4, 1.6), (0, 4.8, z), "ashlar", CREAM); m.hip(1.8, 1.8, 1.6, (0, 6.2, z), 0, "roof", col, .15, finial=(.6,)); [m.arch((0, 5.0, z + .82), 0, .6, .5, CREAM, fill="dark", step=False, d=.14, t=.14)]; [dormer(m, (x, 3.5, z + 1.1), 0, col=col) for x in (-3.4, 3.4)]; [m.hang((x, 2.6, z + 1.95), 0, .5, 1.6) for x in (-1.9, 1.9)]; chimney(m, (4.4, 4.0, z - .5), 1.5)
    m.box((11.2, .08, 6.0), (0, 0, 2.4), "soil", (1.75, 1.50, 1.12), tile=2.4)
    for a, b in (((-5.6, -.6), (-5.6, 5.5)), ((5.6, 5.5), (5.6, -.6)), ((-5.6, 5.5), (-1.1, 5.5)), ((1.1, 5.5), (5.6, 5.5))): m.fence(a, b, 1.05, PINE if False else OAK)
    m.bm((-1.1, .9, 5.5), (1.1, .9, 5.5), .12, PINE)
    m.cb((2.2, .6, .9), (-4.0, 0, 1.6), "stone", STONE, tile=1.3); m.box((1.9, .02, .62), (-4.0, .60, 1.6), "plaster", (.16, .42, .52)); m.cb((2.0, .5, .8), (3.8, 0, 1.0), "planks", OAK); m.lump((3.8, .55, 1.0), .45, "hay", PINE, 14, (1.8, .5, .7))
    for x in (4.9, -5.0): m.cyl(.5, .5, .8, (x + .4, .5, -.2), "hay", PINE, 10, M=rot("z", PI / 2), cap="hay", foot=1.)
    return m


def horse_head(m, at, col):
    horse(m, V(*at) - [0, 1.0, .2], 0, col, .95, front=True)


def horse(m, at, ry, col, s=1., front=False, kind="horse"):
    if arch.LOD and front: return m
    """A standing beast out of soft limbs: horse, cow or sheep; it reads at the game's distance."""
    Q = m.frame(at, ry); q = lambda *p: Q(*(np.array(p) * s)); col = np.array(col); dk = col * .55; T = lambda P, R, c=col, sl="plaster", n=7: m.tube([q(*p) for p in P], [np.array(r) * s if np.ndim(r) else r * s for r in R], sl, c, n)
    if kind == "sheep":
        for p, r in (((0, .62, -.18), .34), ((0, .64, .16), .32), ((0, .74, 0), .30)): m.lump(q(*p), r * s, "cloth", np.array((1.12, 1.08, 1.0)), 9, (1, .95, 1.1), .8, .6)
        T([(0, .74, .40), (0, .72, .62)], [.13, .09], (.24, .2, .18))
        for x in (.14, -.14):
            for z in (.22, -.26): T([(x, .4, z), (x, 0, z)], [.05, .045], (.24, .2, .18), n=5)
        return m
    cow = kind == "cow"
    if not front:
        T([(0, 1.12, -.72), (0, 1.14, -.42), (0, 1.08, 0), (0, 1.12, .40), (0, 1.10, .62)], [(.24, .28), (.30, .33), (.29, .33), (.29, .34), (.20, .26)])
        for x in (.17, -.17):
            T([(x, 1.0, .46), (x, .62, .44), (x * 1.02, .32, .48), (x, .05, .46)], [.12, .085, .055, .07], n=5); T([(x, 1.05, -.56), (x * 1.05, .66, -.52), (x, .36, -.68), (x, .05, -.62)], [.16, .10, .055, .07], n=5)
        T([(0, 1.28, -.78), (0, 1.0, -.96), (0, .52, -.94)], [.05, .08 if not cow else .03, .05], dk)
    if cow: T([(0, 1.20, .55), (0, 1.22, .86), (0, 1.12, 1.22)], [(.18, .24), (.16, .19), (.11, .13)]); [T([(x, 1.34, .84), (x * 2.2, 1.48, .88)], [.04, .015], (1.0, .95, .8), n=4) for x in (.12, -.12)]; return m
    T([(0, 1.18, .48), (0, 1.48, .74), (0, 1.78, .92), (0, 1.86, 1.02)], [(.16, .26), (.12, .20), (.10, .14), (.10, .12)]); T([(0, 1.86, .94), (0, 1.76, 1.16), (0, 1.62, 1.42)], [(.10, .13), (.09, .11), (.07, .08)]); T([(0, 1.42, .52), (0, 1.72, .74), (0, 1.96, .92)], [(.035, .10), (.04, .12), (.03, .08)], dk, n=5)
    for x in (.07, -.07): T([(x, 1.92, .96), (x * 1.2, 2.06, .96)], [.035, .01], n=4)
    return m


@bld("Storehouse", "storehouse")
def store(g):
    m = A(29); col = RED if not g else ORANGE; W, D = 5.6, 7.4; z = -1.2; x0 = 0 if not g else 2.2
    m.cb((11.0, .24, 10.6), (0, 0, 0), "flag", CREAM, tile=2.0); base(m, W + .5, D + .5, .6, (x0, .2, z)); body(m, W, 2.8, D, (x0, .7, z), "stone", STONE, tile=1.7); body(m, W - .1, 1.5, D - .1, (x0, 3.5, z), "plaster", PLAS, OAK, False, bays=(4, 5)); m.roof(W, D, 3.0, (x0, 5.0, z), 0, "roof", col, .45, wall="planks", wcol=OAK, finial=(.55,), seg=3)
    zf = z + D / 2; m.arch((x0, .4, zf + .1), 0, 2.4, 1.6, CREAM, "ashlar", d=.5, t=.42, n=9, key="gold"); m.arch((x0, 5.15, zf + .03), 0, 1.1, .7, OAK, "beam", "dark", step=False, t=.16, d=.2); m.bm((x0, 7.0, zf - .4), (x0, 7.0, zf + 1.7), .24); m.wheel((x0, 6.8, zf + 1.5), .24, PI / 2, .1, DARK, 2, 8, .5); m.rope((x0, 6.8, zf + 1.5), (x0, 4.3, zf + 1.5)); m.crate((x0, 3.6, zf + 1.5), .75, .3); m.rope((x0 - .3, 4.3, zf + 1.4), (x0, 4.9, zf + 1.5)); m.rope((x0 + .3, 4.3, zf + 1.6), (x0, 4.9, zf + 1.5))
    for s in (1, -1): m.hang((x0 + s * 2.1, 3.3, zf + .08), 0, .55, 1.9); m.win((x0 + s * 1.9, 3.85, zf + .02), 0, .6, .7, OAK, SHUT)
    # lean-tos full of goods
    for s in ((1, -1) if not g else (1,)):
        X = x0 + s * (W / 2); L = D - 1.6
        for k in range(3): m.post((X + s * 2.0, .2, z - L / 2 + .3 + k * (L - .6) / 2), 1.9, .24); 
        m.bm((X + s * 2.0, 2.45, z - L / 2), (X + s * 2.0, 2.45, z + L / 2), .24); nc = 5
        for c in range(nc):
            f = lambda t, l=0.: (X + s * (2.45 - 2.45 * t), 2.45 + 1.25 * t + l + .1); (xa, ya), (xb, yb) = f(c / nc, .05), f((c + 1) / nc)
            for i in range(2): za, zb = z - L / 2 - .3 + (L + .6) * i / 2, z - L / 2 - .3 + (L + .6) * (i + 1) / 2; q = [V(xa, ya, zb), V(xa, ya, za), V(xb, yb, za), V(xb, yb, zb)]; q = q if s > 0 else [q[1], q[0], q[3], q[2]]; m.strip(*q, "roof", col, c, 1.55, V(0, .06 + (.1 if c == 0 else 0), 0))
        for k in range(4): m.crate((X + s * 1.0, .24, z - 2.4 + k * 1.15), .85, .1 * k) if k % 2 == 0 else m.sacks((X + s * 1.1, .24, z - 2.4 + k * 1.15), 5)
        m.barrel((X + s * 1.6, .24, z + 2.4), 1.1); m.barrel((X + s * .9, .24, z + 2.6), 1.1)
    if g:
        m.tower(1.75, 6.6, (-1.9, .2, 1.2), "ashlar", CREAM, 14, ("roof", col, 1.05), bat=False); m.hang((-1.9, 5.6, 3.0), 0, .85, 2.4); body(m, 4.6, 3.0, 4.0, (-3.0, .5, -2.6), "ashlar", CREAM, tile=1.8); m.roof(4.0, 4.6, 2.2, (-3.0, 3.5, -2.6), PI / 2, "roof", col, .4, wall="ashlar", wcol=CREAM); [m.arch((x, .5, -.55), 0, .9, .9, CREAM, fill="window", step=False) for x in (-4.4,)]; m.hoist((-4.8, .2, 1.4), 4.2, 1.5, PI / 2 + 1.2, "crate")
    wagon(m, (-2.6 if not g else -3.4, .2, 4.4), .15, False); m.sacks((-2.4 if not g else -3.2, 1.1, 4.4), 6); m.crate((2.7, .24, 4.2), .9, .2); m.crate((3.6, .24, 4.5), .75, .7); m.crate((2.9, 1.14, 4.2), .6, .6); m.barrel((4.6, .24, 3.8), 1.15); m.barrel((1.7, .24, 4.7), 1.0)
    return m


@bld("StormHarbor", "stormharbor")
def harbor(g):
    m = A(30); WH = (.93, .94, .94); z = -1.4; TE = (1.0, 1.05, 1.05)
    m.cb((11.4, .7, 8.4), (0, 0, z), "ashlar", GREY, tile=1.9, b=.1); y = .7; body(m, 6.4, 3.6, 4.6, (-.8, y, z), "marble", WH, tile=2.2, q=False); m.cb((6.9, .3, 5.1), (-.8, y + 3.6, z), "marble", WH, under=True); m.cyl(2.35, 2.3, 1.1, (-.8, y + 3.9, z), "marble", WH, 18, tile=2.2, cap=None); m.ring(.01, 2.55, y + 4.9, .22, (-.8, 0, z), "marble", WH, 18); m.dome(2.35, 2.6, (-.8, y + 5.1, z), "copper", TE, 20, 8, 1.8, 10, (1, 1, 1.05), ribsl="marble"); m.finial((-.8, y + 7.6, z), .9)
    for k in range(8): a = k * PI / 4; m.lancet((-.8 + np.cos(a) * 2.32, y + 4.0, z + np.sin(a) * 2.32), PI / 2 - a, .5, .85, (.7, 1.0, 1.3), frame=WH)
    for s in (1, -1): m.cb((1.5, 4.4, 1.5), (-.8 + s * 2.9, y, z + 1.9), "marble", WH, tile=2.2); m.dome(.85, 1.0, (-.8 + s * 2.9, y + 4.4, z + 1.9), "copper", TE, 10, 5, 1.5); m.finial((-.8 + s * 2.9, y + 5.3, z + 1.9), .5); m.hang((-.8 + s * 2.9, y + 3.7, z + 2.68), 0, .75, 2.2); m.lancet((-.8 + s * 1.55, y + .9, z + 2.33), 0, .6, 1.9, (.7, 1.0, 1.3), frame=WH)
    m.arch((-.8, y, z + 2.35), 0, 1.5, 1.7, WH, "marble", key="gold", step=False, fcol=(.8, .9, 1.0)); shield(m, (-.8, y + 3.15, z + 2.5), 0, .42)
    # the storm light
    lx, lz = 4.0, z - .9; H = 7.6 if not g else 9.4; m.cb((2.4, 1.2, 2.4), (lx, y, lz), "ashlar", GREY, tile=1.8); m.cyl(1.0, .72, H - 1.9, (lx, y + 1.2, lz), "marble", WH, 14, tile=2.2, cap=None); [m.ring(.4, .99 - .06 * k, y + 2.6 + k * 1.7, .3, (lx, 0, lz), "copper", TE, 14) for k in range(3 if not g else 4)]; T = y + H - .7; m.ring(.01, 1.15, T, .25, (lx, 0, lz), "marble", WH, 14); m.cyl(.5, .5, 1.1, (lx, T + .25, lz), "cloth", (.55, 1.25, 1.7, .3), 10, cap=None); [m.cyl(.06, .06, 1.1, (lx + np.cos(a) * .72, T + .25, lz + np.sin(a) * .72), "gold", WHITE, 5, cap=None) for a in np.arange(6) * PI / 3]; m.rcone(1.05, 1.2, (lx, T + 1.35, lz), "copper", TE, 12, finial=(.6,))
    # the quay, water, a boat
    m.box((11.4, .02, 2.8), (0, .06, 4.4), "plaster", (.16, .42, .52), tile=3.0); m.box((9.4, .22, 1.7), (-.8, .62, 3.6), "planks", PINE, tile=1.3, skip="", grain=(0, 0, 1))
    for x in np.linspace(-5.2, 3.6, 6): m.cyl(.17, .15, 1.6, (x, -.2, 4.35), "bark", (.8, .7, .62), 7, cap="logend"); m.cyl(.19, .19, .12, (x, 1.1, 4.35), "gold", WHITE, 7, cap=None)
    boat(m, (-3.0, .1, 5.3), PI / 2 - .1, 1.05, True); m.hoist((4.6, .6, 3.4), 3.0, 1.3, 1.9, "crate"); m.barrel((1.6, .84, 3.4)); m.crate((2.5, .84, 3.4), .7, .3); m.crate((.7, .84, 3.3), .55, .8); m.stairs(2.0, 3, (-.8, 0, 3.6), 0, .23, .3, "marble", WH) if False else None
    if g: boat(m, (2.4, .1, 5.4), PI / 2 + .1, .8, True); [m.tower(.8, 4.6, (s * 5.0, 0, 2.3), "marble", WH, 10, ("copper", TE, 1.3), win=2, bat=False) for s in (1, -1)]
    return m


def boat(m, at, ry, s=1., sail=True, col=HOUSE):
    Q = m.frame(at, ry); n = 7; L = 4.2 * s; zs = np.linspace(-L / 2, L / 2, n + 1); w = lambda z: (.78 * (1 - abs(z / (L / 2)) ** 2.6) + .04) * s; k = lambda z: .34 * s * (z / (L / 2)) ** 2
    for i in range(n):
        a, b = zs[i], zs[i + 1]
        for q in (1, -1):
            o = [Q(q * w(a) * .5, -.1 + k(a), a), Q(q * w(b) * .5, -.1 + k(b), b), Q(q * w(b), .58 * s + k(b) * 1.3, b), Q(q * w(a), .58 * s + k(a) * 1.3, a)]; m.face(o[::-1] if q > 0 else o, "planks", (.95, .70, .50), tile=1., grain=rot("y", ry) @ V(0, 0, 1)); m.face(o if q > 0 else o[::-1], "planks", (.60, .46, .36), tile=1., grain=rot("y", ry) @ V(0, 0, 1)); m.beam(o[3], o[2], .09 * s, "beam", (1.0, .80, .6))
        m.face([Q(w(a) * .6, .12 * s + k(a), a), Q(w(b) * .6, .12 * s + k(b), b), Q(-w(b) * .6, .12 * s + k(b), b), Q(-w(a) * .6, .12 * s + k(a), a)][::-1], "planks", (.8, .64, .5), tile=1.)
    for z in (-1.0 * s, .8 * s): m.box((1.25 * s, .07, .28 * s), Q(0, .42 * s, z), "planks", PINE, ry)
    if sail:
        m.bm(Q(0, 0, .1), Q(0, 3.9 * s, .1), .11 * s); m.bm(Q(-1.15 * s, 3.4 * s, .16), Q(1.15 * s, 3.4 * s, .16), .08 * s)
        for r in range(4):
            y0, y1 = (3.4 - r * .62) * s, (3.4 - (r + 1) * .62) * s; z0, z1 = [.18 + .42 * s * np.sin(q / 4 * PI * .9) for q in (r, r + 1)]; c = (1.12, 1.05, .92, .62) if r in (0, 2) else (*col[:3], .75)
            q = [Q(-1.1 * s, y1, z1), Q(1.1 * s, y1, z1), Q(1.1 * s, y0, z0), Q(-1.1 * s, y0, z0)]; m.face(q, "cloth", c, tile=1.2); m.face(q[::-1], "cloth", c, tile=1.2)
        m.flag(Q(0, 3.9 * s, .1), .7 * s, .6 * s, ry, col, fin=False, fh=.3)
    return m


@bld("Temple", "temple")
def temple(g):
    m = A(31); IV = (.92, .89, .81); W, D = (5.2, 7.2) if not g else (5.6, 8.2); z = -1.3; h = 4.2 if not g else 5.0; col = RED if not g else ORANGE
    m.cb((W + 4.2, .4, D + 3.0), (0, 0, z + .7), "marble", np.array(IV) * .95, tile=2.4, b=.09); m.cb((W + 1.2, .5, D + 1.0), (0, .4, z), "marble", IV, tile=2.4, b=.08); y = .9
    body(m, W, h, D, (0, y, z), "marble", IV, tile=2.2, q=False); m.roof(W, D, 3.5, (0, y + h, z), 0, "roof", col, .3, wall="marble", wcol=IV, trim=(1, 1, 1), tsl="gold", barge=.26, finial=(.95,), seg=3); zf = z + D / 2
    for k in range(4):
        zz = z - D / 2 + .6 + k * (D - 1.2) / 3
        for s in (1, -1):
            m.cb((.7, h - .5, .5), (s * (W / 2 + .3), y, zz), "marble", IV, tile=2.2); m.cb((.5, .9, .42), (s * (W / 2 + .22), y + h - .5, zz), "marble", IV, tile=2.2); m.cyl(.24, 0, .7, (s * (W / 2 + .22), y + h + .4, zz), "gold", WHITE, 6, cap=None)
            if k < 3: m.lancet((s * (W / 2 + .02), y + .9, zz + (D - 1.2) / 6), s * PI / 2, 1.0, 2.7, WHITE, frame=IV)
    c = V(0, y + h + .55, zf + .08); a = np.arange(20) * PI / 10; R = 1.0; m.face([c + V(np.cos(q) * R, np.sin(q) * R, 0) for q in a], "lancet", WHITE, uv=[(.5 + .32 * np.cos(q), .62 + .27 * np.sin(q)) for q in a])
    for k in range(20): m.beam(c + V(np.cos(a[k]) * R * 1.08, np.sin(a[k]) * R * 1.08, .05), c + V(np.cos(a[(k + 1) % 20]) * R * 1.08, np.sin(a[(k + 1) % 20]) * R * 1.08, .05), .22, "gold")
    for k in range(10): m.beam(c + V(np.cos(a[2 * k]) * .3, np.sin(a[2 * k]) * .3, .05), c + V(np.cos(a[2 * k]) * R, np.sin(a[2 * k]) * R, .05), .08, "gold")
    m.lump(c + [0, 0, .06], .28, "gold", WHITE, 14, (1, 1, .4))
    # the porch
    m.arch((0, y, zf + .12), 0, 1.7, 1.7, IV, "marble", d=.55, key="gold", step=False)
    for s in (1, -1): m.column((s * 1.55, y - .5, zf + 1.35), 3.2, .22, "marble", IV, 12, gild=True); m.hang((s * 2.0, y + h - .5, zf + .06), 0, .6, 2.3); m.cb((.9, 1.4, .9), (s * 2.9, 0, zf + 2.4), "marble", IV, tile=2.2); m.brazier((s * 2.9, 1.4, zf + 2.4), .1, 1.0, "gold", stem=False)
    m.roof(3.7, 1.9, 1.5, (0, y + 2.7, zf + .75), 0, "roof", col, .2, wall="marble", wcol=IV, trim=(1, 1, 1), tsl="gold", seg=1, barge=.2, finial=(.6,)); m.stairs(3.2, 5, (0, 0, zf + 2.75), 0, .178, .30, "marble", IV)
    for s in (1, -1):
        H = h + 1.4 + (2.4 if g else 0); m.cb((1.25, H, 1.25), (s * (W / 2 + .1), y, zf - .35), "marble", IV, tile=2.2, b=.08); m.cb((1.55, .22, 1.55), (s * (W / 2 + .1), y + H, zf - .35), "gold", WHITE, under=True); m.hip(1.25, 1.25, 2.4, (s * (W / 2 + .1), y + H + .2, zf - .35), 0, "roof", col, .1, trim=None, finial=(.65,)); m.lancet((s * (W / 2 + .1), y + H - 1.7, zf + .30), 0, .6, 1.4, WHITE, frame=IV); m.tree((s * 4.1, .4, .4), 1.1); m.tree((s * 4.1, .4, -2.4), 1.1)
    if g: m.cyl(1.2, 1.2, 1.2, (0, y + h + 2.6, z - 1.6), "marble", IV, 12, cap=None); m.dome(1.3, 1.4, (0, y + h + 3.8, z - 1.6), "gold", WHITE, 14, 6, 1.4, 8); m.finial((0, y + h + 5.1, z - 1.6), .7)
    return m


def tent_a(m, at, ry, w=2.0, d=2.4, h=1.7, col=(1.0, .22, .16), house=True):
    """A ridge tent with a parted front."""
    Q = m.frame(at, ry); c = (*col, .75) if house else (*col, .62); c = HOUSE if house else c; n = 3
    for s in (1, -1):
        for j in range(n):
            z0, z1 = -d / 2 + d * j / n, -d / 2 + d * (j + 1) / n; sg = lambda z: -.10 * h * (1 - (2 * z / d) ** 2); f = lambda t, z: Q(s * (w / 2 * (1 - t) + .10 * w * np.sin(PI * t) * -.4), h * t + sg(z) * t, z)
            for a, b in ((0., .5), (.5, 1.)): q = [f(a, z1), f(a, z0), f(b, z0), f(b, z1)]; q = q if s > 0 else q[::-1]; nn = rot("y", ry) @ V(s * .8, .6, 0); m.face(q, "cloth", c, tile=1.2, n=nn, shade=[.82 + .18 * a] * 2 + [.82 + .18 * b] * 2 if s > 0 else [.82 + .18 * b] * 2 + [.82 + .18 * a] * 2)
        for e in (1, -1): q = [Q(s * w / 2, 0, e * d / 2), Q(0, h, e * d / 2), Q(s * w * (.16 if e > 0 else 0), 0, e * d / 2)]; q = q if s * e > 0 else q[::-1]; m.face(q, "cloth", (*np.array(c[:3]) * .84, c[3]), tile=1.2); m.face(q[::-1], "cloth", (*np.array(c[:3]) * .5, c[3]), tile=1.2)
        m.rope(Q(s * w / 2 * .5, h * .5, 0), Q(s * (w / 2 + .5), 0, 0), .03)
    m.face([Q(-w * .16, 0, d / 2 - .06), Q(w * .16, 0, d / 2 - .06), Q(0, h * .95, d / 2 - .06)], "planks", (.14, .10, .09)); m.bm(Q(0, h - .05, -d / 2 - .2), Q(0, h - .05, d / 2 + .25), .10, PINE); return m


def pavilion(m, at, r=1.9, h=1.9, col=HOUSE, n=12):
    at = V(*at); a = np.arange(n + 1) * 2 * PI / n; f = lambda k, q, y: at + V(np.cos(a[k]) * q, y, np.sin(a[k]) * q); wh = (1.12, 1.05, .94, .62)
    for k in range(n):
        c = col if k % 2 == 0 else wh; nn = V(np.cos(a[k] + PI / n), .1, np.sin(a[k] + PI / n))
        if k != n // 4: m.face([f(k + 1, r, 0), f(k, r, 0), f(k, r * 1.02, h), f(k + 1, r * 1.02, h)], "cloth", c, tile=1.2, shade=[.72, .72, 1, 1], n=nn)
        prev = (r * 1.16, h - .08)
        for q, y in ((r * .62, h + .52), (r * .28, h + 1.15), (.06, h + 1.9)): m.face([f(k + 1, prev[0], prev[1]), f(k, prev[0], prev[1]), f(k, q, y), f(k + 1, q, y)], "cloth", c, tile=1.2, n=V(np.cos(a[k] + PI / n) * .5, .86, np.sin(a[k] + PI / n) * .5)); prev = (q, y)
        m.face([f(k + 1, r * 1.17, h - .32), f(k, r * 1.17, h - .32), f(k, r * 1.16, h - .06), f(k + 1, r * 1.16, h - .06)], "frieze", WHITE, uv=[(1, 1), (0, 1), (0, 0), (1, 0)])
    m.flag(at + [0, h + 1.8, 0], 1.3, .8, .4, col if len(col) == 4 else HOUSE); return m


@bld("WarCamp", "warcamp")
def warcamp(g):
    m = A(32); col = RED if not g else ORANGE; Z = 5.2
    pts = [(-1.7, Z), (-5.3, Z), (-5.6, 1.6), (-5.6, -3.4), (-4.2, -5.2), (4.2, -5.2), (5.6, -3.4), (5.6, 1.6), (5.3, Z), (1.7, Z)]; m.palisade(pts, 1.9)
    for x, z in pts[1:-1:2]: m.cb((.8, 2.4, .8), (x, 0, z), "beam", DARK, tile=1.); m.brazier((x, 2.4, z), .1, .7, stem=False)
    for s in (1, -1):
        H = 3.4 if not g else 4.6; m.cb((1.9, H, 1.9), (s * 2.0, 0, Z - .3), "stone", STONE, tile=1.6, b=.09); m.cb((2.2, .28, 2.2), (s * 2.0, H, Z - .3), "ashlar", CREAM, under=True)
        for a in (-.8, 0, .8):
            for b in (-.8, .8): m.cb((.42, .5, .32), (s * 2.0 + a, H + .28, Z - .3 + b), "stone", STONE); m.cb((.32, .5, .42), (s * 2.0 + b, H + .28, Z - .3 + a), "stone", STONE) if a == 0 else None
        for a in (-.7, .7):
            for b in (-.7, .7): m.post((s * 2.0 + a, H + .28, Z - .3 + b), 1.3, .14, OAK, False)
        m.hip(1.8, 1.8, 1.5, (s * 2.0, H + 1.55, Z - .3), 0, "roof", col, .3, finial=(.5,)); m.hang((s * 2.0, H - .3, Z + .68), 0, .7, 2.1); m.slit((s * 2.0, 1.2, Z + .66), 0)
    m.box((2.2, .9, .8), (0, 2.7, Z - .3), "stone", STONE, tile=1.6, skip=""); m.crenel((-1.0, Z), (1.0, Z), 3.6, step=.7, h=.4); m.arch((0, 0, Z + .12), 0, 1.7, 1.75, STONE, "stone", None, step=False)
    for k in range(5): m.box((.09, 1.1, .09), (-.68 + k * .34, 2.0, Z - .1), "iron", IRON, skip=""); m.cyl(.0, .07, .2, (-.68 + k * .34, 1.8, Z - .1), "iron", IRON, 4, cap=None)
    for y in (2.2, 2.6): m.bm((-.8, y, Z - .1), (.8, y, Z - .1), .07, IRON, sl="iron")
    pavilion(m, (0, 0, -2.4), 1.9 if not g else 2.4, 2.0)
    for x, z, a in ((-3.9, -2.6, .9), (3.9, -2.6, -.9), (-4.0, .2, 1.3), (4.0, .2, -1.3), (-3.6, 2.7, 1.7), (3.8, 2.8, -1.8)): tent_a(m, (x, .05, z), a, 1.9, 2.3, 1.6, house=not g or z > -1, col=(1.1, 1.02, .88))
    f = V(0, 0, 1.4); m.rockpile(f, .75, 9, "rock", GREY, (.16, .24), h=.05); [m.bm(f + [np.cos(a) * .5, .05, np.sin(a) * .5], f + [np.cos(a) * -.1, .7, np.sin(a) * -.1], .12, DARK) for a in (0, 2.1, 4.2)]; m.flame(f + [0, .15, 0], .85); m.flame(f + [.15, .15, .1], .6)
    m.cb((1.9, .7, 1.0), (-1.9, .05, .2), "planks", PINE, .4, .04, 1.2); m.face([V(-2.6, .78, .1), V(-1.5, .78, .6), V(-1.2, .78, .2), V(-2.3, .78, -.3)], "cloth", (1.05, .92, .70), tile=1.); rack(m, (2.0, .05, -.6), -.5, 6); drum(m, (2.2, 1.0, 2.4), -.4, .6); m.barrel((-2.0, .05, 3.2)); m.crate((-1.4, .05, 3.6), .7, .4); shield(m, (-1.55, .55, -.35), .4, .35)
    return m


@bld("Watchtower", "watchtower")
def watch(g):
    m = A(33); col = RED if not g else ORANGE; H = 6.6 if not g else 8.0; r = 1.55 if not g else 1.9; S = (1.0, .95, .86)
    m.mound((0, 0, 0), 3.4, .9, 16, "rock", (.92, .88, .82), 2.2, 4, .4, 3, .12); y = .55
    m.cyl(r * 1.55, r * 1.12, 1.3, (0, y - .4, 0), "ashlar", np.array(S) * .94, 14, tile=1.8, cap=None, foot=.75); m.cyl(r * 1.10, r * .88, H - 1.3, (0, y + .9, 0), "ashlar", S, 14, tile=1.8, cap=None); m.ring(r * .8, r * 1.12, y + H * .5, .22, (0, 0, 0), "ashlar", np.array(S) * 1.08, 14)
    T = y + H - .4; R = r * 1.65
    for k in range(10): a = k * 2 * PI / 10; d = V(np.cos(a), 0, np.sin(a)); m.bm(d * r * .9 + [0, T - 1.2, 0], d * R * .96 + [0, T, 0], .20); m.post(d * R * .92 + [0, T + .2, 0], 2.2, .19, OAK, False); e = V(np.cos(a + PI * .2), 0, np.sin(a + PI * .2)); m.bm(d * R * .95 + [0, T + 1.05, 0], e * R * .95 + [0, T + 1.05, 0], .13); m.bm(d * R * .92 + [0, T + 2.3, 0], e * R * .92 + [0, T + 2.3, 0], .18); m.box((R * .56, .72, .08), (d + e) / 2 * R * 1.0 + [0, T + .25, 0], "planks", PINE, PI / 2 - a - PI / 10, tile=1.1, skip="")
    m.ring(.01, R, T, .22, (0, 0, 0), "planks", PINE, 20, 1.2); m.cyl(r * .72, r * .72, 2.4, (0, T + .1, 0), "plaster", PLAS, 12, tile=2.2, cap=None); m.rcone(R + .35, R * 1.25, (0, T + 2.35, 0), "roof", col, 16, finial=(.8,)); m.flag((0, T + 2.3 + R * 1.25 + .7, 0), 1.7, 1.2, .4)
    m.arch((0, y, r * 1.38), 0, 1.0, 1.35, CREAM, "ashlar", d=.7, key="gold"); m.roof(1.7, 1.4, .8, (0, y + 2.1, r * 1.45), 0, "roof", col, .15, seg=1, barge=.14); m.stairs(1.6, 3, (0, 0, r * 1.38 + 1.55), 0, .19, .34)
    for k, a in enumerate((.6, 2.4, 1.2, 2.9)): m.slit((np.cos(a) * r * .99, y + 2.0 + k * 1.1, np.sin(a) * r * .99), PI / 2 - a, .7, .2, S)
    m.hang((r * .55, T - .7, r * .80), .5, .85, 2.6); m.lump((R * .5, T + 1.9, R * .5), .24, "gold", WHITE, 14, (1, 1.2, 1)); c = V(-R * .55, T + 1.1, R * .72); m.beam(c, c + V(-.4, .15, .9), .16, "gold"); m.bm(c + [0, -.9, 0], c, .1); m.brazier((R * .75, T + .2, -R * .1), .8, .6)
    if g: body(m, 2.6, 2.2, 2.4, (2.7, .3, 1.0), "ashlar", CREAM, tile=1.8); m.roof(2.4, 2.8, 1.5, (2.7, 2.5, 1.0), 0, "roof", col, .3, wall="plaster", wcol=PLAS); m.arch((2.7, .3, 2.25), 0, .8, 1.0, CREAM); 
    m.crate((-2.4, .3, 1.8), .7, .4); m.barrel((-1.7, .3, 2.4)); m.logs((-2.6, .2, -1.0), .6, 2, 1.6, .16)
    return m


# ------------------------------------------------------------------------------------------------ the city's ring
@bld("Wall", "wall")
def wall(g):
    """10.8 m along z; the open country is at +x and -x alike."""
    m = A(34); L = 10.8; S = (1.0, .94, .84); m.box((2.6, .7, L), (0, 0, 0), "ashlar", np.array(S) * .92, tile=1.9, foot=.7, taper=.97, skip="fkb"); m.box((2.2, 2.55, L), (0, .7, 0), "ashlar", S, tile=1.9, foot=.9, skip="fkb"); m.cb((2.5, .18, L), (0, 1.9, 0), "ashlar", np.array(S) * 1.08, tile=1.9, b=.05) if False else None
    for s in (1, -1):
        for k in range(12): m.box((.34, .38, .34), (s * 1.18, 2.62, -L / 2 + (k + .5) * L / 12), "ashlar", np.array(S) * .9, tile=1.8, foot=.6)
        m.cb((.5, .34, L), (s * 1.12, 2.98, 0), "ashlar", np.array(S) * 1.05, tile=1.9, b=.05, under=True)
        for k in range(8): m.cb((.46, .62 + m.r.uniform(-.03, .03), L / 8 * .60), (s * 1.12, 3.32, -L / 2 + (k + .5) * L / 8), "ashlar", np.array(S) * m.r.uniform(.94, 1.08), 0, .06, 1.8)
    m.box((1.8, .02, L), (0, 3.26, 0), "flag", S, tile=2.); 
    for s in (1, -1): [m.slit((s * 1.10, 1.3, zz), s * PI / 2, .75, .18, S) for zz in (-3.6, 0, 3.6)]
    return m


@bld("Tower", "tower")
def towerm(g):
    m = A(35); S = (1.0, .94, .84); m.tower(2.0, 4.9, (0, 0, 0), "ashlar", S, 14, None, .8, 1.8, True, 4, True, .36, 1.1); m.cyl(1.6, 1.6, .9, (0, 5.3, 0), "plaster", PLAS, 12, cap=None, tile=2.2)
    for k in range(8): a = k * PI / 4; m.post((np.cos(a) * 1.95, 5.35, np.sin(a) * 1.95), 1.0, .16, OAK, False)
    m.rcone(2.62, 2.5, (0, 6.2, 0), "roof", RED, 16, finial=(.7,)); m.arch((0, .1, 2.2), 0, .85, 1.05, CREAM, d=.4); m.hang((0, 4.4, 2.0), 0, .65, 1.9)
    return m


@bld("Gatehouse", "gatehouse")
def gatehouse(g):
    """The way through runs along x (+x outside), 11.5 m wide along z."""
    m = A(36); S = (1.0, .94, .84); q = A(37)
    for s in (1, -1):
        x = s * 3.75; q.cb((3.7, 1.0, 5.0), (x, 0, 0), "ashlar", np.array(S) * .92, tile=1.9, b=.14, foot=.75); q.cb((3.3, 5.6, 4.5), (x, 1.0, 0), "ashlar", S, tile=1.9, b=.10); q.cb((3.7, .4, 4.9), (x, 6.6, 0), "ashlar", np.array(S) * 1.06, tile=1.9, under=True)
        for k in range(5):
            for e in (1, -1): q.box((.3, .42, .3), (x - 1.4 + k * .7, 6.18, e * 2.38), "ashlar", np.array(S) * .9, foot=.6)
        for e in (1, -1): q.crenel((x - 1.7, e * 2.2), (x + 1.7, e * 2.2), 7.0, step=.85, sl="ashlar", col=S); q.crenel((x + e * 1.62, -2.0), (x + e * 1.62, 2.0), 7.0, step=.85, sl="ashlar", col=S)
        body(q, 2.7, 1.1, 3.6, (x, 7.0, 0), "plaster", PLAS, OAK, False, bays=(3, 3), brace=False); q.hip(2.8, 3.8, 2.3, (x, 8.05, 0), 0, "roof", RED, .5, finial=(.6,))
        for e in (1, -1): q.slit((x, 2.6, e * 2.26), 0 if e > 0 else PI, 1.0, .22, S); q.slit((x, 4.6, e * 2.26), 0 if e > 0 else PI, 1.0, .22, S); q.hang((s * 2.75 if False else x, 6.0, e * 2.28 + 0), 0 if e > 0 else PI, .9, 2.9) if e > 0 else None
    q.box((4.4, 2.2, 3.4), (0, 4.0, 0), "ashlar", S, tile=1.9, skip=""); q.cb((4.4, .3, 3.9), (0, 6.0, 0), "ashlar", np.array(S) * 1.06, tile=1.9, under=True)
    for e in (1, -1): q.crenel((-2.0, e * 1.75), (2.0, e * 1.75), 6.3, step=.85, sl="ashlar", col=S); q.arch((0, 0, e * 1.62), 0 if e > 0 else PI, 2.9, 2.7, S, "ashlar", None, d=.6, n=11, t=.45, step=False, key="gold"); shield(q, (0, 5.25, e * 1.78), 0 if e > 0 else PI, .5)
    for s in (1, -1): q.box((.12, 4.3, 3.2), (s * 1.98, 0, 0), "ashlar", np.array(S) * .75, tile=1.9)
    # the doors stand open, the grating is up
    for s in (1, -1): R = rot("y", s * 1.2); q.box((1.4, 3.6, .16), V(s * 1.35, 0, 1.9 + .55), "door", WHITE, M=R, tile=1.4) if False else q.face([V(s * 1.44, 0, 1.9), V(s * 1.62, 0, 3.2), V(s * 1.62, 3.4, 3.2), V(s * 1.44, 3.9, 1.9)][:: 1 if s < 0 else -1], "door", WHITE, uv=[(0, 1), (1, 1), (1, .1), (0, 0)][:: 1 if s < 0 else -1]); q.face([V(s * 1.44, 0, 1.9), V(s * 1.62, 0, 3.2), V(s * 1.62, 3.4, 3.2), V(s * 1.44, 3.9, 1.9)][:: -1 if s < 0 else 1], "planks", OAK, tile=1.2)
    for k in range(6): q.box((.12, .9, .12), (-1.2 + k * .48, 3.3, .3), "iron", IRON, skip="")
    for s in (1, -1): q.brazier((s * 2.15, 0, 2.9), 1.4, .9)
    return m.put(q, (0, 0, 0), PI / 2)


# ================================================================================================= the world map
def shrink(m, k, uv=.8):
    """A thing drawn in people's metres made smaller for the map; its tiles stay a little larger than they should."""
    for q in range(len(m.p)): m.p[q] = m.p[q] * k; m.u[q] = m.u[q] * (uv if m.u2[q][0, 0] not in (SL["door"], SL["window"], SL["lancet"], SL["frieze"]) else 1)
    return m


def grow(m, k): return shrink(m, k, 1.0)


@bld("CityWalls", "city_walls", True)
def city_walls():
    """The ring of a map city: radius 9.4, floor at .30, gate to +z."""
    m = A(41); S = (.98, .91, .80); R = 9.0; n = 10; an = [PI / 2 + PI / n + k * 2 * PI / n for k in range(n)]
    P = [V(np.cos(a) * R, 0, np.sin(a) * R) for a in an]
    for k in range(n):
        a, b = P[k], P[(k + 1) % n]; gate = k == n - 1; d = (b - a) / np.linalg.norm(b - a); L = np.linalg.norm(b - a); ry = np.arctan2(-d[2], d[0]); mid = (a + b) / 2
        if not gate:
            m.box((L, .45, 1.65), mid - [0, .25, 0], "ashlar", np.array(S) * .9, ry, tile=1.9, foot=.65, skip="blr", taper=.98); m.box((L, 2.0, 1.4), mid + [0, .2, 0], "ashlar", S, ry, tile=1.9, foot=.85, skip="btlr"); m.box((L, .02, 1.2), mid + [0, 2.18, 0], "stone", (1.0, .95, .86), ry, tile=1.6); f = m.frame(mid, ry)
            for s in (1, -1):
                m.cb((L, .24, .34), f(0, 2.12, s * .66), "ashlar", np.array(S) * 1.05, ry, .04, 1.9, under=True); nb = 5 if not arch.LOD else 3
                for q in range(nb): m.cb((L / nb * .56, .46, .30), f((q + .5) / nb * L - L / 2, 2.36, s * .66), "ashlar", np.array(S) * m.r.uniform(.95, 1.08), ry, .05, 1.9)
        else:
            f = m.frame(mid, ry); m.box((L, 1.5, 1.7), mid + [0, 1.7, 0], "ashlar", S, ry, tile=1.9, skip=""); m.roof(1.7, L - 1.4, .9, mid + [0, 3.2, 0], ry + PI / 2, "roof", RED, .28, course=.5, per=2.0, finial=None)
            for s in (1, -1): m.arch(f(0, 0, s * .82), ry + (0 if s > 0 else PI), 1.7, 1.15, CREAM, "ashlar", None if s < 0 else "door", d=.36, n=9, t=.34, step=False, key="gold"); [m.box(((L - 2.3) / 2, 1.8, 1.7), f(q * (L + 2.3) / 4, 0, 0), "ashlar", S, ry, tile=1.9, skip="tb", foot=.8) for q in (1, -1)] if s > 0 else None
            m.hang(f(-1.45, 3.0, -.9), ry + PI, .6, 1.7); m.hang(f(1.45, 3.0, -.9), ry + PI, .6, 1.7)
    for k, p in enumerate(P):
        big = k in (0, n - 1); r = .98 if big else .84; h = 3.5 if big else 2.95
        m.cyl(r * 1.28, r * 1.06, .7, p - [0, .25, 0], "ashlar", np.array(S) * .9, 12, tile=1.9, cap=None, foot=.65); m.cyl(r * 1.04, r, h - .45, p + [0, .45, 0], "ashlar", S, 12, tile=1.9, cap=None); m.ring(.1, r + .24, h, .42, p, "ashlar", np.array(S) * 1.05, 12, 1.9)
        for q in range(0 if arch.LOD else 8): a = (q + .5) * PI / 4; m.box((.42, .34, .22), p + [np.cos(a) * (r + .12), h + .42, np.sin(a) * (r + .12)], "ashlar", S, PI / 2 - a, tile=1.9, skip="b", foot=.9)
        m.cyl(r * .8, r * .8, .5, p + [0, h + .4, 0], "plaster", (.62, .5, .4), 10, cap=None); m.rcone(r + .42, r * 1.75, p + [0, h + .78, 0], "roof", RED, 12, .5, 2.0, .06, finial=(.5,)); d = p / np.linalg.norm(p); m.slit(p + d * r * 1.0 + [0, 1.5, 0], np.arctan2(d[0], d[2]), .6, .16, S)
        if k % 2 == 0: m.flag(p + [0, h + .7 + r * 1.75, 0], 1.3, .95, .5, fh=.55)
    return m


@bld("GreatHall", "great_hall", True)
def great_hall():
    """The lord's keep at the back of the square, front to +z, about 5.6 x 3.4."""
    m = A(42); base(m, 9.0, 5.4, .5); body(m, 8.4, 3.0, 4.8, (0, .4, 0), "ashlar", CREAM, tile=1.9); m.roof(4.8, 8.6, 2.9, (0, 3.4, 0), PI / 2, "roof", RED, .45, course=.55, per=2.0, wall="ashlar", wcol=CREAM, finial=(.7,))
    m.box((3.2, 4.4, 1.2), (0, .2, 2.6), "ashlar", CREAM, tile=1.9, skip="bt"); m.roof(3.2, 1.8, 1.9, (0, 4.6, 2.5), 0, "roof", RED, .3, course=.55, per=2.0, wall="plaster", wcol=PLAS, seg=1, finial=(.6,)); m.arch((0, .3, 3.2), 0, 1.6, 1.6, CREAM, key="gold", n=7); m.hang((-1.15, 4.2, 3.2), 0, .7, 2.4); m.hang((1.15, 4.2, 3.2), 0, .7, 2.4)
    for x in (-3.1, 3.1): m.lancet((x, 1.1, 2.42), 0, 1.0, 2.1); dormer(m, (x, 4.0, 1.3), 0)
    for s in (1, -1): m.tower(1.25, 6.4, (s * 4.4, 0, -1.6), "ashlar", CREAM, 10, ("roof", RED, 1.7), win=1); m.flag((s * 4.4, 10.2, -1.6), 1.8, 1.3, .4)
    m.stairs(2.4, 3, (0, 0, 4.4), 0, .17, .36); return shrink(m, .56)


@bld("PassFortress", "pass_fortress", True)
def pass_fortress():
    """A wall across the notch: 30 m along x, front (the rim) to +z, the way through at x = 0."""
    m = A(43); S = (.80, .78, .80); SC = (.80, .86, 1.0); T = 2.2
    def run(x0, x1, h=4.6, d=2.4, z=0.):
        L = x1 - x0; x = (x0 + x1) / 2; m.box((L, 1.2, d + .6), (x, -.6, z), "ashlar", np.array(S) * .85, tile=T, foot=.55, skip="blr", taper=1.); m.box((L, h - .6, d), (x, .6, z), "ashlar", S, tile=T, foot=.8, skip="blr"); n = max(2, int(round(L / 1.35)))
        for s in (1, -1):
            m.cb((L, .34, .5), (x, h - .05, z + s * d / 2), "ashlar", np.array(S) * 1.12, 0, .06, T, under=True)
            for k in range(n): m.cb((L / n * .58, .72, .44), (x0 + (k + .5) * L / n, h + .28, z + s * d / 2), "ashlar", np.array(S) * m.r.uniform(1.0, 1.15), 0, .07, T)
            for k in range(n): m.box((.3, .5, .4), (x0 + (k + .5) * L / n, h - .5, z + s * (d / 2 + .12)), "ashlar", np.array(S) * .85, tile=T, foot=.6)
        for k in range(1, n, 3): m.slit((x0 + (k + .5) * L / n, 2.2, z + d / 2 + .02), 0, .9, .2, S)
    run(-11.6, -5.2); run(5.2, 11.6)
    def tow(x, z, w, h, roof=2.6, fl=True):
        m.cb((w + .7, 1.6, w + .7), (x, -.6, z), "ashlar", np.array(S) * .85, 0, .2, T, foot=.55); m.cb((w, h - 1.0, w), (x, 1.0, z), "ashlar", S, 0, .12, T); m.cb((w + .7, .5, w + .7), (x, h, z), "ashlar", np.array(S) * 1.1, 0, .08, T, under=True)
        for k in range(4):
            for e in (1, -1): q = (k - 1.5) * (w + .3) / 4; m.cb((.62, .72, .42), (x + q, h + .5, z + e * (w / 2 + .14)), "ashlar", np.array(S) * 1.08, 0, .06, T); m.cb((.42, .72, .62), (x + e * (w / 2 + .14), h + .5, z + q), "ashlar", np.array(S) * 1.08, 0, .06, T)
        m.cb((w - .7, 1.5, w - .7), (x, h + .4, z), "planks", (.72, .58, .48), 0, .05, 1.8); m.hip(w - .1, w - .1, roof, (x, h + 1.8, z), 0, "slate", SC, .45, course=.6, per=2.4, finial=(.8, IRON, "iron")); [m.slit((x, h * f, z + w / 2 + .02), 0, .95, .24, S) for f in (.40, .66)]
        if fl: m.flag((x, h + 1.8 + roof + .5, z), 2.0, 1.5, .4, fh=.85)
    tow(-4.0, .2, 3.6, 7.0); tow(4.0, .2, 3.6, 7.0); tow(-11.6, 0, 3.2, 6.0, 2.3); tow(11.6, 0, 3.2, 6.0, 2.3)
    m.box((4.6, 2.6, 2.8), (0, 3.6, .1), "ashlar", S, tile=T, skip=""); m.crenel((-2.1, 1.45), (2.1, 1.45), 6.2, step=1.0, h=.7, sl="ashlar", col=S, tile=T); m.crenel((-2.1, -1.25), (2.1, -1.25), 6.2, step=1.0, h=.7, sl="ashlar", col=S, tile=T)
    for s in (1, -1): m.arch((0, 0, .1 + s * 1.42), 0 if s > 0 else PI, 3.0, 2.3, np.array(S) * 1.15, "ashlar", None, d=.6, n=9, t=.55, step=False, key="iron"); m.box((.7, 3.7, 2.7), (s * 1.85, 0, .1), "ashlar", S, tile=T, skip="tb", foot=.7); m.hang((s * 4.0, 6.5, 2.05), 0, 1.3, 3.6); m.brazier((s * 2.3, 0, 2.7), 1.6, 1.3)
    for k in range(7): m.box((.14, 2.3, .14), (-1.35 + k * .45, 2.6, .9), "iron", (.8, .8, .9), skip="", foot=1); m.cyl(0, .10, .3, (-1.35 + k * .45, 2.32, .9), "iron", (.8, .8, .9), 4, cap=None)
    for y in (3.0, 3.7): m.box((3.0, .13, .13), (0, y, .9), "iron", (.8, .8, .9), skip="", foot=1)
    # the living rock it is built into
    for s in (1, -1):
        for x, z, r, h, sd in ((14.4, .6, 3.4, 7.6, 3), (13.4, 3.4, 2.4, 4.4, 5), (13.2, -3.2, 2.6, 5.2, 7)): m.mound((s * x, -1.0, z), r, h, 9, "rock", (.86, .82, .80), 4.0, sd + (s > 0) * 10, .30, 4, .10)
    m.box((3.4, .05, 8.4), (0, .02, 1.6), "stone", (.95, .9, .84), tile=2.0)
    for x, z in ((-2.6, 5.2), (2.6, 5.4), (-6.8, 3.0), (7.2, 3.2), (-9.0, 2.6)): m.rockpile((x, -.1, z), .9, 6, "rock", (.80, .78, .78), (.22, .5), h=.2)
    for s in (1, -1): m.bm((s * 2.6, 0, 4.2), (s * 3.9, 1.8, 5.2), .2); m.bm((s * 3.7, 0, 4.2), (s * 2.9, 1.8, 5.2), .2); m.bm((s * 2.2, .9, 4.7), (s * 4.4, .9, 4.7), .2)
    return m


@bld("GodwellGate", "godwell_gate", True)
def godwell_gate():
    """A Gate of the Godwell: 11 m wide, 14 tall, sealed doors in a colossal arch, runes of light. Front to +z."""
    m = A(44); S = (.98, .90, .84); D = (1.12, 1.02, .98); LT = (1.5, 1.25, .95, .5)
    for k in range(4): m.cb((11.0 - k * .9, .42, 7.2 - k * .9), (0, k * .42 - .1, .2), "basalt", D, b=.10, tile=2.2)
    y = 1.5
    for s in (1, -1):
        x = s * 3.55; m.cb((2.7, 1.2, 3.4), (x, y, 0), "ashlar", S, b=.14, tile=2.4); m.cb((2.2, 5.6, 2.8), (x, y + 1.2, 0), "basalt", D, b=.14, tile=2.2); m.cb((2.6, .8, 3.2), (x, y + 6.8, 0), "ashlar", S, b=.12, tile=2.4, under=True); m.cb((2.3, .3, 2.9), (x, y + 7.6, 0), "gold", WHITE, b=.05)
        for z in (1.42, -1.42):
            for k in range(5): rune(m, (x, y + 1.9 + k * .95, z), 0 if z > 0 else PI, .62, k + (s > 0) * 3)
        m.cb((1.3, 1.6, 1.3), (s * 4.7, y - .4, 2.5), "basalt", D, b=.1, tile=2.2); m.cb((1.5, .2, 1.5), (s * 4.7, y + 1.2, 2.5), "gold", WHITE, b=.05); m.brazier((s * 4.7, y + 1.4, 2.5), .15, 1.5, "gold", stem=False); statue(m, (s * 3.55, y + 7.9, 0), 1.75, "gold")
    # the arch: two rings of voussoirs
    for r0, t, d, sl, c, n in ((2.45, 1.0, 3.0, "ashlar", S, 13), (3.45, .55, 3.4, "basalt", D, 15)):
        for k in range(n):
            a = (k + .5) * PI / n; L = PI * (r0 + t / 2) / n * .98; kk = k == n // 2 and t > .6; M = rot("z", a - PI / 2); m.cb((L * 1.03, t * (1.35 if kk else 1), d + (.4 if kk else 0)), (np.cos(a) * r0, y + 6.4 + np.sin(a) * r0, 0), sl if not kk else "gold", np.array(c) * m.r.uniform(.92, 1.08) if not kk else WHITE, 0, .08, 2.4, M=M, under=True)
    m.finial((0, y + 10.3, 0), 1.3); an = np.linspace(0, PI, 13)
    # the doors: dark bronze, the Godseed's sign burning on them
    for z, o in ((.5, 1), (-.5, -1)):
        pts = [(-2.5, 0), (2.5, 0)] + [(np.cos(a) * 2.5, 6.4 + np.sin(a) * 2.5) for a in an]; q = [V(x * o, y + yy, z) for x, yy in pts]; m.face(q, "iron", (1.15, .95, .80), tile=2.2)
        F = m.frame((0, y, z), 0 if o > 0 else PI)
        m.box((.16, 8.6, .10), F(0, 0, .02), "gold", WHITE, skip="", foot=1); [m.box((2.0, .22, .12), F(s * 1.25, yy, .02), "gold", WHITE, skip="", foot=1) for s in (1, -1) for yy in (.5, 3.2, 6.1)]
        c = F(0, 4.7, .12); R = 1.5; a_ = np.arange(25) * PI / 12
        for k in range(24): m.face([c + rot("y", 0 if o > 0 else PI) @ V(np.cos(b) * r_, np.sin(b) * r_, 0) for r_, b in ((R, a_[k]), (R, a_[k + 1]), (R * .84, a_[k + 1]), (R * .84, a_[k]))], "gold", (1.7, 1.35, .9, .5), tile=2.)
        for pth, w in ((((0, -1.1), (0, .95)), .20), (((0, -.5), (.62, .25)), .15), (((0, -.5), (-.62, .25)), .15), (((0, .05), (.42, .72)), .13), (((0, .05), (-.42, .72)), .13)):
            p0, p1 = [c + rot("y", 0 if o > 0 else PI) @ V(px, py, .02) for px, py in pth]; m.beam(p0, p1, w, "gold", (1.7, 1.35, .9), .05, tile=2.); glow(m, 6)
        for s in (1, -1):
            for k in range(6): rune(m, F(s * 1.95, 1.1 + k * .86, .06), 0 if o > 0 else PI, .42, k * 2 + s)
    m.stairs(4.2, 5, (0, -.1, 5.6), 0, .31, .42, "basalt", D, .7, "basalt"); return m


def glow(m, n, a=.5):
    if not arch.LOD:
        for q in range(1, n + 1): m.c[-q][:, 3] = a


RUNES = [((0, 0, 0, 1), (0, 1, .5, .7), (0, .5, .5, .2)), ((0, 0, .5, 1), (.5, 0, 0, 1)), ((.25, 0, .25, 1), (0, .6, .25, 1), (.5, .6, .25, 1)), ((0, 0, 0, 1), (.5, 0, .5, 1), (0, .7, .5, .3)), ((.25, 0, 0, .5), (0, .5, .25, 1), (.25, 1, .5, .5), (.5, .5, .25, 0)), ((0, 0, .25, .5), (.5, 0, .25, .5), (.25, .5, .25, 1))]


def rune(m, at, ry, s, k, col=(1.7, 1.35, .9), a=.5):
    if arch.LOD: return m
    Q = m.frame(at, ry)
    for x0, y0, x1, y1 in RUNES[k % 6]: m.beam(Q((x0 - .25) * s, (y0 - .5) * s, .02), Q((x1 - .25) * s, (y1 - .5) * s, .02), s * .16, "gold" if a == .5 else "plaster", col, .06, tile=2.); glow(m, 6, a)
    return m


@bld("Shrine", "shrine", True)
def shrine():
    """An open ring of columns under a gilt crown, steps all round, the flame's bowl at 2.65."""
    m = A(45); IV = (.98, .94, .86)
    for k in range(4): m.ring(0 if k == 3 else 4.3 - k * .7, 4.9 - k * .68, k * .26 - .06, .28, (0, 0, 0), "marble", np.array(IV) * (.93 + .02 * k), 24, 2.2, top="marble")
    y = .98; n = 8; r = 2.25; m.ring(.01, 2.86, y - .02, .04, (0, 0, 0), "flag", IV, 24, 2.0)
    for k in range(n): a = (k + .5) * 2 * PI / n; m.column((np.cos(a) * r, y, np.sin(a) * r), 3.3, .22, "marble", IV, 9, gild=True)
    t = y + 3.3; m.ring(1.75, 2.72, t - .02, .36, (0, 0, 0), "marble", IV, 24, 2.2); m.cyl(2.74, 2.74, .30, (0, t + .03, 0), "frieze", WHITE, 24, tile=1.3, cap=None, foot=1); fix_frieze(m, .3); m.ring(1.85, 2.86, t + .33, .20, (0, 0, 0), "marble", IV, 24, 2.2); m.cyl(1.76, 1.76, .3, (0, t, 0), "marble", np.array(IV) * .7, 24, cap=None)
    for k in range(n): a = (k + .5) * 2 * PI / n; m.lump((np.cos(a) * 2.45, t + .72, np.sin(a) * 2.45), .19, "gold", WHITE, 10); b = k * 2 * PI / n; m.cb((.5, .42, .24), (np.cos(b) * 2.5, t + .53, np.sin(b) * 2.5), "gold", WHITE, PI / 2 - b, .06)
    m.ring(.01, .95, y, .32, (0, 0, 0), "marble", IV, 14, 2.2); m.cyl(.42, .22, .75, (0, y + .3, 0), "marble", IV, 10, cap=None); m.cyl(.24, .78, .38, (0, y + 1.05, 0), "gold", WHITE, 12, cap="magma", capcol=(1.5, 1.2, .9))
    for k in range(4):
        a = k * PI / 2 + PI / 4; p = V(np.cos(a) * 4.25, .2, np.sin(a) * 4.25); m.cb((.9, 1.0, .9), p, "marble", IV, PI / 2 - a, .07, 2.2)
        if k % 2: m.brazier(p + [0, 1.0, 0], .1, .85, "gold", stem=False)
        else: statue(m, p + [0, 1.0, 0], 1.0, "marble", IV, True, PI / 2 - a)
    for k in range(4): a = k * PI / 2; m.hang((np.cos(a) * 2.62, t - .02, np.sin(a) * 2.62), PI / 2 - a, .62, 1.5, pole=False)
    return m


@bld("Sanctum", "sanctum", True)
def heart():
    """The Heart: a black temple mount for the great Ember Seed. Drawn at 1.0, shown at 1.4: radius 6.4, dais at 2.41,
    two flights at 50 degrees either side of +x that go on down to the lava."""
    m = A(46); D = (1.15, 1.02, .96); S = (1.0, .90, .82); LT = (1.5, 1.25, .95, .5)
    m.ring(0, 6.5, -.6, .95, (0, 0, 0), "basalt", D, 30, 2.0, top="basalt"); m.cyl(6.56, 6.56, .16, (0, .06, 0), "gold", WHITE, 30, cap=None, foot=1); m.ring(0, 5.6, .32, .55, (0, 0, 0), "basalt", D, 30, 2.0, top="flag"); m.ring(5.05, 5.24, .84, .06, (0, 0, 0), "gold", WHITE, 30)
    m.ring(0, 2.9, .85, .5, (0, 0, 0), "ashlar", S, 24, 2.0); m.ring(0, 2.3, 1.33, .5, (0, 0, 0), "basalt", D, 24, 2.0); m.ring(0, 1.75, 1.8, .55, (0, 0, 0), "ashlar", S, 20, 2.0, top="gold")
    for r, y in ((2.92, 1.1), (2.32, 1.56), (1.77, 2.05)): m.cyl(r, r, .10, (0, y, 0), "magma", (1.5, 1.25, .95), 24, tile=1.2, cap=None, foot=1); m.c[-1][:, 3] = .5
    for k in range(12):   # rays of fire let into the floor
        a = k * PI / 6; d = V(np.cos(a), 0, np.sin(a)); m.beam(d * 3.1 + [0, .90, 0], d * 4.9 + [0, .90, 0], .16, "magma", (1.5, 1.25, .95), .06, tile=1.2); glow(m, 6)
    # arches and pillars round the rim, open where the stairs come up
    st = [np.radians(50), np.radians(-50)]
    for k in range(9):
        a = np.radians(95 + k * 170 / 8); p = V(np.cos(a) * 5.5, .85, np.sin(a) * 5.5); h = 4.4 if k % 2 == 0 else 3.4; m.cb((.95, .5, .95), p, "ashlar", S, PI / 2 - a, .07, 2.0); m.cb((.70, h, .70), p + [0, .5, 0], "basalt", D, PI / 2 - a, .08, 2.0); m.cb((.98, .3, .98), p + [0, h + .5, 0], "ashlar", S, PI / 2 - a, .06, 2.0, under=True)
        if k % 2 == 0: m.cb((.7, .12, .7), p + [0, h + .8, 0], "gold", WHITE, PI / 2 - a); m.brazier(p + [0, h + .92, 0], .1, 1.0, "gold", stem=False); m.hang(p + [np.cos(a + PI) * .36, h + .3, np.sin(a + PI) * .36], PI / 2 - a + PI, .55, 2.2)
        if k < 8 and k % 2 == 1 or k == 0 and False: pass
    for k in (0, 2, 4, 6):   # lintels bind the tall pillars two by two
        a0, a1 = [np.radians(95 + q * 170 / 8) for q in (k, k + 2)]
        for u in range(4): b0, b1 = a0 + (a1 - a0) * u / 4, a0 + (a1 - a0) * (u + 1) / 4; m.beam((np.cos(b0) * 5.5, 5.55, np.sin(b0) * 5.5), (np.cos(b1) * 5.5, 5.55, np.sin(b1) * 5.5), .62, "ashlar", S, .5, tile=2.0)
    for a in (0.0, np.radians(83), np.radians(-83), np.radians(17), np.radians(-17)): p = V(np.cos(a) * 5.6, .85, np.sin(a) * 5.6); m.cb((.9, 1.0, .9), p, "ashlar", S, PI / 2 - a, .07, 2.0); (statue(m, p + [0, 1.0, 0], 1.25, "gold", WHITE, True, PI / 2 - a) if abs(a) > 1 or a == 0 else m.brazier(p + [0, 1.0, 0], .1, 1.0, "gold", stem=False))
    # the flights, from the floor to the lava's edge (4.6 / 1.4 = 3.3 down)
    for a in st:
        u = V(np.cos(a), 0, np.sin(a)); ry = PI / 2 - a; n = 16; F = m.frame((0, 0, 0), ry); m.cut = .55
        for k in range(n): t = (k + 1) / n; top = .86 - 3.9 * t; m.cb((2.3, .5, .42), F(0, top - .5, 5.4 + k * .36), "ashlar", np.array(S) * m.r.uniform(.94, 1.06), ry, .04, 2.0)
        m.cut = 2.0
        for s in (1, -1):
            m.beam(F(s * 1.4, .28, 5.3), F(s * 1.4, -3.55, 11.35), .5, "basalt", D, 1.5, tile=2.0); m.beam(F(s * 1.4, 1.08, 5.35), F(s * 1.4, -2.75, 11.4), .62, "ashlar", S, .16, tile=2.0)   # one sloping wall: steps of it threw a saw's shadow
            m.brazier(F(s * 1.4, 1.05, 5.75), .1, .8, "gold", stem=False)
    return m


@bld("HollowLair", "hollow_lair", True)
def hollow_lair():
    """A wound in the ground: cracked black floor with cold light in the cracks, a crown of leaning slabs, old bones, crystals."""
    m = A(47); g = np.random.default_rng(47); RK = (.34, .34, .43); CO = (.12, .62, .80, .3)
    m.ring(0, 5.0, -.5, .62, (0, 0, 0), "rock", (.42, .42, .52), 18, 3.0, top="rock")
    # the floor's plates, light between them
    m.face([V(np.cos(a) * 4.7, .13, -np.sin(a) * 4.7) for a in np.arange(18) * PI / 9], "plaster", CO, tile=2.)
    for ringr, n, r in ((0, 1, .95), (2.2, 9, 1.0), (4.0, 13, 1.1)) if arch.LOD else ((0, 1, 1.02), (1.65, 6, 1.0), (3.05, 11, 1.0), (4.3, 15, 1.0)):
        for k in range(n):
            a = k * 2 * PI / n + ringr; c = V(np.cos(a) * ringr, .10, np.sin(a) * ringr); q = 6; b = np.sort(g.uniform(0, 1, q)) * .7 + np.arange(q); top = .10 + g.uniform(0, .10); P = [c + V(np.cos(x * 2 * PI / q) * r * g.uniform(.82, 1.02), 0, -np.sin(x * 2 * PI / q) * r * g.uniform(.82, 1.02)) for x in b]; v = g.uniform(.8, 1.2); m.face([p + [0, top, 0] for p in P], "rock", np.array(RK) * v, tile=2.6); [m.face([P[i], P[(i + 1) % q], P[(i + 1) % q] + [0, top, 0], P[i] + [0, top, 0]], "rock", np.array(RK) * v * .6, tile=2.6) for i in range(q)]
    # the crown of slabs, leaning out, the tallest at the back
    for k in range(17):
        a = k * 2 * PI / 17 + g.normal() * .06; bk = .5 - .5 * np.sin(a); h = (1.5 + 2.6 * bk) * g.uniform(.75, 1.15)
        if abs(((a - PI / 2 + PI) % (2 * PI)) - PI) < .34: continue   # the way in
        w = g.uniform(.6, .95); d = V(np.cos(a), 0, np.sin(a)); s = V(-d[2], 0, d[0]); o = d * 4.85; ln = d * g.uniform(.25, .75) * h * .5 + s * g.normal() * .25
        P = [o + s * w + d * -.35, o - s * w + d * -.35, o - s * w * .9 + d * .5, o + s * w * .9 + d * .5]; Tq = [o + ln * .72 + s * w * .75 + [0, h * .72, 0] - d * .25, o + ln * .72 - s * w * .7 + [0, h * g.uniform(.6, .8), 0] - d * .25, o + ln * .72 - s * w * .6 + [0, h * .7, 0] + d * .28, o + ln * .72 + s * w * .6 + [0, h * .74, 0] + d * .28]; tip = [o + ln + s * w * g.uniform(-.3, .3) + [0, h, 0]]
        m.hull(np.array([p - [0, .5, 0] for p in P] + Tq + tip), "rock", np.array(RK) * g.uniform(.85, 1.25), 2.8, lo=.55, vary=g)
        if k % 3 == 1: rune(m, o + ln * .42 + [0, h * .42, 0] - d * .42, np.arctan2(-d[0], -d[2]), .75, k, (.45, 1.15, 1.35), .3)
        m.lump(o + d * .7 + s * g.uniform(-.6, .6), g.uniform(.25, .5), "rock", np.array(RK) * g.uniform(.8, 1.2), 11)
    # crystals: a great one and its young
    def cry(p, h, r, lean=(0, 0)):
        p = V(*p); q = 6; ax = V(lean[0], 1, lean[1]); ax /= np.linalg.norm(ax); u = np.cross(ax, [0, 0, 1.]); u /= np.linalg.norm(u); w = np.cross(u, ax); ring = lambda k, y, rr: [p + ax * (y + k * .05 * h * np.cos(i * 1.7)) + (u * np.cos(i * PI / 3) + w * np.sin(i * PI / 3)) * rr for i in range(q)]
        A0, A1 = ring(0, -.2, r * .8), ring(1, h * .74, r); t = p + ax * h
        for i in range(q): j = (i + 1) % q; v = [.55, .8, 1.15, 1.3, .95, .65][i]; f = [A0[i], A0[j], A1[j], A1[i]]; f = f if np.cross(f[1] - f[0], f[2] - f[0]).dot((f[0] + f[2]) / 2 - p - ax * h * .4) > 0 else f[::-1]; m.face(f, "plaster", (.30 * v, .92 * v, 1.12 * v, .3), tile=3); f = [A1[i], A1[j], t]; f = f if np.cross(f[1] - f[0], f[2] - f[0]).dot((f[0] + f[1]) / 2 - p - ax * h * .7) > 0 else f[::-1]; m.face(f, "plaster", (.55 * v, 1.15 * v, 1.3 * v, .3), tile=3)
    cry((0, .1, -.3), 3.6, .55)
    for k in range(7): a = k * .9 + .3; cry((np.cos(a) * .75, .1, -.3 + np.sin(a) * .75), g.uniform(1.0, 2.2), g.uniform(.2, .34), (np.cos(a) * .5, np.sin(a) * .5))
    for a, h in ((2.4, 1.3), (.6, 1.1), (4.0, 1.7)): cry((np.cos(a) * 3.7, .1, np.sin(a) * 3.7), h, .24, (.2, .1)); cry((np.cos(a) * 3.7 + .35, .1, np.sin(a) * 3.7 + .2), h * .6, .17, (.5, .2))
    # ribs of something large, a broken pillar, a banner of the dead
    BO = (.92, .88, .78)
    for k in range(0 if arch.LOD else 5):
        z = .9 + k * .42; r = 1.0 - .08 * abs(k - 2)
        for s in (1, -1): m.tube([(2.4 + s * .15, .15, z), (2.4 + s * r * .85, .5, z), (2.4 + s * r * .8, 1.15, z), (2.4 + s * r * .35, 1.5 - .1 * k, z)], [.09, .08, .07, .03], "plaster", BO, 5)
    m.tube([(2.4, .28, .5), (2.4, .32, 1.7), (2.4, .22, 3.0)], [.13, .14, .08], "plaster", BO, 6); m.lump((2.4, .42, 3.35), .36, "plaster", BO, 14, (.8, .8, 1.15)); m.column((-2.5, .15, 1.9), 2.2, .34, "stone", (.42, .41, .50), 9, cap="stone", ccol=(.42, .41, .50)); m.column((-3.3, .15, -.9), 1.1, .34, "stone", (.42, .41, .50), 9, cap="stone", ccol=(.42, .41, .50)); m.cyl(.32, .3, 1.5, (-1.2, .42, 3.0), "stone", (.62, .60, .70), 9, M=rot("z", PI / 2), cap="stone")
    return m


def lair_floor(m, g, r=4.7, hole=0.):
    """The cracked black floor all lairs share: plates of rock, cold light between them."""
    RK = (.34, .34, .43); CO = (.12, .62, .80, .3)
    m.ring(0, r + .3, -.5, .62, (0, 0, 0), "rock", (.42, .42, .52), 18, 3.0, top="rock"); m.face([V(np.cos(a) * r, .13, -np.sin(a) * r) for a in np.arange(18) * PI / 9], "plaster", CO, tile=2.)
    for ringr, n, q_ in ((0, 1, .95), (2.2, 9, 1.0), (4.0, 13, 1.1)) if arch.LOD else ((0, 1, 1.02), (1.65, 6, 1.0), (3.05, 11, 1.0), (4.3, 15, 1.0)):
        if ringr < hole: continue
        for k in range(n):
            a = k * 2 * PI / n + ringr; c = V(np.cos(a) * ringr, .10, np.sin(a) * ringr); q = 6; b = np.sort(g.uniform(0, 1, q)) * .7 + np.arange(q); top = .10 + g.uniform(0, .10); P = [c + V(np.cos(x * 2 * PI / q) * q_ * g.uniform(.82, 1.02), 0, -np.sin(x * 2 * PI / q) * q_ * g.uniform(.82, 1.02)) for x in b]; v = g.uniform(.8, 1.2)
            m.face([p + [0, top, 0] for p in P], "rock", np.array(RK) * v, tile=2.6); [m.face([P[i], P[(i + 1) % q], P[(i + 1) % q] + [0, top, 0], P[i] + [0, top, 0]], "rock", np.array(RK) * v * .6, tile=2.6) for i in range(q)]


def cry(m, p, h, r, lean=(0, 0)):
    """One cut crystal, dark at its root."""
    p = V(*p); q = 6; ax = V(lean[0], 1, lean[1]); ax /= np.linalg.norm(ax); u = np.cross(ax, [0, 0, 1.]); u /= np.linalg.norm(u); w = np.cross(u, ax); ring = lambda k, y, rr: [p + ax * (y + k * .05 * h * np.cos(i * 1.7)) + (u * np.cos(i * PI / 3) + w * np.sin(i * PI / 3)) * rr for i in range(q)]
    A0, A1 = ring(0, -.2, r * .8), ring(1, h * .74, r); t = p + ax * h
    for i in range(q):
        j = (i + 1) % q; v = [.55, .8, 1.15, 1.3, .95, .65][i]
        for f, c, sh in (([A0[i], A0[j], A1[j], A1[i]], (.30, .92, 1.12), [.45, .45, 1.1, 1.1]), ([A1[i], A1[j], t], (.55, 1.15, 1.3), [.9, .9, 1.3])):
            mid = sum(f) / len(f); f = f if np.cross(f[1] - f[0], f[2] - f[0]).dot(mid - p - ax * ax.dot(mid - p)) > 0 else ([f[1], f[0], f[3], f[2]] if len(f) == 4 else [f[1], f[0], f[2]]); m.face(f, "plaster", (*[x * v for x in c], .3), tile=3, shade=sh)


@bld("HollowLairB", "hollow_lair", True)
def lair_maw():
    """Something enormous died here and the Hollow moved in: its ribs arch over a lit pit, its skull lies on the way in."""
    m = A(48); g = np.random.default_rng(48); BO = (.90, .85, .74); BD = (.62, .57, .50); T = lambda P, R, c=BO, n=7: m.tube(P, R, "plaster", c, n, 1.8, under=.5)
    lair_floor(m, g)
    T([(0, .55, 3.0), (0, 3.6, 1.9), (0, 4.6, .2), (0, 4.3, -1.7), (0, 2.9, -3.3), (0, .9, -4.6), (0, .2, -6.0)], [.22, .30, .34, .33, .28, .22, .08], BD, 8)       # the backbone
    if not arch.LOD:
        for t in np.linspace(.12, .86, 11): P = [V(0, .55, 3.0), V(0, 3.6, 1.9), V(0, 4.6, .2), V(0, 4.3, -1.7), V(0, 2.9, -3.3), V(0, .9, -4.6)]; k = int(t * 5); f = t * 5 - k; c = P[k] * (1 - f) + P[k + 1] * f; d = P[k + 1] - P[k]; d /= np.linalg.norm(d); up = V(0, d[2], -d[1]) * -np.sign(d[2]); m.hull(np.array([c + up * .15 + d * .22, c + up * .15 - d * .22, c + up * .85 - d * .10, c + V(.24, 0, 0) + d * .2, c + V(-.24, 0, 0) + d * .2, c + V(.24, 0, 0) - d * .2, c + V(-.24, 0, 0) - d * .2]), "plaster", BO, 1.8, .7)
    for k, (z, y, w) in enumerate(((2.0, 3.45, 2.7), (1.2, 4.05, 3.4), (.3, 4.55, 3.9), (-.7, 4.5, 4.05), (-1.7, 4.2, 3.8), (-2.6, 3.5, 3.2))):
        for s in (1, -1):
            br = (k, s) in ((1, -1), (4, 1)); P = [(s * .15, y, z), (s * w * .55, y * 1.02, z + .1), (s * w * .97, y * .66, z + .22), (s * w, y * .30, z + .34), (s * w * .80, -.1, z + .42)]; R = [.20, .23, .22, .19, .13]
            T(P[:3] if br else P, R[:3] if br else R, np.array(BO) * g.uniform(.86, 1.08))
    # the skull: a brow, a long upper jaw, eye pits with light in them, teeth, horns
    o = V(.3, .15, 4.2); Q = m.frame(o, .22); q = lambda *p: Q(*p); C = lambda P, c=BO, lo=.55: m.hull(np.array([q(*p) for p in P]), "plaster", c, 1.8, lo)
    C([(-.95, .45, -1.0), (.95, .45, -1.0), (-.85, 1.55, -1.05), (.85, 1.55, -1.05), (0, 1.80, -.6), (-1.05, 1.0, -.2), (1.05, 1.0, -.2), (-.80, 1.45, .1), (.80, 1.45, .1), (-.62, .45, .2), (.62, .45, .2)])
    C([(-.60, .55, 0), (.60, .55, 0), (-.55, 1.35, 0), (.55, 1.35, 0), (-.42, .50, 1.5), (.42, .50, 1.5), (-.30, .85, 1.55), (.30, .85, 1.55), (0, 1.45, .1), (0, 1.02, 1.3)])
    for s in (1, -1):
        m.lump(q(s * .68, 1.10, .10), .30, "plaster", (.05, .05, .07), 12, (1, .8, .8)); m.lump(q(s * .70, 1.08, .22), .15, "plaster", (.45, 1.5, 1.8, .3), 10); m.lump(q(s * .16, .92, 1.50), .09, "plaster", (.05, .05, .07), 8, (1, 1.6, 1))
        C([(s * .72, .02, -.8), (s * .98, .10, -.8), (s * .98, .50, -.7), (s * .40, .0, 1.5), (s * .22, .02, 1.6), (s * .38, .22, 1.55), (s * .72, .32, .2)], np.array(BO) * .85)
        T([q(s * .8, 1.5, -.7), q(s * 1.45, 2.0, -.9), q(s * 1.95, 1.9, -.2), q(s * 2.05, 1.55, .7), q(s * 1.8, 1.45, 1.35)], [.26, .24, .19, .12, .03], BD, 7)
        for k in range(0 if arch.LOD else 5): z = .15 + k * .30; h = .34 - .02 * k + (.16 if k == 4 else 0); x = s * (.56 - .055 * k); m.cyl(.075, .005, h, q(x, .52, z), "plaster", (1.0, .96, .86), 5, M=rot("x", PI), cap=None); m.cyl(.06, .005, h * .7, q(x * .96, .20, z + .1), "plaster", (1.0, .96, .86), 5, cap=None)
    cry(m, (0, .1, -.9), 2.9, .5)
    for k in range(7): a = k * .9 + .2; cry(m, (np.cos(a) * .8, .1, -.9 + np.sin(a) * .75), g.uniform(.9, 1.9), g.uniform(.18, .30), (np.cos(a) * .5, np.sin(a) * .5))
    for a in (.4, 1.0, 2.2, 2.8, 3.6, 4.4, 5.2, 5.9): r = g.uniform(4.6, 5.3); m.lump((np.cos(a) * r, .1, np.sin(a) * r), g.uniform(.4, .8), "rock", np.array((.34, .34, .43)) * g.uniform(.8, 1.2), 11, (1, .8, 1))
    return m


@bld("HollowLairC", "hollow_lair", True)
def lair_temple():
    """A drowned sanctum of the old gods: black needles with cold runes in a broken ring, and a great shard they keep chained over the altar."""
    m = A(49); g = np.random.default_rng(49); BA = (.52, .52, .64); lair_floor(m, g)
    for k in range(3): m.ring(0, 2.6 - k * .55, .1 + k * .34, .36, (0, 0, -.4), "basalt", np.array(BA) * (1 + .08 * k), 8, 1.8, top="basalt")
    for k in range(9):
        a = k * 2 * PI / 9 + PI / 2 + PI / 9; c = V(np.cos(a) * 4.45, 0, np.sin(a) * 4.45); h = (5.4, 4.4, 1.7, 5.0, 6.0, 5.6, 2.3, 4.8, 5.2)[k]; br = h < 3; ry = np.arctan2(-c[0], -c[2]); L = rot("y", ry) @ rot("x", -.05 if k % 2 else .07) @ rot("z", (.05, -.09, .02, -.04, .06, .0, .1, -.05, .03)[k])
        m.box((1.35, .6, 1.35), c, "basalt", np.array(BA) * .85, ry, tile=1.6); w0, w1 = .50, .30
        n0 = [L @ V(x * w0, .5, z * w0) + c for x, z in ((-1, 1), (1, 1), (1, -1), (-1, -1))]; n1 = [L @ V(x * w1, h + (g.uniform(-.4, .4) if br else 0), z * w1) + c for x, z in ((-1, 1), (1, 1), (1, -1), (-1, -1))]; tip = L @ V(0, h + .9, 0) + c
        for i in range(4):
            j = (i + 1) % 4; v = g.uniform(.9, 1.1); m.face([n0[i], n0[j], n1[j], n1[i]], "basalt", np.array(BA) * v, tile=1.7, shade=[.7, .7, 1.1, 1.1])
            if not br: m.face([n1[i], n1[j], tip], "basalt", np.array(BA) * 1.25 * v, tile=1.7)
        if br: m.face(n1, "rock", np.array(BA) * 1.1, tile=1.6); m.hull(np.array([c + [g.uniform(-.5, .5) + 1.0 * np.cos(a), g.uniform(0, .75), g.uniform(-.9, .9) + 1.0 * np.sin(a)] for _ in range(9)]), "basalt", BA, 1.7)
        else:
            for u in range(1 if arch.LOD else 3): rune(m, L @ V(0, 1.2 + u * 1.15, w0 - (w0 - w1) * (1.2 + u * 1.15) / h + .03) + c, ry, .62, k * 3 + u, (.45, 1.15, 1.35), .3)
            if k in (0, 1, 3, 4, 5, 7, 8) and not arch.LOD:      # the chain
                e = c + L @ V(0, h * .80, .34); t = V(0, 3.9, -.4) + V(np.cos(a), .1, np.sin(a)) * .62; n = 9
                for i in range(n): f0, f1 = i / n, (i + .82) / n; p = lambda f: e * (1 - f) + t * f - V(0, np.sin(f * PI) * .55, 0); m.bm(p(f0), p(f1), .10 if i % 2 else .07, (.75, .72, .72), .05 if i % 2 else .13, sl="iron")
    # the shard: two pyramids, hanging
    q = 6; c = V(0, 3.7, -.4); R = [c + V(np.cos(i * PI / 3) * .95, .25 * np.cos(i * 2.1), np.sin(i * PI / 3) * .95) for i in range(q)]
    for i in range(q): j = (i + 1) % q; v = [.55, .8, 1.15, 1.3, .95, .65][i]; m.face([R[j], R[i], c + [0, 2.0, 0]], "plaster", (.50 * v, 1.15 * v, 1.3 * v, .3), tile=3, shade=[.8, .8, 1.3]); m.face([R[i], R[j], c - [0, 2.4, 0]], "plaster", (.30 * v, .92 * v, 1.12 * v, .3), tile=3, shade=[1, 1, .5])
    for k in range(4): a = k * PI / 2 + PI / 4; m.lump((np.cos(a) * 1.35, 1.25, -.4 + np.sin(a) * 1.35), .16, "plaster", (.35, 1.2, 1.5, .3), 8, (1, 1.7, 1)); m.cb((.42, .5, .42), (np.cos(a) * 1.35, .75, -.4 + np.sin(a) * 1.35), "basalt", BA, tile=1.6)
    for a, h in ((.9, 1.3), (2.6, 1.0), (4.9, 1.5), (5.8, .9)): cry(m, (np.cos(a) * 3.3, .1, np.sin(a) * 3.3), h, .22, (.2, .1)); cry(m, (np.cos(a) * 3.3 + .3, .1, np.sin(a) * 3.3 + .2), h * .6, .15, (.5, .2))
    m.stairs(1.5, 4, (0, .1, 2.75), 0, .24, .32, "basalt", BA); return m


@bld("HollowLairD", "hollow_lair", True)
def lair_nest():
    """A nest: dead black thorns as thick as trunks close like a hand over a clutch of glowing eggs."""
    m = A(50); g = np.random.default_rng(50); TH = (.25, .28, .38); lair_floor(m, g, hole=1.)
    n = 9
    for k in range(n):
        a = PI / 2 + .52 + k * (2 * PI - 1.04) / (n - 1); d = V(np.cos(a), 0, np.sin(a)); s = V(-d[2], 0, d[0]); h = g.uniform(3.8, 5.6) * (1.08 if d[2] < 0 else .82); tw = g.uniform(-1, 1) * .9; c = np.array(TH) * g.uniform(.85, 1.2)
        P = [d * 6.1 - V(0, .35, 0), d * 5.0 + V(0, .5, 0), d * 4.9 + s * tw * .3 + V(0, h * .45, 0), d * 3.9 + s * tw * .7 + V(0, h * .82, 0), d * 2.5 + s * tw + V(0, h, 0), d * 1.35 + s * tw * 1.2 + V(0, h * .93, 0)]; R = [.30, .55, .46, .34, .20, .02]
        m.tube(P, R, "bark", c, 7, 1.4, under=.45)
        if not arch.LOD:
            m.tube([d * 5.6 + s * .5 - V(0, .3, 0), d * 5.05 + s * .35 + V(0, .5, 0), d * 5.1 - s * .25 + V(0, h * .34, 0), d * 4.6 - s * .1 + V(0, h * .62, 0)], [.16, .22, .17, .03], "bark", c * 1.15, 6, 1.2, under=.45)     # one winds round it
            for f, sg in ((.35, 1), (.52, -1), (.70, 1), (.84, -1)):
                x = f * 5; i = int(x); p = P[i] * (1 - x + i) + P[i + 1] * (x - i); t = (s * sg + d * .7 + V(0, .5, 0)); t /= np.linalg.norm(t); m.tube([p, p + t * .45 + V(0, .05, 0), p + t * .95 + V(0, .32, 0)], [.13, .09, .01], "plaster", (.62, .55, .52), 5, 1.4, caps=False)
    m.mound((0, 0, -.2), 2.5, .9, 14, "soil", (.48, .42, .50), 2.0, 5, .3, 4, .12)
    for x, z, y, r in ((0, -.3, 1.25, .62), (.95, .15, .95, .50), (-.95, .0, .95, .52), (.35, .95, .85, .46), (-.45, .95, .82, .44), (.55, -1.05, .95, .46), (-.65, -1.0, .95, .46), (1.55, -.75, .55, .36), (-1.6, .85, .55, .36), (1.45, 1.15, .5, .34)): m.lump((x, y, z - .2), r, "plaster", (.24, .95, 1.10, .3), 14, (.86, 1.25, .86)); m.lump((x, y - r * .62, z - .2), r * .92, "bark", np.array(TH) * .8, 10, (1, .55, 1))
    for a, h in ((.5, 1.5), (2.7, 1.8), (3.9, 1.3), (5.4, 2.0)): cry(m, (np.cos(a) * 3.4, .1, np.sin(a) * 3.4), h, .26, (np.cos(a) * .3, np.sin(a) * .3)); cry(m, (np.cos(a) * 3.4 + .4, .1, np.sin(a) * 3.4), h * .6, .17, (.5, .2)); cry(m, (np.cos(a) * 3.4 - .3, .1, np.sin(a) * 3.4 + .3), h * .45, .14, (-.4, .4))
    BO = (.90, .85, .74); m.lump((.9, .38, 3.6), .30, "plaster", BO, 14, (.85, .85, 1.1)); m.tube([(.3, .2, 3.2), (-.5, .24, 3.7)], [.08, .06], "plaster", BO, 5); m.tube([(-1.2, .2, 3.0), (-1.0, .22, 4.0)], [.07, .07], "plaster", BO, 5); return m


@bld("Ruins", "ruins", True)
def ruins():
    """A roofless chapel in a round court, ivy, one arch still standing."""
    m = A(48); g = np.random.default_rng(48); S = (.92, .90, .80); MO = (.62, .92, .45)
    for r0, r1, y in ((2.6, 3.4, -.15), (0, 2.7, .0)):
        for k in range(16):
            if g.random() < .12 and r0 > 0: continue
            a0, a1 = k * PI / 8 + .02, (k + 1) * PI / 8 - .02; f = lambda a, r, yy: V(np.cos(a) * r, yy, np.sin(a) * r); h = y + .24 + g.uniform(-.04, .05); c = np.array(S) * g.uniform(.88, 1.1); m.face([f(a1, r1, h), f(a0, r1, h), f(a0, max(r0, .02), h), f(a1, max(r0, .02), h)], "stone", c, tile=1.6); m.face([f(a1, r1, y - .1), f(a0, r1, y - .1), f(a0, r1, h), f(a1, r1, h)], "stone", c * .8, tile=1.6)
    W, D = 2.3, 2.9; z = -.5
    def wallp(a, b, prof):   # a wall broken along its top
        a, b = V(*a), V(*b); d = b - a; L = np.linalg.norm(d); d /= L; n = len(prof) - 1; ry = np.arctan2(-d[2], d[0])
        for k in range(n):
            h = (prof[k] + prof[k + 1]) / 2
            if h > .1: m.cb((L / n + .02, h, .34), a + d * L * (k + .5) / n, "stone", np.array(S) * g.uniform(.9, 1.06), ry, .05, 1.5)
    wallp((-W / 2, .2, z + D / 2), (-.45, .2, z + D / 2), [1.6, 2.3, 2.6]); wallp((.45, .2, z + D / 2), (W / 2, .2, z + D / 2), [2.7, 2.2, 1.0]); wallp((-W / 2, .2, z - D / 2), (-W / 2, .2, z + D / 2), [2.0, 2.2, .8, 1.4, 1.7]); wallp((W / 2, .2, z - D / 2), (W / 2, .2, z + D / 2), [1.6, .7, .4, 1.2, 1.1]); wallp((-W / 2, .2, z - D / 2), (W / 2, .2, z - D / 2), [2.0, 2.9, 3.7, 3.0, 1.7])
    m.arch((0, .22, z + D / 2 + .05), 0, .95, 1.45, S, "ashlar", None, d=.42, step=False, t=.24); m.arch((0, .22, z + D / 2 - .1), PI, .95, 1.45, S, "ashlar", None, d=.2, step=False, t=.24)
    for k in range(3): m.bm((-W / 2, 2.0 - .3 * k, z - .9 + k * .8), (.1 + .2 * k, 2.95 - .7 * k, z - .8 + k * .8), .14, DARK)
    m.lancet((0, 1.5, z - D / 2 + .19), 0, .8, 1.5, (.55, .62, .75), frame=S)
    for a, h in ((.5, 2.6), (1.15, .8), (2.1, 1.5), (2.8, 2.9), (3.7, .9), (5.6, 1.9), (-.2, 1.1)): p = (np.cos(a) * 2.95, .06, np.sin(a) * 2.95); m.column(p, h, .24, "stone", S, 9, cap="stone", ccol=S) if h > 2.5 else (m.cb((.68, .2, .68), p, "stone", S, b=.04), m.cyl(.24, .23, h, V(*p) + [0, .2, 0], "stone", S, 9, tile=1.6, cap="stone"))
    m.beam((np.cos(2.8) * 2.95, 3.05, np.sin(2.8) * 2.95), (np.cos(3.35) * 2.9, 1.0, np.sin(3.35) * 2.9), .3, "stone", S, tile=1.6); m.cyl(.23, .23, 1.3, (1.5, .42, 2.1), "stone", S, 9, M=rot("y", .5) @ rot("z", PI / 2), cap="stone")
    for i in range(46):   # ivy climbs where there is something to climb
        a = g.random() * 6.28; q = [(-W / 2, z - D / 2 + g.random() * D), (W / 2, z - D / 2 + g.random() * D), (-W / 2 + g.random() * W, z - D / 2), (np.cos(a) * 3.0, np.sin(a) * 3.0)][i % 4]; m.lump((q[0] + g.normal() * .10, g.uniform(.2, 1.9 if i % 4 < 3 else .5), q[1] + g.normal() * .12), g.uniform(.12, .27), "leaf", np.array(MO) * g.uniform(.75, 1.2), 9, (1, .8, 1))
    m.rockpile((1.9, .1, .6), .8, 9, "stone", S, (.12, .26), h=.2); m.cb((.9, .55, .5), (0, .24, z - .8), "marble", (.9, .88, .8)); m.lump((0, .95, z - .8), .13, "gold", WHITE, 10); return m


@bld("StoneQuarry", "stone_quarry", True)
def stone_quarry():
    """A bite out of a pale hill: benches, blocks, a crane, a sledge of stone. Radius 4.6, front +z."""
    m = A(49); g = m.r; LI = (1.40, 1.34, 1.22)
    for lv, (r0, r1, h) in enumerate(((2.3, 4.8, 1.0), (3.1, 5.0, 2.0), (3.9, 5.2, 3.0))):
        n = 13
        for k in range(n):
            a = PI + .12 + (k + .5) * (PI - .24) / n
            if lv == 2 and (k < 2 or k > 10): continue
            w = (r0 + r1) / 2 * (PI - .24) / n * 1.08; hh = 1.0 * g.uniform(.94, 1.12); rm = (r0 + r1) / 2; m.cb((w, hh, r1 - r0), (np.cos(a) * rm, lv * 1.0 - (.3 if lv == 0 else 0), np.sin(a) * rm), "rock", np.array(LI) * g.uniform(.88, 1.08), PI / 2 - a, .10, 3.6, foot=.7)
    for k in range(5): a = PI + .3 + k * .62; m.lump((np.cos(a) * 5.0, .3, np.sin(a) * 5.0), g.uniform(.6, 1.0), "rock", np.array(LI) * .85, 13, tile=2.4)
    m.hoist((-3.2, .7 if False else 0, 1.0), 4.2, 2.1, .35, "stone", 2.2)
    for bx, bz, n, l in ((2.6, 1.9, 3, 2), (.2, 3.4, 3, 1)):
        for lv in range(l):
            for k in range(n - lv): m.cb((.84, .62, .74), (bx + (k - (n - lv - 1) / 2) * .92, lv * .64, bz), "plaster", np.array((1.04, 1.02, 1.0)) * g.uniform(.9, 1.08), g.normal() * .05, .06, 1.6)
    m.put(shrink(wagon(A(3), (0, 0, 0), 0, False, "stone"), .72), (-1.5, 0, 2.6), .5); m.rockpile((3.7, 0, 3.3), .8, 9, "rock", LI, (.14, .32)); m.rockpile((-.2, 0, .4), .9, 8, "rock", LI, (.12, .28)); m.stairs(.8, 5, (1.2, 0, -.6), 0, .2, .34, "plaster", (1.0, .98, .95))
    m.bm((.6, 0, 1.4), (.9, 1.0, 1.2), .07, PINE); awning(m, (4.0, 0, .4), -.5, 1.7, 1.5, 1.6, (.86, .74, .52), n=5); m.barrel((3.6, 0, .4), .8); m.crate((4.3, 0, .3), .6, .3); return m


@bld("OreMine", "ore_mine", True)
def ore_mine():
    m = A(50); g = m.r; RK = (.62, .56, .54)
    m.mound((0, -.2, -1.8), 3.3, 4.2, 16, "rock", RK, 2.8, 5, .20, 5, .15); m.mound((-2.6, -.2, -.6), 1.9, 2.3, 11, "rock", np.array(RK) * .92, 2.6, 8, .2, 4); m.mound((2.8, -.2, -1.0), 2.0, 2.6, 11, "rock", np.array(RK) * .95, 2.6, 9, .2, 4); pz = 1.3
    for k in range(9): a = g.uniform(.2, 2.9); r = g.uniform(2.2, 3.1); m.lump((np.cos(a) * r, g.uniform(.6, 2.4), -1.8 + np.sin(a) * r), g.uniform(.16, .30), "gold", (1.2, .55, .28), 10, cut=True)
    for zz in (pz, pz - .8):
        for s in (1, -1): m.cb((.34, 1.9, .34), (s * .9, 0, zz), "beam", OAK, b=.04)
        m.cb((2.5, .36, .4), (0, 1.86, zz), "beam", OAK, b=.04, under=True)
    for k in range(5): m.box((.45, .09, 1.2), (-.98 + k * .49, 2.22, pz - .4), "planks", PINE, skip="", tile=1.2, foot=.8)
    m.face([V(-.8, 0, pz - .5), V(.8, 0, pz - .5), V(.8, 1.95, pz - .5), V(-.8, 1.95, pz - .5)], "planks", (.07, .06, .06)); m.lamp((-1.4, 0, pz + .3), 1.8); rails(m, [(0, 0, pz - .4), (0, 0, pz + 1.3), (.5, 0, pz + 2.1), (1.4, 0, pz + 2.6)], .5); m.put(shrink(minecart(A(5), (0, 0, 0), PI / 2, (1.0, .5, .25)), .85), (0, .03, pz + .9))
    # the head frame
    ty = 2.7; tz = -1.9; H = 2.7
    for sx in (1, -1):
        for sz in (1, -1): m.bm((sx * 1.1, ty - 1.0, tz + sz * .9), (sx * .42, ty + H, tz + sz * .3), .24)
        m.bm((sx * .8, ty + H * .4, tz - .6), (sx * .8, ty + H * .4, tz + .6), .16)
    for sz in (1, -1): m.bm((-.85, ty + H * .4, tz + sz * .6), (.85, ty + H * .4, tz + sz * .6), .16)
    m.cb((1.5, .18, 1.2), (0, ty + H, tz), "planks", PINE, under=True); m.wheel((0, ty + H + .75, tz), .75, 0, .16, OAK, 4, 14, .18); m.rope((.75, ty + H + .75, tz), (.75, ty - .2, tz + .3), .05)
    m.cb((1.3, 1.2, 1.2), (3.2, 0, 1.6), "stone", BRICK); m.cb((.9, .7, .8), (3.2, 1.2, 1.6), "stone", BRICK, b=.15); m.cyl(.3, .22, 1.5, (3.2, 1.8, 1.5), "stone", BRICK, 8, cap=None); m.arch((3.2, .2, 2.22), 0, .6, .3, STONE, "stone", "fire", step=False, d=.16, t=.16); m.flame((3.2, .3, 2.3), .35)
    ores(m, (-2.4, 0, 2.6), .9, 12, (.14, .30), .3); ores(m, (2.6, 0, 3.4), .7, 9, (.14, .28), .5); m.barrel((1.7, 0, .9), .8); m.crate((-1.7, 0, 1.6), .55, .3); return m


@bld("LumberCamp", "lumber_camp", True)
def lumber_camp():
    m = A(51); z = -1.7; W = 5.2
    for x in (-2.3, 0, 2.3):
        for zz in (z - 1.1, z + 1.1): m.post((x, 0, zz), 1.9, .22); m.braces(x, 1.85, zz, (1, -1) if x == 0 else (-np.sign(x),), l=.5)
    for zz in (z - 1.1, z + 1.1): m.bm((-2.7, 2.0, zz), (2.7, 2.0, zz), .22)
    m.roof(2.6, W, 1.25, (0, 2.1, z), PI / 2, "shingle", (1.12, 1.0, .86), .4, wall="planks", wcol=PINE, course=.42, per=1.8); m.cb((2.2, .55, .6), (.3, 0, z + .2), "planks", OAK); c = V(.3, .85, z + .2); an = np.arange(20) * PI / 10
    for s in (1, -1): P = [c + V(np.cos(a) * (.48 if k % 2 else .42), np.sin(a) * (.48 if k % 2 else .42), s * .03) for k, a in enumerate(an)]; m.face(P if s > 0 else P[::-1], "iron", (1.6, 1.6, 1.7), tile=1.2)
    M = rot("z", PI / 2); m.cyl(.22, .21, 1.5, (2.0, .80, z + .2), "bark", (1, .86, .72), 8, M=M, foot=1.)
    m.logs((-2.6, 0, 1.0), .25, 4, 2.5, .24); m.logs((2.5, 0, 1.9), -.35, 3, 2.4, .23); m.planks((.1, 0, .9), .1, 5, 1.9, .9); m.planks((-3.4, 0, -1.6), PI / 2, 4, 1.8, .8)
    for x, zz in ((.0, 2.9), (-1.2, 3.5), (3.7, .1), (-3.8, 3.0), (1.6, 3.7)): m.cyl(.34, .26, .42, (x, 0, zz), "bark", WHITE, 8, foot=.8); m.lump((x + .3, .04, zz + .3), .1, "planks", (1.4, 1.1, .8), 7, (1.6, .4, 1))
    m.beam((0, .42, 2.9), (.3, 1.1, 3.2), .06, "beam", PINE); m.cb((.09, .28, .24), (.02, .35, 2.92), "iron", (1.5, 1.5, 1.6), .3, .02); m.put(shrink(wagon(A(3), (0, 0, 0), 0, False), .72), (-.4, 0, 2.2 + 2.1), 2.9); m.barrel((2.9, 0, -.9), .8); return m


@bld("GrainFarm", "grain_farm", True)
def grain_farm():
    """Four squares of standing corn with a barn, a mill's worth of gold. 10 x 10."""
    m = A(52); g = m.r
    for x, z, w, d in ((-2.75, 2.5, 3.9, 3.9), (2.75, 2.5, 3.9, 3.9), (-2.75, -2.4, 3.9, 3.7)):
        m.box((w + .2, .14, d + .2), (x, -.08, z), "soil", (1.1, .95, .82), tile=2.0); n = 7
        for k in range(n):   # rows of corn: a rounded swath each, its top full of ears
            zz = z - d / 2 + (k + .5) * d / n; c = np.array((1.16, 1.0, .64)) * g.uniform(.92, 1.08); h = .50 * g.uniform(.94, 1.06); q = d / n * .48; seg = 4
            for i in range(seg):
                x0, x1 = x - w / 2 + i * w / seg, x - w / 2 + (i + 1) * w / seg; hh = [h * g.uniform(.94, 1.06) for _ in range(2)]
                for s in (1, -1): f = [V(x0, .05, zz + s * q), V(x1, .05, zz + s * q), V(x1, hh[1] * .86, zz + s * q * .82), V(x0, hh[0] * .86, zz + s * q * .82)]; m.face(f if s > 0 else f[::-1], "hay", c * .84, tile=1.1, shade=[.42, .42, .95, .95]); f = [V(x0, hh[0] * .86, zz + s * q * .82), V(x1, hh[1] * .86, zz + s * q * .82), V(x1, hh[1], zz), V(x0, hh[0], zz)]; m.face(f if s > 0 else f[::-1], "hay", c * 1.15, tile=1.1, n=(0, .9, s * .43))
            for s in (1, -1): f = [V(x + s * w / 2, .05, zz + q), V(x + s * w / 2, .05, zz - q), V(x + s * w / 2, h * .86, zz - q * .8), V(x + s * w / 2, h, zz), V(x + s * w / 2, h * .86, zz + q * .8)]; m.face(f if s > 0 else f[::-1], "hay", c * .8, tile=1.1)
    bx, bz = 2.8, -2.5; b = A(53); base(b, 5.6, 4.0, .4); body(b, 5.2, 2.7, 3.6, (0, .35, 0), "planks", (1.05, .46, .34), (1.12, 1.06, .96), False, bays=(3, 2)); b.roof(3.6, 5.4, 2.4, (0, 3.0, 0), PI / 2, "roof", RED, .45, course=.55, per=2.0, wall="planks", wcol=(1.05, .46, .34), trim=(1.12, 1.06, .96), finial=(.5,)); b.arch((0, .3, 1.85), 0, 1.7, 1.2, (1.1, 1.05, .95), "beam", "door", step=False); b.cyl(1.05, 1.0, 4.4, (3.5, 0, -.4), "planks", (1.05, .80, .60), 12, tile=1.4, cap=None, foot=.7); b.rcone(1.3, 1.5, (3.5, 4.3, -.4), "roof", RED, 12, .5, 2.0, finial=(.5,)); [b.cyl(1.09, 1.08, .12, (3.5, y, -.4), "iron", IRON, 12, cap=None) for y in (1.0, 2.4, 3.8)]; m.put(shrink(b, .62), (bx - .5, 0, bz), 0)
    for a_, b_ in (((-5, 4.8), (-.9, 4.8)), ((.9, 4.8), (5, 4.8)), ((5, 4.8), (5, -4.7)), ((-5, 4.8), (-5, -4.7)), ((-5, -4.7), (5, -4.7))): m.fence(a_, b_, .75, OAK, step=1.9)
    for x, z in ((.0, -3.4), (.3, -.6), (4.3, -.3)): m.lump((x, .40, z), .52, "hay", (1.08, .95, .72), 16, (1, 1.05, 1), 1.1)
    m.put(shrink(wagon(A(3), (0, 0, 0), 0, False), .62), (0, 0, 1.6), PI / 2 + .1); m.lump((0, .75, 1.6), .5, "hay", (1.1, .95, .7), 14, (.8, .6, 1.4)); sc = V(-2.7, 0, 2.5); m.bm(sc, sc + [0, 1.75, 0], .09); m.bm(sc + [-.6, 1.25, 0], sc + [.6, 1.25, 0], .08); m.lump(sc + [0, 1.05, 0], .26, "cloth", (.55, .62, .85), 10, (1.2, 1.3, .7)); m.lump(sc + [0, 1.62, 0], .17, "hay", PINE, 10); m.cyl(.32, .04, .32, sc + [0, 1.72, 0], "hay", (.8, .62, .42), 8, cap=None); return m


@bld("EmberCrystals", "ember_crystals", True)
def ember_crystals():
    """Ember in the rock: hot prisms out of a black crust. Radius 2 (shown at 1.8)."""
    m = A(54); g = m.r
    m.mound((0, -.25, 0), 2.1, .85, 14, "basalt", (1.0, .9, .85), 2.0, 4, .45, 3, .12)
    for k in range(9): a = k * .7; m.lump((np.cos(a) * 1.7, .1, np.sin(a) * 1.7), g.uniform(.22, .42), "rock", (.36, .31, .31), 11)
    for k in range(10): a = k * 2 * PI / 10; m.beam((np.cos(a) * .5, .58, np.sin(a) * .5), (np.cos(a) * 1.75, .22, np.sin(a) * 1.75), .12, "magma", (1.5, 1.2, .9), .06, tile=.6); glow(m, 6)
    def pr(p, h, r, lean):
        p = V(*p); ax = V(lean[0], 1, lean[1]); ax /= np.linalg.norm(ax); u = np.cross(ax, [0, 0, 1.]); u /= np.linalg.norm(u); w = np.cross(u, ax); R = lambda y, rr, j: [p + ax * (y + j * .06 * h * np.cos(i * 1.7)) + (u * np.cos(i * PI / 3) + w * np.sin(i * PI / 3)) * rr for i in range(6)]; A0, A1, t = R(-.1, r * .8, 0), R(h * .72, r, 1), p + ax * h
        for i in range(6): j = (i + 1) % 6; v = [.6, .85, 1.15, 1.35, 1.0, .7][i]; f = [A0[i], A0[j], A1[j], A1[i]]; f = f if np.cross(f[1] - f[0], f[2] - f[0]).dot((f[0] + f[2]) / 2 - p - ax * h * .4) > 0 else f[::-1]; m.face(f, "plaster", (1.30 * v, .42 * v, .08 * v, .3), tile=3); f = [A1[i], A1[j], t]; f = f if np.cross(f[1] - f[0], f[2] - f[0]).dot((f[0] + f[1]) / 2 - p - ax * h * .7) > 0 else f[::-1]; m.face(f, "plaster", (1.5 * v, .72 * v, .20 * v, .3), tile=3)
    pr((0, .5, 0), 2.7, .36, (.05, -.05))
    for k in range(9): a = k * .72 + .2; q = .45 + .55 * (k % 2); pr((np.cos(a) * q, .4, np.sin(a) * q), g.uniform(.9, 2.0) * (1.1 if q < .6 else .8), g.uniform(.16, .27), (np.cos(a) * .45, np.sin(a) * .45))
    return m


@bld("StoneBridge", "stone_bridge", True)
def bridge():
    """14 m along z, deck about 1.75 up in the middle, three arches."""
    m = A(55); S = (.94, .90, .82); L = 14.0; W = 2.6; y = lambda z: .35 + 1.45 * np.cos(z / L * PI) ** .8 if abs(z) < L / 2 - .01 else .35; n = 14; zs = np.linspace(-L / 2, L / 2, n + 1)
    arches = [(-4.1, 1.25), (0, 1.6), (4.1, 1.25)]
    def under(z):
        for c, r in arches:
            if abs(z - c) < r: return np.sqrt(r * r - (z - c) ** 2) * .95 - .35
        return -1.2
    fine = sorted(set([*zs, *[c + r * np.cos(a) for c, r in arches for a in np.linspace(0, PI, 9)]]))
    for a, b in zip(fine, fine[1:]):
        if b - a < .02: continue
        am, bm = a + .001, b - .001
        for s in (1, -1): f = [V(s * W / 2, under(am), a), V(s * W / 2, under(bm), b), V(s * W / 2, y(b), b), V(s * W / 2, y(a), a)]; m.face(f[::-1] if s > 0 else f, "stone", S, tile=1.5, shade=[.7, .7, 1, 1])
        if under((a + b) / 2) > -1: m.face([V(-W / 2, under(am), a), V(W / 2, under(am), a), V(W / 2, under(bm), b), V(-W / 2, under(bm), b)], "stone", np.array(S) * .55, tile=1.5)
    for a, b in zip(zs, zs[1:]): m.face([V(-W / 2, y(b), b), V(W / 2, y(b), b), V(W / 2, y(a), a), V(-W / 2, y(a), a)], "cobble", (.98, .92, .84), tile=2.0)
    for s in (1, -1):
        for a, b in zip(zs, zs[1:]): c = (a + b) / 2; h = (y(a) + y(b)) / 2; t = np.arctan2(y(b) - y(a), b - a); m.cb((.34, .52, L / n * 1.03), (s * (W / 2 + .02), h - .02, c), "stone", np.array(S) * m.r.uniform(.94, 1.08), 0, .06, 1.5, M=rot("x", -t), under=True)
        for z in (-L / 2 + .1, L / 2 - .1): m.cb((.62, 1.4, .62), (s * (W / 2 + .05), -.2, z), "stone", S, b=.07); m.cb((.78, .16, .78), (s * (W / 2 + .05), 1.2, z), "ashlar", CREAM); m.lump((s * (W / 2 + .05), 1.52, z), .22, "stone", CREAM, 14)
        for c in (-2.1, 2.1): m.cyl(.62, .5, y(c) - .4 + .9, (s * (W / 2 + .1), -1.2, c), "stone", np.array(S) * .92, 8, tile=1.5); m.lamp((s * (W / 2 + .35), y(c) - .3, c), 1.9) if s > 0 else None
        for c, r in arches:
            for k in range(7): a = (k + .5) * PI / 7; m.cb((.24, .34, r * PI / 7 * .97), (s * (W / 2 + .03), np.sin(a) * r * .95 - .35, c + np.cos(a) * r), "ashlar", np.array(CREAM) * m.r.uniform(.92, 1.06), 0, .03, 1.5, M=rot("x", PI / 2 - a), under=True)
    for i in range(14): m.lump((m.r.choice([-1, 1]) * (W / 2 + .16), m.r.uniform(-.2, .8), m.r.choice([-5.9, -2.1, 2.1, 5.9]) + m.r.normal() * .4), m.r.uniform(.12, .26), "leaf", (.62, .92, .45), 8)
    return m


@bld("WarCamp", "war_camp", True)
def war_camp():
    m = A(56); n = 26; R = 5.7; pts = [(np.cos(a) * R, np.sin(a) * R) for a in np.linspace(PI / 2 + .24, PI / 2 + 2 * PI - .24, 22)]; m.palisade(pts, 1.7, .36, DARK); RC = (.95, .15, .10, .62)
    for s in (1, -1): m.cb((.7, 2.6, .7), (s * 1.5, 0, R - .1), "beam", DARK); m.brazier((s * 1.5, 2.6, R - .1), .1, .8, stem=False)
    m.bm((-1.7, 2.3, R - .1), (1.7, 2.3, R - .1), .24, DARK); m.lump((0, 2.55, R), .26, "plaster", (.95, .9, .8), 12); pavilion(m, (0, 0, -2.2), 1.8, 1.8, RC)
    for x, z, a in ((-3.6, -1.0, 1.2), (3.6, -1.0, -1.2), (-3.0, 2.2, 1.9), (3.2, 2.0, -1.9)): tent_a(m, (x, 0, z), a, 1.7, 2.0, 1.45, RC[:3], False)
    m.rockpile((0, 0, 1.0), .6, 8, "rock", GREY, (.14, .2), h=.05); m.flame((0, .1, 1.0), .7); rack(m, (1.6, 0, .2), -.5, 5, 1.6); m.barrel((-1.6, 0, 3.6), .9); m.crate((-1.0, 0, 3.9), .6, .3); return m


def finish(name, m, world, out):
    bake(m, 56 if not name.endswith("_far") else 32); print(f"{name:26s} {m.tris:6d} tris  {[round(float(v), 1) for v in np.concatenate([m.arrays()['p'].min(0), m.arrays()['p'].max(0)])]}")
    write_glb(f"{out}/SM_{name}.glb", {name: m})


def main():
    root = sys.argv[1]; want = [w.lower() for w in sys.argv[2:]]; inst = os.path.isdir(root + "/art/city")
    for (name, world), (f, d) in B.items():
        for g in ((0,) if world or d in ("wall", "tower", "gatehouse") else (0, 1)):
            n = (name if world else "City" + name) + ("Grand" if g else "")
            if want and not any(w in n.lower() for w in want): continue
            out = f"{root}/art/{'world' if world else 'city'}/{d}" if inst else root
            for lod in (0, 1):   # 1 = for the distance, and for the shadow
                arch.LOD = lod; m = f(g) if not world else f(); finish(n + ("_far" if lod else ""), m, world, out)
            arch.LOD = 0


if __name__ == "__main__": main()
