#!/usr/bin/env python3
"""Resize images embedded in GLB files in place (e.g. the city buildings' ORM maps to 512 px).

Godot extracts a GLB's images next to it on import and caps them with the project default (1024 px). Committing
per-image .import files to change that breaks a fresh clone: the glTF importer then skips extracting those images
and the model comes in untextured. So images that must be smaller are made smaller inside the GLB instead.

    python3 tools/textures/shrink_glb_images.py 512 _ORM art/city/*/SM_*.glb
"""
import io
import json
import struct
import sys

from PIL import Image


def shrink(path: str, size: int, suffix: str) -> int:
    data = open(path, "rb").read()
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
    changed = 0
    for img in js.get("images", []):
        if "bufferView" not in img or not img.get("name", "").endswith(suffix):
            continue
        b = blobs[img["bufferView"]]
        im = Image.open(io.BytesIO(b))
        if max(im.size) <= size:
            continue
        im = im.resize((size, size * im.size[1] // im.size[0]), Image.LANCZOS)
        out = io.BytesIO()
        im.save(out, "PNG", optimize=True)
        blobs[img["bufferView"]] = out.getvalue()
        img["mimeType"] = "image/png"
        changed += 1
    if not changed:
        return 0
    # repack the binary chunk (4-byte aligned views)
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
    return changed


if __name__ == "__main__":
    size, suffix = int(sys.argv[1]), sys.argv[2]
    for p in sys.argv[3:]:
        n = shrink(p, size, suffix)
        print(p, "resized", n)
