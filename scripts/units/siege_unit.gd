class_name SiegeUnit
extends Unit
## A unit from a static model with procedural animation: the siege engines (Catapults, Trebuchets, Siege Towers,
## Titan Engines) and the two god bodies with no skeleton (the Leviathan and the Tempest). An AnimationPlayer with
## Idle / Walk / Attack / Hit / Death clips is built in code, so the Unit state machine runs them like any other.
##   siege   : rocks on its wheels while it rolls, recoils when it throws, tips over when destroyed
##   serpent : the Leviathan rears and sways
##   storm   : the Tempest spins as a waterspout, bobbing in the air, and whirls faster when it strikes

var float_style := ""
var static_weapons: Array = []


func _prepare_model() -> void:
	model.name = "Model"
	for p in static_weapons:
		if ResourceLoader.exists(p):
			var w: Node3D = (load(p) as PackedScene).instantiate()
			w.position = Vector3(1.3, 0.6, 0.3)
			model.add_child(w)
	var ap := AnimationPlayer.new()
	ap.name = "ProcAnim"
	add_child(ap)
	var lib := AnimationLibrary.new()
	var base_y := model.position.y
	match float_style:
		"storm":
			lib.add_animation("Idle", _spin(2.4, 1.0, base_y + 0.4, 0.25))
			lib.add_animation("Walk", _spin(1.6, 1.0, base_y + 0.4, 0.3))
			lib.add_animation("Attack", _spin(0.9, 2.0, base_y + 0.4, 0.5))
			lib.add_animation("Hit", _spin(0.5, 1.0, base_y + 0.4, 0.2))
		"wing":
			# a Rotwing hovers 2.4 m up, wings beating (the model stretches across its span), dives to strike
			lib.add_animation("Idle", _flap(0.5, base_y + 2.4, 0.25))
			lib.add_animation("Walk", _flap(0.35, base_y + 2.4, 0.2))
			lib.add_animation("Attack", _dive(0.9, base_y + 2.4))
			lib.add_animation("Hit", _flap(0.25, base_y + 2.4, 0.1))
		"ghost":
			lib.add_animation("Idle", _sway(3.0, base_y + 0.45, 0.3, 0.04))
			lib.add_animation("Walk", _sway(2.0, base_y + 0.45, 0.35, 0.06))
			lib.add_animation("Attack", _lunge(1.1, base_y + 0.45, 0.7))
			lib.add_animation("Hit", _sway(0.4, base_y + 0.45, 0.1, 0.1))
		"sway":
			lib.add_animation("Idle", _sway(3.4, base_y, 0.05, 0.03))
			lib.add_animation("Walk", _sway(1.8, base_y, 0.15, 0.05))
			lib.add_animation("Attack", _lunge(1.3, base_y, 0.9))
			lib.add_animation("Hit", _sway(0.4, base_y, 0.05, 0.06))
		"serpent":
			lib.add_animation("Idle", _sway(2.6, base_y, 0.25, 0.05))
			lib.add_animation("Walk", _sway(1.4, base_y, 0.35, 0.08))
			lib.add_animation("Attack", _lunge(1.2, base_y, 0.8))
			lib.add_animation("Hit", _sway(0.4, base_y, 0.1, 0.1))
		_:
			lib.add_animation("Idle", _sway(3.0, base_y, 0.0, 0.004))
			lib.add_animation("Walk", _roll(0.8, base_y))
			lib.add_animation("Attack", _lunge(1.4, base_y, -0.5) if ranged else _lunge(1.2, base_y, 0.9))
			lib.add_animation("Hit", _sway(0.3, base_y, 0.0, 0.03))
	lib.add_animation("Death", _topple(1.6, base_y))
	ap.add_animation_library("", lib)
	anim = ap
	hit_time = 0.18 if ranged else 0.5
	attack_cooldown = maxf(attack_cooldown, 3.0 if unit_class == "siege" else 2.0)


func _track(a: Animation, prop: String, keys: Array) -> void:
	var t := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(t, NodePath("Model:" + prop))
	for k in keys:
		a.track_insert_key(t, k[0], k[1])


func _sway(len: float, y: float, bob: float, tilt: float) -> Animation:
	var a := Animation.new()
	a.length = len
	_track(a, "position:y", [[0.0, y], [len * 0.5, y + bob], [len, y]])
	_track(a, "rotation:z", [[0.0, -tilt], [len * 0.5, tilt], [len, -tilt]])
	return a


func _roll(len: float, y: float) -> Animation:
	var a := Animation.new()
	a.length = len
	_track(a, "position:y", [[0.0, y], [len * 0.25, y + 0.05], [len * 0.5, y], [len * 0.75, y + 0.05], [len, y]])
	_track(a, "rotation:x", [[0.0, -0.02], [len * 0.5, 0.02], [len, -0.02]])
	return a


## A throw (dir < 0: the frame kicks back as the arm fires) or a lunge (dir > 0: rolls / rears forward).
func _lunge(len: float, y: float, dir: float) -> Animation:
	var a := Animation.new()
	a.length = len
	var kick := 0.12 * signf(dir)
	_track(a, "rotation:x", [[0.0, 0.0], [len * 0.14, -kick], [len * 0.45, kick * 0.3], [len, 0.0]])
	_track(a, "position:z", [[0.0, 0.0], [len * 0.14, absf(dir) * 0.4 * signf(dir)], [len, 0.0]])
	_track(a, "position:y", [[0.0, y], [len * 0.14, y + 0.08], [len, y]])
	return a


## The Tempest: a full turn every `len` seconds (x spins), bobbing at height y.
func _spin(len: float, spins: float, y: float, bob: float) -> Animation:
	var a := Animation.new()
	a.length = len
	var t := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(t, NodePath("Model:rotation:y"))
	a.track_insert_key(t, 0.0, PI)
	a.track_insert_key(t, len, PI + TAU * spins)
	a.value_track_set_update_mode(t, Animation.UPDATE_CONTINUOUS)
	_track(a, "position:y", [[0.0, y], [len * 0.5, y + bob], [len, y]])
	_track(a, "scale", [[0.0, Vector3.ONE * model_scale], [len * 0.5, Vector3(1.04, 0.97, 1.04) * model_scale],
			[len, Vector3.ONE * model_scale]])
	return a


func _flap(len: float, y: float, bob: float) -> Animation:
	var a := Animation.new()
	a.length = len
	var s0 := Vector3.ONE * model_scale
	_track(a, "scale", [[0.0, s0], [len * 0.5, Vector3(0.82, 1.05, 1.0) * model_scale], [len, s0]])
	_track(a, "position:y", [[0.0, y], [len * 0.5, y + bob], [len, y]])
	return a


func _dive(len: float, y: float) -> Animation:
	var a := Animation.new()
	a.length = len
	_track(a, "position:y", [[0.0, y], [len * 0.35, y - 1.6], [len, y]])
	_track(a, "position:z", [[0.0, 0.0], [len * 0.35, 1.2], [len, 0.0]])
	_track(a, "rotation:x", [[0.0, 0.0], [len * 0.35, 0.5], [len, 0.0]])
	return a


func _topple(len: float, y: float) -> Animation:
	var a := Animation.new()
	a.length = len
	_track(a, "rotation:z", [[0.0, 0.0], [len * 0.6, 0.55], [len, 0.6]])
	_track(a, "position:y", [[0.0, y], [len, y - 0.6]])
	return a
