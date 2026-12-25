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
			_saga_age1()
			g.battle_ready.disconnect(_resolve)
			g.playing = true
			g.save_game()
			_ok(g.load_game() and not g.season_result.is_empty(), "closed at the end of the Age: the results wait")
			kept = {"ichor": g.ichor, "champs": var_to_str(g.champs), "titles": g.titles.duplicate(), "pantheon": g.pantheon.size(),
					"keeper": g.keeper_xp, "mail": g.mail.size()}
			for o in g.pass_open():      # steps of the Season Pass climbed and not taken are paid as the Age ends
				kept["ichor"] += int(SeasonPass.gift(o[0], o[1]).get("ichor", 0))
			kept.merge(kept_saga)
			change_scene_to_file("res://scenes/world/WorldMap.tscn")
		60:
			_ok(_press(root, "Begin the next Age"), "the results card has its button")
		120:
			_ok(current_scene.name == "Intro", "the god cards open (%s)" % current_scene.name)
			_ok(g.season == 2 and g.day == 1 and g.stage() == 0 and g.level("sanctum") <= 1, "Age 2, day 1, Seed, Sanctum %d" % g.level("sanctum"))
			_ok(g.ichor == kept["ichor"] and var_to_str(g.champs) == kept["champs"] and g.titles == kept["titles"] \
					and g.pantheon.size() == kept["pantheon"] and g.keeper_xp == kept["keeper"], "champions, Ichor, titles, Pantheon, Keeper carry over")
			_ok(var_to_str(g.saga["chain"]) == kept["chain"] and var_to_str(g.saga["stats"]) == kept["stats"] and g.saga["deeds"] == kept["deeds"],
					"sagas, Deeds and lifetime counts carry over")
			_ok(not g.saga["war"]["declared"] and g.saga["siege"].is_empty() and g.saga["orders"].is_empty() and g.saga["crown"] == "",
					"the war starts again")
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
			_ok(g.age == "ash" and Saga.map.get("outer_lair2", {}).get("kind", "") == "ruin" and Saga.collapsed("pass1_3"),
					"Age 2 (%s): a lair is ruins now, a Pass collapsed" % g.age)
			var gar: Dictionary = g.guards(8)
			_ok(int(gar.get("Rotwing", 0)) > int(g.garrison(8).get("Rotwing", 0)), "the Age's Hollow: more Rotwings %s" % gar)
			for i in 3 * 1440:
				g._process(60.0)
			_ok(g.day >= 3 or g.clock > 250000.0, "three days later: day %d" % g.day)
			_ok(UnitDefs.behemoth_shift == 1, "the Behemoth order turned (%d)" % UnitDefs.behemoth_shift)
			_ok(g.mail.any(func(m): return String(m["title"]).contains("The island has changed")), "a letter tells how the island changed")
		460:
			print("AGE ", "PASS" if fails == 0 else "FAIL")
			return true
	return false


## What a whole Age of the computer player met of the Saga.
func _saga_age1() -> void:
	var sg: Dictionary = g.saga
	var st: Dictionary = sg["stats"]
	print("saga: stats %s deeds %s chain %s keeper paid %d boons %s crown %s" % [st, sg["deeds"], sg["chain"], sg["keeper_paid"], sg["boons"], sg["crown"]])
	print("      sim %s" % [stats.keys().filter(func(k): return String(k).begins_with("saga") or k == "truces").map(func(k): return "%s %d" % [k, stats[k]])])
	var titles: Array = g.mail.map(func(m): return String(m["title"]))
	_ok(sg["war"]["declared"] and sg["war"]["stance"].has("war"), "day 40: an alliance declared war %s" % [sg["war"]["stance"]])
	_ok(int(st.get("siege", 0)) >= 1, "sieges broken: %d" % int(st.get("siege", 0)))
	_ok(sg["war"]["offers"].size() == 3 and int(st.get("truces", 0)) + int(stats.get("truces", 0)) >= 0,
			"truces offered on days %s, made %d" % [sg["war"]["offers"], int(stats.get("truces", 0))])
	_ok(titles.any(func(t): return t.contains("War council")), "the war council writes")
	_ok(sg["crown"] != "", "the Godwell Crown went to: %s" % sg["crown"])
	_ok(sg["boons"].size() == 3, "three Age events")
	_ok(int(st.get("caravan", 0)) >= 1 and int(st.get("vault", 0)) >= 1 and int(st.get("behemoth", 0)) >= 1,
			"caravans %d, vaults %d, Behemoths %d" % [int(st.get("caravan", 0)), int(st.get("vault", 0)), int(st.get("behemoth", 0))])
	_ok(int(stats.get("saga_wander", 0)) >= 1, "a wandering Behemoth beaten")
	_ok(titles.any(func(t): return t.contains("A Hollow wave")), "a Hollow wave came")
	_ok(int(sg["chain"].get(g.domain, {}).get("step", 0)) >= 3, "the god's saga: step %d of 8" % int(sg["chain"].get(g.domain, {}).get("step", 0)))
	_ok(int(sg["keeper_paid"]) > 1, "Keeper level rewards up to %d" % int(sg["keeper_paid"]))
	_ok(int(stats.get("saga_claims", 0)) >= 20, "quests claimed: %d" % int(stats.get("saga_claims", 0)))
	_ok(not g.saga["deeds"].is_empty(), "Deeds: %s" % [g.saga["deeds"]])
	kept_saga = {"chain": var_to_str(sg["chain"]), "stats": var_to_str(sg["stats"]), "deeds": sg["deeds"].duplicate()}


var kept_saga := {}


func _texts(n: Node) -> Array:
	var out := []
	if n is BaseButton and (n as BaseButton).is_visible_in_tree():
		out.append(n.text if n is Button else n.name)
	for c in n.get_children():
		out += _texts(c)
	return out
