#!/bin/bash
# Imports the project on a fresh clone. GODOT=<godot binary> tools/import.sh   (default: godot)
#
# Safety net. Godot (4.3, and not tried again since) will not extract a GLB texture whose .import file already exists, so committed
# per-image .import files made the city buildings import untextured on a fresh clone. Those files are no longer
# committed (the city ORM maps are shrunk inside the GLBs instead, tools/textures/shrink_glb_images.py), so this
# normally does a plain import; if such files come back, it moves them aside for a first pass and re-imports.
#
# SLIM=1 (the APK workflow sets it) also makes the imported files small for the phone (tools/slim_import.gd, about
# 15 core-minutes the first time). Not needed to play or test on a computer.
set -u
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
shopt -s nullglob   # no match = nothing to move (the literal pattern used to cause a second import)
moved=()
for imp in art/city/*/SM_*_T_*.png.import; do
	png="${imp%.import}"
	if [ ! -f "$png" ]; then
		mv "$imp" "$imp.keep"
		moved+=("$imp")
	fi
done
"$GODOT" --headless --path . --import || true
for imp in "${moved[@]}"; do
	mv "$imp.keep" "$imp"
done
if [ ${#moved[@]} -gt 0 ]; then
	echo "import.sh: restored ${#moved[@]} committed texture import files, importing again"
	# the restored files carry their committed UIDs: re-import the city models so they point at those
	rm -f .godot/imported/SM_City*.glb-*.md5
	"$GODOT" --headless --path . --import || true
fi
if [ "${SLIM:-0}" = 1 ]; then
	"$GODOT" --headless --path . -s tools/slim_import.gd || { echo "import.sh: slimming FAILED, the export would be about 400 MB"; exit 1; }
fi
