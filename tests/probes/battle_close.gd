extends SceneTree
## Closing the app in a real battle on screen (not shipped): every kind of battle, closed at the very start, in the
## middle, in the last blows and on the VICTORY / DEFEAT banner, reopened many times; then once more to the end.
## Nothing may come back fresh (foes or troops), no troop may be doubled or lost, the loot is paid once.
## Also a defence closed and reopened after 5 and after 11 minutes (BATTLE_WAITS is 10).
## godot --headless --path . --fixed-fps 30 -s tests/probes/battle_close.gd   Prints BATTLECLOSE PASS / FAIL.
## Deletes user://save.dat.

const KINDS := ["lair", "ruin", "behemoth", "pass", "shrine", "gate", "heart", "city", "defend"]
const SENT := {"Militia": 37, "Slinger": 13, "Knights": 4, "Longbows": 60}
var g: Node
var fails := 0
var checks := 0
var bf: Node


func _ok(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _initialize() -> void:
	_run.call_deferred()


func _count() -> int:
	var n := 0
	for d in [g.army, g.wounded, g.pending_battle.get("player", {}) if g.pending_battle.get("defend", false) else {}]:
		for t in d:
			n += int(d[t])
	for m in g.marches:
		for t in m["units"]:
			n += int(m["units"][t])
	return n


func _realm(strong: bool) -> void:
	g._reset()
	g.tut = -1
	g.playing = true
	g.day = 30
	g.clock = 500000.0
	g.buildings["sanctum"] = 20
	g.buildings["hospital"] = 5
	g.faith_total = UnitDefs.STAGE_FAITH[4] + 10
	g.set_domain("ember")
	for t in g.army:
		g.army[t] = 0
	for t in SENT:
		g.army[t] = int(SENT[t]) * (4 if strong else 1) + 5


func _open() -> void:
	bf = load("res://scenes/game/Battlefield.tscn").instantiate()
	root.add_child(bf)
	current_scene = bf
	for i in 3:
		await process_frame


func _close_and_reopen(kind: String, n0: int) -> Dictionary:
	var st: Dictionary = g.battle_state.call() if g.battle_state.is_valid() else {}
	g.save_game()
	bf.free()
	bf = null
	g.battle_state = Callable()
	g.pending_battle = {}
	_ok(g.load_game(), kind + ": the save loads")
	_ok(_count() == n0, "%s: closed, troops %d -> %d" % [kind, n0, _count()])
	if kind == "defend":
		_ok(not g.raid.is_empty() and g.raid.has("fought") == (not st.is_empty()), kind + ": the raid waits with its fight")
		g.start_defence()
	else:
		_ok(g.marches.size() == 1 and g.marches[0]["phase"] == "battle", kind + ": the march still fights")
		g.start_battle(g.marches[0])
	var left: Dictionary = g.pending_battle.get("left", {})
	if not st.is_empty():
		var fresh := false
		for side in ["mine", "foes"]:
			for t in left.get(side, {}):
				if int(left[side][t][0]) > int(st[side].get(t, [0])[0]):
					fresh = true
					print("    %s %s %s: %d at the close, %d on reopening" % [kind, side, t, int(st[side].get(t, [0])[0]), int(left[side][t][0])])
		_ok(not fresh, kind + ": nobody comes back fresh")
	await _open()
	return st


func _run() -> void:
	g = root.get_node("Game")
	Engine.time_scale = 4.0
	for kind in KINDS:
		for when in ["start", "middle", "end"]:
			_realm(kind != "behemoth" and kind != "heart")
			var res0: Dictionary = g.resources.duplicate()
			var n0 := _count()
			var m := {}
			if kind == "defend":
				g.raid = {"lord": "lord0", "name": "QA", "level": 5, "army": {"Militia": 30, "Slinger": 10}, "arrive": g.clock}
				g.start_defence()
			else:
				m = g.send_march("attack", "qa_" + kind, SENT.duplicate(), true,
						PackedVector2Array([Vector2.ZERO, Vector2(5, 0)]), {"level": 6, "site_kind": kind, "tier": 1})
				for i in 50:
					if m["phase"] == "out":
						g._tick_marches(1.0)
				g.start_battle(m)
			await _open()
			var closes := 0
			var frames := 0
			var t_over := -1
			while frames < 30 * 240:
				await process_frame
				frames += 1
				if not is_instance_valid(bf):
					break
				var over: bool = bf.over
				if over and t_over < 0:
					t_over = frames
				var close := false
				match when:
					"start": close = frames == 1 or frames == 2 or frames == 5
					"middle": close = frames % 150 == 75 and closes < 6
					"end": close = over and frames - t_over in [2, 20, 40]
				if close:
					await _close_and_reopen(kind, n0)
					closes += 1
					if not over and is_instance_valid(bf) and bf.over:
						pass
					continue
				if over and frames - t_over > 60:
					break
			_ok(is_instance_valid(bf) and bf.over, "%s/%s: the battle ends (%d closes, %d frames)" % [kind, when, closes, frames])
			if not is_instance_valid(bf):
				continue
			var won: bool = bf._won
			# what "Return to map" does, without loading the world map over the probe's made-up places
			var survivors := {}
			var st: Dictionary = bf._state()
			for t in st["mine"]:
				survivors[t] = mini(int(bf._sent.get(t, 0)), int(st["mine"][t][0]))
			g.finish_battle(won, survivors, is_instance_valid(bf.hero) and bf.hero.alive)
			bf.free()
			bf = null
			current_scene = null
			for i in 300:
				g._tick_marches(1.0)
			var n1 := _count()
			_ok(n1 <= n0, "%s/%s: troops %d -> %d after %s" % [kind, when, n0, n1, "victory" if won else "defeat"])
			_ok(g.pending_battle.is_empty() and g.marches.is_empty() and g.raid.is_empty(),
					"%s/%s: nothing left over (marches %d, raid %s)" % [kind, when, g.marches.size(), g.raid])
			var gain := {}
			for r in g.resources:
				gain[r] = int(g.resources[r]) - int(res0.get(r, 0))
			print("%-9s %-6s %s, closed %d times, troops %d -> %d, gain %s" % [kind, when, "won " if won else "lost", closes, n0, n1, gain])
	# a defence closed for 5 and for 11 minutes
	for away in [300, 660]:
		_realm(true)
		var n0 := _count()
		g.raid = {"lord": "lord0", "name": "QA", "level": 5, "army": {"Militia": 30, "Slinger": 10}, "arrive": g.clock}
		g.start_defence()
		await _open()
		for i in 200:
			await process_frame
		var st: Dictionary = g.battle_state.call()
		g.save_game()
		bf.free()
		g.battle_state = Callable()
		g.pending_battle = {}
		var b := FileAccess.get_file_as_bytes(g.SAVE_PATH)
		var d: Dictionary = bytes_to_var(b)
		d["time"] = float(d["time"]) - away
		var fw := FileAccess.open(g.SAVE_PATH, FileAccess.WRITE)
		fw.store_buffer(var_to_bytes(d))
		fw.close()
		_ok(g.load_game(), "defence away %d s: loads" % away)
		if away < 600:
			_ok(g.raid.has("fought") and float(g.raid["arrive"]) <= g.clock, "defence away %d s: it waits for you" % away)
			_ok(_count() == n0, "defence away %d s: troops %d -> %d" % [away, n0, _count()])
		else:
			_ok(g.raid.is_empty() and not g.defence_result.is_empty(), "defence away %d s: the garrison fought it out (%s)" % [away, g.defence_result.get("won", "?")])
			_ok(_count() <= n0, "defence away %d s: troops %d -> %d" % [away, n0, _count()])
			var mine := 0
			for t in st["mine"]:
				mine += int(st["mine"][t][0])
			print("defence away 660 s: %d standing at the close, %d after; won %s" % [mine, _count(), g.defence_result.get("won", "?")])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.SAVE_PATH))
	print("BATTLECLOSE %s (%d checks, %d failed)" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit()
