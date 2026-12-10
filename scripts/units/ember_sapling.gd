extends Unit
## Ember Sapling: live flames on its three ember buds (the crown and the two branch tips). Each flame hangs on a
## BoneAttachment3D, so it rides along with the crown / branch bones through every clip. Flares on Cast, burns out
## when it dies.

## Bud centres in the model's own space (glTF, metres, measured on the mesh) and the bone each one follows.
const BUDS := [
	["crown", Vector3(0.02, 1.42, 0.10), 0.16, 26],
	["L_branch_02", Vector3(0.60, 1.02, 0.02), 0.10, 12],
	["R_branch_02", Vector3(-0.60, 0.97, 0.10), 0.10, 12],
]

var flames: Array[FireCrown] = []


func _ready() -> void:
	super._ready()
	var skel := Unit.find_skeleton(self)
	if skel == null or model == null:
		push_warning("Ember Sapling: no skeleton, bud flames skipped")
		return
	# skeleton space <- model space
	var model_to_skel := (model.global_transform.affine_inverse() * skel.global_transform).affine_inverse()
	for b in BUDS:
		var idx := skel.find_bone(b[0])
		if idx < 0:
			push_warning("Ember Sapling: bone %s not found" % b[0])
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = b[0]
		skel.add_child(att)
		var holder := Node3D.new()
		# the attachment sits on the bone's pose; place the flame at the bud relative to the bone's rest
		holder.transform = Transform3D(Basis(), skel.get_bone_global_rest(idx).affine_inverse() * (model_to_skel * b[1]))
		att.add_child(holder)
		var f := FireCrown.new()
		f.flame_size = b[2]
		f.flame_count = b[3]
		f.emit_radius = 0.05
		f.rise_speed = 0.6
		f.with_light = b[0] == "crown"
		f.light_energy = 0.9
		holder.add_child(f)
		flames.append(f)


func play(s: String, blend: float = -1.0) -> void:
	super.play(s, blend)
	for f in flames:
		f.flare(1.7 if s == "Cast" else 1.0)


func _on_died() -> void:
	for f in flames:
		f.extinguish()
