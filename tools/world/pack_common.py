"""What paint_world.py and paint_city.py share: instances as half floats per chunk, props merged per square, raw meshes."""
import json
import numpy as np
from meshkit import Mesh, rot

ALIAS = {"oak1": "oak0", "pine1": "pine0", "peak2": "peak1", "cliff1": "cliff0", "boulder1": "boulder0", "bush2": "bush"}
COVER = {"tuft": (4, .95, .62), "tall": (5, 1.0, .82), "reed": (6, 1.0, 1.5), "fern": (9, 1.1, .72), "flower": (8, .95, .72), "flower2": (12, .95, .72), "twig": (13, 1.2, 1.0)}


def kind_of(g):
    if g.startswith(("oak", "pine", "cypress", "dead")): return "tree"
    if g.startswith(("peak", "cliff", "slab", "boulder", "stones")): return "rock"
    return "crop" if g in ("wheat", "cabbage") else str(g)


def simplify(inst):
    """Fewer kinds, fewer draws: turning and stretching make the variety; all ground cover becomes one kind."""
    for a, b in ALIAS.items(): inst[b] = inst.get(b, []) + inst.pop(a, [])
    cov = []
    for g, (cl, w, h) in COVER.items():
        for r in inst.pop(g, []):
            r = list(r)
            for q in range(3): r[3 + q * 3] *= w; r[4 + q * 3] *= h; r[5 + q * 3] *= w
            r[17] = cl; cov.append(r)
    inst["cover"] = cov
    return {str(k): v for k, v in inst.items() if v}


def rows(S, c, grow=1.0):
    o = np.zeros((len(S), 20), np.float32); p = S[:, :3] - c; B = S[:, 3:12] * grow
    o[:, 0:3] = B[:, 0:3]; o[:, 3] = p[:, 0]; o[:, 4:7] = B[:, 3:6]; o[:, 7] = p[:, 1]; o[:, 8:11] = B[:, 6:9]; o[:, 11] = p[:, 2]; o[:, 12:15] = S[:, 12:15]; o[:, 15] = 1; o[:, 16:20] = S[:, 15:19]
    return o.astype(np.float16).tobytes()


class Raw:
    """Welded meshes, one after the other, for pack_world.gd."""
    def __init__(self): self.kb = bytearray(); self.idx = []

    def add(self, name, a):
        key = np.concatenate([np.round(a["p"], 3), np.round(a["n"], 2), np.round(a["u"], 3), np.round(a["u2"], 3), np.round(np.clip(a["c"], 0, 1) * 255)], 1)
        _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); order = np.argsort(first); rank = np.empty_like(order); rank[order] = np.arange(len(order)); first = first[order]
        self.idx.append({"name": name, "nv": len(first), "ni": len(a["i"]), "off": len(self.kb)})
        ii = rank[inv[a["i"]]].reshape(-1, 3)[:, [0, 2, 1]]   # Godot's fronts are clockwise
        for q in ("p", "n", "u", "u2", "c"): self.kb.extend(a[q][first].astype("<f4").tobytes())
        self.kb.extend(ii.astype("<i4").tobytes())


HOUSE = ("cottage0", "cottage1", "house0", "house1", "barn")


def write(out, name, inst, props, K, CH, PCH, extra=None, kits=(), whole=(), y=None):
    r = np.random.default_rng(1); inst = simplify(inst); blob = bytearray(); chunks = []
    for g in sorted(inst):
        A = np.array(inst[g], np.float64); cs = CH.get(kind_of(g), 64.0); key = np.floor(A[:, [0, 2]] / cs).astype(int)
        for kx, kz in sorted(set(map(tuple, key))):
            S = A[(key[:, 0] == kx) & (key[:, 1] == kz)]; S = S[r.permutation(len(S))]; c = np.array([(kx + .5) * cs, 0, (kz + .5) * cs])
            chunks.append({"g": g, "k": kind_of(g), "at": [float(c[0]), float(c[2])], "off": len(blob), "n": len(S)}); blob.extend(rows(S, c))
    for g, pick in whole:
        S = np.array(inst[g], np.float64); S = S[r.permutation(len(S))[:int(len(S) * pick)]]
        chunks.append({"g": g, "k": "whole", "at": [0., 0.], "off": len(blob), "n": len(S)}); blob.extend(rows(S, np.zeros(3), 1.1 if pick < 1 else 1.0))
    merged = {}
    for n, x, yy, z, ry, s, t in props:
        k = (int(np.floor(x / PCH)), int(np.floor(z / PCH))); c = ((k[0] + .5) * PCH, (k[1] + .5) * PCH); m = merged.setdefault(k, [Mesh(), Mesh()]); M = rot("y", ry); at = (x - c[0], yy, z - c[1])
        m[0].add(K.KIT_PROP[n], at, M=M, s=s, col=t)
        if n in HOUSE: m[1].add(K.KIT_PROP["house_far"], at, M=M, s=s * (1.25 if n == "barn" else 1), col=(.95, .85, .6) if n in ("cottage0", "barn") else t)
        elif n in ("windmill", "volcano", "waystone", "shrinelet", "jetty", "pillar", "stall0", "stall1", "stall2", "tent"): m[1].add(K.KIT_PROP[n], at, M=M, s=s, col=t)
    raw = Raw(); pl = []
    for kit in kits:
        for n, m in kit.items(): raw.add(n, m.arrays())
    for k, ab in merged.items():
        for lod, m in enumerate(ab):
            if m.nv: nm = f"{name}_{k[0]}_{k[1]}_{lod}"; pl.append({"m": nm, "at": [(k[0] + .5) * PCH, (k[1] + .5) * PCH], "far": lod}); raw.add(nm, m.arrays())
    open(f"{out}/{name}.bin", "wb").write(bytes(blob)); open(f"{out}/{name}_mesh.bin", "wb").write(bytes(raw.kb))
    json.dump({"chunks": chunks, "props": pl, "meshes": raw.idx, **(extra or {})}, open(f"{out}/{name}.json", "w"))
    tot = {}
    for c in chunks: tot[c["g"] + ("*" if c["k"] == "whole" else "")] = tot.get(c["g"] + ("*" if c["k"] == "whole" else ""), 0) + c["n"]
    print(name, tot, "chunks", len(chunks), "bytes", len(blob), "props", len(props), "near tris", sum(m[0].tris for m in merged.values()), "far", sum(m[1].tris for m in merged.values()), "squares", len(merged))
