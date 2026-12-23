extends SceneTree
## Snaps between clips (not shipped): for every rigged type and each change of clip (idle to walk, walk to attack,
## attack to death, cheer...), the largest step any joint takes in one frame (30 fps) during the change, against the
## largest step either clip takes on its own in the same window, and against the fastest step of its blow (the
## quickest motion a unit makes on purpose). A pop: over 1.5 x its clips and over 0.6 x its blow. BLENDS="0.15,0.25" tries
## cross-fades; without it the unit's own blend (`Unit.blend_for`) is used.
## IDS=Militia,Kael godot --headless --path . -s tests/probes/blend_probe.gd
const DT := 1.0 / 30.0
const WIN := 0.5
var done := false
## [from, to, seconds into `from` when the change comes ("end" = after it finished, "hit" = at the blow)]
const PAIRS := [["Idle", "Walk", 1.0], ["Walk", "Idle", 0.7], ["Walk", "Attack", 0.7], ["Idle", "Attack", 1.0],
		["Ready", "Attack", 0.5], ["Attack", "Ready", "end"], ["Attack", "Idle", "end"], ["Attack", "Walk", "end"],
		["Attack", "Death", "hit"], ["Walk", "Death", 0.7], ["Idle", "Cheer", 1.0], ["Attack", "Cheer", "end"],
		["Idle", "Skill", 1.0], ["Skill", "Idle", "end"], ["Idle", "Hit", 1.0], ["Hit", "Idle", "end"],
		["Idle", "Run", 1.0], ["Run", "Idle", 0.7], ["Walk", "Run", 0.7], ["Run", "Walk", 0.7], ["Run", "Attack", 0.7], ["Attack", "Run", "end"], ["Run", "Death", 0.7]]


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	var ids: Array = []
	for g in [UnitDefs.TROOPS, UnitDefs.CHAMPIONS, UnitDefs.GODS, UnitDefs.SAPLINGS, UnitDefs.HOLLOW]:
		ids += g.keys()
	if OS.get_environment("IDS") != "":
		ids = Array(OS.get_environment("IDS").split(","))
	var blends := []
	for b in OS.get_environment("BLENDS").split(",", false):
		blends.append(float(b))
	if blends.is_empty():
		blends = [-1.0]
	var worst := {}   # "from>to@blend" -> [ratio, id]
	var pops := 0
	for id in ids:
		var u: Unit = UnitDefs.make(id)
		root.add_child(u)
		if u.anim == null or Unit.find_skeleton(u.model) == null or u is SiegeUnit or (u is RiggedUnit and ((u as RiggedUnit).skel == null or (u as RiggedUnit).beast)):
			u.free()
			continue
		u.set_process(false)
		u.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var line := "%-14s" % id
		u.state = ""
		u.anim.stop()
		u.play("Attack", 0.0)
		u.anim.advance(0.0)
		var blow: float = float(_steps(u, Unit.find_skeleton(u.model), int(u.clip_length("Attack") / absf(float(u.clip_speed.get("Attack", 1.0))) / DT)).max()) / maxf(_height(u), 0.3) if u.has_state("Attack") else 0.05
		for p in PAIRS:
			if not u.has_state(p[0]) or not u.has_state(p[1]):
				continue
			line += " %s>%s" % [String(p[0]).left(2), String(p[1]).left(2)]
			for b in blends:
				var rr := _ratio(u, p[0], p[1], p[2], b)
				var r: float = rr[0]
				var f: float = rr[1] / blow
				var bad: float = minf(r / 1.5, f / 0.6)   # over 1 = a pop
				line += " %.1f/%.1f" % [r, f]
				var key := "%s>%s@%s" % [p[0], p[1], "own" if b < 0.0 else str(b)]
				if bad > float(worst.get(key, [0.0])[0]):
					worst[key] = [bad, id, r, f]
				if bad > 1.0:
					pops += 1
		print(line)
		u.free()
	var keys := worst.keys()
	keys.sort()
	for k in keys:
		print("worst %-26s %.2f (%s: %.1f x its clips, %.2f x its blow)" % [k, worst[k][0], worst[k][1], worst[k][2], worst[k][3]])
	print("pops: ", pops)
	return true


func _ratio(u: Unit, a: String, b: String, at: Variant, blend: float) -> Array:
	var sk := Unit.find_skeleton(u.model)
	var h := maxf(_height(u), 0.3)
	# b alone, from its start
	u.state = ""
	u.anim.stop()   # play() of the clip already playing goes on where it is
	u.play(b, 0.0)
	u.anim.advance(0.0)
	var alone: float = float(_steps(u, sk, int(WIN / DT)).max()) / h
	# a, then the change
	u.state = ""
	u.anim.stop()
	u.play(a, 0.0)
	u.anim.advance(0.0)
	var t: float
	if at is String and at == "end":
		t = u.clip_length(a) / absf(float(u.clip_speed.get(a, 1.0))) + 0.05
	elif at is String and at == "hit":
		t = u.hit_time
	else:
		t = float(at)
	var n := int(t / DT)
	if n > 16:
		u.anim.advance((n - 16) * DT)
		n = 16
	var before := _steps(u, sk, n)
	var steady := maxf(alone, (float(before.max()) if not before.is_empty() else 0.0) / h)
	if blend < 0.0 and u.has_method("blend_for"):
		blend = u.blend_for(a, b)
	u.play(b, blend)
	var during: float = float(_steps(u, sk, int(WIN / DT)).max()) / h
	return [during / maxf(steady, 0.004), during]


## The largest distance any joint moves in each of `n` frames (unit space).
func _steps(u: Unit, sk: Skeleton3D, n: int) -> Array:
	var prev := _pose(u, sk)
	var out := []
	for k in n:
		u.anim.advance(DT)
		var now := _pose(u, sk)
		var m := 0.0
		for i in now.size():
			m = maxf(m, now[i].distance_to(prev[i]))
		out.append(m)
		prev = now
	return out if not out.is_empty() else [0.0]


func _pose(u: Unit, sk: Skeleton3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in sk.get_bone_count():
		out.append(u.to_local(sk.global_transform * sk.get_bone_global_pose(i).origin))
	return out


## Height of the body in its rest pose (the hand-made troops are measured too, 23 Dec 2026).
func _height(u: Unit) -> float:
	var sk := Unit.find_skeleton(u.model)
	var top := 0.0
	for i in sk.get_bone_count():
		top = maxf(top, u.to_local(sk.global_transform * sk.get_bone_global_rest(i).origin).y)
	return top
