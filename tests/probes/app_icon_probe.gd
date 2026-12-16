extends SceneTree
## Renders the Ember Seed without background for the app icon (not shipped); tools/textures/app_icon.py makes the
## icon files from it. OUT=/tmp/seed.png xvfb-run -a godot --path . --resolution 1024x1024 -s tests/probes/app_icon_probe.gd
var f := 0
var cam: Camera3D
var m: Node3D


func _initialize() -> void:
	root.transparent_bg = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.75, 0.65)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	w.add_child(env)
	for l in [[Vector3(-35, 30, 0), 1.5, Color(1, 0.93, 0.82)], [Vector3(-20, -150, 0), 2.2, Color(1, 0.6, 0.25)]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_energy = l[1]
		d.light_color = l[2]
		w.add_child(d)
	m = (load("res://art/ember_seed/SM_Ember_Seed.glb") as PackedScene).instantiate()
	w.add_child(m)
	m.rotation.y = deg_to_rad(float(OS.get_environment("YAW")))
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	w.add_child(cam)


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		var b := AABB()
		for n in m.find_children("*", "MeshInstance3D", true, false):
			var k: AABB = n.global_transform * n.get_aabb()
			b = k if b.size == Vector3.ZERO else b.merge(k)
		cam.size = maxf(b.size.y, b.size.x) * 1.15
		var c := b.get_center()
		cam.look_at_from_position(c + Vector3(0, 0.25, 1).normalized() * 20.0, c)
	if f < 20:
		return false
	root.get_texture().get_image().save_png(OS.get_environment("OUT"))
	return true
