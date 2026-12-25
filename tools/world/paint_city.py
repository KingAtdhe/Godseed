"""Composes the city's ground, streets, houses, gardens and the land outside its walls (as paint_world.py does for the island).
  python tools/world/paint_city.py <project> <out dir>
Maps (art/world/nature): T_CityGround 2048 over 220 m, R = cobbles, G = trodden earth, B = shade at the foot of things,
A = tilled soil; T_CityTint 1024, the ground's colour x 2. Streets go out as point lists (the villagers walk them)."""
import sys, json
import numpy as np
from PIL import Image
from scipy import ndimage as ni
from meshkit import Mesh, rot
import make_kit as K

ROOT, OUT = sys.argv[1:3]; HALF = 110.0; N = 2048; PX = 2 * HALF / N; R = np.random.default_rng(12)
xs = (np.arange(N) + .5) * PX - HALF; X, Z = np.meshgrid(xs, xs); RAD = np.hypot(X, Z); ANG = np.arctan2(Z, X)
INNER_R, OUTER_R, WALL_R, YARD = 27.0, 50.0, 66.0, 7.92     # as in city_view.gd
inner = [np.array([np.cos(a), np.sin(a)]) * INNER_R for a in (np.arange(8) * 2 * np.pi / 8 + np.pi / 8 - np.pi / 2)]
outa = np.arange(11) * 2 * np.pi / 11 - np.pi / 2 + .2; outer = [np.array([np.cos(a), np.sin(a)]) * OUTER_R for a in outa]
NAMES = ["farm", "lumbercamp", "quarry", "mine", "temple", "storehouse", "market", "academy", "embassy", "watchtower", "domain"]


def ss(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def noise(scale, seed, octs=4, gain=.5):
    r = np.random.default_rng(seed); out = np.zeros((N, N), np.float32); amp = 1.; tot = 0.
    for o in range(octs):
        s = scale / 2 ** o; k = int(np.ceil(2 * HALF / s)) + 4
        if s < 2.5 * PX: break
        q = (xs + HALF) / s + 1.5; out += amp * ni.map_coordinates(r.random((k, k)).astype(np.float32), np.meshgrid(q, q, indexing="ij"), order=3, mode="nearest"); tot += amp; amp *= gain
    out /= tot; return np.clip((out - out.mean()) / (out.std() * 4.6) + .5, 0, 1)


px = lambda v: np.clip(((np.asarray(v) + HALF) / PX).astype(int), 0, N - 1)
at = lambda a, x, z: a[px(z), px(x)]
pol = lambda a, r: np.array([np.cos(a) * r, np.sin(a) * r])
n2, n5, n14, n40 = noise(2, 1, 3), noise(5, 2), noise(14, 3), noise(40, 4, 3)

# ---- streets
def smooth(p, n=3):
    p = np.array(p, float)
    for _ in range(n): a, b = p[:-1], p[1:]; q = np.empty((2 * len(a), 2)); q[0::2] = a * .75 + b * .25; q[1::2] = a * .25 + b * .75; p = np.vstack([p[:1], q, p[-1:]])
    return p
ring = lambda r, n=72, w=0.: np.array([pol(k * 2 * np.pi / n, r + w * np.sin(k * 1.3)) for k in range(n + 1)])
street, lanes = [], []
main = smooth([(0, 65), (-2.5, 60), (-6.9, 53.5), (-7.0, 46), (-3.0, 40.5), (0, 35), (0, 18.5)]); street.append((main, 1.75))
street.append((ring(38.4, 72, .25), 1.55)); lanes.append((ring(60.4, 80, .5), 1.0))
for k in range(8):
    a = -np.pi / 2 + k * np.pi / 4
    if k == 4: continue   # that is the main street
    street.append((smooth([pol(a, 18.5), pol(a + .05 * (-1) ** k, 28), pol(a, 38.4)]), 1.2))
gaps = (outa + np.pi / 11)
for i, a in enumerate(gaps):
    if i % 2 == 0 and abs(((a - np.pi / 2 + np.pi) % (2 * np.pi)) - np.pi) > .3: lanes.append((smooth([pol(a, 38.4), pol(a + .03, 48), pol(a - .02, 60.4)]), .8))
for a in outa: street.append((np.array([pol(a, 38.4), pol(a, OUTER_R - YARD + .8)]), 1.3))
out_road = smooth([(0, 64), (0, 74), (3, 84), (1, 96), (6, 112)]); lanes.append((out_road, 1.9))


def raster(p):
    m = np.zeros((N, N), bool)
    for a, b in zip(p[:-1], p[1:]): n = max(2, int(np.hypot(*(b - a)) / (PX * .5))); q = a + (b - a) * np.linspace(0, 1, n)[:, None]; m[px(q[:, 1]), px(q[:, 0])] = True
    return m
edt = lambda m: ni.distance_transform_edt(~m).astype(np.float32) * PX
def cover(lines):
    d = np.full((N, N), 99., np.float32)
    for w in sorted(set(w for _, w in lines)):
        m = np.zeros((N, N), bool)
        for p, w_ in lines:
            if w_ == w: m |= raster(p)
        d = np.minimum(d, edt(m) - w)
    return d     # metres outside the street's edge
DS, DL = cover(street), cover(lanes); DSL = np.minimum(DS, DL)
YD = np.full((N, N), 99., np.float32)
for p in inner + outer: YD = np.minimum(YD, np.hypot(X - p[0], Z - p[1]))
OCC = (DSL < .35) | (YD < YARD + .2) | (RAD < 20.6) | (np.abs(RAD - WALL_R) < 2.7) | ((np.abs(X) < 7) & (Z > 55) & (Z < 72))
contact = np.zeros((N, N), np.float32); inst, props = {}, []


def stamp(a, x, z, r, v, mode="max"):
    k = int(np.ceil(r / PX)) + 1; i, j = int((z + HALF) / PX), int((x + HALF) / PX)
    if i - k < 0 or j - k < 0 or i + k >= N or j + k >= N: return
    zz, xx = np.mgrid[-k:k + 1, -k:k + 1]; d = np.hypot(zz, xx) * PX / r; s = a[i - k:i + k + 1, j - k:j + k + 1]
    if mode == "bool": s |= d < 1
    else: np.maximum(s, np.clip(1 - d * d, 0, 1) * v, out=s)


def free(x, z, r):
    k = max(1, int(r / PX)); i, j = int((z + HALF) / PX), int((x + HALF) / PX)
    return i > k and j > k and i + k < N and j + k < N and not OCC[i - k:i + k + 1:max(1, k // 3), j - k:j + k + 1:max(1, k // 3)].any()


def put(g, x, z, s, ry=None, col=(1, 1, 1), y=0., cust=(0, 0, 0, 0), sy=None, tilt=0., shade=0., wide=1.):
    ry = R.random() * 6.2832 if ry is None else ry; B = rot("y", ry)
    if tilt: B = rot("x", R.normal() * tilt) @ rot("z", R.normal() * tilt) @ B
    S = np.array([s, s if sy is None else sy, s]) if np.ndim(s) == 0 else np.array(s)
    inst.setdefault(g, []).append([x, y, z, *(B * S).ravel(), *col, *cust])
    if shade: stamp(contact, x, z, wide * 1.4, shade)


def prop(n, x, z, ry=0., s=1., tint=(1, 1, 1), y=0., wide=1., shade=.6, blk=None):
    props.append([n, x, y, z, ry, s, tint])
    if shade: stamp(contact, x, z, wide * 1.5, shade)
    if blk != 0: stamp(OCC, x, z, blk or wide, 1, "bool")


def leaf(x, z):
    q = float(at(n14, x, z)) - .5; b = np.array([.42, .53, .16]) * (np.array([1.3, 1.12, .85]) if q > 0 else np.array([.62, .86, 1.05])) ** min(1, abs(q) * 3.0); return b * R.uniform(.82, 1.18)


def tree(x, z, k="oak", s=1.4):
    s *= R.uniform(.88, 1.14); c = leaf(x, z); h = {"oak": "oak0", "pine": "pine0", "cypress": "cypress"}[k]
    if k == "pine": c = np.array([.30, .48, .30]) * R.uniform(.75, 1.15)
    elif k == "cypress": c = np.array([.24, .38, .17]) * R.uniform(.9, 1.1)
    elif R.random() < .06: c = c * [1.75, 1.05, .7]
    put(h, x, z, s, col=c, cust=(0, R.random(), 0, 0), tilt=.03, sy=s * R.uniform(.94, 1.12), shade=.6, wide=(1.05 if k != "cypress" else .5) * s); stamp(OCC, x, z, .8 * s, 1, "bool")


def obb(c, u, a, b, pad=0.):
    v = np.array([-u[1], u[0]]); ax, bx = np.abs((X - c[0]) * u[0] + (Z - c[1]) * u[1]), np.abs((X - c[0]) * v[0] + (Z - c[1]) * v[1]); return np.maximum(ax - a - pad, bx - b - pad)


# ---- houses: in the gaps of the outer ring, their doors to a street
SOIL = np.zeros((N, N), np.float32); PAVE = np.zeros((N, N), np.float32); FUR = np.zeros((N, N), np.float32); HOUSES = []
KW = {"cottage0": (1.7, 2.2), "cottage1": (2.6, 2.5), "house0": (2.2, 2.9), "house1": (2.4, 3.1)}


def house(c, face, kind, s=1.12):
    c = np.array(c, float); a, b = KW[kind]; f = np.array([np.sin(face), np.cos(face)]); l = np.array([f[1], -f[0]]); d = obb(c, l, a * s, b * s)
    if OCC[d < .15].any(): return False
    OCC[d < .5] = True; np.maximum(contact, .75 * np.clip(1 - np.clip(d, 0, 9) / 1.1, 0, 1), out=contact); HOUSES.append(c)
    props.append([kind, c[0], 0., c[1], face, s, [(1, 1, 1), (1.0, .94, .86), (.94, .95, 1.0)][R.integers(3)]])
    # a doorstep path of cobbles, a few things by the wall
    q = c + f * (b * s + .9); PAVE[obb(q, f, 1.3, .75) < 0] = 1
    for sd in (1, -1):
        for nm, p, sc in (("barrel", .4, 1.0), ("crate", .35, .9), ("logs", .25, .85)):
            if R.random() < p:
                e = c + l * sd * (a * s + .75) + f * R.uniform(-b * .7, b * .6) * s
                if free(*e, .5): prop(nm, *e, ry=face + (np.pi / 2 if nm == "logs" else R.random()), s=sc, wide=.6)
    return True


def bed(c, u, a, b, kind, fenced=True):
    """A kitchen garden: rows in a rail fence."""
    d = obb(c, u, a, b)
    if OCC[d < .45].any(): return False
    OCC[d < .5] = True; v = np.array([-u[1], u[0]]); SOIL[d < 0] = 1; bx = (X - c[0]) * v[0] + (Z - c[1]) * v[1]; FUR[:] = np.where(d < 0, np.cos(bx / .8 * 2 * np.pi), FUR); ry = -np.arctan2(u[1], u[0])
    for r in range(max(1, int(2 * b / .8))):
        for k in range(max(1, int(round(2 * a / 1.55)))):
            nk = max(1, int(round(2 * a / 1.55))); nr = max(1, int(2 * b / .8)); q = c + v * ((r + .5) / nr * 2 - 1) * b + u * ((k + .5) / nk * 2 - 1) * a; g = R.uniform(.9, 1.1)
            if kind == "cabbage": put("cabbage", *q, .78, ry=ry, col=(.60 * g, .84 * g, .46 * g))
            elif kind == "wheat": put("wheat", *q, .80, ry=ry, col=(g, g, g))
            else:
                for t in (-.5, 0, .5): put("flower" if (r + k) % 2 else "flower2", *(q + u * t), R.uniform(.7, .9), col=(.92, .95, .6))
    if fenced:
        for e, f, L, W in ((u, v, a, b), (v, u, b, a)):
            for sg in (1, -1):
                n = max(1, int(round(2 * L / 1.75)))
                for k in range(n):
                    if sg == 1 and k == 0 and e is u: continue
                    q = c + f * sg * (W + .32) + e * ((k + .5) / n * 2 - 1) * L; prop("fence", *q, ry=-np.arctan2(e[1], e[0]), s=2 * L / n / 2.02, wide=.4, shade=.35, blk=0)
    return True


kinds = ["house0", "cottage1", "house1", "cottage0"]; q = 0
for i, a in enumerate(gaps):
    da = abs(((a - np.pi / 2 + np.pi) % (2 * np.pi)) - np.pi); t = np.array([-np.sin(a), np.cos(a)]); o = pol(a, 1.); inward = np.arctan2(-o[0], -o[1])
    lane = i % 2 == 0 and da > .3
    for r, side, face in (((46.6, 3.5, inward), (47.0, -3.5, inward), (56.2, 3.9, inward + np.pi), (55.9, -4.2, inward + np.pi)) if lane else ((46.4, 2.9, inward), (47.0, -3.3, inward), (56.2, .4, inward + np.pi))):
        for tr in range(5):
            if house(o * (r + R.uniform(-.3, .3) + tr * .2) + t * side * (1 + tr * .05), face + R.normal() * .05, kinds[(q + tr) % 4], 1.08 if tr < 3 else .95): q += 1; break
    for tr in range(30):
        c = o * R.uniform(49.5, 53.5) + t * R.uniform(-5, 5)
        if bed(c, t, R.uniform(1.2, 2.2), R.uniform(.85, 1.4), ["cabbage", "flower", "cabbage"][R.integers(3)]): break
print("houses", len(HOUSES))
# ---- life of the streets
def scatter(n, r0, r1, need, fn, tries=30):
    for k in range(n):
        for _ in range(tries):
            p = pol(R.random() * 6.2832, np.sqrt(R.uniform(r0 * r0, r1 * r1)))
            if free(*p, need): fn(*p); break
by_street = np.argwhere((DS > 1.5) & (DS < 2.6) & (RAD > 39) & (RAD < 44)); R.shuffle(by_street)
def along(names, count, need, gap, s, wide):
    got = []
    for i, j in by_street:
        if len(got) >= count: break
        x, z = X[i, j], Z[i, j]
        if any(np.hypot(x - a, z - b) < gap for a, b in got) or not free(x, z, need): continue
        a = np.arctan2(z, x); inn = np.hypot(x, z) < 38.4; prop(names[len(got) % len(names)], x, z, ry=np.arctan2(x, z) + (0 if inn else np.pi), s=s, wide=wide); got.append((x, z))
along(["stall0", "stall1", "stall2"], 8, 1.15, 6, 1.05, 1.4); along(["cart", "wagon"], 6, 1.05, 9, 1.0, 1.2); along(["well"], 4, .95, 20, 1.15, 1.0); along(["shrinelet", "sign"], 6, .7, 12, 1.0, .7)
scatter(9, 42, 62, 1.7, lambda x, z: prop("laundry", x, z, ry=R.random() * 6, s=1.05, wide=1.5, shade=.3)); scatter(7, 42, 62, 1.0, lambda x, z: prop("hay", x, z, s=1.1, wide=1.0)); scatter(10, 42, 62, .8, lambda x, z: prop("barrel" if R.random() < .5 else "crate", x, z, ry=R.random() * 6, s=1.0, wide=.6)); scatter(5, 42, 62, 1.6, lambda x, z: prop("logs", x, z, ry=R.random() * 6, s=1.05, wide=1.3))
# ---- trees: the ring street's avenue, cypresses round the plaza, gardens, the foot of the wall
for k in range(56):
    p = pol(k * 2 * np.pi / 56, 41.2)
    if free(*p, .8): tree(*p, "oak", 1.18)
for k in range(16):
    a = -np.pi / 2 + (k // 2) * np.pi / 4 + (.115 if k % 2 else -.115)
    for r in (21.8, 25.5):
        p = pol(a, r)
        if at(YD, *p) > YARD - .6: tree(*p, "cypress", 1.25)
scatter(46, 41, 63, 1.5, lambda x, z: tree(x, z, "oak", 1.35)); scatter(16, 58, 64, 1.0, lambda x, z: tree(x, z, "pine", 1.3)); scatter(130, 34, 63.5, .55, lambda x, z: (put("bush", x, z, R.uniform(.9, 1.35), col=leaf(x, z), shade=.5, wide=.9), stamp(OCC, x, z, .6, 1, "bool")))
# behind the inner yards: every garden its own border (clipped hedge, roses, a low wall with ferns, a paling with sunflowers, loose bushes)
for k in range(270):
    a = k * 2 * np.pi / 270; p = pol(a, 35.7 + .35 * np.sin(a * 11)); own = (k // 9 * 7 + k // 27) % 5; in_ = k % 9
    if not free(*p, .25): continue
    if own == 0: put("bush", *p, R.uniform(.72, .80), col=leaf(*p) * .82, shade=.5, wide=.8, sy=.70)
    elif own == 1:
        put("bush2", *p, R.uniform(.70, .92), col=leaf(*p) * .95, shade=.5, wide=.8)
        for t in range(2): q = pol(a + R.normal() * .012, 35.0 + t * 1.4); put("flower2" if in_ % 2 else "flower", *q, R.uniform(.8, 1.05), col=[(1.25, .55, .60), (1.2, .95, .55), (.95, .80, 1.25)][(k // 9) % 3])
    elif own == 2:
        if in_ % 3 == 1: prop("wall", *p, ry=np.pi / 2 - a, s=.92, wide=.8, shade=.4, blk=0)
        put("fern", *pol(a, 36.5), R.uniform(.8, 1.1), col=leaf(*p) * .8)
    elif own == 3:
        if in_ % 3 == 1: prop("fence", *p, ry=np.pi / 2 - a, s=1.12, wide=.6, shade=.3, blk=0)
        put("tall" if in_ % 2 else "flower", *pol(a, 36.3), R.uniform(.9, 1.3), col=(1.15, 1.02, .55)); 
        if in_ == 4: tree(*pol(a, 36.9), "oak", .85)
    elif R.random() < .55: put("bush" if R.random() < .5 else "bush2", *pol(a, 35.7 + R.normal() * .5), R.uniform(.6, 1.35), col=leaf(*p) * R.uniform(.8, 1.15), shade=.5, wide=.8)
    stamp(OCC, *p, .2, 1, "bool")
# ---- outside: the road, fields against the wall, woods all round, crags in the north
RO = np.minimum(edt(raster(out_road)), 99); FIELDS = []
for t in range(500):
    if len(FIELDS) > 13: break
    a = R.uniform(-.1, np.pi + .1) if R.random() < .75 else R.random() * 6.28; c = pol(a, R.uniform(75, 92)); u = pol(R.normal() * .2 + a + np.pi / 2, 1.); w, h = R.uniform(4, 7), R.uniform(3, 4.6)
    if np.abs(c).max() > HALF - 9 or OCC[obb(c, u, w, h) < 1.2].any() or (RO[obb(c, u, w, h) < 1] < 3).any(): continue
    kd = ["wheat", "wheat", "soil", "cabbage", "wheat"][len(FIELDS) % 5]; FIELDS.append((c, u, w, h, kd)); d = obb(c, u, w, h); OCC[d < .8] = True; SOIL[d < 0] = .8; v = np.array([-u[1], u[0]]); st = .95; nr, nc = int(2 * h / st), int(2 * w / 2.5); ry = -np.arctan2(u[1], u[0])
    FUR[:] = np.where(d < 0, np.cos(((X - c[0]) * v[0] + (Z - c[1]) * v[1]) / st * 2 * np.pi), FUR)
    if kd != "soil":
        for r in range(nr):
            for k in range(nc): g = R.uniform(.92, 1.08); put(kd, *(c + v * ((r + .5) / nr * 2 - 1) * h + u * ((k + .5) / nc * 2 - 1) * w), 1.25, ry=ry, col=(g, g, g) if kd == "wheat" else (.6 * g, .84 * g, .46 * g))
    for sg in (1, -1):
        for k in range(int(w)): qq = c + v * sg * (h + .7) + u * ((k + .5) / int(w) * 2 - 1) * w; (put("bush" if R.random() < .6 else "bush2", *(qq + R.normal(size=2) * .3), R.uniform(.7, 1.45), col=leaf(*qq) * R.uniform(.75, 1.1), shade=.5, wide=1.) if R.random() < .8 else None)
for t in range(400):
    a = R.uniform(-2.9, -.25); p = pol(a, R.uniform(98, 122)); s = R.uniform(6, 11) * (.6 + .4 * np.sin(-a))
    if np.abs(p).max() > HALF + 12 or any(np.hypot(*(p - q_)) < 6.5 for q_, _ in [(k_, 0) for k_ in getattr(put, "crag", [])]): continue
    put.crag = getattr(put, "crag", []) + [p]; put("peak0" if R.random() < .5 else "peak1", *p, (s * 1.25, s * R.uniform(.50, .72), s * 1.1), y=-.8, col=np.array([2.45, 2.22, 1.95]) * R.uniform(.88, 1.08), cust=(max(0, .42 * np.sin(-a) + .10 * R.normal()), .7, 0, 0), tilt=.03, shade=.5, wide=s); stamp(OCC, *p, s * .9, 1, "bool")
wood = noise(30, 9, 3); nt = 0
for t in range(60000):
    if nt > 1700: break
    p = R.uniform(-HALF - 22, HALF + 22, 2); r = np.hypot(*p); inside = np.abs(p).max() < HALF - 2
    if r < 72.5 or r > 138 or (inside and (not free(*p, 1.2) or at(RO, *p) < 4.5)): continue
    if inside and at(wood, *p) + ss(73, 88, r) * .40 < .50: continue
    tree(*p, "pine" if R.random() < (.62 if p[1] < 0 else .35) else "oak", R.uniform(1.25, 1.75)); nt += 1
for t in range(160):
    a = R.random() * 6.28; p = pol(a, WALL_R + 3.2 + R.gamma(2, .5)); 
    if free(*p, .3) and abs(p[0]) > 8: put("bush" if R.random() < .7 else "boulder0", *p, R.uniform(.7, 1.3), col=leaf(*p) if inst["bush"] and R.random() < .7 else (.95, .9, .82), shade=.5, wide=.9)
# ---- ground cover
wild = np.argwhere((~OCC) & (DSL > .5) & (RAD > 21) & (np.abs(RAD - WALL_R) > 2) & (RAD < 104)); R.shuffle(wild); nc = 0
for i, j in wild[:60000]:
    if nc > 9000: break
    if R.random() > .15 + .9 * ss(.4, .7, n5[i, j]): continue
    x, z = X[i, j], Z[i, j]; g = "tuft" if R.random() < .93 else ("flower" if n40[i, j] > .5 else "flower2"); k = R.uniform(.75, 1.25)
    put(g, x, z, R.uniform(.55, .95), col=np.array([.46, .58, .36]) * k if g == "tuft" else (.95, .97, .62), cust=(.95, 0, 0, 0)); nc += 1

# ---- maps
COB = np.clip(ss(.30, -.12, DS + (n2 - .5) * .75), 0, 1); COB = np.maximum(COB, ni.gaussian_filter(PAVE, 1.6) * ss(.25, .6, n2 + .35))
yardn = ss(YARD + .5, YARD - 1.2, YD + (n5 - .5) * 1.8 + (n2 - .5) * .9)
EARTH = np.maximum(np.clip(ss(.35, -.3, DL + (n2 - .5) * .9), 0, 1), yardn * .95)
EARTH = np.maximum(EARTH, .75 * ss(1.3, .1, DSL + (n5 - .5) * 1.7) ); EARTH = np.maximum(EARTH, .85 * ss(2.9, 1.6, np.abs(RAD - WALL_R) + (n5 - .5) * 1.4)); EARTH = np.maximum(EARTH, .8 * ss(22.0, 20.3, RAD + (n5 - .5) * 2))
for i, nm in enumerate(NAMES):   # yards that are paved
    if nm in ("market", "academy", "embassy", "temple", "domain"): d = np.hypot(X - outer[i][0], Z - outer[i][1]); COB = np.maximum(COB, ss(YARD + .1, YARD - .7, d + (n2 - .5) * 1.0))
for k, p in enumerate(inner):
    if k in (4, 5, 6): d = np.hypot(X - p[0], Z - p[1]); COB = np.maximum(COB, ss(YARD + .1, YARD - .7, d + (n2 - .5) * 1.0))
AO = 1 - np.clip(ni.gaussian_filter(contact, .8), 0, .72); AO *= 1 - .45 * np.exp(-np.clip(np.abs(RAD - WALL_R) - 1.3, 0, 9) / 1.0); AO *= 1 - .28 * ss(7.6, 5.0, YD); AO *= 1 - .22 * ss(.55, 0, np.abs(DS)) * (DS > -.2)
SOILM = ni.gaussian_filter(SOIL, 1.2) * ss(-.2, .3, n2 + .2)
T8 = lambda a: np.round(np.clip(a, 0, 1) * 255).astype(np.uint8); NAT = ROOT + "/art/world/nature/"
AO *= 1 + FUR * .16 * (SOIL > 0)
Image.fromarray(np.dstack([T8(COB), T8(EARTH), T8(AO * .87), T8(SOILM)])).save(NAT + "T_CityGround.png")
tint = np.ones((N, N, 3), np.float32)
def mul(m, c): global tint; m = m[..., None]; tint = tint * (1 - m) + tint * np.array(c, np.float32) * m
mul(ss(.52, .85, n40 * .6 + n14 * .4), (1.20, 1.05, .70)); mul(ss(.55, .9, 1 - n40 * .5 - n14 * .5), (.76, .92, .80)); mul(ss(.6, .9, n5) * .6, (1.14, 1.06, .82)); mul(ss(2.4, .4, DSL) * .55, (1.18, 1.03, .74)); mul(ss(.55, .9, 1 - n5) * .4, (.82, .90, .84))
mul(np.clip(COB, 0, 1) * ss(.45, .8, n14) * .5, (.84, .86, .92)); mul(EARTH * ss(.4, .8, n5) * .5, (.84, .82, .80))
for c, u, w, h, kd in FIELDS:   # a field keeps its crop's colour from afar
    d = obb(c, u, w, h); m_ = ss(.10, -.15, d + (n2 - .5) * .4)[..., None]; v = np.array([-u[1], u[0]]); rw = np.cos(((X - c[0]) * v[0] + (Z - c[1]) * v[1]) / .95 * 2 * np.pi)[..., None]; k_ = {"wheat": (1.9, 1.62, .78), "cabbage": (.62, 1.02, .46), "soil": (.86, .80, .78)}[kd]; tint[...] = tint * (1 - m_) + np.array(k_, np.float32) * (1 + .20 * rw + (n5[..., None] - .5) * .3) * m_
Image.fromarray(np.dstack([T8(ni.zoom(tint[..., k], .5, order=1) / 2) for k in range(3)])).save(NAT + "T_CityTint.png")

# ---- write (same packing as the island)
import pack_common as PC
PC.write(OUT, "city", inst, props, K, {"tree": 72.0, "rock": 200.0, "cover": 44.0, "crop": 110.0, "bush": 110.0}, 72.0, extra={"streets": [np.round(p[:: max(1, len(p) // 40)], 2).tolist() for p, _ in street + lanes[:-1]], "version": 1}, y=lambda x, z: 0.)
