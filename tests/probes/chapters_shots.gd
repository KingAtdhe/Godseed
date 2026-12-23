extends SceneTree
## The chapter lines in the gods' voices on the mission card (not shipped, 23 Dec 2026, writer): every mission of every
## chapter for each god, and the chapter's end card, in the city: the whole line is there, the card and its Go button are
## on the screen, nothing scrolls. Pictures of the longest line (Go card and chapter's end) with SHOT_DIR. SWEEP=0: only each chapter's first mission.
## GODSEED_LANG=de BIG=1 SIZE=1600x720 SHOT_DIR=out [xvfb-run -a] godot [--headless] --path . --fixed-fps 30 -s tests/probes/chapters_shots.gd
var out := OS.get_environment("SHOT_DIR")
var fails := 0
var checks := 0
var least := 9999.0


func _initialize() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _ok(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _look(box: VBoxContainer, what: String) -> void:
	var view := root.get_visible_rect()
	var card := box.get_parent() as Control
	var line := box.find_child("Line", true, false) as Label
	var main := box.find_child("Main", true, false) as Button
	var r := card.get_global_rect()
	_ok(view.encloses(r), "%s: the card %s on %s" % [what, r, view.size])
	_ok(main != null and r.encloses(main.get_global_rect()), "%s: the button inside the card" % what)
	_ok(line.get_visible_line_count() == line.get_line_count() and r.encloses(line.get_global_rect()) and line.text != "", "%s: the line whole" % what)
	least = minf(least, view.size.y - r.size.y)


func _run() -> void:
	await _wait(2)
	var size := OS.get_environment("SIZE") if OS.has_environment("SIZE") else "1280x720"
	root.size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
	var game: Node = root.get_node("Game")
	var mc: GDScript = load("res://scripts/ui/mission_card.gd")
	game._reset()
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.quality = "low"
	GameSettings.apply()
	var tag := "%s_%s%s" % [Lang.code, size, "_big" if GameSettings.big_text else ""]
	game.tut = -1
	game.playing = false
	game.day = 47
	game.clock = 47 * 86400.0
	game.buildings["sanctum"] = 1
	change_scene_to_file("res://scenes/city/City.tscn")
	await _wait(45)
	var city := current_scene
	game.missions = Missions.fresh()
	var box: VBoxContainer = mc.open(city)
	var longest := ""
	var at := []
	for dm in UnitDefs.DOMAINS:
		game.domain = dm
		for d in Missions.CHAIN:
			if OS.get_environment("SWEEP") == "0" and d != Missions.CHAIN[Missions._first_of(int(d["ch"]))]:
				continue
			game.missions["id"] = d["id"]
			game.missions["on"] = true
			game.missions["ok"] = false
			mc._fill(city, box, "")
			await _wait(2)
			_look(box, "%s %s" % [dm, d["id"]])
			var t: String = Missions.current(game)["chapter_text"]
			if t.length() > longest.length():
				longest = t
				at = [dm, int(d["ch"])]
		for ch in range(1, Missions.CHAPTERS.size()):
			game.missions["id"] = Missions.CHAIN[Missions._first_of(ch)]["id"]
			mc._fill(city, box, "chapter|" + Lang.f("Mission done: %s", Missions.reward_text(Missions.reward(Missions._first_of(ch) - 1))))
			await _wait(2)
			_look(box, "%s, the end of chapter %d" % [dm, ch])
	print("longest (%d): %s %s" % [longest.length(), at, longest])
	if out != "":
		game.domain = at[0]
		var tall := ""   # that chapter's mission with the tallest card
		var h := 0.0
		for d in Missions.CHAIN:
			if int(d["ch"]) == at[1]:
				game.missions["id"] = d["id"]
				mc._fill(city, box, "")
				await _wait(2)
				if box.get_parent().size.y > h:
					h = box.get_parent().size.y
					tall = d["id"]
		game.missions["id"] = tall
		mc._fill(city, box, "")
		await _wait(20)
		root.get_texture().get_image().save_png("%s/chapter_line_%s.png" % [out, tag])
		if at[1] > 0:
			game.missions["id"] = Missions.CHAIN[Missions._first_of(at[1])]["id"]
			mc._fill(city, box, "chapter|" + Lang.f("Mission done: %s", Missions.reward_text(Missions.reward(Missions._first_of(at[1]) - 1))))
			await _wait(20)
			root.get_texture().get_image().save_png("%s/chapter_end_%s.png" % [out, tag])
	print("CHAPTERS %s %s: %d checks, %d failed, at least %d px free over and under the card" % ["PASS" if fails == 0 else "FAIL", tag, checks, fails, least])
	quit(1 if fails > 0 else 0)
