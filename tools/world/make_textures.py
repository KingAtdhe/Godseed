"""Paints the textures of the world's own kit (no generator): the foliage atlas (4 x 4 cells of 256 px, alpha), the prop
texture array (16 tiles of 512 px, sources: art/textures) and the ground array rebuilt with heights in its alpha.
  python tools/world/make_textures.py <project> [foliage] [props] [ground]"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as ni

ROOT = sys.argv[1]; WHAT = sys.argv[2:] or ["foliage", "props", "ground", "ripple"]
OUT = ROOT + "/art/world/nature/"; os.makedirs(OUT, exist_ok=True)
S = 4; C = 256


def mix(a, b, t): return tuple(int(x + (y - x) * t) for x, y in zip(a, b))


class Cell:
    """A 256 px cell painted at 4x. Coordinates 0..1, y down."""
    def __init__(self): self.im = Image.new("RGBA", (C * S, C * S), (0, 0, 0, 0)); self.d = ImageDraw.Draw(self.im)

    def leaf(self, x, y, a, L, w, col, tip=None, rib=None, curl=0.0):
        """A pointed leaf from (x, y) in direction a, shaded from foot to tip and lighter on one side."""
        k = C * S; n = 7; tip = tip or mix(col, (255, 255, 255), .15)
        ts = np.linspace(0, 1, n)
        aa = a + curl * ts
        cx = x + np.concatenate([[0], np.cumsum(np.cos(aa[1:]))]) * L / (n - 1)
        cy = y + np.concatenate([[0], np.cumsum(np.sin(aa[1:]))]) * L / (n - 1)
        ww = w * np.sin(np.pi * np.clip(ts * .92 + .06, 0, 1)) ** .8
        nx, ny = -np.sin(aa), np.cos(aa)
        for i in range(n - 1):
            c = mix(col, tip, ts[i])
            for s, m in ((1, 1.0), (-1, .84)):
                p = [(cx[i], cy[i]), (cx[i + 1], cy[i + 1]), (cx[i + 1] + s * nx[i + 1] * ww[i + 1], cy[i + 1] + s * ny[i + 1] * ww[i + 1]),
                     (cx[i] + s * nx[i] * ww[i], cy[i] + s * ny[i] * ww[i])]
                self.d.polygon([(u * k, v * k) for u, v in p], fill=tuple(int(q * m) for q in c) + (255,))
        if rib: self.d.line([(cx[i] * k, cy[i] * k) for i in range(n)], fill=rib + (255,), width=max(1, int(w * k * .12)))

    def blade(self, x, y, a, L, w, col, tip, bend=0.0):
        """A grass blade: wide at the foot, bending over."""
        k = C * S; n = 8; ts = np.linspace(0, 1, n); aa = a + bend * ts ** 1.5
        cx = x + np.concatenate([[0], np.cumsum(np.cos(aa[1:]))]) * L / (n - 1)
        cy = y + np.concatenate([[0], np.cumsum(np.sin(aa[1:]))]) * L / (n - 1)
        ww = w * (1 - ts ** 1.6)
        nx, ny = -np.sin(aa), np.cos(aa)
        for i in range(n - 1):
            c = mix(col, tip, ts[i] ** .8)
            for s, m in ((1, 1.0), (-1, .86)):
                p = [(cx[i], cy[i]), (cx[i + 1], cy[i + 1]), (cx[i + 1] + s * nx[i + 1] * ww[i + 1], cy[i + 1] + s * ny[i + 1] * ww[i + 1]),
                     (cx[i] + s * nx[i] * ww[i], cy[i] + s * ny[i] * ww[i])]
                self.d.polygon([(u * k, v * k) for u, v in p], fill=tuple(int(q * m) for q in c) + (255,))
        return cx[-1], cy[-1], aa[-1]

    def dot(self, x, y, r, col):
        k = C * S; self.d.ellipse([(x - r) * k, (y - r) * k, (x + r) * k, (y + r) * k], fill=col + (255,))

    def done(self):
        im = self.im.resize((C, C), Image.LANCZOS); a = np.asarray(im).astype(float)
        return bleed(a)


def bleed(a):
    """Carry the colours out into the clear part, so mip levels show no dark rim."""
    al = a[..., 3] / 255; rgb = a[..., :3]
    solid = al > .5
    if solid.all() or not solid.any(): return a
    ix = ni.distance_transform_edt(~solid, return_distances=False, return_indices=True)
    f = rgb[ix[0], ix[1]]
    out = a.copy(); out[..., :3] = np.where(solid[..., None], rgb, f)
    return out


# the foliage colours are near grey-green: the instance colour (ground, biome) does the rest
LO, MI, HI = (74, 92, 66), (150, 172, 118), (236, 242, 178)


def clump(rng, n, L, w, rad=.40, wide=1.0, lo=(38, 58, 44), mi=(116, 146, 92), hi=(238, 246, 170), lobes=5):
    """A bough of a crown: a round mass of leaves lit from above-left, near black under it, its rim cut in soft lobes. The mass is filled
    first, so no sky shows through its middle."""
    c = Cell(); k = C * S; ph = rng.random() * 6
    rim = lambda a: rad * (1 + .11 * np.abs(np.sin(a * lobes / 2 + ph)) - .05 + .03 * np.sin(a * 9 + ph))
    for q in range(26, 0, -1):   # the body: rings from dark rim to lit heart, the light's side offset
        f = q / 26; pts = [(.5 + np.cos(a) * rim(a) * wide * f * .93 - .10 * (1 - f) * rad, .5 + np.sin(a) * rim(a) * f * .93 - .20 * (1 - f) * rad) for a in np.linspace(0, 6.283, 60)]
        c.d.polygon([(x * k, y * k) for x, y in pts], fill=mix(lo, mi, (1 - f) * .8) + (255,))
    for i in range(n):
        t = i / n; a = rng.random() * 6.283; r = np.sqrt(rng.random()) * rim(a) * (1.0 if t < .6 else .92); x, y = .5 + np.cos(a) * r * wide, .5 + np.sin(a) * r; ny, nx = (y - .5) / rad, (x - .5) / rad
        l = np.clip(.44 - ny * .60 - nx * .26 + .10 * np.sin(a * lobes + ph) + rng.normal() * .06, 0, 1); v = np.clip(l * (.55 + .55 * t), 0, 1); col = mix(lo, mi, v * 2) if v < .5 else mix(mi, hi, v * 2 - 1)
        out = np.arctan2(y - .5 + .10, x - .5) + rng.normal() * .55; ll = L * rng.uniform(.8, 1.2) * (1.12 - .35 * t); c.leaf(x - np.cos(out) * ll * .45, y - np.sin(out) * ll * .45, out, ll, w * rng.uniform(.85, 1.2) * ll / L, col, mix(col, hi, .20 * v), curl=rng.normal() * .4)
    return c


def bough(rng):
    """A conifer bough seen from above: stem down the middle (foot at the bottom), needles in drooping fans, lighter tips."""
    c = Cell()
    for lay in range(3):
        for i in range(34):
            t = i / 33.
            y = .97 - t * .80
            half = (.40 * (1 - t) ** .75 + .05) * (1 + .22 * np.sin(i * 1.9 + lay))
            for s in (-1, 1):
                a = -np.pi / 2 + s * (1.15 - .35 * t) + rng.normal() * .1
                L = half * rng.uniform(.8, 1.08) * (1 - lay * .17)
                v = np.clip(.10 + lay * .26 + t * .16 + (.12 if s < 0 else 0) + rng.normal() * .05, 0, 1)
                col = mix((52, 78, 62), (138, 166, 118), min(1, v * 1.5)); tip = mix(col, (226, 238, 176), .30 + .22 * lay)
                c.leaf(.5, y, a, L, .026 * (1.35 - .25 * lay), col, tip, curl=s * -.35)
    c.leaf(.5, .22, -np.pi / 2, .18, .035, (150, 176, 122), (232, 240, 180))
    return c


def tuft(rng, n, h, w, lo, hi, spread=.55, bend=.9, ears=None):
    c = Cell()
    order = sorted(range(n), key=lambda i: rng.random())
    for q, i in enumerate(order):
        t = i / (n - 1) * 2 - 1; back = q / n
        L = h * rng.uniform(.62, 1.05) * (1 - .3 * abs(t)) * (1.05 - .25 * back)
        a = -np.pi / 2 + t * spread + rng.normal() * .06
        k = .55 + .45 * back
        ex, ey, ea = c.blade(.5 + t * .2 + rng.normal() * .02, .985, a, L, w * rng.uniform(.8, 1.2), mix((0, 0, 0), lo, k), mix(lo, hi, .35 + .65 * back), t * bend * rng.uniform(.4, 1.1))
        if ears and rng.random() < ears[0]: ears[1](c, ex, ey, ea, rng, back)
    return c


def ear_wheat(c, x, y, a, rng, k):
    col = mix((170, 128, 52), (250, 218, 126), k)
    for i in range(7):
        for s in (-1, 1):
            c.leaf(x - np.cos(a) * .016 * i, y - np.sin(a) * .016 * i, a + s * .5, .045, .011, col, mix(col, (255, 246, 190), .5))


def ear_reed(c, x, y, a, rng, k):
    c.leaf(x - np.cos(a) * .15, y - np.sin(a) * .15, a, .15, .019, mix((70, 44, 26), (128, 84, 46), k), (148, 100, 58))


def flowers(rng, cols):
    c = tuft(rng, 16, .42, .016, (92, 116, 66), (178, 200, 116), .8, .8)
    for i in range(15):
        x, y = .5 + rng.normal() * .19, .60 + rng.normal() * .11; x = np.clip(x, .1, .9)
        c.blade(.5 + (x - .5) * .5, .98, np.arctan2(y - .98, (x - .5) * .5), np.hypot(.98 - y, (x - .5) * .5), .008, (84, 108, 60), (140, 164, 90))
        col = cols[i % len(cols)]
        for p in range(5):
            a = p * 2 * np.pi / 5 + i
            c.leaf(x, y, a, .042, .019, mix(col, (90, 60, 60), .18), col)
        c.dot(x, y, .011, (246, 206, 92))
    return c


def fern(rng):
    c = Cell()
    for f in range(11):
        t = f / 10 * 2 - 1; a = -np.pi / 2 + t * 1.25; k = .45 + .55 * (1 - abs(((f * 7) % 11) / 10 - .5))
        L = .62 * (1 - .25 * abs(t)); n = 15; x, y = .5 + t * .05, .96
        for i in range(n):
            q = i / n; aa = a + t * .9 * q
            x += np.cos(aa) * L / n; y += np.sin(aa) * L / n
            col = mix((56, 78, 50), (158, 184, 108), k * (.5 + .5 * q))
            for s in (-1, 1): c.leaf(x, y, aa + s * 1.1, .13 * (1 - q) + .02, .017, col, mix(col, HI, .3))
    return c


def lily(rng):
    c = Cell()
    for (x, y, r, a) in [(.32, .34, .21, .6), (.70, .30, .16, 2.2), (.62, .68, .23, 4.0), (.24, .74, .14, 5.0), (.88, .57, .09, 1.0), (.47, .10, .08, 3.0)]:
        k = C * S; col = mix((92, 124, 66), (150, 178, 96), rng.random())
        for q, m in ((1.0, .62), (.93, 1.0)):
            c.d.pieslice([(x - r * q) * k, (y - r * q) * k, (x + r * q) * k, (y + r * q) * k], np.degrees(a) + 14, np.degrees(a) + 346, fill=tuple(int(v * m) for v in col) + (255,))
        for i in range(9):
            b = a + .35 + i * 5.6 / 8; c.d.line([(x * k, y * k), ((x + np.cos(b) * r * .82) * k, (y + np.sin(b) * r * .82) * k)], fill=mix(col, (220, 232, 160), .35) + (255,), width=5)
    for x, y in ((.70, .30), (.27, .30)):
        for lay, (L, w, col) in enumerate([(.085, .026, (236, 176, 196)), (.06, .022, (252, 224, 232))]):
            for p in range(8): c.leaf(x, y, p * np.pi / 4 + lay * .4, L, w, col, (255, 246, 250))
        c.dot(x, y, .016, (250, 206, 84))
    return c


def crop(rng):
    """A cabbage-like head from above."""
    c = Cell()
    for lay in range(4):
        n = 9 - lay
        for i in range(n):
            a = i * 2 * np.pi / n + lay * .5; L = .44 - lay * .095
            col = mix((70, 104, 66), (196, 218, 150), lay / 3 * .8 + .1)
            c.leaf(.5, .5, a, L, .125 - lay * .022, col, mix(col, (238, 246, 200), .35), rib=mix(col, (236, 244, 206), .6))
    return c


def twigs(rng):
    c = Cell()
    def br(x, y, a, L, w, d):
        if d == 0 or L < .03: return
        k = C * S; x1, y1 = x + np.cos(a) * L, y + np.sin(a) * L
        c.d.line([(x * k, y * k), (x1 * k, y1 * k)], fill=mix((66, 54, 48), (150, 130, 112), rng.random() * .7) + (255,), width=max(3, int(w * k)))
        for s in (-1, 1, 0) if d > 2 else (-1, 1): br(x1, y1, a + s * rng.uniform(.3, .75), L * rng.uniform(.6, .82), w * .66, d - 1)
    for t in (-.7, -.25, .2, .65): br(.5 + t * .08, .98, -np.pi / 2 + t, .25, .022, 5)
    return c


def foliage():
    r = np.random.default_rng
    cells = [clump(r(1), 330, .135, .046, rad=.375), clump(r(2), 300, .145, .050, rad=.365, wide=1.05, lobes=7), bough(r(3)), clump(r(4), 460, .095, .034, rad=.385, lobes=7),
             tuft(r(5), 34, .72, .017, (86, 104, 56), (226, 236, 156)), tuft(r(6), 40, .92, .011, (108, 98, 62), (250, 232, 172), .42, .75),
             tuft(r(7), 24, .95, .013, (84, 98, 56), (208, 214, 130), .30, .55, (.55, ear_reed)), tuft(r(8), 34, .84, .009, (150, 112, 50), (240, 206, 110), .22, .5, (1, ear_wheat)),
             flowers(r(9), [(246, 244, 232), (250, 214, 96)]), fern(r(10)), lily(r(11)), crop(r(12)),
             flowers(r(13), [(214, 92, 74), (160, 122, 214)]), twigs(r(14)), None, None]
    A = np.zeros((C * 4, C * 4, 4))
    for i, c in enumerate(cells):
        y, x = i // 4 * C, i % 4 * C
        if c is not None: A[y:y + C, x:x + C] = c.done()
    bark = Image.open(ROOT + "/art/textures/T_Bark.png").convert("RGB").resize((C, C), Image.LANCZOS)
    for i in (14, 15):
        y, x = i // 4 * C, i % 4 * C
        b = np.asarray(bark).astype(float) * (1.25 if i == 14 else 1.0)
        if i == 15: b = b.mean(2, keepdims=True) * [1.25, 1.2, 1.15]   # dead, silvered wood
        A[y:y + C, x:x + C, :3] = np.clip(b, 0, 255); A[y:y + C, x:x + C, 3] = 255
    Image.fromarray(np.clip(A, 0, 255).astype("u1")).save(OUT + "T_Foliage.png")


# ------------------------------------------------------------------------------------------------------- props
def fbm(n, seed, base=4, octs=5, gain=.5):
    """Tiling noise, 0..1."""
    r = np.random.default_rng(seed); out = np.zeros((n, n)); amp = 1.0; tot = 0
    for o in range(octs):
        f = base * 2 ** o
        if f > n: break
        g = r.random((f, f)); g = np.pad(g, 3, mode="wrap")
        z = ni.zoom(g, n / f, order=3, mode="nearest")
        k = int(round(3 * n / f)); z = z[k:k + n, k:k + n]
        out += z * amp; tot += amp; amp *= gain
    out /= tot
    return np.clip((out - out.mean()) / (out.std() * 5) + .5, 0, 1)


def tex(name, n=512): return np.asarray(Image.open(f"{ROOT}/art/textures/{name}.png").convert("RGB").resize((n, n), Image.LANCZOS)).astype(float)


def strokes(n, seed, count, L, w, ang, cols, jit=.15):
    """Tiling straw: short painted strokes, dark ones first."""
    r = np.random.default_rng(seed); k = 2; im = Image.new("RGB", (n * k, n * k), cols[0]); d = ImageDraw.Draw(im)
    for i in range(count):
        x, y = r.random(2) * n * k; a = ang + r.normal() * jit; l = L * r.uniform(.6, 1.2) * k
        t = np.clip(i / count + r.normal() * .16, 0, 1); q = t * (len(cols) - 1); j = min(int(q), len(cols) - 2)
        c = mix(cols[j], cols[j + 1], q - j)
        for ox in (-n * k, 0, n * k):
            for oy in (-n * k, 0, n * k):
                p = (x + ox, y + oy, x + ox + np.cos(a) * l, y + oy + np.sin(a) * l)
                if max(p[0], p[2]) < 0 or min(p[0], p[2]) > n * k or max(p[1], p[3]) < 0 or min(p[1], p[3]) > n * k: continue
                d.line(p, fill=c, width=int(w * k))
    return np.asarray(im.resize((n, n), Image.LANCZOS)).astype(float)


def thatch(n=512):
    a = strokes(n, 4, 5200, 60, 2.4, np.pi / 2, [(74, 54, 30), (150, 116, 62), (206, 170, 98), (240, 212, 142)], .10)
    y = np.arange(n) / n; rows = 4
    f = (y * rows) % 1.0
    xx = np.arange(n); wav = np.stack([np.roll(f, int(5 * np.sin(q * 2 * np.pi / 64) + 4 * np.sin(q * 2 * np.pi / 170.67))) for q in xx], 1)
    sh = np.where(wav < .1, .52 + wav * 3.5, .87 + .26 * wav)   # each course casts a shade on the next
    return a * sh[..., None]


def plaster(n=512):
    a = fbm(n, 5, 4, 6); b = fbm(n, 6, 24, 4); c = np.array([232, 217, 186.])[None, None] * (.86 + .2 * a + .10 * (b - .5))[..., None]
    crack = np.abs(fbm(n, 9, 5, 4) - .5) < .0045
    c = np.where(ni.gaussian_filter(crack.astype(float), .8)[..., None] > .35, c * .8, c)
    pit = b > .78; c = np.where(pit[..., None], c * .93, c)
    return c


def window(n=512):
    im = Image.new("RGB", (n, n), (70, 48, 32)); d = ImageDraw.Draw(im)
    pl = Image.fromarray(np.clip(tex("T_WoodPlanks", n) * .62, 0, 255).astype("u1")); im.paste(pl)
    m = 54; d.rectangle([m, m, n - m, n - m], fill=(38, 34, 40))
    for i in range(5):
        for j in range(6):
            w = (n - 2 * m) / 5; h = (n - 2 * m) / 6; x, y = m + i * w, m + j * h
            t = ((i * 7 + j * 3) % 5) / 5
            d.rectangle([x + 4, y + 4, x + w - 4, y + h - 4], fill=mix((66, 82, 104), (236, 176, 92), .35 + .5 * t if j > 1 else .1 + .3 * t))
            d.polygon([(x + 6, y + 6), (x + w * .55, y + 6), (x + 6, y + h * .6)], fill=mix((120, 142, 160), (252, 214, 140), .4 + .3 * t))
    d.rectangle([n / 2 - 11, m, n / 2 + 11, n - m], fill=(98, 68, 44))
    d.rectangle([m, n / 2 - 10, n - m, n / 2 + 10], fill=(98, 68, 44))
    for q in (m - 6, n - m + 6): d.line([(q, m), (q, n - m)], fill=(142, 104, 68), width=8); d.line([(m, q), (n - m, q)], fill=(142, 104, 68), width=8)
    return np.asarray(im).astype(float)


def door(n=512):
    a = tex("T_WoodPlanks", n) * [.78, .66, .56]; im = Image.fromarray(np.clip(a, 0, 255).astype("u1")); d = ImageDraw.Draw(im)
    for y in (90, 400):
        d.rectangle([20, y, n - 60, y + 34], fill=(48, 46, 52)); d.line([(20, y), (n - 60, y)], fill=(112, 110, 118), width=5)
        for x in range(50, n - 80, 72): d.ellipse([x, y + 9, x + 16, y + 25], fill=(150, 146, 150))
    d.ellipse([n - 110, 240, n - 64, 286], outline=(196, 160, 78), width=9)
    d.rectangle([0, 0, n - 1, 16], fill=(40, 28, 20)); d.rectangle([0, 0, 14, n], fill=(52, 36, 26)); d.rectangle([n - 15, 0, n, n], fill=(52, 36, 26))
    return np.asarray(im).astype(float)


def norm_lum(a, target):
    """Same mean brightness and colour for every tile: the vertex colour then sets the paint."""
    m = a.reshape(-1, 3).mean(0); return np.clip(a * (np.array(target) / m), 0, 255)


def whole_rows(a, axis=0, n=512):
    """Crops a tile to a whole number of its courses, so they meet at the seam."""
    l = (a @ [.3, .59, .11]).mean(1 - axis); l = l - l.mean(); best = max(range(90, 256), key=lambda q: np.corrcoef(l[q:], l[:-q])[0, 1])
    k = len(l) // best; m = k * best; a = a[:m] if axis == 0 else a[:, :m]
    return np.asarray(Image.fromarray(np.clip(a, 0, 255).astype("u1")).resize((n, n), Image.LANCZOS)).astype(float)


def rnd_cells(n, pts, seed=0):
    """Tiling Worley cells: (index of the nearest seed, distance to the border between the two nearest)."""
    y, x = np.mgrid[0:n, 0:n] / n; d = np.full((2, n, n), 9.); idx = np.zeros((n, n), int)
    for k, q in enumerate(pts):
        e = np.hypot((x - q[0] + .5) % 1 - .5, (y - q[1] + .5) % 1 - .5); new = e < d[0]; idx = np.where(new, k, idx)
        d[1] = np.where(new, d[0], np.minimum(d[1], e)); d[0] = np.minimum(d[0], e)
    return idx, d[1] - d[0]


def lit(col, h, st=5.0, ao=.35, hi=(255, 246, 224)):
    """Paints a height field: light from above left on its slopes, dark in its low places, a bright worn edge."""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * st; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * st
    l = np.clip(gx * .55 + gy * .8, -1, 1); lo = ni.gaussian_filter(h, 7, mode="wrap"); cav = np.clip((lo - h) * 1.6, 0, 1); edge = np.clip((h - lo) * 1.5, 0, 1)
    a = col * (1 - ao * cav)[..., None] * (1 + .34 * np.clip(l, -1, 0) + .18 * np.clip(l, 0, 1))[..., None]
    k = (np.clip(l, 0, 1) * .40 + edge * .16)[..., None]; return np.clip(a * (1 - k) + np.array(hi, float) * k, 0, 255)


def bricks(n, rows, per, seed, joint=.035, round_=.03, jit=.22):
    """Tiling courses of blocks. -> height, index, one random number per block."""
    r = np.random.default_rng(seed); H = np.zeros((n, n)); ID = np.zeros((n, n), int); y, x = np.mgrid[0:n, 0:n] / n; nid = 0; RND = []
    for q in range(rows):
        w = r.uniform(1 - jit, 1 + jit, per); e = np.concatenate([[0], np.cumsum(w / w.sum())]); off = r.random(); m = (y >= q / rows) & (y < (q + 1) / rows); xx = (x + off) % 1
        for k in range(per):
            c = m & (xx >= e[k]) & (xx < e[k + 1]); dx = np.minimum(xx - e[k], e[k + 1] - xx); dy = np.minimum(y * rows - q, q + 1 - y * rows) / rows
            d = np.minimum(dx, dy); d = np.where((dx < round_) & (dy < round_), round_ - np.hypot(round_ - dx, round_ - dy), d)
            H = np.where(c, np.clip((d - joint * .32) / (joint * .5), 0, 1), H); ID = np.where(c, nid, ID); RND.append(r.random()); nid += 1
    return H, ID, np.array(RND)


def marble(n=512):
    H, ID, q = bricks(n, 3, 2, 21, .016, .012, .12); v = fbm(n, 22, 3, 6); w = fbm(n, 23, 2, 5); vein = np.exp(-(np.abs(v - .5 + (w - .5) * .5) / .018) ** 1.2); vein2 = np.exp(-(np.abs(w - .43) / .010) ** 1.1)
    c = np.array([236, 226, 208.])[None, None] * (.93 + .10 * fbm(n, 24, 4, 4) + (q[ID] - .5) * .055)[..., None]; c = c * (1 - .20 * vein * (.4 + .6 * w))[..., None] + np.array([196, 160, 104.]) * (.10 * vein2)[..., None]
    h = ni.gaussian_filter(H, 1.0, mode="wrap") * .5; a = lit(c, h, 3.0, .45); return a, h


def slate(n=512, rows=4, per=6, seed=31, base=((66, 74, 92), (112, 120, 140)), butt=.0):
    """Flat roofing tiles, each course over the next; a broken corner here and there."""
    r = np.random.default_rng(seed); y, x = np.mgrid[0:n, 0:n] / n; f = (y * rows) % 1; R_ = (y * rows).astype(int); H = np.zeros((n, n)); C = np.zeros((n, n, 3))
    for q in range(rows):
        for k in range(per):
            xx = (x * per + .5 * (q % 2) - k) % per; c = (R_ == q) & (xx < 1); t = r.random(); drop = r.uniform(0, .10); cut = np.where((xx < .22) & (r.random() < .25), .10, 0); end = 1 - drop - cut * (1 - xx / .22)
            dx = np.minimum(xx, 1 - xx); face = np.clip(dx / .05, 0, 1) * np.clip((end - f) / .05, 0, 1)
            H = np.where(c, face * (.35 + .55 * f) + (f > end) * .02, H); g = np.array(mix(base[0], base[1], t), float) * (.86 + .24 * f)[..., None]; g = np.where((f > end)[..., None], g * .42, g); C = np.where(c[..., None], g, C)
    C = C * (.86 + .28 * fbm(n, seed + 1, 5, 6))[..., None]; h = ni.gaussian_filter(H, .8, mode="wrap"); return lit(C, h, 3.4, .55, (214, 220, 232)), h


def shingle(n=512):
    r = np.random.default_rng(41); a, h = slate(n, 4, 7, 42, ((104, 74, 48), (176, 134, 88))); g = fbm(n, 43, 4, 3); y, x = np.mgrid[0:n, 0:n] / n; st = ni.gaussian_filter1d(r.random((n, n)), 26, 0, mode="wrap"); st = (st - st.mean()) / st.std()
    return np.clip(a * (1 + .09 * st)[..., None], 0, 255), h


def gold(n=512):
    H, ID, q = bricks(n, 2, 2, 51, .010, .008, .02); b = fbm(n, 52, 3, 5); c = np.array([222, 168, 66.])[None, None] * (.80 + .36 * b)[..., None]; h = ni.gaussian_filter(H, 1.2, mode="wrap") * .5 + .10 * fbm(n, 53, 10, 4); return lit(c, h, 3.2, .5, (255, 240, 176)), h


def ashlar(n=512):
    H, ID, q = bricks(n, 4, 3, 61, .030, .022, .26); k = fbm(n, 62, 8, 5); c = np.stack([np.interp(q[ID], [0, .5, 1], v) for v in ((168, 190, 206), (154, 172, 184), (134, 148, 154))], 2) * (.90 + .20 * k)[..., None]
    h = ni.gaussian_filter(H, 1.6, mode="wrap") * (.8 + .2 * q[ID]) + .10 * k; a = lit(c, h, 3.4, .7); m = ni.gaussian_filter(H, 1, mode="wrap")[..., None]; return a * (.52 + .48 * m), h


def iron(n=512):
    H, ID, q = bricks(n, 2, 2, 71, .014, .02, .05); y, x = np.mgrid[0:n, 0:n] / n; h = ni.gaussian_filter(H, 1, mode="wrap") * .5 + .16 * fbm(n, 72, 14, 3)
    for a in (.06, .44, .56, .94):
        for b in (.06, .28, .5, .72, .94): h = np.maximum(h, .95 * np.clip(1 - (np.hypot(x - b, y - a) / .022) ** 2, 0, 1) ** .5)
    c = np.array([92, 94, 104.])[None, None] * (.84 + .30 * fbm(n, 73, 4, 5))[..., None]; rust = ss_(.60, .80, fbm(n, 74, 5, 5))[..., None]; return lit(c * (1 - rust * .35) + np.array([134, 78, 46.]) * rust * .35, h, 4, .6, (206, 214, 228)), h


def ss_(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def flag(n=512):
    """Paving of big fitted slabs."""
    r = np.random.default_rng(81); pts = [((i + .5 * (j % 2) + r.uniform(-.22, .22)) / 4, (j + .5 + r.uniform(-.22, .22)) / 4) for j in range(4) for i in range(4)]; i, d = rnd_cells(n, pts); q = r.random(16)
    H = np.clip((d - .008) / .022, 0, 1); k = fbm(n, 82, 7, 5); c = np.stack([np.interp(q[i], [0, .5, 1], v) for v in ((178, 196, 208), (164, 180, 190), (144, 156, 164))], 2) * (.90 + .20 * k)[..., None]
    h = ni.gaussian_filter(H, 1.6, mode="wrap") * (.85 + .15 * q[i]) + .08 * k; m = ni.gaussian_filter(H, 1, mode="wrap")[..., None]; g = np.array([104, 96, 74.]) * (.7 + .5 * k)[..., None]; a = lit(c, h, 3.2, .6); return a * m + g * (1 - m), h


def magma(n=512):
    """Black crust over fire: the cracks glow (the shader lights what is bright and red)."""
    r = np.random.default_rng(91); pts = r.random((26, 2)); i, d = rnd_cells(n, pts); d = d + .025 * (fbm(n, 92, 12, 4) - .5); k = fbm(n, 93, 6, 5); hot = 1 - ss_(.0, .022, d); hot2 = 1 - ss_(.01, .09, d)
    c = np.array([52, 42, 42.])[None, None] * (.7 + .6 * k)[..., None]; h = ni.gaussian_filter(np.clip(d / .06, 0, 1), 1, mode="wrap"); a = lit(c, h, 3, .5, (150, 120, 110)); a = a + np.array([190, 40, 4.]) * (hot2 * .55)[..., None]; return np.clip(a * (1 - hot[..., None]) + np.array([255, 176, 58.]) * hot[..., None], 0, 255), h


def lancet(n=512):
    """A tall pointed window: stone frame, tracery, coloured panes."""
    y, x = np.mgrid[0:n, 0:n] / n; r = np.random.default_rng(95); u = x - .5
    def arch(w, top, bot): c = top + w * 1.55; R = w * 2.0; ins = (np.hypot(u - w, (y - c)) < R) & (np.hypot(u + w, (y - c)) < R) & (y < c) | (np.abs(u) < w) & (y >= c); return ins & (y < bot)
    out, inn = arch(.46, .02, .99), arch(.36, .10, .93); a = np.array([196, 188, 172.])[None, None] * (.86 + .24 * fbm(n, 96, 8, 5))[..., None]; H = np.where(out & ~inn, .9, .55)
    pi, pd = rnd_cells(n, r.random((70, 2))); pal = np.array([(255, 196, 92), (240, 150, 62), (92, 132, 190), (255, 224, 150), (200, 82, 60), (120, 170, 190)], float); g = pal[r.integers(6, size=70)][pi] * (.74 + .4 * (1 - y))[..., None]; g = np.where((pd < .010)[..., None], 34., g)
    bar = (np.abs(u) < .014) | (np.abs((y * 5) % 1 - .5) > .485) & (y > .35); g = np.where(bar[..., None], 50., g); a = np.where(inn[..., None], g, a); H = np.where(inn, np.where(bar, .45, .2), H); h = ni.gaussian_filter(H, 1.4); return lit(a, h, 3, .4), h


def basalt(n=512):
    H, ID, q = bricks(n, 4, 3, 101, .030, .020, .3); k = fbm(n, 102, 8, 5); c = np.stack([np.interp(q[ID], [0, .5, 1], v) for v in ((62, 78, 92), (56, 68, 82), (62, 72, 88))], 2) * (.86 + .30 * k)[..., None]; h = ni.gaussian_filter(H, 1.6, mode="wrap") + .14 * k; a = lit(c, h, 3.4, .7, (176, 170, 190)); m = ni.gaussian_filter(H, 1, mode="wrap")[..., None]; return a * (.42 + .58 * m), h


def copper(n=512):
    a, h = slate(n, 5, 8, 111, ((38, 122, 128), (84, 178, 172))); p = ss_(.55, .8, fbm(n, 112, 5, 5))[..., None]; return a * (1 - p * .4) + np.array([150, 200, 176.]) * p * .4, h


def frieze(n=512):
    """A gilt running pattern on a dark ground: one band in the middle rows, mouldings above and below."""
    y, x = np.mgrid[0:n, 0:n] / n; u = (x * 4) % 1; v = (y * 1); H = np.zeros((n, n))
    band = (np.abs(v - .5) < .30); q = np.abs(u - .5) * 1.7 + np.abs((v - .5) / .30) * .9; H = np.where(band & (np.abs(q - .80) < .085), 1., H); H = np.where(band & (q < .34), 1., H)
    dot = np.hypot((u + .5) % 1 - .5, (v - .5) / 1.0 * 1.0) < .07; H = np.where(band & dot, 1., H)
    for c, w in ((.12, .045), (.88, .045)): H = np.maximum(H, np.clip(1.2 - (np.abs(v - c) / w) ** 2, 0, 1))
    for c in (.02, .98): H = np.maximum(H, (np.abs(v - c) < .03) * .8)
    h = ni.gaussian_filter(H, 2.0, mode="wrap"); m = np.clip(h * 1.6 - .2, 0, 1)[..., None]; g = np.array([226, 172, 72.]) * (.86 + .25 * fbm(n, 121, 6, 4))[..., None]; d = np.array([112, 40, 34.]) * (.8 + .35 * fbm(n, 122, 6, 4))[..., None]; return lit(d * (1 - m) + g * m, h, 4, .5, (255, 240, 180)), h


NEW = [marble, slate, gold, ashlar, iron, shingle, flag, magma, lancet, basalt, copper, frieze]     # slices 16..27, meshkit.SL has their names


def props():
    t = tex("T_Timber"); beam = np.asarray(Image.fromarray(t[130:382, 160:356].astype("u1")).resize((512, 512), Image.LANCZOS)).astype(float)
    pl = tex("T_WoodPlanks")
    bm = np.rot90(np.asarray(Image.fromarray(t[132:252, 166:350].astype("u1")).resize((512, 512), Image.LANCZOS)).astype(float))
    bm = (bm + bm[::-1]) / 2 * .4 + bm * .6
    logend = np.asarray(Image.fromarray(t[0:114, 0:150].astype("u1")).crop((8, 4, 142, 112)).resize((512, 512), Image.LANCZOS)).astype(float)
    hay = strokes(512, 8, 5200, 46, 2.6, .5, [(104, 78, 34), (190, 150, 70), (232, 196, 108), (250, 226, 156)], 1.1)
    moss = ni.gaussian_filter(tex("T_Grass"), (1, 1, 0))
    L = [norm_lum(pl, (150, 112, 78)), norm_lum(bm, (134, 98, 70)), tex("T_Bark") * 1.25, norm_lum(tex("T_StoneWall"), (166, 162, 156)),
         norm_lum(whole_rows(tex("T_RoofTiles")), (168, 86, 60)), thatch(), plaster(), norm_lum(tex("T_Cloth"), (215, 208, 198)), hay, norm_lum(logend, (190, 146, 96)),
         norm_lum(tex("T_Cobblestone"), (150, 146, 138)), norm_lum(tex("T_Rock"), (150, 146, 140)), window(), door(), norm_lum(tex("T_Soil"), (112, 80, 56)), moss]
    hs = []
    for x in L:   # the older tiles: their light and dark is their height
        l = np.clip(x, 0, 255) @ [.3, .59, .11]; l = l - ni.gaussian_filter(l, 34, mode="wrap"); hs.append(np.clip(l / 95 + .5, 0, 1))
    for f in NEW: a, h = f(); L.append(a); hs.append(h)
    A = np.concatenate([np.clip(x, 0, 255) for x in L], 0).astype("u1")
    Image.fromarray(A).save(OUT + "T_PropArray.png")
    N = []; m = 256; st = {7: 1.0, 8: 1.6, 12: 1.0, 13: 1.8, 15: 1.2, 5: 2.2}
    for i, h in enumerate(hs):
        h = np.asarray(Image.fromarray((ni.gaussian_filter(h, .8, mode="wrap") * 255).astype("f4")).resize((m, m), Image.BOX)) / 255; k = st.get(i, 2.6)
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k; v = np.dstack([-gx, gy, np.ones_like(h)]); v /= np.linalg.norm(v, axis=2, keepdims=True); N.append((v * .5 + .5) * 255)
    Image.fromarray(np.concatenate(N, 0).astype("u1")).save(OUT + "T_PropArray_N.png")


# ------------------------------------------------------------------------------------------------------- ground
def flat(a, keep=.35, s=70):
    """Takes the slow light and dark out of a tile: that is what shows as a grid from afar."""
    lo = np.stack([ni.gaussian_filter(a[..., i], s, mode="wrap") for i in range(3)], 2)
    return a - (lo - lo.reshape(-1, 3).mean(0)) * (1 - keep)


def grade(a, mean, sat=1.0, con=1.0):
    """Sets a tile's mean colour (its palette on the map), its saturation and contrast."""
    m = a.reshape(-1, 3).mean(0); d = (a - m); l = d @ [.3, .59, .11]
    d = l[..., None] + (d - l[..., None]) * sat
    return np.clip(np.array(mean) + d * con, 0, 255)


def height_of(a, inv=False):
    l = a @ [.3, .59, .11]; l = l - ni.gaussian_filter(l, 40, mode="wrap") + ni.gaussian_filter(l, 1.2, mode="wrap") * .4
    lo, hi = np.percentile(l, [2, 98]); h = np.clip((l - lo) / (hi - lo), 0, 1)
    return 1 - h if inv else h


def road_tile():
    """Trodden earth with pebbles, no ruts (those are painted along the road itself)."""
    r = np.random.default_rng(3); n = 512
    a = np.array([166, 138, 102.])[None, None] * (.84 + .32 * fbm(n, 31, 5, 6))[..., None] * (1 + .16 * (fbm(n, 32, 48, 3) - .5))[..., None]
    k = 2; im = Image.fromarray(np.clip(a, 0, 255).astype("u1")).resize((n * k, n * k), Image.BICUBIC); d = ImageDraw.Draw(im)
    for i in range(430):
        x, y = r.random(2) * n * k; s = r.gamma(2.0, 2.1) * k + 2
        base = mix((128, 106, 84), (206, 186, 158), r.random()); pts = [(np.cos(q) * s * r.uniform(.75, 1.1), np.sin(q) * s * .8 * r.uniform(.75, 1.1)) for q in np.linspace(0, 5.6, 7)]
        for ox in (-n * k, 0, n * k):
            for oy in (-n * k, 0, n * k):
                if not (-40 < x + ox < n * k + 40 and -40 < y + oy < n * k + 40): continue
                d.polygon([(x + ox + u + s * .25, y + oy + v + s * .35) for u, v in pts], fill=(98, 68, 44))
                d.polygon([(x + ox + u, y + oy + v) for u, v in pts], fill=base)
                d.polygon([(x + ox + u * .6 - s * .15, y + oy + v * .6 - s * .2) for u, v in pts], fill=mix(base, (244, 230, 204), .45))
    return np.asarray(im.resize((n, n), Image.LANCZOS)).astype(float)


def sand_tile():
    """Fine sand with soft wind ripples, a few pebbles and shells."""
    n = 512; w = fbm(n, 41, 3, 3); y = np.arange(n)[:, None] / n
    rip = np.sin((y * 14 + w * 5.0) * 2 * np.pi) * .5 + .5
    a = np.array([222, 192, 138.])[None, None] * (.90 + .09 * rip + .07 * (fbm(n, 42, 6, 6) - .5) * 2)[..., None]
    a = a * (1 + .07 * (np.random.default_rng(1).random((n, n)) - .5))[..., None]
    src = np.asarray(Image.open(ROOT + "/docs/reference/terrain/T_Ground_sand.png").convert("RGB")).astype(float)
    return a * .72 + flat(src) * .28


def ground():
    ref = lambda q: np.asarray(Image.open(f"{ROOT}/docs/reference/terrain/T_Ground_{q}.png").convert("RGB").resize((512, 512), Image.LANCZOS)).astype(float)
    T = lambda q: tex(q, 512)
    # palette after docs/reference/world_map_ref_v1.png: olive meadows, warm grey rock, tan earth
    grass = grade(flat(ref("grass") * .55 + T("T_Grass") * .45, .2), (98, 112, 50), .60, .85)
    forest = grade(flat(ref("forest"), .3), (74, 82, 44), .70, .80)
    marsh = grade(flat(ref("marsh"), .3), (84, 92, 56), .8, .95)
    steppe = grade(flat(ref("steppe"), .25), (170, 146, 86), .70, .85)
    snow = grade(flat(ref("snow"), .3), (188, 200, 222), .85, 1.0)
    rock = grade(flat(T("T_Rock") * .8 + ref("rock") * .2, .25), (134, 126, 116), .55, 1.0)
    basalt = grade(flat(ref("basalt"), .5), (66, 46, 40), 1.0, 1.0)
    paving = grade(flat(ref("paving"), .3), (142, 134, 120), .9, 1.0)
    L = [grass, forest, marsh, steppe, snow, sand_tile(), rock, basalt, road_tile(), paving]
    out = []
    for i, a in enumerate(L):
        h = height_of(a)
        out.append(np.dstack([np.clip(a, 0, 255), h * 255]))
    A = np.concatenate(out, 0).astype("u1")
    Image.fromarray(A).save(ROOT + "/art/terrain/T_GroundArray_BC.png")
    # normals from the same heights
    N = []
    st = [2.2, 2.4, 2.0, 2.2, 3.0, 2.0, 4.2, 4.0, 2.2, 3.4]
    for i, a in enumerate(out):
        h = ni.gaussian_filter(a[..., 3] / 255, .9, mode="wrap")
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * st[i]; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * st[i]
        v = np.dstack([-gx, gy, np.ones_like(h)]); v /= np.linalg.norm(v, axis=2, keepdims=True)
        N.append((v * .5 + .5) * 255)
    Image.fromarray(np.concatenate(N, 0).astype("u1")).save(ROOT + "/art/terrain/T_GroundArray_N.png")


def ripple(n=256):
    """Tiling water: RG = slope of crossing wavelets, B = the lace of old foam."""
    y, x = np.mgrid[0:n, 0:n] / n * 2 * np.pi; r = np.random.default_rng(6); h = np.zeros((n, n))
    for i in range(26):
        k = r.integers(1, 9); a = r.random() * 2 * np.pi; kx, ky = int(round(np.cos(a) * k)), int(round(np.sin(a) * k))
        if kx == ky == 0: continue
        q = np.hypot(kx, ky); h += (1 - np.abs(np.sin((kx * x + ky * y + r.random() * 6.28) * .5 * 2) )) ** 1.4 / q ** 1.05
    h = (h - h.mean()) / h.std(); gx = np.roll(h, -1, 1) - np.roll(h, 1, 1); gy = np.roll(h, -1, 0) - np.roll(h, 1, 0); m = np.percentile(np.hypot(gx, gy), 98)
    P = r.random((46, 2)); d = np.full((2, n, n), 9.)
    for q in P:   # a net of cells: distance to the second minus the nearest seed
        e = np.hypot((np.arange(n) / n - q[0] + .5) % 1 - .5, ((np.arange(n) / n - q[1] + .5) % 1 - .5)[:, None]); s2 = np.sort(np.concatenate([d, e[None]]), 0); d = s2[:2]
    w = d[1] - d[0] + .02 * (fbm(n, 15, 16, 3) - .5); lace = np.clip(1 - w / .035, 0, 1) ** .8 * (.5 + .7 * fbm(n, 16, 4, 3))
    Image.fromarray(np.clip(np.dstack([.5 + gx / m * .5, .5 + gy / m * .5, lace]) * 255, 0, 255).astype("u1")).save(OUT + "T_Ripple.png")


for w in WHAT: globals()[w]()
