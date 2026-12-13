#!/bin/bash
# Imports the project on a fresh clone. GODOT=<godot binary> tools/import.sh   (default: godot)
#
# The city building textures keep committed .import files (their size limits), but the PNGs themselves are
# extracted from the GLBs on import and are not in git. Godot 4.3 will not extract a texture whose .import file
# already exists, so on a fresh clone the buildings came out untextured. This moves those .import files aside
# for the first pass (Godot extracts the PNGs), puts them back, then imports again with the committed settings.
set -u
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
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
