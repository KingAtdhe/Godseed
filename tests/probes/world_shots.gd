extends SceneTree
## World map screenshots (needs a display + Vulkan, e.g. xvfb-run + Mesa lavapipe):
## SHOT_DIR=out xvfb-run godot --path . --resolution 1280x720 --fixed-fps 60 -s tests/probes/world_shots.gd
var f := 0
var game: Node
var out := OS.get_environment("SHOT_DIR")


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n)


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		return false
	var w := current_scene
	if w == null or w.name != "WorldMap":
		return false
	var cam = w.cam
	match f:
		10:
			cam.distance = 170.0
			cam._zoom_target = 170.0
			cam.look_at_point(Vector3(0, 0, 0))
		40:
			_shot("w01_island")
		45:
			cam.distance = 75.0
			cam._zoom_target = 75.0
			cam.look_at_point(Vector3(20, 0, 50))
		75:
			_shot("w02_home_region")
		80:
			# send a gather march and an attack march so the map has movement
			w._open_site(WorldGen.site("farm1"))
			w._send("gather", WorldGen.site("farm1"))
			w._open_site(WorldGen.site("camp2"))
			w._send("attack", WorldGen.site("camp2"))
			Engine.time_scale = 1.0
		200:
			cam.distance = 38.0
			cam._zoom_target = 38.0
			var m: Dictionary = game.marches[1]
			var p: Vector2 = game.march_pos(m)
			cam.look_at_point(Vector3(p.x, 0, p.y))
		230:
			w._open_march(game.marches[1]["id"])
		240:
			_shot("w03_march_close")
		245:
			w._close_panel()
			cam.distance = 60.0
			cam._zoom_target = 60.0
			cam.look_at_point(Vector3(0, 0, -6))
		275:
			_shot("w04_ember_core")
		280:
			cam.distance = 32.0
			cam._zoom_target = 32.0
			cam.look_at_point(Vector3(28, 0, 70))
			w._open_site(WorldGen.site("home"))
		310:
			_shot("w05_city_panel")
		315:
			w._close_panel()
			cam.distance = 70.0
			cam._zoom_target = 70.0
			cam.look_at_point(Vector3(-85, 0, -30))
		345:
			_shot("w06_snow_west")
		350:
			cam.look_at_point(Vector3(-80, 0, 40))
		380:
			_shot("w07_marsh")
	return f > 385
