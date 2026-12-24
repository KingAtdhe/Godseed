extends SceneTree
## Pictures of GLBs of the kit without importing them (make_buildings.py's quick look): IN=folder ONLY=name,name SHOT_DIR=out
## One picture per model, from the game's own angle and light; BACK=1 turns them round, CLOSE=0.6 comes nearer.
var files := []
var i := -1
var f := 0
var stage: Node3D
var cam: Camera3D
var mat: ShaderMaterial


func _initialize() -> void:
	var dir := OS.get_environment("IN")
	var only := OS.get_environment("ONLY").split(",", false)
	for n in DirAccess.get_files_at(dir):
		if n.ends_with(".glb") and not n.ends_with("_far.glb") and (only.is_empty() or Array(only).any(func(o): return n.to_lower().contains(o))):
			files.append(dir + "/" + n)
	stage = Node3D.new()
	root.add_child(stage)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.45, 0.55, 0.33)
	Look.sky_ambient(e, 0.66)
	Look.grade(e, 1.10, 1.02)
	we.environment = e
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -62, 0)
	sun.light_energy = 1.7
	sun.light_color = Color(1.0, 0.91, 0.77)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	stage.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(90, 90)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.40, 0.22)
	g.material_override = gm
	stage.add_child(g)
	cam = Camera3D.new()
	cam.fov = 40
	stage.add_child(cam)
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/prop.gdshader")
	mat.set_shader_parameter("albedo_arr", load("res://art/world/nature/T_PropArray.png"))
	mat.set_shader_parameter("normal_arr", load("res://art/world/nature/T_PropArray_N.png"))


func _process(_d: float) -> bool:
	f += 1
	if f % 4 != 0:
		return false
	if i >= 0 and i < files.size():
		root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("SHOT_DIR"), String(files[i]).get_file().get_basename()])
	i += 1
	if stage.has_node("m"):
		stage.get_node("m").free()
	if i >= files.size():
		return true
	var d := GLTFDocument.new()
	var st := GLTFState.new()
	d.append_from_file(files[i], st)
	var n: Node3D = d.generate_scene(st)
	n.name = "m"
	stage.add_child(n)
	var box := AABB()
	for m in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat
		box = (m as MeshInstance3D).get_aabb() if box.size == Vector3.ZERO else box.merge((m as MeshInstance3D).get_aabb())
	if OS.get_environment("BACK") != "":
		n.rotation.y = PI
	else:
		n.rotation.y = 0.45
	var k := float(OS.get_environment("CLOSE")) if OS.get_environment("CLOSE") != "" else 1.0
	var r := maxf(maxf(box.size.x, box.size.z), box.size.y * 1.1) * 1.55 * k
	var c := Vector3(0, box.size.y * 0.36, 0)
	cam.position = c + Vector3(0, sin(deg_to_rad(42.0)), cos(deg_to_rad(42.0))) * r
	cam.look_at(c)
	return false
