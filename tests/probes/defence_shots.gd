extends SceneTree
## City defence (not shipped): a rival lord's raid is announced on the world map, arrives, the defence battle is
## fought in front of your city, and the report shows. Screenshots of each.
## HORDE=1: a horde of the Hollow Tide on day 40 instead.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/defence_shots.gd
var out := OS.get_environment("SHOT_DIR")
var f := 0
var phase := "start"
var wait := 0
var game: Node


func _shot(tag: String) -> void:
	root.get_texture().get_image().save_png(out + "/defence_%s.png" % tag)
	print("shot ", tag)


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		game = root.get_node("Game")
		game._reset()
		game.tut = -1
		game.day = 6
		game.buildings["walls"] = 8
		for t in ["Militia", "Spearmen", "Slinger", "Bowmen", "Outrider"]:
			game.army[t] = 10
		if OS.get_environment("HORDE") != "":
			game.day = 40
			game.faith_total = 480000
			game.buildings["sanctum"] = 21
			for t in ["Templars", "Arbalests", "DreadRiders", "Godguard", "Starshot"]:
				game.army[t] = 60
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		phase = "raid"
		wait = 60
		return false
	if f > 20000:
		print("TIMEOUT ", phase)
		return true
	if wait > 0:
		wait -= 1
		return false
	var sc := current_scene
	if sc == null:
		return false
	match phase:
		"raid":
			game.clock = game.SHIELD_SECS + 100.0
			game._raid_next = game.clock - 1.0
			game._tick_raids(0.0)
			game.raid["arrive"] = game.clock + 3.0
			phase = "warned"
			wait = 20
		"warned":
			_shot("warning")
			phase = "battle"
		"battle":
			if sc.name == "Battlefield":
				if f % 60 == 0 and not get_meta("mid", false):
					set_meta("mid", true)
					_shot("battle_start")
					Engine.time_scale = 4.0
				if sc._return_btn and sc._return_btn.text == "Return to map":
					Engine.time_scale = 1.0
					_shot("battle_end")
					sc._return_btn.pressed.emit()
					phase = "report"
					wait = 60
		"report":
			if sc.name == "WorldMap":
				_shot("report")
				print("DEFENCE army ", game.army_size(), " wounded ", game.wounded, " resources ", game.resources)
				return true
	return false
