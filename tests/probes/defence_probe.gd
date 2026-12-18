extends SceneTree
## Plays city defences on the real battlefield without any input and prints who wins (not shipped):
## HORDE=1: the Hollow Tide's horde instead of a lord, with an Ascendant army.
## ROLLS=0.6,1.0,1.4 WALLS=15 godot --headless --path . --fixed-fps 30 -s tests/probes/defence_probe.gd
var rolls: PackedStringArray
var i := -1
var f := 0
var g: Node
var ratio := 0.0


func _physics_process(_d: float) -> bool:
	if g == null:
		g = root.get_node("Game")
		rolls = (OS.get_environment("ROLLS") if OS.get_environment("ROLLS") != "" else "0.6,1.0,1.4").split(",")
		return _next()
	f += 1
	var bf := current_scene
	if bf == null or bf.name != "Battlefield":
		return false
	if f % 30 == 0 and f > 60:
		var a: int = bf._units(0, true).size()
		var b: int = bf._units(1, true).size()
		if a == 0 or b == 0 or f > 30 * 240:
			var sent: int = bf._sent.values().reduce(func(x, y): return x + y, 0)
			print("  share %s, ratio %.2f: %s after %d s, ours %d of %d left, theirs %d" % [rolls[i], ratio, "WON" if b == 0 else ("LOST" if a == 0 else "undecided"),
					f / 30, bf._heads(0), sent, bf._heads(1)])
			return _next()
	return false


func _next() -> bool:
	i += 1
	if i >= rolls.size():
		return true
	f = 0
	seed(i)
	g._reset()
	g.tut = -1
	g.clock = 500000.0
	g.faith_total = 130000
	g.day = 25
	g.buildings["walls"] = int(OS.get_environment("WALLS")) if OS.get_environment("WALLS") != "" else 15
	for t in g.TROOPS:
		g.army[t] = 0
	g.army.merge({"Knights": 60, "Templars": 60, "Longbows": 60, "Arbalests": 40, "Shieldwardens": 60, "Trebuchet": 12}, true)
	var lv: int = g.lord_level("outer")
	g.raid = {"lord": "lord0", "name": "Lord Hrafn", "level": lv, "army": g.raid_army(lv, float(rolls[i])), "arrive": g.clock}
	if OS.get_environment("HORDE") != "":
		g.day = 38
		g.faith_total = 480000
		g.buildings["sanctum"] = 21
		for t in g.TROOPS:
			g.army[t] = 0
		g.army.merge({"Templars": 120, "Arbalests": 90, "DreadRiders": 70, "SiegeTower": 20, "Godguard": 120, "Starshot": 80, "Paragons": 60}, true)
		g.raid = {"lord": "hollow", "name": Season.HORDE, "level": Season.HORDE_LEVEL, "army": g.horde(float(rolls[i])), "arrive": g.clock}
	if OS.get_environment("TIDE_DAY") != "":   # the last horde, with the Behemoth
		g.day = int(OS.get_environment("TIDE_DAY"))
		g.raid["army"] = g.horde(float(rolls[i]))
	ratio = g.strength(g.raid["army"], int(g.raid["level"])) / g.defence_strength()
	print("level %d, odds: %d, %s" % [lv, g.raid_odds_level(), g.raid["army"]])
	g.start_defence()
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	return false
