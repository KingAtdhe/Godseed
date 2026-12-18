extends SceneTree
## The Saga's words reach the player (18 Dec 2026, writer): plays the late war of a first and a second Age by the
## Saga's own clock and reads the letters. Each Age's war council reads differently, the alliances write in their own
## voice, truce letters come from the Drowned Moon once it is at war, oath letters come once per champion, and the
## Codex pages the Saga unlocks open.
## godot --headless --path . -s tests/probes/saga_text_probe.gd
var g: Node
var fails := 0


func _ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c:
		fails += 1


var seen := {}


## The letters that came since the last call, oldest first (the mail box is newest first and drops old letters).
func _new_letters() -> Array:
	var out: Array = []
	for i in range(g.mail.size() - 1, -1, -1):
		var m: Dictionary = g.mail[i]
		if not seen.has(m["id"]):
			seen[m["id"]] = true
			out.append(Lang.show(String(m.get("title", ""))) + " | " + Lang.show(String(m.get("text", ""))))
	return out


func _play_war(season: int) -> Array:
	g.season = season
	g.age = Season.age_for(season)
	g.saga = Saga.fresh()
	g.tut = -1
	_new_letters()
	var out: Array = []
	for d in range(38, 56):
		g.day = d
		for h in 24:
			g.clock += 3600.0
			Saga._t = Saga.TICK
			Saga.tick(g, 0.0)
			out += _new_letters()
	return out


func _initialize() -> void:
	await process_frame
	g = root.get_node("Game")
	g._reset()
	g.playing = false
	g.clock = 100000.0
	for id in g.sites:
		if String(id).begins_with("shrine"):
			g.sites[id]["held"] = true
	var first := _play_war(1)
	var second := _play_war(2)
	var council1 := first.filter(func(t): return t.begins_with("War council, day 41"))
	var council2 := second.filter(func(t): return t.begins_with("War council, day 41"))
	_ok(council1.size() == 1 and council2.size() == 1 and council1[0] != council2[0], "day 41's war council reads differently in the second Age")
	print("      ", council1[0].left(110), "\n      ", council2[0].left(110))
	var all := "\n".join(first + second)
	_ok(all.contains("Varga"), "the Iron Covenant writes in its marshal's voice")
	_ok(all.contains("Ondine") or all.contains("Dear Keeper"), "the Drowned Moon writes in its lady's voice")
	var truces := (first + second).filter(func(t): return t.begins_with("A truce offered"))
	_ok(truces.size() >= 4, "%d truce letters in two Ages" % truces.size())
	var moon := truces.filter(func(t): return t.contains(Season.RIVALS[1]["name"]))
	_ok(moon.size() >= 2, "%d of them from the Drowned Moon once it is at war" % moon.size())
	print("      ", truces[truces.size() - 1].replace("\n", " / ").left(220))
	for pg in ["rival_covenant", "rival_moon", "age_plenty", "age_ash"]:
		_ok(g.codex.has(pg), "Codex page open: " + pg)
	# oath letters: one per champion, once
	g.champs = {"Kael": Champions.new_entry(), "Iria": Champions.new_entry()}
	g.day = 10
	g.saga["oaths_told"] = []
	_new_letters()
	var got: Array = []
	for i in 4:
		g.clock += 60.0
		Saga._t = Saga.TICK
		Saga.tick(g, 0.0)
		got += _new_letters()
	var oaths := got.filter(func(t): return t.begins_with("An oath sworn"))
	_ok(oaths.size() == 2, "%d oath letters for 2 champions, each once" % oaths.size())
	for t in oaths:
		print("      ", t.left(160))
	_ok(oaths.any(func(t): return t.contains("12 victories")), "Kael's letter names his 12 victories")
	_ok(oaths.any(func(t): return t.contains("search 4 ruins")), "Iria's letter names her 4 ruins")
	g.saga = Saga.carry(g.saga)
	g.clock += 60.0
	Saga._t = Saga.TICK
	Saga.tick(g, 0.0)
	_ok(_new_letters().filter(func(t): return t.begins_with("An oath sworn")).is_empty(), "the next Age does not swear them again")
	print("saga text probe: %d failed" % fails)
	quit(1 if fails else 0)
