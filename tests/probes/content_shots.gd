extends SceneTree
## Pictures of the 21 Dec 2026 content (not shipped): a follow-up tiding letter, a god's tiding, the vows letter, an
## Age event letter, the Season panel with vows and a vow banner, a lair panel with a brood and a chief, the chief in
## battle. Prints CONTENT SHOTS PASS or FAIL.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/content_shots.gd
var out := OS.get_environment("SHOT_DIR")
var f := 0
var game: Node
var fails := 0
var lair := ""
var lv := 10


func _shot(tag: String) -> void:
	if out != "":
		root.get_texture().get_image().save_png(out + "/content_%s_%s.png" % [Lang.code, tag])
		print("shot ", tag)


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _letter(pred: Callable) -> int:
	for m in game.mail:
		if pred.call(m):
			return int(m["id"])
	return -1


func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		1:
			game = root.get_node("Game")
			game._reset()
			game.tut = -1
			game.set_domain("verdant")
			game.faith_total = 900000
			game.day = 17
			game.clock = 17 * 86400.0 + 3600.0
			game.buildings["sanctum"] = 18
			for t in ["Templars", "DreadRiders", "Arbalests", "Shieldwardens", "Longbows"]:
				game.army[t] = 40
			game.resources = {"grain": 90000, "timber": 90000, "stone": 50000, "ore": 9000, "faith": 5000}
			game.playing = true
			for ph in ["awakening", "shrinewars", "tide", "ascension"]:
				game.story_seen.append("1:" + ph)
			change_scene_to_file("res://scenes/world/WorldMap.tscn")
		40:
			var s: Dictionary = game.saga
			s["next"] = {"wander": 1 << 40, "wave": 1 << 40, "caravan": 1 << 40, "siege": 1 << 40}
			for i in 3:
				Saga._t = Saga.TICK
				Saga.tick(game, 0.0)
			var gm := Tidings.send(game, "sylvara_grove")
			Tidings.answer(game, gm, 0)
			game.clock += 3 * 86400
			Tidings.tick(game)
			_ok(game.saga["caravan"].get("age", "") == "golden_caravan", "day 17 of Plenty: the Golden Caravan")
			current_scene._mail_panel(_letter(func(m): return m.get("tiding", {}).get("id", "") == "grove_back"))
		60:
			_shot("letter_followup")
			current_scene._mail_panel(_letter(func(m): return Lang.show(m["title"]).contains("Golden Caravan")))
		80:
			_shot("letter_age_event")
			current_scene._mail_panel(_letter(func(m): return Lang.show(m["title"]).contains("vows")))
		100:
			_shot("letter_vows")
			game.saga["vows"] = ["verdant_gather", "verdant_heal", "ember_hunt"]
			game.titles.append_array(["Harvest-sworn", "Mender of Sylvara", "Forge-sworn"])
			game.saga["vow_n"] = {}
			game.banner = "vow_verdant"
			game.set_domain("ember")
			game.note("hunt", 37)
			Tidings.set_mood(game, {"attack": 1.08})   # a paid boon and a default bane side by side (22 Dec 2026)
			game.clock += 3 * 3600
			Tidings.set_mood(game, {"production": 0.85})
			current_scene._season_panel()
		120:
			_shot("season_vows")
			for d in range(1, 120):   # a lair with a brood and a chief today
				game.day = d
				for s2 in current_scene.gen.sites:
					if s2["kind"] == "lair" and HollowKin.brood(game, s2["id"], lv) != "" and not HollowKin.chief(game, s2["id"], lv, game.guards(lv)).is_empty():
						lair = s2["id"]
						s2["level"] = lv
						break
				if lair != "":
					break

			_ok(lair != "", "a lair with a brood and a chief on day %d: %s" % [game.day, lair])
			current_scene._open_site(current_scene.gen.site(lair))
		140:
			_shot("lair_brood_chief")
			var c := HollowKin.chief(game, lair, lv, game.guards(lv))
			game.pending_battle = {"march_id": -1, "camp": lair, "level": lv, "biome": "grass", "site_kind": "lair",
					"name": "lair", "tier": 1, "player": {"Templars": 30, "Longbows": 20, "Shieldwardens": 20}, "hero": false,
					"enemy": game.guards(lv), "champion": "", "foe_mods": game.site_mod(lair), "army_mods": game.army_mods("")}
			HollowKin.apply(game, game.pending_battle)
			_ok(game.pending_battle.has("chief") and game.pending_battle["chief"]["name"] == c["name"], "the battle has its chief %s" % c.get("name", ""))
			change_scene_to_file("res://scenes/game/Battlefield.tscn")
		200:
			var chief: Node = null
			for u in current_scene._units(1):
				if u.has_meta("chief"):
					chief = u
			_ok(chief != null and chief.scale.x > 1.2, "the chief stands bigger in battle: %s" % (chief.display_name if chief else "none"))
			_shot("battle_chief")
		260:
			_shot("battle_chief_later")
			print("CONTENT SHOTS ", "PASS" if fails == 0 else "FAIL")
			return true
	return false
