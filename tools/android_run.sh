#!/bin/bash
# Plays the game on a running Android emulator by touch and takes pictures (.github/workflows/android-run.yml).
#   tools/android_run.sh <apk, x86_64, debug> <files: map.dat, battle.dat, taps.txt from android_run_files.gd> <out dir>
# A new realm: title, opening (left with Android's back button), the gods' cards, the first city; away and back again.
# A realm of day 20: the island, its city, the island. A raid at the gates: the battle.
# Fails when the game crashes, stops answering, reports a script or shader error, or shows an empty picture; everything is
# tried before that, so that one run tells as much as it can. Out: NN_name.png, logcat.txt, result.txt.
set -u
APK=$1; FILES=$2; OUT=$3
PKG=com.kingatdhe.godseed
SIZE=${SIZE:-1280x576}          # landscape; small, because the processor draws every pixel here
W=${SIZE%x*}; H=${SIZE#*x}
mkdir -p "$OUT"
LOG=$OUT/logcat.txt
RES=$OUT/result.txt
: > "$RES"
bad=0
n=0

say() { echo "$*" | tee -a "$RES"; }
fail() { say "FAIL $*"; bad=1; }

# wait_for <pattern> <seconds> <from line>: true once a line of the log after that one has it
wait_for() {
	local t=0
	while [ $t -lt "$2" ]; do
		tail -n +"$3" "$LOG" | grep -qE "$1" && return 0
		sleep 2; t=$((t + 2))
	done
	return 1
}
here() { echo $(($(wc -l < "$LOG") + 1)); }
alive() { [ -n "$(adb shell pidof $PKG | tr -d '\r')" ]; }

shot() {   # <name> [any: a dark picture is fine]
	n=$((n + 1))
	local f; f=$OUT/$(printf %02d $n)_$1.png
	adb exec-out screencap -p > "$f"
	python3 - "$f" "${2:-}" <<-'P' | tee -a "$RES"
		import sys
		from PIL import Image, ImageStat
		try:
		    im = Image.open(sys.argv[1]).convert("L")
		except Exception as e:
		    print("FAIL %s: no picture (%s)" % (sys.argv[1], e)); sys.exit()
		s = ImageStat.Stat(im)
		empty = s.stddev[0] < 6 and not sys.argv[2]
		print("%s %s: %dx%d, light %.0f, contrast %.0f" % ("FAIL empty picture" if empty else "shot", sys.argv[1].split("/")[-1], *im.size, s.mean[0], s.stddev[0]))
	P
}

tap() {   # <name in taps.txt>
	local x y
	read -r x y < <(awk -v n="$1" '$1 == n {print $2, $3}' "$FILES/taps.txt")
	adb shell input tap $((x * W / 1000)) $((y * H / 1000))
}

# where every thread of the game stands (the emulator lets us be root)
stacks() {
	local p; p=$(adb shell pidof $PKG | tr -d '\r')
	[ -n "$p" ] && { echo "== $(date) pid $p"; timeout 60 adb shell su 0 debuggerd -b "$p"; } >> "$OUT/stacks.txt" 2>&1
}

# tap_to <name> <scene> <seconds a try>: taps until the game has opened that scene (three tries)
tap_to() {
	local from; from=$(here)
	for _ in 1 2 3; do
		tap "$1"
		if wait_for "SCENE res://scenes/.*$2.tscn" "$3" "$from"; then return 0; fi
	done
	fail "a tap on '$1' did not open $2"
	shot "stuck_$1" any
	stacks
	return 1
}

start() {
	local from; from=$(here)
	adb shell am start -W -n $PKG/com.godot.game.GodotAppLauncher | tee -a "$RES"
	if ! wait_for "SCENE res://scenes/ui/Title.tscn" 240 "$from"; then fail "the title did not open"; return 1; fi
	sleep 15
}

realm() {   # <save file>: the game anew with this realm; graphics Low and no fades, to get along on a processor
	adb shell am force-stop $PKG
	adb shell run-as $PKG mkdir -p files
	adb shell run-as $PKG sh -c "'cat > files/save.dat'" < "$FILES/$1"
	printf '[video]\nquality="low"\nauto=false\nmid=false\n[access]\nlanguage="en"\nreduce_motion=true\n' \
		| adb shell run-as $PKG sh -c "'cat > files/settings.cfg'"
	adb shell run-as $PKG ls -la files | tee -a "$RES"
}

# --- the phone
adb wait-for-device
adb shell getprop ro.build.version.sdk | sed 's/^/Android API /' | tee -a "$RES"
adb shell getconf PAGE_SIZE | sed 's/^/memory page /' | tee -a "$RES"
adb shell wm size "${H}x${W}"
adb shell wm density 200
adb shell settings put global window_animation_scale 0
adb shell settings put secure immersive_mode_confirmations confirmed
adb logcat -c || true
adb logcat -v time > "$LOG" &
LOGCAT=$!
adb install -g "$APK" | tee -a "$RES"
adb shell pm list packages | grep -q "$PKG" || fail "not installed"

# --- known colours: what this renderer makes of them (tests/probes/android_chart.gd)
say "== colour chart"
adb shell run-as $PKG mkdir -p files
echo res://emu/AndroidChart.tscn | adb shell run-as $PKG sh -c "'cat > files/open.txt'"
from=$(here)
adb shell am start -W -n $PKG/com.godot.game.GodotAppLauncher > /dev/null
wait_for "CHART done" 240 "$from" || fail "the colour chart did not finish"
grep -o "CHART .*" "$LOG" | tee -a "$RES"
python3 - "$RES" <<-'P' | tee -a "$RES"
	import re, sys
	v = {m[0]: tuple(map(int, m[1:])) for m in re.findall(r"^CHART (\w+) +(\d+) +(\d+) +(\d+)\s*$", open(sys.argv[1]).read(), re.M)}
	right, raw = (94, 140, 58), (163, 196, 131)          # the picture as colour, and what comes out when sRGB is forgotten
	near = lambda a, b: max(abs(x - y) for x, y in zip(a, b)) <= 8
	for k in ("rgb8", "etc2", "astc4", "astc8"):
	    c = v.get("tex_%s_srgb" % k)
	    if c:
	        print("colours in %s: %s" % (k, "right" if near(c, right) else "WRONG, sRGB is forgotten" if near(c, raw) else "WRONG %s" % (c,)))
P
adb shell am force-stop $PKG

# --- a new realm
say "== a new realm"
if start; then
	shot title
	if tap_to new_realm ui/Intro 60; then
		sleep 6
		shot opening any
		adb shell input keyevent KEYCODE_BACK      # Android's back button skips the opening; a game that ignores it stays there
		sleep 8
		shot cards
		tap card
		sleep 5
		shot card_picked
		if tap_to plant city/City 180; then
			sleep 40
			shot first_city
			adb shell input keyevent KEYCODE_HOME    # away, and back by the launcher
			sleep 10
			adb shell am start -W -n $PKG/com.godot.game.GodotAppLauncher | tee -a "$RES"
			sleep 20
			alive || fail "gone after coming back"
			shot city_after_home
		fi
	fi
fi
# --- a realm of day 20
say "== day 20"
realm map.dat
if start; then
	shot title_continue
	if tap_to continue world/WorldMap 150; then
		sleep 45
		shot island
		tap corner      # the city's card
		sleep 25
		shot city_card
		if tap_to enter_city city/City 240; then
			sleep 40
			shot city
		fi
	fi
fi
# --- the battle: the raid comes by itself. On a phone with a camera hole at one short side: the picture has to stay beside it
# (addons/local_notification, ScreenEdges). Switched on before the start, since it makes Android start a running app anew.
say "== a raid, with a camera hole"
adb shell am force-stop $PKG
adb shell cmd overlay enable com.android.internal.display.cutout.emulation.tall || say "NOTE no camera hole to try on this image"
sleep 15
realm battle.dat
if start; then
	from=$(here)
	if tap_to continue world/WorldMap 150; then
		if wait_for "SCENE res://scenes/game/Battlefield.tscn" 300 "$from"; then
			sleep 40
			shot battle
			sleep 40
			shot battle_later
		else
			fail "the battle did not open"
			shot no_battle
		fi
	fi
	alive || fail "gone at the end"
fi

# --- what the log says
sleep 3
adb shell dumpsys window displays 2>/dev/null | grep -m2 -oE "displayCutout=.{0,160}" | tee -a "$RES"
kill $LOGCAT
adb shell am force-stop $PKG
grep -E "Godot Engine v|Vulkan [0-9.]+ - |OpenGL API" "$LOG" | sed 's/^[^)]*): //' | sort -u | head -5 | tee -a "$RES"
if ! grep -q "Vulkan [0-9.]* - Forward Mobile" "$LOG"; then
	say "NOTE not drawn with Vulkan and the Mobile renderer: the pictures say little about a phone"
fi
grep -E "FATAL EXCEPTION|Fatal signal|ANR in $PKG|SCRIPT ERROR|SHADER ERROR|Parse Error" "$LOG" | sort | uniq -c | sort -rn | head -20 > "$OUT/errors.txt"
if [ -s "$OUT/errors.txt" ]; then fail "errors in the log:"; tee -a "$RES" < "$OUT/errors.txt"; fi
say "other engine errors: $(grep -cE 'godot.*(ERROR|USER ERROR)' "$LOG")"
grep -E 'godot.*ERROR' "$LOG" | sed 's/^[^)]*): //' | sort | uniq -c | sort -rn | head -15 | tee -a "$RES"
grep -q "^FAIL" "$RES" && bad=1
say "$([ $bad = 0 ] && echo PASSED || echo FAILED)"
exit $bad
