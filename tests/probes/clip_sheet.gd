extends SceneTree
## Pose strips of every character (not shipped): for each unit a row of frames of Idle, Walk, Attack, Hit / cast and
## Death, lit like a battle, with the ground. GROUP=troops|champions|gods|hollow SHOT_DIR=out
## PLAN="shoot@2.0,Attack@0.8,Death@1.0" = raw clip or state names at seconds into the clip; VIEW=side|front|back|top
## xvfb-run -a godot --path . --resolution 300x300 -s tests/probes/clip_sheet.gd
var jobs: Array = []
var ids: Array = []
var i := -1
var k := 0
var u: Unit
var cam: Camera3D
var w: Node3D
var wait := 0
var strip: Image
var plan: Array = []


func _initialize() -> void:
	match OS.get_environment("GROUP"):
		"troops": ids = UnitDefs.TROOPS.keys() + ["EmberSapling"]
		"champions": ids = UnitDefs.CHAMPIONS.keys()
		"gods":
			for d in UnitDefs.DOMAIN_ORDER:
				ids += [UnitDefs.DOMAINS[d]["sapling"]] + UnitDefs.DOMAINS[d]["bodies"]
		_: ids = UnitDefs.HOLLOW.keys() if OS.get_environment("IDS") == "" else Array(OS.get_environment("IDS").split(","))
	if OS.get_environment("IDS") != "":
		ids = Array(OS.get_environment("IDS").split(","))
	w = Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.45, 0.5, 0.55)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.75)
	e.ambient_light_energy = 0.7
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.5, 0.35)
	pm.material = mat
	g.mesh = pm
	w.add_child(g)
	cam = Camera3D.new()
	cam.fov = 30
	w.add_child(cam)


func _process(_d: float) -> bool:
	wait -= 1
	if wait > 0:
		return false
	if u != null and k > 0:
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		strip.blit_rect(im, Rect2i(0, 0, 300, 300), Vector2i((k - 1) * 300, 0))
	if u == null or k >= plan.size():
		if u != null:
			strip.save_png("%s/clip_%s.png" % [OS.get_environment("SHOT_DIR"), ids[i]])
			u.queue_free()
		i += 1
		if i >= ids.size():
			return true
		u = UnitDefs.make(ids[i]) as Unit
		if u == null:
			print("NO UNIT ", ids[i])
			return false
		w.add_child(u)
		plan = []
		var st := u.states()
		var mv := "Walk" if "Walk" in st else "Move"
		var early := u is SiegeUnit   # an engine throws at once
		var atk := "Attack" if "Attack" in st else ("Cast" if "Cast" in st else "Idle")
		for q in [["Idle", 0.1], [mv, 0.0], [mv, 0.25], [mv, 0.5], [mv, 0.75], [atk, 0.06 if early else 0.2], [atk, 0.16 if early else 0.45], [atk, 0.6 if early else 0.7],
				["Death", 0.5], ["Death", 1.0]]:
			plan.append(q)
		if OS.get_environment("PLAN") != "":
			plan = []
			for q in OS.get_environment("PLAN").split(","):
				plan.append([q.get_slice("@", 0), float(q.get_slice("@", 1)), "s"])
		print(ids[i], "  ", st)
		strip = Image.create(300 * plan.size(), 300, false, Image.FORMAT_RGB8)
		var h := maxf(u.bar_height, 1.6) * (1.6 if early else 1.0) * (float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 1.0)
		cam.look_at_from_position(Vector3(h * 1.6, h * 1.15, -h * 2.3), Vector3(0, h * 0.45, 0))
		var views := {"side": Vector3(2.9, 0.6, 0), "front": Vector3(0, 0.6, -2.9), "back": Vector3(0, 0.8, 2.9), "top": Vector3(0.01, 3.3, 0.3)}
		if views.has(OS.get_environment("VIEW")):
			cam.look_at_from_position(views[OS.get_environment("VIEW")] * h, Vector3(0, h * 0.45, 0))
		k = 0
		wait = 2
		return false
	var p: Array = plan[k]
	if p[0] == "Death":   # the real death: horses and beasts fall by code
		if u.alive:
			u.anim.play()
			u.anim.speed_scale = 1.0
			u.die()
			k += 1
			wait = int(OS.get_environment("DEATH_WAIT")) if OS.get_environment("DEATH_WAIT") != "" else 20
			return false
		k += 1
		wait = 70
		return false
	if u.has_state(p[0]):
		u.play(p[0], 0.0)
		u.anim.seek(float(p[1]) if p.size() > 2 else u.clip_length(p[0]) * float(p[1]) * 0.999, true)
		u.anim.pause()
	k += 1
	wait = 3
	return false
