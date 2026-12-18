#!/bin/bash
# The download split for real, on a computer: exports the app and the extra pack as two PC packs (the same lists
# as the phone's "Android" and "Android pack" presets, plus tests/) and runs probes from the app pack alone, where
# the pack's files really are missing.
#   tools/pack_test.sh [out dir]      (default /tmp/godseed_packs; about 1 GB, a few minutes; behind the lock)
# Then e.g.:  godot --headless --main-pack <out>/app.pck --fixed-fps 30 -s res://tests/probes/monkey_probe.gd
#             PACK_FILE=<out>/more.zip godot --headless --main-pack <out>/app.pck -s res://tests/probes/pack_probe.gd
set -eu
GODOT="${GODOT:-godot}"
OUT="${1:-/tmp/godseed_packs}"
cd "$(dirname "$0")/.."
mkdir -p "$OUT"
cp export_presets.cfg "$OUT/export_presets.cfg.keep"
trap 'cp "$OUT/export_presets.cfg.keep" export_presets.cfg; rm -f pack_version.txt' EXIT
python3 - "$OUT" <<'EOF'
import re, sys
out = sys.argv[1]
t = open("export_presets.cfg").read()
opts = '\n\nbinary_format/architecture="x86_64"\ntexture_format/s3tc_bptc=true\ntexture_format/etc2_astc=false\n'
for i, (n, name, path) in enumerate([(0, "PC app", "app.pck"), (1, "PC more", "more.zip")]):
    h = re.search(r"\[preset\.%d\]\n(.*?)\n\[preset\.%d\.options\]" % (n, n), t, re.S).group(1)
    h = re.sub(r'name="[^"]*"', 'name="%s"' % name, h, count=1)
    h = re.sub(r'platform="[^"]*"', 'platform="Linux"', h, count=1)
    h = re.sub(r'export_path="[^"]*"', 'export_path="%s/%s"' % (out, path), h, count=1)
    h = h.replace('"addons/*, tests/*, ', '"addons/*, ')
    t += "\n[preset.%d]\n\n%s\n\n[preset.%d.options]%s" % (i + 2, h, i + 2, opts)
open("export_presets.cfg", "w").write(t)
EOF
"$GODOT" --headless --path . --export-pack "PC more" "$OUT/more.zip" > "$OUT/more.log" 2>&1
# as the workflow does: the app carries the pack's sha256 and size (then the file goes, or the editor would fetch)
echo "$(sha256sum "$OUT/more.zip" | cut -d' ' -f1) $(stat -c %s "$OUT/more.zip")" > pack_version.txt
"$GODOT" --headless --path . --export-pack "PC app" "$OUT/app.pck" > "$OUT/app.log" 2>&1
rm -f pack_version.txt
ls -la "$OUT"/app.pck "$OUT"/more.zip
