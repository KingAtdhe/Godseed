extends RefCounted
## Where the feet are, for the probes that measure steps (not shipped). Joints do for everyone with ankles and toes; the
## Ember Sapling's feet are single root bones whose joint is inside the trunk, so the points of its mesh that touch the
## ground (measured in Blender, tools/blender/build_sapling_run.py) are followed instead; so with the two bosses below.
const TIPS := {"L_root": [Vector3(0.683, 0.015, 0.179)], "R_root": [Vector3(-0.675, 0.019, -0.185), Vector3(-0.67, 0.017, 0.173)],
		# the Bone Bell stands on the points of its claws, the Drowned Choir on the undersides of its coils (sculpt_bosses.py)
		"claw0L": [Vector3(4.65, 0, 3.55)], "claw0R": [Vector3(-4.65, 0, 3.55)], "claw1L": [Vector3(5.7, 0, -0.35)],
		"claw1R": [Vector3(-5.7, 0, -0.35)], "claw2L": [Vector3(4.35, 0, -4.85)], "claw2R": [Vector3(-4.35, 0, -4.85)],
		"coil2": [Vector3(1.0, 0.1, -5.5)], "coil6": [Vector3(0.3, 0.0, 2.3)]}


## Every joint of the skeleton in the unit's space, then the tips above for a rig that has those bones.
static func pose(u: Unit, sk: Skeleton3D) -> PackedVector3Array:
	var to := u.global_transform.affine_inverse() * sk.global_transform
	var out := PackedVector3Array()
	for i in sk.get_bone_count():
		out.append(to * sk.get_bone_global_pose(i).origin)
	for b in TIPS:
		var i := sk.find_bone(b)
		if i >= 0:
			for p in TIPS[b]:
				out.append(to * sk.get_bone_global_pose(i) * sk.get_bone_global_rest(i).affine_inverse() * (p as Vector3))
	return out


## Those of `feet` that are feet by name (hands that hang low and coat tails swing near the ground too); all of them when
## the rig names none. Joints beyond the skeleton's own are tips.
static func named(sk: Skeleton3D, feet: Array) -> Array:
	var out := feet.filter(func(i):
		var n := sk.get_bone_name(i).to_lower() if i < sk.get_bone_count() else "foot"
		return n.contains("foot") or n.contains("toe"))
	return out if out.size() >= 2 else feet


static func parent(sk: Skeleton3D, i: int) -> int:
	return sk.get_bone_parent(i) if i < sk.get_bone_count() else -1
