extends SceneTree
## Saving, loading and time away, without any scene (not shipped): every saved field survives a round trip, long
## timers run through a night and days away, the calendar keeps up, the cap holds, time asleep in the background is
## counted, broken and foreign saves are refused. Prints SAVE PASS or SAVE FAIL. Deletes user://save.dat.
## godot --headless --path . -s tests/probes/save_probe.gd
const PATH := "user://save.dat"
var fails := PackedStringArray()


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails.append(what)


func _backdate(secs: float) -> void:
	var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(PATH))
	d["time"] = float(d["time"]) - secs
	_write(var_to_bytes(d))


func _write(b: PackedByteArray) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()


func _realm(g: Node) -> void:
	g._reset()
	g.tut = -1
	g.playing = true
	g.buildings = {"sanctum": 12, "farm": 10, "barracks": 10, "temple": 8}
	g.resources = {"grain": 500000, "timber": 500000, "stone": 500000, "ore": 500000, "faith": 100}
	g.faith_total = 30000
	g.clock = 40000.0


func _process(_d: float) -> bool:
	var g: Node = root.get_node("Game")
	# 1. round trip
	_realm(g)
	g.clock = 1234567.891
	g.save_game()
	var raw: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(PATH))
	_check(absf(float(raw["time"]) - Time.get_unix_time_from_system()) < 2.0 and raw["clock"] == 1234567.891,
			"times are saved to the second")
	_realm(g)
	g.army["Militia"] = 77
	g.ranks = {"tidecall": 3}
	g.mail = [{"id": 1, "at": 5.0, "day": 1, "title": "T", "text": "Line \"quoted\"\nnew", "loot": {}, "read": false,
			"claimed": false}]
	g.save_game()
	var want := {}
	for k in g.SAVED:
		want[k] = var_to_str(g.get(k))
	g._reset()
	_check(g.load_game(), "the save loads")
	var off := PackedStringArray()
	for k in g.SAVED:
		if var_to_str(g.get(k)) != want[k] and k not in ["clock", "_day_t", "_heal_t", "_upkeep_t", "_faith_t", "stored"]:
			off.append(k)
	_check(off.is_empty(), "every field survives a round trip " + ", ".join(off))
	# 2. a 20-hour build over a night and a day (it stood still after 8 hours before)
	_realm(g)
	g.build_queue = [{"id": "sanctum", "to": 13, "left": 20 * 3600.0 * g.bonus("build_speed"), "total": 72000.0}]
	g.save_game()
	_backdate(21 * 3600.0)
	g.load_game()
	_check(g.level("sanctum") == 13 and g.build_queue.is_empty(), "a 20 h build is done after 21 h away")
	_check(absf(g.clock - 40000.0 - 75600.0) < 5.0, "the clock ran 21 h")
	# 3. the calendar
	_realm(g)
	g.day = 14
	g._day_t = 80000.0
	g.save_game()
	_backdate(2 * 86400.0)
	var t0 := Time.get_ticks_msec()
	g.load_game()
	_check(g.day == 16 and absf(g._day_t - 80000.0) < 5.0, "two days away are two season days (day %d, %.1f s)" % [g.day, g._day_t])
	print("  2 days away took %d ms here" % (Time.get_ticks_msec() - t0))
	_check(g.return_gift.is_empty(), "no Return Gift before 3 days")
	# 4. the cap and the Return Gift
	_realm(g)
	g.day = 14
	g.save_game()
	_backdate(10 * 86400.0)
	t0 = Time.get_ticks_msec()
	g.load_game()
	print("  the longest time away took %d ms here" % (Time.get_ticks_msec() - t0))
	_check(g.day == 17 and not g.return_gift.is_empty(), "10 days away count as 3, with the Return Gift")
	# 5. asleep in the background, not closed
	_realm(g)
	g.build_queue = [{"id": "farm", "to": 11, "left": 1800.0, "total": 1800.0}]
	g._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
	g._paused_at -= 3600.0
	g._notification(MainLoop.NOTIFICATION_APPLICATION_RESUMED)
	_check(g.away_owed > 3599.0 and g.level("farm") == 10, "no world map open: the hour is owed, not lost")
	g.save_game()
	g._reset()
	g.load_game()
	_check(g.level("farm") == 11 and g.away_owed == 0.0, "the owed hour survives a save and is played once")
	var c: float = g.clock
	g.settle_away()
	_check(g.clock == c, "nothing is played twice")
	# a defence battle on screen when the app closes (the whole army was lost before)
	_realm(g)
	g.clock = 400000.0
	g.army["Militia"] = 60
	var strong: int = g.army_size()
	for late in [false, true]:
		g.raid = {"lord": "lord0", "name": "Lord Hrafn", "level": 1, "army": {"Militia": 3}, "arrive": g.clock}
		g.start_defence()
		_check(g.army_size() == 0, "the home army stands in the defence")
		g.save_game()
		if late:
			_backdate(600.0)
		g.load_game()
		if late:
			_check(g.raid.is_empty() and g.defence_result.get("won", false) and g.army_size() > strong / 2,
					"closed for 10 min: the garrison has fought (%d of %d left)" % [g.army_size(), strong])
		else:
			_check(g.army_size() == strong and g.raid.get("name", "") == "Lord Hrafn" and g.raid["army"] == {"Militia": 3},
					"closed and reopened at once: army home, the same attack to fight again")
	# a field that grows back has its whole harvest at once, not only after the map is opened again
	_realm(g)
	g.sites["outer_node0"] = {"alive": false, "respawn": 0.5, "amount": 0, "held": false}
	g._process(1.0)
	var size := int(WorldGen.island().site("outer_node0")["size"])
	_check(g.sites["outer_node0"]["alive"] and int(g.sites["outer_node0"]["amount"]) == size and size > 0,
			"a field grown back holds %d (%d)" % [size, g.sites["outer_node0"]["amount"]])
	# 6. clock set back, broken and foreign saves
	_realm(g)
	g.save_game()
	_backdate(-5000.0)
	_check(g.load_game() and absf(g.clock - 40000.0) < 5.0, "a phone clock set back costs nothing")
	_write("{ broken".to_utf8_buffer())
	_check(not g.load_game() and g.save_summary() == "", "a broken save is refused, not crashed on")
	_realm(g)
	g.save_game()
	_write(FileAccess.get_file_as_bytes(PATH).slice(0, 700))
	_check(not g.load_game(), "half a save is refused, not crashed on")
	_realm(g)
	g.army["Militia"] = 55
	g.save_game()
	_write(var_to_str(bytes_to_var(FileAccess.get_file_as_bytes(PATH))).to_utf8_buffer())
	_check(g.load_game() and int(g.army["Militia"]) >= 55, "a text save from before 16 Dec 2026 still loads")
	_write(var_to_bytes({"version": 999}))
	_check(not g.load_game(), "a save from another version is refused")
	DirAccess.remove_absolute(PATH)
	print("SAVE ", "PASS" if fails.is_empty() else "FAIL " + ", ".join(fails))
	return true
