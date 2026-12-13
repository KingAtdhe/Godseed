extends SceneTree
## Renders candidate backgrounds for the title screen from the live world map, HUD hidden (not shipped).
## SHOT_DIR=out xvfb-run godot --path . --resolution 1920x1080 --fixed-fps 30 -s tests/probes/title_bg_shots.gd
var f := 0
var out := OS.get_environment("SHOT_DIR")
var w: Node
var started := false
# [focus x, focus z, yaw, pitch, distance]
var views := [[0.0, 0.0, 20.0, 24.0, 85.0], [0.0, 8.0, 200.0, 18.0, 70.0], [0.0, 120.0, 0.0, 26.0, 75.0],
		[-30.0, 70.0, 150.0, 20.0, 60.0]]


func _physics_process(_d: float) -> bool:
	f += 1
	if not started:
		started = true
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		return false
	w = current_scene
	if w == null or w.name != "WorldMap":
		return false
	for c in w.get_children():
		if c is CanvasLayer:
			c.visible = false
	var k := f / 40
	var ph := f % 40
	if k >= views.size():
		return true
	if ph == 1:
		var v: Array = views[k]
		w.cam.max_distance = 400.0
		w.cam.yaw_deg = v[2]
		w.cam.pitch_deg = v[3]
		w.cam.distance = v[4]
		w.cam._zoom_target = v[4]
		w.cam.look_at_point(Vector3(v[0], 0, v[1]))
	elif ph == 35:
		root.get_texture().get_image().save_png("%s/bg_%d.png" % [out, k])
		print("shot ", k)
	return false
