#!/bin/sh
# Dumps the game's rules to server/rules/rules.json (or to $1). Works in a checkout without the art: the scripts are
# copied to a scratch project first, so nothing here depends on imported models.
#   GODOT=/path/to/godot server/tools/export_rules.sh [out.json]
set -eu
here=$(cd "$(dirname "$0")/../.." && pwd)
out=${1:-$here/server/rules/rules.json}
case $out in /*) ;; *) out=$PWD/$out ;; esac
GODOT=${GODOT:-/home/claude/godot/Godot_v4.3-stable_linux.x86_64}
[ -x "$GODOT" ] || { echo "Godot not found: set GODOT" >&2; exit 3; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -r "$here/scripts" "$here/project.godot" "$tmp/"
[ -d "$here/lang" ] && cp -r "$here/lang" "$tmp/"
mkdir "$tmp/tools"
cp "$here/tools/export_rules.gd" "$tmp/tools/"
sed -i '/^\[editor_plugins\]/,/^enabled/d' "$tmp/project.godot"
export XDG_DATA_HOME="$tmp/data"
log=$tmp/log
"$GODOT" --headless --path "$tmp" --import >"$log" 2>&1 || true
rm -f "$out"
timeout 120 "$GODOT" --headless --path "$tmp" -s tools/export_rules.gd -- "$out" >"$log" 2>&1 || true
[ -s "$out" ] || { grep -E "ERROR|cannot" "$log" | head -20 >&2; exit 1; }
