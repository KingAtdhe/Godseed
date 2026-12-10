extends Node3D
## Unit showcase / animation test bench. Run the project (F5): every unit stands in a row under an RTS-style camera.
##   Left / Right : select a unit (yellow name)        Up / Down : previous / next state of the selected unit
##   1..8         : play state N on EVERY unit          Space     : replay the selected unit's current state
##   W            : walk test - every unit walks/moves forward at its authored speed (checks foot sliding in game)
##   R            : reset positions                     Mouse wheel : zoom
##   Tab          : back to the battle sandbox (also the "Battle" button)
## Units come from res://scenes/units/*.tscn, so this also checks that every scene and clip imports correctly.

const UNIT_SCENES := [
	"res://scenes/units/Militia.tscn",
	"res://scenes/units/Slinger.tscn",
	"res://scenes/units/Outrider.tscn",
	"res://scenes/units/Ram.tscn",
	"res://scenes/units/EmberSapling.tscn",
	"res://scenes/units/EmberSeed.tscn",
	"res://scenes/units/Flameborn.tscn",
]
const SPACING := 4.0
const BATTLE := "res://scenes/game/Battlefield.tscn"

var units: Array[Unit] = []
var labels: Array[Label3D] = []
var sel := 0
var walking := false
var cam: Camera3D
var cam_dist := 16.0
var hud: Label


func _ready() -> void:
	_build_world()
	var x0 := -SPACING * (UNIT_SCENES.size() - 1) / 2.0
	for i in UNIT_SCENES.size():
		var ps: PackedScene = load(UNIT_SCENES[i])
		if ps == null:
			push_error("missing " + UNIT_SCENES[i])
			continue
		var u := ps.instantiate() as Unit
		if u == null:
			push_error(UNIT_SCENES[i] + " root is not a Unit")
			continue
		u.position = Vector3(x0 + i * SPACING, 0, 0)
		add_child(u)
		units.append(u)
		var l := Label3D.new()
		l.text = u.name
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 64
		l.pixel_size = 0.006
		l.position = Vector3(0, 3.0, 0)
		u.add_child(l)
		labels.append(l)
	_select(0)


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.32, 0.36, 0.32)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.55, 0.6)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true  # makes the lava cracks and the fire crown bloom
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.34, 0.28)
	gm.roughness = 0.95
	pm.material = gm
	ground.mesh = pm
	add_child(ground)

	cam = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	_place_camera()

	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Label.new()
	hud.position = Vector2(16, 12)
	hud.add_theme_font_size_override("font_size", 22)
	ui.add_child(hud)
	var back := Button.new()
	back.text = "Battle"
	back.custom_minimum_size = Vector2(180, 80)
	back.add_theme_font_size_override("font_size", 28)
	back.focus_mode = Control.FOCUS_NONE
	back.anchor_left = 1.0
	back.anchor_right = 1.0
	back.offset_left = -204
	back.offset_right = -24
	back.offset_top = 16
	back.offset_bottom = 96
	back.pressed.connect(func(): get_tree().change_scene_to_file(BATTLE))
	ui.add_child(back)


func _place_camera() -> void:
	# RTS view: 55 degrees down from in front of the row (units face -Z, so the camera sits on the -Z side)
	var target := Vector3(0, 1.0, 0)
	var pitch := deg_to_rad(55.0)
	cam.position = target + Vector3(0, sin(pitch), -cos(pitch)) * cam_dist
	cam.look_at(target, Vector3.UP)


func _select(i: int) -> void:
	if units.is_empty():
		return
	sel = wrapi(i, 0, units.size())
	for k in labels.size():
		labels[k].modulate = Color(1, 0.9, 0.2) if k == sel else Color(1, 1, 1)
	_update_hud()


func _update_hud() -> void:
	if units.is_empty():
		hud.text = "No units loaded"
		return
	var u := units[sel]
	hud.text = "%s  |  state: %s  |  states: %s\n<- -> unit   up/down state   1-8 all units   W walk test   R reset   Tab battle" % [
		u.name, u.state, ", ".join(u.states())]


func _cycle_state(step: int) -> void:
	var u := units[sel]
	var st := u.states()
	if st.is_empty():
		return
	var idx := st.find(u.state)
	u.play(st[wrapi(idx + step, 0, st.size())])
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = max(4.0, cam_dist - 1.0)
			_place_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = min(40.0, cam_dist + 1.0)
			_place_camera()
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_LEFT: _select(sel - 1)
		KEY_RIGHT: _select(sel + 1)
		KEY_UP: _cycle_state(-1)
		KEY_DOWN: _cycle_state(1)
		KEY_SPACE:
			units[sel].play(units[sel].state, 0.0)
			units[sel].anim.seek(0.0, true)  # play() on the running clip does not restart it
		KEY_W: _walk_test()
		KEY_R: _reset()
		KEY_TAB: get_tree().change_scene_to_file(BATTLE)
		_:
			var n: int = event.keycode - KEY_1
			if n >= 0 and n < 9:
				for u in units:
					var st := u.states()
					if n < st.size():
						u.play(st[n])
				_update_hud()


func _walk_test() -> void:
	walking = not walking
	for u in units:
		if walking:
			u.play("Walk" if u.has_state("Walk") else "Move")
		else:
			u.play("Idle")
	_update_hud()


func _reset() -> void:
	walking = false
	var x0 := -SPACING * (units.size() - 1) / 2.0
	for i in units.size():
		units[i].position = Vector3(x0 + i * SPACING, 0, 0)
		units[i].play("Idle")
	_update_hud()


func _process(delta: float) -> void:
	if not walking:
		return
	for u in units:
		if u.is_moving_state():
			u.position.z -= u.move_speed * delta  # forward is -Z
			if u.position.z < -8.0:
				u.position.z = 14.0
