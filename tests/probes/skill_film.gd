extends SceneTree
## Every champion's skill, every god body's blow and every Sapling's attack in a small real fight, five pictures each:
## the start, just before it lands, just after, +0.4 s, +0.9 s (not shipped). Prints when and whom it touched.
## GROUP=champions|gods SHOT_DIR=out xvfb-run -a godot --path . --resolution 480x320 --fixed-fps 30 -s tests/probes/skill_film.gd
var ids: Array = []
var i := -1
var u: Unit
var w: Node3D
var field: Node3D
var cam: Camera3D
var strip: Image
var at := []
var acting := false
var f := 0
var told := 0
var hit := 0.0
var t := 0.0


func _initialize() -> void:
	ids = UnitDefs.CHAMPION_ORDER.duplicate() if OS.get_environment("GROUP") != "gods" else UnitDefs.GODS.keys() + UnitDefs.SAPLINGS.keys() + ["EmberSapling"]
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
	pm.size = Vector2(80, 80)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.5, 0.35)
	pm.material = mat
	g.mesh = pm
	w.add_child(g)
	cam = Camera3D.new()
	cam.fov = 38
	w.add_child(cam)


func _add(id: String, team: int, p: Vector3) -> Unit:
	var n := UnitDefs.make(id)
	n.position = p
	if team == 1:
		n.rotation.y = PI
	field.add_child(n)
	n.setup_battle(team)
	n.max_hp *= 4.0
	n.hp = n.max_hp * 0.6
	return n


func _physics_process(d: float) -> bool:
	f += 1
	if u == null or not is_instance_valid(u) or at.size() >= 5 or f > 600:
		if strip != null:
			if at.size() < 5:
				print(ids[i], "  NO SKILL SEEN, pictures ", at.size())
			strip.save_png("%s/clip_%s.png" % [OS.get_environment("SHOT_DIR"), ids[i]])
			field.free()
		i += 1
		if i >= ids.size():
			return true
		f = 0
		at = []
		acting = false
		field = Node3D.new()
		w.add_child(field)
		u = _add(ids[i], 0, Vector3(0, 0, 2.0))
		var far := -4.5 if u.ranged else -1.2
		for x in [-1.6, 0.0, 1.6]:
			_add("Husk", 1, Vector3(x, 0, far))
		_add("Spearmen", 0, Vector3(-2.6, 0, 1.2))
		_add("Shieldwardens", 0, Vector3(2.6, 0, 1.2))
		u._skill_t = 2.0
		strip = Image.create(480 * 5, 320, false, Image.FORMAT_RGB8)
		var mid := Vector3(0, 0.9, (2.0 + far) * 0.5)
		cam.look_at_from_position(mid + Vector3(6.5, 5.0, 5.0) * (1.25 if u.ranged else 0.95), mid)
		return false
	if not acting:
		if u.busy() and (u.skill == "" or u._skill_t > 8.0) and f > 5:
			acting = true
			t = 0.0
			hit = u._events[0][0] if not u._events.is_empty() else 0.5
			var foes := 0
			for n in field.get_children():
				if n is Unit and n.team == 1 and n.alive:
					foes += 1
			print("%-14s %-8s %-18s clip %s, lands at %.2f s, target %.1f m away" % [ids[i], u.skill, u.skill_name, u._action, hit,
					u.edge_distance(u.target) if is_instance_valid(u.target) and u.target else -1.0])
		return false
	t += d
	var marks := [0.1, hit - 0.06, hit + 0.1, hit + 0.4, hit + 0.9]
	if t >= marks[at.size()]:
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		strip.blit_rect(im, Rect2i(0, 0, 480, 320), Vector2i(at.size() * 480, 0))
		at.append(t)
	return false
