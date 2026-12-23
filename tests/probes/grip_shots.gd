extends SceneTree
## The right hand on its weapon, close up (not shipped): is the staff in the hand or beside it? One strip a unit: idle,
## the throw or blow at four times, from in front and from behind the hand.
## IDS=Benedikt,Nerys SHOT_DIR=out xvfb-run -a godot --path . --resolution 300x300 -s tests/probes/grip_shots.gd
const SHOTS := [["Idle", 0.5], ["Attack", 0.5], ["Attack", 0.9], ["Attack", 1.1], ["Attack", 1.3], ["Attack", 1.6]]
var ids: Array = []
var i := -1
var k := 0
var wait := 0
var u: Unit
var cam := Camera3D.new()
var strip: Image


func _initialize() -> void:
	ids = Array(OS.get_environment("IDS").split(","))
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.45, 0.5, 0.55)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	root.add_child(sun)
	cam.fov = 30
	root.add_child(cam)


func _process(_d: float) -> bool:
	wait -= 1
	if wait > 0:
		return false
	if u != null and k > 0:
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		strip.blit_rect(im, Rect2i(0, 0, 300, 300), Vector2i((k - 1) * 300, 0))
	if u == null or k >= SHOTS.size() * 2:
		if u != null:
			strip.save_png("%s/clip_%s.png" % [OS.get_environment("SHOT_DIR"), ids[i]])
			u.free()
		i += 1
		if i >= ids.size():
			return true
		u = UnitDefs.make(ids[i])
		root.add_child(u)
		strip = Image.create(300 * SHOTS.size() * 2, 300, false, Image.FORMAT_RGB8)
		k = 0
		wait = 3
		return false
	var s: Array = SHOTS[k % SHOTS.size()]
	u.play(s[0], 0.0)
	u.anim.seek(s[1], true)
	u.anim.pause()
	var at: Vector3 = (u as RiggedUnit)._hand_at("RightHand")
	var d := Vector3(1.0, 0.35, -1.0) if k < SHOTS.size() else Vector3(-1.0, 0.35, -1.0)
	cam.look_at_from_position(at + d.normalized() * 2.1 * u.model_scale, at)
	k += 1
	wait = 4
	return false
