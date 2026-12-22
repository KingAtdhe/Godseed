extends SceneTree
## Writes a save fixture of the current version (not shipped): a realm on DAY (default 44) with the Saga, the day's
## tidings (one answered, one open), a champion part way through its oath, and the war declared. Copies user://save.dat to
## OUT (default tests/fixtures/saves/fixture.dat). Used for oldsave_probe after a change of the save's shape.
## XDG_DATA_HOME=/tmp/x DAY=44 OUT=tests/fixtures/saves/main_r37_day44.dat godot --headless --path . -s tests/probes/fixture_save.gd
var f := 0


func _process(_d: float) -> bool:
	f += 1
	if f != 3:
		return false
	var g: Node = root.get_node("Game")
	var day := int(OS.get_environment("DAY")) if OS.get_environment("DAY") != "" else 44
	seed(5)
	g._reset()
	g.new_game()
	g.tut = -1
	g.set_domain("tide")
	g.champion = Tutorial.first_champion("tide")
	g.champs = {g.champion: Champions.new_entry()}
	g.champs[g.champion]["oath_n"] = 2
	g.day = day
	g.clock = day * 86400.0 + 3600.0
	g.buildings["sanctum"] = 18
	g.faith_total = 300000
	g.army["Militia"] = 60
	g.army["Spearmen"] = 80
	g.resources = {"grain": 90000, "timber": 90000, "stone": 50000, "ore": 9000, "faith": 5000}
	g.saga = Saga.fresh()
	var ids: Array = Tidings.POOL.keys()
	var m1: Dictionary = Tidings.send(g, ids[0])
	Tidings.answer(g, m1, 0)
	Tidings.send(g, ids[1])
	g.saga["war"]["declared"] = true
	g.saga["war"]["stance"] = ["war", "wary", "wary"]
	g.saga["stats"] = {"hunt": 40, "lord_win": 12, "tiding": 9}
	g.saga["chain"] = {"tide": {"step": 3, "n": 1}}
	g.save_game()
	var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "tests/fixtures/saves/fixture.dat"
	var b := FileAccess.get_file_as_bytes("user://save.dat")
	var w := FileAccess.open("res://" + out, FileAccess.WRITE)
	w.store_buffer(b)
	w.close()
	print("FIXTURE written %s, %d bytes, day %d" % [out, b.size(), day])
	return true
