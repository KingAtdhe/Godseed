extends SceneTree
## Look round 43 (not shipped): a free camera on the world map or in the city, and the bridges measured.
##   SET=world  VIEWS="name|site id or x,z|distance|yaw|pitch;..."  (yaw 0 looks from the south, pitch down in degrees)
##   SET=bridges (headless is fine) for each river bridge: how far its two ends stand from dry ground
## DAY=47 the day, HELD=gate3,shrine1 held sites, SIEGE=gate3 (R=0..2 the alliance), PANTHEON=Flameborn,... statues,
## WAIT=40 frames each view stands before its picture, HUD=1 keeps the interface, QUALITY=low.
## SET=world VIEWS="shrine|shrine0|14|30|35" SHOT_DIR=out xvfb-run -a godot --path . --resolution 960x600
##   --fixed-fps 30 -s tests/probes/art43_look.gd
var f := 0
var i := 0
var t0 := 0
var game: Node
var cam: Camera3D
var views: Array = []


func _env(n: String, d: String = "") -> String:
	var v := OS.get_environment(n)
	return v if v != "" else d


func _bridges(w: Node) -> void:
	var gen: WorldGen = w.gen
	var bad := 0
	for c in w.get_children():
		if not c.has_meta("bridge"):
			continue
		var n := c as Node3D
		var half: float = 7.0 * 1.15 * n.scale.z
		var res := []
		for s in [-1.0, 1.0]:
			var e: Vector3 = n.global_transform.basis.z.normalized() * half * s + n.global_position
			res.append(gen.height_at(e.x, e.z))
		var ok: bool = res[0] > 0.1 and res[1] > 0.1
		if not ok:
			bad += 1
		print("bridge at %s length %.1f m, ground under its ends %.2f / %.2f m%s" % [n.position, half * 2.0, res[0], res[1],
				"" if ok else "  IN THE WATER"])
	print("BRIDGES %s (%d in the water)" % ["PASS" if bad == 0 else "FAIL", bad])


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node("Game")
		seed(5)
		game._reset()
		game.tut = -1
		game.playing = true
		if _env("QUALITY") == "low":
			GameSettings.quality = "low"
		if _env("DAY") != "":
			game.day = int(_env("DAY"))
			game.buildings["sanctum"] = 20
			for ph in ["awakening", "shrinewars", "tide", "ascension"]:
				game.story_seen.append("1:" + ph)
		for p in _env("PANTHEON").split(",", false):
			game.pantheon.append({"rank": 1, "god": p, "age": 1, "name": "x"})
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		t0 = f
		return false
	var sc := current_scene
	if sc == null or sc.name != "WorldMap":
		return false
	var k := f - t0
	if k == 15:
		if _env("SET") == "bridges":
			_bridges(sc)
			quit()
			return true
		if _env("HUD") == "":
			for c in sc.get_children():
				if c is CanvasLayer and c.name != "Vignette":
					(c as CanvasLayer).visible = false
		for id in _env("HELD").split(",", false):
			game.site_state(id)["held"] = true
			if id.begins_with("pass"):
				sc.gen.set_pass_open(id, true)
		if _env("SIEGE") != "":
			game.site_state(_env("SIEGE"))["held"] = true
			game.saga["siege"] = {"site": _env("SIEGE"), "r": int(_env("R", "0")), "ends": int(game.clock) + 5 * 3600, "last": false}
		for v in _env("VIEWS").split(";", false):
			views.append(v.split("|"))
		cam = Camera3D.new()
		cam.fov = 45
		cam.far = 1600.0
		sc.add_child(cam)
		cam.current = true
	if k < 16:
		return false
	var wait := int(_env("WAIT", "40"))
	var j := (k - 16) % wait
	i = (k - 16) / wait
	if i >= views.size():
		print("ART43 DONE")
		quit()
		return true
	var v: Array = views[i]
	if j == 0:
		var p: Vector2
		if String(v[1]).contains(","):
			var q := String(v[1]).split(",")
			p = Vector2(float(q[0]), float(q[1]))
		else:
			p = sc.gen.site(v[1])["pos"]
		var at := Vector3(p.x, sc.gen.height_at(p.x, p.y) + 1.5, p.y)
		var pitch := deg_to_rad(float(v[4]))
		var dir := Vector3(sin(deg_to_rad(float(v[3]))) * cos(pitch), sin(pitch), cos(deg_to_rad(float(v[3]))) * cos(pitch))
		cam.look_at_from_position(at + dir * float(v[2]), at)
	elif j == wait - 1:
		print("shot %-22s draws %5d" % [v[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		root.get_texture().get_image().save_png("%s/%s.png" % [_env("SHOT_DIR"), v[0]])
	return false
