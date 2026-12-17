extends SceneTree
## Texture-size check (not shipped): how big models get on a phone screen at the closest zoom the game allows.
## Units in rows of four, seen by the battle camera at its nearest (8 m), frozen in one pose; then city buildings and
## the plaza god at the city's nearest (25 m) and world sites at the world's nearest (14 m). Every run gives the same
## frames, so a shot before and one after an import change can be laid side by side.
## SHOT_DIR=out [ONLY=units|city|world] [IDS=Aldric,Knights] xvfb-run -a godot --path . --resolution 1920x1080
## --fixed-fps 30 -s tests/probes/size_shots.gd
const UNITS := ["Militia", "Spearmen", "Templars", "Godguard", "Knights", "Paragons", "Outrider", "DreadRiders",
		"Longbows", "Starshot", "Slinger", "Sunguard", "Catapult", "TitanEngine", "Husk", "HollowKnight",
		"Aldric", "Dorran", "Seraphine", "Morvane", "Flameborn", "Kilnwalker", "Sunknight", "Wraithlord"]
const CITY := ["sanctum", "barracks", "temple", "farm", "greatforge", "market"]
var steps: Array = []
var wait := 4
var out := OS.get_environment("SHOT_DIR")
var stage: Node3D


func _initialize() -> void:
	var only := OS.get_environment("ONLY")
	if only in ["", "units"]:
		var ids := Array(UNITS)
		if OS.get_environment("IDS") == "all":
			ids = UnitDefs.TROOPS.keys() + UnitDefs.CHAMPIONS.keys() + UnitDefs.HOLLOW.keys()
			for d in UnitDefs.DOMAIN_ORDER:
				ids += [UnitDefs.DOMAINS[d]["sapling"]] + UnitDefs.DOMAINS[d]["bodies"]
		elif OS.get_environment("IDS") != "":
			ids = Array(OS.get_environment("IDS").split(","))
		for i in range(0, ids.size(), 4):
			steps.append([_row.bind(ids.slice(i, i + 4)), 3, "unit_%02d" % (i / 4)])
	if only in ["", "city"]:
		steps.append([_city, 20, ""])
		for id in CITY:
			steps.append([_city_at.bind(id), 4, "city_" + id])
		steps.append([_look.bind(Vector3(0, 0, 13), 25.0), 4, "city_god"])
		steps.append([_look.bind(Vector3(0, 0, 58), 25.0), 4, "city_gate"])
	if only in ["", "world"]:
		steps.append([change_scene_to_file.bind("res://scenes/world/WorldMap.tscn"), 20, ""])
		for k in ["home", "lair", "node", "pass", "shrine", "heart"]:
			steps.append([_site.bind(k), 6, "world_" + k])


func _row(ids: Array) -> void:
	if stage:
		stage.queue_free()
	stage = Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.45, 0.5, 0.55)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.75)
	e.ambient_light_energy = 0.7
	env.environment = e
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.shadow_enabled = true
	stage.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	pm.material = GroundMat.make("grass")
	g.mesh = pm
	stage.add_child(g)
	var cam := RTSCamera.new()
	cam.distance = cam.min_distance
	stage.add_child(cam)
	cam.current = true
	for i in ids.size():
		var u := UnitDefs.make(ids[i]) as Unit
		if u == null:
			print("NO UNIT ", ids[i])
			continue
		stage.add_child(u)
		u.position = Vector3((i - (ids.size() - 1) * 0.5) * 2.3, 0, 0)
		u.rotation.y = PI * 0.9
		if u.anim and u.has_state("Attack"):
			u.play("Attack", 0.0)
			u.anim.seek(u.clip_length("Attack") * 0.3, true)
			u.anim.pause()
	print("row ", ids)


func _city() -> void:
	if stage:
		stage.queue_free()
		stage = null
	var g: Node = root.get_node("Game")
	g._reset()
	g.tut = -1
	g.faith_total = 500000
	g.god_body = UnitDefs.DOMAINS["ember"]["bodies"][0]
	for id in Buildings.DEFS:
		g.buildings[id] = 25
	g.buildings["market"] = 5
	g.buildings["farm"] = 5
	change_scene_to_file("res://scenes/city/City.tscn")


func _city_at(id: String) -> void:
	var p: Vector2 = current_scene.plots[id]["pos"] if current_scene.plots.has(id) else Vector2.ZERO
	_look(Vector3(p.x, 0, p.y + 2), 25.0)


func _look(p: Vector3, dist: float) -> void:
	current_scene.cam.distance = dist
	current_scene.cam._zoom_target = dist
	current_scene.cam.look_at_point(p)


func _site(kind: String) -> void:
	for s in current_scene.gen.sites:
		if s["kind"] == kind or s["id"] == kind:
			_look(Vector3(s["pos"].x, 0, s["pos"].y), 14.0)
			return
	print("no site ", kind)


func _process(_d: float) -> bool:
	wait -= 1
	if wait > 0:
		return false
	if not steps.is_empty() and steps[0].size() == 4:
		var n: String = steps.pop_front()[2]
		if n != "":
			root.get_texture().get_image().save_png("%s/size_%s.png" % [out, n])
			print("shot ", n)
	if steps.is_empty():
		print("texture memory ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, " MB")
		return true
	steps[0][0].call()
	wait = steps[0][1]
	steps[0].append(true)
	return false
