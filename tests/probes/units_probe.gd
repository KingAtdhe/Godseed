extends SceneTree
## Lines up built units (UnitDefs.make) and takes screenshots: idle, mid-walk and mid-attack. Checks weapons in
## the hands, riders in the saddle, clip aliases and the procedural siege / god animation.
## SHOT_DIR=out UNITS=Spearmen,Knights xvfb-run godot --path . --resolution 1600x900 --fixed-fps 30 \
##     -s tests/probes/units_probe.gd
var out := OS.get_environment("SHOT_DIR")
var ids: PackedStringArray
var units: Array[Unit] = []
var cam: Camera3D
var f := 0
var tag := OS.get_environment("TAG")


func _initialize() -> void:
	var env_ids := OS.get_environment("UNITS")
	ids = env_ids.split(",") if env_ids != "" else PackedStringArray(["Spearmen", "Templars", "Godguard", "Bowmen",
			"Arbalests", "Knights", "Kael", "Seraphine"])
	var ax := {"x": Vector3(1, 0, 0), "-x": Vector3(-1, 0, 0), "y": Vector3(0, 1, 0), "-y": Vector3(0, -1, 0),
			"z": Vector3(0, 0, 1), "-z": Vector3(0, 0, -1)}
	for k in ["AXIS_R", "AXIS_L", "FLAT_R", "FLAT_L", "SHIELD_OUT", "SHIELD_UP", "BACK"]:
		var v := OS.get_environment(k)
		if v != "" and ax.has(v):
			match k:
				"AXIS_R": WeaponFit.axis_r = ax[v]
				"AXIS_L": WeaponFit.axis_l = ax[v]
				"FLAT_R": WeaponFit.flat_r = ax[v]
				"FLAT_L": WeaponFit.flat_l = ax[v]
				"SHIELD_OUT": WeaponFit.shield_out = ax[v]
				"SHIELD_UP": WeaponFit.shield_up = ax[v]
				"BACK": WeaponFit.back_dir = ax[v]
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.45, 0.5, 0.55)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.72)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 25, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	w.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.38, 0.36, 0.3)
	pm.material = gm
	g.mesh = pm
	w.add_child(g)
	var spacing := float(OS.get_environment("SPACING")) if OS.get_environment("SPACING") != "" else 3.2
	var x0 := -spacing * (ids.size() - 1) * 0.5
	for i in ids.size():
		var u := UnitDefs.make(ids[i])
		if u == null:
			continue
		u.position = Vector3(x0 + i * spacing, 0, 0)
		u.rotation.y = PI + float(OS.get_environment("YAW")) if OS.get_environment("YAW") != "" else PI * 1.0
		w.add_child(u)
		units.append(u)
		var l := Label3D.new()
		l.text = ids[i]
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 48
		l.pixel_size = 0.006
		l.position = Vector3(0, u.bar_height + 0.4, 0)
		u.add_child(l)
	cam = Camera3D.new()
	w.add_child(cam)
	var width := spacing * ids.size()
	var dist := float(OS.get_environment("DIST")) if OS.get_environment("DIST") != "" else maxf(6.0, width * 0.62)
	cam.look_at_from_position(Vector3(0, dist * 0.32, dist), Vector3(0, 1.0, 0))
	cam.fov = 40


func _process(_d: float) -> bool:
	f += 1
	match f:
		20:
			_shot("a_idle")
			for u in units:
				u.loop(u._move_state())
		32:
			_shot("b_walk")
		40:
			for u in units:
				u.play("Attack")
		52:
			_shot("c_attack1")
		58:
			_shot("c_attack2")
		64:
			_shot("c_attack3")
		70:
			for u in units:
				if u.has_state("Cheer"):
					u.play("Cheer")
		90:
			_shot("d_cheer")
			for u in units:
				print(u.display_name, " states=", u.states(), " hp=", u.max_hp, " dmg=", snappedf(u.damage, 0.1),
						" def=", u.defence, " spd=", snappedf(u.move_speed, 0.01), " range=", u.attack_range,
						" clip_speed=", u.clip_speed)
		100:
			return true
	return false


func _shot(n: String) -> void:
	if out != "" and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%s%s.png" % [out, tag, n])
