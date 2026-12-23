extends SceneTree
## Leftovers of round 43 (not shipped, 23 Dec 2026, ux): with a panel open nothing lies on its title, its X or a button
## (the chips of the left column, the god's subtitle, toasts), on the map and in the city, also when the panel opens under a
## subtitle that is up; the city's card for a new stage; one message when training ends; toasts beside a mission card are
## not narrow and tall; the talents do not scroll.
## SHOT_DIR=out GODSEED_LANG=de BIG=1 SIZE=1280x720 [xvfb-run -a] godot [--headless] --path . --fixed-fps 30 -s tests/probes/ux2_43.gd
const WORLD := "res://scenes/world/WorldMap.tscn"
const CITY := "res://scenes/city/City.tscn"
var out := OS.get_environment("SHOT_DIR")
var game: Node
var sfx: Node
var fails := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(ok: bool, what: String) -> void:
	checks += 1
	fails += 0 if ok else 1
	print(("ok    " if ok else "FAIL  ") + what)


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	await _wait(2)
	if out != "":
		root.get_texture().get_image().save_png("%s/ux2_%s_%s_%dx%d%s.png" % [out, n, Lang.code, root.size.x, root.size.y,
				"_big" if GameSettings.big_text else ""])


func _go(path: String) -> void:
	change_scene_to_file(path)
	await _wait(45)


func _say(key: String) -> void:
	sfx.voice("")
	sfx._hide_subtitle()
	if sfx._sub:
		sfx._sub.visible = false
	SfxBus.god("ember", key)
	sfx._voice.stop()   # (the words stay up while the probe looks)
	if sfx._sub_tween:
		sfx._sub_tween.kill()
	sfx._sub.visible = true
	sfx._sub.modulate.a = 1.0


## What may lie over a panel: every chip, the subtitle, the toast.
func _over() -> Array:
	var w = current_scene
	var a := []
	for k in ["_effects_label", "_raid_label", "_status", "_march_box", "_toast"]:
		var c = w.get(k)
		if c is Control and c.is_visible_in_tree() and c.modulate.a > 0.05 and c.size.x > 4.0 and (not c is Label or c.text != ""):
			a.append([k, c])
	if sfx._sub and sfx._sub.visible:
		a.append(["subtitle", sfx._sub])
	return a


func _clear_of(what: String) -> void:
	await _wait(4)
	var w = current_scene
	var view := root.get_visible_rect()
	var card: Control = w._panel
	var frame: Rect2 = card.get_global_rect()
	for c in get_nodes_in_group(UiKit.CARDS):
		if c.is_visible_in_tree() and not c.is_queued_for_deletion():
			card = c.get_child(0).get_child(0)
			frame = card.get_global_rect()
	var hits := []
	var over := _over()
	for o in over:
		var r: Rect2 = o[1].get_global_rect()
		if not view.grow(1.0).encloses(r):
			hits.append("%s off the screen %s" % [o[0], r])
		if card != w._panel and o[0] != "subtitle" and o[0] != "_toast":   # (under the card's dim backdrop)
			continue
		if r.intersection(frame.grow(-8.0)).get_area() > 20.0:
			hits.append("%s on the panel (%d wide)" % [o[0], r.intersection(frame).size.x])
		for b in w.find_children("*", "BaseButton", true, false):
			if b.is_visible_in_tree() and not (o[1] as Node).is_ancestor_of(b) and r.intersection(b.get_global_rect()).get_area() > 40.0:
				hits.append("%s on %s" % [o[0], b.get("text")])
	for i in over.size():
		for j in range(i + 1, over.size()):
			if over[i][1].get_global_rect().intersection(over[j][1].get_global_rect()).get_area() > 40.0:
				hits.append("%s on %s" % [over[i][0], over[j][0]])
	if sfx._sub and sfx._sub.visible:
		var s: Label = sfx._sub
		var need := s.get_theme_font("font").get_multiline_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT,
				s.size.x - s.get_theme_stylebox("normal").get_minimum_size().x, s.get_theme_font_size("font_size")).y
		if need > s.size.y + 1.0 or s.get_theme_font_size("font_size") < 15:
			hits.append("the subtitle's words need %d of %d at %d" % [need, s.size.y, s.get_theme_font_size("font_size")])
	_ok(hits.is_empty(), "%s: %s" % [what, "clear" if hits.is_empty() else ", ".join(hits)])


func _run() -> void:
	await _wait(2)
	if OS.has_environment("SIZE"):
		root.size = Vector2i(int(OS.get_environment("SIZE").get_slice("x", 0)), int(OS.get_environment("SIZE").get_slice("x", 1)))
	elif DisplayServer.get_name() == "headless":   # (no window: a square 1920 x 1920)
		root.size = Vector2i(1600, 900)
	game = root.get_node("Game")
	sfx = root.get_node("Sfx")
	game._reset()
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.quality = "low"
	GameSettings.subtitles = true
	GameSettings.apply()
	print("%s, canvas %s" % [Lang.code, root.get_visible_rect().size])
	game.tut = -1
	game.playing = true
	game.set_domain("ember")
	game.day = 20
	game.clock = 20 * 86400.0
	game.faith_total = 130000
	game.god_body = "Kilnwalker"
	game.aspects = {1: 0}
	game.buildings.merge({"sanctum": 18, "academy": 9, "walls": 5, "barracks": 12, "farm": 8, "forge": 4, "hospital": 4}, true)
	game.resources = {"grain": 90000, "timber": 90000, "stone": 90000, "ore": 9000, "faith": 1500}
	game.army.merge({"Militia": 30, "Knights": 60}, true)
	game.champs[game.champion]["lv"] = 14
	for ph in ["awakening", "shrinewars", "tide", "ascension"]:
		game.story_seen.append("1:" + ph)
	game.missions = Missions.fresh()
	game.missions["id"] = "s_sanctum5"
	Missions.tick(game)

	# ---- the map: a wounded god, an attack on its way, two marches, and he speaks
	await _go(WORLD)
	var w = current_scene
	w._story_t = 1e9
	game.god_wounded = game.clock + 9000.0
	game.raid = {"lord": "lord0", "name": "Lord Hrafn", "level": 6, "army": game.raid_army(6, 1.2), "arrive": game.clock + 80000.0}
	game.changed.emit()
	_say("idle3")
	await _wait(5)
	await _shot("map_free")
	for p in [["city", func(): w._open_site(w.gen.site("home"))], ["powers", w._powers_panel], ["champion", func(): w._champion_panel(game.champion)],
			["codex", func(): w._codex_panel("")], ["season", w._season_panel], ["heroes", w._heroes_panel]]:
		_say("idle3")
		p[1].call()
		await _wait(6)
		await _clear_of("map, %s" % p[0])
		await _shot("map_" + p[0])
	# the column full: five marches under both chips, clear of the minimap
	game.army["Militia"] = 500
	var nodes: Array = w.gen.sites.filter(func(x): return x["kind"] == "node" and x["id"].begins_with("outer"))
	for i in 5:
		game.send_march("gather", nodes[i]["id"], {"Militia": 3}, false, w._route_from_home(nodes[i]["pos"]), {"res": nodes[i]["res"]})
	await _wait(25)
	var foot0: float = w._march_box.get_global_rect().end.y
	w._powers_panel()
	await _wait(25)
	var foot: float = w._march_box.get_global_rect().end.y
	var mini: float = root.get_visible_rect().size.y
	for b in w._blockers:
		if is_instance_valid(b) and b.get_script() != null and b.get_script().resource_path.ends_with("minimap.gd"):
			mini = b.get_global_rect().position.y
	_ok(game.marches.size() >= 4 and foot <= maxf(mini, foot0), "map: %d marches under the chips end at %d (%d with the panel closed), the minimap begins at %d" % [game.marches.size(), foot, foot0, mini])
	await _clear_of("map, powers, five marches")
	await _shot("map_marches")
	game.marches.clear()
	await _wait(20)
	_ok(w._march_box.size.y < 5.0, "map: no marches, no box left in the way (%d high)" % w._march_box.size.y)
	w._close_panel()
	_say("lost" if Lore.GOD_VOICE["ember"].has("lost") else "idle1")
	await _wait(5)
	_ok(sfx._sub.get_global_rect().position.y >= 60.0 and sfx._sub.size.y < 70.0, "map: the subtitle is back under the bar with the panel closed (%s)" % sfx._sub.get_global_rect())
	# a long toast and the god's words, both sent up to the top bar by a panel or a card: side by side, whoever came first
	for order in ["words first", "toast first"]:
		for tx in ["Outer Pass (Guardian Lv 6) lost. Taken by: The Hollow Tide.", "Research finished: Harvest Lore 2",
				"Mission done: 1200 grain, 150 faith, 12 Sigils, 14 Relics, 40 Ichor, 2 speed-ups (1 hour)"]:
			w._season_panel()   # the tallest: it reaches up under the bar at every size
			await _wait(4)
			if order == "words first":
				_say("idle3")
				await _wait(4)
				w._show_toast(tx)
			else:
				w._show_toast(tx)
				await _wait(4)
				_say("idle3")
			await _wait(6)
			var tr: Rect2 = w._toast.get_global_rect()
			var sr: Rect2 = sfx._sub.get_global_rect()
			var fsz: int = w._toast.get_theme_font_size("font_size")
			_ok(not tr.intersects(sr) and tr.position.x >= 0.0 and tr.end.y < 74.0 or tr.position.y > 200.0, "map, %s: the toast %s (%d) beside the subtitle %s: %s" % [order, tr, fsz, sr, tx.left(20)])
			await _shot("bar_%s_%d" % [order.get_slice(" ", 0), tx.length()])
	w._close_panel()
	await _wait(3)
	var longest := ""
	for k in Lore.GOD_VOICE["ember"]:
		if Lore.subtitle(Lore.GOD_VOICE["ember"][k]).length() > (Lore.subtitle(Lore.GOD_VOICE["ember"][longest]).length() if longest != "" else 0):
			longest = k
	_say(longest)
	w._powers_panel()
	await _wait(6)
	await _clear_of("map, powers, his longest line (%s)" % longest)
	await _shot("map_longest")

	# ---- the talents fit
	w._champion_panel(game.champion, "talents")
	await _wait(12)
	var sc := w._panel.get_child(0) as ScrollContainer
	_ok(sc.get_child(0).get_combined_minimum_size().y <= sc.size.y + 1.0, "the talents fit: %d of %d" % [sc.get_child(0).get_combined_minimum_size().y, sc.size.y])
	await _shot("talents")
	w._close_panel()

	# ---- a toast beside the mission card
	sfx._sub.visible = false
	var mc: GDScript = load("res://scripts/ui/mission_card.gd")
	mc.open(w)
	for t: String in [Lang.f("New Codex page: %s", Lore.PAGES["umbra" if Lore.PAGES.has("umbra") else Lore.PAGES.keys()[8]]["title"]), Lang.t("Realm saved.")]:
		w._show_toast(t)
		await _wait(5)
		var r: Rect2 = w._toast.get_global_rect()
		_ok(r.size.y <= r.size.x * 0.5 or w._toast.get_line_count() == 1, "map: a toast beside the mission card is wider than tall: %d x %d, '%s'" % [r.size.x, r.size.y, t])
		await _clear_of("map, the mission card and a toast")
		await _shot("toast_mission" if t.length() > 20 else "toast_short")
	UiKit.back_closes_card(self)

	# ---- the city
	game.raid = {}
	game.build_queue = [{"id": "farm", "to": 9, "left": 40000.0, "total": 50000.0}]
	game.research_job = {"id": "harvest", "to": 2, "left": 40000.0, "total": 50000.0}
	game.wounded = {"Militia": 2}
	await _go(CITY)
	var c = current_scene
	_say("idle3")
	await _wait(4)
	await _shot("city_free")
	for id in ["academy", "farm", "walls", "sanctum"]:
		_say("idle3")
		c._open(id)
		await _wait(18)
		await _clear_of("city, %s" % id)
		await _shot("city_" + id)
	c._open("academy")
	_say(longest)
	c._show_toast(Lang.t("Realm saved."))
	await _wait(18)
	await _clear_of("city, academy, his longest line and a toast")
	c._close()
	sfx._sub.visible = false

	# ---- a new stage while you stand in the city: the card
	if "_later" in c:
		await _city_news(c)
	else:
		c._on_stage_up(3)
		await _wait(8)
		await _shot("city_stage")
	print("UX2_43 %s (%d checks, %d failed)" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails else 0)


func _texts(n: Node) -> String:
	var s := ""
	for l in n.find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			s += l.text + "\n"
	return s


func _city_news(c: Node) -> void:
	game.build_queue = []
	game.research_job = {}
	game.buildings["sanctum"] = 14
	game.faith_total = UnitDefs.STAGE_FAITH[3] + 10
	_ok(game.stage() == 2, "Awakened before the Sanctum's fifteenth level")
	game.build_queue = [{"id": "sanctum", "to": 15, "left": 0.05, "total": 60.0}]
	await _wait(10)
	var cards := get_nodes_in_group(UiKit.CARDS).filter(func(n): return n.is_visible_in_tree() and not n.is_queued_for_deletion())
	var said: String = _texts(cards[0]) if cards.size() == 1 else ""
	_ok(cards.size() == 1 and said.contains(Lang.t(Lore.STAGE_LINES["ember"][3])) and said.contains(Lang.t("New troops open. Choose an Aspect in Powers & Aspects.")),
			"city: one card for the new stage, with his line and the Aspect to choose")
	await _wait(90)
	_ok(not sfx._sub.visible, "city: no subtitle repeats the card's words")
	await _shot("city_stage")
	var on: Array = cards[0].find_children("*", "Button", true, false)
	_ok(on.size() > 0 and root.get_visible_rect().encloses(on[-1].get_global_rect()) and on[-1].size.y >= 60.0, "city: its button is on the screen")
	on[-1].pressed.emit()
	await _wait(4)
	_ok(get_nodes_in_group(UiKit.CARDS).filter(func(n): return not n.is_queued_for_deletion()).is_empty(), "city: Onward closes it")

	# ---- training ends: once for the queue, in both scenes, after what is on the screen
	for scene in [CITY, WORLD]:
		if current_scene.scene_file_path != scene:
			await _go(scene)
		var w = current_scene
		if scene == WORLD:
			w._story_t = 1e9
		w._toast.modulate.a = 0.0
		if w._toast_tween:
			w._toast_tween.kill()
		sfx.starts.clear()
		sfx._cue_ms = -100000
		sfx._waiting.clear()   # (chimes follow each other by the clock since 23 Dec 2026)
		sfx._chime_ms = -100000
		print("  %d of %d players still busy with the seconds before" % [sfx._pool.filter(func(x): return x.playing).size(), sfx._pool.size()])
		for x in sfx._pool:
			x.stop()
		sfx._last_start.clear()   # (a soft sound gives way to the god's chime of half a second ago, and headless runs faster than the clock)
		game.training = []
		for i in 12:
			game.training.append({"type": "Militia" if i < 7 else "Slinger", "left": 0.02})
		var toasts := []
		game.built.emit("farm")   # a building ends in the same moment
		for i in 420:
			await _wait(1)
			if w._toast.modulate.a > 0.9 and (toasts.is_empty() or toasts[-1] != w._toast.text):
				toasts.append(w._toast.text)
		var t0 := Time.get_ticks_msec()
		while not sfx._waiting.is_empty() and Time.get_ticks_msec() - t0 < 3000:
			await _wait(1)
		var want: String = Lang.f("Training done: %s.", ", ".join([Lang.count(7, game.TROOP_NAME["Militia"]), Lang.count(5, game.TROOP_NAME["Slinger"])]))
		_ok(toasts.size() == 2 and toasts[1] == want, "%s: 12 troops end in one moment with a building: %s" % [w.name, toasts])
		_ok(sfx.starts.filter(func(e): return e[1] == "train").size() == 1, "%s: one sound for them (%s)" % [w.name, sfx.starts.map(func(e): return e[1])])
		if scene == CITY:
			w._show_toast(want)
			await _shot("city_trained")
	# time away: the welcome-back card says it, no message
	current_scene._toast.modulate.a = 0.0
	if current_scene._toast_tween:
		current_scene._toast_tween.kill()
	game.training = [{"type": "Militia", "left": 100.0}, {"type": "Militia", "left": 400.0}]
	game._play_away(300.0)
	await _wait(5)
	_ok(current_scene._later == "" and int(game.away_report["troops"].get("Militia", 0)) == 1, "time away: no message for what ended meanwhile")
	game.training[0]["left"] = 0.02
	await _wait(8)
	_ok(current_scene._toast.text == Lang.f("Training done: %s.", Lang.count(1, game.TROOP_NAME["Militia"])), "after it: only the one that ended now (%s)" % current_scene._toast.text)
	game.training = []
	for t in ["Militia", "Slinger", "Outrider"]:
		game.training.append({"type": t, "left": 0.02})
	await _wait(8)
	_ok(current_scene._later == Lang.f("Training done: %d [troop|troops].", 3), "three kinds: how many (%s)" % current_scene._later)
