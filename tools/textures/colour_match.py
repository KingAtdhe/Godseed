#!/usr/bin/env python3
"""Colour-match the city buildings to the art direction ("GODSEED — Art direction" doc, Palette): one shared
brightness and saturation, warm greys, red and orange roofs pulled toward the Ember terracotta (#B5482E).

Reads each building's 1024 px source (art/city/<b>/textures/T_*_BC.png, never changed), grades it, and writes the
result at 1024 px into the image of the same name inside the GLB (so a fresh clone imports it, no .import files).

    python3 tools/textures/colour_match.py              # all buildings
    python3 tools/textures/colour_match.py barracks     # one
    python3 tools/textures/colour_match.py --sheet out.png   # before/after sheet only, GLBs untouched

Domain buildings keep their own identity colours (greatforge, stormharbor, groveofbeasts, ossuary, hall_of_law):
they get the brightness / saturation pull at half strength and no roof shift.
"""
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CITY = ROOT / "art" / "city"
SIZE = 1024

TARGET_L = 0.34          # mean value of the used texels
TARGET_S = 0.40          # mean saturation
PULL = 0.65              # 0 = leave, 1 = force to target
TERRACOTTA_H = 11.0 / 360.0
ROOF_PULL = 0.55
DOMAIN = {"greatforge", "stormharbor", "groveofbeasts", "ossuary", "hall_of_law"}


def rgb_to_hsv(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx = a.max(-1)
    mn = a.min(-1)
    d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    rr = m & (mx == r)
    gg = m & (mx == g) & ~rr
    bb = m & ~rr & ~gg
    h[rr] = ((g - b)[rr] / d[rr]) % 6
    h[gg] = (b - r)[gg] / d[gg] + 2
    h[bb] = (r - g)[bb] / d[bb] + 4
    h = h / 6.0
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0)
    return np.stack([h, s, mx], -1)


def hsv_to_rgb(hsv):
    h, s, v = hsv[..., 0] * 6.0, hsv[..., 1], hsv[..., 2]
    i = np.floor(h).astype(int) % 6
    f = h - np.floor(h)
    p = v * (1 - s)
    q = v * (1 - s * f)
    t = v * (1 - s * (1 - f))
    out = np.zeros(hsv.shape)
    for k, (a, b, c) in enumerate([(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]):
        m = i == k
        out[..., 0][m], out[..., 1][m], out[..., 2][m] = a[m], b[m], c[m]
    return out


def grade(img: Image.Image, name: str) -> Image.Image:
    a = np.asarray(img.convert("RGB")).astype(np.float64) / 255.0
    used = a.max(-1) > 0.035                       # skip the black atlas padding
    hsv = rgb_to_hsv(a)
    lum = a @ np.array([0.3, 0.59, 0.11])
    k = PULL * (0.5 if name in DOMAIN else 1.0)
    # value: a gentle power curve moves the mean toward the target without crushing either end
    mean_l = float(lum[used].mean())
    gamma = (np.log(TARGET_L) / np.log(mean_l)) ** k if 0.02 < mean_l < 0.98 else 1.0
    v = np.clip(hsv[..., 2], 0, 1) ** gamma
    # saturation: scale toward the target
    mean_s = float(hsv[..., 1][used].mean())
    s = np.clip(hsv[..., 1] * (TARGET_S / max(mean_s, 0.05)) ** k, 0, 1)
    h = hsv[..., 0].copy()
    if name not in DOMAIN:
        # roofs and cloth: saturated reds and oranges lean to terracotta
        dh = ((h - TERRACOTTA_H + 0.5) % 1.0) - 0.5
        roof = (np.abs(dh) < 0.045) & (s > 0.42)  # true reds only: wood and straw sit higher (25-45 deg)
        w = ROOF_PULL * np.clip((s - 0.42) / 0.2, 0, 1) * roof
        h = (h - dh * w) % 1.0
        # neutral greys and stone lean warm, never blue
        grey = np.clip((0.16 - s) / 0.16, 0, 1)
        h = np.where(grey > 0, h * (1 - grey) + 0.09 * grey, h)
        s = s + 0.05 * grey
        blue = ((h > 0.5) & (h < 0.7) & (s < 0.35)).astype(float)
        s = s * (1 - 0.5 * blue)
    out = hsv_to_rgb(np.stack([h, s, v], -1))
    out = np.where(used[..., None], out, a)
    return Image.fromarray(np.clip(out * 255 + 0.5, 0, 255).astype(np.uint8), "RGB")


def write_into_glb(path: Path, image_name: str, im: Image.Image) -> bool:
    data = path.read_bytes()
    magic, version, _ = struct.unpack("<4sII", data[:12])
    assert magic == b"glTF" and version == 2, path
    off = 12
    chunks = []
    while off < len(data):
        ln, typ = struct.unpack("<I4s", data[off:off + 8])
        chunks.append((typ, data[off + 8:off + 8 + ln]))
        off += 8 + ln
    js = json.loads(chunks[0][1])
    bin_ = chunks[1][1]
    views = js["bufferViews"]
    blobs = [bin_[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]] for v in views]
    hit = False
    for img in js.get("images", []):
        if img.get("name") == image_name and "bufferView" in img:
            buf = io.BytesIO()
            im.save(buf, "PNG", optimize=True)
            blobs[img["bufferView"]] = buf.getvalue()
            img["mimeType"] = "image/png"
            hit = True
    if not hit:
        return False
    packed = bytearray()
    for v, b in zip(views, blobs):
        while len(packed) % 4:
            packed.append(0)
        v["byteOffset"] = len(packed)
        v["byteLength"] = len(b)
        packed += b
    while len(packed) % 4:
        packed.append(0)
    js["buffers"][0]["byteLength"] = len(packed)
    jb = json.dumps(js, separators=(",", ":")).encode()
    jb += b" " * ((4 - len(jb) % 4) % 4)
    total = 12 + 8 + len(jb) + 8 + len(packed)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total))
        f.write(struct.pack("<I4s", len(jb), b"JSON") + jb)
        f.write(struct.pack("<I4s", len(packed), b"BIN\x00") + bytes(packed))
    return True


def buildings(only):
    """(name, source colour map, GLB) for every building model, grand versions included (SM_City<X>Grand.glb with
    textures/T_City<X>Grand_BC.png); `only` matches the folder name or the folder name + "grand"."""
    for d in sorted(CITY.iterdir()):
        if not (d / "textures").is_dir():
            continue
        for glb in sorted(d.glob("SM_*.glb")):
            if glb.stem.endswith("_far"):
                continue
            src = d / "textures" / ("T_" + glb.stem[3:] + "_BC.png")
            if not src.exists():
                continue
            key = d.name + ("grand" if glb.stem.endswith("Grand") else "")
            if not only or key in only or (d.name in only and not glb.stem.endswith("Grand")):
                yield d.name, src, glb


def main() -> None:
    args = sys.argv[1:]
    sheet = None
    if "--sheet" in args:
        i = args.index("--sheet")
        sheet = args[i + 1]
        del args[i:i + 2]
    tiles = []
    for name, src, glb in buildings(set(args)):
        im = Image.open(src)
        out = grade(im, name).resize((SIZE, SIZE * im.size[1] // im.size[0]), Image.LANCZOS)
        if sheet:
            tiles.append((im.convert("RGB").resize((160, 160)), out.resize((160, 160))))
            continue
        ok = write_into_glb(glb, src.stem, out)
        print(f"{name:14s} {'graded' if ok else 'NO IMAGE ' + src.stem}")
    if sheet:
        cols = 6
        s = Image.new("RGB", (cols * 330, ((len(tiles) + cols - 1) // cols) * 165), "white")
        for i, (a, b) in enumerate(tiles):
            x, y = (i % cols) * 330, (i // cols) * 165
            s.paste(a, (x, y))
            s.paste(b, (x + 162, y))
        s.save(sheet)
        print(sheet)


if __name__ == "__main__":
    main()
