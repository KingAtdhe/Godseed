extends SceneTree
## Renders the game's own models for the interface's pictures (interface round 50): champions, gods in every stage, troops,
## the Hollow and the buildings, cut out on nothing, with portrait light. tools/ui/portraits.sh runs it and then
## tools/ui/compose_portraits.py, which frames them (heads, cards, whole figures) over the domains' backdrops.
##   OUT=dir IDS=Kael,Nerys or a group (champs, gods, stages, saplings, seeds, troops, hollow, buildings) SIZE=1536
##   xvfb-run -a godot --path . --fixed-fps 30 -s tools/ui/render_subjects.gd
## Beside each picture a .json with where the head is (pixels), so that the frames follow the model when it changes.

const HERO := ["Kael", "Dorran", "Mira", "Lio", "Fenn", "Corin", "Aldric", "Seraphine", "Tavian", "Odrin"]
## Degrees the body turns from the camera, and the moment of its clip, where the usual ones do not suit.
const TURN := {"Outrider": 38.0, "Lancers": 38.0, "Knights": 38.0, "DreadRiders": 38.0, "Paragons": 38.0, "Stormriders": 38.0,
		"Ram": 42.0, "Catapult": 42.0, "Trebuchet": 48.0, "SiegeTower": 38.0, "TitanEngine": 38.0, "Huntmother": 40.0, "Leviathan": 70.0,
		"Ashmaw": 34.0, "DrownedChoir": 34.0, "BoneBell": 34.0, "Stonegrub": 36.0, "Rotwing": 20.0}
const RIM := {"ember": Color(1.0, 0.42, 0.12), "tide": Color(0.25, 0.85, 1.0), "verdant": Color(0.62, 1.0, 0.30),
		"umbra": Color(0.66, 0.36, 1.0), "aurum": Color(1.0, 0.80, 0.34), "hollow": Color(0.35, 0.85, 1.0), "": Color(1.0, 0.62, 0.3)}
var out := OS.get_environment("OUT")
var px := 1536
var vp: SubViewport
var cam: Camera3D
var stage: Node3D
var key: DirectionalLight3D
var rims: Array = []
var env: Environment


func _initialize() -> void:
	_run.call_deferred()


func _ids() -> Array:
	var all := []
	for w in OS.get_environment("IDS").split(",", false):
		match w:
			"champs": all += UnitDefs.CHAMPION_ORDER
			"gods":
				for d in UnitDefs.DOMAIN_ORDER:
					all += UnitDefs.DOMAINS[d]["bodies"]
			"stages":   # Exalted and Ascendant, with the first Aspect's parts
				for d in UnitDefs.DOMAIN_ORDER:
					for b in UnitDefs.DOMAINS[d]["bodies"]:
						all += [b + "@3", b + "@4"]
			"saplings":
				for d in UnitDefs.DOMAIN_ORDER:
					all.append(UnitDefs.DOMAINS[d]["sapling"])
			"seeds":
				for d in UnitDefs.DOMAIN_ORDER:
					all.append("seed_" + d)
			"troops":
				for t in UnitDefs.TROOPS:
					if not all.has(t):
						all.append(t)
			"hollow": all += UnitDefs.HOLLOW.keys()
			"buildings":
				for b in Buildings.DEFS:
					all.append("b_" + b)
			_: all.append(w)
	return all


func _set_stage() -> void:
	px = int(OS.get_environment("SIZE")) if OS.get_environment("SIZE") != "" else 1536
	vp = SubViewport.new()
	vp.size = Vector2i(px, px)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	stage = Node3D.new()
	vp.add_child(stage)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.6
	env.tonemap_exposure = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	cam = Camera3D.new()
	cam.fov = 24.0
	cam.near = 0.05
	cam.far = 400.0
	stage.add_child(cam)
	for i in 4:   # the key, the fill and one light behind each shoulder
		var l := DirectionalLight3D.new()
		l.shadow_enabled = i == 0
		l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		l.directional_shadow_max_distance = 40.0
		stage.add_child(l)
		if i == 0:
			key = l
		else:
			rims.append(l)


## Warm key from the upper left, a weak cool fill, the domain's colour behind both shoulders.
func _light(dm: String, soft: bool) -> void:
	var c: Color = RIM.get(dm, RIM[""])
	env.ambient_light_color = Color(0.62, 0.64, 0.74).lerp(c, 0.12)
	env.ambient_light_energy = 0.52 if not soft else 0.55
	key.rotation_degrees = Vector3(-34, -42, 0)
	key.light_color = Color(1.0, 0.94, 0.84)
	key.light_energy = 1.35 if not soft else 1.5
	rims[0].rotation_degrees = Vector3(-6, 52, 0)
	rims[0].light_color = Color(0.70, 0.80, 1.0)
	rims[0].light_energy = 0.22
	rims[1].rotation_degrees = Vector3(-24, 152, 0)
	rims[1].light_color = c
	rims[1].light_energy = 2.3 if not soft else 0.7
	rims[2].rotation_degrees = Vector3(-30, -148, 0)
	rims[2].light_color = c.lerp(Color(1, 0.95, 0.88), 0.4)
	rims[2].light_energy = 1.3 if not soft else 0.4
	Look.unit_air(Color(0.40, 0.48, 0.64).lerp(c, 0.10), Color(1.0, 0.94, 0.82), Color(0.13, 0.10, 0.08).lerp(c, 0.10), c.lerp(Color(1, 0.95, 0.85), 0.35))


func _domain(id: String) -> String:
	var dm := UnitDefs.domain_of(id)
	return dm if dm != "" else ("hollow" if UnitDefs.HOLLOW.has(id) else "")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _grab(at: Vector3, up: float, dist: float) -> Image:
	cam.look_at_from_position(at + Vector3(0, up * dist, dist), at)
	for i in 2:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await _frames(2)
	return vp.get_texture().get_image()


func _cut(r: Rect2i) -> bool:
	return r.position.x <= 3 or r.position.y <= 3 or r.end.x >= px - 3 or r.end.y >= px - 3


## Far enough off to see it all, then as near as its true outline allows. `up`: how high the camera stands, by the metre away.
func _shoot(name: String, at: Vector3, dist: float, up: float, head: Vector3, extra: Dictionary) -> void:
	var img := await _grab(at, up, dist)
	var used := img.get_used_rect()
	for i in 6:
		if not _cut(used):
			break
		dist *= 1.5
		img = await _grab(at, up, dist)
		used = img.get_used_rect()
	for i in 2:
		var mid := Vector2(used.position) + Vector2(used.size) * 0.5
		var metres := 2.0 * tan(deg_to_rad(cam.fov * 0.5)) * dist * sqrt(1.0 + up * up) / px
		at += (cam.global_basis.x * (mid.x - px * 0.5) - cam.global_basis.y * (mid.y - px * 0.5)) * metres
		dist *= maxf(used.size.x, used.size.y) / float(px) / 0.94
		img = await _grab(at, up, dist)
		used = img.get_used_rect()
	for i in 5:
		if not _cut(used):
			break
		dist *= 1.07
		img = await _grab(at, up, dist)
		used = img.get_used_rect()
	img.save_png("%s/%s.png" % [out, name])
	var info := extra.duplicate()
	if head != Vector3.INF:
		var q := cam.unproject_position(head)
		info["head"] = [q.x, q.y]
		info["metre"] = cam.unproject_position(head + Vector3.UP * 0.5).distance_to(cam.unproject_position(head - Vector3.UP * 0.5))
	info["box"] = [used.position.x, used.position.y, used.size.x, used.size.y]
	FileAccess.open("%s/%s.json" % [out, name], FileAccess.WRITE).store_string(JSON.stringify(info))
	print("shot %-20s box %s head %s%s" % [name, used, info.get("head", "-"), "  CUT" if _cut(used) else ""])


func _unit(full: String) -> void:
	var id := full.get_slice("@", 0)
	var st := int(full.get_slice("@", 1)) if full.contains("@") else 2
	var dm := _domain(id)
	_light(dm, false)
	var u: Unit
	if full.begins_with("seed_"):
		dm = full.trim_prefix("seed_")
		_light(dm, false)
		u = UnitDefs.make_seed(dm)
	else:
		u = UnitDefs.make(id)
	stage.add_child(u)
	u.set_process(false)
	u.set_physics_process(false)
	if UnitDefs.TROOPS.has(id) and dm == "":
		pass
	u.rotation.y = PI + deg_to_rad(float(TURN.get(id, 14.0)))
	Look.unit(u, UnitDefs.HOLLOW.has(id))
	await _frames(3)
	if UnitDefs.GODS.has(id) and st >= 2:
		var as_picked := {1: 0, 2: 0, 3: 0, 4: 0}
		_look().dress(u, dm, st, as_picked if st > 2 else {})
		await _frames(2)
	for ap in u.find_children("*", "AnimationPlayer", true, false):   # a still moment of the idle
		(ap as AnimationPlayer).speed_scale = 0.0
	for c in u.find_children("*", "MeshInstance3D", true, false):
		if c.name == "BlobShadow":
			c.visible = false
	var box: AABB = _look()._aabb(u, stage)
	var head := Vector3.INF
	var sk: Skeleton3D = _look()._skeleton(u)
	if u.find_children("*", "Skeleton3D", true, false).size() > 1:   # a rider: his skeleton, not the horse's
		var top := -INF
		for s in u.find_children("*", "Skeleton3D", true, false):
			var b: int = _look()._bone(s, ["head"])
			if b >= 0:
				var y: float = (s.global_transform * s.get_bone_global_pose(b)).origin.y
				if y > top:
					top = y
					sk = s
	if sk:
		var hb: int = _look()._bone(sk, ["head"])
		if hb >= 0:
			head = (sk.global_transform * sk.get_bone_global_pose(hb)).origin
	await _shoot(full, box.get_center(), box.size.y * 2.7 + 0.5, -0.01, head, {"domain": dm, "h": box.size.y, "kind": "unit"})
	u.queue_free()
	await _frames(1)


func _building(full: String) -> void:
	var id := full.trim_prefix("b_")
	var path := Buildings.model_at(id, 12)
	path = Buildings.C + path if path != "" else ""
	if path == "" or not ResourceLoader.exists(path):
		print("no model for ", id, " ", path)
		return
	_light("", true)
	var n: Node3D = (load(path) as PackedScene).instantiate()
	stage.add_child(n)
	var props: GDScript = load("res://scripts/world/map_props.gd")   # (it names Game, which is not there yet when this file is read)
	if not props.wear(n):
		props.detail(n, 0.0)
	n.rotation.y = deg_to_rad(-32.0)
	await _frames(2)
	var box: AABB = _look()._aabb(n, stage)
	var r := box.size.length()
	await _shoot(full, box.get_center(), r * 2.1, 0.55, Vector3.INF, {"kind": "building"})
	n.queue_free()
	await _frames(1)


func _run() -> void:
	await _frames(2)
	GameSettings.quality = "high"
	DirAccess.make_dir_recursive_absolute(out)
	_set_stage()
	root.disable_3d = true
	for id in _ids():
		if OS.get_environment("SKIP") != "" and FileAccess.file_exists("%s/%s.png" % [out, id]):
			continue
		if String(id).begins_with("b_"):
			await _building(id)
		else:
			await _unit(id)
	quit()


## (GodLook by its path: a -s script is compiled before the autoloads that it names)
func _look() -> Variant:
	return load("res://scripts/fx/god_look.gd")
