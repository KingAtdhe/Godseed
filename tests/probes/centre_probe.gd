extends SceneTree
## Does everyone walk, run and stand where he is? (not shipped, pass/fail, 23 Dec 2026.) How far ahead (+) of the unit's own
## place its hips are on average in each looping clip: more than 0.35 m of a body of 1.8 m counts as a failure (his
## shadow, his ring and those behind him are where the unit is).
var done := false


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	var bad := 0
	for id in UnitDefs.TROOPS.keys() + UnitDefs.CHAMPIONS.keys() + UnitDefs.GODS.keys() + UnitDefs.SAPLINGS.keys() + UnitDefs.HOLLOW.keys():
		var u: Unit = UnitDefs.make(id)
		root.add_child(u)
		var sk := Unit.find_skeleton(u.model) if u.model else null
		var hips := -1
		if sk:
			for i in sk.get_bone_count():
				if sk.get_bone_name(i).ends_with("Hips"):
					hips = i
		if hips < 0 or (u is RiggedUnit and (u as RiggedUnit).horse):
			u.free()
			continue
		var line := "%-15s" % id
		var tall := maxf(u.bar_height - 0.3, 1.0) / 1.8
		for st in ["Idle", "Walk", "Run"]:
			if not u.has_state(st):
				continue
			var mean := Vector3.ZERO
			var clip: String = u.clip_prefix + st
			u.anim.play(clip, 0.0, 1.0)
			for k in 20:
				u.anim.seek(u.clip_length(st) * k / 20.0, true)
				mean += u.to_local(sk.global_transform * sk.get_bone_global_pose(hips).origin) / 20.0
			var off := absf(mean.z) > 0.35 * tall or absf(mean.x) > 0.4 * tall
			bad += 1 if off else 0
			line += "  %s ahead %+.2f aside %+.2f%s" % [st, -mean.z, mean.x, " FAIL" if off else ""]
		print(line)
		u.free()
	print("centre_probe: %d failed" % bad)
	return true
