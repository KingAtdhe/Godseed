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
	crown.position.y = (box.end.y if box.size.y > 0.1 else u.bar_height / u.scale.y) - 0.05
	crown._lift = 0.1 * u.scale.y
	# a mixamo head's top (HeadTop_End), else its head bone (a Tripo rig's Head_0); a flyer or a Dreamweaver (no
	# skeleton, moved by ProcAnim) follows the top of its model
	var best := 0
	for sk in u.find_children("*", "Skeleton3D", true, false):
		var skel := sk as Skeleton3D
		for b in skel.get_bone_count():
			var bn := skel.get_bone_name(b).to_lower()
			var rank := 3 if bn.ends_with("headtop_end") else (2 if bn.ends_with("head") else (1 if bn.ends_with("head_0") else 0))
			if rank > best:
				best = rank
				crown._skel = skel
				crown._bone = b
	if crown._skel == null and u.model:
		var mb := GodLook._aabb(u.model, u.model)
		if mb.size.y > 0.1:
			crown._model = u.model
			crown._top = Vector3(mb.get_center().x, mb.position.y + mb.size.y * 0.92, mb.get_center().z)
	if best == 2:
		crown._lift = 0.22 * u.scale.y   # from the head's root to over its top
	u.add_child(crown)
	var r := clampf(box.size.y * 0.1, 0.12, 0.4)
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
var _lift := 0.3
var _model: Node3D
var _top := Vector3.ZERO
var _turn := 0.0


func _process(delta: float) -> void:
	_turn += delta * TAU / 9.0
	if _skel != null and is_instance_valid(_skel) and _bone >= 0:
		global_position = _skel.global_transform * _skel.get_bone_global_pose(_bone).origin + Vector3.UP * _lift
	elif _model != null and is_instance_valid(_model):
		global_position = _model.global_transform * _top + Vector3.UP * _lift
	rotation = Vector3(0, _turn, 0)
