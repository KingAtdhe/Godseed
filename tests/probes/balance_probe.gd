extends SceneTree
## Balance probe (not shipped): fights controlled camp battles headless and prints who wins, how fast and with how
## much health left. Every matchup runs from both sides, so the defender's edge cancels out.
##   triangle: equal-cost tier 1 groups (infantry > cavalry > archers > infantry should hold)
##   tiers:    equal-cost tier 2 vs tier 1, tier 3 vs tier 2
##   lairs:    a 40-troop mixed army of the tier a player has by then against Hollow lairs of rising level
## timeout 3000 godot --headless --path . --fixed-fps 60 -s tests/probes/balance_probe.gd   (ONLY=triangle,tiers,lairs)
var f := 0
var game: Node
var queue: Array = []          # [label, player dict, enemy dict, side ("A" = first army is the player)]
var cur: Array = []
var t0 := 0
var results := {}


func _mix(tier_names: Array, n: int) -> Dictionary:
	# 40% infantry, 30% archers, 30% cavalry of the given tier's troops
	return {tier_names[0]: int(n * 0.4), tier_names[1]: int(n * 0.3), tier_names[2]: n - int(n * 0.4) - int(n * 0.3)}


func _both(label: String, a: Dictionary, b: Dictionary) -> void:
	queue.append([label, a, b, "A"])
	queue.append([label, b, a, "B"])


func _start() -> void:
	cur = queue.pop_front()
	game.pending_battle = {"march_id": -1, "camp": "probe", "level": 12 if cur[0].begins_with("Behemoth") else 5,
			"biome": "steppe", "site_kind": "behemoth" if cur[0].begins_with("Behemoth") else "lair",
			"name": cur[0], "tier": 1, "player": cur[1], "hero": false, "enemy": cur[2], "champion": ""}
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	t0 = f


func _hp(sc: Node, team: int) -> float:
	var hp := 0.0
	var mx := 0.0
	for u in sc._units(team, true):
		hp += u.hp
		mx += u.max_hp
	return hp


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		game = root.get_node("Game")
		game._reset()
		var only := OS.get_environment("ONLY")
		if only == "" or only.contains("triangle"):
			_both("Militia v Outrider (inf > cav)", {"Militia": 9}, {"Outrider": 8})
			_both("Outrider v Slinger (cav > arch)", {"Outrider": 8}, {"Slinger": 8})
			_both("Slinger v Militia (arch > inf)", {"Slinger": 8}, {"Militia": 9})
			_both("T2: Spearmen v Lancers (inf > cav)", {"Spearmen": 9}, {"Lancers": 8})
			_both("T2: Lancers v Bowmen (cav > arch)", {"Lancers": 8}, {"Bowmen": 8})
			_both("T2: Bowmen v Spearmen (arch > inf)", {"Bowmen": 8}, {"Spearmen": 9})
		if only == "" or only.contains("tiers"):
			_both("T2 v T1 equal cost (Spearmen 6 v Militia 10)", {"Spearmen": 6}, {"Militia": 10})
			_both("T3 v T2 equal cost (Shieldwardens 6 v Spearmen 10)", {"Shieldwardens": 6}, {"Spearmen": 10})
		if only == "" or only.contains("lairs"):
			var t1 := ["Militia", "Slinger", "Outrider"]
			var t2 := ["Spearmen", "Bowmen", "Lancers"]
			var t3 := ["Shieldwardens", "Longbows", "Knights"]
			for row in [[1, t1], [3, t1], [5, t1], [5, t2], [7, t2], [9, t2], [9, t3], [11, t3]]:
				queue.append(["Lair Lv %d v 30 %s-tier mix" % [row[0], row[1][0]], _mix(row[1], 30),
						game.garrison(row[0], "lair"), "L"])
		if only == "" or only.contains("boss"):
			# the hollow_shots Behemoth test: a T4 army of 34 against today's Behemoth lair
			queue.append(["Behemoth v 34 T4 (hollow_shots army)", {"Templars": 10, "Arbalests": 8, "DreadRiders": 6,
					"Shieldwardens": 10}, game.garrison(12, "behemoth"), "L"])
		Engine.time_scale = 3.0
		_start()
		return false
	var sc := current_scene
	if sc == null or sc.name != "Battlefield" or f - t0 < 5:
		return false
	if sc.over or sc.time > 240.0:
		var won: bool = sc._won and sc.over
		var left := _hp(sc, 0 if won else 1)
		var start := 0.0
		var label: String = cur[0]
		var side: String = cur[3]
		var first_won := won if side != "B" else not won
		var line := "%-52s %s  %5.1fs  winner keeps %4.0f hp, %d units" % [label + (" [" + side + "]"),
				("TIMEOUT" if not sc.over else ("first army wins" if first_won else "second army wins")),
				sc.time, left, sc._units(0 if won else 1, true).size()]
		if side == "L":
			line = "%-52s %s  %5.1fs  ours left %d" % [label, "WIN " if won else "LOSS", sc.time, sc._units(0, true).size()]
		print(line)
		if queue.is_empty():
			game.pending_battle = {}
			return true
		_start()
	return false
