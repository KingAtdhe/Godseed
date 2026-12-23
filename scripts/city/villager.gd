class_name Villager
extends Node3D
## A villager walking a city street back and forth (art direction step 4). `path` = street centre points (x, z);
## the model's walk clip loops and the node moves at `speed` m/s, pausing a moment at each end. Static per frame
## cost: one transform update.

var path: Array[Vector2] = []
var speed := 1.0
var _d := 0.0          # distance along the path
var _len := 0.0
var _dir := 1.0
var _wait := 0.0
var _side := 0.0       # walk a little to one side of the centre line
var _anim: AnimationPlayer
var _yaw := 0.0
var _placed := false


func setup(model: Node3D, pts: Array[Vector2], start: float, side: float) -> void:
	add_child(model)
	path = pts
	_side = side
	for i in range(1, path.size()):
		_len += path[i - 1].distance_to(path[i])
	_d = start * _len
	var players := model.find_children("*", "AnimationPlayer", true, false)
	_anim = players[0] if not players.is_empty() else null
	if _anim:
		_in_place(_anim)
		for n in _anim.get_animation_list():   # steps as long as the way he goes
			if String(n).to_lower().contains("walk"):
				_anim.speed_scale = speed / maxf(float(_anim.get_animation(n).get_meta("pace", 0.0)) * model.scale.x, 0.5)
	_play("walk")


## Tripo's preset walk carries the hips forward; the villager moves itself, so take that drift out (once per clip:
## the Animation resources are shared by every villager).
static func _in_place(ap: AnimationPlayer) -> void:
	for n in ap.get_animation_list():
		var a := ap.get_animation(n)
		if a.has_meta("in_place"):
			continue
		a.set_meta("in_place", true)
		for ti in a.get_track_count():
			if a.track_get_type(ti) != Animation.TYPE_POSITION_3D or not String(a.track_get_path(ti)).ends_with("Hips"):
				continue
			var nk := a.track_get_key_count(ti)
			if nk < 2:
				continue
			var p0: Vector3 = a.track_get_key_value(ti, 0)
			var p1: Vector3 = a.track_get_key_value(ti, nk - 1)
			var drift := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
			a.set_meta("pace", drift.length() / maxf(a.length, 0.01))
			var t0 := a.track_get_key_time(ti, 0)
			var t1 := a.track_get_key_time(ti, nk - 1)
			for k in nk:
				var u := (a.track_get_key_time(ti, k) - t0) / maxf(t1 - t0, 0.0001)
				a.track_set_key_value(ti, k, (a.track_get_key_value(ti, k) as Vector3) - drift * u)


func _play(what: String) -> void:
	if _anim == null:
		return
	for n in _anim.get_animation_list():
		if String(n).to_lower().contains(what):
			_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
			_anim.play(n, 0.25)
			return


func _process(delta: float) -> void:
	if _len <= 0.0:
		return
	if _wait > 0.0:
		_wait -= delta
		if _wait < 0.9:   # about face before the first step back (it used to snap round)
			rotation.y = rotate_toward(rotation.y, _yaw + PI, 4.0 * delta)
		if _wait <= 0.0:
			_play("walk")
		return
	_d += _dir * speed * delta
	if _d >= _len or _d <= 0.0:
		_d = clampf(_d, 0.0, _len)
		_dir = -_dir
		_wait = randf_range(1.5, 4.0)
		_play("idle")
	var acc := 0.0
	for i in range(1, path.size()):
		var seg := path[i - 1].distance_to(path[i])
		if acc + seg >= _d or i == path.size() - 1:
			var t := clampf((_d - acc) / maxf(seg, 0.001), 0.0, 1.0)
			var p := path[i - 1].lerp(path[i], t)
			var fwd := (path[i] - path[i - 1]).normalized() * _dir
			var side := Vector2(-fwd.y, fwd.x) * _side
			position = Vector3(p.x + side.x, position.y, p.y + side.y)
			_yaw = atan2(-fwd.y, fwd.x)   # the model faces +X (they walked the streets sideways until 23 Dec 2026)
			rotation.y = _yaw if delta > 0.5 or not _placed else rotate_toward(rotation.y, _yaw, 4.0 * delta)
			_placed = true
			return
		acc += seg
