extends SceneTree
## Measures motion, no pictures (not shipped). For every unit that fights: when the weapon (or the bone that reaches
## furthest) is furthest forward and fastest in the Attack clip against `hit_time`; and how fast the foot on the
## ground goes back in the walk clip against the ground speed (slip = share of the step that slides).
## Each unit is built twice: the second one shares the first one's clips (their walks once ran at 2.5x).
## IDS=Militia,Kael godot --headless --path . -s tests/probes/motion_probe.gd
const N := 90
const SWING := 0.25   # s round the fastest moment of a blow in which its reach is looked for
const Tips := preload("res://tests/probes/foot_tips.gd")
var ids: Array = []
var done := false


func _initialize() -> void:
	ids = UnitDefs.TROOPS.keys() + UnitDefs.CHAMPIONS.keys() + UnitDefs.GODS.keys() + UnitDefs.SAPLINGS.keys() + UnitDefs.HOLLOW.keys()
	if OS.get_environment("IDS") != "":
		ids = Array(OS.get_environment("IDS").split(","))


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	var bad := 0
	for id in ids:
		var first: Unit = UnitDefs.make(id)
		root.add_child(first)
		var u: Unit = UnitDefs.make(id)
		root.add_child(u)
		var line := "%-14s" % id
		if u is RiggedUnit and not (u as RiggedUnit).beast and (u as RiggedUnit).horse == null and u.has_state("Death"):
			# the dead lie on the ground: the hips and head of the last frame, as a share of the height
			var sd := (u as RiggedUnit).skel
			u.play("Death", 0.0)
			u.anim.seek(u.clip_length("Death") * 0.999, true)
			var hp := u.to_local(sd.global_transform * sd.get_bone_global_pose(sd.find_bone("mixamorig_Hips")).origin).y
			var low := INF
			for i in sd.get_bone_count():
				low = minf(low, u.to_local(sd.global_transform * sd.get_bone_global_pose(i).origin).y)
			line += " dead: hips %.2f m, lowest joint %.2f m;" % [hp, low]
		if u.has_state("Attack"):
			var b := _blow(u)
			var off: float = u.hit_time - float(b["peak"])
			if absf(off) > 0.1:
				bad += 1
			line += " len %.2f rate %.2f hit %.2f | furthest %.2f (%s %.2f m, start %.2f) fastest %.2f | off %+.2f%s" % [u.clip_length("Attack"),
					u.clip_speed.get("Attack", 1.0), u.hit_time, b["peak"], b["who"], b["reach"], b["start"], b["fast"], off, "  shoots" if u.ranged else ""]
		var mv := u._move_state()
		if u.has_state(mv) and u.move_speed > 0.0:
			var sk: Skeleton3D = null
			var ap: AnimationPlayer = u.anim
			var clip := u.clip_prefix + mv
			if u is RiggedUnit and (u as RiggedUnit).horse:
				ap = (u as RiggedUnit).horse_anim
				sk = Unit.find_skeleton((u as RiggedUnit).horse)
			else:
				sk = Unit.find_skeleton(u.model)
			if sk:
				u.loop(mv)
				if u is RiggedUnit:
					u._process(0.0)
				if ap != u.anim:
					clip = ap.current_animation
				var rate: float = ap.speed_scale if ap != u.anim else float(u.clip_speed.get(mv, 1.0))
				var rate1: float = rate if ap != u.anim else float(first.clip_speed.get(mv, 1.0))
				var feet := _feet(u, sk, ap, clip)
				line += "\n%14s walk: ground %.2f, feet %.2f x %.2f = %.2f (slip %+.0f%%)%s" % ["", u.move_speed, feet, rate, feet * rate,
						100.0 * (feet * rate / u.move_speed - 1.0), "" if is_equal_approx(rate, rate1) else "  FIRST ONE x %.2f" % rate1]
		print(line)
		first.free()
		u.free()
	print("blows more than 0.1 s off: ", bad)
	return true


## Points to follow: both ends of each weapon in a hand, or every bone.
func _points(u: Unit) -> Array:
	var out := []
	if u is SiegeUnit:
		return out
	if u is RiggedUnit and ((u as RiggedUnit)._thrusts or u.ranged):   # the hand that stabs, throws or draws
		var s := (u as RiggedUnit).skel
		return [[s, s.find_bone("mixamorig_RightHand"), Vector3.ZERO, "right hand"]]
	var own := Unit.find_skeleton(u.model)
	if own and own.find_bone("weapon") >= 0 and u.projectile_kind == "stone" and u.ranged:   # the Slinger: the pouch at the end of the cords
		return [[own, own.find_bone("weapon"), Vector3(0, 0.55, 0), "pouch"]]
	for a in u.find_children("*", "BoneAttachment3D", true, false):
		var att := a as BoneAttachment3D
		var sk := att.get_parent() as Skeleton3D
		if sk == null or not att.bone_name.contains("Hand"):
			continue
		for w in att.get_children():
			var info := WeaponFit.measure(w)
			if info.is_empty():
				continue
			var h: Vector3 = (info["e"] as Vector3) * (float(info["len"]) * 0.5)
			var xf: Transform3D = (w as Node3D).transform
			for q in (u as RiggedUnit)._upright:
				if q[0] == w and q.size() > 6:
					xf = q[6]
			for s in [-1.0, 1.0]:
				out.append([sk, sk.find_bone(att.bone_name), xf * ((info["centre"] as Vector3) + h * s), "weapon"])
	if out.is_empty() or u.ranged:
		var sk2 := Unit.find_skeleton(u.model)
		if sk2:
			for i in sk2.get_bone_count():
				if u.ranged and not sk2.get_bone_name(i).contains("Hand"):
					continue
				out.append([sk2, i, Vector3.ZERO, sk2.get_bone_name(i)])
	return out


func _blow(u: Unit) -> Dictionary:
	var pts := _points(u)
	var len := u.clip_length("Attack")
	var rate: float = u.clip_speed.get("Attack", 1.0)
	u.play("Attack", 0.0)
	if u is RiggedUnit and (u as RiggedUnit).beast:   # rears and lunges by tween, not by its clip
		return {"peak": RiggedUnit.BEAST_HIT, "reach": 1.8 * u.model_scale, "who": "lunge", "fast": RiggedUnit.BEAST_HIT, "start": 0.0}
	var names := []
	var rows := []           # how far forward each point is, sample by sample
	var bow := u.has_state("Ready") and u.ranged
	for k in N + 1:
		var t := len * k / N * 0.9999
		u.anim.seek(t, true)
		var zs := []
		if u is SiegeUnit:
			names = ["model"]
			zs = [-u.model.position.z]
			if u.model.has_node("Arm"):
				zs = [absf((u.model.get_node("Arm") as Node3D).rotation.x)]
			elif (u as SiegeUnit)._tip != Vector3.ZERO:   # the Tempest: the points of the trident it whirls round
				names = ["trident"]
				zs = [-u.to_local(u.model.global_transform * (u as SiegeUnit)._tip).z]
			elif u.ranged and u.unit_class == "siege":   # a cannon: the shot is when the recoil begins
				names = ["recoil"]
				zs = [u.model.position.z]
		for p in pts:
			names.append(p[3])
			var sk: Skeleton3D = p[0]
			if bow:   # a bow is loosed at the end of the draw: the hand furthest from the bow
				var l := sk.find_bone("mixamorig_LeftHand")
				zs.append(u.to_local(sk.global_transform * sk.get_bone_global_pose(p[1]).origin).z \
						- u.to_local(sk.global_transform * sk.get_bone_global_pose(l).origin).z if t <= u.hit_time + 0.02 else -9.0)
				continue
			zs.append(-u.to_local(sk.global_transform * (sk.get_bone_global_pose(p[1]) * (p[2] as Vector3))).z)
		rows.append(zs)
	var best := {"peak": 0.0, "reach": -INF, "who": "", "fast": 0.0, "start": rows[0].max() if not rows[0].is_empty() else 0.0}
	var vmax := 0.0
	for k in range(1, N + 1):
		for i in rows[k].size():
			if rows[k][i] - rows[k - 1][i] > vmax:
				vmax = rows[k][i] - rows[k - 1][i]
				best["fast"] = len * k / N / rate
	var held: bool = u is RiggedUnit and (u as RiggedUnit).attack_style == "cast"
	var kick: bool = names[0] == "recoil" if not names.is_empty() else false
	for i in rows[0].size():
		var lo := INF
		var hi := -INF
		for row in rows:
			lo = minf(lo, row[i])
			hi = maxf(hi, row[i])
		for k in N + 1:
			var t := len * k / N / rate
			var z: float = rows[k][i]
			if held or kick:
				# an arm thrown out and kept there: the spell leaves as it arrives (the last 6% of the way are a slow creep, up
				# to a quarter of a second long). A cannon fires as it starts to kick
				if z > (hi - (hi - lo) * 0.06 if held else lo + (hi - lo) * 0.06):
					if hi > best["reach"]:
						best["reach"] = hi
						best["peak"] = t
						best["who"] = names[i]
					break
				continue
			# the blow is where the weapon is at its fastest, not where it hangs at rest (a flail's head hangs in front)
			if not bow and absf(t - best["fast"]) > SWING:
				continue
			if z > best["reach"] + 0.05 * u.model_scale or (bow and z > best["reach"] - 0.05):   # the last few centimetres do not count; a bow is held drawn
				best["reach"] = z
				best["peak"] = t
				best["who"] = names[i]
	return best


## Speed (m/s, clip at 1x) at which the lowest foot travels backwards.
func _feet(u: Unit, sk: Skeleton3D, ap: AnimationPlayer, clip: String) -> float:
	ap.play(clip, 0.0, 1.0)
	var len := ap.get_animation(clip).length
	var frames := []
	for k in N + 1:
		ap.seek(len * k / N * 0.9999, true)
		frames.append(Tips.pose(u, sk))
	# the bones that swing back and forth near the ground are the feet
	var feet := []
	var top := 0.0
	for p in frames[0]:
		top = maxf(top, p.y)
	for i in frames[0].size():
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for fr in frames:
			lo = lo.min(fr[i])
			hi = hi.max(fr[i])
		if lo.y < top * 0.12 and hi.z - lo.z > top * 0.08:
			feet.append(i)
	if feet.is_empty():
		return 0.0
	feet = Tips.named(sk, feet)
	var v := []
	for k in range(1, N + 1):
		var low: int = feet[0]
		for i in feet:
			if frames[k][i].y < frames[k][low].y:
				low = i
		v.append((frames[k][low].z - frames[k - 1][low].z) / (len / N))
	v.sort()
	return v[v.size() / 2]
