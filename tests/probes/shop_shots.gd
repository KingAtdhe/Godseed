extends SceneTree
## The shop, one picture a tab (not shipped).  ONLY=offers,ichor,looks,cloth,pass,age,map,city,menu,spend  OWN=1 with things bought  GODSEED_LANG=de  BIG=1
##   SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x720 --fixed-fps 10 -s tests/probes/shop_shots.gd
var g: Node
var st: Node
var out := OS.get_environment("SHOT_DIR")
var tag := OS.get_environment("TAG")


func _initialize() -> void:
	_run.call_deferred()


func _f(n: int) -> void:
	for i in n:
		await process_frame


## Buttons and lines too wide for their place, cut lines, cards past the screen.
func _check(n: String) -> void:
	var view := root.get_visible_rect().grow(1.0)
	for c in root.find_children("*", "Control", true, false):
		if not (c is Label or c is Button) or not c.is_visible_in_tree() or not _in_shop(c):
			continue
		var r: Rect2 = c.get_global_rect()
		var text: String = c.atr(c.text)
		if c is Button and text != "":
			var f: Font = c.get_theme_font("font")
			var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x + (40.0 if c.icon else 0.0)
			if w > r.size.x - 24.0:
				print("TIGHT %s: button '%s' %d in %d" % [n, text, w, r.size.x])
		if c is Label and c.autowrap_mode == TextServer.AUTOWRAP_OFF and not c.clip_text:
			var p: Control = c.get_parent()
			while p and not (p is PanelContainer or p is Button or p.name == "Card"):
				p = p.get_parent() as Control
			if p and r.size.x > p.size.x + 1.0:
				print("WIDE %s: '%s' %d in %d" % [n, text, r.size.x, p.size.x])
		if c is Label and c.get_visible_line_count() < c.get_line_count():
			print("CUT %s: '%s'" % [n, text])
	var card = root.find_child("Card", true, false)
	if card and not view.encloses(card.get_global_rect()):
		print("OFF %s: card %s in %s" % [n, card.get_global_rect(), view])
	var back = root.find_child("Shop", true, false)
	if back and back.has_meta("scroll"):
		var sc: ScrollContainer = back.get_meta("scroll")
		var need: Vector2 = sc.get_child(0).get_combined_minimum_size()
		print("%-8s need %s of %s" % [n, need, sc.size])


func _in_shop(c: Node) -> bool:
	while c:
		if c.name == "Shop":
			return true
		c = c.get_parent()
	return false


func _shot(n: String, frames := 5) -> void:
	await _f(frames)
	_check(n)
	if out != "":
		root.get_texture().get_image().save_png("%s/%s%s.png" % [out, tag, n])


func _close() -> void:
	for n in get_nodes_in_group(UiKit.CARDS):
		if is_instance_valid(n):
			n.free()


func _run() -> void:
	await _f(2)
	g = root.get_node("Game")
	st = root.get_node("Store")
	var only := OS.get_environment("ONLY").split(",", false)
	var want := func(n): return only.is_empty() or only.has(n)
	g._reset()
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.quality = "high"
	GameSettings.reduce_motion = true
	GameSettings.apply()
	g.tut = -1
	if OS.get_environment("DOMAIN") != "":
		g.set_domain(OS.get_environment("DOMAIN"))
	g.day = 20
	g.clock = 500000
	g.faith_total = 61000
	g.ichor = 800
	g.god_body = UnitDefs.DOMAINS[g.domain]["bodies"][0]
	g.pass_points = 740
	g.pass_got = ["f1", "f2", "f3"]
	g.story_seen = ["1:awakening", "1:expansion", "1:shrinewars"]
	st.adult = -1
	st.owned = []
	st.wears = {}
	st.season_pass = {}
	st.tithe = {"from": 0.0, "days": 0, "paid": 0}
	st.trail_on = ""
	if OS.get_environment("OWN") != "":
		st.owned = ["look:ember", "look:" + g.domain, "banner:rose", "trail:petals", "starter_pact", "banner:founder", "banner:pilgrim"]
		st.wears = {g.domain: true}
		st.season_pass = {"token": "test"}
		st.tithe = {"from": Time.get_unix_time_from_system() - 86400.0 * 3, "days": 30, "paid": 4}
		st.trail_on = "petals"
		g.banner = "rose"
	Skins.on = st.wears
	change_scene_to_file("res://scenes/city/City.tscn" if OS.get_environment("CITY") != "" else "res://scenes/world/WorldMap.tscn")
	await _f(12)
	var w := current_scene
	if want.call("map"):
		await _shot("map")
	if want.call("menu"):
		w._open_menu()
		await _shot("menu")
		_close()
	if want.call("age"):
		w.open_shop()
		await _shot("age")
		_close()
	st.adult = 1
	for t in ["offers", "ichor", "looks", "cloth", "pass"]:
		if want.call(t):
			load("res://scripts/ui/shop_screen.gd").open(w, t)
			await _shot(t)
			_close()
	if want.call("spend"):
		load("res://scripts/ui/shop_screen.gd").open(w, "cloth")
		await _f(2)
		var b = root.find_child("Buy_banner_obsidian", true, false)
		if b:
			b.pressed.emit()
		await _shot("spend")
		_close()
	if only.has("trail"):
		var units := {}
		for t in ["Spearmen", "Knights"]:
			g.army[t] = 5
			units[t] = 5
		var far: Dictionary
		for s in w.gen.sites:
			var d: float = Vector2(s["pos"]).distance_to(w.gen.site("home")["pos"])
			if s["kind"] in ["node", "lair", "ruin"] and d > 30.0 and d < 90.0 and w.gen.find_path(w.gen.site("home")["pos"], s["pos"]).size() > 1:
				far = s
		var road = w.gen.find_path(w.gen.site("home")["pos"], far["pos"])
		for id in Trails.DEFS:
			st.owned.append("trail:" + id)
			st.set_trail(id)
			g.marches.clear()
			g.hero_home = true
			for t in units:
				g.army[t] = 5
			g.send_march("attack", far["id"], units, true, road)
			for i in 34:
				var p: Vector2 = g.march_pos(g.marches[0]) if not g.marches.is_empty() else Vector2.ZERO
				w.cam.distance = 26.0
				w.cam._zoom_target = 26.0
				w.cam.look_at_point(Vector3(p.x, 0, p.y))
				await _f(1)
			await _shot("trail_" + id, 1)
	if only.has("god"):
		await _f(40)
		var where: Vector3 = w._god_root.global_position + Vector3(0, 1.0, 13.0)
		w.cam._zoom_target = 30.0
		w.cam.distance = 30.0
		w.cam.look_at_point(where)
		await _shot("god", 12)
	if only.has("battle"):
		g.pending_battle = {"march_id": -5, "camp": "outer_camp0", "level": 6, "biome": "grass", "site_kind": "lair", "name": "Hollow lair Lv 6", "tier": 1,
				"player": {"Spearmen": 20, "Bowmen": 12}, "hero": true, "enemy": g.garrison(6, "lair"), "champion": g.champion,
				"foe_mods": g.site_mod(""), "army_mods": g.army_mods("")}
		change_scene_to_file("res://scenes/game/Battlefield.tscn")
		await _f(40)
		var b := current_scene
		b.cam.distance = 9.0
		b.cam._zoom_target = 9.0
		b.cam.look_at_point(b.hero.global_position)
		await _shot("battle", 6)
	quit()
