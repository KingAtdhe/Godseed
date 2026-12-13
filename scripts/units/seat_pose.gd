class_name SeatPose
extends SkeletonModifier3D
## Sits a Mixamo-rigged rider in the saddle: after the clip is applied, each thigh is turned forward and out and
## each shin hangs down along the horse's flank. The upper body keeps playing its clip (idle, slash, cheer).

var model: Node3D            # the rider's glTF root (faces +Z)
var _legs := []              # [upleg, leg, foot, side]


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for side in ["Left", "Right"]:
		var up := -1
		var lo := -1
		var ft := -1
		for i in sk.get_bone_count():
			var n := sk.get_bone_name(i)
			if n.ends_with(side + "UpLeg"):
				up = i
			elif n.ends_with(side + "Leg"):
				lo = i
			elif n.ends_with(side + "Foot"):
				ft = i
		if up >= 0 and lo >= 0 and ft >= 0:
			_legs.append([up, lo, ft, 1.0 if side == "Left" else -1.0])


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or model == null or _legs.is_empty():
		return
	# model axes (front +Z, left +X, up +Y) in skeleton space
	var to_sk := sk.global_basis.inverse() * model.global_basis
	var fwd := (to_sk * Vector3(0, 0, 1)).normalized()
	var left := (to_sk * Vector3(1, 0, 0)).normalized()
	var down := (to_sk * Vector3(0, -1, 0)).normalized()
	for l in _legs:
		var up: int = l[0]
		var lo: int = l[1]
		var ft: int = l[2]
		var side: float = l[3]
		var hip := sk.get_bone_global_pose(up)
		var knee := sk.get_bone_global_pose(lo)
		var d1 := (fwd * 0.62 + left * side * 0.42 + down * 0.66).normalized()
		var cur := (knee.origin - hip.origin).normalized()
		hip.basis = Basis(Quaternion(cur, d1)) * hip.basis
		sk.set_bone_global_pose(up, hip)
		knee = sk.get_bone_global_pose(lo)
		var foot := sk.get_bone_global_pose(ft)
		var d2 := (down * 0.92 + left * side * 0.1 - fwd * 0.3).normalized()
		var cur2 := (foot.origin - knee.origin).normalized()
		knee.basis = Basis(Quaternion(cur2, d2)) * knee.basis
		sk.set_bone_global_pose(lo, knee)
