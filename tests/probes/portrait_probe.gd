extends SceneTree
## Renders head-and-shoulders portraits (art/ui/portraits) for units with no reference image: IDS=Militia,Slinger
var ids: PackedStringArray
var i := -1
var f := 0
var w: Node3D
var cam: Camera3D
var u: Unit
func _initialize():
	ids = OS.get_environment("IDS").split(",")
	w = Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(1, 1, 1, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.85)
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.4
	w.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 30
	w.add_child(cam)
	root.transparent_bg = true
func _process(_d) -> bool:
	f += 1
	if f % 12 == 1:
		if u:
			root.get_texture().get_image().save_png("res://art/ui/portraits/%s.png" % ids[i])
			u.queue_free()
		i += 1
		if i >= ids.size():
			quit()
			return true
		u = UnitDefs.make(ids[i])
		w.add_child(u)
		u.rotation.y = PI + 0.35
		var h: float = float(OS.get_environment("H_" + ids[i])) if OS.get_environment("H_" + ids[i]) != "" else u.bar_height * 0.78
		var d: float = float(OS.get_environment("D_" + ids[i])) if OS.get_environment("D_" + ids[i]) != "" else 1.6 * maxf(1.0, h / 1.6)
		cam.look_at_from_position(Vector3(0.25 * d, h + 0.05 + d * 0.3, d), Vector3(0, h - 0.12, 0))
	return false
