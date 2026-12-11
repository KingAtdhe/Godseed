extends SceneTree
## World map screenshots (needs a display + Vulkan, e.g. xvfb-run + Mesa lavapipe):
## SHOT_DIR=out xvfb-run godot --path . --resolution 1280x720 --fixed-fps 60 -s tests/probes/world_shots.gd
var f := 0
var game: Node
var out := OS.get_environment("SHOT_DIR")
var w: Node


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n)


func _look(p: Vector3, dist: float) -> void:
	w.cam.distance = dist
	w.cam._zoom_target = dist
	w.cam.look_at_point(p)


func _site3(id: String) -> Vector3:
	var p: Vector2 = w.gen.site(id)["pos"]
	return Vector3(p.x, 0, p.y)


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		return false
	w = current_scene
	if w == null or w.name != "WorldMap":
		return false
	match f:
		10: _look(Vector3(0, 0, 12), 330.0)
		40: _shot("v01_whole_world")
		45: _look(_site3("home") + Vector3(0, 0, -14), 80.0)
		75: _shot("v02_home_outer_wilds")
		80: _look(Vector3(0, 0, 0), 62.0)
		110: _shot("v03_godwell")
		115: _look(_site3("pass1_1") + Vector3(0, 0, 6), 42.0)
		145: _shot("v04_outer_pass")
		150: _look(_site3("shrine1"), 36.0)
		180: _shot("v05_shrine")
		185: _look(Vector3(WorldGen.polar(210.0, 135.0).x, 0, WorldGen.polar(210.0, 135.0).y), 95.0)
		215: _shot("v06_snow_sector")
		220: _look(Vector3(WorldGen.polar(270.0, 135.0).x, 0, WorldGen.polar(270.0, 135.0).y), 95.0)
		250: _shot("v07_steppe_sector")
		255: _look(Vector3(WorldGen.polar(150.0, 130.0).x, 0, WorldGen.polar(150.0, 130.0).y), 95.0)
		285: _shot("v08_marsh_sector")
		290: _look(Vector3(WorldGen.polar(330.0, 135.0).x, 0, WorldGen.polar(330.0, 135.0).y), 95.0)
		320: _shot("v09_forest_sector")
	return f > 325
