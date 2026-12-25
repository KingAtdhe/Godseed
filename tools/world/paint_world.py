"""Composes the island once, on a computer: where every tree, crag, field, fence and cottage stands, and three painted maps
over the whole land. The game only loads the result (tools/world/pack_world.gd packs it).
  python tools/world/paint_world.py <project> <world.json> <kit.npz> <out dir>
Maps (art/world/nature):
  T_IslandTint   2048, RGB: colour of the ground x 2 (0.5 = the tile's own), A: how trodden (roads, ruts, yards, tilled soil)
  T_IslandForm   2048, RG: slope of the fine relief (gullies, drifts, furrows), B: open sky (shade at the foot of things),
                 A: sun reached (long shadows, used beyond the live shadows)
  T_IslandShore  1024, R: metres to the waterline, -16..+16 m (0.5 = the line), G: depth of the marsh pools (0.5 = rim)
Placement (world.bin / world.json): per group and chunk, instances as half floats [12 transform, 4 colour, 4 custom]."""
import sys, json
import numpy as np
from PIL import Image
from scipy import ndimage as ni
from meshkit import Mesh, rot
import make_kit as K

ROOT, WORLD, _, OUT = sys.argv[1:5]
D = json.load(open(WORLD)); HALF = D["half"]; STEP = D["step"]; NX = D["nx"]; N = 2048; PX = 2 * HALF / N
R = np.random.default_rng(48)
g2 = lambda k: np.array(D[k], np.float32).reshape(NX, NX)
xs = (np.arange(N) + .5) * PX - HALF
X, Z = np.meshgrid(xs, xs)


def up(a, order=1):
    q = (xs + HALF) / STEP; c = np.meshgrid(q, q, indexing="ij"); return ni.map_coordinates(a, c, order=order, mode="nearest").astype(np.float32)


H = up(g2("heights")); SNOW, MARSH, STEPPE, FOREST = (np.clip(up(g2(k), 3), 0, 1) for k in ("snow", "marsh", "steppe", "forest"))
WALL = np.clip(up(g2("wall"), 3), 0, 1); CORE = np.clip(up(g2("core"), 3), 0, 1); LAND = up(g2("land"), 3)
LAYERS = np.array(D["layers"], np.float32).reshape(10, NX, NX); RAD = np.hypot(X, Z)
SITES = D["sites"]; MARSH_POOL = 0.62


def ss(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def noise(scale, seed, octs=4, gain=.5):
    """Value noise with features `scale` metres wide, mean .5."""
    r = np.random.default_rng(seed); out = np.zeros((N, N), np.float32); amp = 1.; tot = 0.
    for o in range(octs):
        s = scale / 2 ** o; k = int(np.ceil(2 * HALF / s)) + 4
        if s < 2.5 * PX: break
        a = r.random((k, k)).astype(np.float32); q = (xs + HALF) / s + 1.5
        c = np.meshgrid(q, q, indexing="ij"); out += amp * ni.map_coordinates(a, c, order=3, mode="nearest"); tot += amp; amp *= gain
    out /= tot; return np.clip((out - out.mean()) / (out.std() * 4.6) + .5, 0, 1)


def edt(mask): return ni.distance_transform_edt(~mask).astype(np.float32) * PX


def px(x): return np.clip(((np.asarray(x) + HALF) / PX).astype(int), 0, N - 1)


def at(a, x, z): return a[px(z), px(x)]


def hat(x, z):   # the drawn ground's own height (bilinear, as WorldGen.height_at)
    q = [[(z + HALF) / STEP], [(x + HALF) / STEP]]; return float(ni.map_coordinates(HV, q, order=1, mode="nearest")[0])


HV = g2("heights")   # replaced below by the drawn heights

# ------------------------------------------------------------------------------------------------ roads, water, sites
print("roads")


def chaikin(p, n=3):
    p = np.array(p)
    for _ in range(n):
        a, b = p[:-1], p[1:]; q = np.empty((2 * len(a), 2)); q[0::2] = a * .75 + b * .25; q[1::2] = a * .25 + b * .75; p = np.vstack([p[:1], q, p[-1:]])
    return p


def raster(lines):
    m = np.zeros((N, N), bool)
    for p in lines:
        for a, b in zip(p[:-1], p[1:]):
            n = max(2, int(np.hypot(*(b - a)) / (PX * .5))); t = np.linspace(0, 1, n)[:, None]; q = a + (b - a) * t; m[px(q[:, 1]), px(q[:, 0])] = True
    return m


MAIN_N = 21
roads = [chaikin(r) for r in D["roads"]]; mains, spurs = roads[:MAIN_N], roads[MAIN_N:]
dm, dsp = edt(raster(mains)), edt(raster(spurs)); DR = np.minimum(dm, dsp + .30)
n8, n3, n25, n70 = noise(8, 1), noise(3, 2, 3), noise(25, 3), noise(70, 4, 3)
halfw = 1.30 + (n8 - .5) * 1.1
ROAD = np.clip((halfw - DR) / .9 + .5, 0, 1) * (1 - ss(7.0, 9.5, 9.5 - np.abs(RAD * 0 + 0)) * 0)
ROAD *= RAD > 9.5
RUT = np.maximum(np.exp(-((dm - .55) / .16) ** 2), .8 * np.exp(-((dsp - .45) / .15) ** 2)) * ss(.35, .65, noise(14, 5, 2)) * ROAD
CROWN = np.exp(-(DR / .30) ** 2) * ss(.5, .72, noise(11, 6, 2)) * ROAD * (RAD > 30)    # grass between the wheels
land = H > 0.02
SD = np.where(land, edt(~land), -edt(land))
river = raster([np.array(r) for r in D["rivers"]]); DRIV = edt(river)
SITE_D = np.full((N, N), 1e3, np.float32)
for s in SITES: SITE_D = np.minimum(SITE_D, np.hypot(X - s["pos"][0], Z - s["pos"][1]) - s["r"])

# --------------------------------------------------------------------------------------------------- the drawn land
# WorldGen's heights stay as they are (walking, sites, saves); what is drawn may differ where nobody walks
bluff = noise(46, 21, 2); bluff = np.where((MARSH > .4), bluff * .55, bluff); COAST = LAND < .06; home0 = [s for s in SITES if s["kind"] == "city"][0]["pos"]
CLIFF = ss(.47, .55, bluff) * ss(8, 11, DRIV) * (1 - ss(13, 10, np.abs(X - home0[0])) * (Z > 140)) * ss(3, 5, DR)
inland = ni.maximum_filter(ni.gaussian_filter(np.where(land, H, 0), 1.0 / PX)[::4, ::4], int(6.5 / PX / 4) * 2 + 1); inland = ni.gaussian_filter(ni.zoom(inland, 4, order=1), 1.5 / PX)
HD = H + np.clip(np.clip(inland, 1.9, 3.6) + (n8 - .5) * .7 - H, 0, 4) * CLIFF * ss(.5, 1.3, SD) * ss(9, 5, SD) * COAST
# the marsh pools: round-edged by the painted map, the ground drawn below them so no facet cuts the shore
HP = ni.gaussian_filter(H, 1.5 / PX); poolm = np.where(MARSH > .3, MARSH_POOL - HP + .10 - (n3 - .5) * .07 - (n8 - .5) * .16, -.4)
poolm = np.minimum(poolm, (DR - 2.6) * .15); poolm = np.minimum(poolm, SITE_D * .15); poolm = ni.gaussian_filter(np.clip(poolm, -.4, .5), .5 / PX)
HD = HD - np.clip(HD - (MARSH_POOL - .30), 0, 2) * ss(-.09, -.01, poolm)
calm = ss(5.0, 10, DR) * ss(1.5, 7, SITE_D)
snowhill = np.clip((H - 4.2) / 3.5, 0, 1) * SNOW
# the camera looks north: rock standing just south of a place would hide it, so it stays low there
VEIL = np.zeros((N, N), np.float32)
for s in SITES:
    if s["kind"] != "gate": VEIL = np.maximum(VEIL, ss(s["r"] + 9, s["r"] + 1, np.abs(X - s["pos"][0])) * ss(s["r"] + 24, s["r"] + 13, Z - s["pos"][1]) * (Z > s["pos"][1]))
HD = HD - VEIL * np.maximum(WALL, 0) * np.clip(H - 4.5, 0, 9) * .55 * ss(5.5, 9, DR)
calm = calm * (1 - .8 * VEIL)
# mountains: folded ridges over the old walls, then rain cuts them (erode.py): long sharp spines, gullies, scree fans
import erode
MASK = np.clip(np.maximum(WALL, snowhill), 0, 1) * calm; wx, wz = (noise(30, 76, 2) - .5) * 16, (noise(30, 77, 2) - .5) * 16
def ridged(sc, sd): a_ = noise(sc, sd, 3, .5); c_ = np.clip(np.stack([(Z + wz + HALF) / PX - .5, (X + wx + HALF) / PX - .5]), 0, N - 1); a_ = ni.map_coordinates(a_, c_, order=1); return 1 - np.abs(a_ * 2 - 1) ** .8
R1_, R2_ = ridged(24, 72), ridged(11, 73); PEAKS = R1_ * R1_ * 13.0 + R1_ * R2_ * 8.0 + R2_ * R2_ * 3.0 - 6.4
HM = HD + MASK ** 1.3 * PEAKS; q4 = 4; sm = ni.zoom(HM, 1 / q4, order=1).astype(np.float64); mk = ni.zoom(np.clip(MASK * 1.6, 0, 1), 1 / q4, order=1).astype(np.float64)
sm = erode.rain(sm, mk, 620000, 5); HE = ni.zoom(sm.astype(np.float32), q4, order=3); HE = np.maximum(HE, ni.gaussian_filter(HM, 2.2 / PX) - .8); HM = HM + (HE - ni.zoom(ni.zoom(HM, 1 / q4, order=1), q4, order=3)); HD = np.where(MASK > .01, HD + (HM - HD) * ss(0, .25, MASK), HD); PEAKH = HD.astype(np.float32).copy(); HD = HD.astype(np.float32); del R1_, R2_, PEAKS, HM, HE, sm, mk, wx, wz
HD = np.where((MARSH > .2) & (LAND > .05) & (DRIV > 9), np.maximum(HD, .26), HD)   # the sea must not show through
# the drawn ground dips under the waterline a little early: the painted shore, not the mesh's facets, cuts the edge
SDS = ni.gaussian_filter(SD, 1.0 / PX); bank = np.where((CLIFF < .3) & (DR > 2.4), (SDS - .8) * 1.15, 99.); HD = np.minimum(HD, np.maximum(bank, -1.2))
q = (np.arange(NX) * STEP) / PX - .5; HV = ni.map_coordinates(HD, np.meshgrid(q, q, indexing="ij"), order=1, mode="nearest").astype(np.float32)
H0 = H; H = up(HV)
# --------------------------------------------------------------------------------------------------- placement
if len(sys.argv) > 5 and sys.argv[5] == 'EARLY':
    gz_, gx_ = np.gradient(H, PX); g3 = 1 / np.sqrt(1 + gx_ ** 2 + gz_ ** 2); im_ = np.clip((-gx_ * -.62 * -1 + .67 + gz_ * -.35) * g3, .1, 1.2); c_ = np.where((H < 0)[..., None], [60, 110, 150], np.where((np.maximum(WALL, snowhill) > .3)[..., None], [150, 142, 132], [104, 118, 62])); Image.fromarray(np.clip(im_[..., None] * c_, 0, 255).astype('u1')).save(OUT + '/early.png'); print('max', H.max(), np.percentile(H[MASK > .5], [50, 90, 99])); sys.exit()
print("placement")
OCC = np.zeros((N, N), bool)   # taken ground
OCC |= (DR < 2.1) | (H < .45) | (SITE_D < .6)
POOL = poolm > -.02
inst = {}     # group -> list of [x, y, z, basis(9), col(3), custom(4)]
props = []    # [name, x, y, z, ry, scale, tint]
canopy = np.zeros((N, N), np.float32)     # height of what stands there, for the painted shadows
contact = np.zeros((N, N), np.float32)    # shade at the foot of things
paint = []                                # tilled plots: (mask box, colour)
yy, xx = np.mgrid[-60:61, -60:61]


def stamp(a, x, z, r, v, soft=True, mode="max"):
    k = int(np.ceil(r / PX)) + 1; i, j = int((z + HALF) / PX), int((x + HALF) / PX)
    if i - k < 0 or j - k < 0 or i + k >= N or j + k >= N: return
    zz, xx_ = np.mgrid[-k:k + 1, -k:k + 1]; d = np.hypot(zz, xx_) * PX / r
    w = np.clip(1 - d * d, 0, 1) ** (.5 if not soft else 1) * v; s = a[i - k:i + k + 1, j - k:j + k + 1]
    if mode == "max": np.maximum(s, w, out=s)
    elif mode == "bool": s |= d < 1
    else: s += w


def free(x, z, r):
    k = max(1, int(r / PX)); i, j = int((z + HALF) / PX), int((x + HALF) / PX); return i > k and j > k and i + k < N and j + k < N and not OCC[i - k:i + k + 1:max(1, k // 2), j - k:j + k + 1:max(1, k // 2)].any()


def block(x, z, r): stamp(OCC, x, z, r, 1, mode="bool")


def put(group, x, z, s, ry=None, col=(1, 1, 1), y=None, cust=(0, 0, 0, 0), tilt=0.0, shade=0.0, tall=0.0, wide=0.0, sy=None, M=None):
    ry = R.random() * 6.2832 if ry is None else ry; y = hat(x, z) if y is None else y
    B = rot("y", ry) if M is None else M
    if tilt: B = rot("x", R.normal() * tilt) @ rot("z", R.normal() * tilt) @ B
    S = np.array([s, s if sy is None else sy, s]) if np.ndim(s) == 0 else np.array(s)
    inst.setdefault(group, []).append([x, y, z, *(B * S).ravel(), *col, *cust])
    if tall: stamp(canopy, x, z, wide, tall)
    if shade: stamp(contact, x, z, wide * 1.35, shade)


def prop(name, x, z, ry=0., s=1.0, tint=(1, 1, 1), y=None, shade=.55, wide=None, tall=0.0, blk=None):
    props.append([name, x, hat(x, z) if y is None else y, z, ry, s, tint])
    w = wide or 1.0 * s
    if shade: stamp(contact, x, z, w * 1.5, shade)
    if tall: stamp(canopy, x, z, w, tall, soft=False)
    if blk != 0: block(x, z, blk or w)


by = {}
for s in SITES: by.setdefault(s["kind"], []).append(s)
P = lambda s: np.array(s["pos"])
wood = noise(34, 11, 3); clear = noise(16, 12, 3); HILL = ni.gaussian_filter(H, 5 / PX)
gz, gx = np.gradient(ni.gaussian_filter(H, 1.2 / PX), PX); SLOPE = np.hypot(gx, gz)

# ---- crags: the mountains' teeth, scree at their feet, cliffs on the coast, stacks in the surf
ROCKC = np.array([.98, .93, .86])


def rockcol(x, z):
    c = ROCKC * R.uniform(.84, 1.10); st = at(STEPPE, x, z); fo = at(FOREST, x, z); sn = at(SNOW, x, z); co = at(CORE, x, z)
    c = c * (1 - st) + c * [1.18, .98, .76] * st; c = c * (1 - fo * .5) + c * [.86, .94, .86] * fo * .5; c = c * (1 - sn) + c * [.84, .92, 1.06] * sn
    return c * (1 - co) + np.array([.27, .215, .21]) * co


def snowmoss(x, z): sn = float(at(SNOW, x, z)); return (max(float(np.clip((sn - .25) * 1.5, 0, .95)), float(np.clip((at(H, x, z) - 9.5) / 9, 0, .5) * (1 - at(CORE, x, z)))), 0 if sn > .3 else float(np.clip(.55 - at(STEPPE, x, z) * .6 - at(CORE, x, z), 0, 1)), float(at(STEPPE, x, z)), float(np.clip(at(FOREST, x, z) + at(MARSH, x, z), 0, 1)))


passes = [(P(s), s["ang"]) for s in by["pass"]]
cand = np.argwhere((WALL > .42) & (H > 4.2)); R.shuffle(cand)
taken = []
from collections import defaultdict
grid = defaultdict(list)


def sparse(x, z, d):
    k = (int(x // 8), int(z // 8))
    for a in range(-1, 2):
        for b in range(-1, 2):
            for q in grid[(k[0] + a, k[1] + b)]:
                if (q[0] - x) ** 2 + (q[1] - z) ** 2 < (d + q[2]) ** 2 * .25: return False
    grid[k].append((x, z, d)); return True


for i, j in cand[:26000]:
    x, z, h = X[i, j], Z[i, j], H[i, j]; w = WALL[i, j]
    big = w > .70 and h > 11.0; d = 9.0 if big else 6.4
    if min(np.hypot(*(np.array([x, z]) - p)) for p, _ in passes) < (12.5 if big else 10.5) or DR[i, j] < 5.5 or SITE_D[i, j] < 3: continue
    if not sparse(x, z, d * 1.12): continue
    a = np.arctan2(z, x)
    if VEIL[i, j] > .35: big = False
    if big:
        s = R.uniform(2.4, 3.4); hh = R.uniform(.9, 1.3); put("peak%d" % R.integers(3), x, z, (s, s * hh, s * R.uniform(.8, 1.0)), y=h - s * hh * 1.25, col=rockcol(x, z), cust=snowmoss(x, z), tilt=.05, tall=s * hh * 1.1, wide=s * .9, shade=.2)
    else:
        s = R.uniform(1.2, 2.2) * (1 - .4 * VEIL[i, j]); g = "slab" if R.random() < .35 else "peak%d" % R.integers(3)
        put(g, x, z, (s, s * R.uniform(.9, 1.5), s), y=h - s * .85, ry=np.pi / 2 - np.arctan2(-gz[i, j], -gx[i, j]) + R.normal() * .4, col=rockcol(x, z), cust=snowmoss(x, z), tilt=.08, tall=s * .9, wide=s * .9, shade=.3)
    block(x, z, s * .9)
# the snow country's own peaks
cand = np.argwhere((SNOW > .5) & (WALL < .4) & (H > 7.0)); R.shuffle(cand)
for i, j in cand[:5000]:
    x, z = X[i, j], Z[i, j]
    if DR[i, j] < 7 or SITE_D[i, j] < 6 or MASK[i, j] < .5 or not sparse(x, z, 15): continue
    s = R.uniform(2.2, 3.6); put("peak%d" % R.integers(3), x, z, (s, s * R.uniform(1.0, 1.5), s * .9), y=H[i, j] - s * 1.2, col=rockcol(x, z), cust=snowmoss(x, z), tilt=.05, tall=s * 1.2, wide=s * 1.2, shade=.3); block(x, z, s)
# feet of the mountains: scree and boulders
cand = np.argwhere((H > 2.2) & (H < 5.2) & (SLOPE > .35) & (WALL > .05)); R.shuffle(cand)
for i, j in cand[:5200]:
    x, z = X[i, j], Z[i, j]
    if DR[i, j] < 3.2 or SITE_D[i, j] < 1.5 or not sparse(x, z, 2.3): continue
    s = R.gamma(3, .22) + .25; put("boulder%d" % R.integers(2) if R.random() < .72 else "stones", x, z, (s, s * R.uniform(.7, 1.2), s), y=H[i, j] - s * .12, col=rockcol(x, z), cust=(lambda q: (min(q[0], .42), *q[1:]))(snowmoss(x, z)), tilt=.25, wide=s, shade=.5, tall=s * .6)
    if s > .7: block(x, z, s * .8)
# the coast: bluffs where the noise says so, beaches between them
home = P(by["city"][0])
cand = np.argwhere((np.abs(SD - .55) < .30) & COAST & (CLIFF > .5)); R.shuffle(cand)
gz2, gx2 = np.gradient(ni.gaussian_filter(SD, 2.5 / PX), PX)
grid.clear()
for i, j in cand:
    x, z = X[i, j], Z[i, j]
    if DR[i, j] < 3 or SITE_D[i, j] < .5 or not sparse(x, z, 1.7): continue
    n = np.array([-gx2[i, j], -gz2[i, j]]); n /= np.linalg.norm(n) + 1e-6; s = R.uniform(1.15, 1.75); ry = np.arctan2(n[0], n[1]) + R.normal() * .3
    top = hat(x - n[0] * 1.6, z - n[1] * 1.6) + (R.uniform(-1.0, -.25) if R.random() < .72 else R.uniform(-.1, .5)); k = "cliff%d" % R.integers(2)
    put(k, x - n[0] * R.uniform(-.1, .5), z - n[1] * R.uniform(-.1, .5), (s, (top + 1.0) / 1.55, s), ry=ry, y=-1.0, col=rockcol(x, z) * [1.04, 1.0, .95], cust=(lambda q: (q[0], .9 if q[0] < .3 else 0, q[2], q[3]))(snowmoss(x, z)), tilt=.05, tall=.6, wide=1.2, shade=.45)
    block(x, z, 1.0)
    if R.random() < .42:
        q = np.array([x, z]) + n * R.uniform(1.3, 3.2) + R.normal(size=2) * .8; s = R.uniform(.35, .95); put("boulder%d" % R.integers(2), *q, (s, s * R.uniform(.8, 1.3), s), y=-.25, col=rockcol(*q) * .84, tilt=.3)
ISLETS = []
cand = np.argwhere((SD < -5) & (SD > -17) & (DRIV > 14) & (bluff > .40)); R.shuffle(cand)
for i, j in cand:
    if len(ISLETS) > 30: break
    x, z = X[i, j], Z[i, j]
    if any(np.hypot(x - a, z - b) < 13 for a, b, _ in ISLETS) or (abs(x - home[0]) < 26 and z > 140): continue
    s = R.uniform(1.0, 2.7); ISLETS.append((x, z, s)); sn = snowmoss(x * .93, z * .93)
    put("peak%d" % R.integers(3), x, z, (s, s * R.uniform(.7, 1.15), s * .85), y=-1.5, col=rockcol(x * .93, z * .93), cust=(sn[0], .8 * (1 - sn[0]), sn[2], sn[3]), tilt=.06)
    for k in range(R.integers(2, 5)): a = R.random() * 6.28; q = s * R.uniform(1.0, 1.7); b = R.uniform(.35, .9); put("boulder%d" % R.integers(2), x + np.cos(a) * q, z + np.sin(a) * q, b, y=-.25, col=rockcol(x * .93, z * .93) * .85, tilt=.3)

# ---- farms: a patchwork of strips round every grain field and beside the cities
CROPS = {"wheat": ((1.36, 1.05, .56), 1), "young": ((.80, 1.0, .50), 1), "soil": ((.86, .62, .44), 1), "cabbage": ((.72, .78, .48), 1), "stubble": ((1.42, 1.22, .74), .5)}
PLOTS = []


def quad_ok(c, u, v, a, b, pad=.5):
    for s in np.linspace(-1, 1, 7):
        for t in np.linspace(-1, 1, 5):
            q = c + u * s * (a + pad) + v * t * (b + pad)
            if at(OCC, *q) or at(H, *q) > 4.6 or at(SLOPE, *q) > .32 or at(SD, *q) < 3.5: return False
    return True


def plot(c, ang, a, b, kind, border):
    u = np.array([np.cos(ang), np.sin(ang)]); v = np.array([-u[1], u[0]])   # rows run along u
    if not quad_ok(c, u, v, a, b): return False
    PLOTS.append((c, u, v, a, b, kind))
    d = X - c[0], Z - c[1]; ax, bx = np.abs(d[0] * u[0] + d[1] * u[1]), np.abs(d[0] * v[0] + d[1] * v[1]); OCC[(ax < a + .35) & (bx < b + .35)] = True
    if kind in ("wheat", "cabbage", "young"):
        step = .74 if kind != "cabbage" else .86; nr = int(2 * b / step); nc = int(2 * a / 2.0)
        for r in range(nr):
            for k in range(nc):
                q = c + v * ((r + .5) / nr * 2 - 1) * b + u * ((k + .5) / nc * 2 - 1) * a
                if kind == "young": put("tuft", *q, R.uniform(.7, .85), ry=R.random() * 6, col=(.62, .86, .34)); put("tuft", *(q + u * .9), R.uniform(.7, .85), col=(.62, .86, .34)); continue
                g = R.uniform(.92, 1.08); put(kind, *q, 1.0 if kind == "wheat" else .95, ry=-ang + R.normal() * .02, col=(g, g, g) if kind == "wheat" else (.62 * g, .86 * g, .5 * g), sy=R.uniform(.82, .98) if kind == "wheat" else None, M=None)
    # the border: a hedge, a rail fence, a dry wall or nothing on each side
    for side in range(4):
        b_ = border[side]
        if not b_: continue
        e, f, L, W = (u, v, a, b) if side < 2 else (v, u, b, a); sg = 1 if side % 2 == 0 else -1; n = max(1, int(round(2 * L / {"fence": 1.24, "wall": 1.42}.get(str(b_), 2.0)))); gap = R.integers(n)
        for k in range(n):
            if k == gap and n > 2: continue
            q = c + f * sg * (W + .45) + e * ((k + .5) / n * 2 - 1) * L
            if b_ == "hedge":
                for t in (-.5, .5):
                    qq = q + e * t; put("bush", *qq, R.uniform(.72, .95), col=leaf(*qq) * .92, wide=.7, shade=.5, tall=.7)
            else: prop(b_, *q, ry=-np.arctan2(e[1], e[0]), s=.62 if b_ == "fence" else .72, wide=.5, shade=.35, blk=0, y=hat(*q))
    return True


# leaves take their colour from the land they stand on
def leaf(x, z, kind="oak"):
    m, s, f, sn = at(MARSH, x, z), at(STEPPE, x, z), at(FOREST, x, z), at(SNOW, x, z); b = np.array([.40, .52, .155])
    b = b * (1 - f) + np.array([.25, .42, .15]) * f; b = b * (1 - s) + np.array([.52, .52, .16]) * s; b = b * (1 - m) + np.array([.34, .40, .17]) * m; b = b * (1 - sn) + np.array([.30, .42, .28]) * sn
    q = float(at(n25, x, z)) * .65 + float(at(n8, x, z)) * .35 - .5   # groves differ: some fresher, some deep and cool
    b = b * (np.array([1.30, 1.12, .85]) if q > 0 else np.array([.62, .86, 1.05])) ** min(1, abs(q) * 3.2)
    return b * R.uniform(.80, 1.18)


def field_ring(c, r0, n, base):
    done = 0
    for t in range(n * 26):
        if done >= n: break
        ring = r0 + 2.0 + (t // (n * 6)) * 3.2; a = R.random() * 2 * np.pi; ang = base + (np.pi / 2 if R.random() < .5 else 0); w, d = R.uniform(2.6, 4.2), R.uniform(1.7, 2.7)
        q = c + np.array([np.cos(a), np.sin(a)]) * (ring + d); kd = R.choice(["wheat", "wheat", "wheat", "young", "soil", "cabbage", "stubble"]); bd = [R.choice(["", "", "hedge", "fence", "wall"]) for _ in range(4)]
        if plot(q, ang, w, d, kd, bd):
            done += 1
            if kd == "stubble":
                for k in range(3): e = q + R.uniform(-1, 1, 2) * [w * .6, d * .5]; prop("hay" if R.random() < .6 else "bale", *e, ry=R.random() * 6, s=.62, wide=.6, blk=0)


def around(c, r0, r1, n, fn, need=.6, tries=14):
    for k in range(n):
        for t in range(tries):
            a = R.random() * 6.2832; r = np.sqrt(R.uniform(r0 * r0, r1 * r1)); x, z = c + np.array([np.cos(a), np.sin(a)]) * r
            if free(x, z, need): fn(x, z, a); break


for s in by["node"]:
    if s["res"] == "grain": field_ring(P(s), 6.2, 7, R.choice([0, .35, -.35]))
city_b = {}
for i, s in enumerate(by["city"]): field_ring(P(s), 11.5, 7 if i == 0 else 5, R.uniform(0, 1.5))

# ---- cottages by the roads
HOUSES = 0


def homestead(x, z, a, s=.60):
    global HOUSES
    rd = np.array([at(gdx, x, z), at(gdz, x, z)]); ry = np.arctan2(-rd[0], -rd[1]) + R.normal() * .12   # door to the road
    k = R.choice(["cottage0", "cottage0", "cottage1", "house0", "barn"], p=[.3, .2, .3, .12, .08]); wide = 2.0
    prop(k, x, z, ry=ry, s=s, wide=wide, tall=2.4, shade=.8, blk=2.3, tint=(1, 1, 1) if R.random() < .6 else (1.0, .93, .84), y=hat(x, z) - .05); HOUSES += 1
    f = np.array([np.sin(ry), np.cos(ry)]); l = np.array([f[1], -f[0]])
    for sd in (1, -1):
        c = np.array([x, z]) + l * sd * 3.4
        if R.random() < .75: plot(c - f * .3, -np.arctan2(l[1], l[0]) * 0 + np.arctan2(f[1], f[0]), 1.7, 1.2, R.choice(["cabbage", "young", "soil"]), [R.choice(["fence", "hedge"]), "fence", "fence", ""])
    for nm, p, sc in (("hay", .55, .6), ("cart", .35, .6), ("logs", .5, .55), ("laundry", .3, .65), ("well", .22, .62), ("barrel", .6, .6), ("crate", .5, .55)):
        if R.random() < p:
            for t in range(9):
                q = np.array([x, z]) + (f * R.uniform(-3, 3.4) + l * R.uniform(-3.2, 3.2))
                if free(*q, .55): prop(nm, *q, ry=R.random() * 6, s=sc, wide=.8 * sc + .15); break
    around(np.array([x, z]), 2.8, 5.5, 3, lambda a_, b_, c_: tree(a_, b_, "oak", .62), .8)


gdz, gdx = np.gradient(ni.gaussian_filter(DR, .8 / PX), PX)
TREES = [0]


def tree(x, z, kind="oak", s=.8, blk=None):
    if kind == "oak" and at(MASK, x, z) > .30: return
    s = s * R.uniform(.86, 1.16); c = leaf(x, z); sn = float(np.clip((at(SNOW, x, z) - .25) * 1.4, 0, .72)) * R.uniform(.6, 1); fl = R.random()
    if kind == "pine": c = np.array([.33, .52, .32]) * R.uniform(.74, 1.16) * (1 + .5 * (float(at(n25, x, z)) - .5) * np.array([.9, .4, -.6])) * (1 - .3 * at(STEPPE, x, z) * np.array([0, .2, 1])); g = "pine%d" % (fl < .4)
    elif kind == "cypress": c = np.array([.24, .38, .17]) * R.uniform(.9, 1.1); g = "cypress"
    elif kind == "dead": c = np.array([1.25, 1.12, .95]) * R.uniform(.8, 1.15); g = "dead"
    else:
        g = "oak%d" % (fl < .5)
        if fl > .93: c = c * [1.75, 1.05, .7]     # one in a while already turning
    h = {"pine": 4.2, "oak": 3.6, "cypress": 4, "dead": 2.6}[kind]
    put(g, x, z, s, col=c, cust=(sn, R.random(), 0, 0), tilt=.035, y=hat(x, z) - .08, sy=s * R.uniform(.92, 1.14), tall=h * s * .85, wide=(1.0 if kind != "cypress" else .5) * s + .15, shade=.62 if kind != "dead" else .3); block(x, z, blk or .62 * s); TREES[0] += 1


# round each kind of place, what belongs there
for s in by["shrine"]:
    c = P(s)
    for k in range(10):
        a = k * 2 * np.pi / 10 + .3; q = c + np.array([np.cos(a), np.sin(a)]) * 7.4
        if free(*q, .4): tree(*q, "cypress", .78)
    around(c, 7, 11, 5, lambda x, z, a: prop("pillar_b" if R.random() < .6 else "pillar", x, z, ry=a, s=.6, wide=.5, tall=1.2), .6)
    around(c, 5.6, 10, 16, lambda x, z, a: put("flower" if R.random() < .5 else "flower2", x, z, R.uniform(.7, 1.0), col=(.9, .95, .62)), .3)
for s in by["ruin"]:
    c = P(s); around(c, 5, 10, 6, lambda x, z, a: prop("pillar_b" if R.random() < .7 else "pillar", x, z, ry=a, s=.55, wide=.5), .5)
    around(c, 5, 11, 12, lambda x, z, a: put("boulder%d" % R.integers(2), x, z, R.uniform(.25, .6), col=np.array([.98, .95, .86]) * R.uniform(.85, 1.05), cust=(0, .7, 0, 0), wide=.5, shade=.5), .4)
    around(c, 4.6, 9, 9, lambda x, z, a: put("bush", x, z, R.uniform(.7, 1.1), col=leaf(x, z), wide=.8, shade=.5, tall=.7), .4); around(c, 6, 11, 7, lambda x, z, a: tree(x, z, "oak", .85), .8)
for s in by["lair"] + by["behemoth"]:
    c = P(s); r = s["r"]
    around(c, r + .8, r + 5, 7, lambda x, z, a: tree(x, z, "dead", .85), .5); around(c, r + .2, r + 6, 14, lambda x, z, a: put("twig", x, z, R.uniform(.7, 1.2), col=(.85, .76, .66), wide=.6, shade=.3), .3)
    around(c, r + .4, r + 5, 13, lambda x, z, a: put(["boulder0", "boulder1", "slab"][R.integers(3)], x, z, R.uniform(.35, .85), col=np.array([.50, .50, .56]) * R.uniform(.85, 1.1), tilt=.2, wide=.7, shade=.5, y=hat(x, z) - .1), .5)
for s in by["node"]:
    c = P(s); r = s["r"]
    if s["res"] == "timber":
        around(c, r - .2, r + 7, 26, lambda x, z, a: prop("stump", x, z, ry=a, s=R.uniform(.6, .9), wide=.4), .4); around(c, r, r + 4, 5, lambda x, z, a: prop("logs", x, z, ry=a, s=.62, wide=1.0), .9)
    elif s["res"] in ("stone", "ore"):
        dk = np.array([1, 1, 1]) if s["res"] == "stone" else np.array([.72, .64, .60])
        around(c, r - .3, r + 6, 30, lambda x, z, a: put(["boulder0", "boulder1", "stones"][R.integers(3)], x, z, R.gamma(3, .16) + .2, col=rockcol(x, z) * dk, cust=(lambda q: (min(q[0], .42), *q[1:]))(snowmoss(x, z)), tilt=.2, wide=.6, shade=.5), .35)
        around(c, r, r + 4, 3, lambda x, z, a: prop(["cart", "crate", "barrel"][R.integers(3)], x, z, ry=a, s=.6, wide=.6), .7)
    elif s["res"] == "grain":
        around(c, r, r + 5, 4, lambda x, z, a: prop(["hay", "hay", "cart"][R.integers(3)], x, z, ry=a, s=.62, wide=.7), .7)
# one landmark windmill near the farms of the steppe and the home fields
MILLS = []


def mill(c, r0, r1):
    n = len(MILLS)
    def f(x, z, a):
        if len(MILLS) == n: MILLS.append((x, z)); prop("windmill", x, z, ry=.5, s=.80, wide=2.0, tall=6, shade=.8, blk=2.6)
    around(c, r0, r1, 40, lambda x, z, a: f(x, z, a) if len(MILLS) == n and at(SLOPE, x, z) < .25 else None, 2.2)


mill(home, 14, 24)
gr = [s for s in by["node"] if s["res"] == "grain"]
for s in gr[:: max(1, len(gr) // 5)][:5]: mill(P(s), 9, 17)
# avenues of cypress or oaks from the gates of the cities, hedgerows
for i, s in enumerate(by["city"]):
    c = P(s); around(c, 11.8, 19, 9 if i else 14, lambda x, z, a: tree(x, z, "oak", .72), .7)
    if i == 0:   # the player's own orchard, in rows
        for t in range(60):
            a = R.random() * 6.28; q = c + np.array([np.cos(a), np.sin(a)]) * 19; pts = [q + np.array([ix * 2.1, iz * 2.1]) for ix in range(5) for iz in range(3)]
            if all(free(*p, .8) and at(H, *p) < 4 for p in pts):
                for p in pts: tree(*p, "oak", .52); inst[[k for k in inst if k.startswith("oak")][-1]][-1]
                break
# hamlets
spots = np.argwhere((DR > 3.9) & (DR < 5.6) & (SLOPE < .22) & (H > 1.2) & (H < 4.4) & (CORE < .1) & (SITE_D > 4) & (SD > 5) & (MARSH < .5)); R.shuffle(spots); hs = []
for i, j in spots:
    if len(hs) >= 40: break
    x, z = X[i, j], Z[i, j]
    near = [np.hypot(x - a, z - b) for a, b in hs]
    if SNOW[i, j] > .4 and R.random() < .6: continue
    if (near and min(near) < 7.5) or (len(hs) % 3 and near and min(near) > 13) or not free(x, z, 2.3) or RAD[i, j] < 60: continue
    hs.append((x, z)); homestead(x, z, 0)
# the sea's edge below home: a jetty and boats
def shore_from(c, d):
    p = np.array(c, float)
    for _ in range(400):
        p = p + d * .15
        if at(SD, *p) < .3: return p
    return p


BOATS = []
for i, s in enumerate(by["city"]):
    c = P(s)
    if np.linalg.norm(c) < 120: continue
    d = c / np.linalg.norm(c); d = np.array([d[0] * np.cos(.10) - d[1] * np.sin(.10), d[0] * np.sin(.10) + d[1] * np.cos(.10)]); q = shore_from(c, d); s_ = .8 if i == 0 else .7
    props.append(["jetty", q[0] - d[0] * 1.2, .15, q[1] - d[1] * 1.2, np.arctan2(d[0], d[1]), s_, (1, 1, 1)]); l = np.array([-d[1], d[0]])
    for (a, b, nm) in ((4.5, 1.9, "boat"), (7.5, -2.1, "rowboat"), (13, 6, "boat"))[: 3 if i == 0 else 2]:
        b_ = q + d * a + l * b; BOATS.append([nm, *b_, np.arctan2(d[0], d[1]) + R.uniform(-.7, .7), .72])
    for k in range(3): e = q - d * 2.6 + l * (R.uniform(1.2, 2.6) * R.choice([-1, 1])); prop(["barrel", "crate", "crate"][k], *e, ry=R.random() * 6, s=.55, wide=.5, blk=0)
# way-stones where the main roads meet, sign posts, stones on the verges
knots = np.argwhere((DR < .4) & (RAD > 34)); R.shuffle(knots); ws = []
ends = [np.array(r[0]) for r in D["roads"][3:MAIN_N]] + [np.array(r[-1]) for r in D["roads"][3:MAIN_N]]
for e in ends:
    if np.hypot(*e) < 34 or any(np.hypot(*(e - w)) < 12 for w in ws): continue
    for t in range(40):
        a = R.random() * 6.28; q = e + np.array([np.cos(a), np.sin(a)]) * R.uniform(3.2, 5)
        if free(*q, .5): prop("waystone" if len(ws) % 2 == 0 else "shrinelet", *q, ry=np.arctan2(*(e - q)), s=.85 if len(ws) % 2 == 0 else .7, wide=.6, tall=1.5); ws.append(e); break
    for t in range(20):
        a = R.random() * 6.28; q = e + np.array([np.cos(a), np.sin(a)]) * R.uniform(2.9, 4)
        if free(*q, .35): prop("sign", *q, ry=R.random() * 6, s=.8, wide=.3); break
cand = np.argwhere((np.abs(DR - 2.0 - (n3 - .5)) < .4) & (H > .6) & (SITE_D > 0) & (CORE < .5)); R.shuffle(cand)
grid.clear()
for i, j in cand[:9000]:
    x, z = X[i, j], Z[i, j]
    if not sparse(x, z, 2.6 + 3 * n25[i, j]): continue
    s = R.gamma(3, .055) + .08; put("stones" if R.random() < .45 else "boulder%d" % R.integers(2), x, z, s * (2.2 if R.random() < .3 else 1.5), col=rockcol(x, z) * [1.08, 1.03, .95], tilt=.2, wide=.35, shade=.3)
# fences along the roads by the farms and hamlets
cand = np.argwhere((np.abs(DR - 2.35) < .1) & (SITE_D > 1.2) & (SITE_D < 9) & (H > 1) & (MARSH < .6) & (SNOW < .7) & (CORE < .1) & (noise(17, 33, 2) > .6)); R.shuffle(cand); grid.clear()
for i, j in cand[:1500]:
    x, z = X[i, j], Z[i, j]
    if not sparse(x, z, 1.24) or at(OCC, x + gdx[i, j] * .6, z + gdz[i, j] * .6): continue
    prop("fence", x, z, ry=np.arctan2(gdx[i, j], gdz[i, j]), s=.62, wide=.4, shade=.3, blk=0)

# ---- the Godwell: cinder cones and spires in the lava
cand = np.argwhere((CORE > .55) & (RAD > 11.5) & (H > 1.15) & (DR > 3.6) & (SITE_D > .8)); R.shuffle(cand); grid.clear(); nv = 0
for i, j in cand[:6000]:
    x, z = X[i, j], Z[i, j]
    if nv < 5 and DR[i, j] > 4.6 and SITE_D[i, j] > 2.6 and sparse(x, z, 9): s = R.uniform(.62, .95); prop("volcano", x, z, ry=R.random() * 6, s=s, y=H[i, j] - .3, wide=2.6 * s, tall=3.4 * s, shade=.6); nv += 1; continue
    if sparse(x, z, 2.1): s = R.gamma(3, .22) + .3; put("peak%d" % R.integers(3) if s > .75 else "boulder%d" % R.integers(2), x, z, (s, s * R.uniform(.9, 1.6), s), y=H[i, j] - s * .3, col=rockcol(x, z), tilt=.18, wide=s, shade=.4, tall=s)

# ---- the ways to the Gates: pillars and fires two by two, fallen giants, standing stones in the meadow
for s in by["gate"]:
    g_ = P(s); a_ = np.arctan2(g_[1], g_[0]); d_ = np.array([np.cos(a_), np.sin(a_)]); l_ = np.array([-d_[1], d_[0]])
    for k in range(4):
        for sd in (1, -1):
            q_ = d_ * (28.0 + k * 3.3) + l_ * sd * 2.9
            if at(SITE_D, *q_) > .3: prop("pillar" if (k + (sd > 0)) % 3 else "pillar_b", *q_, ry=a_, s=.95, wide=.6, tall=2.6, y=hat(*q_) - .1) if k % 2 == 0 else prop("firebowl", *q_, ry=0, s=.9, wide=.5)
for k in range(12):
    a_ = np.radians(15 + 30 * k); r_ = 37.5 + 2.5 * (k % 2); q_ = np.array([np.cos(a_), np.sin(a_)]) * r_
    if DR[px(q_[1]), px(q_[0])] < 3 or not free(*q_, 1.2): continue
    for j in range(5): b_ = j * 1.2566 + k; e_ = q_ + np.array([np.cos(b_), np.sin(b_)]) * 2.1; prop("menhir", *e_, ry=b_, s=R.uniform(.7, 1.15), wide=.6, tall=1.6)
    around(q_, .2, 3.4, 16, lambda x, z, a: put("flower" if R.random() < .5 else "flower2", x, z, R.uniform(.8, 1.1), col=(.92, .95, .60)), .2, 4)
around(np.zeros(2), 29, 52, 210, lambda x, z, a: put("flower" if at(n25, x, z) > .5 else "flower2", x, z, R.uniform(.75, 1.1), col=(.92, .95, .62)) if at(n8, x, z) > .52 else None, .3)
around(np.zeros(2), 27.5, 33, 22, lambda x, z, a: tree(x, z, "dead", .8), .8)
# ---- beasts at grass, herds on the steppe
nh = 0; cand = np.argwhere((DR > 4) & (DR < 13) & (SLOPE < .16) & (H > 1.1) & (H < 4) & (CORE < .02) & (SNOW < .25) & (MARSH < .3) & (SITE_D > 3) & (SD > 7)); R.shuffle(cand); herds = []; HERDS = []
for i, j in cand:
    if nh > 30: break
    x, z = X[i, j], Z[i, j]
    if RAD[i, j] < 30 or (herds and min(np.hypot(x - a, z - b) for a, b in herds) < 15) or not free(x, z, 2.2): continue
    kind = "horse" if STEPPE[i, j] > .5 else ("sheep" if R.random() < .6 else "cow"); herds.append((x, z)); nh += 1; f_ = R.random() * 6.28
    for n_, (kd, r_) in enumerate(((kind, 3.2),) if kind != "sheep" else ((kind, 3.2), ("dog", 4.5))):
        around(np.array([x, z]), 0 if not n_ else 3.6, r_, (7 if kind == "sheep" else 5) if not n_ else 1, lambda a, b, c: (HERDS.append([kd, round(a, 2), round(hat(a, b), 3), round(b, 2), round(f_ + R.normal() * .9, 2), round((.62 if kd != "sheep" else .66) * R.uniform(.9, 1.08), 2)]), stamp(contact, a, b, .75, .55), block(a, b, .55)), .45)
# ---- woods
for k in range(150):
    a = R.random() * 6.2832; r = R.uniform(8.6, 12.4)
    if min(abs((a - np.radians(q) + np.pi) % (2 * np.pi) - np.pi) for q in (50, -50)) < .27: continue
    x, z = np.cos(a) * r, np.sin(a) * r
    if not sparse(x, z, 1.9): continue
    s = R.uniform(.9, 1.5); y = hat(x, z); put("peak%d" % R.integers(3) if R.random() < .7 else "cliff0", x, z, (s, s * R.uniform(.9, 1.5), s), y=min(y, 5.3 - s * 1.5) - .3, ry=np.pi / 2 - a, col=rockcol(x, z), tilt=.08, wide=s, shade=.4, tall=s)
print("woods")
lone = np.clip(.030 + .02 * MARSH - .02 * STEPPE, 0, 1)
wd = wood + FOREST * .20 - STEPPE * .13 - MARSH * .10 + SNOW * .06 + .05 * ss(5, 16, np.minimum(DR, 16)) + .05 * WALL + .045 * ss(60, 50, RAD)
DENS = np.maximum(ss(.55, .62, wd) * (1 - .92 * ss(.60, .68, clear)), lone * (clear < .5))
DENS *= (H > .75) & (H < 8.5) & (SD > 1.8) & (CORE < .12) & ~POOL & (SLOPE < .85)
# timber camps stand in woods of their own
for s in by["node"]:
    if s["res"] == "timber": d = np.hypot(X - s["pos"][0], Z - s["pos"][1]); DENS = np.maximum(DENS, .95 * ((d > s["r"] + 1.5) & (d < s["r"] + 9 + 5 * (n8 - .5)) & (H > .75) & (H < 8.5) & (DR > 3) & (SD > 2)))
WOOD = ni.gaussian_filter((DENS > .5).astype(np.float32), 1.4 / PX)
PINE_P = np.clip(.34 + .5 * FOREST + SNOW + .2 * MARSH - .22 * STEPPE + 1.0 * WALL + (n25 - .5) * 1.6, 0, 1)
cand = np.argwhere(DENS > .02); R.shuffle(cand); n_t = 0
for i, j in cand:
    if R.random() > DENS[i, j] * .22 or OCC[i, j]: continue
    x, z = X[i, j] + R.uniform(-.09, .09), Z[i, j] + R.uniform(-.09, .09); edge = WOOD[i, j] < .75
    pine = R.random() < np.round(PINE_P[i, j] * 1.0, 2); s = R.uniform(.60, .92) * (.86 if edge else 1.0)
    if MASK[i, j] > .30 and (H[i, j] > 8.5 or not pine): continue   # no oaks on the peaks
    if DENS[i, j] < .1: s *= 1.12
    need = s * (.62 if pine else .74)
    if not free(x, z, need * .8): continue
    k = "pine" if pine else "oak"
    if MARSH[i, j] > .5 and R.random() < .32: k = "dead"
    if STEPPE[i, j] > .5 and not pine and R.random() < .22: k = "cypress"
    tree(x, z, k, s, blk=need); n_t += 1
    if n_t > 6200: break
print("trees", TREES[0], "houses", HOUSES, "plots", len(PLOTS), "mills", len(MILLS))
# undergrowth: bushes on the woods' edges and in hollows, ferns inside
cand = np.argwhere((H > .7) & (H < 6) & (CORE < .1) & (SD > 1.6) & ~POOL & (SLOPE < .7)); R.shuffle(cand); nb = 0
for i, j in cand[:90000]:
    if OCC[i, j]: continue
    w = WOOD[i, j]; e = np.exp(-((w - .35) / .22) ** 2); p = .30 * e + .012 + .05 * WALL[i, j]
    if SNOW[i, j] > .5: p *= .3
    if STEPPE[i, j] > .5: p *= .55
    if R.random() > p: continue
    x, z = X[i, j], Z[i, j]
    if not free(x, z, .4): continue
    s = R.uniform(.65, 1.15); put("bush" if R.random() < .6 else "bush2", x, z, s, col=leaf(x, z) * .96, cust=(float(np.clip((SNOW[i, j] - .25) * 1.6, 0, .9)), 0, 0, 0), wide=.7 * s, shade=.5, tall=.7 * s); block(x, z, .45 * s); nb += 1
    if nb > 3400: break
print("bushes", nb)

# --------------------------------------------------------------------------------------------------- painted maps
print("maps")
tint = np.ones((N, N, 3), np.float32)
def mul(mask, c): global tint; m = mask[..., None]; tint = tint * (1 - m) + tint * np.array(c, np.float32) * m
veg = np.clip(1 - WALL - CORE - SNOW, 0, 1)
# slow colour: dry crowns, lush hollows, warm and cool drifts
cv = np.clip((HILL - ni.gaussian_filter(H, 14 / PX)) * .9 + .5, 0, 1)
mul(ss(.52, .85, n70 * .6 + n25 * .4) * veg, (1.24, 1.06, .70)); mul(ss(.55, .9, 1 - n70 * .55 - n25 * .45) * veg, (.76, .92, .80)); mul(ss(.55, .9, cv) * veg * .8, (1.18, 1.05, .78))
mul(ss(.62, .85, n8) * veg * .5, (1.12, 1.06, .84)); mul(ss(.6, .85, 1 - n8) * veg * .5, (.86, .94, .84))
swale = noise(31, 52); red = noise(20, 51); mul(STEPPE, (.80, .92, .98)); OFFR = 1 - np.clip(WALL * 1.4, 0, 1); mul(STEPPE * OFFR * ss(.42, .70, swale) * .95, (.62, .90, .58)); mul(STEPPE * ss(.60, .80, red) * (1 - ss(.45, .7, swale)) * .9, (1.02, .70, .52)); mul(STEPPE * ss(.60, .82, noise(9, 53)) * .55, (.82, .80, .70))
mul(np.clip(MARSH * ss(1.5, .7, H), 0, 1) * .5, (.78, .84, .66)); mul(np.clip((MARSH > .3) * ss(.80, .58, H + (n3 - .5) * .15), 0, 1) * .85, (.46, .44, .40)); mul(MARSH * ss(.55, .8, n25) * .6, (1.15, 1.16, .72))
under = ni.gaussian_filter((canopy > .8).astype(np.float32), .9 / PX); mul(np.clip(under * 1.1, 0, 1) * (1 - SNOW * .7), (.60, .62, .44))   # the floor of the woods
# strata and lichen on the rock, warm ledges
band = .5 + .5 * np.sin(H * 1.5 + n25 * 11 + n8 * 5); rockm = np.clip(np.maximum(WALL * ss(4, 7, H), LAYERS_R := up(LAYERS[6])), 0, 1)
mul(rockm * ss(.4, .95, band) * .45, (1.20, 1.08, .92)); mul(rockm * ss(.4, .95, 1 - band) * .45, (.76, .78, .84)); mul(rockm * ss(5.5, 2.5, H) * .6, (.80, .88, .62)); mul(rockm, (1.10, 1.05, .98)); fine_ = np.where(MASK > .02, PEAKH, H); curv = (fine_ - ni.gaussian_filter(fine_, .9 / PX)) * 1.1 + (fine_ - ni.gaussian_filter(fine_, 3.0 / PX)) * .42; mk_ = np.clip(MASK * 2.5, 0, 1); mul(mk_ * np.clip(curv * 1.9, 0, 1) * .9, (1.40, 1.34, 1.24)); mul(mk_ * np.clip(-curv * 1.9, 0, 1) * .9, (.40, .40, .47))
mul(SNOW * ss(.55, .9, noise(12, 61)) * (1 - rockm), (.84, .92, 1.06)); mul(SNOW * ss(.6, .9, noise(26, 62)) * (1 - rockm) * .8, (1.08, 1.04, .98))
# wet sand, then dry sand
sandy = up(LAYERS[5]); mul(ss(2.0, .3, SD) * ss(-6, -1, SD), (.62, .60, .60)); mul(np.clip(ss(14, 12, RAD) * ss(6.2, 7.4, RAD), 0, 1), (.34, .27, .27)); mul(sandy * ss(2.4, 4.5, SD) * ss(.5, .8, n8) * .6, (1.10, 1.06, .96))
# verges: trodden, dusty, a little greener just beside
mul(ss(3.2, 1.5, DR + (n3 - .5) * 1.4) * veg * .7, (1.18, 1.02, .76))
# round the sites; ash and blight about the Hollow's
for s in by["lair"] + by["behemoth"]:
    d_ = np.hypot(X - s["pos"][0], Z - s["pos"][1]) - s["r"] + (n8 - .5) * 5 + (n3 - .5) * 2; m_ = ss(5.5, 0, d_)[..., None] * .8; g_ = np.array([.58, .47, .50], np.float32); tint[...] = tint * (1 - m_) + g_ * m_
mul(ss(2.8, -.5, SITE_D + (n3 - .5) * 2) * .5, (1.12, .98, .80))
pad = np.zeros((N, N), np.float32)
for s in SITES:
    k = {"city": (.2, .95), "node": (-.4, .85), "pass": (-1.4, .8)}.get(s["kind"])
    if k: pad = np.maximum(pad, k[1] * ss(.9, -1.2, np.hypot(X - s["pos"][0], Z - s["pos"][1]) - s["r"] - k[0] + (n3 - .5) * 3.2 + (n8 - .5) * 3.0))
rd_ = np.clip(ROAD, 0, 1)[..., None] * .9; tint[...] = tint * (1 - rd_) + rd_ * (1 + (n25[..., None] - .5) * .22 + (n3[..., None] - .5) * .16)
trod = np.clip(np.maximum(ROAD * (1 - CROWN * .75), pad), 0, 1)
soilm = np.zeros((N, N), np.float32)
furrow = np.zeros((N, N), np.float32)
for c, u, v, a, b, kind in PLOTS:
    d0, d1 = X - c[0], Z - c[1]; ax, bx = d0 * u[0] + d1 * u[1], d0 * v[0] + d1 * v[1]; e = np.minimum(a - np.abs(ax), b - np.abs(bx)) + (n3 - .5) * .35; m = ss(-.12, .16, e)
    col, _ = CROPS[kind]; m3 = m[..., None]
    base = {"wheat": (1.58, 1.24, .56), "young": (.60, .92, .36), "soil": (.60, .50, .46), "cabbage": (.52, .80, .40), "stubble": (1.42, 1.20, .78)}[kind]; rowk = {"wheat": .16, "young": .30, "cabbage": .36, "soil": .16, "stubble": .10}[kind]; stp = .74 if kind != "cabbage" else .86; m4 = m3 * (1 + rowk * np.cos(bx / stp * 2 * np.pi))[..., None]; tint[...] = tint * (1 - m3) + np.array(base, np.float32) * (m4 + (n8[..., None] - .5) * .25 * m3)
    soilm = np.maximum(soilm, m * {"wheat": .80, "young": .80, "soil": .95, "cabbage": .85, "stubble": .75}[kind])
    stepf = .74 if kind != "cabbage" else .86; furrow += m * np.cos(bx / stepf * 2 * np.pi) * (.10 if kind in ("soil", "cabbage", "young") else .05)
# contact shade and open sky
cav = np.clip((ni.gaussian_filter(H, 2.2 / PX) - H) * .55, 0, .5) + np.clip((ni.gaussian_filter(H, 6 / PX) - H) * .12, 0, .4)
AO = np.clip(1 - np.clip(cav, 0, .6), 0, 1) * (1 - np.clip(ni.gaussian_filter(contact, .22 / PX), 0, .72)) * (1 - .25 * np.clip(ni.gaussian_filter((canopy > .8).astype(np.float32), 1.6 / PX), 0, 1))
for s in SITES:
    d = np.hypot(X - s["pos"][0], Z - s["pos"][1]); r = {"city": 9.4, "node": 5.2, "lair": 6.2, "shrine": 5.2, "ruin": 4.6, "gate": 4, "behemoth": 9, "pass": 0, "heart": 0}[s["kind"]]
    if r: AO *= 1 - .50 * np.exp(-np.clip(d - r, 0, 9) / .9) * (d > r - 2.5)
# the sun's long shadows, marched over the land and all that stands on it (the live sun: SUN_DIR in world_map.gd)
S2 = 1024; small = lambda a: ni.zoom(a, .5, order=1); Hs = H + canopy
for s in SITES:
    d = np.hypot(X - s["pos"][0], Z - s["pos"][1])
    if s["kind"] == "city": Hs = np.maximum(Hs, H + 3.4 * ((d < 9.4) & (d > 8)) + 2.0 * (d < 8) * (n3 > .5))
    elif s["kind"] in ("shrine", "gate"): Hs = np.maximum(Hs, H + (4.5 if s["kind"] == "shrine" else 9) * (d < 4.0) * (n3 > .45))
    elif s["kind"] in ("lair", "ruin", "node"): Hs = np.maximum(Hs, H + 2 * (d < 5) * (n3 > .5))
hs2, h2 = small(Hs), small(H); el = np.radians(40.0); az = np.radians(-68.0)   # as the DirectionalLight3D in world_map.gd (rotation SUN = -40, -68, 0)
to_sun = np.array([np.sin(az), np.cos(az)]); lit = np.ones((S2, S2), np.float32); p2 = PX * 2
for k in range(1, 72):
    t = k * .45; dz, dx = to_sun[1] * t / p2, to_sun[0] * t / p2
    up_ = ni.shift(hs2, (-dz, -dx), order=1, mode="nearest"); lit = np.minimum(lit, np.clip(1 - (up_ - h2 - t * np.tan(el)) * 1.1 - .0, 0, 1))
SUN = ni.zoom(ni.gaussian_filter(lit, .7), 2, order=1)
# fine relief
q = noise(9, 71, 5, .55); rid = 1 - np.abs(noise(15, 72, 5, .55) * 2 - 1); rel = rockm * (rid * .9 + q * .8) + ni.gaussian_filter(np.where(MASK > .02, PEAKH - H, 0), .8) * np.clip(MASK * 3, 0, 1)
drift = SNOW * (1 - rockm) * (.55 * noise(10, 73, 3) + .20 * np.sin((X * .55 + Z * .3) * 1.5 + n8 * 9) * .5); dune = np.clip(sandy, 0, 1) * ss(2, 4, SD) * .35 * noise(6, 74, 2)
rel = rel + drift + dune + furrow - RUT * .10 + veg * n8 * .35 + trod * n3 * .05; rel = ni.gaussian_filter(rel, .6)
sz, sx = np.gradient(rel, PX)
enc = lambda a: np.clip(np.tanh(a / 1.6) * .5 + .5, 0, 1)
print("slope 99%%: %.2f" % np.percentile(np.abs(sx), 99.5))
mul(RUT * .85, (.70, .68, .66)); mul(ROAD * (1 - RUT) * ss(.45, .8, n8), (1.10, 1.06, 1.0))
A = np.clip(np.maximum(trod, soilm), 0, 1); T8 = lambda a: np.round(np.clip(a, 0, 1) * 255).astype(np.uint8)
NAT = ROOT + "/art/world/nature/"
tint = np.clip(tint, 0, 2); Image.fromarray(np.dstack([T8(tint[..., k] / 2) for k in range(3)] + [T8(A)])).save(NAT + "T_IslandTint.png")
Image.fromarray(np.dstack([T8(enc(sx)), T8(enc(sz)), T8(AO), T8(SUN)])).save(NAT + "T_IslandForm.png")
isl = np.zeros((N, N), bool)
for x, z, s in ISLETS: stamp(isl, x, z, s * 1.15, 1, mode="bool")
l2 = land | isl; SD2 = np.where(l2, edt(~l2), -edt(l2)); pool = poolm
SD2 = ni.gaussian_filter(np.clip(SD2, -20, 20), 1.0 / PX)
Image.fromarray(np.dstack([T8(small(SD2) / 32 + .5), T8(small(pool) * 1.0 + .5), T8(small(ni.gaussian_filter(river.astype(np.float32), 5 / PX) * 30))])).save(NAT + "T_IslandShore.png")

# --------------------------------------------------------------------------------------------------- ground cover
print("cover")
import gc; cand = wood = clear = lone = wd = band = hs2 = h2 = lit = Hs = cav = q = rid = rel = drift = dune = furrow = sx = sz = pad = under = cv = PEAKH = MASK = canopy = contact = VEIL = None; gc.collect()
lin = lambda c: (np.array(c) / 255.) ** 2.2
strip = np.asarray(Image.open(ROOT + "/art/terrain/T_GroundArray_BC.png").convert("RGB")).reshape(10, 512 * 512, 3).astype(np.float32)
MEAN = np.array([((strip[i] / 255) ** 2.2).mean(0) for i in range(10)], np.float32)
GC = np.zeros((N, N, 3), np.float32); wl_ = np.zeros((N, N, 1), np.float32)
for i in range(10):
    if i != 8: u_ = up(LAYERS[i])[..., None]; GC += u_ * MEAN[i]; wl_ += u_
GC = GC / np.maximum(wl_, .05) * tint; del wl_, u_
fa = np.asarray(Image.open(NAT + "T_Foliage.png")).astype(np.float32) / 255; FOLC = {}
for nm_, cl_ in (("tuft", 4), ("tall", 5), ("fern", 9)):
    c_ = fa[cl_ // 4 * 256:cl_ // 4 * 256 + 200, cl_ % 4 * 256:cl_ % 4 * 256 + 256]; FOLC[nm_] = (c_[..., :3][c_[..., 3] > .5] ** 2.2).mean(0)
cand = np.argwhere((H > .7) & (H < 6.5) & (CORE < .05) & (SD > 1.5) & (SLOPE < .8) & (SITE_D > -.4) & (ROAD < .25) & (soilm < .2)); R.shuffle(cand)
thick = noise(6, 81, 3); nt = {}
WATER = POOL & (H > .02)
for i, j in cand[:140000]:
    x, z = X[i, j], Z[i, j]
    m, st, f, sn = MARSH[i, j], STEPPE[i, j], FOREST[i, j], SNOW[i, j]
    if WALL[i, j] > .45 or (sn > .4 and R.random() > .10): continue
    p = .12 + .25 * (st > .5) + .75 * ss(.45, .7, thick[i, j]) + .25 * np.exp(-((DR[i, j] - 2.7) / .5) ** 2)
    if WATER[i, j]:
        if H[i, j] < .56: continue
    if R.random() > p: continue
    gc = GC[i, j] * R.uniform(1.10, 1.55)
    g = "tuft"; s = R.uniform(.55, .95); col = None
    if m > .5: g = "tall" if R.random() < .35 else "tuft"; s *= 1.05
    elif st > .5: g = "tall" if R.random() < .7 else "tuft"; gc = gc * [1.04, 1.0, .84]
    elif sn > .4: g = "tall"; col = np.array([1.1, 1.0, .82]); s *= .8
    elif WOOD[i, j] > .5: g = "fern" if R.random() < .5 else "tuft"; gc = np.maximum(gc * (.95 if g == "fern" else 1.3), [.032, .052, .014])      # (paler, and the ferns under the trees shone)
    elif R.random() < .10 * ss(.5, .7, n25[i, j]) + .02: g = "flower" if n70[i, j] > .5 else "flower2"; col = np.array([.95, .97, .62]) * 1.0
    if col is None: col = np.clip(gc / FOLC[g], .05, 2.6)
    if nt.get(g, 0) > {"tuft": 21000, "tall": 13000, "fern": 3500}.get(g, 3600): continue
    put(g, x, z, s, col=col, y=hat(x, z) - .03, cust=(float(np.clip(AO[i, j], .4, 1)), 0, 0, 0)); nt[g] = nt.get(g, 0) + 1
# reeds and lilies round the pools, reeds on the river banks
rim = np.argwhere(((np.abs(poolm - .015) < .05) & (SD > 7) & (MARSH > .3) & (DR > 2.6) & (SITE_D > .5)) | ((np.abs(SD - .2) < .9) & (DRIV < 9) & (SD > -1) & (DR > 3))); R.shuffle(rim); k = 0; reedn = noise(9, 91, 2)
for i, j in rim:
    if k > 2600: break
    if reedn[i, j] < .36 or R.random() > .55: continue
    x, z = X[i, j], Z[i, j]; put("reed", x, z, R.uniform(.50, .85), col=np.array([.62, .80, .40]) * R.uniform(.85, 1.15), y=max(hat(x, z), 0 if DRIV[i, j] < 9 and MARSH[i, j] < .3 else .5) - .05); k += 1
wat = np.argwhere((poolm > .05) & (SD > 7)); R.shuffle(wat); k = 0
for i, j in wat:
    if k > 420: break
    if reedn[i, j] < .4: continue
    x, z = X[i, j], Z[i, j]; put("lily", x, z, R.uniform(.5, .9), col=np.array([.62, .8, .42]) * R.uniform(.85, 1.1), y=MARSH_POOL + .005); k += 1
print("cover", nt)

# --------------------------------------------------------------------------------------------------- write
print("write")
WAYS = []
for r_ in roads:   # even steps along each road, with the drawn ground's height
    d_ = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(r_, axis=0).T))]); L_ = float(d_[-1])
    if L_ < 14 or np.hypot(*r_[0]) < 28 and np.hypot(*r_[-1]) < 28: continue
    t_ = np.linspace(0, L_, 64); px_, pz_ = np.interp(t_, d_, r_[:, 0]), np.interp(t_, d_, r_[:, 1]); WAYS.append({"len": round(L_, 2), "pts": [[round(float(a), 2), round(max(hat(a, b), .1), 2), round(float(b), 2)] for a, b in zip(px_, pz_)]})
import pack_common as PC
open(OUT + "/heights.bin", "wb").write(HV.astype(np.float32).tobytes())
PC.write(OUT, "world", inst, props, K, {"tree": 64.0, "rock": 96.0, "cover": 40.0, "crop": 64.0, "lily": 64.0, "bush": 64.0}, 48.0, kits=(K.KIT_FOL, K.KIT_ROCK, K.KIT_PROP),
         whole=(("oak0", .62), ("pine0", .62), ("peak0", 1), ("peak1", 1), ("slab", 1), ("cliff0", 1)), extra={"version": D["version"], "mills": [[x, hat(x, z), z] for x, z in MILLS], "boats": BOATS, "ways": WAYS, "herds": HERDS})
# a picture of the land for a quick look
pic = GC * AO[..., None] * (.45 + .55 * SUN[..., None]); pic = np.where(land[..., None], pic, [.03, .14, .22]); road = trod[..., None]; pic = pic * (1 - road) + MEAN[8] * tint * road * AO[..., None] * (.5 + .5 * SUN[..., None])
Image.fromarray((np.clip(pic * 1.5, 0, 1) ** (1 / 2.2) * 255).astype("u1")).save(OUT + "/land.png")
