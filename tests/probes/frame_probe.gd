extends SceneTree
## What a frame costs (not shipped, QA 23 Dec 2026): ms a frame by the wall clock, the same frames every run, in a big
## battle (standing, then fighting), on the world map with four marches (seen from near and from far) and in a full city.
## With pictures also the renderer's own CPU time and the draw calls. To compare two versions run both on one quiet machine.
##   godot --headless --path . --fixed-fps 30 -s tests/probes/frame_probe.gd                        the game's own work
##   xvfb-run -a godot --path . --resolution 1280x720 --fixed-fps 30 -s tests/probes/frame_probe.gd     with pictures
## ONLY=battle|world|city   N=300 (frames a view)
var game: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	await process_frame
	game = root.get_node("Game")
	seed(7)
	game._reset()
	game.playing = true
	game.tut = -1
	game.day = 30
	game.faith_total = UnitDefs.STAGE_FAITH[3] + 10
	for b in Buildings.DEFS:
		game.buildings[b] = 25
	var only := OS.get_environment("ONLY")
	if only in ["", "battle"]:
		await _battle()
	if only in ["", "world"]:
		await _world()
	if only in ["", "city"]:
		change_scene_to_file("res://scenes/city/City.tscn")
		await _wait(90)
		await _measure("city overview")
		current_scene.cam.distance = 40.0
		current_scene.cam._zoom_target = 40.0
		current_scene.cam.look_at_point(Vector3(0, 0, 16))
		await _measure("city close")
	quit()


func _battle() -> void:
	game.pending_battle = {"march_id": -1, "camp": "", "level": 8, "biome": "steppe", "site_kind": "lair", "name": "big",
			"tier": 3, "hero": true, "champion": "Kael", "second": "", "foe_mods": {}, "army_mods": {}, "left": {},
			"player": {"Spearmen": 200, "Bowmen": 150, "Knights": 100, "Militia": 150},
			"enemy": {"Husk": 300, "HollowKnight": 100, "Rotwing": 100, "Stonegrub": 50}}
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	await _wait(100)   # past the first cycle of every clip
	await _measure("battle standing")
	seed(7)
	current_scene.enemy_attack_at = 0.0
	await _wait(150)
	await _measure("battle fight")


func _world() -> void:
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _wait(20)
	var w := current_scene
	var a: Vector2 = w.gen.site("home")["pos"]
	var lairs := []
	for s in w.gen.sites:
		if s["kind"] == "lair":
			lairs.append(s)
	lairs.sort_custom(func(x, y): return a.distance_to(x["pos"]) > a.distance_to(y["pos"]))
	game.marches.clear()
	for s in lairs:
		var path: PackedVector2Array = w.gen.find_path(a, s["pos"])
		if path.size() < 2:
			continue
		var units := {"Spearmen": 5, "Bowmen": 5, "Knights": 5, "Militia": 5}
		for t in units:
			game.army[t] = 5
		var got: Dictionary = game.send_march("attack", s["id"], units, false, path)
		if got.is_empty():
			break
	print("marches ", game.marches.size())
	await _wait(60)
	var p: Vector2 = game.march_pos(game.marches[0])
	w.cam.distance = 30.0
	w.cam._zoom_target = 30.0
	w.cam.look_at_point(Vector3(p.x, 0, p.y))
	await _measure("world marches near", true)
	w.cam.look_at_point(Vector3(0, 0, 10))
	w.cam.distance = 330.0
	w.cam._zoom_target = 330.0
	await _measure("world marches far")
	await _spared(w)


## MarchView spares what nobody sees: a march on the screen must move, at every zoom; one off the screen must stand.
func _spared(w: Node) -> void:
	var bad := 0
	var said := {}
	for d: float in [30.0, 100.0, 140.0, 330.0]:
		for v in w.find_children("*", "Node3D", true, false):
			if not is_instance_valid(v) or not v.has_method("_spare") or v.squad.is_empty():
				continue
			for off: float in [0.0, 0.8, 1.2, 4.0]:
				if not is_instance_valid(v) or not v.is_inside_tree() or v.squad.is_empty():
					continue
				w.cam.distance = d
				w.cam._zoom_target = d
				var p: Vector3 = v.squad[0].global_position
				w.cam.look_at_point(Vector3(p.x + off * d * 0.6, 0, p.z))
				await _wait(3)
				if not is_instance_valid(v) or not v.is_inside_tree() or v.squad.is_empty():   # home again, or the map left for the battle
					continue
				var u: Node3D = v.squad[0]
				var at: Vector2 = w.cam.unproject_position(u.global_position)
				var seen: bool = not w.cam.is_position_behind(u.global_position) and root.get_visible_rect().has_point(at)
				var t0: float = u.anim.current_animation_position
				var got := 0.0
				for i in 6:
					await _wait(1)
					got = maxf(got, absf(u.anim.current_animation_position - t0)) if is_instance_valid(u) else 1.0
				var key := "%s at %d: %s" % ["seen" if seen else "not seen", d, "moves" if got > 0.0 else "still"]
				said[key] = said.get(key, 0) + 1
				bad += int(seen and got == 0.0)
				if OS.get_environment("TALK") != "":
					print("  ", key, " ", at, " ", u.global_position, " cam ", w.cam.global_position, " pace ", v._pace)
	print("marches ", said)
	print("FRAME PROBE %s: %d marches on the screen stood still" % ["PASS" if bad == 0 else "FAIL", bad])


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _measure(tag: String, follow := false) -> void:
	await _wait(10)
	var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 300
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var ms := PackedFloat32Array()
	var cpu := 0.0
	var draws := 0
	var playing := 0
	var players := 0
	for i in n:
		if follow and not game.marches.is_empty():
			var p: Vector2 = game.march_pos(game.marches[0])
			current_scene.cam.look_at_point(Vector3(p.x, 0, p.y))
		var t0 := Time.get_ticks_usec()
		await process_frame
		ms.append((Time.get_ticks_usec() - t0) / 1000.0)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
		draws += int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	for ap: AnimationPlayer in current_scene.find_children("*", "AnimationPlayer", true, false):
		players += 1
		playing += int(ap.is_playing() and ap.can_process())
	ms.sort()
	var mean := 0.0
	for v in ms:
		mean += v
	print("%-20s mean %6.2f ms  median %6.2f  p95 %6.2f | renderer cpu %5.2f ms, draws %4d | playing %d of %d" % [tag, mean / n,
			ms[n / 2], ms[n * 95 / 100], cpu / n, draws / n, playing, players])
