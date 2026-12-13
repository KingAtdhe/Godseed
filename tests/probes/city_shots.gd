extends SceneTree
## City close-ups (not shipped): the gatehouse and walls, a street, the Sanctum plaza with the Seed.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/city_shots.gd
var f := 0
var out := OS.get_environment("SHOT_DIR")
var c: Node
var views := [["city_gate", Vector3(0, 0, 58), 40.0], ["city_street", Vector3(-30, 0, 20), 34.0],
		["city_plaza", Vector3(0, 0, 8), 38.0], ["city_wall_east", Vector3(58, 0, -10), 34.0]]


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		var game: Node = root.get_node("Game")
		game._reset()
		for id in ["farm", "lumbercamp", "temple", "barracks", "archeryrange", "warcamp", "walls"]:
			game.buildings[id] = 4
		change_scene_to_file("res://scenes/city/City.tscn")
		return false
	c = current_scene
	if c == null or c.name != "City":
		return false
	var k := f - 10
	if k < 0:
		return false
	var vi := k / 30
	if vi >= views.size():
		return true
	if k % 30 == 0:
		c.cam.distance = views[vi][2]
		c.cam._zoom_target = views[vi][2]
		c.cam.look_at_point(views[vi][1])
	elif k % 30 == 28:
		root.get_texture().get_image().save_png(out + "/" + views[vi][0] + ".png")
		print("shot ", views[vi][0])
	return false
