extends SceneTree
## Divine powers and Aspects probe (not shipped).
##  1. Every domain: reach Ascendant, pick Aspects, cast all three powers (targeted ones on a lair / field) and
##     print what changed (site modifiers, army bonuses, march speed, Grave Call troops).
##  2. Ember: the same lair fought twice, plain and under Meteor Brand + Cataclysm + Warfire (Warbrand,
##     Pyrelord); prints both outcomes.
##  3. Screenshots: the Divine powers panel, the god panel with Aspects, a cursed lair, the battle's favour line.
## SHOT_DIR=out xvfb-run godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/divine_probe.gd
var f := 0
var out := OS.get_environment("SHOT_DIR")
var game: Node
var w: Node
var stage := 0
var t0 := 0
var lair := {}
var results := []


func _shot(n: String) -> void:
	if out != "":
		root.get_texture().get_image().save_png(out + "/" + n + ".png")
		print("shot ", n)


func _nearest(kind: String, min_level: int = 0) -> Dictionary:
	var home: Vector2 = w.gen.site("home")["pos"]
	var best := {}
	for s in w.gen.sites:
		if s["kind"] == kind and int(s.get("level", 0)) >= min_level and WorldGen.ring_of(s["pos"]) == "outer" \
				and (best.is_empty() or s["pos"].distance_to(home) < best["pos"].distance_to(home)):
			best = s
	return best


func _fight(tag: String) -> void:
	game.army["Militia"] = 6
	game.army["Slinger"] = 3
	game.champion = ""
	var path: PackedVector2Array = w._route_from_home(w.gen.approach(lair))
	var m: Dictionary = game.send_march("attack", lair["id"], {"Militia": 6, "Slinger": 3}, false, path,
			{"level": lair["level"], "site_kind": "lair", "name": tag, "biome": "grass"})
	game.start_battle(m)
	print(tag, " foe_mods ", game.pending_battle["foe_mods"], " army_mods ", game.pending_battle["army_mods"])
	change_scene_to_file("res://scenes/game/Battlefield.tscn")


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		t0 = f
		return false
	var sc := current_scene
	if sc == null:
		return false
	var k := f - t0
	match stage:
		0:
			if sc.name != "WorldMap" or k < 10:
				return false
			w = sc
			lair = _nearest("lair", 3)
			var node := _nearest("node")
			game.faith_total = 500000
			game.buildings["sanctum"] = 25
			for dm in UnitDefs.DOMAIN_ORDER:
				game.set_domain(dm)
				for st in [1, 3, 4]:
					game.pick_aspect(st, st % 2)
				game.last_battle = {"lost": {"Militia": 10}, "at": game.clock}
				var army0: int = game.army_size()
				for id in Divine.ORDER[dm]:
					var p: Dictionary = Divine.POWERS[id]
					var tgt: Dictionary = lair if p["target"] == "hollow" else (node if p["target"] == "node" else {})
					var why: String = game.cast_power(id, tgt, [tgt.get("id", "")] if not tgt.is_empty() else [])
					print("  %s %-14s %s  state now %s, wait %ds" % [dm, p["name"], "cast" if why == "" else why,
							game.power_state(id), int(game.power_wait(id))])
				print("  %s lair mods %s | attack x%.2f taken x%.2f regen %.3f march x%.2f gather x%.2f faith x%.2f | troops +%d | veil %d" % [
						dm, game.site_mod(lair["id"]), game.bonus("attack"), game.bonus("defence"), game.bonus("regen"),
						game.bonus("march"), game.bonus("gather"), game.bonus("faith"), game.army_size() - army0,
						game.veil_marches])
				game.effects = []
				game.power_ready = {}
				game.veil_marches = 0
			# Veilstep: a march to a Heartlands lair while every Pass is Hollow-held
			var hl := {}
			for o in w.gen.sites:
				if o["kind"] == "lair" and WorldGen.ring_of(o["pos"]) == "heart":
					hl = o
					break
			var n0: int = game.marches.size()
			w._send_counts = {"Militia": 2}
			w._send_hero = false
			w._send("attack", hl)
			print("veilstep off: marches +%d" % (game.marches.size() - n0))
			game.veil_marches = 1
			w._send("attack", hl)
			print("veilstep on: marches +%d, veil left %d" % [game.marches.size() - n0, game.veil_marches])
			game.marches.clear()
			game.veil_marches = 0
			# Ember for the screenshots and the fights
			game.set_domain("ember")
			game.pick_aspect(1, 0)  # Warbrand
			game.pick_aspect(3, 0)  # Pyrelord
			game.pick_aspect(4, 1)  # Worldsmith
			w._powers_panel()
			stage = 1
			t0 = f
		1:
			if k == 10:
				_shot("d1_powers_panel")
				game.aspects = {1: 0}
				game.power_ready["meteorbrand"] = game.clock + 1500.0
				w._powers_panel()
			elif k == 20:
				_shot("d2_aspect_choice")
				w._close_panel()
				print("lair: ", lair["id"], " Lv ", lair["level"])
				game.aspects = {}  # the plain fight: no Aspects
				_fight("plain")
				stage = 2
				t0 = f
		2, 4:
			if sc.name != "Battlefield":
				return false
			Engine.time_scale = 3.0
			if k == 30 and stage == 4:
				_shot("d4_battle_favour")
			if sc.over:
				var tag := "plain" if stage == 2 else "blessed"
				results.append("%s: won=%s at %.1fs, ours left %d of 9" % [tag, sc._won, sc.time, sc._units(0, true).size()])
				print(results[-1])
				game.pending_battle = {}
				game.marches.clear()
				game.sites.erase(lair["id"])
				if stage == 4:
					print("RESULTS ", results)
					return true
				change_scene_to_file("res://scenes/world/WorldMap.tscn")
				stage = 3
				t0 = f
			elif k > 30 * 300:
				print("timeout")
				return true
		3:
			if sc.name != "WorldMap" or k < 10:
				return false
			w = sc
			if k == 10:
				game.power_ready = {}
				game.effects = []
				game.aspects = {1: 0, 3: 0, 4: 1}
				w._targeting = "meteorbrand"
				w._cast_on(lair)
				game.cast_power("warfire")
				w._targeting = "cataclysm"
				w._cast_on(lair)
				w._refresh_hud()
				w.cam.distance = 40.0
				w.cam._zoom_target = 40.0
				w.cam.look_at_point(Vector3(lair["pos"].x, 0, lair["pos"].y))
			elif k == 40:
				_shot("d3_cursed_lair")
				_fight("blessed")
				stage = 4
				t0 = f
	return false
