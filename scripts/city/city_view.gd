extends Node3D
## The city screen (GDD Design "City and economy"): the Sanctum in the middle, military buildings on the inner ring,
## economy and knowledge on the outer ring, the domain building, walls around. Tap a building (or an empty plot)
## for its card: level, what it does, the next level's cost and time, Upgrade; production buildings show output to
## collect, the Academy opens research, military buildings open training. Builders and research run in Game.

const WORLD := "res://scenes/world/WorldMap.tscn"
const TAP_PX := 18.0
const TAP_TIME := 0.35
const INNER_R := 27.0
const OUTER_R := 50.0
const WALL_R := 66.0
const INNER := ["barracks", "archeryrange", "stables", "siegeworkshop", "hospital", "warcamp", "rallyhall", "forge"]
const OUTER := ["farm", "lumbercamp", "quarry", "mine", "temple", "storehouse", "market", "academy", "embassy",
		"watchtower", "domain"]
const DOMAIN_BUILDING := {"ember": "greatforge", "tide": "stormharbor", "verdant": "groveofbeasts", "umbra": "ossuary",
		"aurum": "hall_of_law"}

var cam: RTSCamera
var _label_dist := -1.0
var plots := {}                 # building id -> {pos: Vector2, node: Node3D, label: Label3D, bubble: Sprite3D}
var _ui: CanvasLayer
var _blockers: Array[Control] = []
var _res_labels := {}
var _status: Label
var _top := {}
var _collect_btn: Button
var _shop_btn: Button
var _panel: PanelContainer
var _panel_box: VBoxContainer
var _panel_id := ""
var _toast: Label
var _toast_tween: Tween
var _touches := {}
var _tap_ok := false
var _tap_start := Vector2.ZERO
var _tap_time := 0.0
var _pinch_d := 0.0
var _refresh_t := 0.0
var _shown_levels := {}
var _guide: Guide
var _planting := false
var _missions_btn: Button
var _modal_parent: Control
var _watch_t := 1.0


## When the god last greeted the Keeper on entering the city (ms; a greeting at most every 3 minutes).
static var _greeted_ms := -1000000
const CHATTER_EVERY := 100.0
static var _last_idle := 0


func _ready() -> void:
	Game.settle_away()
	_build_world()
	_build_city()
	_build_hud()
	var chat := Timer.new()   # the god talks to the Keeper now and then while the city is open
	chat.wait_time = CHATTER_EVERY
	chat.autostart = true
	chat.timeout.connect(_chatter)
	add_child(chat)
	if Game.tut < 0 and Time.get_ticks_msec() - _greeted_ms > 180000:
		_greeted_ms = Time.get_ticks_msec()
		get_tree().create_timer(1.5).timeout.connect(_greet)
	Game.changed.connect(_on_changed)
	Game.built.connect(_on_built)
	Game.researched.connect(_on_researched)
	Game.stage_up.connect(_on_stage_up)
	Game.training_done.connect(_on_trained)
	SfxBus.music("theme_" + Game.domain)   # each domain has its theme (GDD Audio)
	SfxBus.ambient("city")
	# methods, not lambdas: a lambda that does not use `self` stays connected to Game after the city is freed
	# (one more "mail" sound per visit, for the whole session)
	Game.mail_came.connect(_on_mail)
	Game.march_home.connect(_on_march_home)
	Game.raid_coming.connect(_on_raid_coming)
	_on_changed()
	_offer_notifications()   # the build finished while you were elsewhere
	if MissionCard.pending.get("to", "") == "city":   # Go from the world map's Missions
		var go := MissionCard.pending
		MissionCard.pending = {}
		mission_go.call_deferred(go)


# ------------------------------------------------------------------------------------------------------ whose city

## Everything the scene, the building cards and the Academy ask about the city they show. Here it is the one of this phone's realm
## (Game); the online world's city (scripts/ui/online/online_city.gd) is the same scene with these answered by the server's state.
func _lv(id: String) -> int:
	return Game.level(id)


func _stage() -> int:
	return Game.stage()


func _domain() -> String:
	return Game.domain


## [body, Aspects, the Ascended look]
func _god_form() -> Array:
	return [Game.god_body, Game.aspects, Game.ascended.has(Game.god_body)]


func _banner_col() -> Color:
	return Game.banner_colour()


func _tut() -> int:
	return Game.tut


func _have(r: String) -> int:
	return int(Game.resources[r])


func _ready_out(id: String) -> float:
	return Game.ready_output(id)


func _production() -> float:
	return Game.bonus("production")


func _logistics() -> int:
	return int(Game.tech("logistics"))


## Seconds a running job still takes.
func _left(job: Dictionary) -> float:
	return float(job["left"]) / Game.bonus("build_speed")


func _build_secs(id: String, to: int) -> float:
	return Buildings.build_time(id, to) / Game.bonus("build_speed")


func _study_secs(to: int) -> float:
	return Buildings.research_time(to) / Game.bonus("build_speed")


func _why_not(id: String) -> String:
	return Game.build_block(id)


func _study() -> Dictionary:
	return Game.research_job


func _study_block(id: String) -> String:
	return Game.research_block(id)


func _tech_lv(id: String) -> int:
	return int(Game.research.get(id, 0))


func _hurt() -> Dictionary:
	return Game.wounded


func _try_build(id: String) -> void:
	var r := Game.start_build(id)
	if r != "":
		SfxBus.play("error")
		_show_toast(r)
	else:
		SfxBus.play("build_start")
		_open(id)


func _try_study(id: String) -> void:
	var w := Game.start_research(id)
	if w != "":
		SfxBus.play("error")
		_show_toast(w)
	else:
		SfxBus.play("research")
	_open("academy")


## What stands beside a running timer.
func _hurry(row: HBoxContainer, id: String, _j: Dictionary) -> void:
	var sb := UiKit.button(row, "Speed up", func(): SpeedupModal.open(_ui, "build:" + id, Buildings.DEFS[id]["name"]), 210, 62)
	sb.add_theme_font_size_override("font_size", 24)
	sb.set_meta("fit_w", 240.0)


func _hurry_study(row: HBoxContainer) -> Button:
	var sb := UiKit.button(row, "Speed up research", func(): SpeedupModal.open(_ui, "research", "Research"), 280, 76)
	sb.add_theme_font_size_override("font_size", 20)
	sb.set_meta("fit_w", 350.0)
	return sb


func _to_train(cls: String) -> void:
	Veil.go(get_tree(), WORLD)
	Game.set_meta("open_city_panel", cls)


func _about(id: String) -> Dictionary:
	return Details.building(id, _effect)


func _about_research(id: String) -> Dictionary:
	return Details.research(id)


func _says(id: String) -> String:
	return Buildings.DEFS[id]["text"]


## Android's back with nothing open.
func _leave() -> void:
	Veil.go(get_tree(), WORLD)


# ------------------------------------------------------------------------------------------------------ world

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.58, 0.72, 0.84)
	Look.sky_ambient(e, 0.66)  # cool from above, warm earth from below
	Look.grade(e, 1.10, 1.02)
	e.fog_enabled = true
	e.fog_light_color = Color(0.56, 0.70, 0.84)
	e.fog_density = 0.00045
	_env = e
	env.environment = e
	add_child(env)
	Look.vignette(self, 0.3)
	var hq := GameSettings.quality == "high"
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -62, 0)   # low, from the upper left, as on the map
	sun.light_energy = 1.7
	sun.light_color = Color(1.0, 0.91, 0.77)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.3
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	_sun = sun
	# lawns, streets, yards and gardens: painted (tools/world/paint_city.py), drawn by city_ground.gdshader
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(520, 520)
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/city_ground.gdshader")
	gm.set_shader_parameter("albedo_arr", load("res://art/terrain/T_GroundArray_BC.png"))
	gm.set_shader_parameter("normal_arr", load("res://art/terrain/T_GroundArray_N.png"))
	gm.set_shader_parameter("cobble", load("res://art/textures/T_Cobblestone.png"))
	gm.set_shader_parameter("cobble_n", load("res://art/textures/T_Cobblestone_N.png"))
	gm.set_shader_parameter("city_map", load(MapProps.NAT + "T_CityGround.png"))
	gm.set_shader_parameter("city_tint", load(MapProps.NAT + "T_CityTint.png"))
	gm.set_shader_parameter("noise", load("res://art/textures/T_GroundNoise.png"))
	gm.set_shader_parameter("high_quality", hq)
	g.mesh = pm
	g.material_override = gm
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	_walls()
	cam = RTSCamera.new()
	cam.pitch_deg = 48.0
	cam.min_distance = 25.0
	cam.max_distance = 175.0
	cam.distance = 140.0
	cam.bounds = Rect2(-WALL_R, -WALL_R, WALL_R * 2.0, WALL_R * 2.0)
	add_child(cam)
	cam.far = 420.0
	cam.look_at_point(Vector3(0, 0, 10))


## Stone walls with towers and a gatehouse to the south; taller with the Walls' level (rebuilt when it changes).
## Wall sections, towers and the gatehouse are kit models (art/city/wall, tower, gatehouse).
const WALL_GLB := "res://art/city/wall/SM_CityWall.glb"        # 10.8 m long (local Z), 3.6 m tall, origin on the floor
const TOWER_GLB := "res://art/city/tower/SM_CityTower.glb"
const GATE_GLB := "res://art/city/gatehouse/SM_CityGatehouse.glb"
const TOWER_R := 2.35


func _walls() -> void:
	var old := get_node_or_null("Walls")
	if old:
		old.queue_free()
	var root := Node3D.new()
	root.name = "Walls"
	add_child(root)
	var lv := _lv("walls")
	var h := 3.0 + 0.12 * lv
	var towers := 16
	var gate_mid := PI / 2.0
	for i in towers:
		var a0 := TAU * i / towers + TAU / towers * 0.5
		_tower(root, Vector3(cos(a0), 0, sin(a0)) * WALL_R, h)
	for i in towers:
		var a0 := TAU * i / towers + TAU / towers * 0.5
		var a1 := TAU * (i + 1) / towers + TAU / towers * 0.5
		var mid := (a0 + a1) * 0.5
		var p0 := Vector3(cos(a0), 0, sin(a0)) * WALL_R
		var p1 := Vector3(cos(a1), 0, sin(a1)) * WALL_R
		if absf(wrapf(mid - gate_mid, -PI, PI)) < 0.05:
			_gatehouse(root, p0, p1, h, mid)
			continue
		_wall_run(root, p0, p1, h)
	MapProps.wear(root)
	_wall_batch(root)


## The ring as one mesh to look at and one, plainer, to throw the shadow.
func _wall_batch(root: Node3D) -> void:
	var seen := SurfaceTool.new()
	seen.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shade := SurfaceTool.new()
	shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hq := GameSettings.quality == "high"
	for piece in root.get_children():
		var far: Mesh = MapProps.far_mesh_of(String(piece.scene_file_path).replace(".glb", "_far.glb"))
		for x in piece.find_children("*", "MeshInstance3D", true, false):
			var mi := x as MeshInstance3D
			var xf: Transform3D = piece.transform * (piece as Node3D).global_transform.affine_inverse() * mi.global_transform
			seen.append_from(mi.mesh if hq or far == null else far, 0, xf)
			if far != null:
				shade.append_from(far, 0, xf)
		piece.queue_free()
	for q in [seen, shade]:
		var mi := MeshInstance3D.new()
		mi.mesh = (q as SurfaceTool).commit()
		mi.material_override = MapProps.nat_mat("prop")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if q == shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


## The wall between two towers: as many model sections as fit, stretched a little to close the gap.
## The god in front of the Sanctum grows with the stage and wears its Aspects (GodLook): rebuilt when the stage,
## the body, an Aspect pick or the Ascended look changes.
func _update_god() -> void:
	if _god_root == null:
		return
	var sig := "%d|%s|%s|%s|%s" % [_stage(), _god_form()[0], str(_god_form()[1]), _god_form()[2], Skins.on.get(_domain(), false)]
	if sig == _god_sig:
		return
	_god_sig = sig
	if is_instance_valid(_god):
		_god.queue_free()
	_god = GodLook.city_god(_god_root, Vector3(0, 0.6, 13.0), _domain(), _stage(), _god_form()[0], _god_form()[1],
			_god_form()[2])
	Skins.dress(_god, _domain())


## Gold and warmth follow the Godseed stage (Look.stage_mood).
func _update_mood() -> void:
	var st: int = _stage()
	if st == _mood_stage or _env == null:
		return
	_mood_stage = st
	# a new city is bright and clear; each stage adds a little warmth and gold (Look.stage_mood turned the whole town orange)
	var t := clampf(st / 4.0, 0.0, 1.0)
	_sun.light_color = Color(1.0, 0.92, 0.79).lerp(Color(1.0, 0.87, 0.70), t)
	_sun.light_energy = lerpf(1.7, 1.85, t)
	_env.adjustment_saturation = lerpf(1.0, 1.06, t)
	if _divine:
		_divine.light_energy = lerpf(0.8, 2.0, t)


func _wall_run(root: Node3D, p0: Vector3, p1: Vector3, h: float, pad0: float = TOWER_R, pad1: float = TOWER_R) -> void:
	var d := (p1 - p0).normalized()
	var length := p0.distance_to(p1) - pad0 - pad1
	if not ResourceLoader.exists(WALL_GLB):
		var w := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.8, h, length)
		w.mesh = bm
		w.material_override = MapProps.tmat("T_StoneWall", 3.0)
		w.position = p0 + d * (pad0 + length * 0.5) + Vector3(0, h * 0.5, 0)
		w.rotation.y = atan2(d.x, d.z)
		root.add_child(w)
		return
	var ps: PackedScene = MapProps.scene(WALL_GLB)
	var n := maxi(1, roundi(length / 10.4))
	var seg := length / n
	var k := h / 3.6
	for j in n:
		var w: Node3D = ps.instantiate()
		w.position = p0 + d * (pad0 + seg * (j + 0.5))
		w.rotation.y = atan2(d.x, d.z)
		w.scale = Vector3(clampf(k, 1.0, 1.3), k, seg / 10.6)
		root.add_child(w)


func _tower(root: Node3D, p: Vector3, h: float) -> void:
	if ResourceLoader.exists(TOWER_GLB):
		var t: Node3D = MapProps.scene(TOWER_GLB).instantiate()
		root.add_child(t)
		var box := _bounds(t)
		var k := (h + 4.5) / 8.0
		t.scale = Vector3.ONE * k
		t.position = p - Vector3(0, box.position.y * k, 0)
		t.rotation.y = atan2(p.x, p.z)  # door faces out of the city
		return
	var tw := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.4
	cm.bottom_radius = 2.8
	cm.height = h + 2.2
	cm.radial_segments = 10
	tw.mesh = cm
	tw.material_override = MapProps.tmat("T_StoneWall", 3.0, Color(0.78, 0.76, 0.74))
	tw.position = p + Vector3(0, (h + 2.2) * 0.5, 0)
	root.add_child(tw)
	var roof := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.0
	rm.bottom_radius = 3.1
	rm.height = 2.6
	rm.radial_segments = 10
	roof.mesh = rm
	roof.material_override = MapProps.tmat("T_RoofTiles", 2.0)
	roof.position = p + Vector3(0, h + 2.2 + 1.3, 0)
	root.add_child(roof)


## The gatehouse stands in the southern gap, its gate (the model's +X face) facing out of the city; short wall
## sections close the space between it and the towers.
func _gatehouse(root: Node3D, p0: Vector3, p1: Vector3, h: float, angle: float) -> void:
	var p := (p0 + p1) * 0.5
	if not ResourceLoader.exists(GATE_GLB):
		return  # the old open gap
	var g: Node3D = MapProps.scene(GATE_GLB).instantiate()
	root.add_child(g)
	var box := _bounds(g)
	var k := minf((p0.distance_to(p1) - TOWER_R * 2.0) / maxf(box.size.z, 0.1), (h + 8.0) / maxf(box.size.y, 0.1))
	g.scale = Vector3.ONE * k
	g.position = p - Vector3(0, box.position.y * k, 0)
	g.rotation.y = -angle  # local +X -> (cos angle, 0, sin angle), away from the centre
	var half := box.size.z * k * 0.5
	var side := p0.distance_to(p) - half - TOWER_R
	if side > 1.5:
		_wall_run(root, p0, p, h, TOWER_R, half)
		_wall_run(root, p, p1, h, half, TOWER_R)


## Local bounds of an instanced model (before it is scaled).
func _bounds(m: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as MeshInstance3D).get_aabb()
		bb = (m.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * bb
		box = bb if first else box.merge(bb)
		first = false
	return box


# ------------------------------------------------------------------------------------------------------ city

func _plot_ids() -> Array:
	var out: Array = INNER.duplicate()
	for id in OUTER:
		out.append(DOMAIN_BUILDING[_domain()] if id == "domain" else id)
	return out


func _build_city() -> void:
	plots["sanctum"] = {"pos": Vector2.ZERO}
	for i in INNER.size():
		var a := TAU * i / INNER.size() + PI / INNER.size() - PI / 2.0
		plots[INNER[i]] = {"pos": Vector2(cos(a), sin(a)) * INNER_R}
	for i in OUTER.size():
		var a := TAU * i / OUTER.size() - PI / 2.0 + 0.2
		var id: String = DOMAIN_BUILDING[_domain()] if OUTER[i] == "domain" else OUTER[i]
		plots[id] = {"pos": Vector2(cos(a), sin(a)) * OUTER_R}
	for id in plots:
		_make_plot(id)
	_batch_plots()
	_streets()


## Tutorial: the seed is planted and the Sanctum rises round it (the first wow moment).
func _plant() -> void:
	if _planting:
		return
	_planting = true
	Game.set_tut(Tutorial.FARM)
	_make_plot("sanctum")
	_batch_plots()   # merge at the final height, then raise the rest from below
	var root: Node3D = plots["sanctum"]["node"]
	root.position.y = -16.0
	var tw := create_tween()
	tw.tween_property(root, "position:y", 0.0, 2.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	SfxBus.play("seed_root")
	for k in 3:
		get_tree().create_timer(0.5 * k).timeout.connect(func():
			SkillFX.burst(self, Vector3(0, 2.0 + 4.0 * k, 0), UnitDefs.DOMAINS[Game.domain]["col"], 3.0))
	cam.distance = 60.0
	cam._zoom_target = 60.0
	cam.look_at_point(Vector3(0, 0, 6))
	_show_toast("The Godseed takes root.")


## The tutorial's line and pointer for the city steps; steps on the world map send the player there.
func _update_guide() -> void:
	var st := Game.tut
	if st < 0 or st >= Tutorial.DONE:
		_guide.queue_free()
		_guide = null
		return
	if Tutorial.WHERE.get(st, "world") != "city":
		_guide.show_line("Open the world map to go on.")
		_guide.point_at_button("World map")
		return
	_guide.show_line(Tutorial.line(st))
	match st:
		Tutorial.PLANT:
			_guide.point_at_world(Vector3(0, 4.0, 13.0))
		Tutorial.FARM, Tutorial.BARRACKS:
			var id := "farm" if st == Tutorial.FARM else "barracks"
			if Game.level(id) > 0:
				Game.set_tut(st + 1)
			elif _panel.visible and _panel_id == id:
				_guide.point_at_button("Build")
			else:
				var pp: Vector2 = plots[id]["pos"]
				_guide.point_at_world(Vector3(pp.x, 6.0, pp.y))
		Tutorial.TRAIN:
			if _panel.visible and _panel_id == "barracks":
				_guide.point_at_button("Train")
			else:
				var pb: Vector2 = plots["barracks"]["pos"]
				_guide.point_at_world(Vector3(pb.x, 6.0, pb.y))


## All plots' yards, plinths, poles and props share a few materials: one batch for the whole city (Batch), made
## again whenever a plot is rebuilt. The building models keep their own draw.
func _batch_plots() -> void:
	var holder := get_node_or_null("PlotBatch") as Node3D
	if holder == null:
		holder = Node3D.new()
		holder.name = "PlotBatch"
		add_child(holder)
	var roots := []
	for id in plots:
		if plots[id].has("node") and is_instance_valid(plots[id]["node"]):
			roots.append(plots[id]["node"])
	Batch.unmerge(holder, roots)
	Batch.merge(holder, roots)


func _make_plot(id: String) -> void:
	var p: Dictionary = plots[id]
	if p.has("node") and is_instance_valid(p["node"]):
		p["node"].queue_free()
	var root := Node3D.new()
	var pos: Vector2 = p["pos"]
	root.position = Vector3(pos.x, 0, pos.y)
	# front to the Sanctum in the north, to the street in the south: the player always sees a face, never a back
	if pos.length() > 1.0:
		var yaw := atan2(-pos.x, -pos.y)
		if absf(yaw) > PI * 0.58:
			yaw = wrapf(yaw + PI, -PI, PI)
		root.rotation.y = yaw * 0.72
	add_child(root)
	p["node"] = root
	var lv := _lv(id)
	var d: Dictionary = Buildings.DEFS[id]
	var foot := 20.0 if id == "sanctum" else 12.0
	# art direction: no round stone pads. The Sanctum keeps its plaza (_ring); a building stands on the grass of its
	# fenced yard; an empty lot is a fenced dirt yard.
	if id == "sanctum":
		_plaza(root)
	if id != "sanctum":
		_yard(root, id, foot * YARD_K, lv > 0)
	if lv > 0 and d["model"] != "" and not (id == "sanctum" and _tut() == Tutorial.PLANT):
		var path: String = Buildings.C + Buildings.model_at(id, lv)
		var m: Node3D = MapProps.scene(path).instantiate()
		root.add_child(m)
		var k := (1.12 + 0.15 * minf(lv, 25.0) / 25.0)
		if MapProps.wear(m):   # the kit's buildings are drawn to one scale, 12 m to the plot (the Sanctum 14)
			m.scale = Vector3.ONE * k * (foot / 14.0 if id == "sanctum" else foot / 12.0)
			if GameSettings.quality == "high":
				MapProps._add_far_lod(m, path.replace(".glb", "_far.glb"), 118.0, true)
			else:
				MapProps.plain(m, path.replace(".glb", "_far.glb"))   # Low: the light model, all of them in one draw (Batch)
			m.position.y = 0.58 if id == "sanctum" else 0.03
			_smokes(m, String(path).get_file())
		else:   # the Grove of Beasts keeps its sculpted trees
			_fit(m, foot * k)
			MapProps.detail(m, 0.0)
		if id != "sanctum":
			Look.corner_shade(root, foot * 1.45)
		if id != "sanctum":
			_tier_trim(root, foot, lv)
	elif lv <= 0:
		# a lot waiting for work: a footing of dressed stone laid out, timber, a cart, tools and a sign by the way in
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		var lot := [["logs", Vector3(-3.6, 0, 1.8), 1.4, 1.1], ["cart" if rng.randf() < 0.5 else "wagon", Vector3(3.9, 0, 1.2), rng.randf_range(0.6, 2.2), 1.05],
				["sign", Vector3(2.2, 0, 6.6), 0.2, 1.1], ["crate", Vector3(4.6, 0, -2.4), 0.4, 1.1], ["crate", Vector3(4.2, 0.85, -2.3), 1.0, 0.7],
				["barrel", Vector3(-4.6, 0, -1.6), 0.0, 1.1], ["stump", Vector3(-3.2, 0, -5.2), 0.0, 1.4]]
		for k in 5:   # the first course of the walls, a gap where the door will be
			for side in [-1.0, 1.0]:
				lot.append(["wall", Vector3(side * 2.75, -0.12, -3.6 + k * 1.05), PI * 0.5, 0.56])
			if k != 2:
				lot.append(["wall", Vector3(-2.1 + k * 1.05, -0.12, 1.1), 0.0, 0.56])
			lot.append(["wall", Vector3(-2.1 + k * 1.05, -0.12, -4.1), 0.0, 0.56])
		MapProps.kit_group(root, lot)
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.06
	l.font_size = 48
	l.outline_size = 14
	l.position = Vector3(0, (20.0 if id == "sanctum" else 13.0), 0)
	l.visible = false   # CityOverlay draws its text on a plaque
	root.add_child(l)
	p["label"] = l
	var bubble := Sprite3D.new()
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.no_depth_test = true
	bubble.pixel_size = 0.03
	bubble.position = Vector3(0, 18.0, 0)
	bubble.visible = false
	if d.has("out"):
		bubble.texture = Icons.res(d["out"])
	root.add_child(bubble)
	p["bubble"] = bubble
	_shown_levels[id] = lv
	_label_dist = -1.0
	_update_label(id)


const YARD_K := 0.66            # yard (fence) radius = footprint x this
var _paths: Array = []                # each street as its own point list (villagers walk them)
var _env: Environment
var _sun: DirectionalLight3D
var _divine: OmniLight3D
var _god_root: Node3D
var _god: Node3D
var _god_sig := ""
var _mood_stage := -1   # sampled street centre lines (houses and trees keep clear)


## What stands about in each yard (kit pieces, tools/world/make_kit.py): [piece, angle from the gate in degrees, how far
## out (1 = the yard's rim), turn, scale]. The gate side (0) stays open.
const YARD_THINGS := {
	"farm": [["hay", 70, 0.96, 0, 1.1], ["hay", 95, 1.0, 1, 0.95], ["cart", 255, 0.98, 0.4, 1.0], ["barrel", 285, 0.95, 0, 1.0]],
	"lumbercamp": [["logs", 80, 0.98, 1.2, 1.15], ["logs", 262, 1.0, 0.2, 1.15], ["stump", 120, 1.0, 0, 1.3], ["stump", 225, 0.98, 1, 1.2], ["crate", 300, 0.95, 0.4, 1.0]],
	"quarry": [["cart", 75, 0.98, 0.6, 1.05], ["crate", 280, 0.95, 0.2, 1.0], ["crate", 268, 1.0, 0.9, 0.8]],
	"mine": [["wagon", 285, 1.0, 0.8, 1.05], ["barrel", 75, 0.95, 0, 1.0], ["barrel", 84, 1.0, 1, 1.0], ["crate", 95, 0.98, 0.5, 1.0]],
	"storehouse": [["crate", 60, 0.98, 0.3, 1.1], ["crate", 70, 1.02, 0.8, 0.9], ["barrel", 82, 1.0, 0, 1.1], ["wagon", 282, 1.0, 0.5, 1.05]],
	"market": [["barrel", 90, 1.0, 0, 1.0], ["crate", 270, 1.0, 0.4, 1.0]],
	"stables": [["hay", 80, 1.0, 0, 1.0], ["bale", 280, 1.0, 0.7, 1.1], ["bale", 292, 1.02, 1.9, 1.0], ["cart", 250, 1.02, 0.2, 1.0]],
	"siegeworkshop": [["logs", 75, 1.0, 1.0, 1.1], ["wagon", 280, 1.02, 0.4, 1.0], ["crate", 100, 1.0, 0.3, 1.0]],
	"forge": [["barrel", 70, 1.0, 0, 1.0], ["crate", 82, 1.0, 0.4, 1.0], ["logs", 280, 1.0, 1.1, 1.0]],
	"hospital": [["well", 285, 0.98, 0.3, 0.95], ["laundry", 85, 1.02, 1.2, 1.0]],
	"warcamp": [["barrel", 75, 1.0, 0, 1.0], ["cart", 285, 1.0, 0.3, 1.0]],
	"barracks": [["barrel", 72, 1.0, 0, 1.0], ["crate", 288, 1.0, 0.5, 1.1]],
	"archeryrange": [["bale", 72, 1.0, 0.4, 1.1], ["bale", 290, 1.0, 1.4, 1.1]],
	"rallyhall": [["crate", 70, 1.0, 0.5, 1.0], ["barrel", 290, 1.0, 0, 1.0]],
	"academy": [["pillar_b", 75, 1.0, 0, 0.8], ["pillar_b", 285, 1.0, 1, 0.8]],
	"temple": [["shrinelet", 70, 1.0, 0, 1.0], ["shrinelet", 290, 1.0, 0, 1.0]],
	"embassy": [["wagon", 280, 1.02, 0.4, 1.0], ["tent", 80, 1.05, 0, 0.8]],
	"watchtower": [["crate", 75, 0.95, 0.3, 1.0], ["barrel", 285, 0.95, 0, 1.0], ["logs", 180, 0.95, 1.5, 1.0]],
}


## An empty lot is fenced off; a built one has its trade's things standing about on the trodden ground.
func _yard(root: Node3D, id: String, r: float, built: bool) -> void:
	var list := []
	if not built:
		var bays := 24
		for k in bays:
			var a := TAU * (k + 0.5) / bays
			if cos(a) > 0.86:
				continue
			list.append(["fence", Vector3(sin(a), 0, cos(a)) * r, a, TAU * r / bays / 2.02])
	else:
		for t in YARD_THINGS.get(id, [["crate", 75, 0.98, 0.3, 1.0], ["barrel", 285, 0.98, 0, 1.0]]):
			var a := deg_to_rad(float(t[1]))
			list.append([t[0], Vector3(sin(a), 0, cos(a)) * r * float(t[2]), a + PI + float(t[3]), t[4]])
	if not list.is_empty():
		MapProps.kit_group(root, list)


## The god's plaza: two steps of pale stone, a sunburst of sixteen rays round the Sanctum, bands of mosaic and gilt, low
## walls and lamps between the ways in. One mesh of the kit's material and one of gold.
const PLAZA_R := 19.2


func _plaza(root: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gold := SurfaceTool.new()
	gold.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pale := Color(0.84, 0.80, 0.72)
	var warm := Color(0.74, 0.44, 0.30)
	var slate := Color(0.52, 0.50, 0.54)
	# [from, to, height, slice (3 stone, 10 cobble), colours of the two alternating segments, segments]
	_annulus(st, PLAZA_R - 1.6, PLAZA_R, 0.30, 19, pale * 0.98, pale * 0.90, 48)
	_riser(st, PLAZA_R, 0.0, 0.30, pale * 0.7)
	_riser(st, PLAZA_R - 1.6, 0.30, 0.58, pale * 0.75)
	_annulus(st, 16.3, PLAZA_R - 1.6, 0.58, 19, slate, slate * 0.9, 64)
	_annulus(gold, 16.12, 16.3, 0.59, 0, Color.WHITE, Color.WHITE, 64)
	_annulus(st, 14.2, 16.12, 0.58, 16, pale, pale * 0.94, 32)
	_annulus(gold, 14.06, 14.2, 0.59, 0, Color.WHITE, Color.WHITE, 64)
	_annulus(st, 10.4, 14.06, 0.58, 16, pale, warm, 32)
	_annulus(gold, 10.22, 10.4, 0.59, 0, Color.WHITE, Color.WHITE, 64)
	_annulus(st, 0.0, 10.22, 0.58, 16, pale, pale * 0.95, 32)
	for i in 16:   # gilt lozenges on the slate band
		var a := TAU * (i + 0.5) / 16.0
		var c := Vector3(cos(a), 0, sin(a)) * 16.95 + Vector3(0, 0.592, 0)
		var o := Vector3(cos(a), 0, sin(a)) * 0.46
		var s := Vector3(-sin(a), 0, cos(a)) * 0.30
		for v in [c - o, c - s, c + o, c - o, c + o, c + s]:
			gold.set_normal(Vector3.UP)
			gold.set_uv(Vector2(v.x, v.z) * 0.5)
			gold.add_vertex(v)
	for i in 8:   # low walls with a lamp at each end, between the streets
		var mid := TAU * (i + 0.5) / 8.0
		for k in [-1, 0, 1]:
			var a: float = mid + float(k) * 0.115
			_block(st, Vector3(cos(a), 0, sin(a)) * (PLAZA_R - 0.35) + Vector3(0, 0.30, 0), Vector3(0.5, 0.62, 2.18), -a, pale * 0.95)
			_block(st, Vector3(cos(a), 0, sin(a)) * (PLAZA_R - 0.35) + Vector3(0, 0.92, 0), Vector3(0.66, 0.12, 2.24), -a, pale * 1.05)
		for k in [-1.0, 1.0]:
			var a: float = mid + k * 0.185
			var at := Vector3(cos(a), 0, sin(a)) * (PLAZA_R - 0.35)
			_block(st, at + Vector3(0, 0.30, 0), Vector3(0.8, 1.15, 0.8), -a, pale)
			_block(st, at + Vector3(0, 1.45, 0), Vector3(1.0, 0.16, 1.0), -a, pale * 1.05)
			_gem(gold, at + Vector3(0, 2.2, 0), 0.42, 0.62)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MapProps.nat_mat("prop")
	root.add_child(mi)
	var g := MeshInstance3D.new()
	g.mesh = gold.commit()
	var gm := MapProps.tmat("T_Gold", 2.0, Color(0.95, 0.80, 0.52)).duplicate() as StandardMaterial3D
	gm.metallic = 0.55
	gm.roughness = 0.35
	g.material_override = gm
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(g)


## A flat ring of paving whose courses run round it, alternating two colours.
func _annulus(st: SurfaceTool, r0: float, r1: float, y: float, slice: int, c0: Color, c1: Color, seg: int) -> void:
	var tile := 2.2
	var rm := (r0 + r1) * 0.5
	var around := maxf(1.0, roundf(TAU * rm / tile))
	var sub := 2 if seg < 48 else 1
	for i in seg * sub:
		var a0 := TAU * i / (seg * sub)
		var a1 := TAU * (i + 1) / (seg * sub)
		@warning_ignore("integer_division")
		var c := c0 if (i / sub) % 2 == 0 else c1
		var q := [[a0, r0], [a0, r1], [a1, r1], [a0, r0], [a1, r1], [a1, r0]]
		for v in q:
			st.set_normal(Vector3.UP)
			st.set_color(Color(c.r, c.g, c.b, 1.0))
			st.set_uv(Vector2(float(v[0]) / TAU * around, float(v[1]) / tile))
			st.set_uv2(Vector2(slice, 0))
			st.add_vertex(Vector3(cos(v[0]) * float(v[1]), y, sin(v[0]) * float(v[1])))


func _riser(st: SurfaceTool, r: float, y0: float, y1: float, c: Color) -> void:
	for i in 64:
		var a0 := TAU * i / 64.0
		var a1 := TAU * (i + 1) / 64.0
		for v in [[a0, y0], [a1, y0], [a1, y1], [a0, y0], [a1, y1], [a0, y1]]:
			st.set_normal(Vector3(cos(v[0]), 0, sin(v[0])))
			st.set_color(Color(c.r, c.g, c.b, 1.0))
			st.set_uv(Vector2(float(v[0]) * r / 1.6, -float(v[1]) / 1.6))
			st.set_uv2(Vector2(3, 0))
			st.add_vertex(Vector3(cos(v[0]) * r, float(v[1]), sin(v[0]) * r))


## An eight-sided gilt stone round `at`.
func _gem(st: SurfaceTool, at: Vector3, r: float, h: float) -> void:
	for i in 4:
		var a := Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0)) * r
		var b := Vector3(cos(TAU * (i + 1) / 4.0), 0, sin(TAU * (i + 1) / 4.0)) * r
		for tip in [Vector3(0, h, 0), Vector3(0, -h, 0)]:
			var q := [tip, b, a] if tip.y < 0.0 else [tip, a, b]
			var n: Vector3 = (q[2] - q[0]).cross(q[1] - q[0]).normalized()
			for v in q:
				st.set_normal(n)
				st.set_uv(Vector2(v.x, v.y))
				st.add_vertex(at + v)


## A stone block standing on `at`.
func _block(st: SurfaceTool, at: Vector3, size: Vector3, turn: float, c: Color) -> void:
	var b := Basis(Vector3.UP, turn)
	for f in [[Vector3.RIGHT, Vector3.BACK], [Vector3.LEFT, Vector3.FORWARD], [Vector3.BACK, Vector3.LEFT], [Vector3.FORWARD, Vector3.RIGHT], [Vector3.UP, Vector3.RIGHT]]:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var w := n.cross(u)
		for q in [[-1, -1], [-1, 1], [1, 1], [-1, -1], [1, 1], [1, -1]]:
			var p: Vector3 = (n + u * float(q[0]) + w * float(q[1])) * size * 0.5
			var shade := 0.72 if p.y < 0.0 else 1.0
			st.set_normal(b * n)
			st.set_color(Color(c.r * shade, c.g * shade, c.b * shade, 1.0))
			st.set_uv(Vector2(p.dot(u), -p.dot(w)) / 1.4 if absf(n.y) > 0.5 else Vector2(p.dot(u), -p.y) / 1.4)
			st.set_uv2(Vector2(3, 0))
			st.add_vertex(at + b * p + Vector3(0, size.y * 0.5, 0))


## A street as 64 even points for the crowd (road_life.gdshader).
func _even(pts: Array[Vector2]) -> Dictionary:
	var length := 0.0
	for i in range(1, pts.size()):
		length += pts[i - 1].distance_to(pts[i])
	var out := []
	var i := 1
	var done := 0.0
	for k in 64:
		var want := length * k / 63.0
		while i < pts.size() - 1 and done + pts[i - 1].distance_to(pts[i]) < want:
			done += pts[i - 1].distance_to(pts[i])
			i += 1
		var seg := maxf(pts[i - 1].distance_to(pts[i]), 0.001)
		var p := pts[i - 1].lerp(pts[i], clampf((want - done) / seg, 0.0, 1.0))
		out.append([p.x, 0.02, p.y])
	return {"len": length, "pts": out}


## Streets, houses, gardens, trees and the land outside the walls: composed once on a computer
## (tools/world/paint_city.py -> City.res). The villagers walk its streets.
func _streets() -> void:
	var town: Resource = load("res://art/world/nature/City.res")
	_paths.clear()
	for line in town.get_meta("streets"):
		var pts: Array[Vector2] = []
		for q in line:
			pts.append(Vector2(q[0], q[1]))
		_paths.append(pts)
	var root := Node3D.new()
	root.name = "Streets"
	add_child(root)
	root.add_child(MapProps.plant(town, 190.0))
	for h in [Vector3(-24.0, 6.6, 40.6), Vector3(33.0, 6.6, 33.0), Vector3(-42.0, 6.6, -20.0)]:
		Life.smoke(root, h, 0.9)
	# the domain's Seed on its altar in front of the Sanctum, and its warm light over the plaza
	_god_root = root
	_update_god()
	var dl: Color = Look.DOMAIN_LIGHT.get(_domain(), Look.DOMAIN_LIGHT["ember"])
	_divine = Look.divine_pool(root, Vector3(0, 0.6, 13.0), dl.lerp(Color.WHITE, 0.35), 15.0, 0.8)
	root.get_node("DivinePool").queue_free()      # (the ring of his element shines there now: GodStage)
	_update_mood()
	Batch.merge(root)
	_life(root)


## A standard in one of three cuts (0 gonfalon with tails, 1 swallow-tailed flag, 2 long pennant), the domain's sign on it.
func _standard(parent: Node3D, at: Vector3, colour: Color, h: float, cut := 0) -> void:
	var b := Life.banner(parent, at, colour, h)
	var cloth := b.get_child(1) as MeshInstance3D
	var size: Vector2 = [Vector2(h * 0.25, h * 0.52), Vector2(h * 0.38, h * 0.26), Vector2(h * 0.52, h * 0.17)][cut]
	var pm := cloth.mesh as PlaneMesh
	pm.size = size
	cloth.position = Vector3(size.x * 0.5 + 0.05, h - size.y * 0.5 - 0.1, 0)
	var m := cloth.material_override as ShaderMaterial
	m.set_shader_parameter("width", size.x)
	m.set_shader_parameter("cut", cut)
	m.set_shader_parameter("sign_of", ["ember", "tide", "verdant", "umbra", "aurum"].find(_domain()))
	m.set_shader_parameter("wind", 0.0 if GameSettings.reduce_motion else 1.0)


## Moving life: banners in the domain colour round the plaza and at the gate, birds circling the Sanctum, the city's people.
func _life(root: Node3D) -> void:
	var main: Color = _banner_col()
	for k in 6:
		var a := TAU * k / 6.0  # none due south, where the Seed stands
		_standard(root, Vector3(cos(a), 0, sin(a)) * 17.2 + Vector3(0, 0.6, 0), main, 6.2, k % 3)  # all blow the same way
	_standard(root, Vector3(-4.5, 0, WALL_R - 9.0), main, 5.0, 1)
	_standard(root, Vector3(4.5, 0, WALL_R - 9.0), main, 5.0, 1)
	Life.birds(root, Vector3.ZERO, 22.0, 24.0, 8)
	if GameSettings.quality == "high" and not GameSettings.reduce_motion and not _paths.is_empty():
		MapProps.road_life(root, _ways(), 5, 150.0, 1.12)
	_crowd()


func _ways() -> Array:
	var ways := []
	for pts in _paths:
		ways.append(_even(pts))
	return ways


## Who works where (MapProps.folk): [kind, place on the plot in the model's metres (+z = its front), turn in degrees, what he
## does (folk.gdshader: 0 stands, 1 talks, 2 works, 3 grazes, 4 bows, 5 paws the ground)].
const STAFF := {
	"stables": [["horse", 1.4, 2.4, 28, 3], ["horse", -1.8, 3.6, 140, 0], ["horse", 3.6, 3.9, -60, 5], ["horse", -4.0, 3.1, 200, 3], ["peasant", 0.3, 4.4, 200, 2], ["dog", 0.0, 6.4, 20, 0]],
	"farm": [["cow", 4.6, 5.0, 60, 3], ["cow", 2.8, 6.0, -100, 3], ["sheep", -4.2, 5.8, 30, 3], ["sheep", -5.3, 5.0, 160, 3], ["sheep", -3.4, 6.8, 250, 0], ["chicken", 0.7, 5.0, 10, 3], ["chicken", 1.3, 5.5, 120, 3],
			["chicken", 0.2, 5.8, 220, 3], ["chicken", 1.0, 6.2, 300, 0], ["chicken", -0.5, 5.3, 80, 3], ["woman", -0.4, 6.4, 60, 0], ["peasant", -2.4, 4.4, 250, 2]],
	"barracks": [["guard", -2.2, 5.9, 0, 0], ["guard", 2.2, 5.9, 0, 0], ["guard", -1.6, 3.4, 90, 2], ["guard", 1.7, 3.0, -100, 2], ["trader", 3.6, 6.2, 210, 1]],
	"archeryrange": [["guard", 0.8, 5.6, 180, 0], ["peasant", -1.4, 5.8, 170, 1]],
	"market": [["trader", -1.0, 1.6, 40, 1], ["woman", 0.4, 2.4, 220, 1], ["trader", 2.2, -0.2, 260, 1], ["woman", 1.2, 0.4, 70, 0], ["peasant", -2.1, 0.0, 100, 1], ["child", 0.0, 3.4, 30, 0], ["child", 0.7, 3.7, 260, 1], ["priest", -0.6, 4.6, 160, 0],
			["guard", 1.6, 4.9, 200, 0]],      # (dogs, hens and cattle keep to one yard: out of the picture they cost nothing)
	"forge": [["peasant", -0.6, 3.6, 120, 2], ["trader", 1.2, 4.6, 230, 1]],
	"greatforge": [["peasant", -1.6, 5.4, 90, 2], ["peasant", 1.8, 5.6, 250, 2], ["guard", 0.0, 6.6, 0, 0]],
	"siegeworkshop": [["peasant", 0.5, 5.4, 190, 2], ["peasant", 2.0, 4.9, 250, 2], ["trader", -1.6, 5.8, 80, 1]],
	"lumbercamp": [["peasant", 0.4, 5.2, 60, 2], ["peasant", -2.6, 5.0, 300, 2]],
	"quarry": [["peasant", 0.8, 5.2, 170, 2], ["peasant", -1.7, 5.4, 210, 2]],
	"mine": [["peasant", 1.6, 5.4, 220, 2], ["peasant", -1.8, 5.2, 150, 2], ["trader", 0.2, 6.3, 30, 1]],
	"hospital": [["woman", -1.0, 5.6, 40, 1], ["peasant", 0.2, 5.9, 230, 0], ["priest", 2.2, 5.6, 330, 0]],
	"temple": [["priest", 0.0, 5.8, 180, 4], ["woman", -1.3, 6.5, 180, 4], ["peasant", 1.2, 6.6, 180, 4], ["child", 1.9, 6.4, 190, 0]],
	"academy": [["priest", 0.8, 5.8, 320, 1], ["trader", -0.5, 6.3, 90, 1]],
	"embassy": [["guard", -1.4, 5.8, 0, 0], ["guard", 1.4, 5.8, 0, 0], ["trader", 0.2, 6.6, 200, 1]],
	"hall_of_law": [["guard", -1.6, 6.3, 0, 0], ["guard", 1.6, 6.3, 0, 0], ["priest", 0.2, 6.9, 200, 1]],
	"rallyhall": [["guard", -1.8, 5.6, 0, 0], ["guard", 1.8, 5.6, 0, 0]],
	"warcamp": [["guard", 0.6, 4.4, 250, 1], ["guard", -0.7, 4.8, 80, 1]],
	"storehouse": [["trader", 0.6, 5.6, 300, 1], ["peasant", -0.8, 5.4, 200, 2]],
	"watchtower": [["guard", 1.6, 4.6, 20, 0]],
	"ossuary": [["priest", 0.0, 6.2, 180, 4], ["guard", 2.0, 6.0, 0, 0]],
	"stormharbor": [["trader", 1.4, 6.6, 250, 1], ["peasant", -0.6, 6.7, 120, 0]],
	"groveofbeasts": [["sheep", 2.6, 6.2, 40, 3], ["horse", -2.8, 6.2, 210, 3], ["woman", 0.0, 6.6, 150, 0]]}
const CITY_FOLK := {"peasant": 20, "trader": 16, "woman": 20, "guard": 10, "child": 12, "priest": 6}


## The city's people and beasts: those on the streets and those at work on the plots that are built. Made again when a plot changes.
func _crowd() -> void:
	var old := get_node_or_null("Crowd")
	if old:
		remove_child(old)
		old.queue_free()
	if _paths.is_empty():
		return
	var at := {}
	for id: String in plots:
		var root := plots[id].get("node") as Node3D
		if root == null or not is_instance_valid(root) or _lv(id) <= 0:
			continue
		var k := 1.12 + 0.15 * minf(_lv(id), 25.0) / 25.0
		for q in STAFF.get(id, []):
			if not at.has(q[0]):
				at[q[0]] = []
			at[q[0]].append([Vector3(root.position.x, 0.03, root.position.z) + Basis(Vector3.UP, root.rotation.y) * (Vector3(q[1], 0.0, q[2]) * k),
					root.rotation.y + deg_to_rad(q[3]), q[4], 1.12])
	# the gate's watch, and pilgrims at the foot of the plaza
	var more := {"guard": [[Vector3(-3.4, 0.03, WALL_R - 6.0), 0.0, 0, 1.12], [Vector3(3.4, 0.03, WALL_R - 6.0), 0.0, 0, 1.12], [Vector3(-5.4, 0.62, 16.0), 0.0, 0, 1.12], [Vector3(5.4, 0.62, 16.0), 0.0, 0, 1.12]],
			"priest": [[Vector3(-7.4, 0.62, 13.6), 2.0, 4, 1.12]], "woman": [[Vector3(-1.9, 0.03, 21.8), PI, 4, 1.12], [Vector3(7.2, 0.62, 13.8), -2.0, 4, 1.12]],
			"peasant": [[Vector3(1.4, 0.03, 22.2), PI, 4, 1.12]], "child": [[Vector3(-0.9, 0.03, 22.0), PI, 0, 1.12]]}
	for kind: String in more:
		if not at.has(kind):
			at[kind] = []
		at[kind].append_array(more[kind])
	var crowd := Node3D.new()
	crowd.name = "Crowd"
	add_child(crowd)
	MapProps.folk(crowd, [] if GameSettings.reduce_motion else _ways(), CITY_FOLK, at, 150.0, 1.12, Vector2(-_sun.basis.z.x, -_sun.basis.z.z))


## Buildings look richer as they grow (art direction: "three looks by level"): from level 10
## a pair of standards in the domain colour at the front; from level 20 also two lit braziers and a gold rim
## of light round the plinth. The plot root's +Z faces the Sanctum.
func _tier_trim(root: Node3D, foot: float, lv: int) -> void:
	if lv < 10:
		return
	var main: Color = _banner_col()
	for side in [-1.0, 1.0]:
		_standard(root, Vector3(side * foot * 0.52, 0.0, foot * 0.60), main, 5.0 if lv < 20 else 6.4)
	if lv < 20:
		return
	# level 20+: two big lit braziers at the front and a pool of the god's light on the yard
	var dl: Color = Look.DOMAIN_LIGHT.get(_domain(), Look.DOMAIN_LIGHT["ember"])
	for side in [-1.0, 1.0]:
		var at := Vector3(side * foot * 0.26, 0.0, foot * 0.66)
		MapProps._begin()
		MapProps._cyl(root, 0.5, 0.32, 1.6, MapProps.tmat("T_StoneWall", 1.0, Color(0.7, 0.66, 0.62)), at + Vector3(0, 0.8, 0), 8)
		MapProps._cyl(root, 0.72, 0.45, 0.4, MapProps.tmat("T_Basalt", 1.0, Color(0.6, 0.55, 0.52)), at + Vector3(0, 1.8, 0), 8)
		MapProps._finish(root)
		var fire := FireCrown.new()
		fire.flame_size = 0.55
		fire.flame_count = 28 if GameSettings.quality == "high" else 14
		fire.emit_radius = 0.3
		fire.light_energy = 1.6
		fire.position = at + Vector3(0, 2.0, 0)
		root.add_child(fire)
	Look.divine_pool(root, Vector3(0, 0.08, foot * 0.55), dl, foot * 1.1, 1.2)


## Where a building smokes: the tops of its chimneys in the model's own metres (tools/world/make_buildings.py).
const SMOKES := {"SM_CityForge.glb": [Vector3(3.65, 7.8, -2.9), 0.8], "SM_CityForgeGrand.glb": [Vector3(3.95, 7.8, -2.9), 0.9],
		"SM_CityGreatForge.glb": [Vector3(0, 9.9, -2.9), 1.1], "SM_CityGreatForgeGrand.glb": [Vector3(0, 9.9, -2.9), 1.3],
		"SM_CityMine.glb": [Vector3(4.0, 5.0, 2.1), 0.6], "SM_CityMineGrand.glb": [Vector3(4.0, 5.0, 2.1), 0.7],
		"SM_CityFarm.glb": [Vector3(-3.7, 6.6, -3.1), 0.5], "SM_CityFarmGrand.glb": [Vector3(-3.7, 6.6, -3.1), 0.5],
		"SM_CityHospital.glb": [Vector3(3.9, 6.2, -3.1), 0.5], "SM_CityStablesGrand.glb": [Vector3(4.4, 5.8, -3.2), 0.5]}


func _smokes(m: Node3D, file: String) -> void:
	if SMOKES.has(file):
		Life.smoke(m, SMOKES[file][0], SMOKES[file][1])


## Scales and lifts an imported model so its footprint is `size` m wide and it stands on the ground.
func _fit(m: Node3D, size: float) -> void:
	var box := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as MeshInstance3D).get_aabb()
		bb = (m.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * bb
		box = bb if first else box.merge(bb)
		first = false
	if first:
		return
	var k := size / maxf(box.size.x, box.size.z)
	m.scale = Vector3.ONE * k
	m.position.y = -box.position.y * k + 0.3


func _update_label(id: String) -> void:
	var p: Dictionary = plots[id]
	var l: Label3D = p["label"]
	var d: Dictionary = Buildings.DEFS[id]
	var lv := _lv(id)
	var job := _job(id)
	l.set_meta("build", false)
	l.set_meta("level", "")
	if not job.is_empty():
		l.text = Lang.f("%s to level %d  %s", [d["name"], int(job["to"]), WorldOverlay._clock(_left(job))])
		l.set_meta("words", "%s  %s" % [Lang.t(d["name"]), WorldOverlay._clock(_left(job))])
		l.set_meta("level", str(int(job["to"])))
		l.modulate = Color(1.0, 0.85, 0.45)
		l.set_meta("busy", true)   # CityOverlay: the amber plaque
	elif lv > 0:
		l.set_meta("busy", false)
		l.text = Lang.f("%s  %d", [d["name"], lv])
		l.set_meta("words", Lang.t(d["name"]))
		l.set_meta("level", str(lv))
		l.modulate = Color.WHITE
	else:
		var why := _why_not(id)
		var open := why == "" or why in ["Not enough resources", "All builders busy"]
		l.text = Lang.f("Build %s", d["name"]) if open else ""   # locked plots stay quiet (their card says why)
		l.set_meta("busy", false)
		l.set_meta("build", true)
		l.set_meta("words", Lang.t(d["name"]))
		l.modulate = Color(0.85, 0.95, 0.75) if why == "" else Color(0.85, 0.85, 0.8)
	var b: Sprite3D = p["bubble"]
	var cap := Buildings.storage(id, lv)
	b.visible = cap > 0.0 and _ready_out(id) >= maxf(1.0, cap * 0.1)


## The wall ring's plaque, over the gatehouse: without a name nothing said that the walls can be tapped and raised.
func _walls_name() -> Array:
	var at := Vector3(0, 13.0, WALL_R)
	var nm: String = Buildings.DEFS["walls"]["name"]
	var job := _job("walls")
	if not job.is_empty():
		return [at, Lang.f("%s to level %d  %s", [nm, int(job["to"]), WorldOverlay._clock(_left(job))]), true,
				"%s  %s" % [Lang.t(nm), WorldOverlay._clock(_left(job))], str(int(job["to"]))]
	var lv := _lv("walls")
	return [at, Lang.f("%s  %d", [nm, lv]) if lv > 0 else Lang.f("Build %s", nm), false, Lang.t(nm), str(lv) if lv > 0 else ""]


func _job(id: String) -> Dictionary:
	for j in Game.build_queue:
		if j["id"] == id:
			return j
	return {}


func _on_built(id: String) -> void:
	var at := Vector3(0, 0, WALL_R)
	if id == "walls":   # no plot of their own: this ended here, so they never grew and nothing said they were done
		_walls()
	elif plots.has(id):
		_make_plot(id)
		_batch_plots()
		_crowd()
		at = plots[id]["node"].global_position
	else:
		return
	SkillFX.burst(self, at + Vector3.UP * 4.0, Color(1.0, 0.85, 0.4), 2.5)
	SfxBus.play("build_done")
	_show_toast(Lang.f("%s reached level %d.", [Buildings.DEFS[id]["name"], _lv(id)]))
	if _tut() < 0 and _stage() >= 1 and randf() < 0.35:   # now and then, or it wears off
		get_tree().create_timer(0.9).timeout.connect(_built_word.bind(_stage()))
	if _panel.visible and _panel_id == id:
		_open(id)
	_offer_notifications()


func _greet() -> void:
	SfxBus.god(Game.domain, "greet_soft" if Game.stage() < 2 else "greet", Game.voice_body())


func _built_word(st: int) -> void:
	if _stage() == st and not _growing:   # the build that raised the god: the stage line comes instead
		SfxBus.god(_domain(), "built")


func _on_researched(id: String) -> void:
	SfxBus.soft("build_done")
	_show_toast(Lang.f("%s reached level %d.", [Buildings.RESEARCH[id]["name"], int(Game.research[id])]))


## The Sanctum finished while you stood in the city and the god grew with it: silent until now (the map has its card).
func _on_stage_up(st: int) -> void:
	_growing = st > 0
	get_tree().create_timer(0.7).timeout.connect(_stage_sound.bind(st))   # after the building's own chime
	GameSettings.buzz(80)
	if Game.tut >= 0 or st <= 0:
		_show_toast(Lang.f("Your god grows: %s! New troops unlocked.", UnitDefs.STAGES[st]))
	else:
		StageCard.open(self, st)


## Training is over (Game.training_done, once for the whole queue): said when no other message is up.
func _on_trained(units: Dictionary) -> void:
	if Game.tut < 0:
		_later = Details.trained(units)


var _growing := false   # the god grew here and has not said his line yet
var _later := ""   # a message that waits for the one on screen


func _stage_sound(st: int) -> void:
	SfxBus.play("stage_up")
	if st > 0:
		get_tree().create_timer(1.2).timeout.connect(_stage_word.bind(st))


func _stage_word(st: int) -> void:
	_growing = false
	if _card_open():   # the card shows his words
		SfxBus.god(_domain(), "stage%d" % st)
	else:
		SfxBus.stage_line(_domain(), st)


## An attack sets out while you are in the city: the watchtower's bell (the world map shows the rest).
func _on_raid_coming(r: Dictionary) -> void:
	SfxBus.play("alarm")
	GameSettings.buzz(120)
	_show_toast(Lang.f("%s is marching on your city!", r["name"]))


## One of the god's four idle lines, never the same twice in a row. A Seed only whispers its greeting.
func _chatter() -> void:
	if Game.tut >= 0 or Game.stage() < 1 or _card_open():
		return
	_last_idle = (_last_idle + randi_range(0, 2)) % 4 + 1
	SfxBus.god(Game.domain, "idle%d" % _last_idle)


## After the first long build, once: shall the phone tell you about the next one?
func _on_mail(_m: Variant) -> void:
	SfxBus.soft("mail")


func _on_march_home(_m: Variant) -> void:
	SfxBus.play("march_home")


func _offer_notifications() -> void:
	if Notify.should_offer(Game):
		Notify.offer(_ui)


func _on_changed() -> void:
	var rebuilt := false
	for id in plots:
		if int(_shown_levels.get(id, -1)) != _lv(id):
			_make_plot(id)
			rebuilt = true
	if rebuilt:
		_batch_plots()
	_update_status()
	_update_mood()
	_update_god()
	MissionCard.refresh(_missions_btn)


func _process(delta: float) -> void:
	_scale_labels()
	_place_status()
	if _later != "" and _toast and _toast.modulate.a < 0.02:
		SfxBus.soft("train")
		_show_toast(_later)
		_later = ""
	_status.position.y = Hud.TOP_FOOT + (MissionCard.H + 8.0 if _missions_btn.visible else 0.0)
	if _toast and _toast.modulate.a > 0.01 and (_card_open() != _toast_lane or (_toast_lane and (UiKit.lane_free(_panel) < _toast_room - 1.0 or UiKit.on_subtitle(_toast)))):   # a card opened under a toast
		_place_toast()
	if _guide:
		_update_guide()
	_watch_t -= delta
	if _watch_t <= 0.0:
		_watch_t = 1.0
		MissionCard.refresh(_missions_btn)
		MissionCard.watch(self)
	_refresh_t -= delta
	if _refresh_t > 0.0:
		return
	_refresh_t = 0.5
	for id in plots:
		_update_label(id)
		var b: Sprite3D = plots[id]["bubble"]
		if b.visible:
			b.position.y = 18.0 + 0.5 * sin(Time.get_ticks_msec() / 300.0)
	_update_status()
	if _panel.visible and _panel_id != "":
		var t := _panel_box.find_child("Timer", true, false) as Label
		if t:
			t.text = _timer_text(_panel_id)


## Labels and bubbles keep their world size from the overview, but shrink as the camera comes in, so a
## close-up is not covered by one giant name.
func _scale_labels() -> void:
	if cam == null or is_equal_approx(cam.distance, _label_dist):
		return
	_label_dist = cam.distance
	var k := clampf(cam.distance / 110.0, 0.3, 1.0)
	for id in plots:
		var l: Label3D = plots[id].get("label")
		if l:
			l.pixel_size = 0.06 * k
		var b: Sprite3D = plots[id].get("bubble")
		if b:
			b.pixel_size = 0.03 * maxf(k, 0.5)


## Opens a panel of the world map (the god, the season): they are made there.
func _to_world(panel: String) -> void:
	if Game.tut >= 0:   # the first lessons lead there themselves
		return
	MissionCard.pending = {"to": "panel", "panel": panel}
	Veil.go(get_tree(), WORLD)


func _open_menu() -> void:
	var on := Game.tut < 0
	var ke := Game.event_ready()
	var kr := Game.rites_ready() + Saga.ready(Game)
	var km := Game.mail_unread()
	GameMenu.open(self, [["Daily Rites", Icons.res("ui_rites"), _to_world.bind("rites"), str(kr) if kr > 0 else "", true],
			["Mail", Icons.res("ui_mail"), _to_world.bind("mail"), str(km) if km > 0 else ""],
			["Weekly event", Icons.res("ui_event"), _to_world.bind("event"), str(ke) if ke > 0 else "", true],
			["Powers & Aspects", Icons.res("ui_powers"), _to_world.bind("powers")],
			["God & champion", Icons.res("ui_god"), _to_world.bind("heroes")],
			["Shop", Icons.res("ichor"), open_shop]] if on else [])


## The shop, once the tutorial is over (GDD: nothing for sale before).
func open_shop() -> void:
	if Game.tut < 0:
		ShopScreen.open(self)


func _update_status() -> void:
	Hud.refresh_top(_top)
	var ready := 0
	for id in Game.buildings:
		if Buildings.storage(id, Game.level(id)) > 0.0 and Game.ready_output(id) >= Buildings.storage(id, Game.level(id)) * 0.25:
			ready += 1
	Hud.badge(_collect_btn, str(ready) if ready > 0 else "", true)
	var ks := Game.pass_open().size()
	Hud.badge(_shop_btn, str(ks) if ks > 0 else "", true)
	_shop_btn.visible = Game.tut < 0
	var parts := PackedStringArray()
	parts.append(Lang.f("Builders %d/%d", [Game.build_queue.size(), Game.builders()]))
	for j in Game.build_queue:
		parts.append(Lang.f("%s to level %d  %s", [Buildings.DEFS[j["id"]]["name"], int(j["to"]),
				WorldOverlay.clock_nb(float(j["left"]) / Game.bonus("build_speed"))]))
	if not Game.research_job.is_empty():
		var rj: Dictionary = Game.research_job
		parts.append(Lang.f("Research: %s %d  %s", [Buildings.RESEARCH[rj["id"]]["name"], int(rj["to"]),
				WorldOverlay.clock_nb(float(rj["left"]) / Game.bonus("build_speed"))]))
	var w := 0
	for t in Game.wounded:
		w += int(Game.wounded[t])
	if w > 0:
		parts.append(Lang.f("Wounded %d", w))
	_status_parts = parts
	if is_inside_tree():   # (a refresh can come while the city is being left)
		_place_status()


var _status_parts := PackedStringArray()


## What is being built and studied, one item a line under the running mission.
func _place_status() -> void:
	_status.text = "\n".join(_status_parts)
	UiKit.chip(_status, 326.0, 22, 21)


## Where the god's subtitle goes while a card reaches up under the top bar: the bar, right of the stocks (Sfx._place_sub).
func subtitle_bar() -> Rect2:
	if UiKit.open_top(_panel) > UiKit.SUBTITLE_FOOT:
		return Rect2()
	var x: float = _top["troops"].get_global_rect().position.x - 6.0
	return Rect2(x, 4.0, _panel.get_viewport_rect().size.x - x - 88.0, 64.0)


# ------------------------------------------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam.zoom_by(0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam.zoom_by(1.12)


func _over_ui(p: Vector2) -> bool:
	for c in _blockers:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			return true
	return false


func _on_touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		if _over_ui(e.position):
			return
		_touches[e.index] = e.position
		if _touches.size() == 1:
			_tap_ok = true
			_tap_start = e.position
			_tap_time = Time.get_ticks_msec() / 1000.0
		else:
			_tap_ok = false
			_pinch_d = _pinch_distance()
	else:
		if not _touches.has(e.index):
			return
		var single := _touches.size() == 1
		_touches.erase(e.index)
		var quick := Time.get_ticks_msec() / 1000.0 - _tap_time < TAP_TIME
		if single and _tap_ok and quick and not e.canceled and e.position.distance_to(_tap_start) < TAP_PX:
			_tap(e.position)
		_pinch_d = _pinch_distance() if _touches.size() >= 2 else 0.0


func _on_drag(e: InputEventScreenDrag) -> void:
	if not _touches.has(e.index):
		return
	var prev: Vector2 = _touches[e.index]
	_touches[e.index] = e.position
	if _touches.size() == 1:
		if _tap_ok:
			if e.position.distance_to(_tap_start) < TAP_PX:
				return
			_tap_ok = false
			prev = _tap_start
		cam.pan_screen(prev, e.position)
	else:
		var d := _pinch_distance()
		if _pinch_d > 0.0 and d > 0.0:
			cam.zoom_by(_pinch_d / d)
		_pinch_d = d


func _pinch_distance() -> float:
	var pts: Array = _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1]) if pts.size() >= 2 else 0.0


## What a building answers when it is tapped (the others: a storehouse door).
const TAP_SOUND := {"farm": "tap_farm", "lumbercamp": "tap_lumber", "quarry": "tap_quarry", "walls": "tap_quarry", "mine": "tap_quarry",
		"temple": "tap_temple", "sanctum": "tap_temple", "barracks": "tap_barracks", "archeryrange": "bow",
		"warcamp": "tap_barracks", "rallyhall": "tap_barracks", "stables": "tap_stables", "siegeworkshop": "build_start",
		"forge": "forge", "academy": "research", "greatforge": "forge",
		"groveofbeasts": "tap_stables", "ossuary": "hollow_death", "hall_of_law": "tap_temple", "stormharbor": "tap_store"}


func _tap(p: Vector2) -> void:
	if _tut() == Tutorial.PLANT:
		var gp0: Variant = cam.ground_at(p)
		if gp0 != null and Vector2((gp0 as Vector3).x, (gp0 as Vector3).z).distance_to(Vector2(0, 8)) < 14.0:
			_plant()
		return
	# output bubbles first
	for id in plots:
		var b: Sprite3D = plots[id]["bubble"]
		if b.visible and not cam.is_position_behind(b.global_position) \
				and cam.unproject_position(b.global_position).distance_to(p) < 50.0:
			_collect(id)
			return
	var g: Variant = cam.ground_at(p)
	if g == null:
		_close()
		return
	var gp := Vector2((g as Vector3).x, (g as Vector3).z)
	var best := ""
	var best_d := INF
	for id in plots:
		var d: float = (plots[id]["pos"] as Vector2).distance_to(gp)
		var r := 12.0 if id == "sanctum" else 8.0
		if d < r and d < best_d:
			best_d = d
			best = id
	if best == "" and absf(gp.length() - WALL_R) < 6.0:   # the wall ring (it has no plot; Walls missions need its card)
		best = "walls"
	if best == "":
		_close()
	else:
		SfxBus.play(TAP_SOUND.get(best, "tap_store"))
		_open(best)


func _collect(id: String) -> void:
	var got := Game.collect(id)
	if got.is_empty():
		return
	SfxBus.play("collect")
	var r: String = got.keys()[0]
	_show_toast(Lang.f("+%d %s", [got[r], r]))
	SkillFX.burst(self, plots[id]["node"].global_position + Vector3.UP * 12.0, Game.RES_COL[r], 1.2)


# ------------------------------------------------------------------------------------------------------ HUD

func _build_hud() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var names := CityOverlay.new()
	names.plots = plots
	names.cam = cam
	names.walls = _walls_name
	names.blockers = _blockers   # the same list: what is added to it later counts too
	_ui.add_child(names)
	Veil.sign = Game.domain
	_top = Hud.top(_ui, func(): _to_world("god"), func(): _to_world("season"), _open_menu, open_shop)
	_res_labels = _top["chips"]
	_blockers.append_array([_top["god"], _top["row"], _top["day"], _top["menu"]])
	_missions_btn = MissionCard.tracker(_ui, self)
	_missions_btn.position = Vector2(12, Hud.TOP_FOOT)
	_blockers.append(_missions_btn)
	_status = Label.new()
	_status.position = Vector2(12, Hud.TOP_FOOT)
	_status.add_theme_font_size_override("font_size", 22)
	_status.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78))
	_status.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
	_status.add_theme_constant_override("outline_size", 5)
	_status.mouse_filter = Control.MOUSE_FILTER_STOP
	HoldCard.on(_status, Details.city)
	_ui.add_child(_status)
	_blockers.append(_status)
	var nav := VBoxContainer.new()
	nav.name = "Nav"
	nav.add_theme_constant_override("separation", 5)
	nav.anchor_left = 1.0
	nav.anchor_right = 1.0
	nav.anchor_top = 1.0
	nav.anchor_bottom = 1.0
	nav.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	nav.grow_vertical = Control.GROW_DIRECTION_BEGIN
	nav.offset_right = -6
	nav.offset_left = -6 - 144
	nav.offset_bottom = -6
	nav.offset_top = -6
	_ui.add_child(nav)
	_blockers.append(nav)
	_shop_btn = Hud.medal(nav, "Shop", Icons.res("ichor"), open_shop, 88.0, "medal", 144.0)
	Hud.medal(nav, "Research", Icons.res("ui_codex"), func(): _open("academy"), 88.0, "medal", 144.0)
	_collect_btn = Hud.medal(nav, "Collect all", Icons.res("ui_gather"), func():
		var got := Game.collect_all()
		if got.is_empty():
			SfxBus.play("error")
			_show_toast("Nothing to collect yet.")
		else:
			SfxBus.play("collect")
			_show_toast(Lang.f("Collected %s", _res_text(got))), 88.0, "medal", 144.0)
	Hud.medal(nav, "World map", Icons.res("ui_map"), func(): Veil.go(get_tree(), WORLD), 122.0, "medal_big", 144.0)
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = -20
	_panel.offset_bottom = -20
	_panel.add_theme_stylebox_override("panel", UiSkin.panel())
	_panel.visible = false
	_ui.add_child(_panel)
	_blockers.append(_panel)
	_panel_box = VBoxContainer.new()
	_panel_box.add_theme_constant_override("separation", 10)
	UiKit.scroll_into(_panel, _panel_box)
	_toast = Label.new()
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.offset_top = 132
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 32)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	UiSkin.backed(_toast, 60.0, 14.0)
	_ui.add_child(_toast)
	if Game.tut >= 0:
		_guide = Guide.new()
		_guide.cam = cam
		_ui.add_child(_guide)
		_update_guide()


func _show_toast(t: String) -> void:
	_toast.text = Lang.t(t)
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_place_toast()
	var tw := create_tween()
	_toast_tween = tw
	tw.tween_interval(2.2)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.8)


var _toast_room := 0.0     # how wide the lane was then: a wider card since, and it is put there again
var _toast_lane := false   # the toast on screen was put in the lane beside an open card


## Is a building's card or a card over the city open (the toast then goes to the lane beside it)?
func _card_open() -> bool:
	var open := _panel.visible
	if _modal_parent:
		for c in _modal_parent.get_children():
			open = open or (c is Control and not c.is_queued_for_deletion())
	return open


func _place_toast() -> void:
	_toast_lane = _card_open()
	# one place (UiKit.place_toast): under the status line with nothing open; with a panel open, the lane at the foot
	# of the left column, beside the panel
	var y := 132.0
	var foot := _status.get_global_rect().end.y + 10.0
	if _guide and _guide._panel.is_visible_in_tree():
		y = maxf(y, _guide._panel.get_global_rect().end.y + 8.0)
	var view := _toast.get_viewport_rect().size
	_toast_room = UiKit.lane_free(_panel)
	UiKit.place_toast(_toast, _toast_lane, y, 340.0, foot, view.y - 20.0, _toast_room)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if UiKit.back_closes_card(get_tree()):   # a card over the city (Missions, Speed up, the notification offer)
			return
		if _panel.visible:
			_close()
		else:
			_leave()


static func _res_text(c: Dictionary) -> String:
	var parts := PackedStringArray()
	for r in Game.RES:
		if int(c.get(r, 0)) > 0:
			parts.append(Lang.f("%d %s", [int(c[r]), r]))
	return ", ".join(parts)


# ------------------------------------------------------------------------------------------------------ missions

## A card over the city (UiKit.modal; the Missions card): its backdrop keeps taps off the city, back closes it.
func _modal(title: String, width: int = 860, head: String = "") -> VBoxContainer:
	if _modal_parent == null:
		_modal_parent = Control.new()
		_modal_parent.set_anchors_preset(Control.PRESET_FULL_RECT)
		_modal_parent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(_modal_parent)
		_ui.move_child(_modal_parent, _toast.get_index())   # the toast stays on top
	var box := UiKit.modal(_modal_parent, title, width, head)
	for i in range(_blockers.size() - 1, -1, -1):   # closed cards leave the list
		if not is_instance_valid(_blockers[i]):
			_blockers.remove_at(i)
	_blockers.append(box.get_meta("backdrop"))
	return box


## Go from the Missions card: a building here opens its card with the camera on it and a glow; anything else is on
## the world map (MissionCard.pending carries it there).
func mission_go(go: Dictionary) -> void:
	if not is_inside_tree():   # Go waits 0.08 s for the button: the scene may have left for a battle by then
		return
	if String(go.get("to", "")) != "city":
		MissionCard.pending = go
		Veil.go(get_tree(), WORLD)
		return
	var id := String(go.get("building", "sanctum"))
	if not Buildings.DEFS.has(id):
		return
	var at := Vector2(0, WALL_R) if id == "walls" else (plots[id]["pos"] as Vector2) if plots.has(id) else Vector2.ZERO
	if cam.distance > 100.0:
		cam.zoom_by(80.0 / cam.distance)
	cam.look_at_point(Vector3(at.x, 0, at.y + cam.distance * 0.12))   # above the card that opens
	_open(id)
	var glow := Vector3(at.x, 6.0, at.y)
	if plots.has(id) and plots[id].get("node") is Node3D:
		glow = (plots[id]["node"] as Node3D).global_position + Vector3.UP * 6.0
	SkillFX.burst(self, glow, Color(1.0, 0.85, 0.4), 2.2)
	MissionCard.went["at"] = id


# ------------------------------------------------------------------------------------------------------ cards

func _clear() -> void:
	if not _panel.visible:   # opening, not a refresh
		SfxBus.play("panel_open")
		UiKit.appear(_panel)
	_panel.set_meta("shift", (Hud.SIDE_L - Hud.SIDE_R) * 0.5)
	for c in _panel_box.get_children():
		_panel_box.remove_child(c)
		c.queue_free()


func _close() -> void:
	if _panel.visible:
		SfxBus.play("panel_close")
	_panel.visible = false
	_panel_id = ""


## The widest a card may be and leave the buttons on the right alone.
func _room() -> float:
	return clampf(_panel.get_viewport_rect().size.x - Hud.SIDE_L - Hud.SIDE_R - 78.0, 720.0, 1212.0)


func _line(t: String, size: int = 25, col: Color = Color.WHITE) -> Label:
	var l := UiKit.label(_panel_box, t, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(minf(960.0, _room()), 0)
	return l


func _timer_text(id: String) -> String:
	var j := _job(id)
	if not j.is_empty():
		return Lang.f("Upgrading to %d: %s left", [int(j["to"]), WorldOverlay._clock(_left(j))])
	return ""


## What a building does at a level (with numbers where the game uses them).
func _effect(id: String, lv: int) -> String:
	var d: Dictionary = Buildings.DEFS[id]
	if lv <= 0:
		return ""
	if d.has("out"):
		return Lang.f("%d %s a minute, holds %d", [int(round(Buildings.rate(id, lv) * _production())), d["out"],
				int(Buildings.storage(id, lv))])
	match id:
		"sanctum":
			return Lang.f("other buildings up to level %d", lv)
		"warcamp":
			return Lang.f("%d troops per march", (30 + 10 * lv + int(_logistics())))
		"hospital":
			return Lang.f("%d beds, heals %d%% faster", [15 * lv, 10 * lv])
		"watchtower":
			return Lang.f("%d minutes of warning", (10 + 5 * lv))
		"storehouse":
			return Lang.f("keeps %d of each resource safe", (1000 + 1500 * lv))
		"academy":
			return Lang.f("research up to level %d", mini(5, (lv + 1) / 2))
		"forge":
			return Lang.f("gear up to tier %d", mini(5, (lv + 2) / 3))
		"barracks", "archeryrange", "stables", "siegeworkshop":
			return Lang.f("+%d%% training speed", (4 * (lv - 1)))
		"walls":
			return Lang.f("defenders take %d%% less damage", mini(50, 2 * lv))
	return ""


## The painted strip over each building's card (UiSkin.header).
const HEADS := {"sanctum": "powers", "temple": "gods", "academy": "library", "hospital": "rites", "walls": "pass",
	"watchtower": "pass", "farm": "fields", "lumbercamp": "fields", "quarry": "fields", "mine": "fields", "market": "event",
	"barracks": "yard", "archeryrange": "yard", "stables": "yard", "siegeworkshop": "yard", "forge": "yard",
	"warcamp": "war", "rallyhall": "war", "embassy": "mail", "greatforge": "gods", "stormharbor": "gods",
	"groveofbeasts": "gods", "ossuary": "gods", "hall_of_law": "gods"}


func _open(id: String) -> void:
	_clear()
	_panel_id = id
	var d: Dictionary = Buildings.DEFS[id]
	var lv := _lv(id)
	var strip := UiSkin.header(_panel_box, Lang.f("%s  ·  level %d", [d["name"], lv]) if lv > 0 else d["name"], HEADS.get(id, "city"), 38)
	UiKit.shrink(strip, minf(960.0, _room()) - 84.0 - 62.0)   # beside the X
	UiKit.close_x(strip, _close)
	# the building itself at the left, what it is and does beside it
	var w := minf(960.0, _room()) if id != "academy" else _room()
	var pic: Texture2D = null
	if ResourceLoader.exists("res://art/ui/buildings/%s.webp" % id):
		pic = load("res://art/ui/buildings/%s.webp" % id)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	_panel_box.add_child(body)
	var side := 232.0 if id != "academy" else 128.0
	if pic:
		var frame := Panel.new()
		frame.custom_minimum_size = Vector2(side, side)
		frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		frame.add_theme_stylebox_override("panel", UiSkin.tray("slot"))
		body.add_child(frame)
		var p := UiKit.picture(pic, side - 12.0)
		p.position = Vector2(6, 6)
		p.size = Vector2(side - 12.0, side - 12.0)
		if lv <= 0:
			p.modulate = Color(0.55, 0.55, 0.62)
		frame.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(col)
	var cw := w - (side + 16.0 if pic else 0.0)
	col.custom_minimum_size = Vector2(cw, 0)
	Gallery._wrap(col, _says(id), 22, Color(0.92, 0.87, 0.78), cw)
	var now := _effect(id, lv)
	if now != "" and id != "academy":   # (its researches need the room, and say how far they went)
		var nr := Gallery.tray(col, "row", 12)
		nr.add_child(UiKit.picture(Icons.res(d["out"] if d.has("out") else "ui_check"), 34))
		Gallery._wrap(nr, Lang.f("Now: %s", now), 22, Color(1.0, 0.96, 0.88), cw - 74.0)
	if d.has("out") and lv > 0:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		col.add_child(row)
		row.add_child(UiKit.picture(Icons.res(d["out"]), 44))
		var cap := Buildings.storage(id, lv)
		var rb := Gallery.bar(row, _ready_out(id), cap, "%s / %s" % [Lang.group(int(_ready_out(id))), Lang.group(int(cap))], 36.0, 21)
		rb.name = "Ready"
		var cb := UiKit.button(row, "Collect", func():
			_collect(id)
			_open(id), 200, 62)
		cb.add_theme_font_size_override("font_size", 25)
		cb.set_meta("fit_w", 230.0)
	if not _job(id).is_empty():
		var job := _job(id)
		var trow := HBoxContainer.new()
		trow.add_theme_constant_override("separation", 12)
		col.add_child(trow)
		trow.add_child(UiKit.picture(Icons.res("ui_build"), 44))
		var whole := maxf(1.0, float(job.get("total", job["left"])))
		var tb := Gallery.bar(trow, whole - float(job["left"]), whole, _timer_text(id), 40.0, 21)
		tb.get_child(0).name = "Timer"
		_hurry(trow, id, job)
	var why := _why_not(id)
	if lv < Buildings.MAX_LEVEL and _job(id).is_empty():
		var nxt := _effect(id, lv + 1)
		var nr := Gallery.tray(col, "row", 12)
		(nr.get_parent() as Control).name = "Next"
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", 2)
		nr.add_child(nv)
		var nl := UiKit.label(nv, Lang.f("Level %d", lv + 1), 23, UiKit.GOLD, true)
		nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if nxt != "":
			Gallery._wrap(nv, nxt, 20, Color(0.92, 0.87, 0.78), cw - 40.0)
		var pay := HFlowContainer.new()
		pay.add_theme_constant_override("h_separation", 16)
		pay.custom_minimum_size = Vector2(cw - 40.0, 0)
		nv.add_child(pay)
		var cost := Buildings.build_cost(id, lv + 1)
		for r in Game.RES:
			if int(cost.get(r, 0)) > 0:
				_pay(pay, Icons.res(r), UiKit.short(int(cost[r])), _have(r) >= int(cost[r]))
		_pay(pay, Icons.res("ui_wait"), WorldOverlay._clock(_build_secs(id, lv + 1)), true)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 14)
	(col if id != "academy" else _panel_box).add_child(row2)
	if _job(id).is_empty() and lv < Buildings.MAX_LEVEL:
		var b := UiKit.button(row2, "Build" if lv == 0 else "Upgrade", func():
			_try_build(id), 280 if id != "academy" else 240, 72)
		b.add_theme_font_size_override("font_size", 28)
		b.disabled = why != ""
		b.set_meta("fit_w", b.custom_minimum_size.x)
		HoldCard.on(row2, _about.bind(id))
		if why != "":
			var wl := UiKit.label(row2, why, 23, Color(1.0, 0.66, 0.55))
			wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if d.has("cls") and lv > 0:
		UiKit.button(row2, "Train", _to_train.bind(d["cls"]), 240, 76)
	if id == "academy":
		_research_rows(row2)
	if id == "hospital" and not _hurt().is_empty():
		_line(Lang.f("Healing: %s", _wounded_text()), 24, Color(0.75, 0.95, 0.75))
	_panel.visible = true


## A picture and an amount, red when the stock is short.
func _pay(parent: Node, icon: Texture2D, words: String, enough: bool) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	h.add_child(UiKit.picture(icon, 34))
	UiKit.label(h, words, 23, Color(1.0, 0.95, 0.86) if enough else Color(1.0, 0.55, 0.45)).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _wounded_text() -> String:
	var parts := PackedStringArray()
	for t in _hurt():
		parts.append(Lang.count(int(_hurt()[t]), Game.TROOP_NAME[t]))
	return ", ".join(parts)


const RESEARCH_ICON := {"harvest": "ui_gather", "masonry": "ui_build", "husbandry": "grain", "drill": "ui_attack", "plate": "ui_defend",
	"logistics": "ui_banner", "roads": "ui_march", "devotion": "faith", "litany": "ui_powers"}


func _research_rows(row: HBoxContainer) -> void:
	if not _study().is_empty():
		# beside Upgrade: a row of its own made the card scroll at 16:9 with larger text
		var sb := _hurry_study(row)
		row.move_child(sb, 1 if row.get_child_count() > 2 else -1)
	var grid := GridContainer.new()
	var cols := 3 if _room() >= 1000.0 else 2
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	_panel_box.add_child(grid)
	for id in Buildings.RESEARCH_ORDER:
		var r: Dictionary = Buildings.RESEARCH[id]
		if r.has("domain") and r["domain"] != _domain():
			continue
		var lv := _tech_lv(id)
		var why := _study_block(id)
		var running: bool = not _study().is_empty() and _study()["id"] == id
		var cw := floorf((_room() - 12.0 * (cols - 1)) / cols)
		var b := Button.new()
		b.name = "R_" + id
		b.tooltip_text = ""
		b.custom_minimum_size = Vector2(cw, 80)
		b.set_meta("bare", true)
		for st in [["normal", "row"], ["hover", "row"], ["pressed", "row_gold"], ["disabled", "slot" if not running else "row_gold"]]:
			b.add_theme_stylebox_override(st[0], UiSkin.tray(st[1], 14.0, 9.0))
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = why != ""
		var dim := why != "" and not running and lv < 5
		# its sign, its name over what it gives, the price or how long still
		var ic := UiKit.picture(Icons.res(RESEARCH_ICON.get(id, "domain_" + String(r.get("domain", _domain())))), 52)
		ic.position = Vector2(8, 14)
		ic.size = Vector2(52, 52)
		ic.modulate = Color(0.55, 0.55, 0.58) if dim else Color.WHITE
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
		var v := VBoxContainer.new()
		v.position = Vector2(68, 5)
		v.size = Vector2(cw - 78.0, 70)
		v.add_theme_constant_override("separation", -2)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(top)
		var nm := UiKit.label(top, r["name"], 21, Color(1.0, 0.90, 0.66) if not dim else Color(0.78, 0.73, 0.64))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiKit.shrink(nm, cw - 130.0)
		UiKit.label(top, "%d/5" % lv, 21, Color(1.0, 0.96, 0.86) if lv > 0 else Color(0.78, 0.73, 0.66))
		var tx := UiKit.label(v, r["text"], 19, Color(0.93, 0.88, 0.80) if not dim else Color(0.70, 0.66, 0.60))
		UiKit.shrink(tx, cw - 80.0)
		var pay := HBoxContainer.new()
		pay.add_theme_constant_override("separation", 4)
		pay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(pay)
		if running:
			UiKit.shrink(UiKit.label(pay, Lang.f("researching level %d", int(_study()["to"])), 19, Color(1.0, 0.86, 0.5)), cw - 80.0)
		elif lv < 5:
			var cost := Buildings.research_cost(lv + 1)
			for k in Game.RES:
				if int(cost.get(k, 0)) > 0:
					pay.add_child(UiKit.picture(Icons.res(k), 22))
					UiKit.label(pay, UiKit.short(int(cost[k])) + " ", 18, Color(0.93, 0.88, 0.80) if _have(k) >= int(cost[k]) else Color(1.0, 0.55, 0.45))
			pay.add_child(UiKit.picture(Icons.res("ui_wait"), 22))
			UiKit.label(pay, WorldOverlay._clock(_study_secs(lv + 1)), 18, Color(0.93, 0.88, 0.80))
		HoldCard.on(b, _about_research.bind(id))
		b.pressed.connect(_try_study.bind(id))
		grid.add_child(b)
