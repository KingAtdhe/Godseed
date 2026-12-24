"""Architecture on top of meshkit: bevelled blocks, coursed roofs with real steps between the tiles, arches of cut stones,
columns, battlements, domes, stairs, cloth; and the light baked into the vertex colours (rays, embreex).
Everything wears T_PropArray through prop.gdshader. Colour alpha is a code: 1 plain, .75 cloth in the owner's colour (waves),
.62 loose cloth (waves), .5 glows warm (fire, lamps), 0 lava, .3 glows cold (the Hollow, the storm)."""
import numpy as np
from meshkit import Mesh, rot, SL

CREAM = (1.0, .95, .86); STONE = (.98, .92, .82); GREY = (.82, .80, .80); DARKST = (.62, .60, .64)
OAK = (.80, .62, .46); DARK = (.55, .42, .33); PINE = (1.05, .88, .66); RED = (.80, .68, .66); IRON = (.9, .9, .95); WHITE = (1, 1, 1)
HOUSE = (1, 1, 1, .75); FIRE = (1, 1, 1, .5)
ROWS = {"roof": (4, .118), "slate": (4, 0.), "shingle": (4, 0.), "copper": (5, 0.), "thatch": (4, 0.)}
V = lambda *a: np.array(a, float)
LEAF = np.array([.52, .50, .50])      # the leaf tile is louder than anything that grows on the map


def _ball(sub):
    g = (1 + 5 ** .5) / 2; p = [V(*q) for q in ((-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1))]; p = [q / np.linalg.norm(q) for q in p]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(sub):
        m = {}; o = []
        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in m: q = p[a] + p[b]; p.append(q / np.linalg.norm(q)); m[k] = len(p) - 1
            return m[k]
        for a, b, c in f: x, y, z = mid(a, b), mid(b, c), mid(c, a); o += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        f = o
    return np.array(p), np.array(f)


BALL = [_ball(0), _ball(1)]


LOD = 0      # 1: the builders below make the same thing for a distant eye (a tenth of the faces), also what throws its shadow


class A(Mesh):
    """A Mesh with an eye for detail: long faces are cut up so that the baked light has somewhere to lie."""
    cut = 2.0

    def __init__(self, seed=1): super().__init__(); self.r = np.random.default_rng(seed)

    def face(self, pts, sl="planks", col=WHITE, uv=None, tile=1.0, shade=None, grain=None, n=None):
        a = 1.0
        if len(col) == 4: a = col[3]; col = col[:3]
        if sl == "leaf": col = np.array(col) * LEAF
        k0 = len(self.c); p = np.asarray(pts, float)
        super().face(p, sl, col, uv, tile, shade, grain, n)
        if len(self.c) == k0: return
        self.c[-1][:, 3] = a
        if len(p) == 4 and self.cut and not LOD:
            L0 = max(np.linalg.norm(p[1] - p[0]), np.linalg.norm(p[2] - p[3])); L1 = max(np.linalg.norm(p[3] - p[0]), np.linalg.norm(p[2] - p[1]))
            nu, nv = min(5, int(np.ceil(L0 / self.cut))), min(4, int(np.ceil(L1 / self.cut)))
            if nu * nv > 1:
                q = [getattr(self, k)[-1] for k in ("p", "n", "u", "u2", "c")]; s = np.linspace(0, 1, nu + 1); t = np.linspace(0, 1, nv + 1); T, S = np.meshgrid(t, s, indexing="ij"); S, T = S.ravel()[:, None], T.ravel()[:, None]
                o = [a_[0] * (1 - S) * (1 - T) + a_[1] * S * (1 - T) + a_[2] * S * T + a_[3] * (1 - S) * T for a_ in q]; base = self.nv - 4; idx = []
                for j in range(nv):
                    for i in range(nu): b = j * (nu + 1) + i; idx += [b, b + 1, b + nu + 2, b, b + nu + 2, b + nu + 1]
                for k, v in zip(("p", "n", "u", "u2", "c"), o): getattr(self, k)[-1] = v
                self.i[-1] = np.array(idx) + base; self.nv = base + len(o[0])

    def beam(self, a, b, w, sl="beam", col=(1, 1, 1), h=None, tile=1.0):
        if LOD and (max(w, h or w) < .18 or np.linalg.norm(V(*b) - V(*a)) < 1.2 and max(w, h or w) < .5): return
        super().beam(a, b, w, sl, col, h, tile)

    def put(self, o, at=(0, 0, 0), ry=0., s=1., col=(1, 1, 1), M=None): return self.add(o, V(*at), ry, s, col, M)

    # ---- blocks
    def cb(self, size, at, sl="stone", col=STONE, ry=0., b=.06, tile=1.5, foot=.92, M=None, top=None, edge=1.16, under=False, tcol=None):
        """A block with worn edges: bevels at its corners and round its top. at = middle of its foot."""
        if LOD: return self if max(size) < .55 else self.box(size, V(*at), sl, col, ry, M, tile, foot, "" if under else "b") or self
        x, y, z = size[0] / 2, size[1], size[2] / 2; b = min(b, x * .45, z * .45, y * .45); R = rot("y", ry) if M is None else M; at = V(*at); al = (col[3],) if len(col) == 4 else (); c0 = np.array(col[:3], float); ce = (*np.minimum(c0 * edge, 1.6), *al); col = (*c0, *al)
        lo = [(-x + b, z), (x - b, z), (x, z - b), (x, -z + b), (x - b, -z), (-x + b, -z), (-x, -z + b), (-x, z - b)]; hx, hz = x - b, z - b
        hi = [(-hx, hz), (hx, hz), (hx, hz), (hx, -hz), (hx, -hz), (-hx, -hz), (-hx, -hz), (-hx, hz)]
        P = lambda q, yy: R @ V(q[0], yy, q[1]) + at
        for k in range(8):
            a, c = lo[k], lo[(k + 1) % 8]; side = k % 2 == 0
            self.face([P(a, 0), P(c, 0), P(c, y - b), P(a, y - b)], sl, col if side else ce, tile=tile, shade=[foot, foot, 1, 1], grain=R @ V(0, 1, 0))
            ha, hc = hi[k], hi[(k + 1) % 8]
            self.face([P(a, y - b), P(c, y - b), P(hc, y), P(ha, y)] if side else [P(a, y - b), P(c, y - b), P(ha, y)], sl, ce, tile=tile, grain=R @ V(0, 1, 0))
        self.face([P((-hx, hz), y), P((hx, hz), y), P((hx, -hz), y), P((-hx, -hz), y)], top or sl, tcol or col, tile=tile)
        if under: self.face([P((-x, -z), 0), P((x, -z), 0), P((x, z), 0), P((-x, z), 0)], sl, (*c0 * .7, *al), tile=tile)
        return self

    def post(self, at, h, w=.22, col=OAK, foot_stone=True):
        if LOD: return self if w < .14 else self.box((w, h, w), at, "beam", col, foot=.8, skip="bt") or self
        if foot_stone: self.cb((w * 1.9, .34, w * 1.9), at, "stone", GREY, b=.04, tile=1.0)
        self.box((w, h, w), at, "beam", col, foot=.8, skip="b", grain=(0, 1, 0), tile=.9); return self

    def bm(self, a, b, w=.18, col=OAK, h=None, sl="beam"):
        if LOD and (max(w, h or w) < .2 or np.linalg.norm(V(*b) - V(*a)) < 1.5): return self
        self.beam(a, b, w, sl, col, h, tile=.9); return self

    def braces(self, x, y, z, w, col=OAK, ax="x", l=.7):
        if LOD: return self
        for s in w:
            d = V(s * l, 0, 0) if ax == "x" else V(0, 0, s * l); self.bm(V(x, y - l, z), V(x, y, z) + d, .12, col)
        return self

    # ---- roofs
    def strip(self, a0, a1, b1, b0, sl, col, c, per, drop, shade=(1, 1, .86, .86)):
        """One course of tiles: a = its lower edge (lifted), b = its upper one."""
        rows, off = ROWS.get(sl, (4, 0.)); v1 = off + ((c % rows) + 1) / rows; v0 = v1 - getattr(self, 'span', 1) / rows + .004; L = np.linalg.norm(V(*a1) - a0); L2 = np.linalg.norm(V(*b1) - b0); m = (L - L2) / 2; o = self.r.random() * 3 if False else (c * .37) % 1
        uv = [(o, v1), (o + L / per, v1), (o + (L - m) / per, v0), (o + m / per, v0)]
        self.face([a0, a1, b1, b0], sl, np.array(col) * self.r.uniform(.93, 1.05), uv=uv, shade=shade)
        if drop is not None: self.face([V(*a0) - drop, V(*a1) - drop, a1, a0], sl, np.array(col) * .55, uv=[(o, v1 - .02), (o + L / per, v1 - .02), (o + L / per, v1 - .05), (o, v1 - .05)])

    def roof(self, w, d, h, at, ry=0., sl="roof", col=RED, over=.35, course=.42, per=1.55, lift=.055, sag=.05, flare=.12, wall=None, wcol=CREAM, wtile=2.2, trim=OAK, tsl="beam", ridge=True, seg=None, finial=None, thick=.13, one=0, barge=.17):
        """A pitched roof, ridge along local z, w wide and d long, over walls whose top is at `at`. one = +-1: only that slope."""
        if LOD: R = rot("y", ry); at = V(*at); W, D = w / 2, d / 2 + over; ex = W + over; ey = -over * h / W * .72; rows = ROWS.get(sl, (4, 0))[0]; q = np.hypot(ex, h - ey) / course / rows; Q = lambda x, y, z: R @ V(x, y, z) + at
        if LOD:
            for s in ((1, -1) if one == 0 else (one,)): a = [Q(s * ex, ey + thick, s * D), Q(s * ex, ey + thick, -s * D), Q(0, h + thick, -s * D), Q(0, h + thick, s * D)]; self.face(a, sl, np.array(col) * .92, uv=[(0, q), (2 * D / per, q), (2 * D / per, 0), (0, 0)], shade=(1, 1, .9, .9)); b = [Q(s * ex, ey, -s * D), Q(s * ex, ey, s * D), Q(0, h, s * D), Q(0, h, -s * D)]; self.face(b, "planks", (.4, .33, .28), tile=2)
            for e in (1, -1):
                if wall is not None: a = [Q(-W, 0, e * d / 2), Q(W, 0, e * d / 2), Q(0, h, e * d / 2)]; self.face(a if e > 0 else a[::-1], wall, wcol, tile=wtile)
                if barge:
                    for s in (1, -1): a = [Q(s * ex, ey - .1, e * D), Q(s * ex, ey + thick + .1, e * D), Q(0, h + thick + .1, e * D), Q(0, h - .1, e * D)]; self.face(a if s * e > 0 else a[::-1], tsl, trim, tile=.9)
            return self
        R = rot("y", ry); at = V(*at); W, D = w / 2, d / 2 + over; ex = W + over; slope = h / W; ey = -over * slope * .72
        Q = lambda x, y, z: R @ V(x, y, z) + at
        nc = max(3, int(round(np.hypot(ex, h - ey) / course))); seg = seg or max(1, int(round(d / 3.2))); zs = np.linspace(-D, D, seg + 1)
        prof = lambda t: (ex * (1 - t), ey + (h - ey) * (t * (1 - flare) + flare * t * t))
        dip = lambda z, t: -sag * h * .5 * t * (1 - (z / D) ** 2); nrm = V(h - ey, ex, 0) / np.hypot(ex, h - ey)
        for s in ((1, -1) if one == 0 else (one,)):
            jit = self.r.normal(size=(nc + 1, seg + 1)) * .012
            for c in range(nc):
                x0, y0 = prof(c / nc); x1, y1 = prof((c + 1) / nc)
                for k in range(seg):
                    q = []
                    for (x, y, t, l, j) in ((x0, y0, c / nc, lift, c), (x1, y1, (c + 1) / nc, 0, c + 1)):
                        for z, i in ((zs[k], k), (zs[k + 1], k + 1)): o = nrm * (l + thick); q.append(Q(s * (x + o[0]), y + o[1] + dip(z, t) + jit[j, i] * (0 < j < nc), z))
                    a0, a1, b0, b1 = q; dr = R @ V(s * nrm[0], nrm[1], 0) * (lift + (thick * .9 if c == 0 else 0))
                    if s > 0: self.strip(a1, a0, b0, b1, sl, col, c, per, dr)
                    else: self.strip(a0, a1, b1, b0, sl, col, c, per, dr)
            if one == 0 or True:
                e = nrm * thick   # underside, seen from the open sheds
                x0, y0 = prof(0); x1, y1 = prof(1); a = [Q(s * x0, y0, -D), Q(s * x0, y0, D), Q(s * x1, y1, D), Q(s * x1, y1, -D)]; self.face(a if s > 0 else a[::-1], "planks", (.48, .40, .34), tile=1.6)
            for e in (1, -1):   # barge boards that follow the slope
                pr = [prof(t) for t in np.linspace(0, 1, 4)]
                for (xa, ya), (xb, yb) in zip(pr, pr[1:]):
                    if barge: self.beam(Q(s * xa, ya + thick * .7, e * D), Q(s * xb, yb + thick * .7 + (0), e * D), .10, tsl, trim, barge * 1.35 if False else .30, tile=.9) if False else self.face(*self._board(Q, s, xa, ya, xb, yb, e, D, thick, barge), tsl, trim, tile=.9, grain=R @ V(-s, slope, 0))
                    if barge:
                        o = .06; a = [Q(s * xa, ya + thick + .09, e * (D + o)), Q(s * xb, yb + thick + .09, e * (D + o)), Q(s * xb, yb + thick + .09, e * (D - .12)), Q(s * xa, ya + thick + .09, e * (D - .12))]; self.face(a if s * e > 0 else a[::-1], tsl, np.array(trim[:3]) * 1.15, tile=.9)
        if wall is not None:
            for e in (1, -1):
                pr = [prof(t) for t in (.0, .5, 1.)]; y0 = 0; hp = [(-W, 0), (W, 0)] + [(x, y) for x, y in ((pr[1][0], pr[1][1] - .02), (0, h - .02), (-pr[1][0], pr[1][1] - .02))]; hp = [q for q in hp if q[1] >= 0]
                a = [Q(x, y, e * d / 2) for x, y in hp]; self.face(a if e > 0 else a[::-1], wall, wcol, tile=wtile)
        if ridge and one == 0: self.ridge(Q, h + thick + .02, D, sl, col, lambda z: dip(z, 1), finial)
        return self

    def _board(self, Q, s, xa, ya, xb, yb, e, D, thick, bw):
        z = e * (D + .06); a = [Q(s * xa, ya - bw * .75, z), Q(s * xb, yb - bw * .75, z), Q(s * xb, yb + thick + .09, z), Q(s * xa, ya + thick + .09, z)]; return (a if s * e < 0 else a[::-1],)

    def ridge(self, Q, y, D, sl, col, dip=lambda z: 0, finial=None, w=.19):
        n = max(2, int(2 * D / .52)); zs = np.linspace(-D, D, n + 1); c = np.array(col) * .92 if sl != "thatch" else np.array((.80, .66, .46)); s2 = sl if sl != "thatch" else "planks"
        for k in range(n):
            z0, z1 = zs[k], zs[k + 1] + .03; u = .03 * (k % 2); y0 = y + dip((z0 + z1) / 2) + u; cc = c * self.r.uniform(.9, 1.08)
            for s in (1, -1):
                a = [Q(s * w, y0 - .12, z0), Q(s * w, y0 - .12, z1), Q(s * .06, y0 + .08, z1), Q(s * .06, y0 + .08, z0)]; self.face(a[::-1] if s < 0 else a, s2, cc, uv=[(0, .2), (.3, .2), (.3, .1), (0, .1)]) if False else self.face(a if s < 0 else a[::-1], s2, cc, uv=[(.0, .30), (.0, .22), (.2, .22), (.2, .30)])
            self.face([Q(-.06, y0 + .08, z1), Q(.06, y0 + .08, z1), Q(.06, y0 + .08, z0), Q(-.06, y0 + .08, z0)], s2, cc * 1.12, uv=[(0, .3), (.1, .3), (.1, .22), (0, .22)])
        for e in (1, -1): z = e * D; a = [Q(-w, y - .12, z), Q(w, y - .12, z), Q(.06, y + .1, z), Q(-.06, y + .1, z)]; self.face(a if e > 0 else a[::-1], s2, c * .8, uv=[(0, .2), (.2, .2), (.2, .1), (0, .1)])
        if finial:
            for e in (1, -1): p = Q(0, y + .05, e * (D - .1)); self.finial(p, *finial)

    def finial(self, p, s=.5, col=WHITE, sl="gold", n=6):
        if LOD and s < .7: return self
        for r0, r1, h, y in ((.10, .20, .16, 0), (.20, .10, .16, .16), (.06, .06, .12, .32), (.11, .0, .62, .44)): self.cyl(r0 * s * 1.6, r1 * s * 1.6, h * s * 1.6, V(*p) + [0, y * s * 1.6, 0], sl, col, n, foot=1., cap=None)
        return self

    def hip(self, w, d, h, at, ry=0., sl="roof", col=RED, over=.35, course=.42, per=1.55, lift=.055, trim=None, flare=.14, top=0., thick=.12, finial=None, hips=True):
        """Four slopes. w <= d; top = how far up it is cut flat (0..1 of the half width that stays)."""
        self.span = max(1, np.hypot(w / 2, h) / course / 2) if LOD else 1
        R = rot("y", ry); at = V(*at); W, D = w / 2 + over, d / 2 + over; Q = lambda x, y, z: R @ V(x, y, z) + at; ey = -over * h / W * .7; nc = 2 if LOD else max(3, int(round(np.hypot(W, h) / course))); hips = hips and not LOD; T = 1 - top
        def ring(t, l=0.): x = W * (1 - t * T); return x + l, D - W * t * T + l, ey + (h - ey) * (t * (1 - flare) + flare * t * t) + l * W / h * .8 + thick
        for c in range(nc):
            a, b = ring(c / nc, lift * .7), ring((c + 1) / nc); dr = V(0, lift * 1.2 + (thick if c == 0 else 0), 0)
            la = [(-a[0], a[1]), (a[0], a[1]), (a[0], -a[1]), (-a[0], -a[1])]; lb = [(-b[0], b[1]), (b[0], b[1]), (b[0], -b[1]), (-b[0], -b[1])]
            for k in range(4):
                p, q, r_, s_ = la[k], la[(k + 1) % 4], lb[(k + 1) % 4], lb[k]; self.strip(Q(p[0], a[2], p[1]), Q(q[0], a[2], q[1]), Q(r_[0], b[2], r_[1]), Q(s_[0], b[2], s_[1]), sl, col, c, per, dr)
        a = ring(0); self.face([Q(-a[0], a[2] - thick, -a[1]), Q(a[0], a[2] - thick, -a[1]), Q(a[0], a[2] - thick, a[1]), Q(-a[0], a[2] - thick, a[1])], "planks", (.45, .38, .32), tile=1.6)
        tr = trim or np.array(col) * .84; tsl = sl if trim is None else "beam"; b = ring(1)
        if hips:
            pr = [ring(t) for t in np.linspace(0, 1, 4)]
            for sx, sz in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
                for u, v in zip(pr, pr[1:]): self.beam(Q(sx * u[0], u[2] + .05, sz * u[1]), Q(sx * v[0], v[2] + .05, sz * v[1]), .17, tsl, tr, .13, tile=1.4)
        if LOD: return self
        if d > w + .05 and top == 0: self.ridge(lambda x, y, z: Q(x, y, z), h + thick + .03, D - W, sl, col, finial=finial)
        elif finial and top == 0: self.finial(Q(0, h + thick, 0), *finial)
        if top: self.face([Q(-b[0], b[2], b[1]), Q(b[0], b[2], b[1]), Q(b[0], b[2], -b[1]), Q(-b[0], b[2], -b[1])], "planks", DARK)
        return self

    def rcone(self, r, h, at, sl="roof", col=RED, n=14, course=.42, per=1.5, lift=.05, flare=.2, finial=(.6,), tip=.0):
        if LOD: n = min(n, 8)
        at = V(*at); nc = 2 if LOD else max(3, int(round(np.hypot(r, h) / course))); an = np.arange(n + 1) * 2 * np.pi / n; rows, off = ROWS.get(sl, (4, 0.)); rep = max(2, round(2 * np.pi * r / per))
        prof = lambda t: (r * ((1 - t) * (1 - flare) + flare * (1 - t) ** 2) + tip * t, h * t)
        for c in range(nc):
            (r0, y0), (r1, y1) = prof(c / nc), prof((c + 1) / nc); r0 += lift * .6; y0 += lift * .4; v1 = off + ((c % rows) + 1) / rows; v0 = v1 - (np.hypot(r, h) / course / nc if LOD else 1) / rows + .004; nn = V(y1 - y0, r0 - r1); nn /= np.linalg.norm(nn); g = self.r.uniform(.93, 1.05); rp = max(2, round(rep * (r0 / r) + .2)); P, N, U, C, I = [], [], [], [], []
            for k in range(n + 1):
                d = V(np.cos(an[k]), 0, np.sin(an[k])); no = d * nn[0] + V(0, nn[1], 0)
                for rr, yy, v, sh in ((r0, y0, v1, 1.0), (max(r1, 0.001), y1, v0, .86)): P.append(d * rr + [0, yy, 0] + at); N.append(no); U.append([-k / n * rp + c * .37, v]); C.append([*(np.array(col[:3]) * g * sh), 1])
                P.append(d * r0 + [0, y0, 0] + at); N.append(d); U.append([-k / n * rp, v1 - .02]); C.append([*(np.array(col[:3]) * .5), 1]); P.append(d * (r0 - lift * .3) + [0, y0 - lift - (.10 if c == 0 else 0), 0] + at); N.append(d); U.append([-k / n * rp, v1 - .05]); C.append([*(np.array(col[:3]) * .4), 1])
                if k < n: q = k * 4; I += [q, q + 1, q + 5, q, q + 5, q + 4, q + 3, q + 2, q + 6, q + 3, q + 6, q + 7]
            self.verts(P, N, U, np.tile([SL[sl], 0.], (len(P), 1)), C, I)
        if finial and not LOD: self.finial(at + [0, h - .08, 0], *finial)
        return self

    def dome(self, r, h, at, sl="gold", col=WHITE, n=16, m=6, tile=1.6, ribs=0, ribcol=WHITE, a0=0., a1=2 * np.pi, start=0., ribsl="gold", ribw=.13):
        if LOD: n, m, ribs = min(n, 12), 4, 0
        at = V(*at); P, N, U, C, I = [], [], [], [], []; an = np.linspace(a0, a1, n + 1); full = a1 - a0 > 6.2; rep = max(2, round((a1 - a0) * r / tile))
        for j in range(m + 1):
            t = start + (1 - start) * j / m; ph = t * np.pi / 2; rr, y = r * np.cos(ph), h * np.sin(ph)
            for k in range(n + 1): d = V(np.cos(an[k]), 0, np.sin(an[k])); P.append(d * rr + [0, y, 0] + at); no = d * np.cos(ph) / r + V(0, np.sin(ph) / h, 0); N.append(no / np.linalg.norm(no)); U.append([-k / n * rep, -ph * (r + h) / 2 / tile]); C.append([*(np.array(col[:3]) * (.86 + .16 * t)), 1])
        for j in range(m):
            for k in range(n): q = j * (n + 1) + k; I += [q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2]
        self.verts(P, N, U, np.tile([SL[sl], 0.], (len(P), 1)), C, I)
        for i in range(ribs):
            a = i * 2 * np.pi / ribs; d = V(np.cos(a), 0, np.sin(a)); pt = [at + d * r * 1.015 * np.cos(p) + [0, h * 1.015 * np.sin(p), 0] for p in np.linspace(0, np.pi / 2, m + 1)]
            for p, q in zip(pt, pt[1:]): self.beam(p, q, ribw, ribsl, ribcol, ribw * .7, tile=1.5)
        return self

    # ---- walls, openings
    def ring(self, r0, r1, y, h, at=(0, 0, 0), sl="stone", col=STONE, n=20, tile=1.5, foot=.85, bev=.05, top=None):
        """A round step: side, worn edge, top."""
        if LOD: n = min(n, 14); bev = .001
        at = V(*at) + [0, y, 0]; o = len(self.p); self.cyl(r1, r1, h - bev, at, sl, col, n, tile=tile, foot=foot, cap=None); self.cyl(r1, r1 - bev, bev, at + [0, h - bev, 0], sl, np.array(col[:3]) * 1.16, n, tile=tile, foot=1., cap=None)
        an = np.arange(n + 1) * 2 * np.pi / n
        for k in range(n):
            d0, d1 = V(np.cos(an[k]), 0, np.sin(an[k])), V(np.cos(an[k + 1]), 0, np.sin(an[k + 1])); rr = r1 - bev; rep = max(1, round(2 * np.pi * rr / tile)); y_ = V(0, h, 0)
            if r0 > .01: self.face([at + d1 * rr + y_, at + d0 * rr + y_, at + d0 * r0 + y_, at + d1 * r0 + y_], top or sl, col, uv=[((k + 1) / n * rep, 0), (k / n * rep, 0), (k / n * rep, (rr - r0) / tile), ((k + 1) / n * rep, (rr - r0) / tile)])
            else: self.face([at + d1 * rr + y_, at + d0 * rr + y_, at + y_], top or sl, col, tile=tile)
        return self

    def crenel(self, a, b, y, w=.5, h=.55, step=.95, sl="stone", col=STONE, t=.42, cap=True, tile=1.5):
        if LOD: step *= 1.7
        a, b = V(a[0], y, a[1]), V(b[0], y, b[1]); L = np.linalg.norm(b - a); d = (b - a) / L; n = max(1, int(round(L / step))); ry = np.arctan2(-d[2], d[0])
        for k in range(n): p = a + d * L * (k + .5) / n; self.cb((L / n * w * 1.1, h, t), p, sl, col, ry, .05, tile)
        return self

    def tower(self, r, h, at, sl="stone", col=STONE, n=14, roof=("roof", RED, 1.5), base=.5, tile=1.5, bat=True, win=3, belt=True, head=.34, hh=1.0, rfin=(.5,), rn=None):
        """A round tower: battered foot, belt, head on corbels with battlements, a coursed cone on it."""
        if LOD: n = min(n, 9); win = 0; bat = False; belt = False
        at = V(*at); self.cyl(r * 1.24, r * 1.03, base, at, sl, np.array(col) * .94, n, tile=tile, foot=.75, cap=None); self.cyl(r * 1.02, r * .95, h - base, at + [0, base, 0], sl, col, n, tile=tile, foot=.9, cap=None)
        if belt: self.ring(r * .9, r * 1.07, h * .55, .18, at, sl, np.array(col) * 1.08, n, tile)
        R2 = r + head; nb = 0 if LOD else max(8, int(2 * np.pi * R2 / .75))
        for k in range(nb): a = k * 2 * np.pi / nb; self.box((.24, .42, head + .15), at + [np.cos(a) * (r * .95 + head * .4), h - .42, np.sin(a) * (r * .95 + head * .4)], sl, np.array(col) * .9, ry=np.pi / 2 - a, tile=tile, foot=.6, taper=1.0)
        self.ring(.01, R2, h, hh * .45, at, sl, col, n, tile, top="flag")
        if bat:
            nb = max(6, int(2 * np.pi * R2 / 1.05))
            for k in range(nb): a = (k + .5) * 2 * np.pi / nb; self.cb((2 * np.pi * R2 / nb * .56, hh * .55, .32), at + [np.cos(a) * (R2 - .19), h + hh * .45, np.sin(a) * (R2 - .19)], sl, col, np.pi / 2 - a, .05, tile)
        if roof:
            self.cyl(r * .78, r * .78, hh * .75, at + [0, h + hh * .4, 0], "plaster" if sl != "basalt" else sl, (.62, .52, .42), n, tile=tile, cap=None, foot=.7); self.rcone(R2 + .16, (R2) * roof[2], at + [0, h + hh * 1.02, 0], roof[0], roof[1], rn or n, finial=rfin)
        for k in range(win): a = k * 2.2 + .9; self.slit(at + V(np.cos(a), 0, np.sin(a)) * r * .985 + [0, h * (.32 + .20 * k), 0], np.pi / 2 - a, .55, .16, col)
        return self

    def frame(self, at, ry): R = rot("y", ry); at = V(*at); return lambda x, y, z: R @ V(x, y, z) + at

    def slit(self, at, ry, h=.8, w=.18, col=STONE):
        if LOD: return self
        Q = self.frame(at, ry); self.face([Q(-w / 2, 0, .05), Q(w / 2, 0, .05), Q(w / 2, h, .05), Q(-w / 2, h, .05)], "window", (.16, .13, .15), tile=4)
        for s in (1, -1): self.box((.12, h + .1, .14), Q(s * (w / 2 + .06), -.05, .03), "stone", np.array(col[:3]) * 1.05, ry, tile=1.4, skip="b")
        self.box((w + .30, .14, .18), Q(0, h, .03), "stone", np.array(col[:3]) * 1.08, ry, tile=1.4); return self

    def win(self, at, ry, w=.7, h=.95, trim=OAK, shut=None, sill=True, sl="beam", box=False):
        """A casement: panes set back in a frame, a sill, shutters if asked."""
        if LOD: Q = self.frame(at, ry); self.face([Q(-w / 2, 0, .06), Q(w / 2, 0, .06), Q(w / 2, h, .06), Q(-w / 2, h, .06)], "window", (.8, .75, .7), uv=[(.0, 1.), (1., 1.), (1., .0), (.0, .0)]); return self
        Q = self.frame(at, ry); self.face([Q(-w / 2, 0, .02), Q(w / 2, 0, .02), Q(w / 2, h, .02), Q(-w / 2, h, .02)], "window", WHITE, uv=[(.1, .9), (.9, .9), (.9, .1), (.1, .1)]); t = .11
        for s in (1, -1): self.box((t, h + t, .12), Q(s * (w / 2 + t / 2), -t / 2, .05), sl, trim, ry, skip="bk", foot=.95, grain=(0, 1, 0))
        self.box((w + t * 2.6, t * 1.2, .17), Q(0, h, .05), sl, np.array(trim) * 1.08, ry, skip="k", foot=.95, grain=(1, 0, 0))
        if sill: self.box((w + t * 3, t, .26), Q(0, -t, .08), sl, np.array(trim) * 1.12, ry, skip="k", foot=.9, grain=(1, 0, 0))
        if shut is not None:
            for s in (1, -1): self.box((w * .48, h, .06), Q(s * (w / 2 + t + w * .25), 0, .05), "planks", shut, ry, tile=.8, skip="bk", foot=.9)
        if box:
            self.box((w + .2, .2, .24), Q(0, -.32, .16), "planks", DARK, ry, tile=.8)
            for k in range(4): self.lump(Q(-w * .42 + k * w * .28, -.05, .18), .13, "leaf", (.55, .85, .4)); self.lump(Q(-w * .36 + k * w * .26, .03, .23), .06, "plaster", [(1, .25, .2), (1, .75, .25), (.95, .95, .9), (.8, .4, .8)][k])
        return self

    def lump(self, at, r, sl="leaf", col=WHITE, n=9, sq=(1, 1, 1), tile=1.0, lo=.7, cut=False):
        """A soft or rough lump. Rock is cut in facets; leaves, sacks, straw are round."""
        if LOD and r * max(sq) < .24: return self
        al = col[3] if len(col) == 4 else 1; at = V(*at)
        if cut or sl in ("rock", "stone", "ashlar", "magma", "basalt"):
            p = self.r.normal(size=(8 if LOD else max(n, 10), 3)); p /= np.linalg.norm(p, axis=1, keepdims=True); p *= np.array(sq) * r * self.r.uniform(.90, 1.1, (len(p), 1)); k = len(self.c); self.hull(p + at, sl, np.array(col[:3]), tile, lo=lo, vary=self.r)
            for q in self.c[k:]: q[:, 3] = al
            return self
        d, f = BALL[1 if r > .30 and not LOD else 0]; w = 1 + self.r.normal(size=len(d)) * (.07 if sl == "leaf" else .035); p = d * w[:, None] * np.array(sq) * r; n_ = d / np.array(sq); n_ /= np.linalg.norm(n_, axis=1, keepdims=True); c = np.ones((len(d), 4)); t = np.clip(d[:, 1] * .5 + .5, 0, 1); c[:, :3] = np.array(col[:3]) * (lo + (1.08 - lo) * t)[:, None] * (LEAF if sl == "leaf" else 1); c[:, 3] = al
        k = self.r.random(2); uv = np.stack([np.arctan2(d[:, 2], d[:, 0]) / 6.28 * max(1, round(6.28 * r / tile)), -d[:, 1] * r / tile], 1) + k; uv = np.stack([(p[:, 0] + p[:, 2] * .3), -(p[:, 1] + p[:, 2] * .7)], 1) / tile + k
        self.verts(p + at, n_, uv, np.tile([SL[sl], 0.], (len(d), 1)), c, f.ravel()); return self

    def tube(self, pts, rad, sl="plaster", col=WHITE, n=7, tile=1.6, caps=True, under=.62, sq=1.):
        """A soft limb through pts, rad = radius (or (wide, high)) at each: bodies, boughs, roots. Dark below, light above."""
        if LOD: n = 4; caps = False
        pts = [V(*p) for p in pts]; R = [(r, r) if np.ndim(r) == 0 else r for r in rad]; P, N, U, C, I = [], [], [], [], []; col = np.array(col); al = col[3] if len(col) == 4 else 1; L = 0; up0 = V(0, 1, 0)
        if caps: a, b = pts[0] - (pts[1] - pts[0]) / max(np.linalg.norm(pts[1] - pts[0]), 1e-6) * max(R[0]) * .5, pts[-1] + (pts[-1] - pts[-2]) / max(np.linalg.norm(pts[-1] - pts[-2]), 1e-6) * max(R[-1]) * .5; pts = [a] + pts + [b]; R = [(.002, .002)] + R + [(.002, .002)]
        for k, p in enumerate(pts):
            d = pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]; d /= np.linalg.norm(d) + 1e-9; s = np.cross(d, up0 if abs(d[1]) < .95 else V(0, 0, 1)); s /= np.linalg.norm(s); u = np.cross(s, d); L += np.linalg.norm(p - pts[k - 1]) if k else 0; rr = max(max(q) for q in R)
            for j in range(n + 1): a = j * 2 * np.pi / n; o = s * np.cos(a) * R[k][0] + u * np.sin(a) * R[k][1]; nn = s * np.cos(a) / max(R[k][0], .01) + u * np.sin(a) / max(R[k][1], .01); nn /= np.linalg.norm(nn); P.append(p + o); N.append(nn); U.append([j / n * max(1, round(6.28 * rr / tile)), L / tile]); C.append([*(col[:3] * (under + (1.05 - under) * np.clip(nn[1] * .5 + .5, 0, 1)) * (LEAF if sl == "leaf" else 1)), al])
            if k:
                for j in range(n): q = (k - 1) * (n + 1) + j; I += [q, q + 1, q + n + 2, q, q + n + 2, q + n + 1]
        P = np.array(P); t = np.array(I).reshape(-1, 3); f = np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]]); nm = np.array(N)[t[:, 0]]
        if (f * nm).sum() < 0: t = t[:, ::-1]
        self.verts(P, N, U, np.tile([SL[sl], 0.], (len(P), 1)), C, t.ravel()); return self

    def rockpile(self, at, r, n=8, sl="rock", col=GREY, s=(.18, .4), tile=1.2, h=.5):
        if LOD: return self.lump(V(*at) + [0, .1, 0], r * .7, sl, col, 8, (1, .5, 1), tile) if r > .7 else self
        for i in range(n): a = self.r.random() * 6.28; q = r * np.sqrt(self.r.random()); k = self.r.uniform(*s); self.lump(V(*at) + [np.cos(a) * q, (1 - q / r) * h + k * .3, np.sin(a) * q], k, sl, np.array(col) * self.r.uniform(.8, 1.12), 9, (1, .75, 1), tile, .6)
        return self

    def lancet(self, at, ry, w=1., h=2.6, col=WHITE, sl="lancet", deep=.10, frame=None):
        if LOD: Q = self.frame(at, ry); self.face([Q(-w / 2, 0, .06), Q(w / 2, 0, .06), Q(w / 2, h, .06), Q(-w / 2, h, .06)], sl, col, uv=[(0, 1), (1, 1), (1, 0), (0, 0)]); return self
        Q = self.frame(at, ry); self.face([Q(-w / 2, 0, deep), Q(w / 2, 0, deep), Q(w / 2, h, deep), Q(-w / 2, h, deep)], sl, col, uv=[(0, 1), (1, 1), (1, 0), (0, 0)])
        for s in (1, -1): a = [Q(s * w / 2, 0, deep), Q(s * w / 2, 0, -.02), Q(s * w / 2, h, -.02), Q(s * w / 2, h, deep)]; self.face(a if s > 0 else a[::-1], "ashlar", frame or STONE, tile=1.4)
        self.face([Q(-w / 2, h, deep), Q(w / 2, h, deep), Q(w / 2, h, -.02), Q(-w / 2, h, -.02)], "ashlar", frame or STONE, tile=1.4); self.box((w + .16, .12, .26), Q(0, -.1, deep - .02), "ashlar", np.array(frame or STONE) * 1.1, ry, tile=1.4); return self

    def arch(self, at, ry, w=1.4, h=1.5, col=STONE, sl="ashlar", fill="door", fcol=WHITE, d=.32, n=7, t=.30, step=True, key=None, back=.02):
        """An arched opening framed in cut stones. h = to the spring of the arch. fill: door, window, dark, fire, None."""
        Q = self.frame(at, ry); r = w / 2; col = np.array(col); an = np.linspace(0, np.pi, 11)
        if fill:
            pts = [(-r, 0), (r, 0)] + [(np.cos(a) * r, h + np.sin(a) * r) for a in an]; H = h + r; sl2, c2 = {"door": ("door", fcol), "window": ("window", fcol), "dark": ("planks", (.10, .08, .08)), "fire": ("magma", (1.25, 1.1, 1, .5)), "cold": ("cloth", (.35, .85, 1.0, .3))}[fill]
            self.face([Q(x, y, back) for x, y in pts], sl2, c2, uv=[(.03 + .94 * (x + r) / w, 1 - .97 * y / H) for x, y in pts])
            if fill == "door": self.box((.05, H - .1, .05), Q(0, 0, back + .02), "iron", IRON, ry)
        if LOD: return self
        for s in (1, -1):
            m = max(2, int(round(h / .5)))
            for k in range(m): self.cb((t * (1.18 if k % 2 == 0 else 1.0), h / m - .015, d), Q(s * (r + t * .5), k * h / m, d * .12), sl, col * self.r.uniform(.92, 1.08), ry, .035, 1.4)
        R = rot("y", ry)
        for k in range(n):
            a = (k + .5) * np.pi / n; L = np.pi * (r + t * .5) / n * .98; kk = key is not None and k == n // 2; M = R @ rot("z", a - np.pi / 2); o = Q(np.cos(a) * r, h + np.sin(a) * r, d * (.12 if not kk else .2)); self.cb((L * (1.05 if not kk else 1.2), t * (1. if not kk else 1.45), d), o, sl if not kk else key, col * self.r.uniform(.92, 1.08) if not kk else WHITE, 0, .035, 1.4, M=M, under=True)
        if step: self.cb((w + t * 2.2, .16, .55), Q(0, -.02, .42), "stone", np.array(GREY), ry, .04)
        return self

    def column(self, at, h, r=.22, sl="marble", col=WHITE, n=10, base=True, cap="marble", ccol=WHITE, gild=False):
        if LOD: self.cyl(r * 1.1, r, h, at, sl, col, 5, foot=.88, cap=None, tile=2.4); return self
        at = V(*at)
        if base: self.cb((r * 2.9, .16, r * 2.9), at, cap, ccol, b=.03, tile=2); self.cyl(r * 1.3, r * 1.05, .12, at + [0, .16, 0], cap if not gild else "gold", ccol, n, foot=.95, cap=None)
        y0 = .28 if base else 0; self.cyl(r, r * .86, h - y0 - .30, at + [0, y0, 0], sl, col, n, foot=.88, cap=None, tile=2.4); self.cyl(r * .86, r * 1.3, .17, at + [0, h - .30, 0], "gold" if gild else cap, ccol, n, foot=.9, cap=None); self.cb((r * 2.9, .14, r * 2.9), at + [0, h - .14, 0], cap, ccol, b=.03, tile=2, under=True); return self

    def stairs(self, w, n, at, ry=0., rise=.17, run=.30, sl="stone", col=STONE, sides=None, ssl="ashlar"):
        """Steps that climb toward local -z; `at` = the front of the lowest."""
        if LOD: return self.box((w, rise * n * .55, run * n), self.frame(at, ry)(0, 0, -run * n / 2), sl, col, ry, tile=1.4) or self
        Q = self.frame(at, ry)
        for k in range(n): self.cb((w, rise * (k + 1), run + .02), Q(0, 0, -(k + .5) * run), sl, col, ry, .03, 1.4)
        if sides:
            for s in (1, -1): self.cb((sides, rise * n + .22, run * n + .1), Q(s * (w / 2 + sides / 2), 0, -n * run / 2), ssl, col, ry, .05, 1.4)
        return self

    def boxroof(self, w, d, at, y): pass

    # ---- furniture
    def hang(self, at, ry, w=.7, h=1.8, col=HOUSE, trim=True, pole=True):
        """A long banner on a wall, its foot cut to two points, the owner's colour, gilt mark."""
        if LOD: Q = self.frame(at, ry); self.face([Q(-w / 2, -h * .9, .12), Q(w / 2, -h * .9, .12), Q(w / 2, 0, .12), Q(-w / 2, 0, .12)], "cloth", col, tile=1.2); return self
        Q = self.frame(at, ry); n = 4; pts = lambda y: 1.
        for k in range(n):
            y0, y1 = -h * (k + 1) / n, -h * k / n; z0, z1 = .10 + .05 * np.sin(k + 1), .10 + .05 * np.sin(k); s0, s1 = 1 - .10 * (k + 1), 1 - .10 * k
            if k < n - 1: self.face([Q(-w / 2, y0, z0), Q(w / 2, y0, z0), Q(w / 2, y1, z1), Q(-w / 2, y1, z1)], "cloth", col, tile=1.2, shade=[s0, s0, s1, s1], n=rot("y", ry) @ V(0, .2, .98))
            else:
                for s in (1, -1): a = [Q(0, y0 + h / n * .55, z0), Q(s * w / 2, y0 - h / n * .1, z0), Q(s * w / 2, y1, z1), Q(0, y1, z1)]; self.face(a if s > 0 else a[::-1], "cloth", col, tile=1.2, shade=[s0, s0, s1, s1], n=rot("y", ry) @ V(0, .2, .98))
        if trim:
            z = .175; c = -h * .42; k = w * .30
            for a, b in ((1., .72), (.40, 0.)):
                o = [(0, k * 1.35), (k, 0), (0, -k * 1.35), (-k, 0)]
                for i in range(4): p, q = o[i], o[(i + 1) % 4]; self.face([Q(p[0] * a, c + p[1] * a, z), Q(p[0] * b, c + p[1] * b, z), Q(q[0] * b, c + q[1] * b, z), Q(q[0] * a, c + q[1] * a, z)] if b else [Q(p[0] * a, c + p[1] * a, z), Q(0, c, z), Q(q[0] * a, c + q[1] * a, z)], "gold", (1.1, 1.05, 1), tile=1.)
        if pole: self.bm(Q(-w * .62, .04, .12), Q(w * .62, .04, .12), .08, DARK)
        return self

    def flag(self, at, h=2.2, w=1.1, ry=0., col=HOUSE, r=.04, fin=True, fh=.62):
        """A pole with a swallow-tailed flag."""
        if LOD: at = V(*at); Q = self.frame(at + [0, h - fh, 0], ry); self.box((.09, h, .09), at, "beam", DARK, skip="bt"); a = [Q(0, 0, 0), Q(w, fh / 2, .05), Q(0, fh, 0)]; self.face(a, "cloth", col, tile=1.2); self.face(a[::-1], "cloth", col, tile=1.2); return self
        at = V(*at); self.cyl(r, r * .7, h, at, "beam", DARK, 5, cap=None, foot=.9); Q = self.frame(at + [0, h - fh - .05, 0], ry)
        for k in range(3):
            x0, x1 = w * k / 3, w * (k + 1) / 3; z0, z1 = [.09 * np.sin(q * 1.9) for q in (k, k + 1)]; t0, t1 = [fh * (1 - .10 * q) for q in (k, k + 1)]; c = fh / 2
            if k < 2: P = [Q(x0, c - t0 / 2, z0), Q(x1, c - t1 / 2, z1), Q(x1, c + t1 / 2, z1), Q(x0, c + t0 / 2, z0)]; self.face(P, "cloth", col, tile=1.2); self.face(P[::-1], "cloth", col, tile=1.2)
            else:
                for s in (1, -1): P = [Q(x0, c, z0), Q(x1, c + s * t1 / 2, z1), Q(x0, c + s * t0 / 2, z0)]; self.face(P if s > 0 else P[::-1], "cloth", col, tile=1.2); self.face(P[::-1] if s > 0 else P, "cloth", col, tile=1.2)
        if fin: self.finial(at + [0, h, 0], .28)
        return self

    def brazier(self, at, h=1.1, s=1., sl="iron", col=WHITE, stem=True):
        if LOD: at = V(*at); self.cyl(.2 * s, .42 * s, .3 * s, at + [0, h, 0], sl, col, 5, cap=None); return self.flame(at + [0, h + .25 * s, 0], .55 * s)
        at = V(*at)
        if stem: self.cyl(.24 * s, .13 * s, h, at, sl, col, 8, foot=.7, cap=None)
        self.cyl(.20 * s, .46 * s, .30 * s, at + [0, h, 0], sl, np.array(col) * 1.1, 8, foot=.7, cap=None)
        for i in range(5): a = i * 1.26; self.lump(at + [np.cos(a) * .2 * s, h + .30 * s, np.sin(a) * .2 * s], .15 * s, "magma", (1.3, 1.1, .9, .5), 7)
        for k in range(3): a = k * 2.1; self.flame(at + [np.cos(a) * .1 * s, h + .28 * s, np.sin(a) * .1 * s], (.52 - .08 * k) * s)
        return self

    def flame(self, at, s=.5):
        at = V(*at)
        for k in range(2):
            a = k * 1.57 + .4; d = V(np.cos(a), 0, np.sin(a)) * s * .34; pts = [at - d * .7, at + d * .7, at + d + [0, s * .45, 0], at + [0, s * 1.4, 0], at - d + [0, s * .45, 0]]
            for q in (pts, pts[::-1]): self.face(q, "magma", (1.6, 1.25, .8, .5), uv=[(.15, .05)] * 5, n=(0, 1, 0))
        return self

    def lamp(self, at, h=1.9):
        if LOD: return self
        at = V(*at); self.bm(at, at + [0, h, 0], .10, DARK); self.bm(at + [0, h - .05, 0], at + [.42, h - .05, 0], .07, DARK); self.box((.2, .26, .2), at + [.40, h - .42, 0], "window", (1.6, 1.2, .7, .5), tile=.5); self.cyl(.17, .02, .14, at + [.40, h - .16, 0], "iron", IRON, 5, cap=None); return self

    def fence(self, a, b, h=.95, col=OAK, stone=False, step=1.5, sl="beam"):
        if LOD: a, b = V(a[0], h * .75, a[1]), V(b[0], h * .75, b[1]); self.beam(a, b, .14, "beam", col, .1); return self
        a, b = V(a[0], 0, a[1]), V(b[0], 0, b[1]); L = np.linalg.norm(b - a); n = max(1, int(round(L / step)))
        for k in range(n + 1): p = a + (b - a) * k / n; self.cb((.2, h, .2), p, sl, np.array(col) * self.r.uniform(.9, 1.1), b=.05, tile=.9, foot=.75)
        for y in (h * .42, h * .80): self.bm(a + [0, y, 0], b + [0, y + self.r.normal() * .02, 0], .13, col, .08)
        return self

    def palisade(self, pts, h=1.9, w=.30, col=OAK):
        if LOD:
            for a, b in zip(pts, pts[1:]): a, b = V(a[0], 0, a[1]), V(b[0], 0, b[1]); L = np.linalg.norm(b - a); d = b - a; self.box((L, h, w * .8), (a + b) / 2, "bark", np.array(col) * .9, np.arctan2(-d[2], d[0]), tile=1.2, skip="blr", foot=.7)
            return self
        for a, b in zip(pts, pts[1:]):
            a, b = V(a[0], 0, a[1]), V(b[0], 0, b[1]); L = np.linalg.norm(b - a); n = max(1, int(round(L / w)))
            for k in range(n): p = a + (b - a) * (k + .5) / n; hh = h * self.r.uniform(.92, 1.08); c = np.array(col) * self.r.uniform(.78, 1.08); self.cyl(w * .5, w * .46, hh - .3, p, "bark", c, 6, cap=None, foot=.7); self.cyl(w * .46, .02, .34, p + [0, hh - .3, 0], "beam", np.array(c) * 1.25, 6, cap=None, foot=1.)
            self.bm(a + [0, h * .62, 0], b + [0, h * .62, 0], .11, DARK)
        return self

    def rope(self, a, b, w=.045, col=(.85, .72, .5)):
        if LOD: return self
        self.bm(a, b, w, col); return self

    def wheel(self, at, r=.5, ry=0., w=.12, col=OAK, spokes=4, n=12, rim=.2):
        if LOD and r < .7: return self
        if LOD: n = 8; spokes = 2
        Q = self.frame(at, ry); an = np.arange(n + 1) * 2 * np.pi / n
        for k in range(n):
            c0, s0, c1, s1 = np.cos(an[k]), np.sin(an[k]), np.cos(an[k + 1]), np.sin(an[k + 1]); q = r * (1 - rim)
            for z, o in ((w / 2, 1), (-w / 2, -1)): f = [Q(c0 * q, s0 * q, z), Q(c0 * r, s0 * r, z), Q(c1 * r, s1 * r, z), Q(c1 * q, s1 * q, z)]; self.face(f if o > 0 else f[::-1], "beam", col)
            self.face([Q(c0 * r, s0 * r, w / 2), Q(c0 * r, s0 * r, -w / 2), Q(c1 * r, s1 * r, -w / 2), Q(c1 * r, s1 * r, w / 2)], "iron", (.8, .8, .85)); self.face([Q(c1 * q, s1 * q, w / 2), Q(c1 * q, s1 * q, -w / 2), Q(c0 * q, s0 * q, -w / 2), Q(c0 * q, s0 * q, w / 2)], "beam", np.array(col) * .7)
        for k in range(spokes): b = k * np.pi / spokes; self.bm(Q(-np.cos(b) * r * .85, -np.sin(b) * r * .85, 0), Q(np.cos(b) * r * .85, np.sin(b) * r * .85, 0), w * .7, col)
        self.box((r * .3, r * .3, w * 1.7), Q(0, -r * .15, 0), "iron", IRON, ry, skip="", foot=1); return self

    def waterwheel(self, at, r=1.6, w=.8, ry=0.):
        if LOD: self.cyl(r, r, w, self.frame(at, ry)(0, 0, -w / 2), 'planks', DARK, 10, M=rot('y', ry) @ rot('x', np.pi / 2), cap='logend'); return self
        Q = self.frame(at, ry)
        for z in (-w / 2, w / 2): self.wheel(Q(0, 0, z), r, ry, .12, DARK, 4, 14, .16)
        for k in range(14): a = k * 2 * np.pi / 14; self.beam(Q(np.cos(a) * r * .97, np.sin(a) * r * .97, -w / 2), Q(np.cos(a) * r * .97, np.sin(a) * r * .97, w / 2), .06, "planks", OAK, r * .30, tile=.8)
        self.bm(Q(0, 0, -w), Q(0, 0, w), .2, OAK); return self

    def sacks(self, at, n=5):
        if LOD: n = 0
        for i in range(n): self.lump(V(*at) + [(i % 3) * .42 - .4, .22 + .32 * (i // 3), (i % 2) * .22], .27, "cloth", np.array((.92, .78, .56)) * self.r.uniform(.85, 1.05), 11, (1, .85, .8), .8, .7)
        return self

    def crate(self, at, s=.7, ry=0.):
        if LOD: return self if s < .55 else self.box((s, s, s), V(*at), 'planks', PINE, ry) or self
        at = V(*at); self.cb((s, s, s), at, "planks", PINE, ry, .03, .8)
        R = rot("y", ry)
        for x in (-1, 1):
            for z in (-1, 1): self.box((s * .16, s + .02, s * .16), at + R @ V(x * s * .45, 0, z * s * .45), "beam", OAK, ry, skip="b", grain=(0, 1, 0))
        return self

    def barrel(self, at, s=1., fill=None):
        if LOD: return self if s < .7 else self.cyl(.31 * s, .31 * s, .84 * s, V(*at), 'planks', OAK, 6) or self
        at = V(*at); w = lambda y0, y1, r0, r1, c, sl="planks": self.cyl(r0 * s, r1 * s, (y1 - y0) * s, at + [0, y0 * s, 0], sl, c, 9, tile=.8, foot=.9, cap=None)
        w(0, .22, .27, .33, OAK); w(.22, .29, .345, .35, IRON, "iron"); w(.29, .55, .345, .345, OAK); w(.55, .62, .35, .345, IRON, "iron"); w(.62, .84, .33, .27, np.array(OAK) * 1.1); self.cyl(.27 * s, .27 * s, .01, at + [0, .80 * s, 0], "planks", OAK, 9, cap=fill or "logend", capcol=PINE); return self

    def logs(self, at, ry=0., rows=3, L=2.4, r=.22):
        if LOD: return self.box((L, r * rows * 1.5, r * rows * 1.7), V(*at), 'bark', (.95, .8, .66), ry, taper=.8, tile=.9) or self
        R = rot("y", ry) @ rot("z", np.pi / 2); R0 = rot("y", ry); at = V(*at)
        for q in range(rows):
            for k in range(rows - q): o = V(L / 2 + self.r.uniform(-.12, .12), r + q * r * 1.74, (k - (rows - q - 1) / 2) * r * 2.02); self.cyl(r * self.r.uniform(.92, 1.05), r * .95, L, at + R0 @ o, "bark", np.array((1.0, .86, .72)) * self.r.uniform(.85, 1.1), 8, M=R, foot=1., tile=.9); m = R0 @ (o - [L, 0, 0]) + at; self.face([m + R @ V(np.cos(a) * r * .95, -.005, np.sin(a) * r * .95) for a in np.arange(8) * np.pi / 4], "logend", PINE, uv=[(.5 + .48 * np.cos(a), .5 + .48 * np.sin(a)) for a in np.arange(8) * np.pi / 4]) if False else None
        for x in (-L * .32, L * .32):
            for s in (1, -1): self.box((.12, r * rows * 1.5, .12), at + R0 @ V(x, 0, s * (rows * r + .08)), "beam", DARK, ry, foot=.7, grain=(0, 1, 0))
        return self

    def planks(self, at, ry=0., n=5, L=2.2, w=.9):
        if LOD: return self.box((L, .13 * n, w), V(*at), 'planks', PINE, ry, tile=.9) or self
        at = V(*at)
        for k in range(n):
            for j in range(3): self.box((L * self.r.uniform(.94, 1.03), .10, w / 3 * .92), at + rot("y", ry) @ V(self.r.normal() * .03, .13 * k, (j - 1) * w / 3), "planks", np.array(PINE) * self.r.uniform(.88, 1.12), ry, tile=.9, skip="", foot=.8, grain=(1, 0, 0))
        return self

    def hoist(self, at, h=4., reach=2., ry=0., load="stone", drop=None):
        """A timber crane: mast, jib, strut, wheel, rope and what hangs from it."""
        Q = self.frame(at, ry); self.cb((.9, .28, .9), at, "stone", GREY); self.bm(Q(0, 0, 0), Q(0, h, 0), .26); self.bm(Q(-.6, h * .93, 0), Q(reach, h + .35, 0), .22); self.bm(Q(0, h * .55, 0), Q(reach * .6, h + .08, 0), .15); self.bm(Q(-.45, 0, .5), Q(0, h * .45, 0), .13); self.bm(Q(-.45, 0, -.5), Q(0, h * .45, 0), .13)
        self.wheel(Q(0, h * .34, .26), .45, ry, .1); self.wheel(Q(reach, h + .28, 0), .2, ry, .1, DARK, 2, 8, .5); d = drop or h * .45; self.rope(Q(reach, h + .1, 0), Q(reach, h - d, 0)); self.rope(Q(reach, h + .3, 0), Q(0, h * .36, .26)); p = Q(reach, h - d - .62, 0)
        if load == "stone": self.cb((.8, .55, .6), p, "ashlar", CREAM, ry + .3, .05, 1.6, under=True)
        elif load == "ball": self.lump(p + [0, .3, 0], .42, "rock", GREY, 16)
        elif load == "logs":
            for k in (-.12, .12): self.bm(p + V(-.8, .3, k), p + V(.8, .3, k), .2, (1, .8, .6), sl="bark")
        else: self.crate(p, .55)
        for s in (1, -1): self.rope(Q(reach, h - d, 0), p + [s * .3, .5, 0])
        return self

    def tree(self, at, s=1., kind="cyp"):
        at = V(*at)
        if kind == "cyp":
            for k in range(4): self.lump(at + [0, (.45 + k * .52) * s, 0], (.42 - .075 * k) * s, "leaf", np.array((.40, .62, .32)) * (.72 + .13 * k), 12, (1, 1.25, 1), .9, .6)
        else:
            self.cyl(.10 * s, .07 * s, .9 * s, at, "bark", WHITE, 6, cap=None)
            for i in range(6): a = i * 2.4; q = .42 * s * np.sqrt(i / 6); self.lump(at + [np.cos(a) * q, (1.25 - .3 * q + .35 * (i == 0)) * s, np.sin(a) * q], .42 * s, "leaf", np.array((.62, .86, .36)) * self.r.uniform(.8, 1.1), 12, (1, .85, 1), .9, .55)
        return self

    def hedge(self, a, b, h=.5, w=.45):
        if LOD: a, b = V(a[0], 0, a[1]), V(b[0], 0, b[1]); d = b - a; return self.box((np.linalg.norm(d), h, w), (a + b) / 2, 'leaf', (.42, .66, .32), np.arctan2(-d[2], d[0])) or self
        a, b = V(a[0], 0, a[1]), V(b[0], 0, b[1]); L = np.linalg.norm(b - a); ry = np.arctan2(-(b - a)[2], (b - a)[0]); n = max(1, int(round(L / 1.1)))
        for k in range(n): self.cb((L / n * .98, h * self.r.uniform(.93, 1.07), w), a + (b - a) * (k + .5) / n, "leaf", np.array((.42, .66, .32)) * self.r.uniform(.88, 1.1), ry, .10, .9, edge=1.35)
        return self

    def bed(self, at, w, d, kind="green", ry=0., rows=None):
        """A raised garden bed, planted."""
        if LOD: return self.box((w, .16 if kind != 'wheat' else .7, d), V(*at), 'hay' if kind == 'wheat' else 'soil', (1.05, .92, .62) if kind == 'wheat' else (.7, .85, .5), ry, tile=1.4) or self
        Q = self.frame(at, ry); self.box((w, .16, d), at, "soil", (.85, .78, .72), ry, tile=1.4)
        for s in (1, -1): self.box((w + .12, .22, .10), Q(0, 0, s * d / 2), "planks", OAK, ry, tile=1.); self.box((.10, .22, d), Q(s * w / 2, 0, 0), "planks", OAK, ry, tile=1.)
        rows = rows or max(1, int(d / .5)); nx = max(2, int(w / .42))
        for j in range(rows):
            for i in range(nx):
                p = Q(((i + .5) / nx - .5) * w * .92, .2, ((j + .5) / rows - .5) * d * .86)
                if kind == "wheat": self.tuftbox(p, w / nx * .98, .62, d / rows * .8, ry)
                else:
                    self.lump(p + [0, .06, 0], .19, "leaf", np.array([(.62, .95, .42), (.50, .80, .38)][(i + j) % 2]), 8, (1, .8, 1), .7)
                    if kind == "mix" and (i + j) % 2 == 0: self.lump(p + [0, .2, .04], .085, "plaster", [(1, .28, .16), (1, .62, .15), (.75, .4, .95), (1, .9, .4)][j % 4], 7)
        return self

    def tuftbox(self, p, w, h, d, ry):
        """A sheaf-thick clump of ripe corn: a soft block with a ragged top."""
        c = np.array((1.12, .96, .62)) * self.r.uniform(.92, 1.08); R = rot("y", ry); self.box((w, h * .72, d), p, "hay", c * .82, ry, tile=1., foot=.45, taper=1.08, grain=(0, 1, 0))
        for i in range(3): self.lump(p + R @ V((i - 1) * w * .32, h * .78, self.r.normal() * .05), max(w, d) * .30, "hay", c * 1.12, 8, (1, .7, .9), .8, .75)
        return self

    def mound(self, at, r, h, n=16, sl="rock", col=GREY, tile=2.4, seed=3, flat=.15, ring=5, rough=.16, hole=None):
        """A hill of rock: ridges run down from its top, gullies between; normals half smooth, dark at the foot."""
        if LOD: n = min(n, 10); ring = min(ring, 3)
        g = np.random.default_rng(seed); at = V(*at); k = max(4, n // 3); ph = g.random() * 6.28; off = np.arange(k) + g.uniform(0, .5, k); am = g.uniform(.6, 1.2, k); P = np.zeros((ring + 1, n, 3)); L = np.zeros((ring + 1, n))
        for j in range(ring + 1):
            t = j / ring
            for i in range(n):
                a = i * 2 * np.pi / n; u = (a + ph) / 6.2832 * k % k; dd = [min(abs(u - o), k - abs(u - o)) for o in off]; q = int(np.argmin(dd)); rd = np.clip(1 - dd[q] * 1.7, -.2, 1) * am[q]; rr = r * ((1 - flat) * (1 - t) ** 1.15 + flat) * (1 + .30 * (rd - .35)) * (1 + (g.normal() * rough * .35 if j else 0)); y = h * t ** .9 * (1 + .22 * (rd - .4) * np.sin(np.pi * t)) + (g.normal() * rough * .3 * h if 0 < j < ring else 0)
                P[j, i] = [np.cos(a) * rr, y if j else -.15, np.sin(a) * rr]; L[j, i] = .56 + .28 * np.clip(rd, 0, 1) + .24 * t
        N = np.zeros_like(P); F = []
        def tri(*c):
            nn = np.cross(P[c[1]] - P[c[0]], P[c[2]] - P[c[0]]); F.append((c, nn))
            for q in c: N[q] += nn
        for j in range(ring):
            for i in range(n):
                q = (i + 1) % n; a_, b_, c_, d_ = (j, i), (j, q), (j + 1, q), (j + 1, i)
                if (i + j) % 2: tri(b_, a_, d_); tri(b_, d_, c_)
                else: tri(b_, a_, c_); tri(a_, d_, c_)
        for i in range(1, n - 1): tri((ring, i + 1), (ring, i), (ring, 0))
        N /= np.linalg.norm(N, axis=2, keepdims=True) + 1e-9
        for c, nn in F:
            nn = nn / (np.linalg.norm(nn) + 1e-9); pts = np.array([P[q] for q in c]); no = np.array([N[q] * .6 + nn * .4 for q in c]); no /= np.linalg.norm(no, axis=1, keepdims=True); ax = int(np.argmax(np.abs(nn))); uv = {1: pts[:, [0, 2]], 0: np.stack([pts[:, 2], -pts[:, 1]], 1), 2: np.stack([pts[:, 0], -pts[:, 1]], 1)}[ax] / tile; cc = np.ones((3, 4)); cc[:, :3] = np.array(col[:3]) * np.array([L[q] for q in c])[:, None] * g.uniform(.95, 1.05); self.verts(pts + at, no, uv, np.tile([SL[sl], 0.], (3, 1)), cc, [0, 1, 2])
        return self


# ------------------------------------------------------------------------------------------------ light
def bake(m, rays=56, reach=3.2, low=.34, ground=True, tint=True, foot=.0):
    """Ambient light into the vertex colours: rays over each vertex's half sphere, near things count most. Returns the mesh."""
    from embreex import rtcore_scene as rs
    from embreex.mesh_construction import TriangleMesh
    keep_ = [k for k in range(len(m.p)) if len(m.p[k])]
    for l in (m.p, m.n, m.u, m.u2, m.c, m.i): l[:] = [l[k] for k in keep_]
    a = m.arrays(); p, n, i = a["p"], a["n"], a["i"].reshape(-1, 3); tri = p[i].astype(np.float32); keep = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) > 1e-7; tri = tri[keep]
    if ground: g = 60.; y = -.02; tri = np.concatenate([tri, np.array([[[-g, y, -g], [g, y, g], [g, y, -g]], [[-g, y, -g], [-g, y, g], [g, y, g]]], np.float32)])
    sc = rs.EmbreeScene(); TriangleMesh(sc, tri)
    cen = np.zeros_like(p); cnt = np.zeros(len(p)); tc = p[i].mean(1)
    for k in range(3): np.add.at(cen, i[:, k], tc); np.add.at(cnt, i[:, k], 1)
    cen /= np.maximum(cnt, 1)[:, None]; nn = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6); o = p + (cen - p) * .10 + nn * .035
    q = (np.arange(rays) + .5) / rays; ph = np.arange(rays) * 2.399963; r = np.sqrt(q); loc = np.stack([r * np.cos(ph), r * np.sin(ph), np.sqrt(1 - q)], 1)
    up = np.where(np.abs(nn[:, 1:2]) > .9, [[1., 0, 0]], [[0., 1, 0]]); t = np.cross(up, nn); t /= np.linalg.norm(t, axis=1, keepdims=True); b = np.cross(nn, t); ao = np.zeros(len(p))
    for k in range(rays):
        d = t * loc[k, 0] + b * loc[k, 1] + nn * loc[k, 2]; dist = sc.run(o.astype(np.float32), d.astype(np.float32), query="DISTANCE"); sky = np.clip(d[:, 1] * .5 + .75, .5, 1.1); ao += np.clip(dist / reach, 0, 1) ** .7 * sky
    ao = np.clip(ao / rays / .92, 0, 1); l = low + (1 - low) * ao ** 1.15; k = 0
    lite = a["c"][:, 3] < .55; l = np.where(lite, 1, l)
    for c in m.c:
        w = l[k:k + len(c)]; k += len(c)
        if tint: c[:, :3] *= np.stack([w ** .92, w, w ** 1.02 * .98 + .02], 1)   # shade keeps a little warmth
        else: c[:, :3] *= w[:, None]
    return m
