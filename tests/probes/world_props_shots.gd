extends SceneTree
## Close-ups of every kind of world-map structure (needs a display + Vulkan, e.g. xvfb-run + Mesa lavapipe):
## SHOT_DIR=out xvfb-run godot --path . --resolution 1280x720 --fixed-fps 60 -s tests/probes/world_props_shots.gd
var f := 0
var game: Node
var out := OS.get_environment("SHOT_DIR")
var w: Node
var views: Array = []   # [name, point, distance]


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		return false
	w = current_scene
	if w == null or w.name != "WorldMap":
		return false
	if views.is_empty():
		var seen := {}
		for s in w.gen.sites:
			var key: String = s["kind"] + ("_" + s["res"] if s["kind"] == "node" else "")
			if seen.has(key) or (OS.get_environment("ONLY") != "" and not key in OS.get_environment("ONLY").split(",")):
				continue
			seen[key] = true
			var p: Vector2 = s["pos"]
			var dist: float = {"heart": 40.0, "pass": 44.0, "city": 34.0, "gate": 34.0}.get(s["kind"], 26.0)
			views.append([key, Vector3(p.x, 0, p.y), dist])
		for bi in mini(2, w.gen.bridges.size()):
			var bp: Vector2 = w.gen.bridges[bi][0]
			views.append(["bridge%d" % bi, Vector3(bp.x, 0, bp.y), 34.0])
		views.append(["home_wide", Vector3(w.gen.site("home")["pos"].x, 0, w.gen.site("home")["pos"].y - 14), 80.0])
		f = 0
		return false
	var i := f / 30
	if i >= views.size():
		return true
	var v: Array = views[i]
	if f % 30 == 1:
		w.cam.distance = v[2]
		w.cam._zoom_target = v[2]
		w.cam.look_at_point(v[1])
	elif f % 30 == 29:
		root.get_texture().get_image().save_png(out + "/p_" + v[0] + ".png")
		print("shot ", v[0])
	return false
