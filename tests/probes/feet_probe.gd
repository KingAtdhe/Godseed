extends SceneTree
## Feet speed (m/s at 1x) of every walk-like clip of a unit, and its hips' drift (not shipped).
## IDS=UmbraSapling godot --headless --path . -s tests/probes/feet_probe.gd
const N := 90
var done := false


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	for id in OS.get_environment("IDS").split(","):
		var u: Unit = UnitDefs.make(id)
		root.add_child(u)
		var ap: AnimationPlayer = u.anim
		var sk := Unit.find_skeleton(u.model)
		if u is RiggedUnit and (u as RiggedUnit).horse:
			ap = (u as RiggedUnit).horse_anim
			sk = Unit.find_skeleton((u as RiggedUnit).horse)
		var line := "%-14s move %.2f rate %.2f nat %.2f |" % [id, u.move_speed, float(u.clip_speed.get(u._move_state(), 1.0)), (u as RiggedUnit)._natural_walk if u is RiggedUnit else 0.0]
		for c in ap.get_animation_list():
			if c.trim_prefix(u.clip_prefix).to_lower() in ["walk", "run", "march", "move"] or ap.get_animation_list().size() < 4:
				line += " %s %.2f (len %.2f)" % [c, _feet(u, sk, ap, c), ap.get_animation(c).length]
		print(line)
		u.free()
	return true


## Speed (m/s, clip at 1x) at which the lowest foot travels backwards.
func _feet(u: Unit, sk: Skeleton3D, ap: AnimationPlayer, clip: String) -> float:
	ap.play(clip, 0.0, 1.0)
	var len := ap.get_animation(clip).length
	var frames := []
	for k in N + 1:
		ap.seek(len * k / N * 0.9999, true)
		var now := PackedVector3Array()
		for i in sk.get_bone_count():
			now.append(u.to_local(sk.global_transform * sk.get_bone_global_pose(i).origin))
		frames.append(now)
	# the bones that swing back and forth near the ground are the feet
	var feet := []
	var top := 0.0
	for p in frames[0]:
		top = maxf(top, p.y)
	for i in sk.get_bone_count():
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for fr in frames:
			lo = lo.min(fr[i])
			hi = hi.max(fr[i])
		if lo.y < top * 0.12 and hi.z - lo.z > top * 0.08:
			feet.append(i)
	if feet.is_empty():
		return 0.0
	var v := []
	for k in range(1, N + 1):
		var low: int = feet[0]
		for i in feet:
			if frames[k][i].y < frames[k][low].y:
				low = i
		v.append((frames[k][low].z - frames[k - 1][low].z) / (len / N))
	v.sort()
	return v[v.size() / 2]
