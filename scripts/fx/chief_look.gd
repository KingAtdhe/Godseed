class_name ChiefLook
extends Node3D
## The look of a named Hollow chief (technical artist, 22 Dec 2026): its kind's own model (Battlefield scales it by
## HollowKin.CHIEF_SCALE), with three cheap marks so it reads as the one who leads them:
##   a violet wash and bright rim over the body (shaders/chief_rim.gdshader, kept between hit flashes as rest_overlay)
##   a slowly turning violet circle on the ground under it (the Umbra circle sprite, painted, not added)
##   a crown of five Hollow crystals over its head (one merged mesh, crystal.gdshader); this node, which follows the
##   head bone each frame (a Rotwing flies, a Knight bows), or sits on the top of the body where there is no head
## A few extra draws for the one chief; all three go when it falls.

const COL := Color(0.72, 0.32, 1.0)


static func wear(u: Unit) -> void:
	if u == null or u.has_meta("chief_look"):
		return
	u.set_meta("chief_look", true)
	var rim := ShaderMaterial.new()
	rim.shader = load("res://shaders/chief_rim.gdshader")
	for mi in (u.model if u.model else u).find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).name != "BlobShadow":
			(mi as MeshInstance3D).material_overlay = rim
	u.rest_overlay = rim
	# the circle on the ground, wider than the unit's own ring
	var aura := UiSkin.decal("circle_umbra", Color(COL.r, COL.g, COL.b, 0.85) * 1.2, false)
	aura.name = "ChiefAura"
	aura.scale = Vector3.ONE * maxf(u.radius, 0.6) * 2.4
	aura.position.y = 0.045
	u.add_child(aura)
	aura.create_tween().set_loops().tween_property(aura, "rotation:y", -TAU, 14.0).from(0.0)
	# the crown: five shards round the top of the head, leaning out
	var box := GodLook._aabb(u, u)
	var crown := ChiefLook.new()
	crown.name = "ChiefCrown"
	u.add_child(crown)
	var r := crown._find_head(u)   # 0.0 = a model without a mesh yet
	if r <= 0.0:
		r = 0.12
		crown.position.y = box.end.y if box.size.y > 0.1 else u.bar_height / u.scale.y
	r = clampf(r, 0.12, 0.4)
	MapProps._begin()
	for i in 5:
		var a := TAU * i / 5.0
		MapProps._crystals(crown, Vector3(cos(a) * r, 0, sin(a) * r), r * (1.5 if i == 0 else 1.1), PI * 0.5 - a,
				Vector2(0.35, 0.0))   # tipped out from the head
	MapProps._finish(crown)
	for c in crown.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	u.died.connect(func(_who):
		aura.queue_free()
		crown.queue_free()
		u.rest_overlay = null
		for mi in (u.model if u.model else u).find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_overlay = null)


var _skel: Skeleton3D
var _bone := -1
var _model: Node3D
var _top := Vector3.ZERO      # the crown of the head, in the bone's space (or the model's, where nothing is rigged)
var _turn := 0.0


## Where the head is, measured on the mesh itself: on a rig the top of the points its head bone carries, which then
## follow that bone (a Husk stoops, a Knight looks up); without a rig (a Rotwing, a Dreamweaver, moved whole by
## ProcAnim) the highest point in the model's middle, between the wings. Returns the crown's radius.
## (The top bone of a mixamo rig stands well over a helmet and the box of a Rotwing is as high as its wings: the
## crown floated.)
func _find_head(u: Unit) -> float:
	for sk in u.find_children("*", "Skeleton3D", true, false):
		var skel := sk as Skeleton3D
		for mi in skel.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.skin == null or m.mesh == null:
				continue
			for bi in m.skin.get_bind_count():
				var bn := String(m.skin.get_bind_name(bi))
				var b := skel.find_bone(bn) if bn != "" else m.skin.get_bind_bone(bi)
				if b < 0:
					continue
				var low := skel.get_bone_name(b).to_lower()
				if not (low.ends_with("head") or low.ends_with("head_0")):
					continue
				var own := {}   # the binds of the head and all that hangs on it (jaw, horns)
				for bj in m.skin.get_bind_count():
					var bn2 := String(m.skin.get_bind_name(bj))
					var b2 := skel.find_bone(bn2) if bn2 != "" else m.skin.get_bind_bone(bj)
					while b2 >= 0 and b2 != b:
						b2 = skel.get_bone_parent(b2)
					if b2 == b:
						own[bj] = true
				var pts := PackedVector3Array()
				for s in m.mesh.get_surface_count():
					var arr := m.mesh.surface_get_arrays(s)
					var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					var bones: Variant = arr[Mesh.ARRAY_BONES]
					var wts: Variant = arr[Mesh.ARRAY_WEIGHTS]
					if bones == null or v.is_empty():
						continue
					var per: int = bones.size() / v.size()
					for i in v.size():
						var w := 0.0
						for k in per:
							if own.has(bones[i * per + k]):
								w += wts[i * per + k]
						if w > 0.5:
							pts.append(m.skin.get_bind_pose(bi) * v[i])
				if pts.size() < 12:
					continue
				_skel = skel
				_bone = b
				# "up" for the head as it stands in the rest pose
				var up := (skel.get_bone_global_rest(b).basis.inverse() * Vector3.UP).normalized()
				return _crown_of(pts, up, (skel.global_transform.basis * skel.get_bone_global_rest(b).basis).get_scale().x
						/ u.global_transform.basis.get_scale().x)
	if u.model == null:
		return 0.0
	var all := PackedVector3Array()
	var inv := u.model.global_transform.affine_inverse()
	for mi in u.model.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).name == "BlobShadow" or (mi as MeshInstance3D).mesh == null:
			continue
		var xf := inv * (mi as MeshInstance3D).global_transform
		for p in (mi as MeshInstance3D).mesh.get_faces():
			all.append(xf * p)
	if all.is_empty():
		return 0.0
	var wide := 0.0
	for p in all:
		wide = maxf(wide, absf(p.x))
	var mid := PackedVector3Array()
	for p in all:
		if absf(p.x) < wide * 0.14:
			mid.append(p)
	if mid.is_empty():
		return 0.0
	_model = u.model
	return _crown_of(mid, Vector3.UP, u.model.global_transform.basis.get_scale().x / u.global_transform.basis.get_scale().x)


## Puts _top at the middle of the topmost points and returns how wide a crown fits there (in the unit's own metres).
func _crown_of(pts: PackedVector3Array, up: Vector3, scl: float) -> float:
	var hi := -INF
	var lo := INF
	for p in pts:
		hi = maxf(hi, p.dot(up))
		lo = minf(lo, p.dot(up))
	var cut := minf((hi - lo) * 0.25, 0.22 / maxf(scl, 0.001))   # the skull's cap
	var c := Vector3.ZERO
	var n := 0.0
	for p in pts:   # the higher a point, the more it says where the top is (a hood's peak is behind its brow)
		var w := maxf(0.0, p.dot(up) - (hi - cut))
		c += p * w * w
		n += w * w
	c /= maxf(n, 1e-9)
	var r := 0.0
	for p in pts:
		if p.dot(up) > hi - cut:
			var d := p - c
			r = maxf(r, (d - up * d.dot(up)).length())
	_top = c + up * (hi - cut * 0.6 - c.dot(up))   # seated a little over the brow, not on the very tip
	return r * scl * 0.9


func _process(delta: float) -> void:
	_turn += delta * TAU / 9.0
	if _skel != null and is_instance_valid(_skel) and _bone >= 0:
		global_position = _skel.global_transform * (_skel.get_bone_global_pose(_bone) * _top)
	elif _model != null and is_instance_valid(_model):
		global_position = _model.global_transform * _top
	rotation = Vector3(0, _turn, 0)
