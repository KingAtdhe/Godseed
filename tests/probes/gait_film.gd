extends SceneTree
## Side on and close, over a ground with a line every half metre, the camera standing still while the unit passes: does
## each hoof, foot and wheel stay on its line? (not shipped.) MARCH=1: at a march's pace (6 m/s, x1.35). STEP=3 frames apart.
## VIEW=back|three  IDS=Lancers,Ram SHOT_DIR=out xvfb-run -a godot --path . --resolution 300x240 --fixed-fps 30 -s tests/probes/gait_film.gd
const COLS := 6
var ids: Array = []
var i := -1
var f := 0
var u: Unit
var w: Node3D
var cam: Camera3D
var strip: Image
var ground := 0.0


func _initialize() -> void:
	ids = Array(OS.get_environment("IDS").split(","))
	w = Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.68, 0.74)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.85)
	e.ambient_light_energy = 0.9
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 60, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	for k in 200:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(30, 0.1, 0.5)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.5, 0.36) if k % 2 == 0 else Color(0.53, 0.58, 0.43)
		b.material = mat
		m.mesh = b
		m.position = Vector3(0, -0.05, 20.0 - k * 0.5)
		w.add_child(m)
	cam = Camera3D.new()
	cam.fov = 28
	w.add_child(cam)


func _process(delta: float) -> bool:
	if u == null:
		i += 1
		if i >= ids.size():
			return true
		u = UnitDefs.make(ids[i])
		w.add_child(u)
		ground = u.move_speed
		if OS.get_environment("MARCH") != "":
			u.scale = Vector3.ONE * 1.35
			ground = 6.0
			u.travel(ground)
		else:
			u.play(u._move_state())
		u.position.z = 0.0
		f = 0
		strip = Image.create(root.size.x * COLS, root.size.y, false, Image.FORMAT_RGB8)
		return false
	f += 1
	u.position.z -= ground * delta
	var step := int(OS.get_environment("STEP")) if OS.get_environment("STEP") != "" else 3
	var from := 40
	if f == from - 2:
		var h := maxf(u.bar_height, 1.7) * u.scale.x
		var mid := u.position.z - ground * delta * (2 + step * (COLS - 1) / 2.0)
		var at: Vector3 = {"back": Vector3(1.0, 0.5, 2.6), "three": Vector3(2.4, 0.9, -1.6)}.get(OS.get_environment("VIEW"), Vector3(2.7, 0.35, 0.0))
		cam.look_at_from_position(Vector3(0, h * 0.42, mid) + at * h, Vector3(0, h * 0.42, mid))
	for k in COLS:
		if f == from + k * step:
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			strip.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(k * root.size.x, 0))
	if f > from + COLS * step:
		strip.save_png("%s/gait_%s.png" % [OS.get_environment("SHOT_DIR"), ids[i]])
		u.free()
		u = null
	return false
