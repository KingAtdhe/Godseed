#!/bin/bash
# What the PHONE shows, on this computer: tools/phone_view.sh <copy dir> [part of a path to slim, or nothing for all]
# Makes (or refreshes) a copy of the project out of links with its own .godot, runs tools/slim_import.gd there, puts the
# phone's textures (ASTC, EAC) under the names the PC loads, and writes an override.cfg with every setting Godot changes on a
# phone (*.mobile in project.godot). Run any picture probe in the copy: the software Vulkan here unpacks ASTC.
# (24 Dec 2026: until then every picture we judged had the PC's textures and soft shadows, the phone had neither.)
set -eu
SRC="$(cd "$(dirname "$0")/.." && pwd)"; DST="$1"; ONLY="${2:-}"
mkdir -p "$DST"
for f in "$SRC"/*; do ln -sfn "$f" "$DST/$(basename "$f")"; done
mkdir -p "$DST/.godot/imported"
cp -a "$SRC"/.godot/*.cfg "$SRC"/.godot/uid_cache.bin "$DST/.godot/"
# only what changed; hard links would let the slimming write into the original
cp -au "$SRC"/.godot/imported/. "$DST/.godot/imported/"
python3 - "$SRC/project.godot" > "$DST/override.cfg" <<'P'
import re, sys
mob = {"lights_and_shadows/directional_shadow/size": "2048", "lights_and_shadows/directional_shadow/soft_shadow_filter_quality": "0",
       "lights_and_shadows/positional_shadow/soft_shadow_filter_quality": "0", "lights_and_shadows/positional_shadow/atlas_size": "2048",
       "shading/overrides/force_vertex_shading": "true", "shading/overrides/force_lambert_over_burley": "true", "environment/glow/upscale_mode": "0"}
for m in re.finditer(r'^(\S+)\.mobile=(\S+)$', open(sys.argv[1]).read(), re.M):
    mob[m[1]] = m[2]
print("[rendering]\n" + "\n".join("%s=%s" % k for k in mob.items()))
P
cd "$DST"
ONLY="$ONLY" "${GODOT:-godot}" --headless --path . -s tools/slim_import.gd | tail -4
python3 - <<'P'
import glob, os, shutil
for f in glob.glob('.godot/imported/*.etc2.ctex'):
    pc = f.replace('.etc2.ctex', '.s3tc.ctex')
    if os.path.exists(pc) and open(f, 'rb').read(64) != open(pc, 'rb').read(64):
        shutil.copyfile(f, pc)
P
