extends SceneTree
## The Missions tab (not shipped, 22 Dec 2026), with real taps on the world map and in the city: the button in both
## columns (on screen, the column fits), its hold card, the card it opens, Go for every kind of target the chain uses
## (the city on the building, the nearest place of that kind and level with its panel open and the camera on it, the
## panel or tab), Claim pays and shows the next mission, the chapter's end, the waiting text and the short need on the
## button, the toasts (done, a waiting mission that starts), the badge, Android back closes the card.
## BIG=1 larger text, GODSEED_LANG=de, SWEEP=0 skips the sweep of every Go (shots only). Prints MISSIONS_UI PASS / FAIL.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1280x720 --fixed-fps 30 -s tests/probes/missions_ui.gd
var out := OS.get_environment("SHOT_DIR")
var game: Node
var fails := 0
var checks := 0
var tag := ""
var MC: GDScript   # MissionCard, loaded once the autoloads are up (it names Game)


func _initialize() -> void:
	_run.call_deferred()


func _ok(ok: bool, what: String) -> void:
	checks += 1
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	await _wait(3)
	if out != "":
		root.get_texture().get_image().save_png(out + "/missions_%s_%s%s.png" % [n, Lang.code, tag])
	print("shot ", n)


func _pos(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func _touch(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = _pos(p)
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(2)


func _tap_button(b: Control) -> void:
	if b == null:
		_ok(false, "no button to tap")
		return
	await _touch(b.get_global_rect().get_center())
	await _wait(2)


func _find(n: Node, pred: Callable) -> Node:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return null
	if pred.call(n):
		return n
	for c in n.get_children():
		var r := _find(c, pred)
		if r:
			return r
	return null


func _card() -> VBoxContainer:
	return _find(root, func(n): return n is VBoxContainer and n.name == "MissionCard" and not n.is_queued_for_deletion()) as VBoxContainer


func _card_part(n: String) -> Node:
	var c := _card()
	return c.find_child(n, true, false) if c else null


func _main_text() -> String:
	var b := _card_part("Main") as Button
	return Lang.en(b.text) if b else ""


func _badged(b: Node) -> bool:
	var m := b.get_node_or_null("Badge") as Control
	return m != null and m.visible


func _mbtn() -> Button:
	return current_scene.get("_missions_btn") as Button


func _toast_en() -> String:
	var t = current_scene.get("_toast")
	return Lang.en((t as Label).text) if t is Label and (t as Label).modulate.a > 0.05 else ""


## Sets the running mission (a fresh start of it) and starts it when it can.
func _set_mission(id: String) -> void:
	game.missions["id"] = id
	game.missions["on"] = false
	game.missions["ok"] = false
	game.missions["n"] = 0
	for d in Missions.CHAIN:   # a building already as high as the goal would make it done
		if d["id"] == id and d["k"] == "lv" and game.level(d["b"]) >= int(d["n"]):
			game.buildings[d["b"]] = int(d["n"]) - 1
	Missions.tick(game)
	MC._seen = MC._key(Missions.current(game))
	MC.refresh(_mbtn())


func _inside(c: Control) -> bool:
	var r := c.get_global_rect()
	var vp := root.get_visible_rect()
	return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vp.size.x + 0.5 and r.end.y <= vp.size.y + 0.5


## Cards the game put up meanwhile (a defence report at day 47): the player closes them first.
func _clear_modals() -> void:
	var mp = current_scene.get("_modal_parent")
	if mp is Control:
		for c in (mp as Control).get_children():
			if not _find(c, func(n): return n is VBoxContainer and n.name == "MissionCard"):
				print("  (closed a card in the way: %s)" % (_find(c, func(n): return n is Label and (n as Label).text != "") as Label).text)
				c.queue_free()
		await _wait(2)


func _open_card() -> bool:
	await _clear_modals()
	await _tap_button(_mbtn())
	await _wait(3)
	if _card() == null:   # what is in the way
		var mp = current_scene.get("_modal_parent")
		var what := []
		if mp is Control:
			for c in (mp as Control).get_children():
				var l := _find(c, func(n): return n is Label and (n as Label).text != "") as Label
				what.append(l.text if l else c.name)
		print("  (no card: button visible %s at %s, cards over the scene: %s)" % [_mbtn().is_visible_in_tree(), _mbtn().get_global_rect(), what])
	return _card() != null


func _scene_is(path: String) -> bool:
	return current_scene != null and current_scene.scene_file_path == path


func _go_to(path: String) -> void:
	if not _scene_is(path):
		change_scene_to_file(path)
		await _wait(45)


func _panel_head() -> String:
	var box: Node = current_scene.get("_panel_box")
	var l := _find(box, func(n): return n is Label) as Label
	return Lang.en(l.text) if l else ""


func _run() -> void:
	await _wait(2)
	game = root.get_node("Game")
	MC = load("res://scripts/ui/mission_card.gd")
	game._reset()
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.apply()
	tag = ("_big" if GameSettings.big_text else "") + "_%dx%d" % [root.size.x, root.size.y]
	game.tut = -1
	game.set_domain("ember")
	game.playing = true
	game.day = 3
	game.clock = 3 * 86400.0
	for ph in ["awakening", "shrinewars", "tide", "ascension"]:
		game.story_seen.append("1:" + ph)
	game.missions = Missions.fresh()
	Missions.tick(game)
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _wait(50)

	# ---- the button on the world map: on screen, the column fits, the hold card
	var b := _mbtn()
	_ok(b != null and b.is_visible_in_tree() and _inside(b), "world: the Missions button is in the right-hand column, on screen")
	var nav := current_scene.find_child("Nav", true, false) as Control
	var last := nav.get_child(nav.get_child_count() - 1) as Control
	var vh := root.get_visible_rect().size.y
	print("world column: %d buttons, foot at %d of %d" % [nav.get_child_count(), last.get_global_rect().end.y, vh])
	_ok(last.get_global_rect().end.y <= vh - 4.0, "world: the whole column fits (foot %d, screen %d)" % [last.get_global_rect().end.y, vh])
	var hd := HoldCard.data_of(b)
	_ok(Lang.en(String(hd.get("title", ""))) == "Missions" and hd.get("lines", []).size() >= 2, "world: the button's hold card explains it")
	_ok(not _badged(b) and (b.get_node("Bar") as Control).visible, "no badge while the mission runs; the progress bar shows")
	game.tut = 3   # during the tutorial the tab is hidden, like Rites and Mail
	MC.refresh(b)
	_ok(not b.visible, "hidden during the first lessons")
	game.tut = -1
	MC.refresh(b)

	# ---- the card: Go to the city on the building
	_set_mission("r_sanctum2")
	_ok(await _open_card(), "a tap on the button opens the mission card")
	var cur := Missions.current(game)
	var t := _card_part("Title") as Label
	_ok(t != null and t.text == cur["title"] and _main_text() == "Go", "the card: the mission's title and Go (%s)" % (t.text if t else "?"))
	var pb := _card_part("Progress") as ProgressBar
	_ok(pb != null and int(pb.max_value) == int(cur["need"]) and int(pb.value) == int(cur["have"]), "the progress bar: have %d of need %d" % [cur["have"], cur["need"]])
	_ok(_card_part("Reward") != null and _card_part("Reward").get_child_count() >= 3, "the reward with its pictures (%d)" % (_card_part("Reward").get_child_count() if _card_part("Reward") else 0))
	var cardc := _card().get_parent() as Control
	print("card: %d x %d, screen %d x %d" % [cardc.size.x, cardc.size.y, root.get_visible_rect().size.x, vh])
	_ok(_inside(cardc), "the card is inside the screen")
	await _shot("card_go")
	current_scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(3)
	_ok(_card() == null, "world: Android back closes the card")
	_ok(await _open_card(), "open again")
	await _tap_button(_card_part("Main"))
	await _wait(45)
	_ok(_scene_is("res://scenes/city/City.tscn") and current_scene.get("_panel_id") == "sanctum", "Go (Sanctum): the city opens on the Sanctum's card")
	await _shot("go_city")

	# ---- in the city: the button, done, the toast and the badge, Claim, the next one
	b = _mbtn()
	_ok(b != null and b.is_visible_in_tree() and _inside(b), "city: the Missions button is in the right-hand column, on screen")
	nav = current_scene.find_child("Nav", true, false) as Control
	last = nav.get_child(nav.get_child_count() - 1) as Control
	_ok(last.get_global_rect().end.y <= vh - 4.0, "city: the column fits (foot %d)" % last.get_global_rect().end.y)
	current_scene._close()
	game.buildings["sanctum"] = 2
	Missions.tick(game)
	await _wait(40)
	_ok(_toast_en().begins_with("Mission done"), "a toast when the mission is done (%s)" % _toast_en())
	_ok(_badged(b), "the badge shows a mission to claim")
	await _shot("badge_city")
	_ok(await _open_card(), "city: the card opens")
	_ok(_main_text() == "Claim", "done: the button says Claim")
	await _shot("card_claim")
	var grain := int(game.resources["grain"])
	var pay := int(Missions.current(game)["reward"]["grain"])
	await _tap_button(_card_part("Main"))
	await _wait(4)
	_ok(int(game.resources["grain"]) == grain + pay, "Claim pays %d Grain (%d -> %d)" % [pay, grain, game.resources["grain"]])
	cur = Missions.current(game)
	t = _card_part("Title") as Label
	_ok(cur["id"] == "r_collect" and t != null and t.text == cur["title"] and _main_text() == "Go", "the card shows the next mission at once: %s" % cur["title"])
	_ok(_card_part("Got") != null and _toast_en().begins_with("Mission done"), "the reward is said on the card and in a toast")
	_ok(not _badged(b), "the badge is gone after the claim")
	await _shot("card_next")
	current_scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(3)
	_ok(_card() == null and _scene_is("res://scenes/city/City.tscn"), "city: Android back closes the card (and stays in the city)")

	# ---- a chapter's end
	_set_mission("r_sanctum3")
	game.buildings["sanctum"] = 3
	Missions.tick(game)
	await _open_card()
	var sigils := int(game.sigils)
	await _tap_button(_card_part("Main"))
	await _wait(6)
	var head := _card_part("Head") as Label
	_ok(head != null and Lang.en(head.text) == "Chapter complete!" and int(game.sigils) > sigils, "the chapter's end: its own strip, the chapter's gifts paid (Sigils %d -> %d)" % [sigils, game.sigils])
	await _wait(25)
	await _shot("chapter")
	current_scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(3)

	# ---- waiting for its day: the card's text, the button's short need, the toast when it starts
	_set_mission("h_pass")
	MC.refresh(b)
	cur = Missions.current(game)
	_ok(cur["waiting"] != "" and Lang.en((b.get_node("Need") as Label).text) == "Day 5", "waiting: the button says what it waits for (%s)" % (b.get_node("Need") as Label).text)
	await _open_card()
	var wl := _card_part("Waiting") as Label
	_ok(wl != null and wl.text == cur["waiting"] and Lang.en(wl.text).begins_with("Opens on day 5") and _main_text() == "Close", "waiting: the card says when it opens (%s)" % (wl.text if wl else "?"))
	await _shot("card_wait")
	await _tap_button(_card_part("Main"))
	await _wait(3)
	_ok(_card() == null, "Close closes it")
	game.day = 5
	game.clock = 5 * 86400.0
	Missions.tick(game)
	await _wait(40)
	_ok(_toast_en().begins_with("A new mission"), "a toast when the waiting mission starts by itself (%s)" % _toast_en())

	# ---- the end of the chain
	game.missions["id"] = ""
	await _open_card()
	_ok(_main_text() == "Close" and _card_part("Title") == null, "the chain of the Age done: the card says so")
	current_scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(3)

	if OS.get_environment("SWEEP") != "0":
		await _sweep()
	else:   # the shots of a site and of a panel only
		game.day = 47
		game.clock = 47 * 86400.0
		_set_mission("h_hunt3")
		await _open_card()
		await _tap_button(_card_part("Main"))
		await _wait(45)
		await _clear_modals()   # (a defence report from the day's raid, over the panel)
		await _shot("go_site")
		_set_mission("s_power")
		await _open_card()
		await _tap_button(_card_part("Main"))
		await _wait(6)
		await _shot("go_panel")
	print("MISSIONS_UI %s (%d checks, %d failed)" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## Go for every kind of target in the chain, each with a real tap on the button and on Go.
func _sweep() -> void:
	game.day = 47
	game.clock = 47 * 86400.0
	if not game.champs.has("Kael"):
		game.recruit("Kael")
	game.champion = "Kael"
	game.champion_home = true
	game.site_state("gate0")["held"] = true   # a siege at a Gate you hold
	game.saga["siege"] = {"site": "gate0", "r": 0, "ends": int(game.clock) + 5 * 3600, "last": false}
	Saga.spawn_caravan(game, true)
	var seen := {}
	var city_gos := []
	var other := []
	for d in Missions.CHAIN:
		var go: Dictionary = Missions._go(d)
		var k := var_to_str(go)
		if seen.has(k):
			continue
		seen[k] = true
		(city_gos if go["to"] == "city" else other).append(d["id"])
	print("sweep: %d city targets, %d others" % [city_gos.size(), other.size()])
	# the city's buildings, from the city
	await _go_to("res://scenes/city/City.tscn")
	for id in city_gos:
		_set_mission(id)
		var go: Dictionary = Missions.current(game)["go"]
		if Missions.current(game)["done"]:
			_ok(false, "%s is done before it starts" % id)
			continue
		await _open_card()
		await _tap_button(_card_part("Main"))
		await _wait(5)
		var f: Vector3 = current_scene.cam.focus
		var at: Vector2 = Vector2(0, current_scene.WALL_R) if go["building"] == "walls" else current_scene.plots[go["building"]]["pos"]
		_ok(current_scene.get("_panel_id") == go["building"] and _card() == null and Vector2(f.x, f.z).distance_to(at) < 40.0,
				"Go %s: the %s's card, the camera on it" % [id, go["building"]])
		if go["building"] == "walls":
			await _shot("go_walls")
		current_scene._close()
	# the rest from the world map (the first one from the city: the scene changes)
	var first := true
	for id in other:
		_set_mission(id)
		var cur := Missions.current(game)
		var go: Dictionary = cur["go"]
		if cur["done"]:
			_ok(false, "%s is done before it starts" % id)
			continue
		if not first:
			await _go_to("res://scenes/world/WorldMap.tscn")
		if current_scene.has_method("_close_panel"):
			current_scene._close_panel()
		await _open_card()
		await _tap_button(_card_part("Main"))
		await _wait(45 if first else 6)
		first = false
		_ok(_scene_is("res://scenes/world/WorldMap.tscn"), "Go %s lands on the world map" % id)
		var w = current_scene
		match String(go["to"]):
			"site":
				var s: Dictionary = w.gen.site(String(MC.went.get("at", "")))
				var kind := String(go["site"])
				var right := not s.is_empty()
				if right:
					match kind:
						"caravan", "siege":
							right = Saga.event_at(game, s["id"]) == kind
						"vault":
							right = s["kind"] == "ruin" and w._vault
						"city":
							right = s["kind"] == "city" and int(s["team"]) != 0
						"lair":   # at the level it fights at; none that high: the strongest, and a toast says so
							var at := Saga.lair_level(game, s["id"], int(s["level"]))
							right = s["kind"] == "lair" and (at >= int(go.get("level", 0)) or _toast_en().begins_with("No lair of level"))
						_:
							right = s["kind"] == kind and int(s.get("level", 0)) >= int(go.get("level", 0))
				var f: Vector3 = w.cam.focus
				var p: Vector2 = s.get("pos", Vector2(9999, 9999))
				_ok(right and w._panel.visible and w._panel_site == s.get("id", "?") and Vector2(f.x, f.z).distance_to(p) < 50.0,
						"Go %s: %s %s (level %d+) -> %s %s, its panel open, the camera on it" % [id, kind, "", int(go.get("level", 0)),
						s.get("id", "none"), "Lv %d" % int(s.get("level", 0))])
				if id == "h_hunt3":
					await _shot("go_site")
			"panel":
				var want := {"powers": "powers", "mail": "mail", "season": "season", "rites": "rites"}
				var pn := String(go["panel"])
				var ok: bool = w._panel.visible
				if pn == "heroes":
					ok = ok and _panel_head() == "Your god and champion"
				else:
					ok = ok and w._panel_site == want[pn]
				if pn == "rites":
					ok = ok and w._rites_tab == String(go.get("tab", "rites"))
				_ok(ok, "Go %s: the %s panel%s opens (%s)" % [id, pn, " on " + String(go["tab"]) if go.has("tab") else "", _panel_head()])
				if pn == "powers":
					await _shot("go_panel")
			_:
				_ok(not w._panel.visible, "Go %s: the world map" % id)
	# in the Hollow Tide the Heartlands' lairs fight two levels higher: Go finds one of level 9 or more
	game.day = 38
	game.clock = 38 * 86400.0
	_set_mission("t_hunt9")
	await _open_card()
	await _tap_button(_card_part("Main"))
	await _wait(6)
	var ts: Dictionary = current_scene.gen.site(String(MC.went.get("at", "")))
	_ok(not ts.is_empty() and Saga.lair_level(game, ts["id"], int(ts["level"])) >= 9 and current_scene._panel.visible,
			"Go t_hunt9 in the Tide: a lair that fights at level %d" % (Saga.lair_level(game, ts["id"], int(ts["level"])) if not ts.is_empty() else 0))
	game.day = 47
	game.clock = 47 * 86400.0
	# a caravan that is gone: a toast, no panel
	game.saga["caravan"] = {}
	_set_mission("b_caravan")
	await _open_card()
	await _tap_button(_card_part("Main"))
	await _wait(5)
	_ok(not current_scene._panel.visible and _toast_en().begins_with("There is none"), "Go with no caravan on the map: it says so (%s)" % _toast_en())
