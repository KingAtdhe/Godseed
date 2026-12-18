extends SceneTree
## Every screen with its painted skin (not shipped): title, opening, god cards, world panels, city cards, battle and
## both endings. SHOT_DIR=out [ONLY=title|world|city|battle] xvfb-run -a godot --path . --resolution 1600x900
## --fixed-fps 10 -s tests/probes/skin_shots.gd
var steps: Array = []
var wait := 3
var g: Node


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/skin_" + n + ".png")
	print("shot ", n, _scroll_note())


## How much an open panel scrolls: what it holds against the room it has (" fits" when it does not scroll).
func _scroll_note() -> String:
	var sc: Node = current_scene
	if sc == null:
		return ""
	for name in ["_panel", "_card"]:
		var p = sc.get(name)
		if p is Control and p.is_visible_in_tree():
			for c in p.get_children():
				if c is ScrollContainer and c.get_child_count() > 0:
					var need: float = c.get_child(0).get_combined_minimum_size().y
					return "  scroll need=%d room=%d%s" % [need, c.size.y, " SCROLLS" if need > c.size.y + 1.0 else " fits"]
	return ""


func _go(path: String) -> void:
	change_scene_to_file(path)


## action, frames to wait, shot name
func _add(a: Callable, w: int, n: String) -> void:
	steps.append([a, w, n])


func _setup() -> void:
	g = root.get_node("Game")
	g._reset()
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.quality = "high"
	GameSettings.apply()
	g.tut = -1
	g.day = 20
	g.clock = 500000.0
	g.buildings["sanctum"] = 20
	g.buildings["barracks"] = 12
	g.buildings["academy"] = 9
	g.buildings["farm"] = 8
	g.faith_total = 60000
	g.ichor = 800
	g.god_body = UnitDefs.DOMAINS["ember"]["bodies"][0]
	for t in {"Knights": 60, "Templars": 45, "Longbows": 80, "Spearmen": 120}:
		g.army[t] = {"Knights": 60, "Templars": 45, "Longbows": 80, "Spearmen": 120}[t]
	g.build_queue = [{"id": "farm", "to": 9, "left": 5000.0, "total": 9000.0}]
	g.codex = Lore.PAGES.keys().slice(0, 6)
	g.send_mail("Letter from the Keeper", "The Hollow stir in the east. Hold the Pass until the moon turns, and the shrine will remember your name.", {"grain": 300})
	g.story_seen = ["1:shrinewars"]
	var only := OS.get_environment("ONLY")
	if only in ["", "title"]:
		_add(func(): _go("res://scenes/ui/Title.tscn"), 6, "title")
		_add(func(): UiKit.settings_modal(current_scene), 3, "settings")
		_add(func(): _go("res://scenes/ui/Intro.tscn"), 25, "intro1")
		_add(func(): current_scene._t = 8.0, 2, "intro2")
		_add(func(): current_scene._t = 13.0, 2, "intro3")
		_add(func(): current_scene._t = 15.9, 2, "intro3b")
		_add(func(): current_scene._to_cards(), 3, "cards")
	if only in ["", "world"]:
		_add(func(): _go("res://scenes/world/WorldMap.tscn"), 12, "world")
		_add(func(): _site("lair"), 3, "site_lair")
		_add(func(): _site("node"), 3, "site_node")
		_add(func(): _site("pass"), 3, "site_pass")
		_add(func(): _site("city"), 3, "home")
		_add(func():
			current_scene._train_class = "special"
			_site("city"), 3, "home_special")
		_add(func():
			var had: Dictionary = g.army.duplicate()
			for t in g.TROOPS:   # every kind of troop at home: the longest attack panel
				g.army[t] = maxi(int(g.army[t]), 25) if not UnitDefs.TROOPS[t].has("elite") or UnitDefs.TROOPS[t]["elite"] == "ember" else 0
			_site("ruin")
			g.army = had, 3, "site_full_army")
		_add(func(): _site("gate"), 3, "site_gate")
		_add(func(): load("res://scripts/ui/speedup_modal.gd").open(current_scene._hud, "build:farm", "Farm"), 3, "speedup")
		_add(func(): current_scene._hud.get_child(-1).queue_free(), 1, "speedup_end")
		for p in ["rites", "mail", "event", "season", "heroes", "powers"]:
			_add(func(): current_scene.call("_%s_panel" % p), 3, "panel_" + p)
		_add(func():   # a toast with a tall panel open: in the lane at the foot of the left column, off the title
			current_scene._season_panel()
			current_scene._show_toast("Event reward: 300 grain, 2 Sigils, 1 Relic and a 1-hour speed-up"), 3, "toast_panel")
		_add(func():
			current_scene._close_panel()
			current_scene._show_toast("Event reward: 300 grain, 2 Sigils, 1 Relic and a 1-hour speed-up"), 3, "toast_free")
		_add(func(): current_scene._mail_panel(int(g.mail[0]["id"])), 3, "panel_letter")
		_add(func(): current_scene._codex_panel(g.codex[0]), 3, "panel_codex")
		_add(func(): current_scene._champion_panel(g.champion), 3, "panel_champion")
		_add(func():
			g.champs[g.champion]["lv"] = 14
			current_scene._champion_panel(g.champion, "talents"), 3, "panel_talents")
		_add(func(): current_scene._codex_panel(""), 3, "panel_codex_list")
		_add(func():
			current_scene._close_panel()
			current_scene._open_menu(), 3, "menu")
		_add(func():
			current_scene._blockers.back().queue_free()
			current_scene._away_panel({"secs": 9000, "resources": {"grain": 400}})
			current_scene._show_toast("Event reward: 300 grain, 2 Sigils"), 3, "away")
		_add(func():
			current_scene._blockers.back().queue_free()
			current_scene.cam.look_at_point(Vector3(0, 0, 4)), 6, "godwell")
		_add(func(): current_scene.cam.look_at_point(Vector3(WorldGen.polar(150.0, 120.0).x, 0, WorldGen.polar(150.0, 120.0).y)), 5, "marsh")
		_add(func(): current_scene.cam.look_at_point(Vector3(0, 0, 168)), 5, "coast")
	if only in ["", "city"]:
		_add(func(): _go("res://scenes/city/City.tscn"), 12, "city")
		_add(func(): current_scene._open("barracks"), 3, "card_barracks")
		_add(func(): current_scene._open("academy"), 3, "card_academy")
		_add(func(): current_scene._open("sanctum"), 3, "card_sanctum")
		_add(func(): current_scene._open("farm"), 3, "card_farm")
		_add(func(): current_scene._show_toast("Farm reached level 9."), 3, "card_toast")
		_add(func():
			current_scene._close()
			current_scene._show_toast("Collected 480 grain")
			current_scene.cam._zoom_target = 45.0
			current_scene.cam.distance = 45.0, 5, "city_close")
	if only in ["", "guide"]:
		_add(func():
			g.tut = Tutorial.PLANT
			_go("res://scenes/city/City.tscn"), 12, "guide_city")
		_add(func(): g.tut = -1, 1, "guide_end")
	if only in ["", "fight"]:
		_add(func():
			GameSettings.quality = "low" if OS.get_environment("LOW") != "" else "high"
			_go("res://scenes/world/WorldMap.tscn"), 8, "fight_map")
		_add(func():
			for s in current_scene.gen.sites:
				if s["kind"] in ["lair", "node"] and Vector2(s["pos"]).distance_to(current_scene.gen.site("home")["pos"]) < 45.0:
					current_scene._send_counts["Knights"] = 10
					current_scene._send_hero = false
					current_scene._open_site(s)
					current_scene._send("attack" if s["kind"] == "lair" else "gather", s)
			current_scene._power_fx("meteorbrand", current_scene.site_nodes["home"].global_position), 12, "march")
		_add(func(): _go("res://scenes/game/Battlefield.tscn"), 10, "fight0")
		_add(func():
			current_scene._select_all()
			for u in current_scene.selection:
				u.order_move(Vector3(u.global_position.x, 0, -6))
			current_scene._clear_selection()
			current_scene.cam._zoom_target = 15.0
			current_scene.cam.focus = Vector3(0, 0, -6), 70, "fight1")
		for k in [2, 3, 4]:
			_add(func(): pass, 12, "fight%d" % k)
	if only in ["", "battle"]:
		_add(func(): _go("res://scenes/game/Battlefield.tscn"), 60, "battle")
		_add(func():
			current_scene._select_all()
			current_scene.cam.distance = 14.0, 10, "battle_close")
		_add(func():
			current_scene._start_aim(), 4, "battle_aim")
		_add(func():
			current_scene.cam.distance = 12.0
			current_scene.cam._zoom_target = 12.0
			current_scene._release_aim(), 6, "burst1")
		for k in [2, 3, 4, 5, 6, 7, 8]:
			_add(func(): pass, 1, "burst%d" % k)
		_add(func(): current_scene._end(true), 10, "victory")
		_add(func():
			current_scene._banner.get_parent().get_child(current_scene._banner.get_index() - 1).queue_free()
			current_scene._end(false), 10, "defeat")


func _site(kind: String) -> void:
	for s in current_scene.gen.sites:
		if s["kind"] == kind and g.site_state(s["id"])["alive"]:
			current_scene._open_site(s)
			return


func _process(_d: float) -> bool:
	if g == null:
		_setup()
	wait -= 1
	if wait > 0:
		return false
	if not steps.is_empty() and steps[0].size() == 4:
		_shot(steps.pop_front()[2])
	if steps.is_empty():
		quit()
		return false
	steps[0][0].call()
	wait = steps[0][1]
	steps[0].append(true)
	return false
