extends SceneTree
## World map probe (not shipped): reachability of every site, then a full loop through the real UI code paths:
## tap the city and train, tap a field and gather, tap a camp and attack (with the hero), fight the camp battle,
## return to the map, walk home with the loot.
## godot --headless --path . --fixed-fps 60 -s tests/probes/world_probe.gd

var f := 0
var stage := 0
var log_t := 0.0
var game: Node  # the Game autoload (autoload names are not visible to -s scripts at compile time)


func _init() -> void:
	pass  # the scene is opened on the first frame: autoloads (Game) are registered after _init


func _win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func _tap(p: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = _win(p)
		e.pressed = pressed
		Input.parse_input_event(e)


func _site_screen(w: Node, id: String) -> Vector2:
	var s := WorldGen.site(id)
	var p: Vector2 = s["pos"]
	return w.cam.unproject_position(Vector3(p.x, w.gen.height_at(p.x, p.y) + 1.5, p.y))


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		return false
	var sc := current_scene
	if sc == null:
		return false
	var t := f / 60.0
	if sc.name == "WorldMap":
		var w := sc
		if stage == 0 and f > 5:
			stage = 1
			var home: Vector2 = WorldGen.site("home")["pos"]
			var bad := []
			var longest := 0.0
			for s in WorldGen.SITES:
				if s["id"] == "home":
					continue
				var path: PackedVector2Array = w.gen.find_path(home, s["pos"])
				if path.size() < 2:
					bad.append(s["id"])
				else:
					var L := 0.0
					for i in path.size() - 1:
						L += path[i].distance_to(path[i + 1])
					longest = maxf(longest, L)
			print("reachability: %d sites, unreachable %s, longest route %.0f m" % [WorldGen.SITES.size() - 1, bad, longest])
			# tap the home city through the touch path
			w.cam.look_at_point(Vector3(28, 0, 66))
		elif stage == 1 and f == 10:
			_tap(_site_screen(w, "home"))
		elif stage == 1 and f == 14:
			print("panel after tapping the city: visible=%s site=%s" % [w._panel.visible, w._panel_site])
			print("train 2 militia: ", game.train("Militia", 2), "  resources ", game.resources)
			w.cam.look_at_point(Vector3(-30, 0, 44))
		elif stage == 1 and f == 18:
			_tap(_site_screen(w, "wood1"))
		elif stage == 1 and f == 22:
			print("panel after tapping wood1: visible=%s site=%s counts=%s" % [w._panel.visible, w._panel_site, w._send_counts])
			w._send("gather", WorldGen.site("wood1"))
			w.cam.look_at_point(Vector3(50, 0, 62))
		elif stage == 1 and f == 26:
			_tap(_site_screen(w, "camp1"))
		elif stage == 1 and f == 30:
			print("panel after tapping camp1: visible=%s counts=%s hero=%s" % [w._panel.visible, w._send_counts, w._send_hero])
			w._send("attack", WorldGen.site("camp1"))
			print("marches: ", game.marches.map(func(m): return "%s->%s %.0fm" % [m["kind"], m["target"], m["length"]]))
			Engine.time_scale = 4.0
			stage = 2
		elif stage >= 2:
			log_t += _d
			if log_t > 2.0:
				log_t = 0.0
				print("t=%.0f  marches %s  res %s  army %d  hero_home %s" % [t * Engine.time_scale, game.marches.map(
						func(m): return "%s:%s" % [m["target"], m["phase"]]), game.resources, game.army_size(), game.hero_home])
			if stage == 3 and game.marches.is_empty():
				print("ALL HOME. resources ", game.resources, " army ", game.army, " camp1 alive ", game.site_state("camp1")["alive"],
						" wood1 left ", game.site_state("wood1")["amount"], " hero_home ", game.hero_home)
				return true
	elif sc.name == "Battlefield":
		if stage == 2:
			stage = 3
			print("BATTLE opened: ", game.pending_battle)
			Engine.time_scale = 1.0
		var bf := sc
		if bf.over and not bf.has_meta("returned"):
			bf.set_meta("returned", true)
			print("battle over at %.1fs: won=%s, blue left %d" % [bf.time, bf._won, bf._units(0, true).size()])
			bf._return_to_map()
			Engine.time_scale = 4.0
	return f > 60 * 400
