extends SceneTree
## Films the moves of one or more characters side by side, clip after clip, on the battle's grass (not shipped): JPEG frames
## for a preview video. IDS=Rotroot,Tidelord PLAN="Idle,Walk,Walk,Attack,Attack,Hit,Cheer,Death"
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1280x640 --fixed-fps 30 -s tests/probes/moves_film.gd
var ids: PackedStringArray
var plan: PackedStringArray
var us: Array = []
var k := -1
var left := 0
var n := 0
var tag: Label


func _initialize() -> void:
	ids = OS.get_environment("IDS").split(",")
	plan = (OS.get_environment("PLAN") if OS.get_environment("PLAN") != "" else "Idle,Walk,Walk,Attack,Attack,Hit,Cheer,Death").split(",")
	_start.call_deferred()


func _start() -> void:
	await process_frame
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.36, 0.42, 0.48)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.68, 0.78)
	env.environment.ambient_light_energy = 0.75
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, PI + 0.7, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	w.add_child(sun)
	var g := MeshInstance3D.new()
	g.mesh = PlaneMesh.new()
	(g.mesh as PlaneMesh).size = Vector2(80, 80)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.30, 0.38, 0.19)
	m.roughness = 1.0
	g.material_override = m
	w.add_child(g)
	for i in ids.size():
		var u := UnitDefs.make(ids[i])
		w.add_child(u)
		u.global_position = Vector3((i - (ids.size() - 1) * 0.5) * -6.4, 0, 0)
		u.set_physics_process(false)
		us.append(u)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 34.0
	cam.look_at_from_position(Vector3(4.5, 5.4, -15.0) * (float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 1.0), Vector3(0, 1.9, 0))
	cam.current = true
	tag = Label.new()
	tag.position = Vector2(24, 16)
	tag.add_theme_font_size_override("font_size", 34)
	root.add_child(tag)
	await process_frame
	_next()
	process_frame.connect(_frame)


func _next() -> void:
	k += 1
	if k >= plan.size():
		print("moves_film: %d frames" % n)
		quit()
		return
	var st := plan[k]
	tag.text = {"Attack": "Blow", "Hit": "Flinch", "Cheer": "Roar"}.get(st, st)
	left = 0
	for u: Unit in us:
		if st == "Death":
			u.anim.speed_scale = 1.0
			u.play("Death", 0.2)
			left = maxi(left, int(u.clip_length("Death") * 30.0) + 30)
		else:
			u.play(st, 0.25)
			if k == 0 or plan[k - 1] != st or st in ["Attack", "Hit"]:
				u.anim.seek(0.0, true)
			var sp := maxf(absf(u.anim.get_playing_speed()), 0.1)
			left = maxi(left, int(u.clip_length(st) / sp * 30.0))


func _frame() -> void:
	root.get_texture().get_image().save_jpg("%s/m_%04d.jpg" % [OS.get_environment("SHOT_DIR"), n], 0.93)
	n += 1
	left -= 1
	if left <= 0:
		_next()
