extends SceneTree
## City probe (not shipped): a new realm's city, then the same city grown (stage Sapling, levels raised, output
## waiting); builds, collects, researches and heals through Game, and checks the stage gate and march size.
## Screenshots of the overview and the cards.
## SHOT_DIR=out xvfb-run godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/city_probe.gd
var f := 0
var out := OS.get_environment("SHOT_DIR")
var game: Node
var c: Node
var started := false


func _shot(n: String) -> void:
	if out != "":
		root.get_texture().get_image().save_png(out + "/" + n + ".png")
		print("shot ", n)


func _physics_process(_d: float) -> bool:
	f += 1
	if not started:
		started = true
		game = root.get_node_or_null("Game")
		game._reset()
		change_scene_to_file("res://scenes/city/City.tscn")
		return false
	c = current_scene
	if c == null or c.name != "City":
		return false
	match f:
		30:
			_shot("c1_new_city")
			print("new realm: stage ", game.stage(), " sanctum ", game.level("sanctum"), " march cap ", game.march_cap(),
					" builders ", game.builders(), " cavalry trainable ", game.unlocked("Outrider"))
			# build: the Sanctum to 2 and a Hospital, then let time pass
			print("build sanctum: '", game.start_build("sanctum"), "'  hospital: '", game.start_build("hospital"), "'",
					"  third: '", game.start_build("academy"), "'")
			for i in 200:
				game._process(1.0)
			print("after 200 s: sanctum ", game.level("sanctum"), " hospital ", game.level("hospital"), " farm ready ",
					game.ready_output("farm"), " temple ready ", game.ready_output("temple"))
			var before: int = game.resources["grain"]
			print("collect all: ", game.collect_all(), " grain ", before, " -> ", game.resources["grain"])
			# stage gate: Faith alone does not open Sapling
			game.faith_total = 3000
			print("faith 3000, sanctum ", game.level("sanctum"), ": stage ", game.stage())
			game.buildings["sanctum"] = 5
			print("sanctum 5: stage ", game.stage(), " (Sapling), sanctum cap ", game.sanctum_cap())
			# grown city
			for id in ["farm", "lumbercamp", "temple", "barracks", "archeryrange", "warcamp", "walls"]:
				game.buildings[id] = 4
			for id in ["academy", "quarry", "stables", "storehouse", "watchtower", "rallyhall"]:
				game.buildings[id] = 2
			game.buildings["hospital"] = 3
			print("research drill: '", game.start_research("drill"), "'")
			for i in 400:
				game._process(1.0)
			print("drill ", game.research.get("drill", 0), " attack x", game.bonus("attack"), " march cap ", game.march_cap())
			# wounded heal
			game.wounded = {"Militia": 5}
			var a0: int = game.army["Militia"]
			for i in 30:
				game._process(1.0)
			print("healed militia +", game.army["Militia"] - a0, " still wounded ", game.wounded)
			game.start_build("farm")
			game.stored["temple"] = 150.0
			game.changed.emit()
		60:
			_shot("c2_grown_city")
			c._open("farm")
		70:
			_shot("c3_farm_card")
			c._open("academy")
		80:
			_shot("c4_academy_research")
			c.cam.distance = 45.0
			c.cam._zoom_target = 45.0
			c.cam.look_at_point(Vector3(0, 0, 20))
			c._close()
		110:
			_shot("c5_close_up")
			return true
	return false
