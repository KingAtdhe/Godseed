extends SceneTree
## Writes tests/fixtures/saves/r37_day46.dat (not shipped, QA 21 Dec 2026): a save of the 19 Dec round's state (main
## af9fab8: tidings, the alliances' stories, second sagas) at day 46 of the war, with an open tiding letter, a mood on,
## an open truce letter, the Covenant's story at part 2 with one siege broken, Ember's first saga done and the second at
## step 3, a siege on a held shrine, a caravan and a wave. The keys this branch added since (tidings "last") are taken
## out, so the file is what main wrote. oldsave_probe loads every file in that folder.
## XDG_DATA_HOME=/tmp/x godot --headless --path . --fixed-fps 30 -s tests/probes/qa38_fixture.gd
var f := 0


func _process(_d: float) -> bool:
	f += 1
	if f != 3:
		return false
	var g: Node = root.get_node("Game")
	g._reset()
	g.new_game()
	g.tut = -1
	g.set_domain("ember")
	g.day = 46
	g.clock = 46 * 86400.0 + 5000.0
	g.buildings["sanctum"] = 21
	g.faith_total = 700000
	for t in ["Godguard", "Paragons", "Starshot", "Templars"]:
		g.army[t] = 80
	g.resources = {"grain": 40000, "timber": 300000, "stone": 60000, "ore": 9000, "faith": 5000}
	g.site_state("gate0")["held"] = true
	g.site_state("shrine0")["held"] = true
	Saga.map.clear()
	Saga.patch_map(WorldGen.island().sites, g.age)
	var s: Dictionary = g.saga
	var w: Dictionary = s["war"]
	w["declared"] = true
	w["second"] = true
	w["stance"] = ["war", "war", "wary"]
	w["offers"] = [44]
	s["rivals"][0] = {"start": 40, "ch": 2, "broke": 1, "lords": 0, "tlords": 0, "truce": false, "end": ""}
	s["rivals"][1] = {"start": 46, "ch": 1, "broke": 0, "lords": 0, "tlords": 0, "truce": false, "end": ""}
	s["chain"]["ember"] = {"step": 8, "n": 0}
	s["chain"]["ember_2"] = {"step": 3, "n": 4}
	s["siege"] = {"site": "shrine0", "r": 1, "ends": int(g.clock) + 4 * 3600, "last": false}
	s["caravan"] = {"site": "heart_node2", "until": int(g.clock) + 5 * 3600, "raid": true, "who": "The Thornbound"}
	s["wave"] = {"sector": 2, "until": int(g.clock) + 5 * 3600}
	var mm: Dictionary = Tidings.send(g, "omen")
	Tidings.answer(g, mm, 1)   # a mood on: build speed
	Tidings.send(g, "plague")  # open, a default
	Saga._offer_truce(g, 0)
	s["tidings"].erase("last")
	g.save_game()
	var b := FileAccess.get_file_as_bytes("user://save.dat")
	var out := FileAccess.open("res://tests/fixtures/saves/r37_day46.dat", FileAccess.WRITE)
	out.store_buffer(b)
	out.close()
	print("FIXTURE written, %d bytes, mail %d, mood %s" % [b.size(), g.mail.size(), s["tidings"]["mood"]])
	quit()
	return true
