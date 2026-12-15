extends SceneTree
## The god in the city at every stage, with Aspect parts (not shipped).
## GOD=ember:1 picks the domain and body (0/1); stages 0-4 are shot in turn with Aspects A,A,A,A (B with :b).
## SHOT_DIR=out GOD=tide:1 xvfb-run -a godot --path . --resolution 1280x720 --fixed-fps 30 -s tests/probes/god_shots.gd
var f := 0
var out := OS.get_environment("SHOT_DIR")
var spec := OS.get_environment("GOD")
var dm := "ember"
var body_i := 0
var pick := 0
var st := 0
var t0 := 0


func _initialize() -> void:
	if spec != "":
		var p := spec.split(":")
		dm = p[0]
		body_i = int(p[1]) if p.size() > 1 else 0
		pick = 1 if p.size() > 2 and p[2] == "b" else 0


func _setup(stage: int) -> void:
	var game: Node = root.get_node("Game")
	game._reset()
	game.domain = dm
	game.god_body = UnitDefs.DOMAINS[dm]["bodies"][body_i]
	game.faith_total = UnitDefs.STAGE_FAITH[stage]
	game.buildings["sanctum"] = maxi(1, 5 * stage)
	game.tut = -1
	for s in range(1, stage + 1):
		game.aspects[s] = body_i if s == 2 else pick
	change_scene_to_file("res://scenes/city/City.tscn")


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		_setup(st)
		t0 = f
		return false
	var c := current_scene
	if c == null or c.name != "City":
		return false
	var k := f - t0
	if k == 12:
		var h: float = [8.0, 10.0, 12.0, 16.0, 22.0][st]
		c.cam.distance = [30.0, 32.0, 36.0, 48.0, 66.0][st]
		c.cam._zoom_target = c.cam.distance
		c.cam.look_at_point(Vector3(0, h * 0.5, 13.0))
	elif k == 40:
		var name := "god_%s_%d_%s_stage%d.png" % [dm, body_i, "b" if pick else "a", st]
		root.get_texture().get_image().save_png(out + "/" + name)
		print("shot ", name)
		st += 1
		if st > 4:
			return true
		_setup(st)
		t0 = f
	return false
