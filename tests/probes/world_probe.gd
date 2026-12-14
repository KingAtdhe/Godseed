extends SceneTree
## World map probe (not shipped): the ringed world from the design document.
##  1. Layout: site counts per kind and ring; every Outer Wilds site reachable from home; inner rings shut.
##  2. Through the real UI code: tap the city and train, gather from a node, attack a lair.
##  3. Capture the nearest Outer Pass (its battle is fought), then check the Heartlands opened (and only them).
##  4. Take a shrine after the inner Pass: Faith starts to flow.
## godot --headless --path . --fixed-fps 60 -s tests/probes/world_probe.gd

var f := 0
var stage := 0
var log_t := 0.0
var game: Node  # the Game autoload (autoload names are not visible to -s scripts at compile time)
var w: Node
var wins := 0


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


func _screen(id: String) -> Vector2:
	var s: Dictionary = w.gen.site(id)
	var p: Vector2 = s["pos"]
	return w.cam.unproject_position(Vector3(p.x, w.gen.height_at(p.x, p.y) + 1.5, p.y))


func _nearest(kind: String, ring: String, extra: Callable = func(_s): return true) -> Dictionary:
	var home: Vector2 = w.gen.site("home")["pos"]
	var best := {}
	var bd := INF
	for s in w.gen.sites:
		if s["kind"] == kind and WorldGen.ring_of(s["pos"]) == ring and extra.call(s):
			var d: float = home.distance_to(s["pos"])
			if d < bd:
				bd = d
				best = s
	return best


func _reach(s: Dictionary) -> bool:
	return w._route_from_home(w.gen.approach(s)).size() >= 2


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		game.day = 16  # Shrine Wars: every Pass and shrine is open (Season)
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		return false
	var sc := current_scene
	if sc == null:
		return false
	if sc.name == "Battlefield":
		var bf := sc
		Engine.time_scale = 2.0
		if not bf.over and int(bf.time / 10.0) != int(bf.get_meta("lt", -1)):
			bf.set_meta("lt", int(bf.time / 10.0))
			var foes := PackedStringArray()
			for u in bf._units(1, true):
				foes.append("%s %d" % [u.display_name, int(u.hp)])
			print("    %ds ours %d | foes %s" % [int(bf.time), bf._units(0, true).size(), ", ".join(foes)])
		if bf.over and not bf.has_meta("returned"):
			bf.set_meta("returned", true)
			wins += 1 if bf._won else 0
			print("  battle: %s -> won=%s at %.1fs, ours left %d" % [bf.camp.get("name", "?"), bf._won, bf.time,
					bf._units(0, true).size()])
			bf._return_to_map()
		return f > 60 * 900
	w = sc
	if sc.name != "WorldMap":
		return false
	match stage:
		0:
			stage = 1
			var count := {}
			for s in w.gen.sites:
				var k := "%s/%s" % [s["kind"], WorldGen.ring_of(s["pos"])]
				count[k] = count.get(k, 0) + 1
			print("sites: ", count)
			var bad := []
			var shut := 0
			var inner := 0
			for s in w.gen.sites:
				var ring := WorldGen.ring_of(s["pos"])
				if s["id"] == "home" or s["kind"] in ["heart", "gate"]:
					continue
				var outer_side: bool = ring == "outer" or (s["kind"] == "pass" and s["tier"] == 1)
				if outer_side and not _reach(s):
					bad.append(s["id"])
				elif not outer_side:
					inner += 1
					shut += 0 if _reach(s) else 1
			print("outer side unreachable: %s | inner sites shut while the Passes are Hollow-held: %d/%d" % [bad, shut, inner])
			w._go_home()
		1:
			if f == 12:
				_tap(_screen("home"))
			elif f == 16:
				print("tap city -> panel %s (%s); train 3 militia: %d" % [w._panel.visible, w._panel_site,
						game.train("Militia", 3)])
				var node := _nearest("node", "outer")
				w._open_site(node)
				w._send("gather", node)
				var lair := _nearest("lair", "outer", func(s): return s["level"] <= 2)
				w._open_site(lair)
				w._send("attack", lair)
				print("marches: ", game.marches.map(func(m): return "%s %s %.0fm" % [m["kind"], m["target"], m["length"]]))
				Engine.time_scale = 6.0
				stage = 2
		2:
			if game.marches.is_empty():
				print("gather+lair done: resources %s, army %d" % [game.resources, game.army_size()])
				# stage 3: the nearest Outer Pass, with everything we have
				game.army["Militia"] += 12
				game.army["Slinger"] += 6
				game.army["Outrider"] += 4
				var p1 := _nearest("pass", "heart", func(s): return s["tier"] == 1)
				if p1.is_empty():
					p1 = _nearest("pass", "outer", func(s): return s["tier"] == 1)
				set_meta("p1", p1["id"])
				w._open_site(p1)
				w._send("attack", p1)
				print("attack %s (%s): marches %d" % [p1["id"], p1["name"], game.marches.size()])
				stage = 3
		3:
			if game.marches.is_empty():
				var pid: String = get_meta("p1")
				print("%s held: %s" % [pid, game.held(pid)])
				var heart_node := _nearest("node", "heart")
				var shrine := _nearest("shrine", "shrine")
				print("  Heartlands node %s reachable now: %s | shrine %s reachable: %s (inner Pass still shut)" % [
						heart_node["id"], _reach(heart_node), shrine["id"], _reach(shrine)])
				# a player at the Shrine ring has Awakened troops (T3)
				game.army["Shieldwardens"] += 10
				game.army["Longbows"] += 6
				game.army["Knights"] += 4
				var p2 := _nearest("pass", "heart", func(s): return s["tier"] == 2)
				if p2.is_empty():
					p2 = _nearest("pass", "shrine", func(s): return s["tier"] == 2)
				set_meta("p2", p2["id"])
				w._open_site(p2)
				w._send("attack", p2)
				print("attack %s: marches %d" % [p2["id"], game.marches.size()])
				stage = 4
		4:
			if game.marches.is_empty():
				var shrine := _nearest("shrine", "shrine")
				print("%s held: %s; shrine reachable now: %s" % [get_meta("p2"), game.held(get_meta("p2")), _reach(shrine)])
				game.army["Shieldwardens"] += 10
				game.army["Longbows"] += 6
				w._open_site(shrine)
				w._send("attack", shrine)
				set_meta("shrine", shrine["id"])
				stage = 5
		5:
			if game.marches.is_empty():
				set_meta("faith0", game.resources["faith"])
				set_meta("f0", f)
				print("shrine held: %s" % game.held(get_meta("shrine")))
				stage = 6
		6:
			if f > int(get_meta("f0")) + 60 * 15:  # 15 s: at least one Faith payout (every 10 s)
				print("faith %d -> %d with %d shrine(s) held" % [get_meta("faith0"), game.resources["faith"],
						game.shrines_held()])
				print("battles won: %d" % wins)
				return true
	if stage >= 2:
		log_t += _d
		if log_t > 3.0:
			log_t = 0.0
			print("  t=%d stage %d marches %s" % [f / 60, stage, game.marches.map(func(m): return "%s:%s" % [m["target"], m["phase"]])])
	return f > 60 * 900
