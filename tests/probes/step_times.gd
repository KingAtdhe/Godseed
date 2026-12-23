extends SceneTree
## When each foot comes down in the walk and the run of everyone who goes on foot (not shipped, 23 Dec 2026): seconds
## into the clip, measured on the lowest joints of each leg. Writes scripts/units/step_times.gd (Footsteps reads it), so
## nothing is measured in the game. Run it again after a walk or run clip changed:
## godot --headless --path . -s tests/probes/step_times.gd      CHECK=1: only compares with the file (pass/fail)
## Also prints the speed of the foot while it carries, against the pace the game plays the clip at.
const N := 120
const Tips := preload("res://tests/probes/foot_tips.gd")
const OUT := "res://scripts/units/step_times.gd"
var done := false


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	var rows := PackedStringArray()
	var bad := 0
	var ids: Array = ["Flameborn"]
	for g in [UnitDefs.TROOPS, UnitDefs.CHAMPIONS, UnitDefs.GODS, UnitDefs.SAPLINGS, UnitDefs.HOLLOW]:
		for k in g:
			if not k in ids:
				ids.append(k)
	for id in ids:
		var u: Unit = UnitDefs.make(id)
		root.add_child(u)
		var sk := Unit.find_skeleton(u.model) if u.model else null
		var r := u as RiggedUnit
		var ap := u.anim
		var clips := ["Walk", "Run"]
		if r and r.horse_anim:   # the horse's own two gaits
			ap = r.horse_anim
			sk = Unit.find_skeleton(r.horse)
			clips = [r._gaits[0], r._gaits[2]]
		elif u.unit_class == "cavalry":
			clips = ["Move"]
		if sk == null or (u.unit_class == "siege" and r == null):
			u.free()
			continue
		var parts := PackedStringArray()
		var line := "%-15s" % id
		for st in clips:
			if not ap.has_animation(u.clip_prefix + st):
				continue
			var got := _strikes(u, ap, sk, st)
			var t: PackedFloat32Array = got[0]
			if st == "Walk" and t.size() < 3 and ap == u.anim and absf(u.clip_length(st) - 2.33) < 0.02:   # the preset on legs that hardly leave the ground
				t = PackedFloat32Array([0.39, 1.0, 1.54, 2.09])
			var words := []
			for x in t:
				words.append("%.2f" % x)
			var pace := u.run_speed if st == "Run" else (u.move_speed / absf(float(u.clip_speed.get("Walk", 1.0))))
			if st == "Run" and r:
				pace = r._natural_run
			if ap != u.anim:
				pace = r._gaits[1 if st == clips[0] else 3]
			line += "  %s %s of %.2f s, foot %.2f m/s (pace %.2f)" % [st, "/".join(words), ap.get_animation(u.clip_prefix + st).length, got[1], pace]
			if not t.is_empty():
				parts.append("\"%s\": [%s]" % [st, ", ".join(words)])
		print(line)
		if not parts.is_empty():
			rows.append("\t\"%s\": {%s}," % [id, ", ".join(parts)])
		u.free()
	var text := "class_name StepTimes\nextends RefCounted\n## Seconds into the clip at which a foot comes down, for everyone who walks on feet. Written by\n" \
			+ "## tests/probes/step_times.gd; do not edit by hand.\n\nconst AT := {\n" + "\n".join(rows) + "\n}\n"
	if OS.get_environment("CHECK") != "":
		bad = 0 if FileAccess.get_file_as_string(OUT) == text else 1
		print("step_times: %s" % ("the file is up to date" if bad == 0 else "FAIL the file is old: run this probe without CHECK"))
	else:
		var f := FileAccess.open(OUT, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		print("wrote %d walkers" % rows.size())
	return true


## [times the feet come down, speed (m/s at 1x) of a foot on the ground]
func _strikes(u: Unit, u_anim: AnimationPlayer, sk: Skeleton3D, st: String) -> Array:
	var back := float(u.clip_speed.get(st, 1.0)) < 0.0     # a clip that plays backwards: its feet come down in that order
	var clip := u.clip_prefix + st
	var len := u_anim.get_animation(clip).length
	u_anim.play(clip, 0.0, 1.0)
	var frames := []
	for k in N:
		u_anim.seek(len * k / N, true)
		frames.append(Tips.pose(u, sk))
	var top := 0.0
	for p in frames[0]:
		top = maxf(top, p.y)
	var feet := []
	for i in frames[0].size():
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for fr in frames:
			lo = lo.min(fr[i])
			hi = hi.max(fr[i])
		if lo.y < top * 0.12 and hi.z - lo.z > top * 0.08 and hi.y - lo.y > top * 0.02:
			feet.append(i)
	feet = Tips.named(sk, feet)        # two legs: not the low hands and coat tails of the big ones
	var tips := feet.filter(func(i): return not feet.any(func(j): return Tips.parent(sk, j) == i))
	var out := []
	var speeds := []
	var hoof := st in ["trot", "gallop", "walk"] or (u is RiggedUnit and not (u as RiggedUnit)._gaits.is_empty())
	for i in tips:
		var chain := [i]           # the toe and the ankle above it: whichever is lower for its own rest touches first
		var h := PackedFloat32Array()
		if Tips.parent(sk, i) in feet:
			chain.append(Tips.parent(sk, i))
		var low := []
		for c in chain:
			var m := INF
			for fr in frames:
				m = minf(m, fr[c].y)
			low.append(m)
		for fr in frames:
			var y := INF
			for c in chain.size():
				y = minf(y, fr[chain[c]].y - low[c])
			h.append(y)
		var span := 0.0
		for y in h:
			span = maxf(span, y)
		var line := minf(span * 0.12, top * 0.012)
		for k in N:
			var a := h[k]
			var b := h[(k + 1) % N]
			var strikes := (a > line and b <= line) if not back else (a <= line and b > line)
			if hoof:   # a folded hoof can dip its toe on the way: it is down when it also goes back with the ground
				strikes = _goes_back(frames, i, k) and b <= line * 1.5 and not (_goes_back(frames, i, posmod(k - 1, N)) and a <= line * 1.5)
			if strikes:
				# only after it was well off the ground (a wobble while standing is no step)
				var away := 0.0
				for q in N / 5:
					away = maxf(away, h[posmod(k - q, N) if not back else (k + q) % N])
				if away > span * 0.35:
					out.append(fmod(len * (k + 0.5) / N, len))
			if h[k] < span * 0.04 and h[(k + 1) % N] < span * 0.04 and k < N - 1:
				speeds.append((frames[k + 1][i].z - frames[k][i].z) / (len / N) * (-1.0 if back else 1.0))
	out.sort()
	var one := PackedFloat32Array()      # two feet at once (a trot, twin toes) sound once
	var apart := maxf(len * 0.12, (0.21 if u.model_scale < 1.0 else 0.115) if hoof else 0.0)   # Sfx starts two steps no nearer than that (heavy ones 0.2 s)
	for x in out:
		if one.is_empty() or x - one[-1] > apart:
			one.append(x)
	if one.size() > 1 and one[0] + len - one[-1] < apart:
		one.remove_at(one.size() - 1)
	speeds.sort()
	return [one, speeds[speeds.size() / 2] if not speeds.is_empty() else 0.0]


func _goes_back(frames: Array, i: int, k: int) -> bool:
	return frames[(k + 1) % N][i].z > frames[k][i].z
