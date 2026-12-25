extends SceneTree
## A march on the world map, close up, four pictures a tenth of a second apart (not shipped): do the legs keep up with
## the ground? Prints, for each of the squad, the clip, its rate and the ground speed. Rows of four units.
## ARMY="Militia,Spearmen,Knights,Bowmen;Paragons,Ram,Slinger,Outrider" BODY=Reaper DOMAIN=umbra STAGE=4 ASPECT=0|1 DIST=14 (the god leads the first row)
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 640x400 --fixed-fps 30 -s tests/probes/march_film.gd
var f := 0
var t0 := 0
var row := -1
var rows: Array = []
var game: Node
var w: Node
var strip: Image


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		game._reset()
		game.tut = -1
		if OS.get_environment("BODY") != "":
			game.domain = OS.get_environment("DOMAIN")
			game.god_body = OS.get_environment("BODY")
			game.faith_total = UnitDefs.STAGE_FAITH[int(OS.get_environment("STAGE"))]
			game.buildings["sanctum"] = 20   # a stage needs its Sanctum too (every STAGE used to film the Awakened size)
			var pick := int(OS.get_environment("ASPECT"))
			game.aspects = {1: pick, 3: pick, 4: pick}
		var a := OS.get_environment("ARMY")
		rows = Array((a if a != "" else "Militia,Spearmen,Knights,Bowmen;Paragons,Ram,Slinger,Outrider").split(";"))
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		return false
	w = current_scene
	if w == null or w.name != "WorldMap" or f < 20:
		return false
	var k := f - t0
	if t0 == 0 or k > 80:
		row += 1
		if row >= rows.size():
			return true
		for m in game.marches:   # the last one goes home at once
			for t in m["units"]:
				game.army[t] = 0
		game.marches.clear()
		game.hero_home = true
		var units := {}
		for t in String(rows[row]).split(","):
			units[t] = 5
			game.army[t] = 5
		var a: Vector2 = w.gen.site("home")["pos"]
		var best := {}
		for s in w.gen.sites:
			if s["kind"] == "lair" and (best.is_empty() or a.distance_to(s["pos"]) < a.distance_to(best["pos"])):
				best = s
		var path: PackedVector2Array = w.gen.find_path(a, best["pos"])
		var got: Dictionary = game.send_march("attack", best["id"], units, row == 0 and OS.get_environment("BODY") != "", path)
		if got.is_empty():
			print("no march ", units)
			return true
		got["dist"] = minf(got["length"] * 0.3, 20.0)
		t0 = f
		strip = Image.create(root.size.x * 4, root.size.y, false, Image.FORMAT_RGB8)
		return false
	var p: Vector2 = game.march_pos(game.marches[0])
	var dist := float(OS.get_environment("DIST")) if OS.get_environment("DIST") != "" else 14.0
	w.cam.distance = dist
	w.cam._zoom_target = dist
	w.cam.look_at_point(Vector3(p.x, 0, p.y))
	for c in w.find_children("*", "CanvasLayer", true, false) + root.find_children("*", "CanvasLayer", false, false):
		c.visible = false
	if k == 60:
		for v in _views(w):
			for u in v.squad:
				var rate: float = u.anim.get_playing_speed()
				if u is RiggedUnit and u.horse_anim:
					rate = u.horse_anim.speed_scale
				print("%-14s %s x %.2f, ground %.2f m/s, scale %.2f" % [u.get_meta("type"), u.state, rate,
						game.MARCH_SPEED * game.march_speed(game.marches[0]), u.scale.x])
	for i in 4:
		if k == 64 + i * 4 and DisplayServer.get_name() != "headless":
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			strip.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(i * root.size.x, 0))
	if k == 78 and OS.get_environment("SHOT_DIR") != "":
		strip.save_png("%s/march_%d.png" % [OS.get_environment("SHOT_DIR"), row])
	return false


func _views(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c.get_script() == load("res://scripts/world/march_view.gd"):
			out.append(c)
		else:
			out += _views(c)
	return out
