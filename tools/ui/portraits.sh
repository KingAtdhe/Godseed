#!/bin/bash
# The interface's pictures of champions, gods, troops, the Hollow and the buildings, from today's models:
#   tools/ui/portraits.sh [ids or groups, comma separated: champs gods stages saplings seeds troops hollow buildings]
# Run it again after a model or its material changes (all of them: about 10 minutes on lavapipe), then tools/import.sh.
set -eu
cd "$(dirname "$0")/../.."
RAW="${RAW:-$(mktemp -d)}"
OUT="$RAW" SIZE="${SIZE:-1536}" IDS="${1:-champs,gods,saplings,seeds,stages,troops,hollow,buildings}" \
	xvfb-run -a "${GODOT:-godot}" --path . --fixed-fps 30 -s tools/ui/render_subjects.gd | grep "^shot"
python3 tools/ui/compose_portraits.py "$RAW"
python3 tools/ui/imports.py art/ui/portraits --lossy 0.92
for d in cards figures buildings; do python3 tools/ui/imports.py art/ui/$d --lossy 0.9; done
