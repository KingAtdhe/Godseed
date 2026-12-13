extends Node3D
## Unit showcase / animation test bench: every unit in the game stands in rows (one row per group: the hand-made
## T1 units, each troop class T2-T5, elites, champions, god bodies, Saplings) under a camera that follows the
## selected unit. Phone: the buttons at the bottom (previous / next unit, next state, all play it, walk test).
##   Left / Right : select a unit (yellow name)        Up / Down : previous / next state of the selected unit
##   1..8         : play state N on EVERY unit          Space     : replay the selected unit's current state
##   W            : walk test - every unit walks/moves forward at its authored speed (checks foot sliding in game)
##   R            : reset positions                     Mouse wheel : zoom
##   Tab          : back to the battle sandbox (also the "Battle" button)
## Units come from res://scenes/units/*.tscn, so this also checks that every scene and clip imports correctly.

const GROUPS := [
	["Militia", "Slinger", "Outrider", "Ram", "EmberSapling", "EmberSeed", "Flameborn"],
	["Spearmen", "Shieldwardens", "Templars", "Godguard", "Ashborn", "Sunguard"],
	["Bowmen", "Longbows", "Arbalests", "Starshot", "Veil"],
	["Lancers", "Knights", "DreadRiders", "Paragons", "Stormriders"],
	["Catapult", "Trebuchet", "SiegeTower", "TitanEngine", "Rootbreaker"],
	["Kael", "Dorran", "Mira", "Ysra", "Toma", "Odrin", "Nerys", "Bram", "Kaya", "Lio", "Oona", "Fenn", "Sela"],
	["Hale", "Pip", "Morvane", "Vesper", "Silas", "Edda", "Corin", "Seraphine", "Tavian", "Iria", "Aldric", "Benedikt"],
	["Kilnwalker", "Leviathan", "Tempest", "Elderwood", "Huntmother", "Reaper", "Wraithlord", "Sunknight", "Radiant"],
	["TideSapling", "VerdantSapling", "UmbraSapling", "AurumSapling"],
]
const ROW_GAP := 7.0
const SPACING := 4.0
const BATTLE := "res://scenes/game/Battlefield.tscn"

var units: Array[Unit] = []
var labels: Array[Label3D] = []
var sel := 0
var walking := false
var cam: Camera3D
var cam_dist := 16.0
var hud: Label


var homes: Array[Vector3] = []


func _ready() -> void:
	_build_world()
	for r in GROUPS.size():
		var row: Array = GROUPS[r]
		var gap := SPACING * (2.0 if r == 7 else (1.4 if r in [3, 4] else 1.0))
		var x0 := -gap * (row.size() - 1) / 2.0
		for i in row.size():
			var u := UnitDefs.make(row[i])
			if u == null:
				continue
			u.position = Vector3(x0 + i * gap, 0, r * ROW_GAP)
			u.rotation.y = PI  # face the camera
			add_child(u)
			units.append(u)
			homes.append(u.position)
			var l := Label3D.new()
			l.text = u.display_name if u.display_name != "" else row[i]
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.font_size = 56
			l.pixel_size = 0.006
			l.position = Vector3(0, u.bar_height + 0.4, 0)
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
	var bar := HBoxContainer.new()
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.anchor_right = 1.0
	bar.offset_top = -110
	bar.offset_bottom = -20
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 14)
	ui.add_child(bar)
	for spec in [["< Unit", func(): _select(sel - 1)], ["Unit >", func(): _select(sel + 1)],
			["Row ^", func(): _jump_row(-1)], ["Row v", func(): _jump_row(1)],
			["Next state", func(): _cycle_state(1)], ["Walk test", _walk_test], ["World", func():
				get_tree().change_scene_to_file("res://scenes/world/WorldMap.tscn")]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(190, 86)
		b.add_theme_font_size_override("font_size", 26)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(spec[1])
		bar.add_child(b)


func _place_camera() -> void:
	# looks at the selected unit from in front (the units face +Z, toward the camera)
	var target := Vector3(0, 1.0, 0)
	if not units.is_empty():
		target = units[sel].global_position + Vector3.UP * minf(units[sel].bar_height * 0.45, 2.5)
	var pitch := deg_to_rad(30.0)
	var d := cam_dist * (1.0 if units.is_empty() else clampf(units[sel].bar_height / 2.2, 0.8, 2.6))
	cam.position = target + Vector3(0, sin(pitch), cos(pitch)) * d
	cam.look_at(target, Vector3.UP)


func _select(i: int) -> void:
	if units.is_empty():
		return
	sel = wrapi(i, 0, units.size())
	for k in labels.size():
		labels[k].modulate = Color(1, 0.9, 0.2) if k == sel else Color(1, 1, 1)
	_place_camera()
	_update_hud()


func _update_hud() -> void:
	if units.is_empty():
		hud.text = "No units loaded"
		return
	var u := units[sel]
	hud.text = "%d/%d  %s  |  state: %s  |  states: %s" % [sel + 1, units.size(), u.display_name, u.state,
		", ".join(_states(u))]


## The unit's states without the raw lowercase clip names of the rigged models.
func _states(u: Unit) -> PackedStringArray:
	var out := PackedStringArray()
	for st in u.states():
		if st.length() > 0 and st[0] == st[0].to_upper():
			out.append(st)
	return out


func _cycle_state(step: int) -> void:
	var u := units[sel]
	var st := _states(u)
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


## Jumps to the first unit of the previous / next row.
func _jump_row(step: int) -> void:
	if units.is_empty():
		return
	var z := units[sel].position.z + step * ROW_GAP
	for i in units.size():
		if is_equal_approx(homes[i].z, z):
			_select(i)
			return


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
	for i in units.size():
		units[i].position = homes[i]
		units[i].play("Idle")
	_update_hud()


func _process(delta: float) -> void:
	if not walking:
		return
	for u in units:
		if u.is_moving_state():
			u.position.z += u.move_speed * delta  # they face +Z
			if u.position.z > _home_z(u) + 3.0:
				u.position.z = _home_z(u) - 3.0
	_place_camera()


func _home_z(u: Unit) -> float:
	return homes[units.find(u)].z
