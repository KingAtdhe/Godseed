extends SceneTree
## Interface round 50: every screen, one picture each (not shipped).
##   ONLY=map,heroes,city (names below; nothing = all)  BIG=1 larger text  EARLY=1 the first day  DOMAIN=tide  GODSEED_LANG=de
##   SHOT_DIR=out xvfb-run -a godot --path . --resolution 2400x1080 --fixed-fps 10 -s tests/probes/ui50_shots.gd
var g: Node
var only: PackedStringArray
var out := OS.get_environment("SHOT_DIR")
var tag := OS.get_environment("TAG")


func _initialize() -> void:
	_run.call_deferred()


func _f(n: int) -> void:
	for i in n:
		await process_frame


func _want(n: String) -> bool:
	return only.is_empty() or only.has(n)


func _shot(n: String, frames := 4) -> void:
	await _f(frames)
	root.get_texture().get_image().save_png("%s/%s%s.png" % [out, tag, n])
	print("shot %-16s draws %4d  tex %3d MB%s" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, _scroll()])


func _scroll() -> String:
	var p = current_scene.get("_panel") if current_scene else null
	if p is Control and p.is_visible_in_tree():
		for c in p.get_children():
			if c is ScrollContainer and c.get_child_count() > 0:
				var need: float = c.get_child(0).get_combined_minimum_size().y
				return "  need %d of %d%s  wide %d" % [need, c.size.y, " SCROLLS" if need > c.size.y + 1.0 else "", p.size.x]
	return ""


func _go(path: String) -> void:
	change_scene_to_file(path)
	await _f(8)


func _setup() -> void:
	g._reset()
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.quality = "high"
	GameSettings.reduce_motion = false
	GameSettings.apply()
	g.tut = -1
	if OS.get_environment("DOMAIN") != "":
		g.set_domain(OS.get_environment("DOMAIN"))
	if OS.get_environment("EARLY") != "":
		g.story_seen = ["1:awakening"]
		return
	g.day = 20
	g.clock = 500000
	for b in {"sanctum": 16, "barracks": 12, "academy": 9, "farm": 8, "forge": 7, "hospital": 5, "stables": 6}:
		g.buildings[b] = {"sanctum": 16, "barracks": 12, "academy": 9, "farm": 8, "forge": 7, "hospital": 5, "stables": 6}[b]
	g.faith_total = 61000
	g.ichor = 800
	g.sigils = 65
	g.relics = 24
	for r in {"grain": 48200, "timber": 30100, "stone": 21400, "ore": 5200, "faith": 6400}:
		g.resources[r] = {"grain": 48200, "timber": 30100, "stone": 21400, "ore": 5200, "faith": 6400}[r]
	g.god_body = UnitDefs.DOMAINS[g.domain]["bodies"][0]
	for t in {"Knights": 60, "Templars": 45, "Longbows": 80, "Spearmen": 120}:
		g.army[t] = {"Knights": 60, "Templars": 45, "Longbows": 80, "Spearmen": 120}[t]
	for c in {"Dorran": [9, 2], "Nerys": [14, 3], "Pip": [4, 1], "Morvane": [21, 4]}:
		var e: Dictionary = Champions.new_entry()
		e["lv"] = {"Dorran": 9, "Nerys": 14, "Pip": 4, "Morvane": 21}[c]
		e["stars"] = {"Dorran": 2, "Nerys": 3, "Pip": 1, "Morvane": 4}[c]
		g.champs[c] = e
	g.champs[g.champion]["lv"] = 16
	g.champs[g.champion]["stars"] = 2
	g.champs[g.champion]["gear"] = {"weapon": 2, "armor": 1, "charm": 0} if g.champs[g.champion]["gear"].has("armor") else g.champs[g.champion]["gear"]
	g.build_queue = [{"id": "farm", "to": 9, "left": 5000.0, "total": 9000.0}]
	g.codex = Lore.PAGES.keys().slice(0, 6)
	g.send_mail("Letter from the Keeper", "The Hollow stir in the east. Hold the Pass until the moon turns, and the shrine will remember your name.", {"grain": 300})
	g.story_seen = ["1:awakening", "1:expansion", "1:shrinewars"]


func _site(kind: String) -> void:
	for s in current_scene.gen.sites:
		if s["kind"] == kind and g.site_state(s["id"])["alive"] and not (kind == "city" and int(s.get("team", 0)) != 0):
			current_scene._open_site(s)
			return


func _close() -> void:
	for n in get_nodes_in_group(UiKit.CARDS):
		n.free()
	if current_scene.has_method("_close_panel"):
		current_scene._close_panel()
	elif current_scene.has_method("_close"):
		current_scene._close()


func _run() -> void:
	await _f(2)
	g = root.get_node("Game")
	only = OS.get_environment("ONLY").split(",", false)
	_setup()
	if _want("title"):
		await _go("res://scenes/ui/Title.tscn")
		await _shot("title")
	if _want("cards"):
		await _go("res://scenes/ui/Intro.tscn")
		current_scene._to_cards()
		await _shot("cards", 12)
	var maps := ["map", "maptoast", "marches", "far", "home", "home2", "lair", "pass", "node", "ruin", "lord", "heroes", "champion", "talents", "recruit", "god", "powers", "season", "codex", "page", "rites",
			"orders", "mail", "letter", "event", "mission", "menu", "settings", "speedup", "stage", "hold", "hold2", "veil", "away"]
	if only.is_empty() or maps.any(func(m): return only.has(m)):
		await _go("res://scenes/world/WorldMap.tscn")
		var w := current_scene
		await _f(6)
		if _want("map"):
			await _shot("map")
		if _want("maptoast"):
			w._show_toast("Event reward: 300 grain, 2 Sigils, 1 Relic and a 1-hour speed-up")
			await _shot("maptoast")
		if _want("marches"):
			for k in ["lair", "node"]:
				for s in w.gen.sites:
					if s["kind"] == k and Vector2(s["pos"]).distance_to(w.gen.site("home")["pos"]) < 60.0:
						w._open_site(s)
						w._send("attack" if k == "lair" else "gather", s)
						break
			g.raid = {"name": "Lord Varric", "lord": "r1", "level": 5, "arrive": g.clock + 900} if g.raid.is_empty() else g.raid
			await _shot("marches", 14)
			g.raid = {}
		if _want("far"):
			w.cam.look_at_point(Vector3(0, 0, 10))
			w.cam.zoom_by(330.0 / w.cam.distance)
			await _shot("far", 30)
			w.cam.zoom_by(70.0 / w.cam.distance)
			w._go_home()
			await _f(20)
		for e in [["home", "city"], ["lair", "lair"], ["pass", "pass"], ["node", "node"], ["ruin", "ruin"]]:
			if _want(e[0]):
				_site(e[1])
				await _shot(e[0])
		if _want("home2"):
			w._train_class = "cavalry"
			_site("city")
			await _shot("home2")
		if _want("lord"):
			for s in w.gen.sites:
				if s["kind"] == "city" and int(s["team"]) != 0:
					w._open_site(s)
					break
			await _shot("lord")
		if _want("heroes"):
			w._heroes_panel()
			await _shot("heroes")
		if _want("champion"):
			w._champion_panel(g.champion)
			await _shot("champion")
		if _want("recruit"):
			load("res://scripts/ui/gallery.gd").picked = "Seraphine"   # not yours yet: her price at the side of the gallery
			w._heroes_panel()
			await _shot("recruit")
		if _want("talents"):
			w._champion_panel(g.champion, "talents")
			await _shot("talents")
		if _want("god") and w.has_method("_god_panel"):
			w._god_panel()
			await _shot("god")
		for p in ["powers", "season", "rites", "mail", "event"]:
			if _want(p):
				w.call("_%s_panel" % p)
				await _shot(p)
		if _want("orders"):
			w._rites_tab = "deeds"
			w._rites_panel()
			await _shot("orders")
			w._rites_tab = "rites"
		if _want("letter"):
			w._mail_panel(int(g.mail[0]["id"]))
			await _shot("letter")
		if _want("codex"):
			w._codex_panel("")
			await _shot("codex")
		if _want("page"):
			w._codex_panel(g.codex[0])
			await _shot("page")
		_close()
		if _want("mission"):
			w._missions_card()
			await _shot("mission", 6)
			_close()
		if _want("menu"):
			w._open_menu()
			await _shot("menu", 6)
			_close()
		if _want("settings"):
			w._modal("x")
			_close()
			UiKit.settings_modal(w._modal_parent)
			await _shot("settings", 6)
			_close()
		if _want("speedup"):
			load("res://scripts/ui/speedup_modal.gd").open(w._hud, "build:farm", "Farm")
			await _shot("speedup", 6)
			_close()
		if _want("stage"):
			load("res://scripts/ui/stage_card.gd").open(w, 2)
			await _shot("stage", 6)
			_close()
		if _want("away"):
			w._away_panel({"secs": 9000, "resources": {"grain": 400}})
			await _shot("away", 6)
			_close()
		if _want("hold"):
			HoldCard.current.show_card(load("res://scripts/ui/details.gd").champion(g.champion), Vector2(900, 600))
			await _shot("hold", 5)
			HoldCard.current._hide()
		if _want("veil"):
			Veil.go(self, "res://scenes/world/WorldMap.tscn", true, Lang.t("Waking your realm…"))
			await _shot("veil", 3)
			await _f(20)
	var cities := ["city", "citynear", "sanctum", "farm", "barracks", "academy", "hospital", "plot", "citymenu"]
	if only.is_empty() or cities.any(func(m): return only.has(m)):
		await _go("res://scenes/city/City.tscn")
		var c := current_scene
		await _f(6)
		if _want("city"):
			await _shot("city")
		for e in [["sanctum", "sanctum"], ["farm", "farm"], ["barracks", "barracks"], ["academy", "academy"], ["hospital", "hospital"], ["plot", "market"]]:
			if _want(e[0]):
				c._open(e[1])
				await _shot(e[0], 8)
		_close()
		if _want("citymenu"):
			c._open_menu()
			await _shot("citymenu", 6)
			_close()
		if _want("citynear"):
			c.cam._zoom_target = 45.0
			c.cam.distance = 45.0
			await _shot("citynear", 6)
	var fights := ["battle", "battlesel", "aim", "cool", "victory", "defeat", "testbattle"]
	if only.is_empty() or fights.any(func(m): return only.has(m)):
		if g.stage() < 2:
			g.faith_total = 61000
		g.pending_battle = {"march_id": -5, "camp": "outer_camp0", "level": 6, "biome": "grass", "site_kind": "lair", "name": "Hollow lair Lv 6", "tier": 1,
				"player": {"Spearmen": 20, "Bowmen": 12, "Knights": 8, "Ram": 3}, "hero": true, "enemy": g.garrison(6, "lair"), "champion": g.champion,
				"foe_mods": g.site_mod(""), "army_mods": g.army_mods("")}
		await _go("res://scenes/game/Battlefield.tscn")
		var b := current_scene
		await _f(20)
		if _want("battle"):
			await _shot("battle", 10)
		if _want("battlesel"):
			b._select_all()
			await _shot("battlesel")
			b._clear_selection()
		if _want("aim"):
			b._start_aim()
			await _shot("aim")
			b._release_aim()
			await _f(4)
		if _want("cool"):
			await _shot("cool", 20)
		if _want("victory"):
			b._end(true)
			await _shot("victory", 30)
		if _want("defeat"):
			g.pending_battle = {}
			await _go("res://scenes/game/Battlefield.tscn")
			current_scene._end(false)
			await _shot("defeat", 30)
	quit()
