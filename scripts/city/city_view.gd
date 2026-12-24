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
## Wall sections, towers and the gatehouse are Tripo models (art/city/wall, tower, gatehouse); until a model
## exists its place falls back to simple textured shapes.
const WALL_GLB := "res://art/city/wall/SM_CityWall.glb"        # 10.8 m long (local Z), 3.6 m tall, origin on the floor
const TOWER_GLB := "res://art/city/tower/SM_CityTower.glb"
const GATE_GLB := "res://art/city/gatehouse/SM_CityGatehouse.glb"
const TOWER_R := 2.6


func _walls() -> void:
	var old := get_node_or_null("Walls")
	if old:
		old.queue_free()
	var root := Node3D.new()
	root.name = "Walls"
	add_child(root)
	var lv := Game.level("walls")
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
	Look.rim(root, 0.25)
	Batch.merge(root)


## The wall between two towers: as many model sections as fit, stretched a little to close the gap.
## The god in front of the Sanctum grows with the stage and wears its Aspects (GodLook): rebuilt when the stage,
## the body, an Aspect pick or the Ascended look changes.
func _update_god() -> void:
	if _god_root == null:
		return
	var sig := "%d|%s|%s|%s" % [Game.stage(), Game.god_body, str(Game.aspects), Game.ascended.has(Game.god_body)]
	if sig == _god_sig:
		return
	_god_sig = sig
	if is_instance_valid(_god):
		_god.queue_free()
	_god = GodLook.city_god(_god_root, Vector3(0, 0.6, 13.0), Game.domain, Game.stage(), Game.god_body, Game.aspects,
			Game.ascended.has(Game.god_body))


## Gold and warmth follow the Godseed stage (Look.stage_mood).
func _update_mood() -> void:
	var st: int = Game.stage()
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
		var k := (h + 4.5) / maxf(box.size.y, 0.1)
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
		out.append(DOMAIN_BUILDING[Game.domain] if id == "domain" else id)
	return out


func _build_city() -> void:
	plots["sanctum"] = {"pos": Vector2.ZERO}
	for i in INNER.size():
		var a := TAU * i / INNER.size() + PI / INNER.size() - PI / 2.0
		plots[INNER[i]] = {"pos": Vector2(cos(a), sin(a)) * INNER_R}
	for i in OUTER.size():
		var a := TAU * i / OUTER.size() - PI / 2.0 + 0.2
		var id: String = DOMAIN_BUILDING[Game.domain] if OUTER[i] == "domain" else OUTER[i]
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
	# face the Sanctum
	if pos.length() > 1.0:
		root.rotation.y = atan2(-pos.x, -pos.y)
	add_child(root)
	p["node"] = root
	var lv := Game.level(id)
	var d: Dictionary = Buildings.DEFS[id]
	var foot := 20.0 if id == "sanctum" else 12.0
	# art direction: no round stone pads. The Sanctum keeps its plaza (_ring); a building stands on the grass of its
	# fenced yard; an empty lot is a fenced dirt yard.
	if id == "sanctum":
		_plaza(root)
	elif lv <= 0:
		var base := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = foot * 0.4   # a small worked patch inside the yard, grass round it
		cm.bottom_radius = foot * 0.42
		cm.height = 0.12
		cm.radial_segments = 24
		base.mesh = cm
		base.position.y = 0.05
		base.material_override = GroundMat.make("plot")
		root.add_child(base)
	if id != "sanctum":
		_yard(root, id, foot * YARD_K, lv > 0)
	if lv > 0 and d["model"] != "" and not (id == "sanctum" and Game.tut == Tutorial.PLANT):
		var m: Node3D = MapProps.scene(Buildings.C + Buildings.model_at(id, lv)).instantiate()
		root.add_child(m)
		_cut_smoke(m, String(Buildings.model_at(id, lv)).get_file())
		_fit(m, foot * (1.12 + 0.15 * minf(lv, 25.0) / 25.0))
		if id == "sanctum":
			m.position.y += 0.6  # stands on its plaza
		elif lv >= 10:
			m.position.y += 0.62  # stands on its plinth (_tier_trim)
		MapProps.detail(m, 0.0 if id in ["archeryrange", "warcamp", "barracks", "market"] else 0.85)
		Look.corner_shade(root, foot * 1.25)
		if id != "sanctum":
			_tier_trim(root, foot, lv)
	elif lv <= 0:
		# an empty plot: packed dirt (GroundMat "plot"), loose stones round the rim, a few stakes
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		var rock := MapProps.tmat("T_Rock", 1.5, Color(0.85, 0.82, 0.78))
		var stones := SurfaceTool.new()  # all the stones of a plot in one mesh: one draw call
		stones.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sm := SphereMesh.new()
		sm.radial_segments = 6
		sm.rings = 3
		for k in 14:
			var a := TAU * k / 14.0 + rng.randf_range(-0.15, 0.15)
			var sz := rng.randf_range(0.25, 0.5)
			var at := Vector3(cos(a), 0, sin(a)) * foot * rng.randf_range(0.38, 0.44) + Vector3(0, 0.25, 0)
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(
					Vector3(sz * 2.0, sz * 1.1 * rng.randf_range(0.45, 0.7), sz * 2.0 * rng.randf_range(0.7, 1.2)))
			stones.append_from(sm, 0, Transform3D(b, at))
		var rk := MeshInstance3D.new()
		rk.mesh = stones.commit()
		rk.material_override = rock
		root.add_child(rk)
		for k in 4:
			var a := TAU * k / 4.0 + PI / 4.0
			var st := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.25, 1.2, 0.25)
			st.mesh = bm
			st.material_override = MapProps.tmat("T_WoodPlanks", 1.0)
			st.position = Vector3(cos(a), 0, sin(a)) * foot * 0.32 + Vector3(0, 0.6, 0)
			root.add_child(st)
		# a builder's timber pile and a sign by the gate: this is a site waiting for work
		var wood := MapProps.tmat("T_WoodPlanks", 1.0, Color(0.9, 0.78, 0.62))
		MapProps._begin()
		for row in 3:
			for k in 3 - row:
				MapProps._box(root, Vector3(2.6, 0.3, 0.3), wood,
						Vector3(-foot * 0.15, 0.15 + row * 0.28, foot * 0.1 + (k - (2 - row) * 0.5) * 0.32), PI * 0.5)
		MapProps._box(root, Vector3(0.12, 1.4, 0.12), wood, Vector3(foot * 0.18, 0.7, foot * 0.5))
		MapProps._box(root, Vector3(1.1, 0.6, 0.08), wood, Vector3(foot * 0.18, 1.3, foot * 0.5))
		MapProps._finish(root)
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
const VILLAGER_GLB := "res://art/city/villager/SK_CityVillager.glb"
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
	"market": [["stall0", 62, 1.02, 0, 0.95], ["stall1", 298, 1.02, 0, 0.95], ["barrel", 90, 1.0, 0, 1.0], ["crate", 270, 1.0, 0.4, 1.0]],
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
	var pale := Color(1.22, 1.08, 0.86)
	var warm := Color(1.02, 0.66, 0.40)
	var slate := Color(0.62, 0.60, 0.62)
	# [from, to, height, slice (3 stone, 10 cobble), colours of the two alternating segments, segments]
	_annulus(st, PLAZA_R - 1.6, PLAZA_R, 0.30, 3, pale * 0.92, pale * 0.84, 48)
	_riser(st, PLAZA_R, 0.0, 0.30, pale * 0.7)
	_riser(st, PLAZA_R - 1.6, 0.30, 0.58, pale * 0.75)
	_annulus(st, 16.3, PLAZA_R - 1.6, 0.58, 3, slate, slate * 0.9, 64)
	_annulus(gold, 16.12, 16.3, 0.59, 0, Color.WHITE, Color.WHITE, 64)
	_annulus(st, 10.4, 16.12, 0.58, 3, pale, warm, 32)
	_annulus(gold, 10.22, 10.4, 0.59, 0, Color.WHITE, Color.WHITE, 64)
	_annulus(st, 0.0, 10.22, 0.58, 3, pale, pale * 0.95, 32)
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
	var dl: Color = Look.DOMAIN_LIGHT.get(Game.domain, Look.DOMAIN_LIGHT["ember"])
	_divine = Look.divine_pool(root, Vector3(0, 0.6, 13.0), dl.lerp(Color.WHITE, 0.35), 15.0, 0.8)
	_update_mood()
	Batch.merge(root)
	_life(root)


## Moving life: banners in the domain colour round the plaza and at the gate, birds circling the Sanctum,
## villagers walking the streets (when their model is there).
func _life(root: Node3D) -> void:
	var main: Color = Game.banner_colour()
	for k in 6:
		var a := TAU * k / 6.0  # none due south, where the Seed stands
		Life.banner(root, Vector3(cos(a), 0, sin(a)) * 17.2 + Vector3(0, 0.6, 0), main, 5.0)  # all blow the same way
	Life.banner(root, Vector3(-4.5, 0, WALL_R - 9.0), main, 4.5)
	Life.banner(root, Vector3(4.5, 0, WALL_R - 9.0), main, 4.5)
	Life.birds(root, Vector3.ZERO, 22.0, 24.0, 8)
	if not ResourceLoader.exists(VILLAGER_GLB) or _paths.is_empty():
		return
	var ps: PackedScene = MapProps.scene(VILLAGER_GLB)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var n := 12 if GameSettings.quality == "high" else 6
	for i in n:
		var v := Villager.new()
		v.name = "Villager%d" % i
		v.speed = rng.randf_range(0.8, 1.15)
		var m: Node3D = ps.instantiate()
		m.scale = Vector3.ONE * 1.8 * rng.randf_range(0.95, 1.06)  # the export is 1 m tall
		var pts: Array[Vector2] = _paths[(i * 5) % _paths.size()]
		v.setup(m, pts, rng.randf(), rng.randf_range(-0.6, 0.6))
		root.add_child(v)
		Look.rim(m)
		Look.blob_shadow(v, 1.0)


## Buildings look richer as they grow (art direction: "three looks by level"): from level 10 a raised stone plinth
## and a pair of banners in the domain colour at the front; from level 20 also two lit braziers and a gold rim
## of light round the plinth. The plot root's +Z faces the Sanctum.
func _tier_trim(root: Node3D, foot: float, lv: int) -> void:
	if lv < 10:
		return
	var main: Color = Game.banner_colour()
	var r := foot * 0.6
	# a raised dressed-stone plinth with a darker edge course: reads as a step up from the yard
	var edge := MeshInstance3D.new()
	var ce := CylinderMesh.new()
	ce.top_radius = r
	ce.bottom_radius = r + 0.25
	ce.height = 0.6
	ce.radial_segments = 32
	edge.mesh = ce
	edge.position.y = 0.3
	edge.material_override = MapProps.tmat("T_StoneWall", 1.5, Color(0.62, 0.58, 0.54))
	root.add_child(edge)
	var top := MeshInstance3D.new()
	var ct := CylinderMesh.new()
	ct.top_radius = r - 0.35
	ct.bottom_radius = r - 0.35
	ct.height = 0.04
	ct.radial_segments = 32
	top.mesh = ct
	top.position.y = 0.62
	top.material_override = MapProps.tmat("T_Cobblestone", 2.0, Color(0.95, 0.9, 0.82))
	root.add_child(top)
	for side in [-1.0, 1.0]:
		Life.banner(root, Vector3(side * foot * 0.4, 0.6, foot * 0.62), main, 4.6 if lv < 20 else 6.0)
	if lv < 20:
		return
	# level 20+: two big lit braziers at the front and a pool of the god's light on the yard
	var dl: Color = Look.DOMAIN_LIGHT.get(Game.domain, Look.DOMAIN_LIGHT["ember"])
	for side in [-1.0, 1.0]:
		var at := Vector3(side * foot * 0.2, 0.6, foot * 0.66)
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
	Look.divine_pool(root, Vector3(0, 0.62, foot * 0.55), dl, foot * 1.1, 1.2)


## The forges came from the generator with their smoke as solid stone: grey funnels on the chimneys. Everything over this
## height is drawn in to the chimney under it and pressed flat; the game's own smoke rises instead.
## (a height for the whole model, or per chimney [x, z, how far its smoke spreads, height])
const SOLID_SMOKE := {"SM_CityForge.glb": 7.75, "SM_CityForgeGrand.glb": [[0.86, -3.4, 2.4, 6.55], [-1.25, 2.87, 1.2, 6.35]], "SM_CityGreatForgeGrand.glb": 6.9}
static var _smokeless := {}   # model file -> [mesh, chimneys]


func _cut_smoke(m: Node3D, file: String) -> void:
	if not SOLID_SMOKE.has(file):
		return
	var mi := m.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	if not _smokeless.has(file):
		var spec: Variant = SOLID_SMOKE[file]
		var vents: Array = spec if spec is Array else []
		var out := ArrayMesh.new()
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if not spec is Array:   # find the chimneys: groups of points just under the cut
				var groups := []
				for v in vs:
					if v.y > spec or v.y < float(spec) - 0.45:
						continue
					var home := -1
					for g in groups.size():
						if Vector2(v.x - groups[g][0].x, v.z - groups[g][0].z).length() < 0.9:
							home = g
							break
					if home < 0:
						groups.append([v])
					else:
						groups[home].append(v)
				for g in groups:
					var c := Vector3.ZERO
					for v in g:
						c += v / g.size()
					vents.append([c.x, c.z, INF, spec])
			var wide := []   # each chimney's own radius at its top
			for t in vents:
				var r := 0.0
				var n := 0
				for v in vs:
					var d := Vector2(v.x - t[0], v.z - t[1]).length()
					if v.y <= t[3] and v.y > float(t[3]) - 0.45 and d < 0.9:
						r += d
						n += 1
				wide.append(r / maxi(n, 1))
			for i in vs.size():
				var best := -1
				var near := INF
				for t in vents.size():
					var d := Vector2(vs[i].x - vents[t][0], vs[i].z - vents[t][1]).length()
					if vs[i].y > vents[t][3] and d < minf(near, vents[t][2]):
						best = t
						near = d
				if best >= 0:
					var off := Vector2(vs[i].x - vents[best][0], vs[i].z - vents[best][1]).limit_length(wide[best])
					vs[i] = Vector3(vents[best][0] + off.x, vents[best][3], vents[best][1] + off.y)
			arr[Mesh.ARRAY_VERTEX] = vs
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(s, mi.mesh.surface_get_material(s))
		_smokeless[file] = [out, vents]
	mi.mesh = _smokeless[file][0]
	if not _smokeless[file][1].is_empty():   # one plume is enough: smoke is not free on a phone
		var t: Array = _smokeless[file][1][0]
		Life.smoke(mi, Vector3(t[0], t[3], t[1]), 0.5)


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
	var lv := Game.level(id)
	var job := _job(id)
	if not job.is_empty():
		l.text = Lang.f("%s to level %d  %s", [d["name"], int(job["to"]), WorldOverlay._clock(float(job["left"]) / Game.bonus("build_speed"))])
		l.modulate = Color(1.0, 0.85, 0.45)
		l.set_meta("busy", true)   # CityOverlay: the amber plaque
	elif lv > 0:
		l.set_meta("busy", false)
		l.text = Lang.f("%s  %d", [d["name"], lv])
		l.modulate = Color.WHITE
	else:
		var why := Game.build_block(id)
		var open := why == "" or why in ["Not enough resources", "All builders busy"]
		l.text = Lang.f("Build %s", d["name"]) if open else ""   # locked plots stay quiet (their card says why)
		l.modulate = Color(0.85, 0.95, 0.75) if why == "" else Color(0.85, 0.85, 0.8)
	var b: Sprite3D = p["bubble"]
	var cap := Buildings.storage(id, lv)
	b.visible = cap > 0.0 and Game.ready_output(id) >= maxf(1.0, cap * 0.1)


## The wall ring's plaque, over the gatehouse: without a name nothing said that the walls can be tapped and raised.
func _walls_name() -> Array:
	var at := Vector3(0, 13.0, WALL_R)
	var nm: String = Buildings.DEFS["walls"]["name"]
	var job := _job("walls")
	if not job.is_empty():
		return [at, Lang.f("%s to level %d  %s", [nm, int(job["to"]), WorldOverlay._clock(float(job["left"]) / Game.bonus("build_speed"))]), true]
	var lv := Game.level("walls")
	return [at, Lang.f("%s  %d", [nm, lv]) if lv > 0 else Lang.f("Build %s", nm), false]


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
		at = plots[id]["node"].global_position
	else:
		return
	SkillFX.burst(self, at + Vector3.UP * 4.0, Color(1.0, 0.85, 0.4), 2.5)
	SfxBus.play("build_done")
	_show_toast(Lang.f("%s reached level %d.", [Buildings.DEFS[id]["name"], Game.level(id)]))
	if Game.tut < 0 and Game.stage() >= 1 and randf() < 0.35:   # now and then, or it wears off
		get_tree().create_timer(0.9).timeout.connect(_built_word.bind(Game.stage()))
	if _panel.visible and _panel_id == id:
		_open(id)
	_offer_notifications()


func _greet() -> void:
	SfxBus.god(Game.domain, "greet_soft" if Game.stage() < 2 else "greet", Game.voice_body())


func _built_word(st: int) -> void:
	if Game.stage() == st and not _growing:   # the build that raised the god: the stage line comes instead
		SfxBus.god(Game.domain, "built")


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
		SfxBus.god(Game.domain, "stage%d" % st)
	else:
		SfxBus.stage_line(Game.domain, st)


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
	for r in Game.RES:
		_res_labels[r].text = UiKit.short(int(Game.resources[r]))
	var rebuilt := false
	for id in plots:
		if int(_shown_levels.get(id, -1)) != Game.level(id):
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
	var sub = get_node("/root/Sfx").get("_sub")   # the god speaks, centred up there: the status line goes under it
	_status.position.y = sub.get_global_rect().end.y + 6.0 if sub is Control and sub.visible \
			and sub.get_global_rect().intersects(Rect2(Vector2(16, 72), _status.size)) else 72.0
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


func _update_status() -> void:
	var parts := PackedStringArray()
	parts.append(Lang.f("%s stage  ·  Day %d", [Game.stage_name(), Game.day]))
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


## The status line: one line left of the buttons (316 wide, from y 80), on two where that is too narrow; while a card
## reaches up there, one item a line in the column beside it (the line ran on under the card, cut off).
func _place_status() -> void:
	var view := get_viewport().get_visible_rect().size.x
	var lane := _panel.visible and _panel.get_global_rect().position.y < UiKit.CHIPS_FOOT
	_status.text = ("\n" if lane else "   |   ").join(_status_parts)
	var room := view - 370.0
	var fs := 24
	while not lane and fs > 19 and _status.get_theme_font("font").get_string_size(_status.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 62.0 > room:
		fs -= 1
	UiKit.chip(_status, UiKit.lane_free(_panel) if lane else room, fs, 20)


## Where the god's subtitle goes while a card reaches up under the top bar: the bar, right of the stocks (Sfx._place_sub).
func subtitle_bar() -> Rect2:
	if UiKit.open_top(_panel) > UiKit.SUBTITLE_FOOT:
		return Rect2()
	var x := 0.0
	for r in _res_labels:
		x = maxf(x, _res_labels[r].get_global_rect().end.x + 20.0)
	return Rect2(x, 2.0, _panel.get_viewport_rect().size.x - x - 8.0, 60.0)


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
	if Game.tut == Tutorial.PLANT:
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
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UiSkin.topbar())
	top.anchor_right = 1.0
	_ui.add_child(top)
	_blockers.append(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 26)
	top.add_child(hb)
	for r in Game.RES:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		hb.add_child(box)
		HoldCard.on(box, Details.resource.bind(r))
		var ic := TextureRect.new()
		ic.texture = Icons.res(r)
		ic.custom_minimum_size = Vector2(40, 40)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(ic)
		var l := UiKit.label(box, "0", 28)
		_res_labels[r] = l
	_status = Label.new()
	_status.position = Vector2(16, 72)
	_status.add_theme_font_size_override("font_size", 24)
	_status.add_theme_color_override("font_color", Color(1.0, 0.9, 0.7))
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	_status.add_theme_constant_override("outline_size", 6)
	_status.mouse_filter = Control.MOUSE_FILTER_STOP
	HoldCard.on(_status, Details.city)
	_ui.add_child(_status)
	_blockers.append(_status)
	var nav := VBoxContainer.new()
	nav.anchor_left = 1.0
	nav.anchor_right = 1.0
	nav.offset_left = -316
	nav.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	nav.offset_right = -16
	nav.offset_top = 80
	nav.add_theme_constant_override("separation", 12)
	_ui.add_child(nav)
	_blockers.append(nav)
	UiKit.button(nav, "World map", func():
		get_tree().change_scene_to_file(WORLD), 284, 72)
	UiKit.button(nav, "Collect all", func():
		var got := Game.collect_all()
		if got.is_empty():
			SfxBus.play("error")
			_show_toast("Nothing to collect yet.")
		else:
			SfxBus.play("collect")
			_show_toast(Lang.f("Collected %s", _res_text(got))), 284, 72)
	UiKit.button(nav, "Research", func(): _open("academy"), 284, 72)
	_missions_btn = UiKit.button(nav, "Missions", func(): MissionCard.open(self), 284, 72)
	MissionCard.dress(_missions_btn)
	for b in nav.get_children():   # the column stays as wide as the cards leave for it: "Collect all" made it 339
		b.set_meta("fit_w", 318.0)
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
	var y := maxf(132.0, _status.get_global_rect().end.y + 10.0) if _status.visible else 132.0
	if _guide and _guide._panel.is_visible_in_tree():
		y = maxf(y, _guide._panel.get_global_rect().end.y + 8.0)
	var view := _toast.get_viewport_rect().size
	_toast_room = UiKit.lane_free(_panel)
	UiKit.place_toast(_toast, _toast_lane, y, 340.0, y, view.y - 20.0, _toast_room)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if UiKit.back_closes_card(get_tree()):   # a card over the city (Missions, Speed up, the notification offer)
			return
		if _panel.visible:
			_close()
		else:
			get_tree().change_scene_to_file(WORLD)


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
		get_tree().change_scene_to_file(WORLD)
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
	return clampf(_panel.get_viewport_rect().size.x - 2.0 * 340.0 - 78.0, 720.0, 1212.0)


func _line(t: String, size: int = 25, col: Color = Color.WHITE) -> Label:
	var l := UiKit.label(_panel_box, t, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(minf(960.0, _room()), 0)
	return l


func _timer_text(id: String) -> String:
	var j := _job(id)
	if not j.is_empty():
		return Lang.f("Upgrading to %d: %s left", [int(j["to"]), WorldOverlay._clock(float(j["left"]) / Game.bonus("build_speed"))])
	return ""


## What a building does at a level (with numbers where the game uses them).
func _effect(id: String, lv: int) -> String:
	var d: Dictionary = Buildings.DEFS[id]
	if lv <= 0:
		return ""
	if d.has("out"):
		return Lang.f("%d %s a minute, holds %d", [int(round(Buildings.rate(id, lv) * Game.bonus("production"))), d["out"],
				int(Buildings.storage(id, lv))])
	match id:
		"sanctum":
			return Lang.f("other buildings up to level %d", lv)
		"warcamp":
			return Lang.f("%d troops per march", (30 + 10 * lv + int(Game.tech("logistics"))))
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
	var lv := Game.level(id)
	var strip := UiSkin.header(_panel_box, Lang.f("%s  ·  level %d", [d["name"], lv]) if lv > 0 else d["name"], HEADS.get(id, "city"), 38)
	UiKit.shrink(strip, minf(960.0, _room()) - 84.0 - 62.0)   # beside the X
	UiKit.close_x(strip, _close)
	_line(d["text"], 24, Color(0.85, 0.82, 0.76))
	var now := _effect(id, lv)
	if now != "" and (id != "academy" or _room() >= 1000.0):   # (larger text: the researches need the room, and say how far they went)
		_line(Lang.f("Now: %s", now), 25)
	if d.has("out") and lv > 0:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_panel_box.add_child(row)
		UiKit.label(row, Lang.f("Ready: %d %s", [Game.ready_output(id), d["out"]]), 26, Game.RES_COL[d["out"]].lightened(0.3))
		UiKit.button(row, "Collect", func():
			_collect(id)
			_open(id), 220, 64)
	if not _job(id).is_empty():
		var trow := HBoxContainer.new()
		trow.add_theme_constant_override("separation", 14)
		_panel_box.add_child(trow)
		var timer := UiKit.label(trow, _timer_text(id), 26, Color(1.0, 0.85, 0.45))
		timer.name = "Timer"
		timer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiKit.button(trow, "Speed up", func(): SpeedupModal.open(_ui, "build:" + id, d["name"]), 240, 60)
	var why := Game.build_block(id)
	if lv < Buildings.MAX_LEVEL and _job(id).is_empty():
		var nxt := _effect(id, lv + 1)
		_line(Lang.f("Level %d (%s):  %s   ·   %s" if nxt != "" else "Level %d%s:  %s   ·   %s", [lv + 1, nxt,
				_res_text(Buildings.build_cost(id, lv + 1)),
				WorldOverlay._clock(Buildings.build_time(id, lv + 1) / Game.bonus("build_speed"))]), 24)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 14)
	_panel_box.add_child(row2)
	if _job(id).is_empty() and lv < Buildings.MAX_LEVEL:
		var b := UiKit.button(row2, "Build" if lv == 0 else "Upgrade", func():
			var r := Game.start_build(id)
			if r != "":
				SfxBus.play("error")
				_show_toast(r)
			else:
				SfxBus.play("build_start")
				_open(id), 300 if id != "academy" else 240, 76)
		b.disabled = why != ""
		b.set_meta("fit_w", b.custom_minimum_size.x)
		HoldCard.on(row2, Details.building.bind(id, _effect))
		if why != "":
			var wl := UiKit.label(row2, why, 24, Color(1.0, 0.6, 0.5))
			wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if d.has("cls") and lv > 0:
		UiKit.button(row2, "Train", func():
			get_tree().change_scene_to_file(WORLD)
			Game.set_meta("open_city_panel", d["cls"]), 240, 76)
	if id == "academy":
		_research_rows(row2)
	if id == "hospital" and not Game.wounded.is_empty():
		_line(Lang.f("Healing: %s", _wounded_text()), 24, Color(0.75, 0.95, 0.75))
	_panel.visible = true


func _wounded_text() -> String:
	var parts := PackedStringArray()
	for t in Game.wounded:
		parts.append(Lang.count(int(Game.wounded[t]), Game.TROOP_NAME[t]))
	return ", ".join(parts)


static var _research_fs := 21      # the letters that fitted last time (this window, this language)
static var _research_for := ""


## The Academy's list without scrolling: letters a step smaller (down to 16) while the card is taller than its room
## (16:9 with larger text: two columns, 20-30 units too many).
func _research_fit(grid: GridContainer) -> void:
	var tree := get_tree()   # kept: the city can be left while this waits, and has no tree then
	while tree and _research_fs > 16:
		await tree.process_frame
		await tree.process_frame
		if not is_inside_tree() or not is_instance_valid(grid) or not grid.is_visible_in_tree():
			return
		var sc := _panel_box.get_parent() as ScrollContainer
		if _panel_box.get_combined_minimum_size().y <= sc.get_viewport_rect().size.y - 130.0:   # (UiKit.scroll_into's room)
			return
		_research_fs -= 1
		for b in grid.get_children():
			b.add_theme_font_size_override("font_size", mini(b.get_theme_font_size("font_size"), _research_fs))
			UiKit.wrap_text(b)


func _research_rows(row: HBoxContainer) -> void:
	var here := "%s %s" % [Lang.code, get_viewport().get_visible_rect().size]
	if _research_for != here:
		_research_for = here
		_research_fs = 21
	if not Game.research_job.is_empty():
		# beside Upgrade: a row of its own made the card scroll at 16:9 with larger text
		var sb := UiKit.button(row, "Speed up research", func(): SpeedupModal.open(_ui, "research", "Research"), 280, 76)
		sb.add_theme_font_size_override("font_size", 20)
		sb.set_meta("fit_w", 350.0)
		row.move_child(sb, 1 if row.get_child_count() > 2 else -1)
	var grid := GridContainer.new()
	var cols := 3 if _room() >= 1000.0 else 2
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	_panel_box.add_child(grid)
	for id in Buildings.RESEARCH_ORDER:
		var r: Dictionary = Buildings.RESEARCH[id]
		if r.has("domain") and r["domain"] != Game.domain:
			continue
		var lv := int(Game.research.get(id, 0))
		var why := Game.research_block(id)
		var running: bool = not Game.research_job.is_empty() and Game.research_job["id"] == id
		var txt := Lang.f("%s %d/5  ·  %s", [r["name"], lv, r["text"]])
		if running:
			txt += "\n" + Lang.f("researching level %d", int(Game.research_job["to"]))
		elif lv < 5:
			txt += "\n%s  ·  %s" % [_res_text(Buildings.research_cost(lv + 1)),
					WorldOverlay._clock(Buildings.research_time(lv + 1) / Game.bonus("build_speed"))]
		var b := Button.new()
		b.text = txt
		b.custom_minimum_size = Vector2(floorf((_room() - 12.0 * (cols - 1)) / cols), 0)
		b.set_meta("bare", true)   # the square-cornered plate: two or three lines of plain text
		UiSkin.clear_ends(b, 0.0, true)
		b.add_theme_font_override("font", ThemeDB.fallback_font)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", mini(21 if cols == 2 else 20, _research_fs))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = why != ""
		HoldCard.on(b, Details.research.bind(id))
		b.pressed.connect(func():
			var w := Game.start_research(id)
			if w != "":
				SfxBus.play("error")
				_show_toast(w)
			else:
				SfxBus.play("research")
			_open("academy"))
		grid.add_child(b)
		UiKit.wrap_text(b, b.custom_minimum_size.x)
	_research_fit(grid)
