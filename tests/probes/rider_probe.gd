extends SceneTree
## Riders and horses (not shipped). MODE=death: every 0.1 s of the rider's death clip, the hips' height and drift
## (model space) and the lowest bone. MODE=hooves: per low bone of the horse's walk, its swing and speed (m/s at 1x).
## IDS=Lancers,Paragons MODE=hooves godot --headless --path . -s tests/probes/rider_probe.gd
const N := 90
var done := false


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	for id in OS.get_environment("IDS").split(","):
		var u: Unit = UnitDefs.make(id)
		root.add_child(u)
		if OS.get_environment("MODE") == "hooves":
			_hooves(u as RiggedUnit, id)
		else:
			_death(u as RiggedUnit, id)
		u.free()
	return true


func _death(u: RiggedUnit, id: String) -> void:
	var ap := u.anim
	var sk := u.skel
	var hips := -1
	for i in sk.get_bone_count():
		if sk.get_bone_name(i).ends_with("Hips"):
			hips = i
	var a := ap.get_animation("Death")
	var line := "%-12s death len %.2f  hips y/z:" % [id, a.length]
	ap.play("Death", 0.0)
	var t := 0.0
	while t <= a.length + 0.001:
		ap.seek(minf(t, a.length * 0.999), true)
		var p := u.model.to_local(sk.global_transform * sk.get_bone_global_pose(hips).origin)
		var low := INF
		for i in sk.get_bone_count():
			low = minf(low, u.model.to_local(sk.global_transform * sk.get_bone_global_pose(i).origin).y)
		line += " %.1f:%.2f/%.2f(%.2f)" % [t, p.y, p.z, low]
		t += 0.2
	print(line)


func _hooves(u: RiggedUnit, id: String) -> void:
	var ap := u.horse_anim
	var sk := Unit.find_skeleton(u.horse)
	print(id, " clips ", ap.get_animation_list(), " playing ", ap.current_animation, " pace ", RiggedUnit._pace_of(u.mount_scene))
	if OS.get_environment("WEIGHTS") != "":
		var wsum := {}
		for mi in u.horse.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			if m.skin == null:
				continue
			for si in m.mesh.get_surface_count():
				var arr := m.mesh.surface_get_arrays(si)
				var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
				var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
				for j in bo.size():
					if we[j] <= 0.0:
						continue
					var b := m.skin.get_bind_bone(bo[j])
					var nm := sk.get_bone_name(b) if b >= 0 else String(m.skin.get_bind_name(bo[j]))
					wsum[nm] = wsum.get(nm, 0.0) + we[j]
		for nm in wsum:
			if "Limb" in nm or nm.begins_with("bone_"):
				print("   weight %-24s %.0f" % [nm, wsum[nm]])
	if OS.get_environment("CHAIN") != "":
		for i in sk.get_bone_count():
			var c := sk.get_bone_name(i)
			var p := sk.get_bone_parent(i)
			while p >= 0:
				c += " < " + sk.get_bone_name(p)
				p = sk.get_bone_parent(p)
			var r := u.to_local(sk.global_transform * sk.get_bone_global_rest(i).origin)
			print("   chain ", c, "  rest %.2f %.2f %.2f" % [r.x, r.y, r.z])
	for clip in ap.get_animation_list():
		ap.play(clip, 0.0, 1.0)
		var len := ap.get_animation(clip).length
		var frames := []
		for k in N + 1:
			ap.seek(len * k / N * 0.9999, true)
			var now := PackedVector3Array()
			for i in sk.get_bone_count():
				now.append(u.to_local(sk.global_transform * sk.get_bone_global_pose(i).origin))
			frames.append(now)
		var top := 0.0
		for p in frames[0]:
			top = maxf(top, p.y)
		print("  ", clip, " len %.2f top %.2f" % [len, top])
		for i in sk.get_bone_count():
			var lo := Vector3.INF
			var hi := -Vector3.INF
			for fr in frames:
				lo = lo.min(fr[i])
				hi = hi.max(fr[i])
			if lo.y > top * 0.2:
				continue
			# speed while this bone is within 3 cm of its lowest point
			var v := []
			for k in range(1, N + 1):
				if frames[k][i].y < lo.y + 0.03:
					v.append((frames[k][i] - frames[k - 1][i]) / (len / N))
			var mz := 0.0
			var mx := 0.0
			for w in v:
				mz += w.z / v.size()
				mx += w.x / v.size()
			# mean height while the bone travels back (stance) and forward (swing)
			var yb := 0.0
			var nb := 0
			var yf := 0.0
			var nf := 0
			for k in range(1, N + 1):
				if frames[k][i].z > frames[k - 1][i].z:
					yb += frames[k][i].y
					nb += 1
				else:
					yf += frames[k][i].y
					nf += 1
			print("    %-28s low %.2f lift %.2f  swing x %.2f z %.2f  contact v x %.2f z %.2f (%d)  y back %.3f (%d) fwd %.3f (%d)" % [
					sk.get_bone_name(i), lo.y, hi.y - lo.y, hi.x - lo.x, hi.z - lo.z, mx, mz, v.size(),
					yb / maxf(nb, 1), nb, yf / maxf(nf, 1), nf])
