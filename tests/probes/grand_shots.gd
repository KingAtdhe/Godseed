extends SceneTree
## Grand models (not shipped): every building at level 25, a city view plus close-ups, and the render cost.
## ONLY=academy,quarry limits the close-ups. DOMAIN=tide shows another god's city (its building, banners, light).
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/grand_shots.gd
var f := 0
var out := OS.get_environment("SHOT_DIR")
var c: Node
var game: Node
var t0 := 0
var views: Array = []
var v := 0


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		game = root.get_node("Game")
		game._reset()
		game.faith_total = 500000
		if OS.get_environment("DOMAIN") != "":
			game.domain = OS.get_environment("DOMAIN")
		for id in Buildings.DEFS:
			game.buildings[id] = 25
		change_scene_to_file("res://scenes/city/City.tscn")
		return false
	c = current_scene
	if c == null or c.name != "City":
		return false
	if t0 == 0:
		t0 = f
		views.append(["grand_city", Vector3(0, 0, 8), 120.0])
		var only := OS.get_environment("ONLY")
		for id in c.plots:
			if only != "" and not id in only.split(","):
				continue
			if Buildings.model_at(id, 25).ends_with("Grand.glb"):
				var p: Vector2 = c.plots[id]["pos"]
				views.append(["grand_" + id, Vector3(p.x, 0, p.y + 4), 30.0])
		print("views ", views.size() - 1, " grand plots")
	var k := f - t0
	if k % 30 == 5:
		if v >= views.size():
			return true
		c.cam.distance = views[v][2]; c.cam._zoom_target = views[v][2]; c.cam.look_at_point(views[v][1])
	elif k % 30 == 29:
		root.get_texture().get_image().save_png(out + "/%s.png" % views[v][0])
		if v == 0:
			var rs := RenderingServer
			print("COST draws=", rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				" prims=", rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
				" texmem_MB=", rs.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576)
		v += 1
	return false
