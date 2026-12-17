extends SceneTree
## Pictures of the panels and cards that explain the late rules (walls, shrines, the Tide, Ascension, god growth).
## SHOT_DIR=out [BIG=1] xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 10 -s tests/probes/text_shots.gd
var steps: Array = []
var wait := 3
var g: Node
var D: GDScript


func _add(a: Callable, n: String, w := 3) -> void:
	steps.append([a, w, n])


func _site(kind: String, day: int, hold := false) -> void:
	var w := current_scene
	g.day = day
	for s in w.gen.sites:
		if s["kind"] == kind and not (kind == "city" and s["team"] == 0):
			g.site_state(s["id"])["held"] = hold
			w._open_site(s)
			return


func _card(d: Dictionary) -> void:
	current_scene._close_panel()
	for c in root.get_children():
		if c is HoldCard:
			c.show_card(d, Vector2(800, 120))


func _setup() -> void:
	g = root.get_node("Game")
	D = load("res://scripts/ui/details.gd")
	g._reset()
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.quality = "low"
	GameSettings.apply()
	g.tut = -1
	g.day = 20
	g.clock = 100000.0
	g.buildings.merge({"sanctum": 25, "warcamp": 12, "hospital": 8, "siegeworkshop": 6, "academy": 9}, true)
	g.faith_total = 500000
	g.god_body = "Kilnwalker"
	g.army.merge({"Knights": 60, "Templars": 45, "Longbows": 80, "Trebuchet": 6}, true)
	for p in ["shrinewars", "tide", "ascension"]:
		g.story_seen.append("1:" + p)
	_add(func(): change_scene_to_file("res://scenes/world/WorldMap.tscn"), "map", 12)
	_add(func(): _site("pass", 20), "pass")
	_add(func():
		current_scene._send_hero = false
		for t in current_scene._send_counts:
			current_scene._send_counts[t] = 0
		_site("city", 45), "lord")
	_add(func(): _site("shrine", 20, true), "shrine_held")
	_add(func(): _site("shrine", 20), "shrine")
	_add(func(): _site("gate", 45), "gate")
	_add(func(): _site("gate", 45, true), "gate_held")
	_add(func(): _site("lair", 38), "lair_tide")
	_add(func():
		g.dominion = {"you": 9000.0, "r0": 12000.0, "r1": 4000.0, "r2": 2000.0}
		g.day = 45
		current_scene._season_panel(), "season_45")
	_add(func():
		g.day = 1
		current_scene._season_panel(), "season_1")
	_add(func():
		g.ranks = {"meteorbrand": 3}
		current_scene._powers_panel(), "powers")
	_add(func():
		g.day = 20
		g._lost("shrine3", "The Thornbound")
		g._lost("pass1_0", Season.HORDE)
		current_scene._mail_panel(int(g.mail[0]["id"])), "mail_lost")
	_add(func():
		current_scene._close_panel()
		current_scene._on_stage_up(3), "stage_up")
	_add(func():
		current_scene._blockers.back().queue_free()
		g.day = 40
		g.story_seen.erase("1:tide")
		current_scene._story_t = 0.0, "story_tide", 6)
	_add(func():
		current_scene._blockers.back().queue_free()
		g.season_result = {}
		g._end_season()
		current_scene._results_shown = false
		current_scene._season_results(), "results")
	_add(func():
		current_scene._blockers.back().queue_free()
		current_scene._champion_joins(), "champion")
	_add(func(): current_scene._blockers.back().queue_free(), "clean")
	g.raid = {}
	for c in [["veil", func(): return D.troop("Veil")], ["treant", func(): return D.troop("Rootbreaker")],
			["walls", func(): return D.walls("gate", 14)], ["god", func(): return D.god_body("Kilnwalker")],
			["champ", func(): return D.champion("Kael")],
			["horde", func():
				g.raid = {"lord": "hollow", "name": Season.HORDE, "level": 10, "army": {"Husk": 40}, "arrive": g.clock + 900.0}
				return D.raid()]]:
		_add(func(): _card(c[1].call()), "card_" + c[0])
	_add(func():
		g.raid = {}
		change_scene_to_file("res://scenes/city/City.tscn"), "city", 12)
	for b in ["hospital", "siegeworkshop", "academy", "walls", "market"]:
		_add(func(): current_scene._open(b), "city_" + b)


func _process(_d: float) -> bool:
	if g == null:
		_setup()
	wait -= 1
	if wait > 0:
		return false
	if not steps.is_empty() and steps[0].size() == 4:
		var n: String = steps.pop_front()[2]
		root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/text_" + n + ".png")
	if steps.is_empty():
		quit()
		return false
	steps[0][0].call()
	wait = steps[0][1]
	steps[0].append(true)
	return false
