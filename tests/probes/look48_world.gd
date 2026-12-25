extends SceneTree
## Quick pictures of the map and the city (not shipped): few frames per view, so it is usable on a software renderer.
## VIEWS=name,name (see _views; empty = all of SET) SET=world|city SHOT_DIR=out QUALITY=low HUD=1 STAGE=0..4 DAY=47
## MOOD=war|tide|siege|lastnight  SPOT=x,z,distance;x,z,distance = free views. DOMAIN=tide BODY=0|1
##   SHOT_DIR=out xvfb-run -a godot --path . --resolution 1280x720 --fixed-fps 30 -s tests/probes/look48_world.gd
var game: Node
var f := 0
var t0 := 0
var i := -1
var views: Array = []
var out := OS.get_environment("SHOT_DIR")
var city := OS.get_environment("SET") == "city"
var settle := 4


func _at(a: float, r: float) -> Vector3:
	var p := WorldGen.polar(a, r)
	return Vector3(p.x, 0, p.y)


func _views(w: Node) -> void:
	var v := []
	if city:
		var pl: Dictionary = w.plots
		var at := func(id: String) -> Vector3: return Vector3(pl[id]["pos"].x, 0, pl[id]["pos"].y)
		v = [["far", Vector3(0, 0, 8), 110.0], ["near", Vector3(0, 0, 14), 40.0], ["whole", Vector3(0, 0, 10), 140.0],
				["market", at.call("market"), 34.0], ["farm", at.call("farm"), 34.0], ["gate", Vector3(0, 0, 56), 42.0],
				["inner", at.call("barracks"), 34.0], ["outer", at.call("academy"), 36.0], ["mine", at.call("mine"), 36.0],
				["houses", Vector3(38, 0, 6), 30.0], ["edge", Vector3(-50, 0, -20), 60.0], ["store", at.call("storehouse"), 26.0],
				["siege", at.call("siegeworkshop"), 30.0]]
	else:
		var sec := {"forest": 330.0, "marsh": 150.0, "steppe": 270.0, "snow": 210.0, "grass": 90.0}
		for b in sec:
			v.append([b + "_near", _at(sec[b] + 6.0, 134.0), 30.0])
			v.append([b + "_mid", _at(sec[b], 132.0), 80.0])
			v.append([b + "_far", _at(sec[b], 115.0), 180.0])
		v.append(["ember_near", _at(45.0, 17.0), 30.0])
		v.append(["ember_mid", Vector3.ZERO, 62.0])
		v.append(["whole", Vector3(0, 0, 10), 330.0])
		v.append(["coast_near", _at(80.0, 166.0), 34.0])
		v.append(["coast_mid", _at(25.0, 165.0), 90.0])
		v.append(["river", _at(WorldGen.RIVER_ANGS[1], 140.0), 45.0])
		var h: Vector2 = w.gen.site("home")["pos"]
		v.append(["home", Vector3(h.x, 0, h.y - 14.0), 80.0])
		v.append(["home_near", Vector3(h.x, 0, h.y), 34.0])
		var seen := {}
		for s in w.gen.sites:
			var k: String = s["kind"] if s["kind"] != "node" else s["res"]
			if not seen.has(k):
				seen[k] = true
				v.append(["s_" + k, Vector3(s["pos"].x, 0, s["pos"].y), 40.0 if not k in ["ruin"] else 30.0])
	var spot := OS.get_environment("SPOT")
	if spot != "":
		v = []
		for q in spot.split(";"):
			var n := q.split(",")
			v.append(["spot%d" % v.size(), Vector3(float(n[0]), 0, float(n[1])), float(n[2])])
	var want := OS.get_environment("VIEWS").split(",", false)
	views = v.filter(func(q): return want.is_empty() or q[0] in want)


func _show(q: Array) -> void:
	var cam: Node = current_scene.cam
	cam.distance = q[2]
	cam._zoom_target = q[2]
	cam.look_at_point(q[1])


func _start() -> void:
	game = root.get_node("Game")
	seed(3)
	game._reset()
	game.tut = -1
	if OS.get_environment("QUALITY") == "low":
		GameSettings.quality = "low"
	if OS.get_environment("DOMAIN") != "":
		game.domain = OS.get_environment("DOMAIN")
		game.god_body = UnitDefs.DOMAINS[game.domain]["bodies"][int(OS.get_environment("BODY"))]
	var st := int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 1
	if city:
		game.faith_total = [0, 2500, 25000, 130000, 460000][st]
		var lv: int = [1, 6, 11, 16, 25][st]
		for id in Buildings.DEFS:
			game.buildings[id] = lv if st > 0 or id in ["sanctum", "farm", "lumbercamp"] else 0
	var mood := OS.get_environment("MOOD")
	if mood != "":
		game.day = 47 if mood != "lastnight" else 54
		game.playing = true
		game.faith_total = UnitDefs.STAGE_FAITH[4] + 10
		game.site_state("gate0")["held"] = true
		Saga.patch_map(WorldGen.island().sites, game.age)
		Saga.tick(game, Saga.TICK)
		var now := int(game.clock)
		game.saga["siege"] = {"site": "pass1_1", "r": 0, "ends": now + 5 * 3600, "last": mood == "lastnight"}
		game.saga["wave"] = {"sector": 1, "until": now + 5 * 3600}
		for ph in ["awakening", "shrinewars", "tide", "ascension"]:
			game.story_seen.append("1:" + ph)
	change_scene_to_file("res://scenes/city/City.tscn" if city else "res://scenes/world/WorldMap.tscn")


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		_start()
		t0 = Time.get_ticks_msec()
		return false
	if f < 6 or current_scene == null or not ("cam" in current_scene):
		return false
	if i < 0:
		print("loaded in %d ms" % (Time.get_ticks_msec() - t0))
		_views(current_scene)
		if OS.get_environment("HUD") == "":
			for c in current_scene.get_children():
				if c is CanvasLayer and c.name != "Vignette":
					(c as CanvasLayer).visible = false
		i = 0
		t0 = f
		if views.is_empty():
			return true
		_show(views[0])
		return false
	if f - t0 < settle + (6 if i == 0 else 0):
		return false
	root.get_texture().get_image().save_png("%s/%s.png" % [out, views[i][0]])
	var rs := RenderingServer
	print("shot %-14s draws %4d  tris %7d" % [views[i][0], rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	i += 1
	if i >= views.size():
		print("textures %.0f MB, buffers %.0f MB" % [rs.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
				rs.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0])
		return true
	_show(views[i])
	t0 = f
	return false
