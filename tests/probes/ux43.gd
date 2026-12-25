extends SceneTree
## Interface round 43 (not shipped, 22 Dec 2026): ways in and ways out, with real taps. Every building of the city opens
## its card under a finger (the wall ring too, and it says so with a plaque, and grows and tells when raised); every button of
## the world's column answers; every panel closes with its X and with Android back; the speed-up card, the title's Settings
## and "a new realm?" close with back before anything under them; back leaves a battle that is over. Toasts keep their
## words inside their frame, are wider than tall and lie on no button; a mission card's chapter title ends before the X; the
## Academy fits without scrolling. SIZE=1280x720 (headless too), BIG=1, GODSEED_LANG. Prints UX43 PASS or UX43 FAIL.
## GODSEED_LANG=de BIG=1 SIZE=1600x720 godot --headless --path . --fixed-fps 30 -s tests/probes/ux43.gd
var game: Node
var fails := 0
var checks := 0
var out := OS.get_environment("SHOT_DIR")
const WORLD := "res://scenes/world/WorldMap.tscn"
const CITY := "res://scenes/city/City.tscn"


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
	await _wait(3)
	if out != "":
		root.get_texture().get_image().save_png("%s/ux43_%s_%s_%dx%d%s.png" % [out, n, Lang.code, root.size.x, root.size.y,
				"_big" if GameSettings.big_text else ""])


func _touch(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = root.get_final_transform() * p
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(2)


func _tap(c: Control) -> void:
	await _touch(c.get_global_rect().get_center())
	await _wait(2)


func _back() -> void:
	current_scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(3)


func _cards() -> int:
	return get_nodes_in_group(UiKit.CARDS).filter(func(n): return not n.is_queued_for_deletion() and n.is_visible_in_tree()).size()


func _button(n: Node, text: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.is_queued_for_deletion() and Lang.en(b.text).begins_with(text):
			return b
	return null


func _go(path: String) -> void:
	change_scene_to_file(path)
	await _wait(45)


## The toast on screen: its words inside its frame, wider than tall, on the screen, on no button.
func _toast(what: String) -> void:
	await _wait(3)
	var t: Label = current_scene._toast
	var r := t.get_global_rect()
	var sb := t.get_theme_stylebox("normal")
	var font := t.get_theme_font("font")
	var words := font.get_multiline_string_size(t.atr(t.text), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - sb.get_minimum_size().x, t.get_theme_font_size("font_size"))
	var lines := t.get_line_count()
	# the plaque's ends grow with its height: the words must stand clear of them
	var ends := 0.0
	if sb is PlateBox and (sb as PlateBox).tex != null:
		ends = (sb as PlateBox).cap * r.size.y / (sb as PlateBox).tex.get_height() * 0.55
	var ok := t.modulate.a > 0.5 and words.y + sb.get_minimum_size().y <= r.size.y + 1.0 and sb.get_margin(SIDE_LEFT) >= ends \
			and (lines == 1 or r.size.y < r.size.x * 0.8) and root.get_visible_rect().encloses(r)
	var on := ""
	for b in current_scene.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and _cards() == 0 and r.intersection(b.get_global_rect()).get_area() > 40.0:
			on = b.text
	_ok(ok and on == "", "%s: %d lines, %d x %d, margin %d for ends of %d%s" % [what, lines, r.size.x, r.size.y, sb.get_margin(SIDE_LEFT), ends, " ON " + on if on != "" else ""])


func _run() -> void:
	await _wait(2)
	if OS.has_environment("SIZE"):
		root.size = Vector2i(int(OS.get_environment("SIZE").get_slice("x", 0)), int(OS.get_environment("SIZE").get_slice("x", 1)))
	game = root.get_node("Game")
	game._reset()
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.quality = "low"
	GameSettings.apply()
	print("%s, canvas %s" % [Lang.code, root.get_visible_rect().size])

	# ---- the title: back closes Settings, not the game
	await _go("res://scenes/ui/Title.tscn")
	UiKit.settings_modal(current_scene)
	await _wait(3)
	await _back()
	_ok(_cards() == 0 and current_scene.name == "Title", "title: Android back closes Settings and stays")

	# ---- the city: every building under a finger
	game.tut = -1
	game.playing = true
	game.set_domain("ember")
	game.day = 20
	game.clock = 20 * 86400.0
	game.faith_total = 130000
	game.buildings.merge({"sanctum": 20, "academy": 9, "walls": 5, "barracks": 12, "farm": 8, "forge": 4}, true)
	game.resources = {"grain": 900000, "timber": 900000, "stone": 900000, "ore": 90000, "faith": 5000}
	game.ichor = 900
	for ph in ["awakening", "shrinewars", "tide", "ascension"]:
		game.story_seen.append("1:" + ph)
	game.missions = Missions.fresh()
	Missions.tick(game)
	await _go(CITY)
	var c = current_scene
	for id in Buildings.DEFS:
		if Buildings.DEFS[id].has("domain") and Buildings.DEFS[id]["domain"] != game.domain:
			continue
		var at: Vector2 = Vector2(0, c.WALL_R) if id == "walls" else (c.plots[id]["pos"] if c.plots.has(id) else Vector2.INF)
		if at == Vector2.INF:
			_ok(false, "%s has no place in the city" % id)
			continue
		c.cam.look_at_point(Vector3(at.x, 0, at.y))
		await _wait(3)
		if c.plots.has(id):
			c.plots[id]["bubble"].visible = false   # (a full bubble collects first)
		await _touch(c.cam.unproject_position(Vector3(at.x, 0, at.y)))
		await _wait(3)
		var x: Control = c._panel_box.find_child("X", true, false)
		var got: String = c._panel_id
		if x:
			await _tap(x)
		_ok(got == id and x != null and not c._panel.visible, "city: a tap on %s opens its card, its X closes it (%s)" % [id, got])
	var names: Array = c._walls_name()
	_ok(Lang.en(names[1]).begins_with("Walls"), "city: the wall ring has a plaque (%s)" % names[1])

	# ---- the walls are raised: they grow, a toast says so, the open card follows
	c._open("walls")
	game.buildings["walls"] = 6
	game.built.emit("walls")
	await _wait(3)
	var head := c._panel_box.find_children("*", "Label", true, false)[0] as Label
	_ok(c._toast.modulate.a > 0.5 and c._toast.text.contains("6") and head.text.contains("6"), "city: walls raised to 6: the toast (%s) and the card (%s) say so" % [c._toast.text, head.text])

	# ---- the speed-up card over a building's card: back closes it alone
	game.build_queue = [{"id": "farm", "to": 9, "left": 5000.0, "total": 9000.0}]
	c._open("farm")
	await _wait(3)
	await _tap(_button(c._panel_box, "Speed up"))
	_ok(_cards() == 1, "city: Speed up opens its card")
	await _back()
	_ok(_cards() == 0 and c._panel.visible and current_scene == c, "city: back closes the speed-up card, the building's card stays")
	await _back()
	_ok(not c._panel.visible and current_scene == c, "city: back again closes the building's card")

	# ---- the Academy without scrolling, with a research running (the tallest)
	game.research_job = {"id": "harvest", "to": 2, "left": 4000.0, "total": 5000.0}
	c._open("academy")
	await _wait(16)
	var sc := c._panel.get_child(0) as ScrollContainer
	_ok(sc.get_child(0).get_combined_minimum_size().y <= sc.size.y + 1.0, "the Academy fits: %d of %d" % [sc.get_child(0).get_combined_minimum_size().y, sc.size.y])
	await _shot("academy")
	var long: String = Lang.f("Mission done: %s", Missions.reward_text(Missions.chapter_reward(4)))
	c._show_toast(long)
	await _toast("city, a card open, a chapter's reward")
	c._close()
	c._show_toast(long)
	await _toast("city, nothing open, a chapter's reward")

	# ---- the chapter's title on the mission card
	var mc: GDScript = load("res://scripts/ui/mission_card.gd")
	for ch in Missions.CHAPTERS.size():
		for d in Missions.CHAIN:
			if int(d["ch"]) == ch:
				game.missions["id"] = d["id"]
				break
		var box: VBoxContainer = mc.open(c)
		await _wait(3)
		var h := box.find_child("Head", true, false) as Label
		var hx: Control = h.get_parent().get_node("X")
		var ends := h.get_global_rect().position.x + h.get_theme_stylebox("normal").get_margin(SIDE_LEFT) + \
				h.get_theme_font("font").get_string_size(h.atr(h.text), HORIZONTAL_ALIGNMENT_LEFT, -1, h.get_theme_font_size("font_size")).x
		var num := h.get_parent().find_child("Chapter", true, false) as Label
		_ok(ends < hx.get_global_rect().position.x - 20.0 and num != null and box.get_parent().size.x <= mc.WIDTH + 1.0,
				"chapter %d: '%s' ends at %d, the X stands at %d, the card is %d wide" % [ch + 1, h.text, ends, hx.get_global_rect().position.x, box.get_parent().size.x])
		if ch == 0:
			c._show_toast(long)
			await _toast("city, the mission card open, a chapter's reward")
			await _shot("mission")
		await _back()

	# ---- the world map: every button of the column, every panel's X and back
	game.missions = Missions.fresh()
	Missions.tick(game)
	game.training = [{"type": "Militia", "left": 900.0}]
	await _go(WORLD)
	var w = current_scene
	w._story_t = 1e9
	var nav: Array = (w._rites_btn as Button).get_parent().get_children().filter(func(x): return x.visible) + [w._missions_btn]
	for b in nav:
		var t := Lang.en(b.text) if b.text != "" else String(b.name)
		var cam0: Vector3 = w.cam.global_position
		await _tap(b)
		await _wait(8)
		var opened: bool = w._panel.visible or _cards() > 0
		_ok(opened or w.cam.global_position.distance_to(cam0) > 0.5 or t.begins_with("My city"), "world: %s answers" % t)
		if w._panel.visible:
			var x: Control = w._panel_box.find_child("X", true, false)
			if x:
				await _tap(x)
			_ok(x != null and not w._panel.visible, "world: the X closes %s" % t)
			await _tap(b)
		if opened:
			await _back()
			_ok(not w._panel.visible and _cards() == 0, "world: back closes %s" % t)
		w.cam.look_at_point(Vector3(w.gen.site("home")["pos"].x, 0, w.gen.site("home")["pos"].y))
		await _wait(3)
	for kind in ["lair", "node", "pass", "shrine", "ruin", "behemoth", "gate", "heart", "city"]:
		for s in w.gen.sites:
			if s["kind"] == kind:
				w._open_site(s)
				await _wait(2)
				var x: Control = w._panel_box.find_child("X", true, false)
				_ok(w._panel.visible and x != null, "world: the panel of a %s has its X" % kind)
				await _back()
				_ok(not w._panel.visible, "world: back closes the panel of a %s" % kind)
				break
	w._open_site(w.gen.site("home"))
	await _wait(3)
	await _tap(_button(w._panel_box, "Speed up"))
	_ok(_cards() == 1, "world: Speed up (training) opens its card")
	await _back()
	_ok(_cards() == 0 and w._panel.visible, "world: back closes the speed-up card, the city's panel stays")
	w._show_toast(long)
	await _toast("world, a panel open, a chapter's reward")
	await _shot("toast_panel")
	w._close_panel()
	w._show_toast(long)
	await _toast("world, nothing open, a chapter's reward")
	mc.open(w)
	w._show_toast(long)
	await _toast("world, the mission card open, a chapter's reward")
	await _back()

	# ---- a battle that is over: back goes home
	await _go("res://scenes/game/Battlefield.tscn")
	await _back()
	_ok(current_scene.name == "Battlefield", "battle: back does not run away from a fight")
	current_scene._end(true)
	await _wait(5)
	await _back()
	await _wait(20)
	_ok(current_scene.scene_file_path == WORLD, "battle over: back returns to the map")
	print("UX43 %s (%d checks, %d failed)" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails else 0)
