class_name PoseBake
extends RefCounted
## Attack clips the Tripo presets do not have, posed in code on a character's own skeleton and stored as a normal
## Animation (once per model, at load; nothing is solved during the battle):
##   bow      : side on to the target, bow arm out, the string hand draws to the cheek and looses at LOOSE
##   crossbow : raised to the shoulder, shot at LOOSE, kicks back
##   thrust   : spear or lance drawn back along the ribs, out at THRUST, the shield arm up in front
##   *_ready  : the first pose of each, held between two blows
## The preset "shoot" was a kneeling aim pointing 115 degrees away from the target, the preset "slash" swung spears
## and lances over the head.

const LOOSE := 0.78
const SHOT_LEN := 1.3
const THRUST := 0.75
const THRUST_LEN := 1.6
const STEP := 1.0 / 24.0

var sk: Skeleton3D
var base: Animation
var _tracks := []      # [track, type, bone]
var _bones := {}       # "LeftArm" -> index
var _fwd: Vector3
var _up: Vector3
var _left: Vector3


func _init(skel: Skeleton3D, model: Node3D, idle: Animation) -> void:
	sk = skel
	base = idle
	var to_sk := skel.global_basis.inverse() * model.global_basis   # the model faces +Z, its left is +X
	_fwd = (to_sk * Vector3(0, 0, 1)).normalized()
	_up = (to_sk * Vector3(0, 1, 0)).normalized()
	_left = (to_sk * Vector3(1, 0, 0)).normalized()
	for i in skel.get_bone_count():
		_bones[skel.get_bone_name(i).trim_prefix("mixamorig_").trim_prefix("mixamorig:")] = i
	for ti in idle.get_track_count():
		var b := skel.find_bone(idle.track_get_path(ti).get_concatenated_subnames())
		if b >= 0:
			_tracks.append([ti, idle.track_get_type(ti), b])


func ok() -> bool:
	for n in ["Hips", "Spine", "Spine1", "Neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand"]:
		if not _bones.has(n):
			return false
	return true


## `kind` = bow / crossbow / thrust; `seated` keeps the legs and hips for the saddle.
func clip(kind: String, seated: bool = false) -> Animation:
	return _record(THRUST_LEN if kind == "thrust" else SHOT_LEN, kind, seated)


func ready_pose(kind: String, seated: bool = false) -> Animation:
	var a := _record(0.0, kind, seated)
	a.length = 2.0
	return a


func _record(len: float, kind: String, seated: bool) -> Animation:
	var out := Animation.new()
	out.length = len
	var to := []
	for q in _tracks:
		var n := out.add_track(q[1])
		out.track_set_path(n, base.track_get_path(q[0]))
		to.append(n)
	var steps := int(round(len / STEP))
	for k in steps + 1:
		var t := len * k / maxi(steps, 1)
		for q in _tracks:   # the body breathes as in its idle
			match q[1]:
				Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(q[2], base.position_track_interpolate(q[0], 0.0))
				Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(q[2], base.rotation_track_interpolate(q[0], 0.0))
				Animation.TYPE_SCALE_3D: sk.set_bone_pose_scale(q[2], base.scale_track_interpolate(q[0], 0.0))
		match kind:
			"bow": _bow(t)
			"crossbow": _crossbow(t)
			_: _thrust(t, seated)
		for i in _tracks.size():
			var b: int = _tracks[i][2]
			match _tracks[i][1]:
				Animation.TYPE_POSITION_3D: out.track_insert_key(to[i], t, sk.get_bone_pose_position(b))
				Animation.TYPE_ROTATION_3D: out.track_insert_key(to[i], t, sk.get_bone_pose_rotation(b))
				Animation.TYPE_SCALE_3D: out.track_insert_key(to[i], t, sk.get_bone_pose_scale(b))
	sk.reset_bone_poses()
	return out


func _bow(t: float) -> void:
	var up := _key(t, [[0.0, 0.0], [0.3, 1.0], [0.95, 1.0], [1.3, 0.0]])
	var draw := _key(t, [[0.22, 0.0], [0.6, 1.0], [LOOSE, 1.0], [LOOSE + 0.06, 1.3], [1.0, 0.9], [1.3, 0.0]])
	_turn("Hips", -50.0)
	_turn("Spine", -12.0)
	_turn("Spine1", -12.0)
	_turn("Neck", 30.0)
	_turn("Head", 38.0)
	var arm := _arm_len("Left")
	var out := (_fwd * 0.55 - _up * 0.62).lerp(_fwd * 0.98 + _up * 0.04, up) * arm
	_reach("Left", _at("LeftArm") + out, -_up + _left * 0.6)
	var bow := _at("LeftHand")
	var cheek := _at("Head") + _fwd * arm * 0.1 - _left * arm * 0.12 - _up * arm * 0.02
	_reach("Right", (bow - _fwd * arm * 0.22).lerp(cheek, draw), -_left - _fwd * 0.4 + _up * 0.1)


func _crossbow(t: float) -> void:
	var up := _key(t, [[0.0, 0.0], [0.35, 1.0], [0.95, 1.0], [1.3, 0.0]])
	var kick := _key(t, [[LOOSE, 0.0], [LOOSE + 0.05, 1.0], [1.05, 0.0]])
	_turn("Hips", -20.0)
	_turn("Spine", -10.0)
	_turn("Neck", 12.0)
	_turn("Head", 16.0)
	var arm := _arm_len("Right")
	var back := (_up * 0.06 - _fwd * 0.12) * kick
	var hold := (_fwd * 0.3 - _up * 0.6 + _left * 0.12).lerp(_fwd * 0.4 - _up * 0.06 + _left * 0.14, up) + back
	_reach("Right", _at("RightArm") + hold * arm, -_up - _left * 0.8)
	_reach("Left", _at("RightHand") + (_fwd * 0.5 + _left * 0.06 - _up * 0.04) * arm, -_up + _left * 0.5)


func _thrust(t: float, seated: bool) -> void:
	var wind := _key(t, [[0.0, 0.25], [0.42, 1.0], [0.56, 1.0], [THRUST, 0.0], [1.15, 0.0], [1.6, 0.25]])
	var out := _key(t, [[0.56, 0.0], [THRUST, 1.0], [0.92, 1.0], [1.4, 0.0]])
	if not seated:
		_turn("Hips", -18.0)
	_turn("Spine", -22.0 * wind + 14.0 * out - 6.0)
	_turn("Spine1", -14.0 * wind + 14.0 * out)
	_lean("Spine", 14.0 * out - 4.0 * wind)
	_turn("Neck", 18.0 * wind - 14.0 * out + (14.0 if not seated else 4.0))
	var arm := _arm_len("Right")
	var hand := (_fwd * 0.3 - _up * 0.6 - _left * 0.12).lerp(-_fwd * 0.28 - _up * 0.5 - _left * 0.3, wind)
	hand = hand.lerp(_fwd * 0.95 - _up * 0.22 + _left * 0.1, out)
	_reach("Right", _at("RightArm") + hand * arm, -_fwd * 0.5 - _left - _up * 0.2)
	if not seated:
		_reach("Left", _at("LeftArm") + (_fwd * 0.55 - _up * 0.35 - _left * 0.12) * arm, -_up + _left * 0.6)


# ------------------------------------------------------------------------------------------------------ bones

func _at(n: String) -> Vector3:
	return sk.get_bone_global_pose(_bones[n]).origin


func _arm_len(side: String) -> float:
	var e := _at(side + "ForeArm")
	return _at(side + "Arm").distance_to(e) + e.distance_to(_at(side + "Hand"))


## Turns a bone to the character's left (degrees), everything above it with it.
func _turn(n: String, deg: float) -> void:
	_spin(_bones[n], Quaternion(_up, deg_to_rad(deg)))


func _lean(n: String, deg: float) -> void:
	_spin(_bones[n], Quaternion(_left, deg_to_rad(deg)))


func _spin(b: int, q: Quaternion) -> void:
	var g := sk.get_bone_global_pose(b)
	g.basis = Basis(q) * g.basis
	sk.set_bone_global_pose(b, g)


## Two-bone reach: the hand goes to `to` (skeleton space), the elbow bends toward `pole`.
func _reach(side: String, to: Vector3, pole: Vector3) -> void:
	var a := _at(side + "Arm")
	var e := _at(side + "ForeArm")
	var h := _at(side + "Hand")
	var l1 := a.distance_to(e)
	var l2 := e.distance_to(h)
	var d := clampf(a.distance_to(to), absf(l1 - l2) * 1.05 + 0.0001, (l1 + l2) * 0.995)
	var dir := (to - a).normalized()
	var c := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var side_dir := (pole - dir * pole.dot(dir)).normalized()
	var elbow := a + dir * l1 * c + side_dir * l1 * sqrt(1.0 - c * c)
	_spin(_bones[side + "Arm"], Quaternion((e - a).normalized(), (elbow - a).normalized()))
	e = _at(side + "ForeArm")
	h = _at(side + "Hand")
	_spin(_bones[side + "ForeArm"], Quaternion((h - e).normalized(), (a + dir * d - e).normalized()))


## Eased value between keys [[time, value], ...].
static func _key(t: float, keys: Array) -> float:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			return lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
	return keys[-1][1]
