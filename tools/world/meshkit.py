"""Small mesh builder for the world's own low-poly kit (tools/world/make_kit.py): boxes, prisms, cylinders, hulls and
cards with UVs in metres, a texture-array slice per face (UV2.x) and painted shade in the vertex colour. Writes GLB."""
import json, struct
import numpy as np

# slices of art/world/nature/T_PropArray.png (make_textures.py writes them in this order)
SL = {n: i for i, n in enumerate(["planks", "beam", "bark", "stone", "roof", "thatch", "plaster", "cloth", "hay",
        "logend", "cobble", "rock", "window", "door", "soil", "leaf",
        "marble", "slate", "gold", "ashlar", "iron", "shingle", "flag", "magma", "lancet", "basalt", "copper", "frieze"])}


def rot(ax, a):
    c, s = np.cos(a), np.sin(a)
    if ax == "x": return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    if ax == "y": return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


class Mesh:
    def __init__(self):
        self.p, self.n, self.u, self.u2, self.c, self.i = [], [], [], [], [], []
        self.nv = 0

    # ---- raw
    def verts(self, p, n, u, u2, c, idx):
        p = np.asarray(p, float); k = len(p)
        self.p.append(p); self.n.append(np.asarray(n, float)); self.u.append(np.asarray(u, float))
        self.u2.append(np.asarray(u2, float)); self.c.append(np.asarray(c, float))
        self.i.append(np.asarray(idx, int) + self.nv); self.nv += k

    def face(self, pts, sl="planks", col=(1, 1, 1), uv=None, tile=1.0, shade=None, grain=None, n=None):
        """A flat convex polygon, counter-clockwise seen from outside. UVs lie along the face (u level, v up the slope)
        unless given; grain = direction (3d) that v should follow. shade = one brightness per corner."""
        p = np.asarray(pts, float)
        nn = np.zeros(3)
        for k in range(1, len(p) - 1): nn += np.cross(p[k] - p[0], p[k + 1] - p[0])
        l = np.linalg.norm(nn)
        if l < 1e-9: return
        nn /= l
        if uv is None:
            if grain is not None:
                v = np.asarray(grain, float); v = v - nn * v.dot(nn)
                if np.linalg.norm(v) < 1e-4: v = np.cross(nn, [1, 0, 0.3])
            else:
                v = np.array([0, 1, 0.]) - nn * nn[1]
                if np.linalg.norm(v) < 0.05: v = np.array([0, 0, -1.]) - nn * -nn[2]
            v = v / np.linalg.norm(v); t = np.cross(v, nn)
            uv = np.stack([p @ t, -(p @ v)], 1) / tile
        c = np.ones((len(p), 4)); c[:, :3] = col
        if shade is not None: c[:, :3] *= np.asarray(shade, float)[:, None]
        s = SL[sl] if isinstance(sl, str) else sl
        idx = [q for k in range(1, len(p) - 1) for q in (0, k, k + 1)]
        self.verts(p, np.tile(nn if n is None else n, (len(p), 1)), uv, np.tile([s, 0.0], (len(p), 1)), c, idx)

    # ---- shapes. M = 3x3, at = offset
    def box(self, size, at, sl="planks", col=(1, 1, 1), ry=0.0, M=None, tile=1.0, foot=0.75, skip="b", grain=None, taper=1.0):
        """at = middle of the bottom face. foot = brightness at the bottom. skip: faces left out (b bottom, t top, ...)"""
        x, y, z = np.array(size) * [0.5, 1, 0.5]
        R = rot("y", ry) if M is None else M
        q = lambda a, b, c: R @ np.array([a * x * (taper if b else 1), b * y, c * z * (taper if b else 1)]) + at
        F = {"f": [(-1, 0, 1), (1, 0, 1), (1, 1, 1), (-1, 1, 1)], "k": [(1, 0, -1), (-1, 0, -1), (-1, 1, -1), (1, 1, -1)],
             "r": [(1, 0, 1), (1, 0, -1), (1, 1, -1), (1, 1, 1)], "l": [(-1, 0, -1), (-1, 0, 1), (-1, 1, 1), (-1, 1, -1)],
             "t": [(-1, 1, 1), (1, 1, 1), (1, 1, -1), (-1, 1, -1)], "b": [(-1, 0, -1), (1, 0, -1), (1, 0, 1), (-1, 0, 1)]}
        g = None if grain is None else R @ np.array(grain, float)
        for k, v in F.items():
            if k in skip: continue
            self.face([q(*w) for w in v], sl, col, tile=tile, shade=[1.0 if w[1] else foot for w in v], grain=g)

    def beam(self, a, b, w, sl="beam", col=(1, 1, 1), h=None, tile=1.0):
        """A squared timber from a to b."""
        a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); d /= L
        s = np.cross(d, [0, 1, 0]); s = s / np.linalg.norm(s) if np.linalg.norm(s) > 1e-3 else np.array([1, 0, 0.])
        t = np.cross(s, d)
        M = np.stack([s, d, t], 1)
        if np.linalg.det(M) < 0: M[:, 0] *= -1
        self.box((w, L, h or w), a, sl, col, M=M, foot=1.0, skip="", grain=(0, 1, 0), tile=tile)

    def cyl(self, r0, r1, h, at, sl="bark", col=(1, 1, 1), n=8, M=None, tile=1.0, foot=0.75, cap="logend", capcol=None, ecc=None):
        R = np.eye(3) if M is None else M
        a = np.arange(n + 1) * 2 * np.pi / n
        d = np.stack([np.cos(a), np.zeros(n + 1), np.sin(a)], 1)
        per = max(1, round(2 * np.pi * max(r0, r1) / tile))
        lo = d * r0; hi = d * r1 + [0, h, 0]
        p = np.concatenate([lo, hi]) @ R.T + at
        sl_n = np.array([0, (r0 - r1) / max(h, 1e-3), 0])
        nn = d + sl_n; nn /= np.linalg.norm(nn, axis=1, keepdims=True); nn = np.concatenate([nn, nn]) @ R.T
        uu = np.arange(n + 1) / n * per
        u = np.concatenate([np.stack([uu, np.full(n + 1, h / tile)], 1), np.stack([uu, np.zeros(n + 1)], 1)])
        c = np.ones((2 * n + 2, 4)); c[:, :len(col)] = col; c[:n + 1, :3] *= foot
        idx = []
        for k in range(n): idx += [k, n + 1 + k, k + 1, k + 1, n + 1 + k, n + 2 + k]
        self.verts(p, nn, u, np.tile([SL[sl], 0.0], (2 * n + 2, 1)), c, idx)
        if cap and r1 > 1e-3:
            q = hi[:n][::-1] @ R.T + at
            uv = 0.5 + d[:n][::-1][:, [0, 2]] * 0.48
            self.face(q, cap, capcol or col[:3], uv=uv)

    def cone(self, r, h, at, sl="roof", col=(1, 1, 1), n=10, tile=1.0, ov=0.0, tip=1.0, foot=0.8):
        a = np.arange(n + 1) * 2 * np.pi / n
        for k in range(n):
            p0 = np.array([np.cos(a[k]) * r, 0, np.sin(a[k]) * r]) + at
            p1 = np.array([np.cos(a[k + 1]) * r, 0, np.sin(a[k + 1]) * r]) + at
            self.face([p1, p0, np.array([0, h, 0]) + at], sl, col, tile=tile, shade=[foot, foot, tip])

    def gable(self, w, d, h, at, sl="roof", col=(1, 1, 1), ry=0.0, over=0.18, thick=0.14, tile=1.0, sag=0.0, seg=2,
              edge="beam", edgecol=(0.6, 0.5, 0.4), wall=None, wallcol=(1, 1, 1), kick=0.0, wtile=None):
        """A pitched roof, ridge along z, over a w x d house. sag = how far the ridge drops in its middle; kick = the
        eaves flare out. wall = slice of the two gable triangles."""
        R = rot("y", ry); at = np.array(at, float)
        q = lambda x, y, z: R @ np.array([x, y, z], float) + at
        W, D = w / 2, d / 2
        slope = h / W
        ex = W + over; ey = -over * slope * (1 - kick)
        zs = np.linspace(-D - over, D + over, seg + 1)
        drop = lambda z: -sag * (1 - (z / (D + over)) ** 2)
        for s in (1, -1):
            for k in range(seg):
                z0, z1 = zs[k], zs[k + 1]
                a = [q(s * ex, ey + thick, z0), q(s * ex, ey + thick, z1), q(0, h + thick + drop(z1), z1), q(0, h + thick + drop(z0), z0)]
                a = a if s > 0 else [a[1], a[0], a[3], a[2]]
                a = a[::-1]
                self.face(a, sl, col, tile=tile, shade=[1.06, 1.06, 0.8, 0.8])
                # the roof's thickness at the eaves
                e = [q(s * ex, ey + thick, z1), q(s * ex, ey + thick, z0), q(s * ex, ey - 0.02, z0), q(s * ex, ey - 0.02, z1)]
                self.face(e if s < 0 else e[::-1], edge, edgecol, tile=tile)
            for e in (1, -1):   # barge boards
                z = e * (D + over)
                a = [q(s * ex, ey + thick + .03, z), q(0, h + thick + .03, z), q(0, h - 0.06, z), q(s * ex, ey - 0.08, z)]
                a = a if s * e < 0 else a[::-1]
                self.face(a[::-1], edge, edgecol, tile=tile, grain=R @ np.array([-s, slope, 0.]))
        if wall is not None:
            for e in (1, -1):
                a = [q(-W, 0, e * D), q(W, 0, e * D), q(0, h, e * D)]
                self.face(a if e > 0 else a[::-1], wall, wallcol, tile=wtile or tile, shade=[1, 1, 0.8])

    def hull(self, pts, sl="rock", col=(1, 1, 1), tile=2.0, lo=0.55, y0=None, y1=None, vary=None):
        """Convex hull of points, flat facets, darker to the foot."""
        from scipy.spatial import ConvexHull
        pts = np.asarray(pts, float); h = ConvexHull(pts); c = pts[h.vertices].mean(0)
        y0 = pts[:, 1].min() if y0 is None else y0; y1 = pts[:, 1].max() if y1 is None else y1
        for t in h.simplices:
            a = pts[t]
            nn = np.cross(a[1] - a[0], a[2] - a[0])
            if nn.dot(a.mean(0) - c) < 0: a = a[::-1]
            nn = np.cross(a[1] - a[0], a[2] - a[0])
            if nn[1] < -0.75 * np.linalg.norm(nn): continue   # undersides are never seen
            v = 1.0 if vary is None else vary.uniform(.84, 1.06)
            self.face(a, sl, np.array(col) * v, tile=tile, shade=lo + (1 - lo) * np.clip((a[:, 1] - y0) / max(y1 - y0, 1e-3), 0, 1) ** 0.8)

    def quad(self, pts, uv, col=(1, 1, 1), n=None, shade=None, sl=0, u2=None):
        p = np.asarray(pts, float)
        nn = np.cross(p[1] - p[0], p[3] - p[0]); nn /= np.linalg.norm(nn)
        c = np.ones((4, 4)); c[:, :3] = col
        if shade is not None: c[:, :3] *= np.asarray(shade, float)[:, None]
        N = np.tile(nn if n is None else n, (4, 1)) if n is None or np.ndim(n) == 1 else np.asarray(n)
        self.verts(p, N, uv, np.tile([sl, 0.0], (4, 1)) if u2 is None else u2, c, [0, 1, 2, 0, 2, 3])

    def add(self, o, at=(0, 0, 0), ry=0.0, s=1.0, col=(1, 1, 1), M=None):
        a = o.arrays(); R = rot("y", ry) if M is None else M
        c = a["c"].copy(); c[:, :3] *= col
        S = np.array(s) if np.ndim(s) else s
        self.verts((a["p"] * S) @ R.T + at, a["n"] @ R.T, a["u"], a["u2"], c, a["i"])
        return self

    def arrays(self):
        return {"p": np.concatenate(self.p), "n": np.concatenate(self.n), "u": np.concatenate(self.u), "u2": np.concatenate(self.u2),
                "c": np.concatenate(self.c), "i": np.concatenate(self.i)}

    @property
    def tris(self): return sum(len(i) for i in self.i) // 3


def write_glb(path, meshes):
    """meshes = {name: Mesh}. One node per mesh. COLOR_0 as bytes, UV2 = slice (or a card's corner)."""
    blob = bytearray(); views, accs, ms, nodes = [], [], [], []

    def put(a, ct, ty, target, mm=False, norm=False):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target}); blob.extend(a.tobytes())
        d = {"bufferView": len(views) - 1, "componentType": ct, "count": len(a), "type": ty}
        if norm: d["normalized"] = True
        if mm: d["min"] = a.min(0).tolist(); d["max"] = a.max(0).tolist()
        accs.append(d); return len(accs) - 1
    for name, m in meshes.items():
        a = m.arrays()
        # weld equal vertices
        key = np.concatenate([np.round(a["p"], 4), np.round(a["n"], 3), np.round(a["u"], 4), np.round(a["u2"], 4), np.round(np.clip(a["c"], 0, 1) * 255)], 1)
        _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
        inv = inv.ravel()
        idx = inv[a["i"]].astype(np.uint32)
        at = {"POSITION": put(a["p"][first].astype("<f4"), 5126, "VEC3", 34962, True),
              "NORMAL": put(a["n"][first].astype("<f4"), 5126, "VEC3", 34962),
              "TEXCOORD_0": put(a["u"][first].astype("<f4"), 5126, "VEC2", 34962),
              "TEXCOORD_1": put(a["u2"][first].astype("<f4"), 5126, "VEC2", 34962),
              "COLOR_0": put(np.round(np.clip(a["c"][first], 0, 1) * 255).astype("u1"), 5121, "VEC4", 34962, norm=True)}
        ms.append({"name": name, "primitives": [{"attributes": at, "indices": put(idx.reshape(-1), 5125, "SCALAR", 34963)}]})
        nodes.append({"mesh": len(ms) - 1, "name": name})
    j = {"asset": {"version": "2.0", "generator": "godseed meshkit"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
         "nodes": nodes, "meshes": ms, "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4); blob += b"\0" * (-len(blob) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(blob)) + struct.pack("<I4s", len(js), b"JSON") + js
                + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))
