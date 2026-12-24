"""A look at kit meshes without the engine (a second a picture): z-buffer, the prop tiles with mipmaps, sun with a shadow map,
sky light, warm grade. Only for judging shapes and paint while modelling; the game's own picture decides.
  from quickview import shot, sheet"""
import numpy as np
from numba import njit
from PIL import Image, ImageDraw
from scipy import ndimage as ni

MIPS = None


def load(root):
    global MIPS
    im = np.asarray(Image.open(root + "/art/world/nature/T_PropArray.png").convert("RGB")).astype(np.float32) / 255; n = im.shape[1]; a = (im ** 2.2).reshape(-1, n, n, 3); MIPS = [a]
    while MIPS[-1].shape[1] > 8: q = MIPS[-1]; MIPS.append((q[:, ::2, ::2] + q[:, 1::2, ::2] + q[:, ::2, 1::2] + q[:, 1::2, 1::2]) / 4)


@njit(cache=True)
def raster(P, T, W, H, zb, tb, b0, b1):
    for t in range(len(T)):
        a, b, c = P[T[t, 0]], P[T[t, 1]], P[T[t, 2]]
        if a[2] <= .1 or b[2] <= .1 or c[2] <= .1: continue
        ar = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if ar >= -1e-9: continue
        x0, x1 = max(0, int(min(a[0], b[0], c[0]))), min(W - 1, int(max(a[0], b[0], c[0])) + 1); y0, y1 = max(0, int(min(a[1], b[1], c[1]))), min(H - 1, int(max(a[1], b[1], c[1])) + 1)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                u = ((x + .5 - a[0]) * (c[1] - a[1]) - (y + .5 - a[1]) * (c[0] - a[0])) / ar; v = ((b[0] - a[0]) * (y + .5 - a[1]) - (b[1] - a[1]) * (x + .5 - a[0])) / ar
                if u < 0 or v < 0 or u + v > 1: continue
                w = 1 - u - v; iz = w / a[2] + u / b[2] + v / c[2]; z = 1 / iz
                if z < zb[y, x]: zb[y, x] = z; tb[y, x] = t; b0[y, x] = u / b[2] * z; b1[y, x] = v / c[2] * z


def cam(eye, at, W, H, fov=40):
    f = at - eye; f /= np.linalg.norm(f); r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f); s = H / 2 / np.tan(np.radians(fov / 2))
    return lambda p: np.stack([(p - eye) @ r / np.maximum((p - eye) @ f, 1e-3) * s + W / 2, H / 2 - (p - eye) @ u / np.maximum((p - eye) @ f, 1e-3) * s, (p - eye) @ f], 1)


def shot(a, W=960, H=720, yaw=.45, pitch=42, close=1.0, ss=2, at=None, dist=None, ground=(.105, .130, .042), house=(.45, .015, .008)):
    W *= ss; H *= ss; p, n, uv, sl, c, T = a["p"], a["n"], a["u"], a["u2"][:, 0], a["c"], a["i"].reshape(-1, 3); g = 200.
    gp = np.array([[-g, 0, g], [g, 0, g], [g, 0, -g], [-g, 0, -g]]); k = len(p); P = np.concatenate([p, gp]); N = np.concatenate([n, np.tile([0, 1., 0], (4, 1))]); U = np.concatenate([uv, gp[:, [0, 2]] / 2]); S = np.concatenate([sl, [-1] * 4]); C = np.concatenate([c, np.ones((4, 4))]); T = np.concatenate([T, [[k, k + 1, k + 2], [k, k + 2, k + 3]]])
    lo, hi = p.min(0), p.max(0); sz = hi - lo; R = dist or max(sz[0], sz[2], sz[1] * 1.1) * 1.55 * close; m = np.array([0, hi[1] * .36, 0]) if at is None else np.array(at, float)
    q = np.radians(pitch); d = np.array([-np.sin(yaw) * np.cos(q), np.sin(q), np.cos(yaw) * np.cos(q)]); eye = m + d * R; V = cam(eye, m, W, H)(P)
    zb = np.full((H, W), 1e9); tb = np.full((H, W), -1, np.int64); b0, b1 = np.zeros((H, W)), np.zeros((H, W)); raster(V, T, W, H, zb, tb, b0, b1)
    cy, sy = np.cos(-yaw), np.sin(-yaw); L = np.array([-.656, .669, .349]); L = np.array([L[0] * cy + L[2] * sy, L[1], -L[0] * sy + L[2] * cy]); L /= np.linalg.norm(L)
    # shadow map
    M = 1600; ext = max(sz.max(), 4) * 1.1; sx = np.cross([0, 1, 0], L); sx /= np.linalg.norm(sx); syv = np.cross(L, sx); o = m; SP = np.stack([((P - o) @ sx / ext + .5) * M, (.5 - (P - o) @ syv / ext) * M, 500 - (P - o) @ L], 1); sb = np.full((M, M), 1e9); st = np.full((M, M), -1, np.int64); x_, y_ = np.zeros((M, M)), np.zeros((M, M)); raster(SP, T[:-2], M, M, sb, st, x_, y_)
    ok = tb >= 0; t = T[np.maximum(tb, 0)]; w1, w2 = b0[..., None], b1[..., None]; w0 = 1 - w1 - w2; I = lambda A: (A[t[..., 0]].reshape(H, W, -1) * w0 + A[t[..., 1]].reshape(H, W, -1) * w1 + A[t[..., 2]].reshape(H, W, -1) * w2)
    X = I(P); NN = I(N); NN /= np.linalg.norm(NN, axis=2, keepdims=True) + 1e-9; UV = I(U); CC = I(C); SL_ = S[t[..., 0]].astype(int); code = C[t[..., 0], 3]
    # texture with a mip per triangle
    e1, e2 = P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]; aw = np.linalg.norm(np.cross(e1, e2), axis=1); u1, u2 = U[T[:, 1]] - U[T[:, 0]], U[T[:, 2]] - U[T[:, 0]]; au = np.abs(u1[:, 0] * u2[:, 1] - u1[:, 1] * u2[:, 0]); den = np.sqrt(au / np.maximum(aw, 1e-9))[np.maximum(tb, 0)]
    pxm = zb / (H / 2 / np.tan(np.radians(20))); lod = np.clip(np.log2(np.maximum(den * pxm * MIPS[0].shape[1], 1e-3)) , 0, len(MIPS) - 1).round().astype(int); alb = np.zeros((H, W, 3))
    for l in range(len(MIPS)):
        k_ = ok & (lod == l) & (SL_ >= 0)
        if k_.any(): A = MIPS[l]; nn = A.shape[1]; alb[k_] = A[SL_[k_], np.floor(UV[k_][:, 1] * nn).astype(int) % nn, np.floor(UV[k_][:, 0] * nn).astype(int) % nn]
    tx = alb.copy(); alb = np.where((SL_ < 0)[..., None], np.array(ground), alb) * CC[..., :3]; hs = (np.abs(code - .75) < .06)[..., None]; alb = np.where(hs, np.array(house) * (.35 + 1.05 * tx[..., 1:2]) * CC[..., :3].mean(2, keepdims=True), alb)
    gold = ((SL_ == 18) | ((SL_ == 27) & (tx[..., 1] > .2)))[..., None]; vd = (eye - X); vd /= np.linalg.norm(vd, axis=2, keepdims=True); rf = 2 * (vd * NN).sum(2, keepdims=True) * NN - vd; sky = np.clip((rf[..., 1:2] + .25) / 1.1, 0, 1); alb = np.where(gold | (SL_ == 20)[..., None], alb * (.55 + 1.1 * sky), alb)
    s = np.stack([((X - o) @ sx / ext + .5) * M, (.5 - (X - o) @ syv / ext) * M, 500 - (X - o) @ L], 2); sh = 0
    for a_, b_ in ((-1, 0), (1, 0), (0, 1), (0, -1), (0, 0)):
        i_, j_ = np.clip(s[..., 1] + a_, 0, M - 1).astype(int), np.clip(s[..., 0] + b_, 0, M - 1).astype(int); sh = sh + (sb[i_, j_] > s[..., 2] - .06)
    nl = np.clip(NN @ L, 0, 1) * sh / 5; am = np.array([.50, .62, .82]) * (.5 + .5 * NN[..., 1:2]) + np.array([.34, .27, .2]) * (.5 - .5 * NN[..., 1:2]); col = alb * (nl[..., None] * np.array([1.0, .84, .60]) * 1.95 + am * .62)
    lit = ((SL_ == 12) | (SL_ == 24))[..., None] * np.clip((tx[..., :1] - tx[..., 2:3] - .05) * 4, 0, 1) * .55; col = col + tx * lit; hot = np.clip((tx[..., :1] - tx[..., 2:3] - .02) / .3, 0, 1); col = np.where((np.abs(code - .5) < .06)[..., None], alb * .3 + alb * alb * hot * 2.2, col); col = np.where((np.abs(code - .3) < .08)[..., None], alb * 1.1, col); col = np.where((code < .1)[..., None], np.array([.95, .17, .015]) * (.45 + 1.3 * tx[..., 1:2]), col)
    col = np.where(ok[..., None], col, .3); col = col.reshape(H // ss, ss, W // ss, ss, 3).mean((1, 3)); col = np.clip(col * 1.1, 0, None); col = col / (1 + np.clip(col - .75, 0, None)); im = np.clip(col, 0, 1) ** (1 / 2.2); im = np.clip((im - .5) * 1.10 + .5, 0, 1); return Image.fromarray((im * 255).astype("u1"))


def read(path):
    import struct, json
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); bb = b[28 + n:]; pr = j["meshes"][0]["primitives"][0]; D = {5126: "<f4", 5121: "u1", 5125: "<u4"}; K = {"VEC2": 2, "VEC3": 3, "VEC4": 4, "SCALAR": 1}
    def g(i): a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; return np.frombuffer(bb, D[a["componentType"]], a["count"] * K[a["type"]], v.get("byteOffset", 0)).reshape(a["count"], -1).astype(float)
    at = pr["attributes"]; return {"p": g(at["POSITION"]), "n": g(at["NORMAL"]), "u": g(at["TEXCOORD_0"]), "u2": g(at["TEXCOORD_1"]), "c": g(at["COLOR_0"]) / 255, "i": g(pr["indices"]).ravel().astype(np.int64)}


def sheet(ims, cols, out):
    w, h = ims[0][1].size; r = (len(ims) + cols - 1) // cols; S = Image.new("RGB", (w * cols, h * r))
    for i, (n, im) in enumerate(ims): ImageDraw.Draw(im).text((8, 6), n, fill=(255, 255, 0)); S.paste(im, (i % cols * w, i // cols * h))
    S.save(out, quality=90)


if __name__ == "__main__":
    import sys, glob, os
    root, folder, out, cols = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]); names = sys.argv[5].lower().split(",") if len(sys.argv) > 5 else []; kw = dict(a.split("=") for a in sys.argv[6:]); load(root); ims = []
    for f in sorted(glob.glob(folder + "/*.glb")):
        if (f.endswith("_far.glb") and "far" not in kw) or names and not any(n in f.lower() for n in names): continue
        ims.append((os.path.basename(f)[3:-4], shot(read(f), yaw=float(kw.get("yaw", .45)), close=float(kw.get("close", 1)), pitch=float(kw.get("pitch", 42)))))
    sheet(ims, cols, out)
