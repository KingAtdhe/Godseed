extends SceneTree
## Every screen in another language (not shipped): pictures, and a list of what does not fit or has no translation.
## GODSEED_LANG=de [BIG=1] [WIDE=1] [SHOT_DIR=out [EACH=<part of a name>]] [xvfb-run -a] godot [--headless] --path . --resolution 1600x900 --fixed-fps 10 -s tests/probes/lang_shots.gd
## GODSEED_LANG=eo is the pseudo-language: every text we have is 40% longer and stands between ‹ ›; a text without
## them is not in the translation files ("UNKNOWN").
## DUMP=1 prints every text (to compare two versions in English).
## Looks at every visible text: wider than its control ("CUT"), outside the screen ("OFF").
var steps: Array = []
var wait := 3
var g: Node
var D: GDScript
var out := OS.get_environment("SHOT_DIR")
var bad := {}
var unknown := {}
var looked := 0
var known := RegEx.create_from_string("[A-Za-z]{3}")


func _add(n: String, a: Callable, w := 3) -> void:
	steps.append([a, w, n])


func _look(n: String) -> void:
	var view := root.get_visible_rect().grow(2.0)
	for c in root.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is Button) or c.text == "" or c.modulate.a < 0.05:
			continue
		looked += 1
		var shown: String = c.atr(c.text) if c.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else c.text
		if c is OptionButton:
			shown = c.atr(c.get_item_text(c.selected)) if c.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else c.get_item_text(c.selected)
		if OS.has_environment("DUMP"):
			print("TEXT %s %s @%d" % [n, shown.c_escape(), c.get_theme_font_size("font_size")])
		var r: Rect2 = c.get_global_rect()
		var scroll := false
		var p: Node = c.get_parent()
		while p != null:
			scroll = scroll or p is ScrollContainer
			p = p.get_parent()
		if not view.encloses(r) and not (scroll and r.position.x >= view.position.x and r.end.x <= view.end.x):
			_bad("OFF", n, shown, "%s" % r)
		# text over the bottom of the card or panel it sits in
		var box: Node = c.get_parent()
		while box != null and not (box is Button or box is PanelContainer or box is ScrollContainer):
			box = box.get_parent()
		if box is Button and c is Label and r.end.y > (box as Control).get_global_rect().end.y - 6.0:
			_bad("LOW", n, shown, "ends %d, the card %d" % [r.end.y, (box as Control).get_global_rect().end.y])
		var f: Font = c.get_theme_font("font")
		var fs: int = c.get_theme_font_size("font_size")
		var need := 0.0
		if c.autowrap_mode == TextServer.AUTOWRAP_OFF:
			for line in shown.split("\n"):
				need = maxf(need, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		else:   # the longest word must fit
			for word in shown.replace("\n", " ").split(" "):
				need = maxf(need, f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var room: float = c.size.x
		if c is Button:
			var sb: StyleBox = c.get_theme_stylebox("normal")
			room -= sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)
			if c.icon != null and c.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT:
				var iw := float(c.get_theme_constant("icon_max_width"))
				var ih: float = c.size.y - sb.get_margin(SIDE_TOP) - sb.get_margin(SIDE_BOTTOM)   # an expanded icon fills the height inside the margins
				var ew: float = ih * c.icon.get_width() / maxf(1.0, c.icon.get_height()) if c.expand_icon else minf(c.icon.get_width(), c.size.y)
				room -= (iw if iw > 0.0 else ew) + c.get_theme_constant("h_separation")
			if c is OptionButton:
				room -= 24.0
		if need > room + 3.0:
			_bad("CUT", n, shown, "needs %d, has %d (font %d)" % [need, room, fs])
		if Lang.code == Lang.PSEUDO:
			var rest := RegEx.create_from_string("‹[^‹›]*›").sub(shown, "", true)
			while rest.contains("‹") and rest != RegEx.create_from_string("‹[^‹›]*›").sub(rest, "", true):
				rest = RegEx.create_from_string("‹[^‹›]*›").sub(rest, "", true)
			if known.search(rest) != null and not unknown.has(shown):
				unknown[shown] = n
				print("UNKNOWN  %s: %s" % [n, shown.left(160).c_escape()])
		# letters the font has not
		for ch in shown:
			if ch.unicode_at(0) > 126 and not f.has_char(ch.unicode_at(0)) and not ThemeDB.fallback_font.has_char(ch.unicode_at(0)) and not unknown.has("glyph " + ch):
				unknown["glyph " + ch] = n
				print("GLYPH  %s: no letter for %s (%x)" % [n, ch, ch.unicode_at(0)])


func _bad(kind: String, n: String, t: String, why: String) -> void:
	var k := kind + t
	if not bad.has(k):
		bad[k] = true
		print("%s  %s: '%s' %s" % [kind, n, t.left(90).c_escape(), why])


func _w() -> Node:
	return current_scene


func _close() -> void:
	for c in root.find_children("*", "Control", true, false):
		if c.has_meta("backdrop") and is_instance_valid(c.get_meta("backdrop")):
			c.get_meta("backdrop").queue_free()
	if _w().has_method("_close_panel"):
		_w()._close_panel()


func _site(kind: String, day: int, hold := false, rival := true) -> void:
	_close()
	g.day = day
	for s in _w().gen.sites:
		if s["kind"] == kind and (kind != "city" or (s["team"] != 0) == rival):
			g.site_state(s["id"])["held"] = hold
			_w()._open_site(s)
			return


func _card(d: Dictionary) -> void:
	_close()
	HoldCard.current.show_card(d, Vector2(800, 120))


func _setup() -> void:
	g = root.get_node("Game")
	D = load("res://scripts/ui/details.gd")
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1600, 720 if OS.has_environment("WIDE") else 900)
	g._reset()
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.quality = "low"
	GameSettings.subtitles = true
	GameSettings.apply()
	print("language %s, canvas %s" % [Lang.code, root.get_visible_rect().size])
	_add("title", func(): change_scene_to_file("res://scenes/ui/Title.tscn"), 5)
	_add("title_settings", func(): UiKit.settings_modal(_w()), 5)
	_add("intro_fall", func(): change_scene_to_file("res://scenes/ui/Intro.tscn"), 25)
	_add("intro_cards", func(): _w()._to_cards(), 4)
	_add("intro_picked", func(): _w()._select("tide", false))
	_add("city_plant", func():
		g._reset()
		g.playing = true
		change_scene_to_file("res://scenes/city/City.tscn"), 12)
	_add("map", func():
		_realm()
		change_scene_to_file("res://scenes/world/WorldMap.tscn"), 14)
	_add("map_raid_subtitle", func():
		g.raid = {"lord": "lord0", "name": "Lord Hrafn", "level": 6, "army": g.raid_army(6, 1.2), "arrive": g.clock + 800.0}
		g.god_wounded = g.clock + 9000.0
		SfxBus.god("ember", "idle3"), 6)
	_add("city_panel", func():
		g.raid = {}
		g.god_wounded = 0.0
		_site("city", 20, false, false))
	for c in ["cavalry", "archers", "siege", "special"]:
		_add("city_panel_" + c, func():
			_w()._train_class = c
			_w()._open_site(_w().gen.site("home")))
	_add("pass", func(): _site("pass", 20))
	_add("pass_held", func(): _site("pass", 20, true))
	_add("lord", func(): _site("city", 45))
	_add("shrine_held", func(): _site("shrine", 20, true))
	_add("shrine", func(): _site("shrine", 20))
	_add("gate", func(): _site("gate", 45))
	_add("gate_early", func(): _site("gate", 20))
	_add("gate_held", func(): _site("gate", 45, true))
	_add("heart", func(): _site("heart", 45))
	_add("lair_tide", func(): _site("lair", 38))
	_add("ruin", func(): _site("ruin", 20))
	_add("behemoth", func(): _site("behemoth", 20))
	_add("node", func(): _site("node", 20))
	_add("send", func():
		_w()._send_hero = true
		_site("lair", 20)
		for b in _w()._panel.find_children("*", "Button", true, false):
			if Lang.en(b.text) == "Attack":
				b.pressed.emit()
				return)
	_add("march", func():
		if not g.marches.is_empty():
			_w()._open_march(int(g.marches[0]["id"])))
	_add("rites", func():
		_close()
		_w()._rites_panel())
	_add("event", func(): _w()._event_panel())
	_add("season_45", func():
		g.dominion = {"you": 9000.0, "r0": 12000.0, "r1": 4000.0, "r2": 2000.0}
		g.pantheon = [{"season": 1, "age": "plenty", "domain": "ember", "god": "Flameborn", "stage": 4, "rank": 2}]
		g.titles = ["Exalted of the Age of Plenty"]
		g.day = 45
		_w()._season_panel())
	_add("season_1", func():
		g.day = 1
		_w()._season_panel())
	_add("codex", func():
		for p in Lore.PAGES.keys().slice(0, 14):
			if not g.codex.has(p): g.codex.append(p)
		_w()._codex_panel(""))
	_add("codex_page", func(): _w()._codex_panel("maker"))
	_add("heroes", func():
		g.day = 20
		_w()._heroes_panel())
	_add("champion", func(): _w()._champion_panel("Kael"))
	_add("talents", func(): _w()._champion_panel("Kael", "talents"))
	_add("powers", func():
		g.ranks = {"meteorbrand": 3}
		_w()._powers_panel())
	_add("rebirth", func(): _w()._rebirth_modal(1, "Forgeheart", _w()._powers_panel))
	_add("mail", func():
		_close()
		g.send_mail(Lang.k("Event rewards"), Lang.k("You reached these rewards in the last event and did not claim them."), {"sigils": 1, "h1": 1})
		g._defence_mail({"won": false, "lord": "Lady Vesna", "lost": {"Militia": 4}})
		g._lost("shrine3", "The Thornbound")
		g._lost("pass1_0", Season.HORDE)
		_w()._mail_panel())
	for i in 3:
		_add("mail_%d" % i, func(): _w()._mail_panel(int(g.mail[i]["id"])))
	_add("menu", func():
		_close()
		_w()._open_menu())
	_add("settings", func():
		_close()
		UiKit.settings_modal(_w()._modal_parent))
	_add("stage_up", func():
		_close()
		_w()._on_stage_up(3))
	_add("story_tide", func():
		_close()
		g.day = 40
		g.story_seen.erase("1:tide")
		_w()._story_t = 0.0, 6)
	_add("defence_report", func():
		_close()
		g.defence_result = {"won": false, "lord": "Lord Hrafn", "lost": {"Militia": 12, "Knights": 1}, "plunder": {"grain": 900, "ore": 20}, "faith_lost": 1200}
		_w()._defence_report())
	_add("results", func():
		_close()
		g._end_season()
		_w()._results_shown = false
		_w()._season_results())
	_add("champion_joins", func():
		_close()
		g.season_result = {}
		_w()._champion_joins())
	_add("first_faith", func():
		_close()
		_w()._first_faith())
	_add("realm_yours", func():
		_close()
		_w()._realm_is_yours(), 6)
	_add("return_gift", func():
		_close()
		g.return_gift = {"h1": 3, "h8": 1, "ichor": 50, "grain": 3000}
		_w()._return_gift_modal())
	_add("away", func():
		_close()
		_w()._away_panel({"secs": 300000, "resources": {"grain": 500, "sigils": 1}, "troops": {"Militia": 5}, "waiting": {"timber": 40}}))
	_add("speedup", func():
		_close()
		g.training = [{"type": "Militia", "left": 900.0}]
		load("res://scripts/ui/speedup_modal.gd").open(_w()._hud, "training", "Training"))
	_add("notify", func():
		_close()
		Notify.offer(_w()._modal_parent))
	for c in [["troop", func(): return D.troop("Veil")], ["treant", func(): return D.troop("Rootbreaker")], ["siege", func(): return D.troop("Trebuchet")],
			["walls", func(): return D.walls("gate", 14)], ["god", func(): return D.god_body("Kilnwalker")], ["domain", func(): return D.domain("umbra")],
			["champ", func(): return D.champion("Kael")], ["champ2", func(): return D.champion("Aldric")], ["grain", func(): return D.resource("grain")],
			["faith", func(): return D.resource("faith")], ["ichor", func(): return D.ichor()], ["realm", func(): return D.realm()], ["city", func(): return D.city()],
			["power", func(): return D.power("cataclysm")], ["aspect", func(): return D.aspect(3, 0)], ["talent", func(): return D.talent("Kael", "vanguard")],
			["gear", func(): return D.gear("Kael", "weapon")], ["preset", func(): return D.preset(0)], ["preset2", func(): return D.preset(1)],
			["banner", func(): return D.banner(g.BANNERS[2])], ["research", func(): return D.research("drill")],
			["horde", func():
				g.raid = {"lord": "hollow", "name": Season.HORDE, "level": 10, "army": {"Husk": 40}, "arrive": g.clock + 900.0}
				return D.raid()]]:
		_add("card_" + c[0], func(): _card(c[1].call()))
	_add("city", func():
		HoldCard.current._hide()
		g.raid = {}
		g.training = []
		g.build_queue = [{"id": "farm", "to": 9, "left": 4000.0, "total": 5000.0}]
		g.research_job = {"id": "harvest", "to": 2, "left": 4000.0, "total": 5000.0}
		change_scene_to_file("res://scenes/city/City.tscn"), 14)
	for b in Buildings.DEFS:
		_add("b_" + b, func(): _w()._open(b), 2)
	_add("battle_test", func():
		g.pending_battle = {}
		change_scene_to_file("res://scenes/game/Battlefield.tscn"), 14)
	_add("battle_seed", func(): if _w()._seed_bar != null: _w()._seed_bar.visible = true)
	_add("battle_defence", func():
		g.raid = {"lord": "lord0", "name": "Lord Hrafn", "level": 6, "army": g.raid_army(6, 1.2), "arrive": g.clock}
		g.start_defence()
		change_scene_to_file("res://scenes/game/Battlefield.tscn"), 14)
	_add("battle_card", func(): HoldCard.current.show_card(_w()._power_card(), Vector2(800, 700)))
	_add("battle_orders", func(): HoldCard.current.show_card(_w()._selection_card(), Vector2(800, 700)))


func _realm() -> void:
	g._reset()
	g.playing = true
	g.tut = -1
	g.day = 20
	g.clock = 500000.0
	g.buildings.merge({"sanctum": 20, "warcamp": 12, "hospital": 8, "siegeworkshop": 6, "academy": 9, "barracks": 12, "stables": 9, "archeryrange": 9, "farm": 8, "forge": 4}, true)
	g.faith_total = 500000
	g.god_body = "Kilnwalker"
	g.aspects = {1: 0}
	g.resources = {"grain": 90000, "timber": 90000, "stone": 90000, "ore": 9000, "faith": 1500}
	g.army.merge({"Militia": 30, "Knights": 60, "Templars": 45, "Longbows": 80, "Trebuchet": 6, "Outrider": 20, "Slinger": 20, "Spearmen": 20}, true)
	g.wounded = {"Militia": 3}
	g.sigils = 60
	g.champs[g.champion]["lv"] = 14
	g.presets[0] = {"units": {"Knights": 10, "Militia": 5}, "hero": true}
	for p in ["awakening", "shrinewars", "tide", "ascension"]:
		g.story_seen.append("1:" + p)


func _process(_d: float) -> bool:
	if g == null:
		_setup()
	wait -= 1
	if wait > 0:
		return false
	if not steps.is_empty() and steps[0].size() == 4:
		var n: String = steps.pop_front()[2]
		_look(n)
		if out != "" and (OS.get_environment("EACH") == "" or n.contains(OS.get_environment("EACH"))):
			root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, Lang.code, n], 0.85)
	if steps.is_empty():
		print("LANG %s: %d texts looked at, %d do not fit, %d unknown" % [Lang.code, looked, bad.size(), unknown.size()])
		GameSettings.big_text = false
		quit()
		return false
	steps[0][0].call()
	wait = steps[0][1]
	steps[0].append(true)
	return false
