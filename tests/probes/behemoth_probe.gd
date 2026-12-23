extends "res://tests/probes/missions_ui.gd"
## The Behemoth once a day, and what counts as a Hollow lair (not shipped, design 23 Dec 2026):
## won -> down until the next day (clock, away, save and load, the next Age, old saves, a battle closed over midnight, a
## second march under way), what the panel, hold card, map label, minimap, mission card, Go, saga step and toast say;
## the wandering one apart from it; which battles count for "Hollow lairs"; every goal that asks for either.
## SHOT_DIR=out [GODSEED_LANG=de] xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/behemoth_probe.gd
## (headless without pictures). Prints BEHEMOTH PASS / FAIL.
const DAY := 86400.0
var full := {"Templars": 40, "Arbalests": 30}


func _realm(day: int, at := 30000.0) -> void:
	game._reset()
	game.tut = -1
	game.set_domain("ember")
	game.champion = "Kael"
	game.champs = {"Kael": Champions.new_entry()}
	game.playing = true
	game.new_realm = false
	game.buildings["sanctum"] = 21
	game.faith_total = UnitDefs.STAGE_FAITH[4] + 10
	game.body_picked = true
	game.day = day
	game._day_t = at
	game.clock = (day - 1) * DAY + at
	game._raid_next = game.clock + 90 * DAY   # no attack in the way
	game.event_clock = 1797984000.0 - (day - 1) * DAY - at   # (a Wednesday)
	game.army["Templars"] = 300
	game.army["Arbalests"] = 200
	for ph in ["awakening", "shrinewars", "tide", "ascension", "interregnum"]:
		game.story_seen.append("1:" + ph)
	game.site_state("pass1_0")["held"] = true
	Saga.map.clear()
	Saga.patch_map(WorldGen.island().sites, game.age)


func _march(id: String, kind: String, level: int, ev := "") -> Dictionary:
	game.champion_home = true
	game.hero_home = true
	game.marches = game.marches.filter(func(m): return m["phase"] != "back")
	var info := {"level": level, "biome": "grass", "site_kind": kind, "name": id, "tier": 0}
	if ev != "":
		info["event"] = ev
	return game.send_march("attack", id, full, true, PackedVector2Array([Vector2.ZERO, Vector2(60, 0)]), info)


func _win(id: String, kind: String, level: int, ev := "") -> Dictionary:
	var m := _march(id, kind, level, ev)
	m["phase"] = "battle"
	game.start_battle(m)
	game.finish_battle(true, full, true)
	return m


func _pass(secs: float) -> void:
	var step := 30.0
	while secs > 0.0:
		game._process(minf(step, secs))
		secs -= step


func _down() -> bool:
	return game.behemoth_down()


func _texts(n: Node) -> String:
	var out_t := PackedStringArray()
	for l in n.find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			out_t.append(l.text)
	return "\n".join(out_t)


func _reload() -> void:
	game.save_game()
	game._reset()
	game.load_game()
	game.tut = -1


func _rules() -> void:
	# ---- won -> down until the next day
	_realm(30, 80000.0)
	var sigils: int = game.sigils
	var prize: Dictionary = game.behemoth_loot(12)
	var m := _win("behemoth", "behemoth", 12)
	_ok(_down() and is_equal_approx(game.site_state("behemoth")["respawn"], 6400.0), "beaten at 22:13: down for %d s" % game.site_state("behemoth")["respawn"])
	_ok(m["loot"]["sigils"] == prize["sigils"] and m["loot"]["relics"] == prize["relics"] and prize["sigils"] == 51 and prize["relics"] == 63,
			"it pays what the panel says: %s" % m["loot"])
	_pass(3600.0)
	_ok(_down(), "an hour later it is still down (it was back after 7.5 minutes)")
	_reload()
	_ok(_down() and game.day == 30, "down after closing the app")
	_pass(2700.0)
	_ok(_down() and game.day == 30, "down at 23:58")
	_pass(120.0)
	_ok(not _down() and game.day == 31 and not game.site_state("behemoth").has("down_day"), "up again as day 31 begins")

	# ---- away over midnight, and for only some of the day
	_realm(30, 80000.0)
	_win("behemoth", "behemoth", 12)
	game._play_away(3000.0)
	_ok(_down() and absf(game.site_state("behemoth")["respawn"] - 3400.0) < 3.0, "50 minutes away: down, %d s left" % game.site_state("behemoth")["respawn"])
	game._play_away(4 * 3600.0)
	_ok(not _down() and game.day == 31, "away over midnight: up")
	_win("behemoth", "behemoth", 12)
	game._play_away(DAY * 2.5)
	_ok(not _down() and game.day == 33, "two days away: up on day %d" % game.day)

	# ---- a second march under way as it falls: turns back; one that arrives after midnight fights
	_realm(30, 80000.0)
	var second := _march("behemoth", "behemoth", 12)
	_win("behemoth", "behemoth", 12)
	game.marches = [second]
	second["dist"] = second["length"] - 0.1
	game._process(1.0)
	_ok(second["phase"] == "back", "a second march that arrives turns back")
	second["phase"] = "battle"
	_ok(game.fight_over(second), "one that waited for its battle has none")
	second["phase"] = "out"
	second["dist"] = 0.0
	game._day_t = DAY - 1.0
	game._process(2.0)
	second["dist"] = second["length"] - 0.1
	var was := [false]
	var saw := func(_q): was[0] = true
	for c in game.battle_ready.get_connections():
		game.battle_ready.disconnect(c["callable"])
	game.battle_ready.connect(saw)
	game._process(1.0)
	_ok(was[0] and second["phase"] == "battle", "one that arrives after midnight meets the new one")
	game.battle_ready.disconnect(saw)

	# ---- won after midnight in a battle begun before it: down for the new day
	_realm(30, DAY - 10.0)
	var late := _march("behemoth", "behemoth", 12)
	late["phase"] = "battle"
	game.start_battle(late)
	_pass(30.0)
	game.finish_battle(true, full, true)
	_ok(game.day == 31 and _down(), "a battle over midnight counts for the day it is won")

	# ---- closed in the battle, opened on a day with another Behemoth
	_realm(30)
	var fm := _march("behemoth", "behemoth", 12)
	fm["phase"] = "battle"
	game.start_battle(fm)
	var began: String = UnitDefs.behemoth_today()
	game.battle_state = func(): return {"mine": {"Templars": [30, 0.8], "Arbalests": [25, 0.9]}, "foes": {began: [1, 0.4], "Husk": [12, 0.7]},
			"hero": 0.9, "champ": 0.8, "second": 0.0}
	game.save_game()
	game.battle_state = Callable()
	game._reset()
	UnitDefs.behemoth_shift += 1
	game.load_game()
	fm = game.marches[0]
	game.start_battle(fm)
	_ok(int(game.pending_battle["enemy"].get(began, 0)) == 1 and not game.pending_battle["enemy"].has(UnitDefs.behemoth_today()) \
			and UnitDefs.behemoth_today() != began, "a battle closed and opened the next day goes on against %s" % began)
	game.finish_battle(true, full, true)
	UnitDefs.behemoth_shift = Season.AGE_ORDER.find(game.age)

	# ---- the next Age
	_realm(56, DAY - 5000.0)
	_win("behemoth", "behemoth", 12)
	game.new_season()
	_ok(not _down() and game.day == 1, "the next Age begins with it up")
	game.day = 56   # the same day number in the new Age
	game._process(1.0)
	_ok(not _down(), "and day 56 of the next Age is not the last one's")

	# ---- the wandering one is apart from it
	_realm(30)
	_ok(Saga.spawn_wander(game, false), "one wanders")
	var at: String = game.saga["wander"]["site"]
	var kills := int(game.saga["stats"].get("behemoth", 0))
	var wl := _win(at, "lair", 8, "wander")
	_ok(not _down() and int(game.saga["stats"]["behemoth"]) == kills + 1, "beaten: the one in the lair still stands, and it counts as a Behemoth")
	_ok(int(wl["loot"]["sigils"]) == int(Saga.wander_loot(game)["sigils"]), "it pays what its panel says: %s" % wl["loot"])
	_win("behemoth", "behemoth", 12)
	game.saga["wander"] = {}
	_ok(_down() and Saga.spawn_wander(game, false) and game.saga["wander"]["site"] != "", "one can wander while the lair's is down")
	game.saga["wander"] = {}

	# ---- the Tide's last horde is apart from it
	_realm(42)
	_win("behemoth", "behemoth", 12)
	_ok(int(game.horde(0.5).get(UnitDefs.behemoth_today(), 0)) == 1 and _down(), "day 42's horde keeps its Behemoth with the lair's down")


func _lairs() -> void:
	# ---- what counts as a Hollow lair
	_realm(45)
	game.rites = []
	game.rites_today()
	var cases := [["outer_lair0", "lair", 3, "", 1], ["behemoth", "behemoth", 12, "", 1], ["heart_ruin0", "ruin", 6, "", 0], ["gate0", "gate", 14, "", 0]]
	for s in WorldGen.island().sites:
		if s["kind"] == "city" and int(s["team"]) != 0:
			cases.append([s["id"], "city", 8, "", 0])
			break
	for c in cases:
		var n0 := int(game.rites[0]["n"])
		var d0 := int(game.saga["stats"].get("hunt", 0))
		var v0 := int(game.saga["vow_n"].get("ember_hunt", 0))
		var p0: float = game.event_points
		_win(c[0], c[1], c[2], c[3])
		_ok(int(game.rites[0]["n"]) - n0 == c[4] and int(game.saga["stats"].get("hunt", 0)) - d0 == c[4] and int(game.saga["vow_n"].get("ember_hunt", 0)) - v0 == c[4],
				"%s counts as %d Hollow lair: Rite, vow and Deed alike" % [c[1], c[4]])
		_ok(game.event_points > p0, "  and for the weekly event as a battle (+%.0f)" % (game.event_points - p0))

	# ---- every goal that asks for Behemoths or lairs
	for id in Rites.POOL:
		_ok(Rites.POOL[id]["event"] != "behemoth", "Rite %s needs no Behemoth" % id)
	for id in Saga.ORDERS:
		_ok(Saga.ORDERS[id].get("ev", "") != "behemoth", "War Order %s needs no Behemoth" % id)
	_ok(not Saga.WEEKLY.has("behemoth"), "no Labour needs a Behemoth")
	for dm in SagaMore.VOWS:
		for v in SagaMore.VOWS[dm]:
			_ok(v.get("ev", "") != "behemoth", "vow %s needs no Behemoth" % v["id"])
	for ch in [Saga.CHAINS, SagaTwo.CHAINS]:
		for dm in ch:
			for st in ch[dm]["steps"]:
				if st.get("ev", "") == "behemoth":
					_ok(int(st["n"]) <= 2, "%s saga asks for %d: %d days at most" % [dm, st["n"], st["n"]])
	for d in Missions.CHAIN:
		if d.get("ev", "") == "behemoth":
			_ok(int(d["n"]) == 1, "mission %s asks for one" % d["id"])
	for age in Season.AGE_ORDER:   # lairs the high missions and oaths count, outside the Tide
		var top := 0
		Saga.map.clear()
		Saga.patch_map(WorldGen.island().sites, age)
		for id in Saga.map:
			if Saga.map[id]["kind"] == "lair" and int(Saga.map[id].get("level", 0)) >= Saga.top_lair(age):
				top += 1
		print("info  %s: %d lairs of its top level %d" % [age, top, Saga.top_lair(age)])
		_ok(top >= 1, "a lair of the top level stands in every Age")
	Saga.map.clear()
	Saga.patch_map(WorldGen.island().sites, game.age)


func _old() -> void:
	for f in ["r43_behemoth_down.dat", "r43_behemoth_fight.dat"]:
		var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://tests/fixtures/saves/" + f))
		d["time"] = Time.get_unix_time_from_system() - 5.0
		if "down" in f:
			_ok(not d["sites"]["behemoth"]["alive"], "%s: down on the old 7.5 minutes (%d s left)" % [f, d["sites"]["behemoth"]["respawn"]])
		var w := FileAccess.open("user://save.dat", FileAccess.WRITE)
		w.store_buffer(var_to_bytes(d))
		w.close()
		_ok(game.load_game(), "loads")
		_ok(not _down(), "its Behemoth stands")
		_ok(int(game.rites[0]["goal"]) == 5 and int(game.rites[0]["n"]) == int(d["rites"][0]["n"]), "today's Rite asks for 5 lairs, not %d, and keeps %d" % [d["rites"][0]["goal"], game.rites[0]["n"]])
		_ok(int(game.saga["orders"][0]["goal"]) == 5 and int(game.saga["weekly"][0]["goal"]) == 36 and int(game.saga["weekly"][0]["n"]) == int(d["saga"]["weekly"][0]["n"]),
				"the War Order asks for 5 (was 8), the Labour for 36 (was 60), at %d" % game.saga["weekly"][0]["n"])
		_ok(int(game.saga["vow_n"]["ember_hunt"]) == int(d["saga"]["vow_n"]["ember_hunt"]), "Ember's vow keeps its %d" % game.saga["vow_n"]["ember_hunt"])
		if "fight" in f:
			var m: Dictionary = game.marches[0]
			game.start_battle(m)
			var foes: Dictionary = m["fought"]["foes"]
			_ok(foes.keys().any(func(t): return UnitDefs.BEHEMOTHS.has(t) and int(game.pending_battle["enemy"].get(t, 0)) == 1), "its battle goes on against the same Behemoth: %s" % game.pending_battle["enemy"])
			game.finish_battle(true, {"Templars": 25, "Arbalests": 20}, true)
			_ok(_down() and game.site_state("behemoth").has("down_day"), "won: down until tomorrow")


## The map at `day`, the camera on the Behemoth's lair.
func _map(up: bool) -> Dictionary:
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _wait(50)
	var s: Dictionary = current_scene.gen.site("behemoth")
	_ok(current_scene.site_nodes["behemoth"].get_node("boss").visible == up, "the Behemoth %s its lair on the map" % ("stands in" if up else "is gone from"))
	current_scene.cam.look_at_point(Vector3(s["pos"].x, 0, s["pos"].y))
	await _wait(4)
	return s


## Does a text say how long until the next day, in the language of the run?
func _says_when(t: String) -> bool:
	var nb := char(160)
	return Season.clock(18720.0) in t.replace(nb, " ") or Season.clock(18660.0) in t.replace(nb, " ")


func _screens() -> void:
	_realm(30, 67640.0)   # 18:47: 5 h 12 m to midnight
	Missions.fresh()
	var s: Dictionary = await _map(true)
	_set_mission("d_behemoth")
	current_scene._open_site(s)
	await _wait(3)
	print("PANEL up: ", _texts(current_scene._panel_box).left(400).c_escape())
	await _shot("beh_up_panel")
	_win("behemoth", "behemoth", 12)
	game.marches.clear()
	_ok(Missions.current(game)["done"], "the mission counts it")
	_set_mission("d_behemoth")   # another, asked for while it is down
	await _wait(3)
	var t := _texts(current_scene._panel_box)
	print("PANEL down: ", t.c_escape())
	_ok(_says_when(t) and current_scene._panel_site == "behemoth" and _find(current_scene._panel_box, func(n): return n is Button and Lang.en(n.text) == "Attack") == null,
			"the open panel turns: when it is back, no Attack")
	_ok(not current_scene.site_nodes["behemoth"].get_node("boss").visible and current_scene.site_nodes["behemoth"].visible, "its lair stays, empty")
	await _shot("beh_down_panel")
	current_scene._close_panel()
	await _wait(12)
	await _shot("beh_down_label")
	var p: Vector2 = current_scene.cam.unproject_position(Vector3(s["pos"].x, current_scene.gen.height_at(s["pos"].x, s["pos"].y) + 1.5, s["pos"].y))
	var hd = current_scene.hold_details(p)
	print("HOLD down: ", hd)
	_ok(hd is Dictionary and _says_when(str(hd)), "the hold card says when")
	HoldCard.current.show_card(hd, p)
	await _wait(6)
	await _shot("beh_down_hold")
	HoldCard.current._hide()
	await _wait(3)

	# ---- the mission: its card says when, Go opens the lair's panel, which says it too
	var cur := Missions.current(game)
	print("MISSION down: ", cur["text"])
	_ok(not cur["done"] and _says_when(cur["text"]), "the mission's text says when")
	_ok(await _open_card(), "the mission card opens")
	await _shot("beh_mission")
	await _tap_button(_card_part("Main") as Control)
	await _wait(12)
	_ok(current_scene._panel_site == "behemoth" and _says_when(_texts(current_scene._panel_box)), "Go: the lair's panel, which says when")
	Saga.spawn_wander(game, false)
	var w: String = game.saga["wander"]["site"]
	var to: Dictionary = MC.find_site(current_scene.gen.sites, cur["go"], current_scene.gen.site("home")["pos"])
	_ok(to["id"] == w, "with one wandering, Go leads to it (%s)" % to["id"])
	current_scene._open_site(to)
	await _wait(3)
	print("PANEL wander: ", _texts(current_scene._panel_box).left(400).c_escape())
	await _shot("beh_wander_panel")
	game.saga["wander"] = {}

	# ---- a saga step that asks for one
	game.saga["chain"] = {"ember": {"step": 5, "n": 0}}
	var row: Dictionary = Saga.rows(game, "saga")[5]
	print("SAGA down: ", row["text"])
	_ok(_says_when(row["text"]), "the god's saga says when")

	# ---- a march that comes too late
	var late := _march("behemoth", "behemoth", 12)
	late["dist"] = late["length"] - 0.1
	await _wait(8)
	_ok(late["phase"] == "back" and "already slain" in _toast_en(), "a march that comes too late: '%s'" % _toast_en())
	await _shot("beh_late")
	game.marches.clear()

	# ---- midnight with the panel open
	current_scene._open_site(s)
	await _wait(2)
	var node0: Node3D = current_scene.site_nodes["behemoth"]
	game._day_t = DAY - 0.05
	UnitDefs.behemoth_shift += 1
	await _wait(8)
	_ok(game.day == 31 and not _down() and current_scene.site_nodes["behemoth"].get_node("boss").visible and current_scene.site_nodes["behemoth"] != node0, "midnight: the next one stands on the map")
	_ok(_find(current_scene._panel_box, func(n): return n is Button and Lang.en(n.text) == "Attack") != null, "the open panel turns to it, with Attack")
	UnitDefs.behemoth_shift = Season.AGE_ORDER.find(game.age)


func _run() -> void:
	await _wait(2)
	game = root.get_node("Game")
	MC = load("res://scripts/ui/mission_card.gd")
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1600, 900)
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.apply()
	tag = ("_big" if GameSettings.big_text else "") + "_%dx%d" % [root.size.x, root.size.y]
	if OS.get_environment("ONLY") != "shots":
		_rules()
		_lairs()
		_old()
	await _screens()
	print("BEHEMOTH %s (%d checks, %d failed)" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit()
