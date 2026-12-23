class_name GripPose
extends SkeletonModifier3D
## Closes the right hand round a staff (23 Dec 2026). The caster's clips throw with an open palm: the staff stood across
## the wrist and looked detached. The fingers curl about the line of the knuckles, towards the palm; worked out once
## from the rest pose. Not for Nerys: her sash is skinned to her fingers.

const CURL := [1.15, 1.25, 0.7]   # radians at the three joints
const NOT_FOR := ["Nerys"]
const OTHER_WAY := ["Oona"]       # her fingers are modelled leaning back: the palm is on the other side
## Where the staff sits, in the hand bone's own units (Vector3.INF: this hand has no fingers to close).
var hold := Vector3.INF
var _joints: Array = []   # [bone, rotation]


## Call before adding it to the skeleton.
func measure(sk: Skeleton3D, staff: String) -> GripPose:
	var at := {}
	for f in ["Index", "Middle", "Ring", "Pinky"]:
		for j in 3:
			var b := sk.find_bone("mixamorig_RightHand%s%d" % [f, j + 1])
			if b < 0:
				return self
			at[f + str(j)] = [b, sk.get_bone_rest(b)]
	var across: Vector3 = (at["Pinky0"][1].origin - at["Index0"][1].origin).normalized()
	var bend := 0.0   # which way the modelled fingers already lean
	for f in ["Index", "Middle", "Ring", "Pinky"]:
		var b0: Basis = at[f + "0"][1].basis.orthonormalized()
		bend += (b0.y.cross((b0 * (at[f + "1"][1] as Transform3D).basis.orthonormalized()).y)).dot(across)
	var axis := across if (bend >= 0.0) != OTHER_WAY.any(func(n): return n in staff) else -across
	for f in ["Index", "Middle", "Ring", "Pinky"]:
		var rest := Basis.IDENTITY   # of the joint, in the hand
		var was := Basis.IDENTITY    # the bent one before it
		var a := 0.0
		for j in 3:
			rest = rest * (at[f + str(j)][1] as Transform3D).basis.orthonormalized()
			a += CURL[j]
			var now := Basis(axis, a) * rest
			_joints.append([at[f + str(j)][0], (was.inverse() * now).get_rotation_quaternion()])
			was = now
	var knuckles: Vector3 = (at["Middle0"][1].origin + at["Ring0"][1].origin) * 0.5
	hold = knuckles * 0.95 + axis.cross(knuckles.normalized()).normalized() * knuckles.length() * 0.35
	return self


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk:
		for j in _joints:
			sk.set_bone_pose_rotation(j[0], j[1])
