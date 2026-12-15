extends SceneTree
## Building level looks (not shipped): the same three buildings at level 5, 15 and 25, close up.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/tier_shots.gd
var f := 0
var out := OS.get_environment("SHOT_DIR")
var c: Node
var game: Node
var levels := [5, 15, 25]
var i := 0
var t0 := 0


func _open(lv: int) -> void:
	game._reset()
	game.faith_total = 500000
	for id in ["sanctum", "barracks", "archeryrange", "stables", "warcamp", "hospital", "farm", "temple"]:
		game.buildings[id] = lv
	change_scene_to_file("res://scenes/city/City.tscn")
	t0 = f


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		game = root.get_node("Game")
		_open(levels[0])
		return false
	c = current_scene
	if c == null or c.name != "City":
		return false
	var k := f - t0
	if k == 10:
		var p: Vector2 = c.plots["barracks"]["pos"]
		c.cam.distance = 34.0; c.cam._zoom_target = 34.0; c.cam.look_at_point(Vector3(p.x, 0, p.y + 4))
	elif k == 40:
		root.get_texture().get_image().save_png(out + "/tier_lv%d.png" % levels[i]); print("shot ", levels[i])
		c.cam.distance = 120.0; c.cam._zoom_target = 120.0; c.cam.look_at_point(Vector3(0, 0, 8))
	elif k == 70:
		root.get_texture().get_image().save_png(out + "/tier_city_lv%d.png" % levels[i])
		i += 1
		if i >= levels.size():
			return true
		_open(levels[i])
	return false
