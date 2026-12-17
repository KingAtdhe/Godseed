extends "res://tests/probes/pacing_sim.gd"
## A whole Age and into the next one (not shipped): the computer player of pacing_sim.gd plays 56 days, then the real
## results card, "Begin the next Age", the god cards and the first days of the second Age. Checks what must carry over
## and what must not. Prints AGE PASS or AGE FAIL.
## DOMAIN=tide NEXT=verdant STEP=20 QUIET=1 godot --headless --path . --fixed-fps 30 -s tests/probes/age_probe.gd
var f := 0
var fails := 0
var kept := {}


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _press(n: Node, text: String) -> bool:
	if n is Button and (n as Button).text.begins_with(text) and (n as Button).is_visible_in_tree():
		(n as Button).pressed.emit()
		return true
	for i in range(n.get_child_count() - 1, -1, -1):
		if _press(n.get_child(i), text):
			return true
	return false


func _process(_d: float) -> bool:
	f += 1
	var next := OS.get_environment("NEXT") if OS.get_environment("NEXT") != "" else "verdant"
	match f:
		3:
			g = root.get_node("Game")
			g.battle_ready.connect(_resolve)
			g.raid_coming.connect(func(_r): stats["raids"] += 1)
			days = Season.LENGTH
			_play(domains[0])
			_ok(not g.season_result.is_empty(), "the Age ends on day %d with results: %s" % [g.day, g.season_result.get("rank", "-")])
			_ok(g.stage() == 4, "Ascendant at the end")
			g.battle_ready.disconnect(_resolve)
			g.playing = true
			g.save_game()
			_ok(g.load_game() and not g.season_result.is_empty(), "closed at the end of the Age: the results wait")
			kept = {"ichor": g.ichor, "champs": var_to_str(g.champs), "titles": g.titles.duplicate(), "pantheon": g.pantheon.size(),
					"keeper": g.keeper_xp, "mail": g.mail.size()}
			change_scene_to_file("res://scenes/world/WorldMap.tscn")
		60:
			_ok(_press(root, "Begin the next Age"), "the results card has its button")
		120:
			_ok(current_scene.name == "Intro", "the god cards open (%s)" % current_scene.name)
			_ok(g.season == 2 and g.day == 1 and g.stage() == 0 and g.level("sanctum") <= 1, "Age 2, day 1, Seed, Sanctum %d" % g.level("sanctum"))
			_ok(g.ichor == kept["ichor"] and var_to_str(g.champs) == kept["champs"] and g.titles == kept["titles"] \
					and g.pantheon.size() == kept["pantheon"] and g.keeper_xp == kept["keeper"], "champions, Ichor, titles, Pantheon, Keeper carry over")
			_ok(g.marches.is_empty() and g.wounded.is_empty() and g.raid.is_empty() and g.effects.is_empty() and g.aspects.is_empty() \
					and g.research.is_empty() and g.build_queue.is_empty(), "marches, wounded, raids, powers, Aspects, research do not")
			current_scene._select(next, false)
			_ok(_press(root, "Plant the "), "the seed is planted")
		300:
			_ok(g.domain == next, "the new god is %s (scene %s, tut %d, champion %s)" % [g.domain, current_scene.name, g.tut, g.champion])
			_ok((int(g.army["EmberSapling"]) > 0) == (next == "ember"), "an Ember Sapling only in Ember's army")
			change_scene_to_file("res://scenes/city/City.tscn")
		340:
			_ok(current_scene.name == "City", "the new city opens")
			g.save_game()
			var n: int = g.ichor
			_ok(g.load_game() and g.season == 2 and g.ichor == n, "the second Age saves and loads")
			change_scene_to_file("res://scenes/world/WorldMap.tscn")
		400:
			_ok(current_scene.name == "WorldMap", "the new map opens")
			for i in 3 * 1440:
				g._process(60.0)
			_ok(g.day >= 3 or g.clock > 250000.0, "three days later: day %d" % g.day)
		460:
			print("AGE ", "PASS" if fails == 0 else "FAIL")
			return true
	return false


func _texts(n: Node) -> Array:
	var out := []
	if n is BaseButton and (n as BaseButton).is_visible_in_tree():
		out.append(n.text if n is Button else n.name)
	for c in n.get_children():
		out += _texts(c)
	return out
