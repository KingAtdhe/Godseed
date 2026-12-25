#!/usr/bin/env python3
"""Paints faces on the characters' own pictures (24 Dec 2026): Tripo's faces came out of reatlas dark, grey and with smudges for eyes.
The head is seen from the front (its rest pose, no perspective), so a face is described in that picture's own coordinates, 0..1 across
and down, and laid back onto the texels that face the viewer there. Shapes, rigs and clips are not touched.
  faces.py view <out dir> name ...     a picture of each head with a grid, to find the eyes by
  faces.py paint name ...              paints FACES[name] into the GLB and into the picture Godot took out of it
Originals: art before this round (git) or /tmp/look50-orig; painting is meant to run once on them: keep the original and paint from it."""
import sys, os, io, glob, shutil
import numpy as np, cv2
sys.path.insert(0, os.path.dirname(__file__))
from reatlas import read_glb, write_glb, view, acc, raster, norm
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
KEEP = "/tmp/look50-orig"


def path_of(n):
    for p in glob.glob(ROOT + "/art/champions/champ_%s/SK_*.glb" % n.lower()) + glob.glob(ROOT + "/art/gods/%s/SK_*.glb" % n) + glob.glob(ROOT + "/art/flameborn/*%s*.glb" % n): return p
    raise SystemExit("no model " + n)


def load(p):
    j, b = read_glb(p); pr = j["meshes"][0]["primitives"][0]; at = pr["attributes"]
    g = {"j": j, "b": b, "pos": acc(j, b, at["POSITION"]).astype(float), "nrm": acc(j, b, at["NORMAL"]).astype(float), "uv": acc(j, b, at["TEXCOORD_0"]).astype(float), "tri": acc(j, b, pr["indices"]).reshape(-1, 3).astype(int),
         "jo": acc(j, b, at["JOINTS_0"]), "we": acc(j, b, at["WEIGHTS_0"]).astype(float)}
    names = [j["nodes"][i]["name"] for i in j["skins"][0]["joints"]]; g["names"] = names
    ibm = acc(j, b, j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1); g["bone"] = {n: np.linalg.inv(m)[:3, 3] for n, m in zip(names, ibm)}
    im = j["images"][j["textures"][j["materials"][pr.get("material", 0)]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]; g["im"] = im
    g["bc"] = cv2.imdecode(np.frombuffer(view(j, b, im["bufferView"]), np.uint8), cv2.IMREAD_COLOR)[..., ::-1].astype(np.float32) / 255; return g


def frame(g, box=None):
    """The window on the head: centre x, top y, side, in metres. The face looks along +z or -z (found by the nose: the head's furthest point)."""
    if box: return box
    hd = [k for k, n in enumerate(g["names"]) if n.lower().endswith("head") or "head_" in n.lower()]
    w = (np.isin(g["jo"], hd) * g["we"]).sum(1); p = g["pos"][w > .5]; c = np.median(p, 0)
    H = g["pos"][:, 1].max() - g["pos"][:, 1].min(); hb = [v for n, v in g["bone"].items() if n.endswith("Head")]; y = hb[0][1] if hb else c[1]
    return [c[0], y + H * .105, H * .165]


def front(g, S=900, box=None):
    """Orthographic picture: texel source per pixel, depth."""
    cx, top, side = frame(g, box); p = g["pos"]; x = ((p[:, 0] - cx) / side + .5); y = (top - p[:, 1]) / side; q = np.stack([x, y, p[:, 2]], 1); T = g["tri"]
    zb = np.full((S, S), -1e9); uv = np.zeros((S, S, 2)); nz = np.zeros((S, S, 3)); keep = [t for t in T if (q[t, 0].max() > 0 and q[t, 0].min() < 1 and q[t, 1].max() > 0 and q[t, 1].min() < 1)]
    for t in keep:
        a, b, c = q[t] * [S, S, 1]; d = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(d) < 1e-9: continue
        x0, x1 = max(0, int(min(a[0], b[0], c[0]))), min(S - 1, int(max(a[0], b[0], c[0])) + 1); y0, y1 = max(0, int(min(a[1], b[1], c[1]))), min(S - 1, int(max(a[1], b[1], c[1])) + 1)
        if x1 < x0 or y1 < y0: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5); u = ((b[0] - X) * (c[1] - Y) - (b[1] - Y) * (c[0] - X)) / d; v = ((c[0] - X) * (a[1] - Y) - (c[1] - Y) * (a[0] - X)) / d; w = 1 - u - v; z = u * a[2] + v * b[2] + w * c[2]
        ok = (u >= 0) & (v >= 0) & (w >= 0) & (z > zb[y0:y1 + 1, x0:x1 + 1])
        zb[y0:y1 + 1, x0:x1 + 1][ok] = z[ok]; uv[y0:y1 + 1, x0:x1 + 1][ok] = (u[..., None] * g["uv"][t[0]] + v[..., None] * g["uv"][t[1]] + w[..., None] * g["uv"][t[2]])[ok]; nz[y0:y1 + 1, x0:x1 + 1][ok] = (u[..., None] * g["nrm"][t[0]] + v[..., None] * g["nrm"][t[1]] + w[..., None] * g["nrm"][t[2]])[ok]
    return zb, uv, nz


def picture(g, S=900, box=None, light=True):
    zb, uv, nz = front(g, S, box); n = g["bc"].shape[0]; im = cv2.remap(g["bc"], (uv[..., 0] * n - .5).astype(np.float32), (uv[..., 1] * n - .5).astype(np.float32), cv2.INTER_LINEAR)
    if light: im = im * (.55 + .55 * np.clip(norm(nz) @ norm(np.array([-.35, .45, .82])), 0, 1))[..., None]
    im[zb < -1e8] = .35; return im


def main():
    if sys.argv[1] == "view":
        out = sys.argv[2]; os.makedirs(out, exist_ok=True)
        for n in sys.argv[3:]:
            g = load(path_of(n)); im = (np.clip(picture(g, box=FACES.get(n, {}).get("box")), 0, 1) ** .8 * 255).astype(np.uint8)[..., ::-1].copy()
            for k in range(1, 20): c = (0, 255, 255) if k % 2 == 0 else (90, 160, 160); q = int(k * .05 * 900); cv2.line(im, (q, 0), (q, 899), c, 1); cv2.line(im, (0, q), (899, q), c, 1); (cv2.putText(im, "%d" % (k * 5), (q + 2, 14), 0, .45, (255, 255, 255), 1), cv2.putText(im, "%d" % (k * 5), (2, q - 2), 0, .45, (255, 255, 255), 1)) if k % 2 == 0 else None
            cv2.putText(im, n, (400, 890), 0, .9, (0, 0, 255), 2); cv2.imwrite("%s/%s.jpg" % (out, n), im)
    else:
        for n in sys.argv[2:]: paint(n)


def ell(X, Y, c, r, soft=.35, turn=0.):
    a = np.radians(turn); dx, dy = X - c[0], Y - c[1]; u, v = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a); return np.clip((1 - np.sqrt((u / r[0]) ** 2 + (v / r[1]) ** 2)) / soft + .5, 0, 1)


def paint(n):
    """skin: [colour, ellipse centre, radii, how much]; eyes: [(x, y, half width, half height, turn)], iris, glow; all in hundredths of the picture."""
    f = FACES[n]; p = path_of(n); rel = os.path.relpath(p, ROOT); o = os.path.join(KEEP, rel)
    pngs = [q for q in glob.glob(os.path.splitext(p)[0] + "_T_*_BC.png")]
    if not os.path.exists(o):
        os.makedirs(os.path.dirname(o), exist_ok=True); shutil.copy2(p, o); [shutil.copy2(q, os.path.join(os.path.dirname(o), os.path.basename(q))) for q in pngs]
    g = load(o); S = 900; zb, uv, nz = front(g, S, f.get("box")); base = picture(g, S, f.get("box"), light=False); Y, X = (np.mgrid[0:S, 0:S] + .5) / S * 100; im = base.copy(); A = np.zeros((S, S)); L = lambda c: c @ np.array([.30, .59, .11])
    lay = lambda a, c: (np.copyto(im, im * (1 - a[..., None]) + np.asarray(c, np.float32) * a[..., None]), np.copyto(A, np.maximum(A, a)))
    if "skin" in f:
        col, c, r, k = f["skin"]; col = np.array(col); m = ell(X, Y, c, r, .30); sat = (base.max(2) - base.min(2)) / np.maximum(base.max(2), .04); lum = L(base); ref = np.percentile(lum[(m > .8) & (zb > -1e8)], 72)
        warm = np.clip((base[..., 0] - base[..., 2]) / np.maximum(base.max(2), .05) * 3, 0, 1); hairish = np.zeros_like(m)
        for h in f.get("not", []): hairish = np.maximum(hairish, ell(X, Y, h[0], h[1], .35, h[2] if len(h) > 2 else 0))
        t = np.clip(lum / ref, 0, 1.25); tone = col[None, None] * (.34 + .72 * t ** .75)[..., None] * np.array([1.0, .97, .93]) ** (1 - np.clip(t, 0, 1))[..., None]       # its own light and shade, dirt half lifted, shade goes warm
        lay(m * k * (1 - hairish), tone)
        for cx, cy, rr in f.get("blush", []): lay(ell(X, Y, (cx, cy), (rr, rr * .7), 1.) * .30, col * np.array([1.0, .62, .56]))
    if "lips" in f: c, r, col = f["lips"]; lay(ell(X, Y, c, r, .7) * .55, np.array(col))
    for x, y, w, h, turn in f.get("eyes", []):
        skin = np.array(f["skin"][0]) if "skin" in f else np.array([.7, .5, .4]); iris = np.array(f.get("iris", (.25, .16, .08))); gl = f.get("glow", 0)
        lay(ell(X, Y, (x, y + h * .15), (w * 1.55, h * 2.3), .9, turn) * .60, skin * .74)                               # the smudge round it goes, a soft socket stays
        lay(ell(X, Y, (x, y - h * .35), (w * 1.22, h * 1.35), .22, turn) * .95, f.get("lid", (.10, .055, .04)))         # lashes and the upper lid's shade
        a = ell(X, Y, (x, y), (w, h), .16, turn); lay(a, np.array(f.get("white", (.93, .90, .85))) if not gl else iris * .8 + .2); r = h * 1.02
        i_ = ell(X, Y, (x, y - h * .05), (r, r), .22) * (a > .3) * np.clip(a * 1.5, 0, 1); lay(i_, iris * 1.0 if not gl else np.clip(iris * .4 + .6, 0, 1)); lay(ell(X, Y, (x, y + h * .30), (r * .8, r * .5), .8) * i_ * .7, np.clip(iris * 1.9 + .06, 0, 1))
        if not gl: lay(ell(X, Y, (x, y - h * .05), (r * .46, r * .46), .3) * i_, (.02, .015, .015))
        lay(ell(X, Y, (x - r * .30, y - h * .42), (r * .26, r * .26), .4) * (a > .3), (1, 1, 1))
        if f.get("brow"): b = f["brow"]; lay(ell(X, Y, (x, y - h * b[1]), (w * 1.35, h * .62), .5, turn * 1.4) * .85, b[0])
    # back onto the texels that look this way
    n_ = g["bc"].shape[0]; tid, bar = raster(g["uv"][g["tri"]].astype(np.float64), n_, 2.0); ok = tid >= 0; T = g["tri"][np.maximum(tid, 0)]; P = (g["pos"][T] * bar[..., None]).sum(2); NN = norm((g["nrm"][T] * bar[..., None]).sum(2)); cx, top, side = frame(g, f.get("box"))
    u, v = ((P[..., 0] - cx) / side + .5) * S, (top - P[..., 1]) / side * S; ins = ok & (u > 1) & (v > 1) & (u < S - 2) & (v < S - 2); mu, mv = (u - .5).astype(np.float32), (v - .5).astype(np.float32); d = cv2.remap(cv2.dilate(zb.astype(np.float32), np.ones((3, 3))), mu, mv, cv2.INTER_NEAREST); see = ins & (P[..., 2] > d - side * .035)
    k = cv2.remap(A.astype(np.float32), mu, mv, cv2.INTER_LINEAR) * see * np.clip((NN[..., 2] - .05) / .25, 0, 1); q = cv2.remap(im.astype(np.float32), mu, mv, cv2.INTER_LINEAR); out = g["bc"].copy()
    if "lift" in f: gm, sat = f["lift"]; l = L(out)[..., None]; out = np.clip(l + (out - l) * sat, 0, 1) * (np.maximum(l, 1e-3) ** (gm - 1))
    out = np.clip(out * (1 - k[..., None]) + q * k[..., None], 0, 1); img = np.round(out * 255).astype(np.uint8)[..., ::-1]; data = cv2.imencode(".png", img, [cv2.IMWRITE_PNG_COMPRESSION, 7])[1].tobytes()
    write_glb(p + ".tmp", g["j"], g["b"], {g["im"]["bufferView"]: data}, {}); os.replace(p + ".tmp", p)
    for q_ in pngs: open(q_, "wb").write(data)
    print("%-12s %4.1f%% of the picture, %s" % (n, 100 * (k > .1).mean(), rel))


def E(*a): return [(x, y, w, h, t) for x, y, w, h, t in a]


FACES = {
 "Kael": dict(skin=[(.80, .52, .38), (59, 68), (20, 27), .75], eyes=E((52.8, 60.6, 4.3, 1.9, 9), (69.5, 60.6, 4.3, 1.9, -9)), iris=(.75, .36, .06), **{"not": [((79, 62), (7, 16)), ((58, 80.5), (7, 2.2))]}),
 "Dorran": dict(eyes=E((27, 72.4, 5, 2.0, 6), (73, 72.4, 5, 2.0, -6)), iris=(.80, .40, .08), skin=[(.80, .46, .30), (50, 79), (36, 14), .35], lift=(.84, 1.1)),
 "Mira": dict(skin=[(.80, .54, .42), (53, 61), (27, 30), .70], eyes=E((40.5, 49.8, 4.9, 2.3, 6), (67, 49.6, 4.9, 2.3, -6)), iris=(.16, .42, .52), lips=((53, 73.5), (9, 2.2), (.62, .27, .23)), **{"not": [((53, 73.5), (9, 2))]}),
 "Ysra": dict(skin=[(.90, .64, .52), (33, 57), (23, 29), .60], eyes=E((20.2, 50, 5.2, 2.5, 5), (46.3, 50, 5.2, 2.5, -5)), iris=(.80, .30, .04), lips=((33.5, 71.5), (7.5, 2.4), (.70, .16, .13)), blush=[(16, 60, 7), (50, 60, 7)], **{"not": [((33, 71.5), (8, 2.6)), ((19, 43), (8, 2)), ((47, 43), (8, 2))]}),
 "Toma": dict(eyes=E((37.2, 41.8, 5.8, 3.5, 4), (71.5, 42.2, 5.8, 3.5, -4)), iris=(.18, .36, .50), lid=(.30, .16, .10)),
 "Odrin": dict(skin=[(.70, .46, .33), (59, 38), (21, 20), .70], eyes=E((47.5, 40.8, 4.8, 2.0, 8), (70.5, 40.8, 4.8, 2.0, -8)), iris=(.10, .45, .48), lift=(.90, 1.08)),
 "Nerys": dict(skin=[(.86, .72, .72), (66, 47), (19, 23), .70], eyes=E((55.2, 35, 4.6, 2.5, 5), (77, 35, 4.6, 2.5, -5)), iris=(.12, .75, .85), glow=1, lips=((67, 54), (4.5, 2.4), (.62, .30, .40)), blush=[(53, 44, 6), (79, 44, 6)], lid=(.10, .10, .20), **{"not": [((67, 54), (5, 2.5))]}),
 "Bram": dict(skin=[(.72, .46, .33), (49, 62), (20, 24), .65], eyes=E((40.6, 69.3, 3.5, 1.5, 7), (57, 69.3, 3.5, 1.5, -7)), iris=(.14, .38, .45), **{"not": [((40.5, 66), (6, 1.8)), ((58, 66), (6, 1.8)), ((49, 90), (16, 9))]}),
 "Kaya": dict(skin=[(.88, .62, .50), (57, 48), (25, 34), .60], eyes=E((41.5, 41.8, 4.8, 3.1, 4), (68.3, 41.5, 4.8, 3.1, -4)), iris=(.06, .55, .60), blush=[(37, 53, 7), (76, 52, 7)], lid=(.12, .10, .12), **{"not": [((56, 64), (14, 6))]}),
 "Lio": dict(skin=[(.84, .56, .40), (51, 60), (28, 30), .55], eyes=E((38.3, 48, 5.2, 3.0, 4), (66.3, 50, 5.2, 3.0, -2)), iris=(.10, .50, .38), blush=[(32, 58, 7), (72, 60, 7)], **{"not": [((55, 71), (18, 3)), ((40, 41), (9, 2.2)), ((67, 43), (9, 2.2))]}),
 "Oona": dict(skin=[(.88, .66, .50), (50, 60), (21, 29), .55], eyes=E((37.5, 48.3, 4.9, 2.6, 4), (62.8, 48.3, 4.9, 2.6, -4)), iris=(.30, .58, .08), lips=((51, 71), (8, 2.6), (.70, .30, .24)), blush=[(34, 58, 6), (66, 58, 6)], lid=(.12, .09, .04), **{"not": [((51, 71), (8, 2.6)), ((50, 34), (6, 9)), ((38, 42), (7, 1.6)), ((62, 42), (7, 1.6))]}),
 "Fenn": dict(skin=[(.74, .46, .30), (50, 59), (23, 15), .55], eyes=E((39.5, 58.6, 4.4, 2.0, 5), (61, 58.6, 4.4, 2.0, -5)), iris=(.45, .50, .10), lift=(.92, 1.0)),
 "Sela": dict(skin=[(.90, .68, .55), (55, 58), (22, 30), .60], eyes=E((42, 47.6, 5.0, 2.7, 4), (67.8, 47.6, 5.0, 2.7, -4)), iris=(.22, .55, .12), lips=((55, 70), (8, 2.3), (.70, .28, .23)), blush=[(38, 58, 6), (72, 58, 6)], lid=(.13, .07, .03), **{"not": [((55, 70), (8, 2.3)), ((66, 41), (9, 1.6)), ((30, 45), (9, 22))]}),
 "Hale": dict(eyes=E((39.7, 43.8, 4.6, 1.9, 8), (58.7, 43.8, 4.6, 1.9, -8)), iris=(.75, .85, .12), glow=1, skin=[(.80, .62, .40), (49, 42), (19, 18), .45], **{"not": [((40, 40.5), (9, 1.8)), ((58, 40.5), (9, 1.8))]}),
 "Morvane": dict(skin=[(.80, .70, .78), (50, 60), (17, 27), .85], eyes=E((39.6, 51, 4.7, 2.3, 7), (60, 51, 4.7, 2.3, -7)), iris=(.62, .22, .95), glow=1, lips=((50, 70.5), (5, 1.9), (.52, .20, .42)), lid=(.10, .04, .16), brow=[(.42, .36, .46), 2.4], blush=[(38, 60, 5), (62, 60, 5)], lift=(.86, 1.18), **{"not": [((50, 70.5), (5, 1.9))]}),
 "Vesper": dict(skin=[(.68, .50, .44), (49, 55), (20, 7), .80], eyes=E((37.4, 56.4, 4.8, 2.2, 6), (60.6, 56.2, 4.8, 2.2, -6)), iris=(.66, .26, 1.0), glow=1, lid=(.08, .04, .10), lift=(.76, 1.30)),
 "Silas": dict(skin=[(.80, .68, .66), (50, 35), (21, 22), .75], eyes=E((39.7, 36, 4.7, 2.3, 8), (61.2, 36, 4.7, 2.3, -8)), iris=(.60, .24, .95), glow=1, lid=(.14, .05, .22), lift=(.84, 1.22), **{"not": [((50, 62), (16, 10))]}),
 "Edda": dict(skin=[(.92, .70, .66), (57, 58), (23, 28), .65], eyes=E((42.3, 49.2, 5.2, 2.9, 4), (69.8, 47.4, 5.2, 2.9, -7)), iris=(.55, .28, .85), lips=((56, 67.5), (8.5, 2.6), (.72, .18, .26)), blush=[(41, 60, 6), (74, 57, 6)], lid=(.10, .04, .10), lift=(.80, 1.25), **{"not": [((56, 67.5), (8.5, 2.6)), ((68, 38), (10, 1.6)), ((30, 45), (9, 16))]}),
 "Corin": dict(skin=[(.76, .57, .48), (42, 65), (22, 24), .70], eyes=E((31.8, 49.6, 4.9, 2.1, 5), (55, 49.8, 4.9, 2.1, -5)), iris=(.62, .34, .90), glow=1, lid=(.08, .05, .06), lift=(.80, 1.25)),
 "Seraphine": dict(skin=[(.88, .64, .52), (62, 60), (18, 26), .60], eyes=E((51, 48.6, 4.5, 2.4, 4), (71.6, 48.6, 4.5, 2.4, -4)), iris=(.16, .42, .75), lips=((62, 69), (6.5, 2.1), (.72, .24, .20)), blush=[(50, 58, 5), (74, 58, 5)], **{"not": [((62, 69), (6.5, 2.1)), ((62, 33), (10, 7))]}),
 "Tavian": dict(skin=[(.72, .47, .33), (50, 58), (17, 12), .60], eyes=E((40.2, 54.2, 4.2, 1.9, 5), (60, 54.2, 4.2, 1.9, -5)), iris=(.36, .20, .06), **{"not": [((50, 68), (13, 5))]}),
 "Iria": dict(eyes=E((33.6, 37.2, 5.6, 3.1, 7), (59.6, 38.4, 5.6, 3.1, -3)), iris=(.62, .34, .08), skin=[(.58, .33, .20), (46, 45), (27, 34), .30], lips=((46, 60), (9, 2.6), (.58, .22, .17)), lid=(.09, .05, .03), **{"not": [((46, 60), (9, 2.6)), ((34, 26), (11, 2.4)), ((61, 27), (11, 2.4))]}),
 "Aldric": dict(eyes=E((51, 46, 5.0, 2.7, 3), (77, 46, 5.0, 2.7, -3)), iris=(.18, .42, .70), skin=[(.86, .56, .40), (64, 42), (26, 20), .45], **{"not": [((52, 40), (10, 2.4)), ((77, 40), (10, 2.4)), ((64, 66), (24, 5))]}),
 "Benedikt": dict(eyes=E((41.3, 42.3, 4.4, 2.0, 5), (62.4, 42.3, 4.4, 2.0, -5)), iris=(.20, .36, .55), skin=[(.80, .54, .40), (51, 38), (22, 20), .50], **{"not": [((50, 62), (20, 5))]}),
 "god_aurum_radiant": dict(skin=[(.92, .68, .50), (49, 67), (18, 24), .70], eyes=E((41.8, 60.6, 4.2, 2.2, 4), (56.2, 60.6, 4.2, 2.2, -4)), iris=(1.0, .78, .25), glow=1, lips=((48.5, 74), (4.6, 1.8), (.72, .28, .20)), lid=(.22, .10, .04), blush=[(40, 67, 5), (58, 67, 5)], **{"not": [((48.5, 74), (4.6, 1.8))]}),
 "god_umbra_reaper": dict(eyes=E((39, 72, 5.4, 2.6, 10), (60.5, 72, 5.4, 2.6, -10)), iris=(.62, .20, 1.0), glow=1, lid=(.05, .02, .08), skin=[(.72, .70, .72), (50, 72), (18, 16), .25], lift=(.84, 1.25)),
 "god_umbra_wraithlord": dict(eyes=E((41, 70.4, 5.6, 2.4, 8), (60, 70.4, 5.6, 2.4, -8)), iris=(.62, .20, 1.0), glow=1, lid=(.05, .02, .08), lift=(.84, 1.25)),
}
if __name__ == "__main__": main()
