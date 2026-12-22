extends "res://tests/probes/missions_ui.gd"
## Missions at bad moments (not shipped, QA 22 Dec 2026), with real taps: the Age ends on the world map with the last
## mission running (its results card has one way on, so the reward is paid and said there), with a done mission not
## claimed (a champion's chapter), and with nothing done; the reward is paid once, also when the app is closed on the
## card. The first mission's toast as the tutorial ends; the "level 9 lairs" mission after the Tide.
## BIG=1 larger text, GODSEED_LANG=de. SHOT_DIR=out xvfb-run -a godot --path . --resolution 1280x720 --fixed-fps 30 \
## -s tests/probes/qa43_missions.gd   (headless without pictures). Prints QA43 PASS / FAIL.


func _realm(id: String, day: int) -> void:
	game._reset()
	game.tut = -1
	game.set_domain("ember")
	game.champion = "Kael"
	game.champs = {"Kael": Champions.new_entry()}
	game.playing = true
	game.buildings["sanctum"] = 22
	game.faith_total = UnitDefs.STAGE_FAITH[4] + 10
	game.body_picked = true
	game.day = day
	game.clock = (day - 1) * 86400.0
	for ph in ["awakening", "shrinewars", "tide", "ascension", "interregnum"]:
		game.story_seen.append("1:" + ph)
	game.missions = Missions.fresh()
	game.missions["id"] = id


func _end_age(id: String, done: bool) -> void:
	_realm(id, 54)
	Missions.tick(game)
	if done:
		game.missions["ok"] = true
	await _wait(2)
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _wait(50)
	game.day = 55
	game.clock = 54 * 86400.0 + 5.0
	for i in 3:
		game._process(1.0)
	await _wait(20)


func _results() -> Control:
	return _find(root, func(n): return n is Button and Lang.en(n.text) == "Begin the next Age") as Control


func _run() -> void:
	await _wait(2)
	game = root.get_node("Game")
	MC = load("res://scripts/ui/mission_card.gd")
	if DisplayServer.get_name() == "headless":   # no window: a phone's shape by hand
		root.size = Vector2i(1280, 720)
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.apply()
	tag = ("_big" if GameSettings.big_text else "") + "_%dx%d" % [root.size.x, root.size.y]

	# ---- the Age's end with "See the Age to its end" running
	await _end_age("g_end", false)
	var b := _results()
	_ok(b != null, "the results card is up")
	_ok(game.missions["banner"] and game.missions["id"] == "" and int(game.missions["claimed"]) == 1, "the last mission is paid with the Age (%s)" % game.missions)
	_ok(game.ichor == 105 and int(game.speedups.get("h8", 0)) == 1, "105 Ichor and an 8-hour speed-up (%d, %s)" % [game.ichor, game.speedups])
	var said := _find(root, func(n): return n is Label and Lang.en((n as Label).text).begins_with("Every mission of the Age is done")) as Label
	_ok(said != null, "the card says it: %s" % (said.text if said else "-"))
	if b:
		var card: Control = b
		while not card is PanelContainer:
			card = card.get_parent()
		print("results card %s on a screen of %s" % [card.size, root.get_visible_rect().size])
		_ok(card.size.y <= root.get_visible_rect().size.y, "the results card fits the screen")
		_ok(_inside(b), "Begin the next Age is on the screen")
		await _shot("age_end")
	game._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)   # closed on the card, opened again
	_ok(game.load_game(), "loads on the results card")
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _wait(60)
	_ok(_results() != null and game.ichor == 105 and game.missions["id"] == "", "opened again: the card is back, nothing paid twice (%d Ichor)" % game.ichor)
	await _tap_button(_results())
	await _wait(40)
	_ok(game.season == 2 and game.missions["banner"] and game.missions["id"] == Missions.CHAIN[0]["id"] and game.ichor == 105 \
			and int(game.speedups.get("h8", 0)) == 1, "the next Age: chapter 1, the banner, Ichor and the speed-up kept")

	# ---- the Age's end with a chapter's champion won and not claimed
	await _end_age("b_star", true)
	_ok(game.champs.size() == 2 and game.missions["id"] == "k_barracks8", "a done mission is paid at the Age's end: %s joined" % [game.champs.keys()])
	await _tap_button(_results())
	await _wait(40)
	_ok(game.season == 2 and game.champs.size() == 2, "the champion comes along into the next Age")

	# ---- the Age's end in the middle of a mission: nothing paid
	await _end_age("g_sieges2", false)
	_ok(game.missions["claimed"] == 0 and game.ichor == 0, "a mission not done pays nothing (%d Ichor)" % game.ichor)

	# ---- the Tide's lairs after the Tide
	_realm("t_hunt9", 38)
	Missions.tick(game)
	var cur := Missions.current(game)
	_ok(int(cur["go"]["level"]) == 9 and "9" in cur["title"], "in the Tide: %s" % cur["title"])
	game.pending_battle = {"level": 8, "site_kind": "lair"}
	game.note("hunt")
	_ok(int(Missions.current(game)["have"]) == 0, "in the Tide a level 8 lair does not count")
	game.day = 44
	cur = Missions.current(game)
	_ok(int(cur["go"]["level"]) == 8 and "8" in cur["title"], "after it: %s" % cur["title"])
	game.note("hunt")
	game.pending_battle = {}
	_ok(int(Missions.current(game)["have"]) == 1, "after the Tide a level 8 lair counts")

	# ---- "Take 2 Gates or the Heart" with every Gate held already: the Heart, and no dead end
	_realm("g_gates2", 51)
	Missions.tick(game)
	for k in 5:
		game.site_state("gate%d" % k)["held"] = true
	_ok(not Missions.current(game)["done"], "5 Gates held before it started: not done")
	var gen := WorldGen.island()
	game.site_state("pass1_0")["held"] = true
	game.site_state("pass2_0")["held"] = true
	var at: Dictionary = MC.find_site(gen.sites, {"site": "gate", "level": 0}, gen.site("home")["pos"])
	_ok(at["id"] == "gate5", "Go: %s, the one not yet held" % at["id"])
	game.site_state("gate5")["held"] = true
	_ok(MC.find_site(gen.sites, {"site": "gate", "level": 0}, gen.site("home")["pos"])["id"] == "heart", "all six held: Go leads to the Heart")
	_ok(Missions.current(game)["done"], "all six held: done, not stuck until one falls")

	# ---- the tutorial ends: the first mission starts and says so
	_realm("r_sanctum2", 1)
	game.buildings["sanctum"] = 1
	game.faith_total = 0
	game.body_picked = false
	game.tut = Tutorial.DONE
	MC._seen = ""
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _wait(80)
	game.set_tut(-1)
	var heard := ""
	for i in 90:
		await _wait(1)
		if _toast_en().begins_with("A new mission"):
			heard = _toast_en()
	_ok(heard != "", "the tutorial's end: %s" % heard)
	print("QA43 %s (%d checks, %d failed)" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)
