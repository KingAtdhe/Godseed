extends SceneTree
## Do the odds tell the truth (not shipped)? Real battles at a range of strengths: each row fights one army against
## another grown to `ratio` of its strength (Game.strength), and the table gives the mean margin (our share of health
## left after a win, minus theirs after a loss) and the ratio at which the fight is even: 1.00 = the weights are true.
## timeout 540 godot --headless --path . --fixed-fps 30 -s tests/probes/truth_probe.gd
##   ONLY=size,class,tier,hollow,god,champ,horde   MATCH=<text>   RATIOS=0.6,0.8,1.0,1.25,1.6,2.0   SEEDS=1
const T2 := {"Spearmen": 8, "Bowmen": 6, "Lancers": 4}
const T3 := {"Shieldwardens": 8, "Longbows": 6, "Knights": 4}
const T4 := {"Templars": 8, "Arbalests": 6, "DreadRiders": 4}
const T5 := {"Godguard": 8, "Starshot": 6, "Paragons": 4}
var rows: Array = []
var cur := {}
var g: Node
var f := 0
var t0 := 0
var ready_ := false
var hp0 := [0.0, 0.0]
var res := {}
var most := 0
var wall := 0


func _grow(a: Dictionary, k: float) -> Dictionary:
	var out := {}
	for t in a:
		out[t] = maxi(1, int(round(int(a[t]) * k))) if not UnitDefs.is_boss(t) else 1
	return out


func _row(label: String, p: Dictionary, e: Dictionary, o := {}) -> void:
	if OS.get_environment("MATCH") != "" and not label.contains(OS.get_environment("MATCH")):
		return
	var rs := OS.get_environment("RATIOS") if OS.get_environment("RATIOS") != "" else "0.6,0.8,1.0,1.25,1.6,2.0"
	for r in rs.split(","):
		for s in maxi(1, int(OS.get_environment("SEEDS"))):
			var d := {"label": label, "r": float(r), "seed": s, "p": p, "e": e, "lv": 9, "stage": 2, "body": "", "champ": "", "clv": 20, "stars": 3}
			d.merge(o, true)
			rows.append(d)


func _fill(only: String) -> void:
	var all := only == ""
	if all or only.contains("size"):   # the same army against itself at every size
		for n in [1.0, 3.0, 12.0]:
			_row("size %d T3 v the same" % int(18 * n), _grow(T3, n), T3)
	if all or only.contains("class"):
		for c in [["Shieldwardens", "infantry"], ["Longbows", "archers"], ["Knights", "cavalry"], ["Trebuchet", "siege"]]:
			var a := T3.duplicate()
			a[c[0]] = int(a.get(c[0], 0)) + 12
			_row("class T3 with more %s v T3" % c[1], a, T3)
	if all or only.contains("tier"):
		_row("tier T2 v T3", _grow(T2, 3), T3)
		_row("tier T4 v T3", _grow(T4, 3), T3)
		_row("tier T5 v T4", _grow(T5, 3), T4)
	if all or only.contains("hollow"):
		for k in [["lv 6", 6], ["lv 10", 10], ["lv 14", 14]]:
			_row("hollow T3 v lair %s" % k[0], _grow(T3, 3), g.garrison(k[1]), {"lv": k[1]})
		_row("hollow T4 v lair lv 10 x12", _grow(T4, 12), g.garrison(10), {"lv": 10})
		_row("hollow T4 v Gate", _grow(T4, 8), g.garrison(14, "pass"), {"lv": 14})
		_row("hollow T4 v Behemoth", _grow(T4, 8), g.garrison(12, "behemoth"), {"lv": 12})
	if all or only.contains("god"):
		for st in [1, 2, 3, 4]:
			_row("god stage %d, T%d" % [st, st + 1], _grow([T2, T2, T3, T4, T5][st], 5), [T2, T2, T3, T4, T5][st],
					{"stage": st, "body": OS.get_environment("BODY") if OS.get_environment("BODY") != "" else "Flameborn"})
	if all or only.contains("champ"):
		for c in [["Kael", 1, 1, T2], ["Kael", 20, 3, T3], ["Kael", 60, 5, T5], ["Lio", 20, 3, T3]]:
			_row("champ %s lv %d, %d stars" % [c[0], c[1], c[2]], _grow(c[3], 5), c[3], {"champ": c[0], "clv": c[1], "stars": c[2]})


func _initialize() -> void:
	wall = Time.get_ticks_msec()


func _hp(sc: Node, team: int) -> float:
	var hp := 0.0
	for u in sc._units(team, true):
		hp += u.hp
	return hp


func _start() -> void:
	cur = rows.pop_front()
	seed(cur["seed"] + 1)
	g._reset()
	g.tut = -1
	g.clock = 500000.0
	g.faith_total = UnitDefs.STAGE_FAITH[cur["stage"]] + 1
	g.buildings["sanctum"] = 25
	if cur["body"] != "":
		g.god_body = cur["body"]
	g.champs = {}
	if cur["champ"] != "":
		var c: Dictionary = Champions.new_entry()
		c["lv"] = cur["clv"]
		c["stars"] = cur["stars"]
		g.champs = {cur["champ"]: c}
	var want: float = g.strength(cur["p"]) * float(cur["r"])
	var e: Dictionary = cur["e"]
	var lo := 0.05
	var hi := 200.0
	for i in 30:
		var mid := sqrt(lo * hi)
		if g.strength(_grow(e, mid), cur["lv"]) < want:
			lo = mid
		else:
			hi = mid
	var foe := _grow(e, hi)
	cur["real"] = g.strength(foe, cur["lv"]) / g.strength(cur["p"])
	g.pending_battle = {"march_id": -1, "camp": "probe", "level": cur["lv"], "biome": "steppe", "site_kind": "lair", "name": "p", "tier": 1,
			"player": cur["p"].duplicate(), "hero": cur["body"] != "", "enemy": foe, "champion": cur["champ"],
			"foe_mods": {}, "army_mods": g.army_mods(cur["champ"])}
	ready_ = false
	t0 = f
	change_scene_to_file("res://scenes/game/Battlefield.tscn")


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		g = root.get_node("Game")
		_fill(OS.get_environment("ONLY"))
		Engine.time_scale = 2.0
		_start()
		return false
	var sc := current_scene
	if sc == null or sc.name != "Battlefield" or f - t0 < 3:
		return false
	if not ready_:
		ready_ = true
		for u in sc._units(0) + sc._units(1):
			u.position += Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
			u._cooldown = randf_range(0.0, 0.6)
		hp0 = [_hp(sc, 0), _hp(sc, 1)]
		most = maxi(most, sc._units(0).size() + sc._units(1).size())
		return false
	if sc.over or sc.time > 200.0:
		var m: float = _hp(sc, 0) / hp0[0] - _hp(sc, 1) / hp0[1]
		if not res.has(cur["label"]):
			res[cur["label"]] = []
		res[cur["label"]].append([cur["real"], m])
		if rows.is_empty() or rows[0]["label"] != cur["label"]:
			_print(cur["label"])
		if rows.is_empty():
			g.pending_battle = {}
			print("most units on the field %d, %d s" % [most, (Time.get_ticks_msec() - wall) / 1000])
			return true
		_start()
	return false


func _print(label: String) -> void:
	var a: Array = res[label]
	a.sort_custom(func(x, y): return x[0] < y[0])
	var line := ""
	for x in a:
		line += "  %.2f %+.2f" % [x[0], x[1]]
	# the even ratio: the mean of the crossings between neighbours
	var even := 0.0
	var n := 0
	for i in a.size() - 1:
		if a[i][1] * a[i + 1][1] <= 0.0 and a[i][1] != a[i + 1][1]:
			even += lerpf(a[i][0], a[i + 1][0], a[i][1] / (a[i][1] - a[i + 1][1]))
			n += 1
	print("%-34s even at %s |%s" % [label, "%.2f" % (even / n) if n > 0 else ("> all" if a[0][1] > 0 else "< all"), line])
