extends SceneTree
## Interface round 39 (not shipped, 22 Dec 2026): the five things QA saw, on screen and measured. The Champions list and
## the full-army attack panel (do they scroll, and is the Send button on screen without scrolling), the line about
## relieving your own siege (at most 2 lines), a Codex toast just before a panel opens (off the panel's header), the
## Mail list with a tiding (its title in the same font as the other letters), big numbers with separators (a vow at
## 123456 of 220000, a tiding's cost). BIG=1 for larger text, GODSEED_LANG=de. Prints UX39 PASS or UX39 FAIL.
## SHOT_DIR=out BIG=1 xvfb-run -a godot --path . --resolution 1600x720 --fixed-fps 30 -s tests/probes/ux39_shots.gd
var out := OS.get_environment("SHOT_DIR")
var f := 0
var game: Node
var fails := 0
var tag := ""
var tid: Dictionary


func _shot(n: String) -> void:
	if out != "":
		root.get_texture().get_image().save_png(out + "/ux39_%s_%s%s.png" % [n, Lang.code, tag])
	print("shot ", n, _scroll_note())


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _scroll() -> ScrollContainer:
	var p = current_scene.get("_panel")
	if p is Control and p.is_visible_in_tree():
		for c in p.get_children():
			if c is ScrollContainer and c.get_child_count() > 0:
				return c
	return null


func _scroll_note() -> String:
	var c := _scroll()
	if c == null:
		return ""
	var need: float = c.get_child(0).get_combined_minimum_size().y
	return "  scroll need=%d room=%d%s" % [need, c.size.y, " SCROLLS" if need > c.size.y + 1.0 else " fits"]


func _fits() -> bool:
	var c := _scroll()
	return c == null or c.get_child(0).get_combined_minimum_size().y <= c.size.y + 1.0


## A visible button whose English text begins with `text`, fully inside the scroll's window (seen without scrolling).
func _seen(text: String) -> bool:
	var b := _find(root, func(n): return n is Button and Lang.en((n as Button).text).begins_with(text))
	if b == null:
		return false
	var c := _scroll()
	var r: Rect2 = (b as Control).get_global_rect()
	var vp := root.get_visible_rect()
	var inside := r.position.y >= 0.0 and r.end.y <= vp.size.y
	if c:
		var w: Rect2 = c.get_global_rect()
		inside = inside and r.position.y >= w.position.y - 1.0 and r.end.y <= w.end.y + 1.0
	return inside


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


func _all(n: Node, pred: Callable, acc: Array) -> Array:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return acc
	if pred.call(n):
		acc.append(n)
	for c in n.get_children():
		_all(c, pred, acc)
	return acc


func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		1:
			game = root.get_node("Game")
			if DisplayServer.get_name() == "headless":   # (no window: a square 1920 x 1920, whose toasts wrap otherwise)
				root.size = Vector2i(1600, 900)
			game._reset()
			GameSettings.big_text = OS.get_environment("BIG") != ""
			GameSettings.apply()
			tag = ("_big" if GameSettings.big_text else "") + "_%dx%d" % [root.size.x, root.size.y]
			for fnt in [ThemeDB.fallback_font, UiKit.display_font()]:
				_ok(fnt.has_char(0xA0), "the no-break space of French and Polish numbers is in %s" % fnt)
			game.tut = -1
			game.set_domain("verdant")
			game.faith_total = 900000
			game.playing = true
			game.day = 47
			game.clock = 47 * 86400.0
			game.buildings["sanctum"] = 20
			game.buildings["barracks"] = 12
			game.resources = {"grain": 900000, "timber": 900000, "stone": 500000, "ore": 90000, "faith": 50000}
			game.sigils = 99999
			for id in UnitDefs.CHAMPIONS:
				game.recruit(id)
			for ph in ["awakening", "shrinewars", "tide", "ascension"]:
				game.story_seen.append("1:" + ph)
			change_scene_to_file("res://scenes/world/WorldMap.tscn")
		40:
			current_scene._heroes_panel()
		52:
			_shot("champions")
			_ok(_fits(), "the Champions list fits without scrolling (%d champions)%s" % [game.champs.size(), _scroll_note()])
			game.faith_total = 0   # stage 0: the five gods to choose from too
			current_scene._heroes_panel()
		58:
			_shot("champions_stage0")
			_ok(_fits(), "the Champions list at stage 0 (five gods to choose) fits%s" % _scroll_note())
			game.faith_total = 900000
			for t in game.TROOPS:   # every kind of troop at home: the longest attack panel
				game.army[t] = 25 if not UnitDefs.TROOPS[t].has("elite") or UnitDefs.TROOPS[t]["elite"] == "verdant" else 0
			for s in current_scene.gen.sites:
				if s["kind"] == "ruin" and game.site_state(s["id"])["alive"]:
					current_scene._open_site(s)
					break
		64:
			_shot("full_army")
			for b in ["Attack", "Clear", "March 1"]:
				_ok(_seen(b), "the full-army attack: %s seen without scrolling%s" % [b, _scroll_note()])
			current_scene._close_panel()
			game.site_state("gate0")["held"] = true
			for k in 6:
				for pid in ["pass1_%d" % k, "pass2_%d" % k]:
					game.site_state(pid)["held"] = true
					current_scene.gen.set_pass_open(pid, true)
			Saga.tick(game, Saga.TICK)
			game.saga["siege"] = {"site": "gate0", "r": 0, "ends": int(game.clock) + 5 * 3600, "last": false}
			current_scene._open_site(current_scene.gen.site("gate0"))
		76:
			_shot("relief")
			var l: Label = _find(current_scene, func(n): return n is Label and Lang.en(n.text).begins_with("Your own walls"))
			_ok(l != null and l.get_line_count() <= 2, "the relief line takes %d lines" % (l.get_line_count() if l else -1))
			current_scene._close_panel()
		80:
			for id in Lore.PAGES:   # a new page: its toast, and a panel opens at once
				if not game.codex.has(id):
					game.unlock_lore(id)
					break
		82:
			current_scene._season_panel()
		90:
			_shot("codex_toast")
			var t: Label = current_scene._toast
			var head: Control = current_scene._panel_box.get_child(0)
			var tr: Rect2 = t.get_global_rect()
			var hr: Rect2 = head.get_global_rect()
			var pr: Rect2 = current_scene._panel.get_global_rect()
			_ok(t.modulate.a > 0.5 and not tr.intersects(hr) and not tr.intersects(Rect2(pr.position, Vector2(pr.size.x, 140.0))),
					"the toast %s is off the panel's header %s" % [tr, hr])
			current_scene._close_panel()
			tid = Tidings.send(game, "tournament")
			for i in 6:
				game.send_mail("A letter %d" % i, "Filler.")
			current_scene._mail_panel()
		100:
			_shot("mail")
			var rows := _all(current_scene._panel_box, func(n): return n is Button and Lang.en(n.text).begins_with("Day "), [])
			var fonts := {}
			for b in rows:
				var fnt: Font = (b as Button).get_theme_font("font")
				fonts[fnt.base_font.resource_path if fnt is FontVariation else (fnt.resource_path if fnt.resource_path != "" else "body")] = true
			_ok(rows.size() >= 7 and fonts.size() == 1, "%d Mail rows in %d font(s)" % [rows.size(), fonts.size()])
			current_scene._close_panel()
			game.saga["vows"] = []
			game.saga["vow_n"] = {"verdant_gather": 123456, "verdant_heal": 1500}
			game.titles = []
			current_scene._season_panel()
		112:
			_shot("vows")
			var l: Label = _find(current_scene._panel_box, func(n): return n is Label and n.text.contains("123"))
			var want := {"en": "123,456", "de": "123.456", "fr": "123" + char(0xA0) + "456", "es": "123.456", "it": "123.456", "pt_BR": "123.456", "pl": "123" + char(0xA0) + "456"}
			_ok(l != null and l.text.contains(want.get(Lang.code, "123,456")) and l.text.contains(want.get(Lang.code, "220,000").replace("123", "220").replace("456", "000")),
					"the vow reads %s" % (l.text.replace("\n", " / ").left(140) if l else "(none)"))
			print("UX39 PASS" if fails == 0 else "UX39 FAIL (%d)" % fails)
			quit(1 if fails else 0)
			return true
	return false
