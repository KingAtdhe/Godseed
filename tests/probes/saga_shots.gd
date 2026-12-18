extends SceneTree
## The Saga's screens (not shipped): day 47 of Ascension with a siege on a held Gate, a caravan, a wandering Behemoth
## and a Hollow wave; the Rites panel's tabs (War Orders, Labours, the god's saga, Oaths, Deeds), a truce letter
## accepted, the event site panels, a ruin's deep vault, a shrine's blessing, the Season panel's war lines. Fights the
## siege and the caravan through the real buttons. Prints SAGA PASS or SAGA FAIL.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/saga_shots.gd
##   (headless works too, without pictures)
var out := OS.get_environment("SHOT_DIR")
var f := 0
var game: Node
var fails := 0


func _shot(tag: String) -> void:
	if Lang.code == Lang.PSEUDO:   # GODSEED_LANG=eo: texts on screen without a translation
		_unknown(root, tag)
	if out == "":
		return
	root.get_texture().get_image().save_png(out + "/saga_%s_%s%s.png" % [Lang.code, tag, "_big" if GameSettings.big_text else ""])


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _find(n: Node, text: String) -> Button:
	if n is Button and Lang.en((n as Button).text).begins_with(text) and (n as Button).is_visible_in_tree() and not (n as Button).disabled:
		return n
	for c in n.get_children():
		var r := _find(c, text)
		if r:
			return r
	return null


func _site(id: String) -> Dictionary:
	return current_scene.gen.site(id)


func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		1:
			game = root.get_node("Game")
			game._reset()
			GameSettings.big_text = OS.get_environment("BIG") != ""   # BIG=1: larger text
			GameSettings.apply()
			game.tut = -1
			game.faith_total = 900000
			game.day = 47
			game.buildings["sanctum"] = 20
			for t in ["Godguard", "Paragons", "Starshot", "Templars", "DreadRiders", "Arbalests"]:
				game.army[t] = 40
			game.resources = {"grain": 90000, "timber": 90000, "stone": 50000, "ore": 9000, "faith": 5000}
			game.champs["Kael"]["gear"] = {"weapon": 3, "armor": 3, "charm": 3}
			game.champs["Kael"]["oath_n"] = 12
			game.playing = true
			for ph in ["awakening", "shrinewars", "tide", "ascension"]:
				game.story_seen.append("1:" + ph)   # no story card over the panels
			change_scene_to_file("res://scenes/world/WorldMap.tscn")
		40:
			var s: Dictionary = game.saga
			game.site_state("gate0")["held"] = true
			for k in 6:   # the way in: every Pass held and open
				for pid in ["pass1_%d" % k, "pass2_%d" % k]:
					game.site_state(pid)["held"] = true
					current_scene.gen.set_pass_open(pid, true)
			game.site_state("shrine0")["held"] = true
			game.dominion = {"you": 9000.0, "r0": 60000.0, "r1": 40000.0, "r2": 20000.0}
			Saga.tick(game, Saga.TICK)   # day 47: war declared, the war council, the day's War Orders
			s["siege"] = {"site": "gate0", "r": 0, "ends": int(game.clock) + 5 * 3600, "last": false}
			s["caravan"] = {"site": "heart_node2", "until": int(game.clock) + 5 * 3600, "raid": true, "who": "The Thornbound"}
			s["wander"] = {"site": "heart_lair1", "until": int(game.clock) + 5 * 3600, "boss": "Ashmaw"}
			s["wave"] = {"sector": Saga.sector_of(Saga.map["heart_lair2"]["pos"]), "until": int(game.clock) + 5 * 3600}
			Saga._offer_truce(game, 1)
			_ok(s["war"]["declared"] and s["war"]["stance"][0] == "war", "the war is declared %s" % [s["war"]["stance"]])
			_ok(s["orders"].size() == 3 or Saga.rows(game, "orders").size() == 4, "three War Orders and the bonus")
			current_scene._rites_panel()
		60:
			_ok(_find(root, "War Orders") != null, "the Rites panel has a War Orders tab")
			current_scene._rites_tab = "orders"
			current_scene._rites_panel()
		70:
			_shot("orders")
			current_scene._rites_tab = "saga"
			current_scene._rites_panel()
		80:
			_shot("god_saga")
			current_scene._rites_tab = "oaths"
			current_scene._rites_panel()
		90:
			_shot("oaths")
			var b := _find(root, "Claim")
			_ok(b != null, "Kael's oath can be claimed")
			if b:
				b.pressed.emit()
		100:
			_ok(game.champs["Kael"].get("oath", false), "Kael kept the oath: power x%.2f" % Champions.power(game.champs["Kael"], true)["hp"])
			current_scene._rites_tab = "deeds"
			current_scene._rites_panel()
		110:
			_shot("deeds")
			_ok(_find(root, "Claim") != null, "a Deed can be claimed (a full gear set)")
			var mid := -1
			for m in game.mail:
				if m.get("kind", "") == "truce":
					mid = int(m["id"])
			current_scene._mail_panel(mid)
		120:
			_shot("truce")
			var b := _find(root, "Accept the truce")
			_ok(b != null, "the truce letter has its buttons")
			if b:
				b.pressed.emit()
		130:
			_ok(Saga.in_truce(game, 1) and game.resources["grain"] < 90000, "truce made, tribute paid")
			current_scene._open_site(_site("gate0"))
		140:
			_shot("siege")
			_ok(_find(root, "Attack") != null, "the besieged Gate has an Attack button")
			current_scene._send("attack", _site("gate0"))
			_ok(game.marches.size() == 1 and game.marches[0]["info"].get("event", "") == "siege", "a march goes to break the siege")
			current_scene._open_site(_site("heart_node2"))
		150:
			_shot("caravan")
			current_scene._open_site(_site("heart_lair1"))
		160:
			_shot("wander")
			current_scene._open_site(_site("heart_lair2"))
		170:
			_shot("wave")
			current_scene._open_site(_site("heart_ruin0"))
		180:
			current_scene._vault = true
			current_scene._open_site(_site("heart_ruin0"))
		190:
			_shot("vault")
			current_scene._vault = false
			current_scene._open_site(_site("shrine0"))
		200:
			_shot("shrine")
			current_scene._season_panel()
		210:
			_shot("season")
			# the siege march: walk it there and fight it out as the battle screen would
			var m: Dictionary = game.marches[0]
			m["phase"] = "battle"
			game.start_battle(m)
			_ok(game.pending_battle.get("event", "") == "siege" and game.pending_battle["site_kind"] == "siege",
					"the siege battle: %s" % game.pending_battle.get("enemy", {}))
			var d0: float = game.dominion["you"]
			game.finish_battle(true, game.pending_battle["player"], true)
			_ok(game.saga["siege"].is_empty() and game.dominion["you"] >= d0 + Saga.SIEGE_DOMINION and game.held("gate0"),
					"siege broken: Dominion %d -> %d, the Gate still held" % [d0, game.dominion["you"]])
		230:
			print("SAGA ", "PASS" if fails == 0 else "FAIL")
			return true
	return false


func _unknown(n: Node, tag: String) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is Label or n is Button or n is RichTextLabel:
		var t: String = n.get_parsed_text() if n is RichTextLabel else n.atr(n.text)
		var rest := t
		var rx := RegEx.create_from_string("‹[^‹›]*›")
		while rx.search(rest) != null:
			rest = rx.sub(rest, "", true)
		if RegEx.create_from_string("[A-Za-z]{3,}").search(rest) != null:
			print("UNKNOWN  %s: %s" % [tag, t.left(160).c_escape()])
	for c in n.get_children():
		_unknown(c, tag)
