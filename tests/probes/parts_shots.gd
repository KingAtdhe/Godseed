extends SceneTree
## Aspect parts on every god body (not shipped): each body at Ascendant with its Exalted head piece and Ascendant
## back piece (Aspects A with PICK=a, B with PICK=b), seen from the front and from behind.
## ZOOM=1 looks at the head piece from close by. BODIES=Radiant,Huntmother limits the bodies.
## SHOT_DIR=out PICK=a xvfb-run -a godot --path . --resolution 640x640 --fixed-fps 30 -s tests/probes/parts_shots.gd
var out := OS.get_environment("SHOT_DIR")
var pick := 1 if OS.get_environment("PICK") == "b" else 0
var only := OS.get_environment("BODIES")
var f := 0
var jobs := []   # [domain, body index]
var ji := 0
var stage_root: Node3D
var cam: Camera3D
var u: Node3D
var t0 := 0


func _initialize() -> void:
	for dm in UnitDefs.DOMAIN_ORDER:
		for b in 2:
			if only == "" or only.split(",").has(UnitDefs.DOMAINS[dm]["bodies"][b]):
				jobs.append([dm, b])
	stage_root = Node3D.new()
	root.add_child(stage_root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.environment.ambient_light_energy = 0.9
	stage_root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.2
	stage_root.add_child(sun)
	cam = Camera3D.new()
	stage_root.add_child(cam)
	cam.current = true


func _physics_process(_d: float) -> bool:
	f += 1
	if ji >= jobs.size():
		return true
	var dm: String = jobs[ji][0]
	var b: int = jobs[ji][1]
	var k := f - t0
	if k == 1:
		if is_instance_valid(u):
			u.queue_free()
		var body: String = UnitDefs.DOMAINS[dm]["bodies"][b]
		u = UnitDefs.make(body)
		stage_root.add_child(u)
		load("res://scripts/fx/god_look.gd")._fit_height(u, 2.0)
		load("res://scripts/fx/god_look.gd").dress(u, dm, 4, {1: pick, 2: b, 3: pick, 4: pick})
	elif k == 20 or k == 30:
		var box: AABB = load("res://scripts/fx/god_look.gd")._aabb(u, stage_root)
		var c := box.get_center()
		var back := k == 30
		var d := Vector3(0.55, 0.35, (1.0 if back else -1.0)).normalized()
		var r := maxf(box.size.y, maxf(box.size.x, box.size.z)) * 1.25
		cam.position = c + d * r
		cam.look_at(c)
		if OS.get_environment("ZOOM") != "":
			for p in u.find_children("*", "Node3D", true, false):
				if p.has_meta("aspect_part") and p.get_meta("aspect_part") == "head":
					var at := (p as Node3D).global_position - Vector3(0, 0.12, 0)
					cam.position = at + d * 1.9
					cam.look_at(at)
	elif k == 22 or k == 32:
		var body: String = UnitDefs.DOMAINS[dm]["bodies"][b]
		var name := "parts_%s_%s_%s.png" % [body, "b" if pick else "a", "back" if k == 32 else "front"]
		root.get_texture().get_image().save_png(out + "/" + name)
		print("shot ", name)
		if k == 32:
			ji += 1
			t0 = f
	return false
