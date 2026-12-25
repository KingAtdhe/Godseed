#!/usr/bin/env python3
"""Writes the .import file of every interface picture that has none (or all of them with --all): kept whole, with mipmaps,
never block-compressed. python3 tools/ui/imports.py <folder under the project> [--all] [--lossy 0.9]
Godot fills in the uid and the paths at the next import."""
import glob, os, re, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
folder = sys.argv[1]
lossy = float(sys.argv[sys.argv.index("--lossy") + 1]) if "--lossy" in sys.argv else 0
PAR = """
compress/mode=%d
compress/high_quality=false
compress/lossy_quality=%s
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
""" % (1 if lossy else 0, lossy or 0.7)
for f in sorted(glob.glob(os.path.join(ROOT, folder, "*"))):
    if not f.endswith((".png", ".jpg", ".webp")):
        continue
    imp = f + ".import"
    if os.path.exists(imp) and "--all" not in sys.argv:
        continue
    rel = "res://" + os.path.relpath(f, ROOT)
    head = '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="%s"\n' % rel
    if os.path.exists(imp):
        head = open(imp).read().split("[params]")[0].rstrip() + "\n"
    open(imp, "w").write(head + "\n[params]\n" + PAR)
    print("import", rel)
