extends SceneTree
## Long-press for details (not shipped), with real touches: a hold shows the right card and never presses the button,
## release closes it, a tap still presses, a drag still scrolls, the emulated mouse works too. Then opens every card
## of every screen and checks that it fits.
## [BIG=1] [SHOT_DIR=out] [WIDE=1 (headless: 20:9)] godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/hold_probe.gd
var out := OS.get_environment("SHOT_DIR")
var g: Node
var todo: Array = []
var wait := 5
var bad := 0
var n := 0
var presses := 0
var finger := Vector2.ZERO
var btn: BaseButton
var cards := 0


func _check(ok: bool, what: String) -> void:
	n += 1
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		bad += 1


func _do(a: Callable, w: int) -> void:
	todo.append([a, w])


func _hold_node() -> HoldCard:
	return HoldCard.current


func _pos(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func _touch(p: Vector2, down: bool, index: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = _pos(p)
	e.pressed = down
	Input.parse_input_event(e)


func _drag(p: Vector2, by: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = _pos(p)
	e.relative = by * root.get_final_transform().get_scale()
	e.velocity = e.relative * 30.0
	Input.parse_input_event(e)


func _mouse(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = _pos(p)
	e.global_position = e.position
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(e)


func _button(text: String, from: Node = null) -> BaseButton:
	for b in (from if from else root).find_children("*", "BaseButton", true, false):
		if b is Button and b.is_visible_in_tree() and Lang.en(b.text).begins_with(text):
			return b
	return null


func _card_text() -> String:
	var t := PackedStringArray()
	if _hold_node().card != null:
		for l in _hold_node().card.find_children("*", "Label", true, false):
			t.append(l.text)
	return " | ".join(t)


func _on_screen(c: Control) -> bool:
	return root.get_visible_rect().grow(1.0).encloses(c.get_global_rect())


## Holds a finger on what `find` returns: `want` must be on the card and the button must not fire.
func _hold(name: String, find: Callable, want: String, mouse := false) -> void:
	_do(func():   # with larger text it may be further down the panel
		var c: Control = find.call()
		var sc := c.get_parent() if c != null else null
		while sc != null and not sc is ScrollContainer:
			sc = sc.get_parent()
		if sc != null:
			(sc as ScrollContainer).ensure_control_visible(c), 3)
	_do(func():
		var c: Control = find.call()
		if c == null:
			_check(false, name + ": nothing to hold")
			return
		presses = 0
		btn = c as BaseButton
		if btn != null:
			btn.pressed.connect(_count)
		finger = c.get_global_rect().get_center()
		if mouse:
			_mouse(finger, true)
		else:
			_touch(finger, true), 6)
	_do(func(): _check(_hold_node().card == null, name + ": nothing yet after 0.2 s"), 10)
	_do(func():
		var t := _card_text()
		_check(want in t or t != "" and Lang.code != "en", "%s: card \"%s\"" % [name, t.left(150)])
		if _hold_node().card != null:
			_check(_on_screen(_hold_node().card), name + ": inside the screen")
		if out != "":
			root.get_texture().get_image().save_png("%s/hold_%s.png" % [out, name.replace(" ", "_").to_lower()])
		if mouse:
			_mouse(finger, false)
		else:
			_touch(finger, false), 4)
	_do(func():
		_check(_hold_node().card == null, name + ": gone on release")
		_check(presses == 0, name + ": the button did not fire")
		if is_instance_valid(btn) and btn != null and btn.pressed.is_connected(_count):
			btn.pressed.disconnect(_count), 2)


func _count() -> void:
	presses += 1
	print("  pressed: ", btn.text if is_instance_valid(btn) and btn is Button else "?", "  card ", _hold_node().card != null, "  held ", _hold_node()._t)


## Opens the card of everything on screen that has one.
func _all(screen: String) -> void:
	_do(func():
		var seen := 0
		var off := PackedStringArray()
		for c in root.find_children("*", "Control", true, false):
			if not c.is_visible_in_tree() or not HoldCard.has_details(c):
				continue
			var d := HoldCard.data_of(c)
			if d.is_empty():
				continue
			_hold_node().show_card(d, c.get_global_rect().get_center())
			seen += 1
			var s: Vector2 = _hold_node().card.get_combined_minimum_size()
			if s.y > root.get_visible_rect().size.y - 24.0 or not d.has("lines"):
				off.append("%s %s" % [d.get("title", "?"), s])
		_hold_node()._hide()
		cards += seen
		_check(seen > 0 and off.is_empty(), "%s: %d cards fit %s" % [screen, seen, ", ".join(off)]), 2)


func _setup() -> void:
	g = root.get_node("Game")
	if DisplayServer.get_name() == "headless":   # its window has no size of its own
		root.size = Vector2i(1600, 720 if OS.has_environment("WIDE") else 900)
	g._reset()
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.apply()
	g.tut = -1
	g.story_seen = ["1:awakening", "1:shrinewars"]   # no story card over the map
	g.day = 20
	g.clock = 500000.0
	for id in {"sanctum": 18, "barracks": 12, "stables": 9, "archeryrange": 9, "farm": 8, "academy": 6, "hospital": 5, "forge": 4, "warcamp": 12}:
		g.buildings[id] = {"sanctum": 18, "barracks": 12, "stables": 9, "archeryrange": 9, "farm": 8, "academy": 6, "hospital": 5, "forge": 4, "warcamp": 12}[id]
	g.faith_total = UnitDefs.STAGE_FAITH[3] + 100
	g.aspects = {1: 0}
	g.resources = {"grain": 90000, "timber": 90000, "stone": 90000, "ore": 9000, "faith": 1500}
	for t in UnitDefs.TROOP_ORDER:
		if int(UnitDefs.TROOPS[t]["tier"]) <= 4 and not UnitDefs.TROOPS[t].has("elite"):
			g.army[t] = 12
	g.wounded = {"Militia": 3}
	g.champs[g.champion]["lv"] = 14
	g.presets[0] = {"units": {"Knights": 10, "Militia": 5}, "hero": true}
	change_scene_to_file("res://scenes/world/WorldMap.tscn")


func _plan() -> void:
	_do(func(): print("canvas ", root.get_visible_rect(), " window ", root.size), 12)
	_hold("resource", func(): return current_scene._res_labels["grain"], "an hour")
	_hold("realm line", func(): return current_scene._army_label, "Stage")
	_all("world map")
	_do(func(): current_scene._open_site(current_scene.gen.site("home")), 8)
	_hold("train button", func(): return _button("Train 5", current_scene._panel), "Strong against")
	_hold("train button by mouse", func(): return _button("Train 1", current_scene._panel), "Militia", true)
	for c in ["cavalry", "archers", "siege", "special"]:
		_do(func():
			current_scene._train_class = c
			current_scene._open_site(current_scene.gen.site("home")), 4)
		_all("your city, " + c)
	_do(func():
		for s in current_scene.gen.sites:
			if s["kind"] == "lair" and g.site_state(s["id"])["alive"]:
				current_scene._open_site(s)
				break, 8)
	_hold("saved march", func(): return _button("March 1", current_scene._panel), "Knights")
	_hold("troop step", func(): return _button("+", current_scene._panel), "Attack")
	_all("attack")
	# a tap still presses
	_do(func():
		btn = _button("+", current_scene._panel)
		g.army["Militia"] = 400
		presses = 0
		btn.pressed.connect(_count)
		finger = btn.get_global_rect().get_center()
		_touch(finger, true), 4)
	_do(func(): _touch(finger, false), 3)
	_do(func():
		_check(presses == 1 and _hold_node().card == null, "a short tap presses the button (%d)" % presses)
		btn.pressed.disconnect(_count)
		current_scene._heroes_panel(), 8)
	_hold("champion", func(): return _button(g.champion, current_scene._panel), "Stars")
	_hold("second champion", func(): return _button("No second", current_scene._panel), "Second champion")
	_all("champions")
	_do(func(): current_scene._god_panel(), 8)
	_hold("god body", func(): return _button("Choose", current_scene._panel), "body")
	_all("god")
	_do(func(): current_scene._champion_panel(g.champion), 4)
	_all("champion")
	_do(func(): current_scene._champion_panel(g.champion, "talents"), 4)
	_all("talents")
	_do(func(): current_scene._powers_panel(), 8)
	_all("powers")
	_hold("power", func(): return _button("Cast", current_scene._panel), "Recharges in")
	_hold("aspect", func(): return _button(Divine.aspect(g.domain, 3, 0)["name"], current_scene._panel), "Aspect")
	_do(func(): current_scene._season_panel(), 8)
	_hold("banner", func(): return _button(g.BANNERS[1][2], current_scene._panel), "Keeper")
	_all("season")
	_do(func(): current_scene._rites_panel(), 4)
	_all("rites")
	_do(func(): current_scene._event_panel(), 4)
	_all("event")
	# a drag that starts on a button scrolls, and shows nothing
	_do(func():
		current_scene._panel_box.add_child(_tall())
		current_scene._panel_box.move_child(current_scene._panel_box.get_child(-1), 0), 4)
	_do(func():
		btn = _button("Claim", current_scene._panel)
		var sc: ScrollContainer = current_scene._panel.get_child(0)
		sc.scroll_vertical = 100000
		presses = 0, 3)
	_do(func():
		finger = root.get_visible_rect().size * Vector2(0.5, 0.6)
		var sc: ScrollContainer = current_scene._panel.get_child(0)
		sc.set_meta("from", sc.scroll_vertical)
		_touch(finger, true), 2)
	for k in 8:
		_do(func():
			finger += Vector2(0, 22)
			_drag(finger, Vector2(0, 22)), 1)
	_do(func(): pass, 14)
	_do(func():
		var sc: ScrollContainer = current_scene._panel.get_child(0)
		_check(sc.scroll_vertical < int(sc.get_meta("from")) - 60, "a drag scrolls the panel (%d -> %d)" % [int(sc.get_meta("from")), sc.scroll_vertical])
		_check(_hold_node().card == null, "a drag shows no card")
		_touch(finger, false), 3)
	# two fingers: no card
	_do(func():
		finger = current_scene._res_labels["ore"].get_global_rect().get_center()
		_touch(finger, true, 0)
		_touch(finger + Vector2(200, 300), true, 1), 18)
	_do(func():
		_check(_hold_node().card == null, "two fingers show no card")
		_touch(finger, false, 0)
		_touch(finger + Vector2(200, 300), false, 1), 3)
	# under an open menu nothing of the map answers
	_do(func(): current_scene._open_menu(), 5)
	_do(func(): _check(_hold_node().find(current_scene._res_labels["grain"].get_global_rect().get_center()) == null, "a menu covers what is under it"), 2)
	_do(func(): change_scene_to_file("res://scenes/city/City.tscn"), 14)
	_do(func(): current_scene._open("sanctum"), 8)
	_hold("upgrade button", func(): return _button("Upgrade", current_scene._panel), "Time")
	_hold("city status", func(): return current_scene._status, "Builders")
	_all("city")
	for b in ["farm", "walls", "academy", "hospital"]:
		_do(func(): current_scene._open(b), 4)
		_all("card " + b)
	_do(func(): change_scene_to_file("res://scenes/game/Battlefield.tscn"), 20)
	_hold("battle power", func(): return current_scene._cast_btn, "Recharge")
	_do(func(): current_scene._seed_bar.visible = true, 4)
	_all("battle")
	_do(func():
		for b in current_scene._seed_bar.get_children():
			if not _on_screen(b):
				_check(false, "troop button off the screen: " + b.text)
				break, 2)


## The troop card's words in every language, for every god: the kind is one whole text ("Elitarni łucznicy", 23 Dec 2026),
## a locked troop says why in one sentence.
func _troop_words() -> void:
	var det: Script = load("res://scripts/ui/details.gd")
	var was := [Lang.code, g.domain]
	var en := {}
	for l in Lang.NAMES:
		Lang.use(l)
		var bad_ones := PackedStringArray()
		var show := {}
		for dm in UnitDefs.DOMAIN_ORDER:
			g.domain = dm
			for t in g.TROOPS:
				var c: Dictionary = det.troop(t)
				var lock: String = c["lines"][2]
				show[c["sub"]] = true
				show[lock] = true
				if l == "en":
					en[dm + t] = [c["sub"], lock]
				elif c["sub"] == en[dm + t][0] or lock != "" and lock == en[dm + t][1]:
					bad_ones.append("%s: %s, %s" % [t, c["sub"], lock])
				for w in [c["sub"], lock, c["good"], c["bad"]]:
					if "%" in String(w).replace(" %", "%").replace("%)", ")").replace("% ", " ") or ": :" in w or ".." in w:
						bad_ones.append("%s: %s" % [t, w])
		_check(bad_ones.is_empty(), "troop cards in %s: %s" % [l, " | ".join(bad_ones if not bad_ones.is_empty() else PackedStringArray(show.keys()))])
	Lang.use(was[0])
	g.domain = was[1]


func _tall() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(10, 900)
	return c


func _process(_d: float) -> bool:
	if g == null:
		_setup()
		_troop_words()
		_plan()
	wait -= 1
	if wait > 0:
		return false
	if todo.is_empty():
		print("HOLD %s  %d checks, %d failed, %d cards opened" % ["PASS" if bad == 0 else "FAIL", n, bad, cards])
		quit()
		return false
	var t: Array = todo.pop_front()
	t[0].call()
	wait = t[1]
	return false
