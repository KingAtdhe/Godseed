extends SceneTree
## Screenshots of the settings card, a god subtitle, the march presets, Aspects with the Rite of Rebirth, and the
## larger text (not shipped). SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/access_shots.gd
var f := 0
var g: Node


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/acc_" + n + ".png")


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		g = root.get_node("Game")
		g._reset()
		g.tut = -1
		g.day = 20
		g.clock = 500000.0
		g.buildings["sanctum"] = 20
		g.buildings["warcamp"] = 15
		g.faith_total = 130000
		for t in {"Knights": 60, "Templars": 45, "Longbows": 80, "Spearmen": 120, "Militia": 12}:
			g.army[t] = {"Knights": 60, "Templars": 45, "Longbows": 80, "Spearmen": 120, "Militia": 12}[t]
		for t in ["Lancers", "Bowmen", "Catapult", "Trebuchet", "Arbalests", "DreadRiders", "Shieldwardens"]:
			g.army[t] = 25
		g.aspects = {1: 0}
		g.story_seen = ["1:shrinewars"]
		g.presets[0] = {"units": {"Knights": 40, "Longbows": 30}, "hero": true}
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		return false
	var sc := current_scene
	if sc == null or sc.name != "WorldMap":
		return false
	match f:
		60:
			g.raid = {"lord": "lord0", "name": "Lord Hrafn", "level": 6, "army": g.raid_army(6, 1.2), "arrive": g.clock + 800.0}
			SfxBus.god("ember", "idle3")
		75:
			_shot("1_subtitle_raid")
			for s in sc.gen.sites:
				if s["kind"] == "lair" and g.site_state(s["id"])["alive"]:
					sc._open_site(s)
					break
		90:
			_shot("2_presets")
			sc._powers_panel()
		105:
			_shot("3_rebirth")
			sc._rebirth_modal(1, "Forgeheart", sc._powers_panel)
		120:
			_shot("4_rebirth_card")
			sc._blockers.back().queue_free()
			sc._close_panel()
			sc._blockers.append(UiKit.settings_modal(sc._modal_parent).get_meta("backdrop"))
		135:
			_shot("5_settings")
			GameSettings.big_text = true
			GameSettings.apply()
		150:
			_shot("6_settings_big")
			sc._blockers.back().queue_free()
			sc._powers_panel()
		165:
			_shot("7_powers_big")
			sc._heroes_panel()
		180:
			_shot("8_heroes_big")
			GameSettings.big_text = false
			return true
	return false
