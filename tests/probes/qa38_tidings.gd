extends SceneTree
## Tidings and the alliances' stories at bad moments (not shipped, QA 21 Dec 2026): a tiding letter of the last Age in
## the next one (the clock starts again at 0), a map tiding near the end of the map events' days, the same tiding two
## days running, moods replacing each other and kept across a save, a mood left by a letter defaulted long ago,
## betrayal timing (a caravan raided after the truce ran out, another alliance's caravan), a truce taken while its
## siege is on (and another alliance's siege kept), an alliance's story across a save, the default on a letter
## answered while away. Prints QA38T PASS or QA38T FAIL.
## XDG_DATA_HOME=/tmp/x godot --headless --path . --fixed-fps 30 -s tests/probes/qa38_tidings.gd
var g: Node
var fails := 0
var f := 0


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _setup(day: int) -> void:
	g._reset()
	g.tut = -1
	g.day = day
	g.clock = day * 86400.0
	g.playing = true
	g.buildings["sanctum"] = 10
	g.faith_total = 900000
	g.army["Militia"] = 100
	g.army["Spearmen"] = 100
	g.resources = {"grain": 900000, "timber": 900000, "stone": 500000, "ore": 90000, "faith": 50000}
	g.saga = Saga.fresh()
	Saga.map.clear()
	Saga.patch_map(WorldGen.island().sites, g.age)


func _war(stance: Array) -> void:
	var w: Dictionary = g.saga["war"]
	w["declared"] = true
	w["second"] = true
	w["stance"] = stance
	w["offers"] = Saga.TRUCE_DAYS.duplicate()
	w["news"] = 99
	g.saga["next"]["siege"] = int(g.clock) + 999999


func _process(_d: float) -> bool:
	f += 1
	if f != 3:
		return false
	g = root.get_node("Game")

	# 1. a tiding letter of the last Age, in the next one (clock back at 0, mail kept)
	_setup(54)
	g.clock = 54 * 86400.0 + 3600.0
	var nest: Dictionary = Tidings.send(g, "nest")
	var plague: Dictionary = Tidings.send(g, "plague")
	g.new_season()
	g.tut = -1
	g.clock = 3600.0
	_ok(Tidings.buttons(g, nest).is_empty(), "a tiding of the last Age has no buttons in the next (%d)" % Tidings.buttons(g, nest).size())
	var r: Array = Tidings.answer(g, nest, 0)
	_ok(r[0] != "" and g.saga["wave"].is_empty(), "it cannot be answered: no Hollow wave on day %d of the new Age (%s)" % [g.day, r[0]])
	var a0: int = g.army_size()
	Tidings.tick(g)
	_ok(int(plague["tiding"]["answer"]) == 99 and g.army_size() == a0, "its default does not fall on the new Age's army (%d -> %d)" % [a0, g.army_size()])

	# 2. a map tiding (a wave, a caravan, a Behemoth) is not sent when its answer could fall after the map events' days
	_setup(Saga.ASC_END)
	for id in Tidings.all():
		g.saga["tidings"]["count"][id] = 0 if Tidings.all()[id].get("map", false) else 5
	var p54 := Tidings.pick(g)
	_ok(not Tidings.all()[p54].get("map", false), "day %d: the pick is no map tiding (%s)" % [Saga.ASC_END, p54])
	g.day = Saga.MAP_FROM
	var p6 := Tidings.pick(g)
	_ok(Tidings.all()[p6].get("map", false), "day %d: a map tiding can come (%s)" % [Saga.MAP_FROM, p6])

	# 3. never the same tiding two days running (after a full round every count is equal)
	_setup(1)
	var last := ""
	var twice := []
	for d in range(1, 110):
		g.day = 6 + d % 48
		var id := Tidings.pick(g)
		if id == last:
			twice.append("%d:%s" % [d, id])
		Tidings.send(g, id)
		last = id
	_ok(twice.is_empty(), "109 tidings in a row, none twice running %s" % [twice])

	# 4. moods (22 Dec 2026): a boon and a bane side by side; a new boon replaces the boon, a bane only the bane; a
	# default bane never wipes out a paid boon; kept across a save; an old save's single mood is split
	_setup(20)
	var mf: Dictionary = Tidings.send(g, "festival")
	Tidings.answer(g, mf, 0)
	var prod1 := Saga.bonus(g, "production")
	var ms: Dictionary = Tidings.send(g, "smith")
	Tidings.answer(g, ms, 0)
	print("      festival production x%.2f, then the smith: production x%.2f attack x%.2f (a new boon replaces the boon)" % [prod1,
			Saga.bonus(g, "production"), Saga.bonus(g, "attack")])
	_ok(is_equal_approx(prod1, 1.15) and is_equal_approx(Saga.bonus(g, "attack"), 1.08) and is_equal_approx(Saga.bonus(g, "production"), 1.0),
			"moods: festival x1.15, then the smith's boon x1.08 replaces it")
	g.clock += 22 * 60   # the first hour's two letters come 22 minutes apart: the second left alone, its default a bane
	var mdr: Dictionary = Tidings.send(g, "drought")
	mdr["tiding"]["until"] = int(g.clock)
	Tidings.tick(g)
	print("      the drought's default 22 min later: attack x%.2f production x%.2f, %s" % [Saga.bonus(g, "attack"), Saga.bonus(g, "production"),
			Tidings.mood_line(g)])
	_ok(int(mdr["tiding"]["answer"]) == 99 and is_equal_approx(Saga.bonus(g, "attack"), 1.08) and is_equal_approx(Saga.bonus(g, "production"), 0.85),
			"a default bane sits beside the paid boon (attack x1.08 kept, production x0.85)")
	_ok(Tidings.mood_line(g).contains("+8%") and Tidings.mood_line(g).contains("-15%"), "the Season panel's mood line shows both")
	var mfg: Dictionary = Tidings.send(g, "fog")   # "Wait it out": defence x1.08, a bane
	Tidings.answer(g, mfg, Tidings.all()["fog"]["opts"].size() - 1)
	_ok(is_equal_approx(Saga.bonus(g, "attack"), 1.08) and is_equal_approx(Saga.bonus(g, "production"), 1.0) and is_equal_approx(Saga.bonus(g, "defence"), 1.08),
			"a new bane replaces only the bane (defence x%.2f, production x%.2f, attack x%.2f)" % [Saga.bonus(g, "defence"), Saga.bonus(g, "production"), Saga.bonus(g, "attack")])
	g.save_game()
	g._reset()
	g.load_game()
	g.tut = -1
	_ok(is_equal_approx(Saga.bonus(g, "attack"), 1.08) and is_equal_approx(Saga.bonus(g, "defence"), 1.08),
			"both moods are kept across a save (attack x%.2f, defence x%.2f)" % [Saga.bonus(g, "attack"), Saga.bonus(g, "defence")])
	g.clock += Tidings.MOOD_SECS + 61
	Tidings.tick(g)
	_ok(is_equal_approx(Saga.bonus(g, "attack"), 1.0) and g.saga["tidings"]["mood"].is_empty() and Tidings.mood_line(g) == "",
			"and they end after %d h" % (Tidings.MOOD_SECS / 3600))
	g.saga["tidings"]["mood"] = {"mods": {"attack": 1.08, "production": 0.9}, "until": int(g.clock) + 3600}   # a save before 22 Dec
	Saga.fix(g.saga)
	var mo: Dictionary = g.saga["tidings"]["mood"]
	_ok(mo.has("boon") and mo.has("bane") and is_equal_approx(Saga.bonus(g, "attack"), 1.08) and is_equal_approx(Saga.bonus(g, "production"), 0.9),
			"an old save's single mood becomes a boon and a bane %s" % [mo])
	g.saga["tidings"]["mood"] = {"mods": {"faith": 1.2}, "until": int(g.clock) + 3600}   # not yet fixed: still read
	_ok(is_equal_approx(Saga.bonus(g, "faith"), 1.2), "an unconverted old mood still counts (faith x%.2f)" % Saga.bonus(g, "faith"))

	# 5. a letter left alone while away for days (time away in steps): its default bane starts when it ran out
	_setup(20)
	var md: Dictionary = Tidings.send(g, "drought")
	g.save_game()
	var sv = bytes_to_var(FileAccess.get_file_as_bytes("user://save.dat"))
	if typeof(sv) == TYPE_DICTIONARY and sv.has("time"):
		sv["time"] = float(sv["time"]) - 2.5 * 86400.0
		var w0 := FileAccess.open("user://save.dat", FileAccess.WRITE)
		w0.store_buffer(var_to_bytes(sv))
		w0.close()
		g._reset()
		g.load_game()
		g.tut = -1
		var back: Dictionary = {}
		for m2 in g.mail:
			if int(m2["id"]) == int(md["id"]):
				back = m2
		var mood: Dictionary = g.saga["tidings"]["mood"]
		print("      2.5 days away: drought answer %s, mood %s, clock %d" % [back.get("tiding", {}).get("answer", "?"), mood, int(g.clock)])
		_ok(not back.is_empty() and int(back["tiding"]["answer"]) == 99, "a drought left alone while away: its default happened")
		_ok(mood.is_empty() or int(mood.get("bane", {}).get("until", 0)) <= int(back["tiding"]["until"]) + Tidings.MOOD_SECS + 120,
				"its bane lasts 12 h from the letter's end, not from coming back")
	else:
		print("      (save is not a text Dictionary: away check skipped)")

	# 6. betrayal timing
	for case in ["after", "other", "during"]:
		_setup(44)
		_war(["war", "war", "wary"])
		Saga._tick_rivals(g)
		var rs: Dictionary = g.saga["rivals"][0]
		rs["truce"] = true
		g.saga["war"]["truce"][0] = int(g.clock) + 3600
		if case == "after":
			g.clock += 3700
		var who: String = Season.RIVALS[1 if case == "other" else 0]["name"]
		g.saga["caravan"] = {"site": "x", "until": int(g.clock) + 3600, "raid": true, "who": who}
		Saga.event_loot(g, {"event": "caravan", "level": 5})
		var want := "betray" if case == "during" else "ally"
		_ok(Saga.rival_ending(g, 0) == want and (case != "other" or Saga.rival_ending(g, 1) != "betray"),
				"caravan raided %s the truce: the Covenant's ending %s (want %s), Moon %s" % [case, Saga.rival_ending(g, 0), want, Saga.rival_ending(g, 1)])

	# 7. a truce taken while its siege is on lifts that siege; another alliance's siege stays
	for case in ["own", "other"]:
		_setup(44)
		_war(["war", "war", "wary"])
		var site := ""
		for id in Saga.map:
			if Saga.map[id]["kind"] == "shrine":
				site = id
				break
		g.site_state(site)["held"] = true
		g.saga["siege"] = {"site": site, "r": 0 if case == "own" else 1, "ends": int(g.clock) + 7200, "last": false}
		var tm := {"truce": {"r": 0, "cost": {"grain": 10}, "day": g.day, "answer": ""}, "read": false}
		var why := Saga.answer_truce(g, tm, true)
		_ok(why == "" and (g.saga["siege"].is_empty() == (case == "own")), "truce with the Covenant, %s siege: siege %s" % [case, g.saga["siege"]])
		if case == "other":   # the Moon's siege falls in its time; the truce holds for the Covenant
			g.clock += 7300
			Saga._tick_war(g)
			_ok(not g.held(site) and Saga.in_truce(g, 0), "the Moon's siege fell; the Covenant still in truce")

	# 8. an alliance's story across a save
	_setup(40)
	_war(["war", "wary", "wary"])
	Saga._tick_rivals(g)
	g.day = 43
	Saga._tick_rivals(g)
	g.saga["rivals"][0]["broke"] = 2
	g.save_game()
	g._reset()
	g.load_game()
	g.tut = -1
	var rs8: Dictionary = g.saga["rivals"][0]
	_ok(int(rs8["start"]) == 40 and int(rs8["ch"]) == 2 and int(rs8["broke"]) == 2, "the story across a save: start %d, part %d, broke %d" % [int(rs8["start"]), int(rs8["ch"]), int(rs8["broke"])])
	var n0: int = g.mail.size()
	for d in range(44, 56):
		g.day = d
		Saga._tick_rivals(g)
	_ok(rs8["end"] == "defeat" and g.mail.size() - n0 == 2, "and it ends as %s with %d more letters" % [rs8["end"], g.mail.size() - n0])

	# 8b. a story that starts late (22 Dec 2026): told faster, every letter before the end on day RIVAL_END
	for start in [40, 47, 52, 53, 54, 55]:
		_setup(start)
		_war(["war", "wary", "wary"])
		var n1: int = g.mail.size()
		var days_of := PackedStringArray()
		for d in range(start, 57):
			g.day = d
			var before: int = g.mail.size()
			Saga._tick_rivals(g)
			for i in g.mail.size() - before:
				days_of.append(str(d))
		var rs9: Dictionary = g.saga["rivals"][0]
		var want: int = {40: 4, 47: 4, 52: 4, 53: 3, 54: 2, 55: 0}[start]
		print("      story from day %d: letters on days %s, end %s" % [start, ",".join(days_of), rs9["end"]])
		_ok(g.mail.size() - n1 == want and (want == 0 or days_of[days_of.size() - 1] == str(SagaTwo.RIVAL_END)) and \
				(want < 3 or days_of[days_of.size() - 2] != str(SagaTwo.RIVAL_END)),
				"a story from day %d: %d letters, the parts before day %d's end" % [start, g.mail.size() - n1, SagaTwo.RIVAL_END])

	# 9. a tiding read but not answered stays in the mailbox while 45 read letters come after it (MAIL_KEEP 40)
	_setup(45)
	var mk: Dictionary = Tidings.send(g, "merchant")
	mk["read"] = true
	for i in 45:
		g.send_mail("x", "y")["read"] = true
	_ok(g.mail.has(mk) and Tidings.buttons(g, mk).size() == 2, "a read, unanswered tiding is kept among %d letters" % g.mail.size())
	Tidings.answer(g, mk, 1)
	for i in 3:
		g.send_mail("x", "y")["read"] = true
	_ok(not g.mail.has(mk), "once answered it can go like any read letter")

	print("QA38T PASS" if fails == 0 else "QA38T FAIL (%d)" % fails)
	quit(1 if fails else 0)
	return true
