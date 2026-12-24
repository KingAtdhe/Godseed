extends Node3D
## GODSEED world map (main scene). The ringed world from WorldGen, the structures from MapProps, marches from Game.
##
## Phone:  tap your city = train troops       tap a node = send gatherers        tap a Hollow lair = attack it
##         tap a Pass = capture it (opens the way into the next ring)          tap a shrine = take it (Faith)
##         tap a march = its details / recall  drag = pan                         pinch = zoom
## Mouse:  click = tap, wheel = zoom.  Keys: H = home, Esc = close the panel.
## A march that reaches a lair, Pass or shrine opens the battle; its survivors walk home with the loot.

const BATTLE := "res://scenes/game/Battlefield.tscn"
const SHOWCASE := "res://scenes/test/UnitShowcase.tscn"
const CITY := "res://scenes/city/City.tscn"
const TAP_PX := 18.0
const TAP_TIME := 0.45
const RES_NAME := {"grain": "Grain field", "timber": "Timber forest", "stone": "Stone quarry", "ore": "Ore mine"}

var gen: WorldGen
var cam: RTSCamera
var site_nodes := {}            # site id -> Node3D
var march_views := {}           # march id -> MarchView
var selected_march := -1
var _panel_site := ""

var _touches := {}
var _tap_ok := false
var _tap_start := Vector2.ZERO
var _tap_time := 0.0
var _pinch_d := 0.0

var _res_labels := {}
var _army_label: Label
var _march_box: VBoxContainer
var _panel: PanelContainer
var _panel_box: VBoxContainer
var _toast: Label
var _toast_tween: Tween
var _blockers: Array[Control] = []
var _send_counts := {}
var _send_hero := false
var _send_kind := ""
var _keep := {}   # the march picked in a panel that opens anew by itself (_process): kind, units, hero
var _leaving := false


func _ready() -> void:
	Game.settle_away()
	var t0 := Time.get_ticks_msec()
	gen = WorldGen.island()
	Saga.patch_map(gen.sites, Game.age)   # this Age's island: a lair turned to ruins, a Pass collapsed...
	var t1 := Time.get_ticks_msec()
	_build_world()
	var t2 := Time.get_ticks_msec()
	_build_sites()
	_build_bridges()
	_build_statues()
	var saga_look := SagaLook.new()   # the Saga's events on the map: sieges, caravans, vaults, the war's light
	add_child(saga_look)
	saga_look.setup(self)
	var t3 := Time.get_ticks_msec()
	_build_nature()
	var t4 := Time.get_ticks_msec()
	_build_hud()
	print("world map: generate %d ms, terrain+water %d ms, sites %d ms, nature %d ms, hud %d ms" % [
			t1 - t0, t2 - t1, t3 - t2, t4 - t3, Time.get_ticks_msec() - t4])
	Game.changed.connect(_on_game_changed)
	Game.stage_up.connect(_on_stage_up)
	_built_domain = Game.domain
	SfxBus.music("theme_" + Game.domain)   # each domain has its theme (GDD Audio)
	add_child(Footsteps.new().setup(_on_foot, func(p): return gen.biome_at(Vector2(p.x, p.z))))
	Game.battle_ready.connect(_on_battle_ready)
	Game.march_arrived.connect(_on_march_arrived)
	Game.march_home.connect(_on_march_home)
	Game.built.connect(_on_built)
	Game.researched.connect(_on_researched)
	Game.training_done.connect(_on_trained)
	Game.site_lost.connect(_on_site_lost)
	Game.raid_coming.connect(_on_raid_coming)
	Game.codex_unlocked.connect(_on_codex)
	Game.mail_came.connect(_on_mail)   # a method: a lambda without `self` stays connected after the map is freed
	Game.raid_arrived.connect(_on_raid_arrived)
	Game.defence_ui = true
	_go_home()
	_listen()
	_refresh_hud()
	# sites captured in the battle that just ended
	for fx in Game.pending_fx:
		if site_nodes.has(fx[0]):
			var at: Vector3 = site_nodes[fx[0]].global_position
			SkillFX.burst(self, at + Vector3.UP * 3.0, Color(0.5, 1.0, 0.55), 2.5)
			_show_toast("Pass captured!" if fx[1] == "pass" else "Shrine captured!")
			SfxBus.play("capture")
	Game.pending_fx.clear()
	# a march reached its camp while another scene was open
	for m in Game.marches:
		if m["phase"] == "battle":
			if Game.fight_over(m):   # the march before it finished the job
				m["phase"] = "back"
				_on_march_arrived(m)
				continue
			_on_battle_ready(m)
			break
	if not MissionCard.pending.is_empty() and MissionCard.pending.get("to", "") != "city":   # Go from the city's Missions
		var go := MissionCard.pending
		MissionCard.pending = {}
		mission_go.call_deferred(go)
	if Game.has_meta("open_city_panel"):  # "Train" from a building in the city
		_train_class = Game.get_meta("open_city_panel")
		Game.remove_meta("open_city_panel")
		_open_site(gen.site("home"))
	if Game.new_realm:
		Game.new_realm = false
	elif not Game.away_report.is_empty():
		_away_panel(Game.away_report)
		Game.away_report = {}
	if not Game.return_gift.is_empty():
		_return_gift_modal()
	if not Game.defence_result.is_empty():
		_defence_report()
	if Game.tut >= 0:
		_guide = Guide.new()
		_guide.cam = cam
		_hud.add_child(_guide)


# ------------------------------------------------------------------------------------------------------ world

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.5, 0.68, 0.82)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.66, 0.72)
	e.ambient_light_energy = 0.6
	Look.sky_ambient(e, 0.75)
	Look.grade(e, 1.08, 1.0, 1.0, 1.2)  # contrast, saturation, glow on lava, Seeds and crystals
	e.fog_enabled = true
	e.fog_light_color = Color(0.46, 0.62, 0.78)
	e.fog_density = 0.00028   # a breath of haze far out; more turned the whole-world view pale
	env.environment = e
	add_child(env)
	Look.vignette(self, 0.3)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL  # one shadow pass: phones
	add_child(sun)

	var tm := ShaderMaterial.new()
	tm.shader = load("res://shaders/terrain.gdshader")
	tm.set_shader_parameter("albedo_arr", load("res://art/terrain/T_GroundArray_BC.png"))
	tm.set_shader_parameter("normal_arr", load("res://art/terrain/T_GroundArray_N.png"))
	var mnoise := NoiseTexture2D.new()  # soft large-scale light/dark patches that hide texture repeats
	mnoise.width = 256
	mnoise.height = 256
	mnoise.seamless = true
	var fn := FastNoiseLite.new()
	fn.seed = 7
	fn.frequency = 0.012
	mnoise.noise = fn
	mnoise.generate_mipmaps = true
	tm.set_shader_parameter("macro_noise", mnoise)
	tm.set_shader_parameter("soil", load("res://art/textures/T_Soil.png"))
	tm.set_shader_parameter("high_quality", GameSettings.quality == "high")
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	for m in gen.build_chunks():
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = tm
		if m.get_aabb().end.y < 5.0:   # flat land throws no shadow worth a draw
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		terrain.add_child(mi)
	add_child(terrain)

	var sea := MeshInstance3D.new()
	var sp := PlaneMesh.new()
	sp.size = Vector2(6000, 6000)
	sp.subdivide_width = 1
	sp.subdivide_depth = 1
	sea.mesh = sp
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/water.gdshader")
	wm.set_shader_parameter("surface", load("res://art/textures/T_Water.png"))
	wm.set_shader_parameter("has_depth", true)
	wm.set_shader_parameter("depth_map", gen.height_texture())
	wm.set_shader_parameter("map_half", WorldGen.HALF.x)
	sea.material_override = wm
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

	var marsh := MeshInstance3D.new()
	var mp := CylinderMesh.new()  # a disc over the marsh sector, kept inside the coast
	mp.top_radius = 38.0   # clear of the beach
	mp.bottom_radius = 38.0
	mp.height = 0.02
	mp.radial_segments = 40
	marsh.mesh = mp
	var mm := ShaderMaterial.new()
	mm.shader = wm.shader
	mm.set_shader_parameter("has_depth", true)
	mm.set_shader_parameter("depth_map", wm.get_shader_parameter("depth_map"))
	mm.set_shader_parameter("map_half", WorldGen.HALF.x)
	mm.set_shader_parameter("level", WorldGen.MARSH_POOL_Y)
	mm.set_shader_parameter("deep_at", Vector2(0.0, 0.22))
	mm.set_shader_parameter("foam_amount", 0.0)
	mm.set_shader_parameter("shallow_color", Color(0.17, 0.27, 0.17, 0.72))
	mm.set_shader_parameter("deep_color", Color(0.07, 0.19, 0.17, 0.95))
	mm.set_shader_parameter("crest_color", Color(0.55, 0.7, 0.6, 1.0))
	mm.set_shader_parameter("wave_scale", 0.15)
	mm.set_shader_parameter("speed", 0.12)
	mm.set_shader_parameter("surface", load("res://art/textures/T_MarshWater.png"))
	mm.set_shader_parameter("surface_tile", 9.0)
	mm.set_shader_parameter("surface_amount", 0.75)
	marsh.material_override = mm
	var mc := WorldGen.polar(150.0, 116.0)
	marsh.position = Vector3(mc.x, WorldGen.MARSH_POOL_Y, mc.y)
	marsh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marsh)

	var lava := MeshInstance3D.new()
	var lp := CylinderMesh.new()
	lp.top_radius = WorldGen.GODWELL_R + 3.0
	lp.bottom_radius = WorldGen.GODWELL_R + 3.0
	lp.height = 0.02
	lp.radial_segments = 48
	lava.mesh = lp
	var lm := ShaderMaterial.new()
	lm.shader = load("res://shaders/lava.gdshader")
	lm.set_shader_parameter("surface", load("res://art/textures/T_Lava.png"))
	lava.material_override = lm
	lava.position = Vector3(0, WorldGen.LAVA_Y, 0)
	lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lava)
	var heat := OmniLight3D.new()  # warm light over the Ember lands
	heat.light_color = Color(1.0, 0.42, 0.12)
	heat.light_energy = 1.0
	heat.omni_range = 45.0
	heat.position = Vector3(0, 18.0, 0)
	add_child(heat)

	add_child(MapProps.clouds(22, 5))

	cam = RTSCamera.new()
	cam.pitch_deg = 50.0
	cam.min_distance = 14.0
	cam.max_distance = 330.0
	cam.distance = 75.0
	cam.bounds = Rect2(-170, -170, 340, 340)
	add_child(cam)
	cam.far = 1600.0


func _build_sites() -> void:
	for s in gen.sites:
		var p: Vector2 = s["pos"]
		var y := gen.height_at(p.x, p.y)
		var n: Node3D
		var sd := hash(s["id"])
		var outward := PI * 0.5 - deg_to_rad(float(s.get("ang", 0.0)))  # local +Z toward the rim
		match s["kind"]:
			"city":
				n = MapProps.city(s["team"], sd)
			"heart":
				n = MapProps.temple(gen.height_at(0.0, WorldGen.HEART_R + 6.0), WorldGen.HEART_H, WorldGen.HEART_R)
				y = WorldGen.HEART_H
			"gate":
				n = MapProps.gate()
				n.rotation.y = outward
				n.scale = Vector3.ONE * 0.72
			"pass":
				n = MapProps.pass_fortress(s["tier"])
				n.rotation.y = outward
				gen.set_pass_open(s["id"], Game.held(s["id"]))
			"shrine":
				n = MapProps.shrine()
			"lair":
				n = MapProps.lair(s["level"], sd)
			"behemoth":
				n = MapProps.behemoth(UnitDefs.behemoth_today())
			"node":
				n = MapProps.field(s["res"], sd)
				Game.init_site(s["id"], s["size"])
			"ruin":
				n = MapProps.ruin(sd)
		n.position = Vector3(p.x, y, p.y)
		add_child(n)
		site_nodes[s["id"]] = n


## Short name of a site for panels and lists.
func site_label(s: Dictionary) -> String:
	match s["kind"]:
		"node":
			return Lang.f("%s Lv %d", [RES_NAME[s["res"]], s["level"]])
		"lair":
			return Lang.f("Hollow lair Lv %d", s["level"])
		"pass":
			return Lang.f("%s (Guardian Lv %d)", [s["name"], s["level"]])
		"shrine":
			return "Shrine"
		"ruin":
			return Lang.f("Ruins Lv %d", int(s.get("level", 3)))
		"behemoth":
			return Lang.f("Behemoth: %s", Lang.cap(Lang.t(UnitDefs.display_name(UnitDefs.behemoth_today())).trim_prefix("the ")))
	return Lang.t(s.get("name", String(s["kind"]).capitalize()))


## Centres the camera on the player's city.
func _go_home() -> void:
	var h: Vector2 = gen.site("home")["pos"]
	cam.look_at_point(Vector3(h.x, 0, h.y - 8.0))


## Stone bridges where the roads cross the rivers.
## The world's models stay cached while the map is open; let them go when a battle or the showcase opens.
func _exit_tree() -> void:
	Game.defence_ui = false
	SfxBus.war_bed(false)
	MapProps._scenes.clear()


## Statues of the gods that won an Age (GDD: the winners stand as giant statues on the next map), on the
## Godwell's rim between the Gates.
func _build_statues() -> void:
	var won: Array = Game.pantheon.filter(func(e): return int(e["rank"]) == 1)
	for i in won.size():
		var body: String = won[i]["god"]
		if not UnitDefs.GODS.has(body):
			continue
		var d: Dictionary = UnitDefs.look(body)   # a second body that has not come yet stands as the first
		var path: String = "res://art/flameborn/Flameborn_anim.glb" if d.get("scene", "") == "Flameborn" \
				else str(d.get("sk", d.get("sm", "")))
		if path == "" or not ResourceLoader.exists(path):
			continue
		var p := WorldGen.polar(30.0 + 60.0 * (i % 6), WorldGen.GODWELL_R + 4.0)
		var root := Node3D.new()
		root.position = Vector3(p.x, gen.height_at(p.x, p.y), p.y)
		root.rotation.y = atan2(-p.x, -p.y)
		add_child(root)
		var stone := MapProps.tmat("T_StoneWall", 1.0, Color(0.82, 0.8, 0.76))
		var plinth := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.2
		cm.bottom_radius = 2.6
		cm.height = 1.6
		plinth.mesh = cm
		plinth.position.y = 0.8
		plinth.material_override = stone
		root.add_child(plinth)
		var m: Node3D = (load(path) as PackedScene).instantiate()
		root.add_child(m)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = stone
		var bb := AABB()
		var first := true
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			bb = ab if first else bb.merge(ab)
			first = false
		var k := 9.0 / maxf(0.1, bb.size.y)
		m.scale = Vector3.ONE * k
		m.position.y = 1.6 - (bb.position.y - root.global_position.y) * k


func _build_bridges() -> void:
	for b in gen.bridges:
		var s := _bridge_span(b[0], b[1])
		var n := MapProps.bridge()
		n.position = Vector3(s[0].x, 0.15, s[0].y)
		n.rotation.y = atan2(s[1].x, s[1].y)   # the bridge's length (local Z) along the road
		n.scale = Vector3(1.0, 1.0, s[2] / 16.1)
		n.set_meta("bridge", true)
		add_child(n)


## Where a bridge stands: [middle, direction, length]. The road and river lines cross somewhere in the water, not in
## its middle, and the river is wider in its bends: go out both ways until the bank, turning up to 30 degrees off the
## road where that finds a shorter way over. Drawing only: marches walk the road as before.
func _bridge_span(p: Vector2, d: Vector2) -> Array:
	var best := [p, d, 16.1]
	var least := INF
	for turn in [0.0, 10.0, -10.0, 20.0, -20.0, 30.0, -30.0]:
		var dir := d.rotated(deg_to_rad(turn))
		var ends := [0.0, 0.0]
		for side in 2:
			var sgn := 1.0 if side == 0 else -1.0
			var r := 2.0
			while r < 20.0 and gen.height_at(p.x + dir.x * r * sgn, p.y + dir.y * r * sgn) < 0.35:
				r += 0.5
			ends[side] = r + 1.0   # a metre onto the bank
		var length: float = ends[0] + ends[1]
		if length + absf(turn) * 0.1 < least:
			least = length + absf(turn) * 0.1
			best = [p + dir * (ends[0] - ends[1]) * 0.5, dir, maxf(length, 12.0)]
	return best


func _build_nature() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var xf: Array[Transform3D] = []
	var cols := PackedColorArray()
	var kinds := PackedByteArray()
	var snow := PackedFloat32Array()
	var spires: Array[Transform3D] = []
	# ground dressing: [tufts, flowers, rocks], each [transforms, colours]
	var dress := [[[], []], [[], []], [[], []]]
	for i in 15000:
		var x := rng.randf_range(-168, 168)
		var z := rng.randf_range(-168, 168)
		var tree := i < 9000
		if Vector2(x, z).length() > WorldGen.ISLAND_R + 2.0:
			continue
		var h := gen.height_at(x, z)
		var rd := gen.road_at(x, z)
		if h < 0.6 or rd < (4.0 if tree else 3.0) or _near_site(Vector2(x, z), 4.0 if tree else 1.5):
			continue
		var core := gen.core_mask(x, z)
		if core > 0.3:
			if i < 6500 and core > 0.6 and rng.randf() < 0.25 and h > WorldGen.LAVA_Y + 0.4:
				var s := rng.randf_range(0.5, 1.4)
				spires.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.6), s)), Vector3(x, h - 0.3, z)))
			continue
		var marsh := gen.marsh_mask(x, z)
		var forest := gen.biome_w(x, z, "forest")
		var steppe := gen.biome_w(x, z, "steppe")
		var sn := gen.snow_mask(x, z)
		# 0..1, the heart of a wood .. open ground
		var clump := gen._n_hill.get_noise_2d(x * 2.5 + 400.0, z * 2.5) * 0.5 + 0.5
		if not tree:
			_dress(rng, dress, Vector3(x, h, z), clump, marsh, steppe, forest, sn)
			continue
		if h > 8.0 or (marsh > 0.5 and h < WorldGen.MARSH_POOL_Y + 0.1):
			continue
		# woods with clearings between them: thick where the noise says so, a lone tree here and there elsewhere
		var dens := 0.05 + 0.75 * smoothstep(0.52, 0.66, clump + forest * 0.1 - steppe * 0.06)
		dens *= 1.0 - steppe * 0.6 - marsh * 0.25
		if rng.randf() > dens:
			continue
		# pines in the forest, snow and marsh sectors, mostly oaks on open grass and steppe
		var pine_p := 0.35 + forest * 0.5 + sn + marsh * 0.4 - steppe * 0.2
		var kind := 0 if rng.randf() < pine_p else 1
		var s := rng.randf_range(0.8, 1.35) * (1.0 if kind == 0 else 0.9)
		var tilt := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.06))
		xf.append(Transform3D(tilt * Basis().rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, h - 0.15, z)))
		# leaf tint around white: a little darker and bluer in the marsh, warmer on the steppe
		var tint := Color(1, 1, 1).lerp(Color(0.8, 0.88, 0.78), rng.randf())
		if marsh > 0.3:
			tint = Color(0.72, 0.8, 0.72)
		elif steppe > 0.4:
			tint = tint * Color(1.05, 1.0, 0.85)
		if kind == 1:
			tint = tint * Color(0.86, 0.92, 0.82)   # the oak's painted leaves are brighter than the pine's
		# none on a bridge's ends (dropped here, after the dice, so every other tree keeps its place)
		if gen.bridges.any(func(b): return (b[0] as Vector2).distance_to(Vector2(x, z)) < 11.0):
			xf.pop_back()
			continue
		cols.append(tint)
		kinds.append(kind)
		snow.append(clampf((sn - 0.25) * 1.6, 0.0, 0.85))
	add_child(MapProps.forest(xf, cols, kinds, snow))
	add_child(MapProps.spires(spires))
	add_child(MapProps.dressing(dress))


## One spot of ground dressing: a group of tufts, reeds or flowers, or a few rocks, by the land it lies in.
func _dress(rng: RandomNumberGenerator, dress: Array, at: Vector3, clump: float, marsh: float, steppe: float,
		forest: float, sn: float) -> void:
	var rock_p := 0.1 + sn * 0.12 + steppe * 0.08 + (0.3 if at.y > 4.5 else 0.0)
	if rng.randf() < rock_p:
		for q in rng.randi_range(1, 3):
			var r := rng.randf_range(0.25, 0.8) * (1.25 if q == 0 else 0.6)
			var p := at + Vector3(rng.randf_range(-1.4, 1.4), 0, rng.randf_range(-1.4, 1.4)) * float(mini(q, 1))
			p.y = gen.height_at(p.x, p.z) - r * 0.15
			dress[2][0].append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0)).scaled(
					Vector3(r, r * rng.randf_range(0.6, 1.0), r * rng.randf_range(0.7, 1.2))), p))
			var g := rng.randf_range(0.75, 1.0)
			dress[2][1].append(Color(g, g, g).lerp(Color(1.5, 1.6, 1.75), clampf(sn * 0.8, 0.0, 0.8)).lerp(
					Color(g * 1.05, g * 0.95, g * 0.75), steppe))
		return
	if at.y > 5.5 or sn > 0.35:
		return
	var col := Color(0.2, 0.34, 0.08)
	var tall := 1.0
	if marsh > 0.5:
		col = Color(0.3, 0.33, 0.12)
		tall = 1.5
	elif steppe > 0.5:
		col = Color(0.62, 0.45, 0.14)
		tall = 1.15
	elif forest > 0.5:
		col = Color(0.12, 0.22, 0.06)
	var bloom := marsh < 0.4 and steppe < 0.5 and forest < 0.5 and clump < 0.5 and rng.randf() < 0.3
	var petal: Color = [Color(0.85, 0.82, 0.7), Color(0.85, 0.62, 0.12), Color(0.5, 0.35, 0.75)][rng.randi() % 3]
	for q in rng.randi_range(2, 5):
		var p := at + Vector3(rng.randf_range(-1.8, 1.8), 0, rng.randf_range(-1.8, 1.8))
		if gen.road_at(p.x, p.z) < 2.8:
			continue
		p.y = gen.height_at(p.x, p.z) - 0.03
		var s := rng.randf_range(0.75, 1.25)
		var k := 1 if bloom else 0
		dress[k][0].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * tall, s)), p))
		dress[k][1].append(petal if bloom else col * rng.randf_range(0.8, 1.25))


func _near_site(p: Vector2, pad: float) -> bool:
	for s in gen.sites:
		if p.distance_to(s["pos"]) < float(s["r"]) + pad:
			return true
	return false


## Point above a site for its label.
func site_top(s: Dictionary) -> Vector3:
	var p: Vector2 = s["pos"]
	var h := {"city": 7.5, "heart": 18.0, "gate": 15.0, "pass": 11.5, "shrine": 7.5, "lair": 4.5, "node": 4.0,
			"ruin": 6.0, "behemoth": 9.0}
	var y := WorldGen.HEART_H if s["kind"] == "heart" else gen.height_at(p.x, p.y)
	return Vector3(p.x, y + h[s["kind"]], p.y)


# ------------------------------------------------------------------------------------------------------ loop

## The squads on the march that the camera sees from near enough to be heard (Footsteps).
func _on_foot() -> Array:
	var out := []
	for v in march_views.values():
		if is_instance_valid(v) and v.near():
			out += v.squad
	return out


## The bed of the place under the camera: its biome, or the sea at the coast and beyond.
func _listen() -> void:
	var p := Vector2(cam.focus.x, cam.focus.z)
	SfxBus.ambient("coast" if p.length() > WorldGen.ISLAND_R * 0.9 else gen.biome_at(p))
	SfxBus.war_bed(Saga.at_war(Game))


func _process(_delta: float) -> void:
	_listen_t -= _delta
	if _listen_t <= 0.0:
		_listen_t = 1.0
		_listen()
		MissionCard.refresh(_missions_btn)
		MissionCard.watch(self)
		if _panel.visible and _panel_key != "" and _panel_site == _panel_key.get_slice("|", 0):   # the place changed under its panel
			var ps := gen.site(_panel_site)
			if _site_key(ps) != _panel_key:
				_keep = {"kind": _send_kind, "units": _send_counts.duplicate(), "hero": _send_hero}
				_open_site(ps)
				_keep = {}
	# a toast shown just before a panel, card or modal opened (a new Codex page as a site opens): off to the lane, so
	# it never lies on the panel's header; back to the middle when they close
	if _toast and _toast.modulate.a > 0.01 and (_toast_open() != _toast_lane or (_toast_lane and (UiKit.lane_free(_panel) < _toast_room - 1.0 or UiKit.on_subtitle(_toast)))):
		_place_toast()
	if _later != "" and _toast.modulate.a < 0.02 and not _leaving:
		SfxBus.soft("train")
		_show_toast(_later)
		_later = ""
	# march views follow Game.marches
	for m in Game.marches:
		if not march_views.has(m["id"]):
			var v := MarchView.new()
			add_child(v)
			v.setup(m, gen)
			march_views[m["id"]] = v
	for id in march_views.keys():
		if Game.march_by_id(id).is_empty():
			if is_instance_valid(march_views[id]):
				march_views[id].queue_free()
			march_views.erase(id)
			if selected_march == id:
				_close_panel()
	# cleared lairs and empty nodes vanish until they come back; a captured Pass loses its Hollow crystals
	for s in gen.sites:
		if s["kind"] in ["lair", "node"]:
			site_nodes[s["id"]].visible = Game.site_state(s["id"])["alive"]
		elif s["kind"] == "behemoth":   # down for the day: its empty lair stays
			_watch_behemoth(s)
		elif s["kind"] == "pass":
			site_nodes[s["id"]].get_node("hollow").visible = not Game.held(s["id"])
	_update_march_list()
	if _guide:
		_update_guide()
	if not Game.raid.is_empty():
		_raid_label.text = Lang.f(RAID_LINE[Game.raid_odds_level()], [Game.raid["name"],
				WorldOverlay.clock_nb(maxf(0.0, float(Game.raid["arrive"]) - Game.clock))])
	else:
		_raid_label.text = ""
	# the left column, one under the other: active powers, the attack on its way, your marches
	# a panel that reaches up there: they keep to the column beside it, on more lines (they lay on its title)
	var y := 72.0
	var lane := _panel.visible and _panel.get_global_rect().position.y < UiKit.CHIPS_FOOT
	var wide := UiKit.lane_free(_panel) if lane else get_viewport().get_visible_rect().size.x - SIDE
	var tight := lane and Game.marches.size() > 2   # the column is full: who attacks and when (hold for the rest), no powers' line
	if tight and not Game.raid.is_empty():
		_raid_label.text = Lang.f("%s: %s", [Game.raid["name"], WorldOverlay.clock_nb(maxf(0.0, float(Game.raid["arrive"]) - Game.clock))])
	var sub = get_node("/root/Sfx").get("_sub")   # the god speaks, centred up there: a line that reaches it goes under it
	for l in [_effects_label, _raid_label]:
		if l == null:
			continue
		l.visible = l.text != "" and not (tight and l == _effects_label)
		if l.visible:
			UiKit.chip(l, wide, 26 if l == _raid_label else 24, 20, 36.0 if l == _raid_label else 0.0)
			if l == _raid_label:
				_raid_label.get_child(0).position = Vector2(16.0 if _raid_label.autowrap_mode != TextServer.AUTOWRAP_OFF else 28.0, (_raid_label.size.y - 36.0) * 0.5)
			if sub is Control and sub.visible and sub.get_global_rect().intersects(Rect2(Vector2(16, y), l.size)):
				y = sub.get_global_rect().end.y + 6.0
			l.position = Vector2(16, y)
			y += l.size.y + 6.0
	_march_box.position.y = y + 8.0
	if _march_box.size.y > _march_box.get_combined_minimum_size().y:   # marches that came home left their room behind, and it took taps
		_march_box.reset_size()
	if not Game.season_result.is_empty() and not _results_shown and not _leaving:
		_season_results()
	_story_t -= _delta
	if _story_t <= 0.0:
		_story_t = 5.0
		if not _leaving and Game.season_result.is_empty():
			var beat := Game.story_beat()
			if beat != "":
				var line: String = "age_" + Game.season_phase()["id"]   # the Awakening has none: the god is a Seed
				if Lore.GOD_VOICE[Game.domain].has(line):
					SfxBus.god(Game.domain, line)
				var box := _modal(Lang.f("%s: %s", [Season.AGES[Game.age]["name"], Game.season_phase()["name"]]), 960, "season")
				_modal_text(box, beat, 28)
				_modal_text(box, Season.phase_text(Game.season_phase()), 24)
				var cc := CenterContainer.new()
				box.add_child(cc)
				UiKit.button(cc, "Onward", func(): UiKit.close_modal(box), 320, 80)


# ------------------------------------------------------------------------------------------------------ missions

## The Missions tab: the mission card (MissionCard).
func _missions_card() -> void:
	MissionCard.open(self)


## Go: where the running mission is done. The city on its building, the nearest such place on the map (centred, its
## panel open, a glow on it), or the panel or tab it names.
func mission_go(go: Dictionary) -> void:
	if not is_inside_tree() or _leaving:   # Go waits 0.08 s for the button: the scene may have left for a battle by then
		return
	match String(go.get("to", "world")):
		"city":
			MissionCard.pending = go
			_leaving = true
			get_tree().change_scene_to_file(CITY)
		"panel":
			match String(go.get("panel", "")):
				"powers":
					_powers_panel()
				"heroes":
					_heroes_panel()
				"mail":
					_mail_panel()
				"season":
					_season_panel()
				"rites":
					_rites_tab = String(go.get("tab", "rites"))
					_rites_panel()
		"site":
			var s := MissionCard.find_site(gen.sites, go, gen.site("home")["pos"])
			if s.is_empty():
				_close_panel()
				_refuse(Lang.t("There is none on the map right now.") + " " + Missions.current(Game)["text"])
				return
			_vault = String(go.get("site", "")) == "vault"   # the ruin's panel opens on its deep vault
			var p: Vector2 = s["pos"]
			if cam.distance > 110.0:   # from the whole map: close enough to see it
				cam.zoom_by(90.0 / cam.distance)
			cam.look_at_point(Vector3(p.x, 0, p.y + cam.distance * 0.22))   # above the panel that opens
			_open_site(s)
			if s["kind"] == "lair" and Saga.lair_level(Game, s["id"], int(s["level"])) < int(go.get("level", 0)):
				_show_toast(Lang.f("No lair of level %d or more on the map now: the Hollow Tide and Hollow waves raise them. A Behemoth counts too.",
						int(go.get("level", 0))))
			if site_nodes.has(s["id"]):
				SkillFX.burst(self, site_top(s), Color(1.0, 0.85, 0.4), 2.2)
			MissionCard.went["at"] = s["id"]
			_above_panel(site_top(s))
		_:
			_close_panel()
			_go_home()


## Once the panel has its size: moves the map so `at` stands in the room between the top bar and the panel, not under it.
func _above_panel(at: Vector3) -> void:
	await get_tree().process_frame
	if not is_inside_tree() or not _panel.visible or cam.is_position_behind(at):
		return
	var top := _panel.get_global_rect().position.y
	var p := cam.unproject_position(at)
	if top < 190.0 or p.y < top - 30.0:
		return   # no room (a tall panel with larger text), or it stands clear already
	cam.pan_screen(p, Vector2(p.x, maxf(130.0, top * 0.55)))


# ------------------------------------------------------------------------------------------------------ tutorial

## The tutorial's world-map steps: train, meet the champion, the first hunt, the first Faith, gathering.
func _update_guide() -> void:
	var st := Game.tut
	if st < 0 or st >= Tutorial.DONE:
		_guide.queue_free()
		_guide = null
		return
	if Tutorial.WHERE.get(st, "world") == "city" and st != Tutorial.TRAIN:
		_guide.show_line("Enter your city to go on.")
		_guide.point_at_world(site_top(gen.site("home")))
		return
	_guide.show_line(Tutorial.line(st))
	match st:
		Tutorial.TRAIN:
			if int(Game.army.get("Militia", 0)) >= 6 + Tutorial.TRAIN_N:
				Game.set_tut(Tutorial.CHAMPION)
			elif _panel.visible and _panel_site == "home":
				_train_class = "infantry"
				_guide.point_at_button("Train 5")
			else:
				_guide.point_at_world(site_top(gen.site("home")))
		Tutorial.CHAMPION:
			_guide.clear_pointer()
			if _tut_modal != st:
				_tut_modal = st
				_champion_joins()
		Tutorial.HUNT:
			if Game.marches.any(func(m): return m["kind"] == "attack"):
				Game.set_tut(Tutorial.MARCHING)
				return
			var lair := Tutorial.nearest_site(gen, "lair", Game.sites)
			if not lair.is_empty() and _tut_modal != st:
				_tut_modal = st   # show the lair once
				cam.look_at_point(Vector3(lair["pos"].x, 0, lair["pos"].y + 6.0))
			if lair.is_empty():
				_guide.clear_pointer()
			elif _panel.visible and _panel_site == lair["id"]:
				_guide.point_at_button("Attack")
			else:
				_guide.point_at_world(site_top(lair))
		Tutorial.MARCHING:
			_guide.clear_pointer()
			if not Game.marches.any(func(m): return m["kind"] == "attack"):
				Game.set_tut(Tutorial.HUNT)  # recalled before it fought
		Tutorial.FAITH:
			_guide.clear_pointer()
			if _tut_modal != st:
				_tut_modal = st
				_first_faith()
		Tutorial.GATHER:
			if Game.marches.any(func(m): return m["kind"] == "gather"):
				Game.set_tut(Tutorial.DONE)
				_realm_is_yours()
				return
			var node := Tutorial.nearest_site(gen, "node", Game.sites)
			if not node.is_empty() and _tut_modal != st:
				_tut_modal = st
				cam.look_at_point(Vector3(node["pos"].x, 0, node["pos"].y + 6.0))
			if node.is_empty():
				_guide.clear_pointer()
			elif _panel.visible and _panel_site == node["id"]:
				_guide.point_at_button("Gather")
			else:
				_guide.point_at_world(site_top(node))


# ------------------------------------------------------------------------------------------------------ mail

## A letter that still waits for an answer today (a tiding's choice, a truce offer).
func mail_waits(m: Dictionary) -> bool:
	if m.get("kind", "") == "tiding":
		return not Tidings.buttons(Game, m).is_empty()
	return m.get("kind", "") == "truce" and m.get("truce", {}).get("answer", "x") == "" and int(m["truce"]["day"]) == Game.day


## The mailbox: letters waiting for an answer first, then newest first; tap one to read it and take what it carries.
## (QA 21 Dec 2026: only 8 rows show, and in the war a day brings 8-12 letters, so a tiding fell off the list before it
## ran out and its default happened unseen.)
func _mail_panel(open_id: int = -1) -> void:
	_clear_panel()
	_panel_site = "mail"
	selected_march = -1
	_title(Lang.f("Mail  ·  %d", Game.mail.size()), "mail")
	if Game.mail.is_empty():
		_text("Nothing yet. Reports, rewards and the Age's story arrive here.")
	var shown := 0
	var row_font := UiKit.display_font(700)
	for m in Game.mail.filter(mail_waits) + Game.mail.filter(func(x): return not mail_waits(x)):
		if shown >= 8 or open_id >= 0:
			break   # an open letter has the panel to itself
		shown += 1
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_panel_box.add_child(row)
		var b := _button(row, Lang.f("Day %d  ·  %s", [int(m["day"]), m["title"]]), func(): _mail_panel(int(m["id"])))
		if not (m["read"] and m["claimed"]):   # unread: the envelope; a gift waiting: the relic
			b.icon = Icons.res("ui_mail" if m["claimed"] else "ui_relic")
			b.add_theme_constant_override("icon_max_width", 36)
		b.custom_minimum_size = Vector2(_w, 62)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# every letter's title in the Cinzel of the buttons, long or short (a long tiding title took the body sans)
		b.add_theme_font_override("font", row_font)
		b.add_theme_font_size_override("font_size", 22)
	for m in Game.mail:
		if int(m["id"]) != open_id:
			continue
		m["read"] = true
		_page(Lang.f("Day %d  ·  %s", [int(m["day"]), m["title"]]), Lang.show(m["text"]))
		if not m["loot"].is_empty():
			var row2 := HBoxContainer.new()
			row2.add_theme_constant_override("separation", 12)
			_panel_box.add_child(row2)
			UiKit.label(row2, Lang.f("Attached: %s", _loot_text(m["loot"])), 23, Color(0.75, 1.0, 0.7)).size_flags_vertical = \
					Control.SIZE_SHRINK_CENTER
			var cb := _button(row2, "Claimed" if m["claimed"] else "Claim", func():
				var got := Game.claim_mail(int(m["id"]))
				if not got.is_empty():
					SfxBus.play("claim")
					_show_toast(Lang.f("Claimed: %s", _loot_text(got)))
				_mail_panel(int(m["id"])))
			cb.disabled = m["claimed"]
		if m.get("kind", "") == "truce" and m.get("truce", {}).get("answer", "x") == "" and int(m["truce"]["day"]) == Game.day:
			var row3 := HBoxContainer.new()
			row3.add_theme_constant_override("separation", 12)
			_panel_box.add_child(row3)
			for yes in [true, false]:
				_button(row3, "Accept the truce" if yes else "Refuse", func():
					var why := Saga.answer_truce(Game, m, yes)
					if why != "":
						_refuse(Lang.t(why))
					else:
						SfxBus.cue("truce" if yes else "truce_refused")
						_show_toast("Truce made." if yes else "Truce refused. The war goes on.")
					_mail_panel(int(m["id"]))).custom_minimum_size = Vector2(300, 66)
		if m.get("kind", "") == "tiding":   # the day's tidings: a short choice
			var opts := Tidings.buttons(Game, m)
			for i in opts.size():
				var row4 := HBoxContainer.new()
				_panel_box.add_child(row4)
				var tb := _button(row4, opts[i][0], func():
					var res := Tidings.answer(Game, m, i)
					if res[0] != "":
						_refuse(Lang.t(res[0]))
					else:
						SfxBus.cue(SfxBus.tiding_tone(String(m["tiding"]["id"]), i, res[1]))   # "tiding_good" / "tiding_bad"
						_show_toast(res[1])
					_mail_panel(int(m["id"])))
				tb.custom_minimum_size = Vector2(_w, 66)
				tb.clip_text = true
				tb.disabled = opts[i][1] != ""
	var close := HBoxContainer.new()
	close.add_theme_constant_override("separation", 12)
	_panel_box.add_child(close)
	if open_id >= 0:
		_button(close, "Back", _mail_panel)
	_panel.visible = true


# ------------------------------------------------------------------------------------------------------ weekly event

var _event_shown := -1


## The week's event: what scores, the points, five milestones to claim.
func _event_panel() -> void:
	_clear_panel()
	_panel_site = "event"
	selected_march = -1
	var ev: Dictionary = Events.EVENTS[Game.event_today()]
	_event_shown = int(Game.event_points) * 10 + Game.event_claimed.size()
	var left := maxf(0.0, float(Game.event_window()["ends"]) - Time.get_unix_time_from_system())
	_title(Lang.f("%s  ·  %d [point|points]", [ev["name"], int(Game.event_points)]), "event")
	_text(Events.text(Game.event_today()) + " " + Lang.f("Ends in %d h %02d m.", [int(left) / 3600, (int(left) % 3600) / 60]) + " " +
			Lang.t("Every week: Builder's Rite (Mon-Tue), Hunter's Rite (Wed-Thu), Faith Festival (Fri), War Rite and the Behemoth Raid (Sat-Sun)."))
	for i in Events.MILESTONES.size():
		var ms: Dictionary = Events.MILESTONES[i]
		var row := _row(16)
		var l := Label.new()
		l.text = Lang.f("%d points:  %s", [ms["points"], _loot_text(ms["reward"])])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 25)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var done: bool = Game.event_points >= float(ms["points"])
		var got: bool = Game.event_claimed.has(i)
		l.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6) if got else (Color(0.75, 1.0, 0.7) if done else Color.WHITE))
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(180, 22)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.max_value = float(ms["points"])
		bar.value = minf(Game.event_points, float(ms["points"]))
		bar.show_percentage = false
		row.add_child(bar)
		var b := _button(row, "Claimed" if got else "Claim", func():
			var r := Game.claim_event(i)
			if not r.is_empty():
				SfxBus.play("claim")
				_show_toast(Lang.f("Event reward: %s", _loot_text(r)))
			_event_panel())
		b.custom_minimum_size = Vector2(190, 62)
		b.disabled = got or not done
		HoldCard.on(row, Details.reward.bind(Lang.f("%d points", ms["points"]), ms["reward"]))
	_panel.visible = true


func _return_gift_modal() -> void:
	var box := _modal("Welcome back, Keeper", 900, "rites")
	SfxBus.play("claim")
	_modal_text(box, Lang.f("Your god kept a gift for your return: %s.", _loot_text(Game.return_gift)), 27)
	_modal_text(box, "Catch up: claim today's Daily Rites, check this week's event, and send your marches out again.", 25)
	Game.return_gift = {}
	var c := CenterContainer.new()
	box.add_child(c)
	UiKit.button(c, "Thank you", func(): UiKit.close_modal(box), 320, 80)


# ------------------------------------------------------------------------------------------------------ season

## The Age's calendar, its rule, the Godwell race and the Pantheon.
func _season_panel() -> void:
	_clear_panel()
	_panel_site = "season"
	selected_march = -1
	var ph := Game.season_phase()
	_title(Lang.f("Age %d: %s  ·  day %d of %d", [Game.season, Season.AGES[Game.age]["name"], Season.day_in_season(Game.day),
			Season.LENGTH]), "season")
	_text(Lang.f("This Age's rule: %s.", Season.AGES[Game.age]["text"]))
	for p in Season.PHASES:
		var l := Label.new()
		var now: bool = p["id"] == ph["id"]
		l.text = (("» " if now else "   ") + Lang.f("Days %d-%d  %s: %s", [p["from"], p["to"], p["name"], Season.phase_text(p)])) \
				if int(p["to"]) >= Season.day_in_season(Game.day) else "   " + Lang.f("Days %d-%d  %s (over)", [p["from"], p["to"], p["name"]])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(_w, 0)
		l.add_theme_font_size_override("font_size", 23 if now else 21)
		l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45) if now else Color(0.8, 0.78, 0.74))
		_panel_box.add_child(l)
	if ph["id"] in ["ascension", "interregnum"]:
		var rows := PackedStringArray([Lang.f("You: %d (Gates held %d)", [int(Game.dominion["you"]), Game.gates_held()])])
		for i in Season.RIVALS.size():
			rows.append(Lang.f("%s: %d", [Season.RIVALS[i]["name"], int(Game.dominion["r%d" % i])]))
		_text(Lang.f("Dominion:  %s", "   ·   ".join(rows)))
		if ph["id"] == "ascension":
			_text(Lang.f("Whoever is first when day %d ends takes the Godwell. The Heart pays as much as six Gates.", int(ph["to"])))
	var mood := Tidings.mood_line(Game)   # the tidings' boon and bane, side by side
	if mood != "":
		_text(mood)
	for line in Saga.season_lines(Game) + SagaMore.season_lines(Game):
		_text(line)
	if not Game.pantheon.is_empty():
		var pl := PackedStringArray()
		for e in Game.pantheon:
			pl.append(Lang.f("Age %d: %s (%s), %s, rank %d", [e["season"], UnitDefs.GODS[e["god"]]["name"],
					UnitDefs.DOMAINS[e["domain"]]["name"], UnitDefs.STAGES[int(e["stage"])], e["rank"]]))
		_text(Lang.f("Pantheon:  %s", "   ·   ".join(pl)))
	_text(Lang.f("Keeper level %d (from all the Faith you have ever earned). Titles: %s", [Game.keeper_level(),
			", ".join(Game.titles.map(func(t): return Lang.t(t))) if not Game.titles.is_empty() else Lang.t("none yet")]))
	var brow := HFlowContainer.new()
	brow.custom_minimum_size = Vector2(_w, 0)
	brow.add_theme_constant_override("h_separation", 8)
	brow.add_theme_constant_override("v_separation", 8)
	_panel_box.add_child(brow)
	UiKit.label(brow, "Banners:", 22, UiKit.GOLD).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var next_shown := false
	for bn in Game.BANNERS:
		var ok: bool = Game.keeper_level() >= int(bn[1])
		if not ok and next_shown:
			continue   # the banners you have and the next one: the rest come with Keeper levels
		next_shown = next_shown or not ok
		var b := _button(brow, bn[2] if ok else Lang.f("%s (Keeper %d)", [bn[2], bn[1]]), func():
			Game.banner = bn[0]
			_season_panel())
		b.custom_minimum_size = Vector2(0, 60)
		b.add_theme_font_size_override("font_size", 20)
		b.disabled = not ok
		HoldCard.on(b, Details.banner.bind(bn))
		if Game.banner == bn[0]:
			b.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	for sb in Saga.BANNERS + SagaTwo.BANNERS + SagaMore.BANNERS + Missions.BANNERS:   # banners won with Deeds, second sagas and vows
		if not Saga.banner_won(Game, sb[0]):
			continue
		var b2 := _button(brow, sb[1], func():
			Game.banner = sb[0]
			_season_panel())
		b2.custom_minimum_size = Vector2(0, 60)
		b2.add_theme_font_size_override("font_size", 20)
		if Game.banner == sb[0]:
			b2.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	var pw := Saga.powers_text(Game)
	if pw != "":
		_text(Lang.f("Powers you hold: %s", pw))
	var close := HBoxContainer.new()
	close.add_theme_constant_override("separation", 12)
	_panel_box.add_child(close)
	var cb := _button(close, Lang.f("Codex (%d / %d)", [Game.codex.size(), Lore.PAGES.size()]), func(): _codex_panel(""))
	cb.custom_minimum_size = Vector2(320, 60)
	_panel.visible = true


## The Codex: lore pages by group; locked ones show how many are left. `page` is the one open.
func _codex_panel(page: String) -> void:
	_clear_panel()
	_panel_site = "codex"
	_title(Lang.f("Codex  ·  %d of %d pages", [Game.codex.size(), Lore.PAGES.size()]), "library")
	for g in (Lore.GROUPS if page == "" else []):   # an open page has the panel to itself
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_panel_box.add_child(row)
		var gl := Label.new()
		gl.text = g
		gl.custom_minimum_size = Vector2(170, 0)
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # (a long group name in French pushed the panel wider)
		gl.add_theme_font_size_override("font_size", 22)
		gl.add_theme_color_override("font_color", UiKit.GOLD)
		gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(gl)
		var flow := HFlowContainer.new()
		flow.custom_minimum_size = Vector2(_w - 178.0, 0)
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		row.add_child(flow)
		var locked := 0
		for id in Lore.PAGES:
			if Lore.PAGES[id]["group"] != g:
				continue
			if not Game.codex.has(id):
				locked += 1
				continue
			var b := _button(flow, Lore.PAGES[id]["title"], func(): _codex_panel(id))
			b.custom_minimum_size = Vector2(0, 60)
			b.add_theme_font_size_override("font_size", 20)
		if locked > 0:
			var ll := Label.new()
			ll.text = Lang.f("%d still hidden", locked)
			ll.add_theme_font_size_override("font_size", 21)
			ll.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
			flow.add_child(ll)
	if page != "":
		var pd: Dictionary = Lore.PAGES[page]
		_page(pd["title"], pd["text"])
	else:
		_text("Pages unlock as you play: beat a new kind of Hollow, clear ruins, recruit champions of other gods, " +
				"break through a Pass.")
	var close := HBoxContainer.new()
	close.add_theme_constant_override("separation", 12)
	_panel_box.add_child(close)
	_button(close, "Back", _season_panel if page == "" else func(): _codex_panel(""))
	_panel.visible = true


func _on_codex(id: String) -> void:
	SfxBus.play("research")
	_show_toast(Lang.f("New Codex page: %s", Lore.PAGES[id]["title"]))


var _results_shown := false


func _season_results() -> void:
	if _results_shown:
		return
	_results_shown = true
	var r: Dictionary = Game.season_result
	var crown: String = Game.saga.get("crown", "")
	if crown != "":   # the Godwell Crown: a fanfare (and the god) or the choir falling
		SfxBus.cue("crown_won" if crown == "you" else "crown_lost")
	else:
		SfxBus.play("victory" if int(r["rank"]) == 1 else "stage_up")
	var after := 3.2 if crown != "" else 1.4   # the god speaks once the fanfare or the choir has had its moment
	if int(r["rank"]) != 1:   # a rival took the Age: the god says so after the chime
		get_tree().create_timer(after).timeout.connect(_god_word.bind("age_lost"))
	elif crown == "you":
		get_tree().create_timer(after).timeout.connect(_god_word.bind("win"))
	var box := _modal(Lang.f("The %s ends", Season.AGES[Game.age]["name"]), 1180, "season")   # wide: with the missions' line and larger text it must fit 939
	var lines := PackedStringArray()
	for i in r["ranks"].size():
		lines.append(Lang.f("%d.  %s  -  %d Dominion", [i + 1, r["ranks"][i][0], int(r["ranks"][i][1])]))
	_modal_text(box, "\n".join(lines), 28)
	if Saga.crown_text(Game) != "":
		_modal_text(box, Saga.crown_text(Game), 25)
	_modal_text(box, Lang.f("%s\nYour title: %s. %d Ichor waits in your mail, and %s stands in your Pantheon.", [
			Season.verdict(r["ranks"][0][0], int(r["rank"])), Game.titles[Game.titles.size() - 1],
			int(r["reward"]["ichor"]), Game.god_name()]), 26)
	_modal_text(box, Lang.f("A new Age begins: %s (%s). Your city, troops, research and seed start again; your champions, Ichor, speed-ups, titles and Pantheon stay. Choose your god again.", [
			Season.AGES[Season.age_for(Game.season + 1)]["name"], Season.AGES[Season.age_for(Game.season + 1)]["text"]]), 25)
	var paid := Missions.settle(Game)   # the last mission is "See the Age to its end": this card is the only place left to pay it
	if not paid.is_empty():
		box.add_theme_constant_override("separation", 12)
		_modal_text(box, "\n".join(paid), 24)
		(box.get_child(box.get_child_count() - 1) as Label).add_theme_color_override("font_color", Color(0.75, 1.0, 0.7))
	var cc := CenterContainer.new()
	box.add_child(cc)
	box.get_meta("backdrop").set_meta("on_back", Callable())   # back keeps the Age's results open (it never came back)
	UiKit.button(cc, "Begin the next Age", func():
		UiKit.close_modal(box)
		Game.new_season()
		Game.set_meta("skip_fall", true)
		get_tree().change_scene_to_file("res://scenes/ui/Intro.tscn"), 460, 84)


## (A method: after "Begin the next Age" it finds nobody, and does not cut the new god's own line in the intro.)
func _god_word(key: String) -> void:
	SfxBus.god(Game.domain, key)


func _on_raid_coming(r: Dictionary) -> void:
	_show_toast(Lang.f("%s is marching on your city! Bring your army home.", r["name"]))
	SfxBus.play("alarm")
	if r.get("lord", "") == "hollow":   # the Tide's horde: its horn under the bell
		get_tree().create_timer(0.6).timeout.connect(func(): SfxBus.play("hollow_horn"))
	GameSettings.buzz(120)
	get_tree().create_timer(1.0).timeout.connect(func(): SfxBus.god(Game.domain, "raid"))


func _on_raid_arrived(_r: Dictionary) -> void:
	if _leaving or not Game.pending_battle.is_empty():
		return
	_leaving = true
	Game.start_defence()
	_go_home()
	SfxBus.play("alarm")
	_show_toast(Lang.f("%s is at your gates. Defend!", Game.pending_battle["lord_name"]))
	get_tree().create_timer(1.2).timeout.connect(func(): get_tree().change_scene_to_file(BATTLE))


## A defence fought while you were away (or the last one): who came, what it cost.
func _defence_report() -> void:
	var r: Dictionary = Game.defence_result
	Game.defence_result = {}
	SfxBus.god(Game.domain, "held" if r["won"] else "sacked")
	var box := _modal(Lang.t("Your city held!") if r["won"] else Lang.t("Your city was plundered"), 900, "victory" if r["won"] else "defeat")
	_modal_text(box, Lang.f(("%s attacked while you were away. Your city held." if r["won"] else "%s attacked while you were away and broke through.") if r.get("away", false) \
			else ("%s attacked. Your city held." if r["won"] else "%s attacked and broke through."), r["lord"]), 27)
	var lines := PackedStringArray()
	if not r.get("lost", {}).is_empty():
		lines.append(Lang.f("Losses: %s (wounded go to the Hospital while it has room)", _units_text(r["lost"])))
	if not r.get("plunder", {}).is_empty():
		lines.append(Lang.f("Plundered: %s. A bigger Storehouse protects more.", _loot_text(r["plunder"])))
	if not r["won"]:
		lines.append(Lang.f("Your god is Wounded for %d hours: half the Faith, no powers, and %d Faith toward its next stage is lost." \
				if int(r.get("faith_lost", 0)) > 0 else "Your god is Wounded for %d hours: half the Faith, no powers.",
				[int(Game.WOUND_SECS / 3600.0), int(r.get("faith_lost", 0))]))
	if not r.get("reward", {}).is_empty():
		lines.append(Lang.f("Spoils: %s", _loot_text(r["reward"])))
	if not lines.is_empty():
		_modal_text(box, "\n".join(lines), 25)
	var c := CenterContainer.new()
	box.add_child(c)
	UiKit.button(c, "Continue", func(): UiKit.close_modal(box), 320, 80)


func _on_site_lost(id: String, why: String) -> void:
	var s := gen.site(id)
	if not s.is_empty() and Game.held(id):   # a siege begins there (Saga): still yours, its way still open
		_show_toast(Lang.f("%s: %s", [site_label(s), why]))
	elif not s.is_empty():
		gen.set_pass_open(id, false)   # only Passes have a way to shut
		_show_toast(Lang.f("%s lost. %s", [site_label(s), why]))
		SfxBus.soft("site_lost")   # a siege's start has its own sound


# ------------------------------------------------------------------------------------------------------ daily rites

var _rites_shown := ""


func _rites_key() -> String:
	return var_to_str(Game.rites_today()) + str(Game.rites_bonus) + str(Saga.ready(Game))


var _rites_tab := "rites"
const RITES_TABS := {"rites": "Rites", "orders": "War Orders", "weekly": "Labours", "saga": "God's saga", "oaths": "Oaths",
		"deeds": "Deeds"}
const SAGA_HEAD := {
	"orders": "War Orders: three a day from day 40 to the end of Ascension. In Ascension each pays Dominion, the score that decides the Age.",
	"weekly": "Labours of the week: four bigger tasks, new every seven days of the Age.",
	"oaths": "Each champion has sworn one oath. Lead them to keep it: a kept oath makes them 5% stronger for good, and they swear a deeper one, worth 3% more.",
	"deeds": "Deeds of every Age: each pays Ichor and Sigils and gives a title. Some titles carry a power, some deeds a banner.",
}


## A Saga tab of the Rites panel: War Orders, Labours, the god's saga, champions' oaths, Deeds.
func _saga_tab(tab: String) -> void:
	if tab == "saga":
		var c: Dictionary = Saga.chain_def(Game)
		_title(c.get("name", "Saga"), "rites")
		_text(Lang.f("Eight steps in %s's voice. Finished, it gives a title, a Codex page and a gift for every Age: %s. Each god has a saga; it waits for you in the Age you play that god again.",
				[Game.god_name(), Lang.t(c.get("gift_text", ""))]))
	else:
		_title(RITES_TABS[tab], "rites")
		_text(SAGA_HEAD[tab])
	if tab == "deeds":
		var p := Saga.powers_text(Game)
		if p != "":
			_text(Lang.f("Powers you hold: %s", p))
	for r in Saga.rows(Game, tab):
		var row := _row(16)
		var l := Label.new()
		l.text = r["text"] if r.get("locked", false) else "%s   %d / %d" % [r["text"], mini(int(r["n"]), int(r["goal"])), int(r["goal"])]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 23)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var done := int(r["n"]) >= int(r["goal"])
		l.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6) if r["claimed"] or r.get("locked", false) else \
				(Color(0.75, 1.0, 0.7) if done else Color.WHITE))
		row.add_child(l)
		if r.get("locked", false):
			continue
		var b := _button(row, "Claimed" if r["claimed"] else "Claim", func():
			var got := Saga.claim(Game, r["key"])
			if not got.is_empty():
				SfxBus.soft("claim")   # a Deed, an oath kept or a saga's end has its own sound
				_show_toast(Lang.f("Done: %s", _loot_text(got)))
			_rites_panel())
		b.custom_minimum_size = Vector2(190, 62)
		b.disabled = r["claimed"] or not done
		HoldCard.on(row, Details.reward.bind(r["text"], r["reward"]))
	_panel.visible = true


## Daily Rites: the day's five quests with progress, a Claim on each, and the Rite of the Day for all five.
func _rites_panel() -> void:
	_clear_panel()
	_panel_site = "rites"
	selected_march = -1
	_rites_shown = _rites_key()
	var tabs: Array = Saga.tabs(Game)
	if not tabs.has(_rites_tab):
		_rites_tab = "rites"
	if not tabs.is_empty():
		var tr := HFlowContainer.new()
		tr.custom_minimum_size = Vector2(_w, 0)
		tr.add_theme_constant_override("h_separation", 8)
		tr.add_theme_constant_override("v_separation", 8)
		_panel_box.add_child(tr)
		for t in ["rites"] + tabs:
			var tb := _button(tr, RITES_TABS[t], func():
				_rites_tab = t
				_rites_panel())
			tb.custom_minimum_size = Vector2(0, 58)
			tb.add_theme_font_size_override("font_size", 21)
			if t == _rites_tab:
				tb.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		# all six tabs on one line where smaller letters (down to 17) make them fit: a second line of tabs pushed
		# every Saga list into scrolling at 16:9 with larger text
		var need := func(fs: int) -> float:
			var w := 8.0 * (tr.get_child_count() - 1)
			for tb in tr.get_children():
				w += tb.get_theme_font("font").get_string_size(Lang.t(tb.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 72.0
			return w
		var fs := 21
		while fs > 17 and need.call(fs) > _w:
			fs -= 1
		for tb in tr.get_children():
			tb.add_theme_font_size_override("font_size", fs)
	if _rites_tab != "rites":
		_saga_tab(_rites_tab)
		return
	_title(Lang.f("Daily Rites  -  day %d", Game.day), "rites")
	_text(Lang.f("Five rites a day. Each pays Faith and resources; finish all five for the Rite of the Day. New rites at " +
			"the next day (in %dh %02dm).", [int(Game.DAY_LENGTH - Game._day_t) / 3600, (int(Game.DAY_LENGTH - Game._day_t) % 3600) / 60]))
	var list := Game.rites_today()
	for i in list.size():
		var r: Dictionary = list[i]
		var row := _row(16)
		var l := Label.new()
		l.text = "%s   %d / %d" % [Rites.text(r), mini(int(r["n"]), int(r["goal"])), int(r["goal"])]   # (an eased old goal may be passed)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # a long rite takes two lines; it pushed the panel wider
		l.add_theme_font_size_override("font_size", 25)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var done := int(r["n"]) >= int(r["goal"])
		l.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6) if r["claimed"] else \
				(Color(0.75, 1.0, 0.7) if done else Color.WHITE))
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(180, 22)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.max_value = int(r["goal"])
		bar.value = int(r["n"])
		bar.show_percentage = false
		row.add_child(bar)
		var b := _button(row, "Claimed" if r["claimed"] else "Claim", func():
			var got := Game.claim_rite(i)
			if not got.is_empty():
				SfxBus.play("claim")
				_show_toast(Lang.f("Rite done: %s", _loot_text(got)))
			_rites_panel())
		b.custom_minimum_size = Vector2(190, 62)
		b.disabled = r["claimed"] or not done
		HoldCard.on(row, Details.reward.bind(Rites.text(r), Rites.reward(Game.stage(), Game.level("sanctum"))))
	var all_done := list.all(func(r): return r["claimed"])
	var brow := _row(16)
	var bl := Label.new()
	bl.text = Lang.f("Rite of the Day (all five):  %s", _loot_text(Rites.bonus(Game.stage(), Game.level("sanctum"))))
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.add_theme_font_size_override("font_size", 22)
	bl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	brow.add_child(bl)
	var bb := _button(brow, "Claimed" if Game.rites_bonus else "Claim", func():
		var got := Game.claim_rites_bonus()
		if not got.is_empty():
			SfxBus.play("stage_up")
			_show_toast(Lang.f("Rite of the Day: %s", _loot_text(got)))
		_rites_panel())
	bb.custom_minimum_size = Vector2(190, 62)
	bb.disabled = Game.rites_bonus or not all_done
	_panel.visible = true


## A camp's army line: exact for weak camps or with a fresh scout report, else an estimate and a Scout button.
func _army_line(s: Dictionary, comp: Dictionary, label: String) -> void:
	var weak: bool = s["kind"] == "lair" and int(s.get("level", 1)) < 5
	if weak or Game.scouted_now(s["id"]):
		_text(Lang.f("%s: %s" if weak else "%s: %s  (scouted)", [label, _units_text(comp)]))
		return
	var n := 0
	for t in comp:
		n += int(comp[t])
	var lo := int(n * 0.7)
	var row := _row(16)
	var l := UiKit.label(row, Lang.f("%s: about %d-%d. Scout it to see exactly what is there.", [label, lo, int(ceil(n * 1.3))]), 25)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var b := _button(row, Lang.f("Scout (%d Grain)", int(Game.SCOUT_COST["grain"])), func(): _scout(s))
	b.add_theme_font_size_override("font_size", 23)
	b.custom_minimum_size = Vector2(300, 62)


func _scout(s: Dictionary) -> void:
	if Game.marches.size() >= Game.march_slots():
		_refuse(Lang.f("All %d march slots are busy.", Game.march_slots()))
		return
	var path := _route_from_home(gen.approach(s))
	if path.size() < 2:
		_refuse("No way there yet.")
		return
	if not Game.spend(Game.SCOUT_COST):
		_refuse("Not enough Grain.")
		return
	Game.send_march("scout", s["id"], {}, false, path, {"level": s.get("level", 1), "site_kind": s["kind"],
			"name": site_label(s)})
	_close_panel()
	SfxBus.play("hooves")
	_show_toast("Scouts sent. A report lasts an hour.")


func _champion_joins() -> void:
	var c: Dictionary = UnitDefs.CHAMPIONS[Game.champion]
	var box := _modal("A champion joins you", 960, "gods")
	SfxBus.play("champion")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var pic := TextureRect.new()
	pic.texture = Icons.portrait(Game.champion)
	pic.custom_minimum_size = Vector2(220, 220)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(pic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	UiKit.label(v, c["name"], 40, UiKit.GOLD, true)
	UiKit.label(v, Lang.f("%s champion of %s", [c["rarity"], UnitDefs.DOMAINS[c["domain"]]["name"]]), 26,
			UnitDefs.DOMAINS[c["domain"]]["col"])
	var t := UiKit.label(v, Lang.f("Your champion leads every attack and uses the skill without being told. %s: %s Of your god's domain, so %d%% stronger (Kinship).", [
			c["skill_name"], Details.skill_text(c["skill"], UnitDefs.RARITY[c["rarity"]]), int(round(Champions.KINSHIP * 100.0))]), 24)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var cc := CenterContainer.new()
	box.add_child(cc)
	var go := func():
		UiKit.close_modal(box)
		SfxBus.play("click")
		Game.set_tut(Tutorial.HUNT)
	box.get_meta("backdrop").set_meta("on_back", go)   # Android back: the same as the button (QA 21 Dec 2026)
	UiKit.button(cc, "Welcome", go, 320, 80)


func _first_faith() -> void:
	var dm: Dictionary = UnitDefs.DOMAINS[Game.domain]
	var box := _modal(Lang.f("%s speaks", dm["god"].split(",")[0]), 1000, "gods")
	_modal_text(box, Lang.f("“%s”", Tutorial.VOICE[Game.domain]), 32)
	SfxBus.voice("god_" + Game.domain)   # through the mixer, so the music steps back and the sliders count
	_modal_text(box, Lang.f("Your hunt brought home %d Faith, and your seed drank it. Faith is how a god grows: at %d Faith earned (and Sanctum level 5) your seed becomes a Sapling, with new troops and its first Aspect.", [Game.tut_faith, UnitDefs.STAGE_FAITH[1]]), 26)
	var cc := CenterContainer.new()
	box.add_child(cc)
	var go := func():
		UiKit.close_modal(box)
		Game.set_tut(Tutorial.GATHER)
	box.get_meta("backdrop").set_meta("on_back", go)
	UiKit.button(cc, "Onward", go, 320, 80)


func _realm_is_yours() -> void:
	var box := _modal("Your realm is yours", 1000, "city")
	SfxBus.play("victory")
	_modal_text(box, "You planted a god, raised a city, won your first battle and sent out gatherers.", 28)
	_modal_text(box, "\u2022  Hunt Hollow lairs for Faith and grow your seed.\n\u2022  Build and upgrade in your city; " +
			"output waits there to be collected.\n\u2022  From day 5, take an Outer Pass to open the Heartlands. It has walls, so bring siege.\n" +
			"\u2022  Hold your finger on anything (a resource, a troop, a button) to read about it.\n" +
			"\u2022  Your realm saves itself, and time keeps running while you are away.", 26)
	var gift := {"ichor": 100, "m5": 3, "h1": 1}
	Game.add(gift)
	_modal_text(box, Lang.f("A gift from your god: %s. Ichor finishes timers at once; speed-ups cut them short.", _loot_text(gift)), 26)
	_modal_text(box, "Your first Daily Rites are waiting: five tasks a day, each with a reward.", 26)
	var cc := CenterContainer.new()
	box.add_child(cc)
	var go := func():
		UiKit.close_modal(box)
		Game.set_tut(-1)
		_rites_panel()
	box.get_meta("backdrop").set_meta("on_back", go)   # back left the tutorial at DONE for good: no Saga, Mail, Rites
	UiKit.button(cc, "See the Daily Rites", go, 420, 80)


var _built_domain := "ember"
var _hud: CanvasLayer
var _rites_btn: Button
var _missions_btn: Button
var _ichor_label: Label
var _event_btn: Button
var _mail_btn: Button
var _story_t := 2.0
var _raid_label: Label
var _guide: Guide
var _tut_modal := -1          # the step whose modal is open


func _on_game_changed() -> void:
	_refresh_hud()
	if Game.domain != _built_domain and site_nodes.has("home"):
		# the city's Seed belongs to the god: rebuild the city with the new domain's Seed
		_built_domain = Game.domain
		var old: Node3D = site_nodes["home"]
		var n := MapProps.city(0, hash("home"))
		n.position = old.position
		old.queue_free()
		add_child(n)
		site_nodes["home"] = n
	if _panel.visible and _panel_site == "home":
		_open_site(gen.site("home"))  # army and affordability changed


func _on_stage_up(st: int) -> void:
	SfxBus.play("stage_up")
	GameSettings.buzz(80)
	if st > 0:
		get_tree().create_timer(1.2).timeout.connect(func(): SfxBus.god(Game.domain, "stage%d" % st))
	if site_nodes.has("home"):
		SkillFX.burst(self, site_nodes["home"].global_position + Vector3.UP * 2.0, Color(1.0, 0.8, 0.35), 2.0)
	if Game.tut >= 0 or st <= 0:
		_show_toast(Lang.f("Your god grows: %s! New troops unlocked.", UnitDefs.STAGES[st]))
		return
	StageCard.open(self, st)


## Training is over (Game.training_done, once for the whole queue): said when no other message is up.
func _on_trained(units: Dictionary) -> void:
	if Game.tut < 0:
		_later = Details.trained(units)


var _later := ""   # a message that waits for the one on screen


func _on_battle_ready(m: Dictionary) -> void:
	if _leaving or not Game.pending_battle.is_empty():
		return
	_leaving = true
	var s := gen.site(m["target"])
	cam.look_at_point(Vector3(s["pos"].x, 0, s["pos"].y))
	SfxBus.play("order_attack")
	_show_toast(Lang.f("Your army has arrived: %s. To battle!", site_label(s)))
	get_tree().create_timer(1.2).timeout.connect(func():
		Game.start_battle(m)
		get_tree().change_scene_to_file(BATTLE))


## A march that finds the day's Behemoth already beaten (by one before it) turns round: say so, and when to come again.
func _on_march_arrived(m: Dictionary) -> void:
	if m["kind"] == "attack" and m["target"] == Game.BEHEMOTH and m["phase"] == "back" and Game.behemoth_down():
		_show_toast(Lang.f("Today's Behemoth is already slain: your march turns back. The next one rises tomorrow, in %s.",
				WorldOverlay.clock_nb(Game.to_tomorrow())))


var _beh := ""          # the Behemoth standing on the map
var _beh_up := true


## The Behemoth's lair while the map is open: a new day's one takes the old one's place, and its open panel follows
## when it falls due or the day turns.
func _watch_behemoth(s: Dictionary) -> void:
	var id := UnitDefs.behemoth_today()
	var up: bool = not Game.behemoth_down()
	if id == _beh and up == _beh_up:
		return
	var first := _beh == ""
	if id != _beh and not first:
		var old: Node3D = site_nodes[s["id"]]
		var n := MapProps.behemoth(id)
		n.position = old.position
		old.queue_free()
		add_child(n)
		site_nodes[s["id"]] = n
	(site_nodes[s["id"]].get_node("boss") as Node3D).visible = up
	_beh = id
	_beh_up = up
	if not first and _panel.visible and _panel_site == s["id"]:
		_open_site(s)


func _on_mail(_m: Variant) -> void:
	SfxBus.soft("mail")   # gives way to a Saga moment's own sound


## Work in the city that ends while you look at the map (it was silent, only the city said so).
func _on_built(id: String) -> void:
	_done_in_city(Buildings.DEFS[id]["name"], Game.level(id))


func _on_researched(id: String) -> void:
	_done_in_city(Buildings.RESEARCH[id]["name"], int(Game.research[id]))


func _done_in_city(what: String, lv: int) -> void:
	if Game.tut >= 0:   # the first lessons have their own words
		return
	SfxBus.soft("build_done")
	_show_toast(Lang.f("%s reached level %d.", [what, lv]))


func _on_march_home(m: Dictionary) -> void:
	var t := _loot_text(m["loot"])
	SfxBus.play("march_home")
	_show_toast(Lang.f("March home. %s", "+" + t.replace(", ", "  +") if t != "" else "Nothing gained."))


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
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H:
			_go_home()
		elif event.keycode == KEY_ESCAPE:
			_close_panel()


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
	if pts.size() < 2:
		return 0.0
	return (pts[0] as Vector2).distance_to(pts[1] as Vector2)


func _over_ui(p: Vector2) -> bool:
	for c in _blockers:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			return true
	return false


## What a place answers when it is tapped.
const SITE_SOUND := {"grain": "tap_farm", "timber": "tap_lumber", "stone": "tap_quarry", "ore": "tap_quarry",
		"faith": "tap_temple", "city": "tap_store", "shrine": "tap_temple", "heart": "tap_temple", "gate": "tap_temple",
		"lair": "hollow_attack", "pass": "hollow_attack", "behemoth": "roar", "ruin": "tap_quarry"}


func _tap(p: Vector2) -> void:
	if HoldCard.current != null and HoldCard.current.held:
		return   # the finger was held for a card
	# marches first (they sit on top of everything)
	for id in march_views:
		var v: MarchView = march_views[id]
		if is_instance_valid(v) and not cam.is_position_behind(v.anchor()) \
				and cam.unproject_position(v.anchor()).distance_to(p) < 40.0:
			_open_march(id)
			return
	var best := _site_at(p)
	if _targeting != "":
		_cast_on(best)
		return
	if best.is_empty():
		_close_panel()
	else:
		SfxBus.play(SITE_SOUND.get(best["res"] if best["kind"] == "node" else best["kind"], "select"))
		_open_site(best)


## The site under a point of the screen, or {}.
func _site_at(p: Vector2) -> Dictionary:
	var best := {}
	var best_d := INF
	for s in gen.sites:
		var sp: Vector2 = s["pos"]
		var c3 := Vector3(sp.x, gen.height_at(sp.x, sp.y) + 1.5, sp.y)
		if cam.is_position_behind(c3):
			continue
		var c2 := cam.unproject_position(c3)
		var r_px := c2.distance_to(cam.unproject_position(c3 + cam.global_transform.basis.x * float(s["r"])))
		var d := c2.distance_to(p)
		if d < maxf(r_px, 44.0) and d < best_d:
			best_d = d
			best = s
	return best


## The hold card of a site on the map (HoldCard asks when no control is under the finger).
func hold_details(p: Vector2) -> Variant:
	if _targeting != "":
		return null
	var s := _site_at(p)
	if s.is_empty():
		return null
	var st := Game.site_state(s["id"])
	var stats := []
	if s.has("level"):
		stats.append(["Level", int(s["level"])])
	if s["kind"] == "node":
		stats.append(["Left", int(st["amount"])])
	elif s["kind"] in ["pass", "shrine", "gate", "heart"]:
		stats.append(["Held by", Lang.t("You") if Game.held(s["id"]) else Lang.t("the Hollow")])
	elif s["kind"] == "behemoth":
		stats.append(["State", Lang.t("slain") if not st["alive"] else Lang.t("in its lair")])
		if not st["alive"]:
			stats.append(["Returns", Lang.f("tomorrow, in %s", WorldOverlay.clock_nb(st["respawn"]))])
		return {"title": site_label(s), "stats": stats, "lines": ["It can be beaten once a day.", "Tap to open it."]}
	elif s["kind"] in ["lair", "ruin"] and not st["alive"]:
		stats.append(["State", Lang.t("cleared")])
	elif s["kind"] == "lair":   # today's brood and chief (HollowKin)
		var lvk := Saga.lair_level(Game, s["id"], int(s.get("level", 1)))   # the level it fights at, as start_battle
		var bd := HollowKin.brood(Game, s["id"], lvk)
		if bd != "":
			stats.append(["Brood", Lang.t(HollowKin.BROODS[bd]["name"])])
		var ch := HollowKin.chief(Game, s["id"], lvk, Game.guards(lvk))
		if not ch.is_empty():
			stats.append(["Chief", Lang.t(ch["name"])])
	return {"title": site_label(s), "stats": stats, "lines": ["Tap to open it."]}


# ------------------------------------------------------------------------------------------------------ panels

## What a site's open panel depends on: the day (broods, Passes that open), beaten or back, held, an event, a Hollow wave.
var _panel_key := ""


func _site_key(s: Dictionary) -> String:
	var id: String = s["id"]
	return "%s|%d|%s|%s|%s|%d" % [id, Game.day, Game.site_state(id)["alive"], Game.held(id), Saga.event_at(Game, id), Saga.level_up(Game, id)]


func _open_site(s: Dictionary) -> void:
	_clear_panel()
	_panel_site = s["id"]
	_panel_key = _site_key(s)
	_send_kind = ""
	selected_march = -1
	_send_event = {}
	if _saga_site(s):
		_panel.visible = true
		return
	var st := Game.site_state(s["id"])
	match s["kind"]:
		"city":
			if s["team"] == 0:
				_city_panel()
			else:
				var lv := Game.lord_level(WorldGen.ring_of(s["pos"]))
				_title(Lang.f("%s  ·  level %d", [s["name"], lv]), "war")
				if not st["alive"]:
					_text(Lang.f("Beaten. %s is rebuilding: back in %s.", [s["name"], WorldOverlay._clock(st["respawn"])]))
				else:
					_text("A rival lord with a city and an army of their own. Beat the army at the gate and plunder the city.")
					_army_line(s, Game.lord_army(lv), "Army")
					_text(Lang.f("Plunder: %s", _loot_text(Game.lord_loot(lv))))
					_send_rows("attack", s)
		"heart", "gate":
			var heart: bool = s["kind"] == "heart"
			_title("The Heart of the Godwell" if heart else "Gate of the Godwell", "pass")
			_text((Lang.t("Whoever holds the Heart and 2 Gates earns 6 Dominion a minute.") if heart else \
					Lang.t("Each Gate earns its holder 1 Dominion a minute.")) + " " + Lang.t("The most Dominion when Ascension ends wins the Age, yours or a rival's."))
			if not Game.held(s["id"]):
				_text("A host of the Hollow holds it, far bigger than at any Pass, with a Guardian at its head.")
			var why := Season.site_block(s["kind"], 0, Game.day)
			if Game.held(s["id"]):
				_text(Lang.f("You hold it. Every %d hours the rival alliances storm it, and %d times in 100 they get in.%s", [
						int(Season.GATE_RAID_EVERY / 3600.0), int(Season.GATE_RAID_CHANCE * 100.0),
						Lang.t(" Below 2 Gates you lose it.") if heart else ""]))
			elif why != "":
				_text(why)
			elif heart and Game.gates_held() < 2:
				_text("Hold 2 Gates first: only then can the Heart be held.")
			else:
				_army_line(s, Game.guards(s["level"], "pass"), "Guardians")
				_send_rows("attack", s)
		"ruin":
			_title(site_label(s), "ruins")
			if not st["alive"]:
				_text(Lang.f("Searched. Hollow creep back into these ruins in %s.", WorldOverlay._clock(st["respawn"])))
			else:
				_text("What is left of the gods' old houses. A march led by your champion can search them for Sigils and " +
						"Relics.")
				_army_line(s, Game.guards(s["level"]), "Hollow")
				_text(Lang.f("Loot: %s", _loot_text(Game.ruin_loot(s["level"]))))
				if Game.champion == "" or not Game.champion_home:
					_text("Your champion is away. Ruins need a champion to lead the search.")
				else:
					_send_rows("attack", s)
		"pass":
			var into := "Heartlands" if s["tier"] == 1 else "Shrine ring"
			_title(site_label(s), "pass")
			if Game.held(s["id"]):
				_text(Lang.f("You hold this Pass. Your marches can go through into the %s.%s", [into,
						Lang.t(" The Hollow Tide may take it back.") if Game.day < 43 else ""]))
			else:
				_text(Lang.f("A Hollow Guardian holds the way into the %s. Take the Pass and your marches can go through.", into))
				_army_line(s, Game.guards(s["level"], "pass"), "Guardians")
				var why := Season.site_block("pass", int(s["tier"]), Game.day)
				if why != "":
					_text(why)
				else:
					_send_rows("attack", s)
		"shrine":
			_title("Shrine", "ruins")
			if Game.held(s["id"]):
				_text(Lang.f("You hold this shrine: %d Faith an hour.%s", [Game.SHRINE_FAITH, {
						"shrinewars": Lang.f(" Every %d hours a rival alliance comes for one of your shrines, and half the time it wins.", int(Season.SHRINE_RAID_EVERY / 3600.0)),
						"tide": Lang.f(" Every %d hours the Hollow take back one of your Passes or shrines.", int(Season.TIDE_RAID_EVERY / 3600.0))
						}.get(Game.season_phase()["id"], "")]))
			else:
				_text(Lang.f("The Hollow guard it. It pays you %d Faith an hour for as long as you hold it. Rivals want it too.", Game.SHRINE_FAITH))
				_army_line(s, Game.guards(s["level"], "shrine"), "Guardians")
				var why2 := Season.site_block("shrine", 0, Game.day)
				if why2 != "":
					_text(why2)
				else:
					_send_rows("attack", s)
		"lair":
			_title(site_label(s), "lair")
			if not st["alive"]:
				_text(Lang.f("Cleared. The Hollow gather here again in %s.", WorldOverlay._clock(st["respawn"])))
			else:
				var lv3: int = Saga.lair_level(Game, s["id"], int(s["level"]))   # the Tide and a Hollow wave, as start_battle
				if Game.season_phase()["id"] == "tide":
					_text(Lang.f("The Hollow Tide: this lair fights as level %d, and pays for it.", lv3))
				_army_line(s, Game.guards(lv3), "Hollow")
				var kin := HollowKin.panel_line(Game, s["id"], lv3)   # today's brood and chief
				if kin != "":
					_text(kin)
				_text(Lang.f("Loot: %s", _loot_text(Game.loot(lv3))))
				_send_rows("attack", s)
		"behemoth":
			_title(site_label(s), "lair")
			if not st["alive"]:
				_text(Lang.f("Slain for today. The next Behemoth rises here tomorrow, in %s.", WorldOverlay.clock_nb(st["respawn"])) +
						"\n" + Lang.t("A wandering Behemoth is apart from it: you can fight one whenever it rests at a lair."))
			else:
				_text(Lang.t("The biggest of the Hollow, a different one each day. It can be beaten once a day: bring your strongest army and your god.") +
						(" " + Lang.t("The weekend's Behemoth Raid: half as much loot again.") if Events.behemoth_raid(
						Time.get_unix_time_from_system()) else ""))
				_text(Lang.f("Hollow: %s", _units_text(Game.guards(s["level"], "behemoth"))) + "\n" +
						Lang.f("Loot: %s", _loot_text(Game.behemoth_loot(int(s["level"])))))
				_send_rows("attack", s)
		"node":
			_title(site_label(s), "fields")
			if not st["alive"]:
				_text(Lang.f("Depleted. It grows back in %s.", WorldOverlay._clock(st["respawn"])))
			else:
				_text(Lang.f("%d %s left.", [st["amount"], s["res"]]))
				_send_rows("gather", s)
	if s["kind"] == "shrine":
		var bl := Saga.blessing(Game, s["id"])
		_text(Lang.f("%s: %s, while you hold it (this Age).", [Lang.t(bl["name"]), Lang.t(bl["text"])]))
	if s.get("age_new", false):
		_text(Lang.f("Changed in the %s.", Season.AGES[Game.age]["name"]))
	_panel.visible = true


var _send_event := {}   # what a march sent from the open panel goes for (Saga events), merged into its info
static var _vault := false


## Site panels for the Saga's events: a wandering Behemoth, a caravan, a siege, a collapsed Pass, a ruin's deep vault,
## a lair in a Hollow wave. True when the panel was made here.
func _saga_site(s: Dictionary) -> bool:
	var id: String = s["id"]
	var ev := Saga.event_at(Game, id)
	if ev != "":
		var eb := Saga.event_battle(Game, ev, id, int(s.get("level", 1)))
		match ev:
			"wander":
				_title(Lang.cap(Lang.f("%s, wandering", eb["name"])), "lair")   # ("the Drowned Choir" began small)
				_text(Lang.f("A Behemoth has left its lair and rests here for %s. It is apart from the one you can beat once a day.",
						WorldOverlay._clock(int(Game.saga["wander"]["until"]) - int(Game.clock))))
				_text(Lang.f("Loot: %s", _loot_text(SagaMore.loot(Game, Game.saga["wander"], Saga.wander_loot(Game)))))
			"caravan":
				var raid: bool = Game.saga["caravan"].get("raid", true)
				_title(Lang.f("Caravan of %s", eb["name"]) if raid else Lang.t("A caravan in danger"), "fields")
				_text(Lang.f("It leaves in %s. Raid it: at least twice a city's plunder, and 10 Relics." if raid else \
						"It falls to the Hollow in %s. Save it: the merchants pay at least 40 Ichor, Relics, Sigils, resources and a 1-hour speed-up.",
						WorldOverlay._clock(int(Game.saga["caravan"]["until"]) - int(Game.clock))))
			"siege":
				_title(Lang.f("Besieged by %s", eb["name"]), "war")
				_text(Lang.f("Break the siege within %s, or the place falls to them. Broken in Ascension: %d Dominion for you, half of it taken from them.",
						[WorldOverlay._clock(int(Game.saga["siege"]["ends"]) - int(Game.clock)), Saga.siege_prize(Game)]))
		_text(Lang.f("%s: %s", [Lang.t("Enemy"), _units_text(eb["enemy"])]))
		_send_event = {"event": ev}
		_send_rows("attack", s)
		return true
	if s["kind"] == "pass" and Saga.collapsed(id):
		_title(site_label(s), "pass")
		_text(Lang.f("This Pass collapsed in the %s. Rocks fill it from wall to wall: nobody goes through until the next Age.",
				Season.AGES[Game.age]["name"]))
		return true
	if s["kind"] == "ruin" and Game.site_state(id)["alive"] and Game.champion != "" and Game.champion_home and Saga.vault_open(Game, id):
		_title(site_label(s), "ruins")
		_text(SagaText.ruin_text(id))
		var row := _row(12)
		for deep in [false, true]:
			var b := _button(row, "The deep vault" if deep else "Search the ruins", func():
				if deep and not _vault:
					SfxBus.cue("vault")
				_vault = deep
				_open_site(s))
			b.custom_minimum_size = Vector2(0, 60)
			if deep == _vault:
				b.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		var lv := int(s["level"])
		if _vault:
			var eb2 := Saga.event_battle(Game, "vault", id, lv)
			_text(Lang.f("Hollow: %s", _units_text(eb2["enemy"])) + "\n" + Lang.f("Loot: %s", _loot_text(Saga.vault_loot(Game, lv))) +
					"\n" + Lang.t("and a Codex tablet while any are left."))
			_send_event = {"event": "vault"}
		else:
			_army_line(s, Game.guards(lv), "Hollow")
			_text(Lang.f("Loot: %s", _loot_text(Game.ruin_loot(lv))))
		_send_rows("attack", s)
		return true
	if s["kind"] == "lair" and Game.site_state(id)["alive"] and Saga.level_up(Game, id) > 0:
		var lv2: int = int(s["level"]) + Saga.level_up(Game, id) + (Season.TIDE_LEVEL_UP if Game.season_phase()["id"] == "tide" else 0)
		_title(site_label(s), "lair")
		_text(Lang.f("A Hollow wave: this lair fights as level %d for now, and pays x%s the loot.", [lv2, Lang.num(str(Saga.wave_loot(Game, id)).trim_suffix(".0"))]))   # an Age's own wave pays more than x1.5
		_army_line(s, Game.guards(lv2), "Hollow")
		var kin := HollowKin.panel_line(Game, id, lv2)   # today's brood and chief fight here too
		if kin != "":
			_text(kin)
		_send_rows("attack", s)
		return true
	return false


func _open_march(id: int) -> void:
	var m := Game.march_by_id(id)
	if m.is_empty():
		return
	_clear_panel()
	_panel_site = ""
	selected_march = id
	var s := gen.site(m["target"])
	var where := site_label(s)
	var what := {"out": "Marching to %s", "work": "Gathering at %s", "back": "Returning from %s", "battle": "Fighting at %s"}
	_title(Lang.f(what.get(m["phase"], "%s"), where), "war")
	var who := _units_text(m["units"])
	if m.get("champion", "") != "":
		who = m["champion"] + ", " + who
	if m["hero"]:
		who = Lang.t(Game.god_name()) + ", " + who
	_text(who)
	if not m["loot"].is_empty():
		_text(Lang.f("Carrying: %s", _loot_text(m["loot"])))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_panel_box.add_child(row)
	if m["phase"] in ["out", "work"]:
		_button(row, "Recall", func():
			Game.recall(m)
			SfxBus.play("order_move")
			_close_panel())
	_button(row, "Follow", func(): cam.look_at_point(Vector3(Game.march_pos(m).x, 0, Game.march_pos(m).y)))
	_panel.visible = true


var _train_class := "infantry"


func _city_panel() -> void:
	_title(Lang.f("Your city  -  %s stage", Game.stage_name()), "city")
	var er := _row(16)
	var eb := _button(er, "Enter city", func(): get_tree().change_scene_to_file(CITY))
	eb.custom_minimum_size = Vector2(310, 72)
	eb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var facts := UiKit.label(er, "", 24, Color(0.9, 0.87, 0.8))
	facts.name = "CityLine"
	facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HoldCard.on(er, Details.realm)
	var trow := _row(14)
	var tl := UiKit.label(trow, "", 25, Color(0.75, 0.95, 0.75))
	tl.name = "TrainLine"
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := _button(trow, "Speed up", func(): SpeedupModal.open(_hud, "training", "Training"))
	sb.name = "TrainSpeed"
	sb.custom_minimum_size = Vector2(220, 60)
	sb.add_theme_font_size_override("font_size", 22)
	# class tabs
	var tabs := _row(8)
	for c in ["infantry", "cavalry", "archers", "siege", "special"]:
		var b := _button(tabs, c.capitalize(), func():
			_train_class = c
			_open_site(gen.site("home")))
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 21)
		if _w >= 1080.0:   # larger text at 16:9: the words need the room
			b.icon = Icons.cls(c) if c != "special" else Icons.domain(Game.domain)
			b.expand_icon = true
		var fs := 21   # "Belagerung" ran over the plate's ends
		while fs > 15 and UiKit.display_font(700).get_string_size(Lang.t(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > (_w - 32.0) / 5.0 - (56.0 if _w < 1080.0 else 100.0):
			fs -= 1
		b.add_theme_font_size_override("font_size", fs)
		if c == _train_class:
			b.add_theme_stylebox_override("normal", UiSkin.plate("button_pressed", 12.0, 10.0))
			b.add_theme_color_override("font_color", Color.WHITE)
	# the class's five tiers, two columns where they fit
	_train_rows.clear()
	# (a second column only where a price of four resources still has room beside this language's Train buttons)
	_train_bw = maxf(112.0, UiKit.display_font(700).get_string_size(Lang.f("Train %d", 5), HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 42.0)
	var cols := 2 if (_w - 14.0) * 0.5 - 106.0 - 2.0 * _train_bw >= 225.0 else 1
	var grid := _grid(cols)
	for t in Game.TROOPS:
		var d: Dictionary = UnitDefs.TROOPS[t]
		var special: bool = d.has("elite") or d.get("special", false)
		if (special and _train_class != "special") or (not special and d["cls"] != _train_class):
			continue
		if special and d.has("elite") and d["elite"] != Game.domain:
			continue
		_troop_row(grid, t, (_w - 14.0 * (cols - 1)) / cols)
	_city_key = ""
	_update_training_line()


var _train_bw := 112.0       # how wide a Train button is in this language
var _train_rows: Array = []      # [troop, its home-count label, its cost box, its Train buttons, the price's room]


## One troop to train: portrait, name and how many are home, its price, Train 1 and 5 (or what opens it), always in
## the same columns. Hold it for its numbers.
func _troop_row(parent: Control, t: String, width: float) -> void:
	var ok := Game.unlocked(t)
	var row := _cell(parent, width)
	HoldCard.on(row, Details.troop.bind(t))
	var pic := UiKit.picture(Icons.troop(t), 76)
	row.add_child(pic)
	var home := UiKit.label(pic, "", 21, Color(1.0, 0.95, 0.75))   # how many are home, on the portrait's corner
	home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	home.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	home.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.01, 0.95))
	home.add_theme_constant_override("outline_size", 9)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var nm := UiKit.label(col, Lang.f("T%d  %s", [int(UnitDefs.TROOPS[t]["tier"]), Game.TROOP_NAME[t]]), 24, Color(1.0, 0.95, 0.85) if ok else Color(0.68, 0.66, 0.62))
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UiKit.fit(nm)
	var cost := HBoxContainer.new()
	cost.add_theme_constant_override("separation", 4)
	col.add_child(cost)
	var btns := []
	if ok:
		for n in [1, 5]:
			btns.append(UiKit.small_button(row, Lang.f("Train %d", n), func():
				if Game.train(t, n) == 0:
					SfxBus.play("error")
					_show_toast("Not enough resources." if Game.unlocked(t) else "Locked.")
				else:
					SfxBus.play("train"), Vector2(112, 68), 21))
	else:
		pic.self_modulate = Color(0.45, 0.45, 0.5)
		UiKit.label(cost, "Not yet open", 21, Color(0.62, 0.6, 0.57))
		var lock := _cell(row, 234.0, 6)   # as wide as the two buttons
		lock.add_child(UiKit.picture(Icons.res("ui_lock"), 40))
		var why := UiKit.label(lock, Details.unlock_text(t), 21, Color(0.8, 0.74, 0.62))
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_train_rows.append([t, home, cost, btns, width - 106.0 - 2.0 * _train_bw])


## A price as icons and numbers, red where the stock is short.
## `room`: the width it has; four resources (siege, tier 5) take smaller letters and pictures, or they pushed the whole
## panel wider, over the buttons on the right.
static func _price(box: HBoxContainer, c: Dictionary, room: float = 0.0) -> void:
	for n in box.get_children():
		box.remove_child(n)
		n.queue_free()
	var fs := 22
	while room > 0.0 and fs > 15:
		var need := 0.0
		for r in Game.RES:
			if int(c.get(r, 0)) > 0:
				need += fs + 6.0 + 8.0 + ThemeDB.fallback_font.get_string_size("%d " % int(c[r]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 1.0
		if need <= room:
			break
		fs -= 1
	for r in Game.RES:
		if int(c.get(r, 0)) <= 0:
			continue
		box.add_child(UiKit.picture(Icons.res(r), fs + 6))
		var l := UiKit.label(box, "%d " % int(c[r]), fs, Color(0.92, 0.88, 0.8) if int(Game.resources[r]) >= int(c[r]) else Color(1.0, 0.5, 0.42))
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## The god (domain and Awakened body) and the champion who leads attacks.
func _heroes_panel() -> void:
	_clear_panel()
	_panel_site = ""
	selected_march = -1
	var choosing := Game.can_change_domain()   # stage 0: a row of the five gods too, so a lower header
	if choosing:
		UiKit.close_x(UiSkin.header(_panel_box, Lang.t("Your god and champion"), "gods", 34, 76.0), _close_panel)
	else:
		_title("Your god and champion", "gods")
	# (back to 10 in _clear_panel); 4 with the gods' row: with larger text in fr, es, it, pt_BR and pl the paragraph
	# takes three lines and the list scrolled by 5 px (QA 22 Dec 2026, 2400x1080)
	_panel_box.add_theme_constant_override("separation", 4 if choosing else 6)
	var dom := _row(8)
	for dm in (UnitDefs.DOMAIN_ORDER if Game.can_change_domain() else []):
		var b := _button(dom, UnitDefs.DOMAINS[dm]["name"], func():
			Game.set_domain(dm)
			_heroes_panel())
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 23 if Lang.code == "en" else 20)
		HoldCard.on(b, Details.domain.bind(dm))
		b.disabled = dm != Game.domain and not Game.can_change_domain()
		b.icon = Icons.domain(dm)
		b.expand_icon = true
		if dm == Game.domain:
			b.add_theme_color_override("font_color", UnitDefs.DOMAINS[dm]["col"])
	var bodies := _row(10)
	for body in UnitDefs.DOMAINS[Game.domain]["bodies"]:
		var b := _button(bodies, Lang.f("Awakened: %s", UnitDefs.GODS[body]["name"]), func():
			if not Game.set_god_body(body):
				if body != Game.god_body:
					_rebirth_modal(2, UnitDefs.GODS[body]["name"], _heroes_panel)
				return
			if Game.voice_body() != "":
				SfxBus.voice("%s_greet_%s" % [Game.domain, body.to_lower()])
			_heroes_panel())
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 23 if Lang.code == "en" else 21)
		HoldCard.on(b, Details.god_body.bind(body))
		b.icon = Icons.portrait(body)
		b.expand_icon = true
		if body == Game.god_body:
			b.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	# the god and the champions in one paragraph under the god's bodies, and the lead's line beside the buttons at the
	# foot: the list fits at 16:9 with larger text (it scrolled, 930 against 809)
	var about := Lang.f("%s, %s. Stage: %s (%d Faith earned%s).", [UnitDefs.DOMAINS[Game.domain]["god"], Game.god_name(),
			Game.stage_name(), Game.faith_total, "" if Game.stage() >= 4 else Lang.f(", next at %d", UnitDefs.STAGE_FAITH[Game.stage() + 1])]) + ("" if choosing else " " + Lang.t("Chosen for this Age.")) + " " + \
			Lang.f("Champions (one from your god's domain gets the Kinship bonus, +10%%). Sigils %d  ·  Relics %d.", [Game.sigils, Game.relics])
	var tap := about + " " + Lang.t("Tap yours to lead; tap another to recruit it with Sigils.")
	# with the five gods' row, a fourth line would make the list scroll (German): the hint goes, the hold cards stay
	var four: bool = ThemeDB.fallback_font.get_multiline_string_size(tap, HORIZONTAL_ALIGNMENT_LEFT, _w, 22).y > 3.5 * ThemeDB.fallback_font.get_height(22)
	_text(about if choosing and four else tap, 22)
	var grid := _grid(5, 8)
	grid.add_theme_constant_override("v_separation", 2)   # 25 champions in five rows: close together
	for c in UnitDefs.CHAMPION_ORDER:
		var cd: Dictionary = UnitDefs.CHAMPIONS[c]
		var b := Button.new()
		var own: bool = Game.champs.has(c)
		b.text = (Lang.f("%s\nLv %d", [c, int(Game.champs[c]["lv"])])) if own \
				else Lang.f("%s\n%d Sigils", [c, Champions.RECRUIT[cd["rarity"]]])
		if not own:
			b.add_theme_color_override("icon_normal_color", Color(0.45, 0.45, 0.5))
			b.add_theme_color_override("font_color", Color(0.74, 0.72, 0.68))
		b.icon = Icons.portrait(c)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(floorf((_w - 32.0) / 5.0), CHAMP_CELL_H)   # two lines of a name and a price
		b.add_theme_font_size_override("font_size", 18)
		if Lang.code != "en":   # "20 Pieczęci" beside the portrait: smaller letters rather than cut ones (larger text too)
			var need := 0.0
			for line in b.text.split("\n"):
				need = maxf(need, ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x)
			var room := b.custom_minimum_size.x - 82.0
			if need > room:
				b.add_theme_font_size_override("font_size", maxi(14, int(18.0 * room / need)))
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		HoldCard.on(b, Details.champion.bind(c))
		if c == Game.champion:
			b.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		elif cd["domain"] == Game.domain:
			b.add_theme_color_override("font_color", UnitDefs.DOMAINS[Game.domain]["col"].lightened(0.35))
		b.pressed.connect(func():
			if Game.champs.has(c):
				if Game.champion_home:
					Game.champion = c
					if Game.second == c and Game.second_home:
						Game.second = ""
				else:
					_refuse("Your champion is away with a march.")
				_heroes_panel()
			else:
				var why := Game.recruit(c)
				if why != "":
					SfxBus.play("error")
					_show_toast(why)
				else:
					SfxBus.play("champion")
					_show_toast(Lang.f("%s joins you.", cd["name"]))
					_heroes_panel())
		grid.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_panel_box.add_child(row)
	var ob := OptionButton.new()
	ob.add_theme_font_size_override("font_size", 22)
	ob.custom_minimum_size = Vector2(330, 62)
	ob.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE   # a hold shows its details, not the list
	ob.add_item("No second champion")
	ob.set_item_metadata(0, "")
	for cid in UnitDefs.CHAMPION_ORDER:
		if Game.champs.has(cid) and cid != Game.champion:
			ob.add_item(Lang.f("Second: %s (Lv%d)", [cid, int(Game.champs[cid]["lv"])]))
			ob.set_item_metadata(ob.item_count - 1, cid)
			if cid == Game.second:
				ob.select(ob.item_count - 1)
	ob.disabled = not Game.second_home or ob.item_count < 2
	HoldCard.on(ob, {"title": "Second champion", "icon": Icons.res("ui_star"), "lines": [
			Lang.t("Fights beside your lead champion with its own strength and skill."),
			Lang.t("The march's bonuses, talents and gear still come from the lead.")]})
	ob.item_selected.connect(func(i):
		var why := Game.set_second(ob.get_item_metadata(i))
		if why != "":
			_refuse(why)
		_heroes_panel())
	row.add_child(ob)
	_button(row, "Train champion", func(): _champion_panel(Game.champion)).custom_minimum_size = Vector2(200, 62)
	# the lead is the gold name in the list; its rarity, domain and skill are on its hold card and in Train champion
	# (the line "Kael Ashbrand - Legendary, ..." under the list cost the room the list needed)
	_panel.visible = true


## Talents: one point a level from level 10; Field talents help the marches this champion leads, Garrison and
## Gathering talents help your city while this is your lead champion.
func _talent_rows(id: String) -> void:
	var c: Dictionary = Game.champs[id]
	_text(Lang.f("%d talent [point|points] to spend%s.", [
			Champions.talent_points(c), "" if int(c["lv"]) >= Champions.TALENT_FROM else Lang.f(" (from level %d)", Champions.TALENT_FROM)]) + " " +
			Lang.t("Field: marches this champion leads. Garrison and Gathering: your city, while this is your lead champion."))
	for path in Champions.PATHS:
		var row := _row(8)
		var pl := Label.new()
		pl.text = Champions.PATH_NAME[path]
		pl.custom_minimum_size = Vector2(130, 0)
		pl.add_theme_font_size_override("font_size", 23)
		pl.add_theme_color_override("font_color", UiKit.GOLD)
		pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(pl)
		for t in Champions.TALENTS:
			var td: Dictionary = Champions.TALENTS[t]
			if td["path"] != path:
				continue
			var rk := int(c.get("talents", {}).get(t, 0))
			var b := _button(row, Lang.f("%s %d/%d\n%s", [td["name"], rk, Champions.TALENT_MAX, td["text"]]), func():
				var why := Game.learn_talent(id, t)
				SfxBus.play("error" if why != "" else "claim")
				if why != "":
					_show_toast(why)
				_champion_panel(id, "talents"))
			b.custom_minimum_size = Vector2(0, 112)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.set_meta("bare", true)
			UiSkin.clear_ends(b, 0.0, true)
			b.add_theme_font_override("font", ThemeDB.fallback_font)
			b.add_theme_font_size_override("font_size", (20 if Lang.code == "en" else 18) if _w >= 1080.0 else (18 if Lang.code == "en" else 17))
			UiKit.wrap_text(b, (_w - 130.0 - 32.0) / 4.0)
			HoldCard.on(b, Details.talent.bind(id, t))
			if rk > 0:
				b.add_theme_color_override("font_color", Color(0.75, 1.0, 0.7))
	var close := HBoxContainer.new()
	close.add_theme_constant_override("separation", 12)
	_panel_box.add_child(close)
	var rb := _button(close, "Reset talents (50 Ichor)", func():
		var why := Game.reset_talents(id)
		SfxBus.play("error" if why != "" else "click")
		if why != "":
			_show_toast(why)
		_champion_panel(id, "talents"))
	rb.custom_minimum_size = Vector2(380, 60)
	_button(close, "Back", _heroes_panel)
	_panel.visible = true


## A champion's growth: level and XP, stars (Sigils) with the passives they unlock, gear (Forge, Relics).
func _champion_panel(id: String, tab := "growth") -> void:
	if not Game.champs.has(id):
		return
	_clear_panel()
	_panel_site = ""
	var cd: Dictionary = UnitDefs.CHAMPIONS[id]
	var c: Dictionary = Game.champs[id]
	_title(Lang.f("%s  ·  level %d  ·  stars %d of %d", [cd["name"], int(c["lv"]), int(c["stars"]), Champions.MAX_STARS]), "gods")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	_panel_box.add_child(tabs)
	for tb in [["growth", "Level, stars, gear"], ["talents", Lang.f("Talents (%d)", Champions.talent_points(c))]]:
		var b := _button(tabs, tb[1], func(): _champion_panel(id, tb[0]))
		b.custom_minimum_size = Vector2(minf(360.0, (_w - 330.0) / 2.0), 62)   # the star-up button stands beside them
		b.add_theme_font_size_override("font_size", 22)
		b.set_meta("fit_w", b.custom_minimum_size.x)
		if tb[0] == tab:
			b.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	if tab == "talents":
		_talent_rows(id)
		return
	var pw := Game.champ_power(id)
	_text(Lang.f("%s, %s. Skill: %s.  Health x%.2f, damage x%.2f%s.  Sigils %d  ·  Relics %d  ·  Ore %d", [cd["rarity"],
			UnitDefs.DOMAINS[cd["domain"]]["name"], cd["skill_name"], pw["hp"], pw["dmg"],
			Lang.t(" (with Kinship)") if cd["domain"] == Game.domain else "", Game.sigils, Game.relics, Game.resources["ore"]]))
	if int(c["lv"]) < Champions.MAX_LV:
		_text(Lang.f("XP %d / %d to level %d: champions learn by leading battles (more for wins and harder Hollow).", [
				int(c["xp"]), Champions.xp_need(int(c["lv"])), int(c["lv"]) + 1]))
	var srow := _row(14)
	var pas := PackedStringArray()
	for st in Champions.PASSIVES:
		pas.append(Lang.f("» %s (%d [star|stars]): %s" if int(c["stars"]) >= st else "• %s (%d [star|stars]): %s",
				[Champions.PASSIVES[st]["name"], st, Champions.PASSIVES[st]["text"]]))
	var pl := Label.new()
	pl.text = "\n".join(pas)
	pl.add_theme_font_size_override("font_size", 21)
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	srow.add_child(pl)
	if int(c["stars"]) < Champions.MAX_STARS:
		var sb := _button(tabs, Lang.f("Star up: %d Sigils", Champions.STAR_COST[int(c["stars"])]), func():   # beside the tabs: the passives get the whole width
			var why := Game.star_up(id)
			SfxBus.play("error" if why != "" else "stage_up")
			if why != "":
				_show_toast(why)
			_champion_panel(id))
		sb.custom_minimum_size = Vector2(300, 64)
		sb.set_meta("fit_w", _w - 2.0 * minf(360.0, (_w - 330.0) / 2.0) - 20.0)   # what the tabs leave
		sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_text(Lang.f("Gear (forged at the Forge, Forge level %d):", Game.level("forge")))
	for slot in Champions.SLOTS:
		var t := int(c["gear"][slot])
		var row := _row(14)
		HoldCard.on(row, Details.gear.bind(id, slot))
		var l := Label.new()
		l.text = Lang.f("%s: %s   (%s)", [Champions.SLOT_NAME[slot], Lang.f("%s tier %d", [Champions.TIER_NAME[t], t]) if t > 0 else "none",
				Champions.SLOT_TEXT[slot]])
		l.add_theme_font_size_override("font_size", 22)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		if t < 5:
			var cost := Champions.gear_cost(t + 1)
			var b := _button(row, Lang.f("Forge: %d Relics, %d Ore", [cost["relics"], cost["ore"]]), func():
				var why := Game.forge_gear(id, slot)
				SfxBus.play("error" if why != "" else "forge")
				if why != "":
					_show_toast(why)
				_champion_panel(id))
			b.custom_minimum_size = Vector2(380, 62)
			b.add_theme_font_size_override("font_size", 21)
	var close := HBoxContainer.new()
	close.add_theme_constant_override("separation", 12)
	_panel_box.add_child(close)
	_button(close, "Back", _heroes_panel)
	_panel.visible = true


func _update_training_line() -> void:
	var tl := _panel_box.find_child("TrainLine", true, false) as Label
	if tl == null:
		return
	var sp := _panel_box.find_child("TrainSpeed", true, false) as Button
	sp.disabled = Game.training.is_empty()
	if Game.training.is_empty():
		tl.text = "Training: idle" if not Game.starving() else "OUT OF GRAIN: training and healing have stopped."
	else:
		var q: Dictionary = Game.training[0]
		tl.text = Lang.f("Training: %s (%s)%s", [Game.TROOP_NAME[q["type"]], WorldOverlay._clock(q["left"]),
				Lang.f("  +%d queued", (Game.training.size() - 1)) if Game.training.size() > 1 else ""])
	tl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45) if Game.starving() else Color(0.75, 0.95, 0.75))
	var key := "%s %s %s" % [Game.resources, Game.army, Game.build_queue.size()]
	if key == _city_key:
		return
	_city_key = key
	(_panel_box.find_child("CityLine", true, false) as Label).text = \
			Lang.f("Sanctum %d  ·  builders %d/%d busy", [Game.level("sanctum"), Game.build_queue.size(), Game.builders()]) + \
			("  ·  " + Lang.t("output ready") if _city_output_ready() else "") + "\n" + \
			Lang.f("%d [troop|troops] home, eating %d Grain an hour", [Game.army_size(), Game.upkeep()]) + "  ·  " + \
			Lang.f("%s is home" if Game.hero_home else "%s is away", Game.god_name())
	for r in _train_rows:
		var home := int(Game.army.get(r[0], 0))
		r[1].text = str(home) if home > 0 else ""
		if r[3].is_empty():
			continue
		_price(r[2], Game.cost_of(r[0]), r[4])
		r[3][0].disabled = not Game.can_afford(Game.cost_of(r[0]), 1)
		r[3][1].disabled = not Game.can_afford(Game.cost_of(r[0]), 5)


var _city_key := ""


## Breaking a siege at a place you hold: the besiegers against the march picked, by the odds of `RELIEF_LINE`.
const RELIEF_LINE := ["Your own walls: the besiegers (strength %d against your %d) are far weaker than your march.",
		"Your own walls: the besiegers (strength %d against your %d) are weaker than your march.",
		"Your own walls: the besiegers (strength %d against your %d) are a match for your march.",
		"Your own walls: the besiegers (strength %d against your %d) are stronger than your march."]


func _relief_line(s: Dictionary) -> String:
	var eb := Saga.event_battle(Game, "siege", s["id"], int(s.get("level", 1)))
	if eb.is_empty():
		return ""
	var theirs: float = Game.strength(eb["enemy"], int(eb["level"]))
	var ours: float = Game.strength(_send_counts) * (1.0 + (Game.GOD_WORTH[Game.stage()] if _send_hero else 0.0) + \
			(Game.CHAMPION_WORTH if Game.champion != "" and Game.champion_home else 0.0))
	if ours <= 0.0:
		return Lang.f("Your own walls: pick troops to weigh against the besiegers (strength %d).", int(theirs))
	var r: float = theirs / ours
	return Lang.f(RELIEF_LINE[0 if r < 0.5 else (1 if r < 0.85 else (2 if r < 1.1 else 3))], [int(theirs), int(ours)])


## Troop pickers + Send for a field (gather) or a camp (attack).
func _send_rows(kind: String, s: Dictionary) -> void:
	_send_counts.clear()
	_send_kind = kind
	_send_hero = kind == "attack" and Game.hero_home
	var need := int(Game.site_state(s["id"])["amount"])
	var cap := 0
	var budget := ceili(Game.army_size() * 0.5)  # gatherers: at most half the troops at home, the rest stay ready
	var room := Game.march_cap()  # War Camp: troops per march
	var order: Array = Game.TROOPS.duplicate()
	order.reverse()  # attacks take the highest tiers first
	for t in order:
		var have: int = Game.army[t]
		var n := 0
		if kind == "attack":
			n = mini(have, room)
			room -= n
		elif cap < need and budget > 0 and t != "Ram":
			n = mini(mini(have, budget), ceili(float(need - cap) / Game.CARRY[t]))
			n = mini(n, room)
			room -= n
			cap += n * Game.CARRY[t]
			budget -= n
		_send_counts[t] = n
	if _keep.get("kind", "") == kind:   # the panel followed a change of the place: what you had picked stays
		room = Game.march_cap()
		for t in order:
			_send_counts[t] = mini(mini(int(_keep["units"].get(t, 0)), int(Game.army[t])), room)
			room -= int(_send_counts[t])
		_send_hero = _send_hero and bool(_keep["hero"])
	# what goes, and the button, on top: no scrolling to send a march
	var go := _row(14)
	if Game.army_size() == 0 and not (kind == "attack" and Game.hero_home):
		_text("No troops at home. Train some in your city.")
	_button(go, "Attack" if kind == "attack" else "Gather", func(): _send(kind, s)).custom_minimum_size = Vector2(240, 72)
	(go.get_child(0) as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER   # the text beside it can be 4 lines tall
	var info := UiKit.label(go, "", 25, Color(0.8, 0.9, 1.0))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var wall_lv: int = Game.lord_level(WorldGen.ring_of(s["pos"])) if s["kind"] == "city" else int(s.get("level", 1))
	var relief: bool = _send_event.get("event", "") == "siege"
	# the walls (or, at your own place, the besiegers and the odds) on a line of their own under the button, the
	# panel's whole width: beside the button it took a narrow column and four lines
	var walls := UiKit.label(_panel_box, "", 23, Color(0.8, 0.9, 1.0))
	walls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	walls.custom_minimum_size = Vector2(_w, 0)
	walls.visible = false
	if kind == "attack" and not relief:
		HoldCard.on(walls, Details.walls.bind(s["kind"], wall_lv))
		HoldCard.on(info, Details.walls.bind(s["kind"], wall_lv))
	var counts := {}   # type -> its count label
	var hero_box := []
	var clear_box := []
	var refresh := func():
		var total := 0
		var c := 0
		for t in Game.TROOPS:
			total += int(_send_counts[t])
			c += int(_send_counts[t]) * Game.CARRY[t]
			if counts.has(t):
				counts[t].text = "%d / %d" % [_send_counts[t], Game.army[t]]
				counts[t].add_theme_color_override("font_color", Color(1.0, 0.9, 0.6) if int(_send_counts[t]) > 0 else Color(0.66, 0.64, 0.6))
		if not hero_box.is_empty():
			hero_box[0].set_pressed_no_signal(_send_hero)
		if not clear_box.is_empty():
			clear_box[0].text = "Clear" if total > 0 else "Fill"
		if kind == "gather":
			info.text = Lang.f("Sending %d / %d   carries %d of %d", [total, Game.march_cap(), mini(c, need), need])
		else:
			var wl := Details.walls_line(s["kind"], wall_lv, Game.breach(_send_counts, _send_hero))
			if relief:   # your own place: its walls are not against you; the besiegers' strength and the odds are
				wl = _relief_line(s)
			var leads := PackedStringArray()
			if _send_hero:
				leads.append(Lang.t(Game.god_name()))
			if Game.champion != "" and Game.champion_home:
				leads.append(Game.champion)
				if Game.second != "" and Game.second_home:
					leads.append(Game.second)
			info.text = Lang.f("Sending %d / %d troops", [total, Game.march_cap()]) + \
					("\n" + Lang.f("Led by %s", ", ".join(leads)) if not leads.is_empty() else "")
			walls.text = wl
			walls.visible = wl != ""
	if kind == "attack" and Game.hero_home:
		var hb := CheckButton.new()
		hb.text = Lang.f("%s leads", Game.god_name())
		hb.button_pressed = _send_hero
		hero_box.append(hb)
		hb.add_theme_font_size_override("font_size", 23)
		hb.custom_minimum_size = Vector2(0, 66)
		hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.focus_mode = Control.FOCUS_NONE
		hb.toggled.connect(func(on: bool):
			_send_hero = on
			refresh.call())
		HoldCard.on(hb, Details.god_body.bind(Game.god_body))
		go.add_child(hb)
	if Game.army_size() > 0 or kind == "attack":
		var tools: Container = go if kind == "gather" else HFlowContainer.new()
		tools.custom_minimum_size = Vector2(_w, 0)
		tools.add_theme_constant_override("h_separation", 8)
		tools.add_theme_constant_override("v_separation", 8)
		if tools != go:
			_panel_box.add_child(tools)
		if kind == "attack":
			_preset_row(tools, refresh)
		clear_box.append(UiKit.small_button(tools, "Clear", func():
			var none: bool = clear_box[0].text == "Clear"
			var left := Game.march_cap()
			for t in order:   # the highest tiers first
				_send_counts[t] = 0 if none else mini(Game.army[t], left)
				left -= int(_send_counts[t])
			refresh.call(), Vector2(110, 62)))
	var cols := clampi(int((_w + 14.0) / 390.0), 1, 4)
	var grid := _grid(cols)
	grid.add_theme_constant_override("v_separation", 2)   # a long list: rows close together
	for t in Game.TROOPS:
		if Game.army[t] == 0:
			continue
		var by: int = maxi(1, int(Game.army[t]) / 20)   # big contingents move in bigger steps
		var cell := _cell(grid, (_w - 14.0 * (cols - 1)) / cols)
		HoldCard.on(cell, Details.troop.bind(t))
		cell.add_theme_constant_override("separation", 8)
		cell.add_child(UiKit.picture(Icons.troop(t), 52))
		# the name and the count on one line: a row as tall as its buttons, so a whole army scrolls less
		var col := HBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_BEGIN
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 10)
		cell.add_child(col)
		var nm := UiKit.label(col, Game.TROOP_NAME[t], 21, Color(1.0, 0.95, 0.85))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		UiKit.fit(nm)
		counts[t] = UiKit.label(col, "", 23)
		for dir in [-1, 1]:
			var b := UiKit.small_button(cell, "-" if dir < 0 else "+", func():
				var sent := 0
				for k in _send_counts:
					sent += int(_send_counts[k])
				if dir > 0 and sent >= Game.march_cap():
					_refuse(Lang.f("A march holds %d troops (War Camp %d).", [Game.march_cap(), Game.level("warcamp")]))
					return
				_send_counts[t] = clampi(int(_send_counts[t]) + dir * by, 0, mini(Game.army[t], int(_send_counts[t]) + maxi(0, Game.march_cap() - sent)))
				refresh.call(), Vector2(60, 56), 28)   # (36 made each row of a whole army 10 units taller)
			b.add_theme_font_override("font", ThemeDB.fallback_font)
	refresh.call()


## Three saved marches (GDD: they turn a march into two taps). A full one fills the pickers with what is at home;
## an empty one, or any while "Save" is on, stores the troops picked now.
func _preset_row(row: Control, filled: Callable) -> void:
	var save := Button.new()
	save.toggle_mode = true
	save.text = "Save"
	save.custom_minimum_size = Vector2(110, 62)
	save.focus_mode = Control.FOCUS_NONE
	save.add_theme_font_size_override("font_size", 22)
	HoldCard.on(save, {"title": "Save a march", "icon": Icons.res("ui_march"),
			"lines": ["Switch this on, then tap one of the three marches: it keeps the troops picked now."]})
	var name_of := func(i: int) -> String:
		var n := 0
		for t in Game.presets[i].get("units", {}):
			n += int(Game.presets[i]["units"][t])
		return Lang.f("March %d: %s", [i + 1, Lang.f("%d + god" if Game.presets[i].get("hero", false) else "%d", n) if n > 0 else "empty"])
	for i in Game.presets.size():
		var ref := []
		var b := UiKit.small_button(row, name_of.call(i), func():
			var p: Dictionary = Game.presets[i]
			if save.button_pressed or p.is_empty():
				var units := {}
				for t in _send_counts:
					if int(_send_counts[t]) > 0:
						units[t] = int(_send_counts[t])
				save.button_pressed = false
				if units.is_empty():
					_refuse("Pick some troops first, then save them.")
					return
				Game.presets[i] = {"units": units, "hero": _send_hero}
				ref[0].text = name_of.call(i)
				SfxBus.play("research")
				_show_toast(Lang.f("March %d saved.", (i + 1)))
				return
			var room := Game.march_cap()
			for t in Game.TROOPS:
				_send_counts[t] = mini(mini(int(p["units"].get(t, 0)), int(Game.army[t])), room)
				room -= int(_send_counts[t])
			_send_hero = p["hero"] and Game.hero_home
			filled.call(), Vector2(196, 62), 20)
		HoldCard.on(b, Details.preset.bind(i))
		ref.append(b)
	row.add_child(save)


func _send(kind: String, s: Dictionary) -> void:
	if Game.marches.size() >= Game.march_slots():
		_refuse(Lang.f("All %d march slots are busy (more at higher stages).", Game.march_slots()))
		return
	var units := {}
	for t in Game.TROOPS:
		if int(_send_counts.get(t, 0)) > 0:
			units[t] = int(_send_counts[t])
	var path := _route_from_home(gen.approach(s))
	var veiled := false
	if path.size() < 2 and Game.veil_marches > 0:  # Veilstep: slip through the Hollow-held Passes
		for ps in gen.sites:
			if ps["kind"] == "pass":
				gen.set_pass_open(ps["id"], true)
		path = _route_from_home(gen.approach(s))
		for ps in gen.sites:
			if ps["kind"] == "pass" and not Game.held(ps["id"]):
				gen.set_pass_open(ps["id"], false)
		veiled = path.size() >= 2
	if path.size() < 2:
		_refuse(Lang.t("The way is shut. Capture a Pass in the mountain wall first.") if WorldGen.ring_of(s["pos"]) != "outer" \
				else Lang.t("No way through to there."))
		return
	var info := {"level": Game.lord_level(WorldGen.ring_of(s["pos"])) if s["kind"] == "city" else s.get("level", 1), "res": s.get("res", ""), "biome": gen.biome_at(s["pos"]),
			"site_kind": s["kind"], "name": site_label(s), "tier": s.get("tier", 0)}
	info.merge(_send_event, true)
	var m := Game.send_march(kind, s["id"], units, kind == "attack" and _send_hero, path, info)
	if m.is_empty():
		_refuse("Choose some troops first.")
		return
	if m.get("hero", false):
		SfxBus.god(Game.domain, "march", Game.voice_body())
	if veiled:
		Game.veil_marches -= 1
	_close_panel()
	SfxBus.play("march_out")
	_show_toast("March sent, veiled: it slips through the Passes." if veiled else "March sent.")


## Leaves the city by its north or south gate (whichever faces the way), never through the wall.
func _route_from_home(to: Vector2) -> PackedVector2Array:
	var home: Vector2 = gen.site("home")["pos"]
	var gate := home + Vector2(0, -11.5 if to.y < home.y + 5.0 else 11.5)
	var path := gen.find_path(gate, to)
	if path.size() < 2:
		return path
	var full := PackedVector2Array([home, home.lerp(gate, 0.5)])
	full.append_array(path)
	return full


func _close_panel() -> void:
	if _panel.visible:
		SfxBus.play("panel_close")
	_panel.visible = false
	_panel_site = ""
	selected_march = -1


func _clear_panel() -> void:
	if not _panel.visible:   # opening, not a refresh
		SfxBus.play("panel_open")
	# as wide as fits between the minimap and the navigation, so a panel covers neither
	_w = clampf(_panel.get_viewport_rect().size.x - 2.0 * SIDE - 78.0, 720.0, 1240.0)
	_panel_box.add_theme_constant_override("separation", 10)
	for c in _panel_box.get_children():
		c.queue_free()
		_panel_box.remove_child(c)


## The line about an attack on its way, by `Game.raid_odds_level()`.
const RAID_LINE := ["%s attacks your city in %s. They are far weaker than your defence.",
		"%s attacks your city in %s. They are weaker than your defence.",
		"%s attacks your city in %s. They are a match for your defence.",
		"%s attacks your city in %s. They are stronger than your defence."]
## The march chips, by kind and then phase: whole sentences (a site, then the time left).
const MARCH_LINE := {
	"attack": {"out": "Attack on %s\n%s", "battle": "Fighting at %s", "back": "Back from %s\n%s"},
	"gather": {"out": "To gather at %s\n%s", "work": "Gathering at %s\n%s", "battle": "Fighting at %s", "back": "Back from %s\n%s"},
	"scout": {"out": "Scouting %s\n%s", "battle": "Fighting at %s", "back": "Back from %s\n%s"},
	"": {"out": "Marching to %s\n%s", "work": "Gathering at %s\n%s", "battle": "Fighting at %s", "back": "Back from %s\n%s"}}
const SIDE := 340.0      # the minimap's and the navigation's columns
const CHAMP_CELL_H := 62.0  # a champion in the Champions list: portrait, name and level or price (was 78)
const CHIP_W := 322.0     # a march chip: the left column, clear of an open panel's frame
const CHIP_ROOM := 244.0  # room for the text of a march chip (CHIP_W less the icon and margins)
var _w := 1200.0         # width of what is in the open panel


func _row(gap: int = 12) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	r.custom_minimum_size = Vector2(_w, 0)
	_panel_box.add_child(r)
	return r


func _grid(cols: int, gap: int = 14) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", 8)
	_panel_box.add_child(g)
	return g


## A row of things of a fixed width, for a grid.
func _cell(parent: Control, width: float, gap: int = 10) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.custom_minimum_size = Vector2(floorf(width), 0)
	c.add_theme_constant_override("separation", gap)
	parent.add_child(c)
	return c


## A panel's title; `head` puts it on a painted strip (UiSkin.header).
func _title(t: String, head: String = "") -> void:
	if head != "":
		var h := UiSkin.header(_panel_box, t, head)
		UiKit.shrink(h, _w - 84.0 - 62.0)   # beside the X: a long title ("Zeitalter 1: ...") made the whole panel wider
		UiKit.close_x(h, _close_panel)
		return
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", UiKit.display_font(700))
	UiSkin.gild(l)
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	_panel_box.add_child(l)


func _text(t: String, fs: int = 25) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(_w, 0)
	l.add_theme_font_size_override("font_size", fs)
	_panel_box.add_child(l)


## A letter or a Codex page: dark ink on parchment.
func _page(title: String, text: String) -> void:
	var col := VBoxContainer.new()
	UiSkin.parchment(_panel_box).add_child(col)
	for e in [[title, 30, Color(0.34, 0.1, 0.05), true], [text, 24, Color(0.16, 0.1, 0.06), false]]:
		var l := UiKit.label(col, e[0], e[1], e[2], e[3])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(_w - 40.0, 0)
		l.add_theme_constant_override("outline_size", 0)


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200, 70)
	b.add_theme_font_size_override("font_size", 28)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): SfxBus.play("click"))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


static func _units_text(u: Dictionary) -> String:
	var parts := PackedStringArray()
	for t in Game.TROOPS:
		if int(u.get(t, 0)) > 0:
			parts.append(Lang.count(int(u[t]), Game.TROOP_NAME[t]))
	for t in u:  # the Hollow
		if UnitDefs.HOLLOW.has(t) and int(u[t]) > 0:
			parts.append(Lang.t(UnitDefs.display_name(t)) if int(u[t]) == 1 and UnitDefs.HOLLOW[t].get("boss", false) \
					else Lang.count(int(u[t]), UnitDefs.display_name(t)))
	return ", ".join(parts) if not parts.is_empty() else Lang.t("no troops")


static func _loot_text(l: Dictionary) -> String:
	var parts := PackedStringArray()
	for r in Game.RES:
		if int(l.get(r, 0)) > 0:
			parts.append(Lang.f("%d %s", [l[r], r]))
	if int(l.get("sigils", 0)) > 0:
		parts.append(Lang.f("%d [Sigil|Sigils]", l["sigils"]))
	if int(l.get("relics", 0)) > 0:
		parts.append(Lang.f("%d [Relic|Relics]", l["relics"]))
	if int(l.get("ichor", 0)) > 0:
		parts.append(Lang.f("%d Ichor", l["ichor"]))
	if int(l.get("dominion", 0)) > 0:
		parts.append(Lang.f("%d Dominion", l["dominion"]))
	for k in Game.SPEEDUPS:
		if int(l.get(k, 0)) > 0:
			parts.append(Lang.f("%d [speed-up|speed-ups] (%s)", [l[k], Game.SPEEDUP_NAME[k]]))
	return ", ".join(parts)


static func _cost_text(c: Dictionary) -> String:
	var parts := PackedStringArray()
	for r in Game.RES:
		if int(c.get(r, 0)) > 0:
			parts.append(Lang.f("%d %s", [c[r], r]))
	return ", ".join(parts) + "   " + Lang.f("%ds", int(c["time"]))


# ------------------------------------------------------------------------------------------------------ HUD

func _build_hud() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	_hud = ui
	var ov := WorldOverlay.new()
	ov.world = self
	ov.cam = cam
	ui.add_child(ov)

	# top bar: resources and army
	var top := PanelContainer.new()
	top.anchor_right = 1.0
	top.offset_bottom = 64
	top.add_theme_stylebox_override("panel", UiSkin.topbar())
	ui.add_child(top)
	_blockers.append(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 26 if not GameSettings.big_text else 14)
	top.add_child(hb)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(8, 0)
	hb.add_child(pad)
	for r in Game.RES:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		hb.add_child(box)
		HoldCard.on(box, Details.resource.bind(r))
		var ic := TextureRect.new()
		ic.texture = Icons.res(r)
		ic.custom_minimum_size = Vector2(44, 44)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.add_child(ic)
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 28)
		box.add_child(l)
		_res_labels[r] = l
	var ib := HBoxContainer.new()
	ib.add_theme_constant_override("separation", 8)
	hb.add_child(ib)
	HoldCard.on(ib, Details.ichor)
	var iic := TextureRect.new()
	iic.texture = Icons.res("ichor")
	iic.custom_minimum_size = Vector2(44, 44)
	iic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	iic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	iic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ib.add_child(iic)
	_ichor_label = Label.new()
	_ichor_label.add_theme_font_size_override("font_size", 28)
	_ichor_label.add_theme_color_override("font_color", Color(0.85, 0.7, 1.0))
	ib.add_child(_ichor_label)
	_army_label = Label.new()
	_army_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_army_label.clip_text = true
	_army_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UiKit.fit(_army_label)
	_army_label.add_theme_font_size_override("font_size", 23 if not GameSettings.big_text else 19)
	_army_label.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0))
	hb.add_child(_army_label)
	_army_label.size_flags_vertical = Control.SIZE_FILL
	_army_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	HoldCard.on(_army_label, Details.realm)

	# right column: navigation
	var nav := VBoxContainer.new()
	nav.anchor_left = 1.0
	nav.anchor_right = 1.0
	nav.offset_left = -306
	nav.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	nav.offset_right = -16
	nav.offset_top = 80
	nav.add_theme_constant_override("separation", 12)
	ui.add_child(nav)
	_blockers.append(nav)
	_nav_button(nav, "My city", _go_home)
	_nav_button(nav, "Missions", _missions_card)
	_missions_btn = nav.get_child(nav.get_child_count() - 1)
	MissionCard.dress(_missions_btn)
	_nav_button(nav, "Daily Rites", _rites_panel)
	_rites_btn = nav.get_child(nav.get_child_count() - 1)
	_nav_button(nav, "Mail", _mail_panel)
	_mail_btn = nav.get_child(nav.get_child_count() - 1)
	_nav_button(nav, "Weekly event", _event_panel)
	_event_btn = nav.get_child(nav.get_child_count() - 1)
	_nav_button(nav, "Season", _season_panel)
	_nav_button(nav, "God & champion", _heroes_panel)
	_nav_button(nav, "Powers & Aspects", _powers_panel)
	_nav_button(nav, "Godwell", func(): cam.look_at_point(Vector3(0, 0, 0)))
	_nav_button(nav, "Whole map", func():
		cam.look_at_point(Vector3(0, 0, 10))
		cam.zoom_by(330.0 / maxf(cam.distance, 1.0)))
	_nav_button(nav, "Menu", _open_menu)

	# left column: marches
	_raid_label = Label.new()
	_raid_label.position = Vector2(20, 76)
	_raid_label.add_theme_font_size_override("font_size", 26)
	_raid_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	_raid_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_raid_label.add_theme_constant_override("outline_size", 6)
	_raid_label.mouse_filter = Control.MOUSE_FILTER_STOP
	var horn := UiKit.picture(Icons.res("ui_horn"), 36)
	horn.position = Vector2(28, 8)
	_raid_label.add_child(horn)
	HoldCard.on(_raid_label, Details.raid)
	ui.add_child(_raid_label)
	_blockers.append(_raid_label)
	_march_box = VBoxContainer.new()
	_march_box.position = Vector2(16, 80)
	_march_box.add_theme_constant_override("separation", 8)
	ui.add_child(_march_box)
	_blockers.append(_march_box)

	# bottom panel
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
	ui.add_child(_panel)
	_blockers.append(_panel)
	_panel_box = VBoxContainer.new()
	_panel_box.add_theme_constant_override("separation", 10)
	UiKit.scroll_into(_panel, _panel_box)

	# minimap, bottom left
	var mini := Minimap.new()
	mini.world = self
	mini.anchor_top = 1.0
	mini.anchor_bottom = 1.0
	mini.offset_left = 44   # room for its frame
	mini.offset_top = -Minimap.SIZE - 44
	ui.add_child(mini)
	ui.move_child(mini, _panel.get_index())   # open panels cover it
	_blockers.append(mini)

	_toast = Label.new()
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.offset_top = 184   # under the god's subtitle and the attack line
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 30)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	UiSkin.backed(_toast, 60.0, 14.0)
	ui.add_child(_toast)


func _nav_button(parent: Control, text: String, cb: Callable) -> void:
	var b := _button(parent, text, cb)
	b.custom_minimum_size = Vector2(290, 64)
	b.add_theme_font_size_override("font_size", 20)  # Cinzel runs wide
	b.add_theme_constant_override("icon_max_width", 46)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.set_meta("fit_w", 318.0)   # a long word (Polish, French) made the whole column wider, into the panels


func _refresh_hud() -> void:
	for r in Game.RES:
		_res_labels[r].text = UiKit.short(int(Game.resources[r]))
	_ichor_label.text = UiKit.short(Game.ichor)
	var gname := Game.god_name()
	var hero := Lang.f("%s: home", gname)
	if not Game.hero_home:
		hero = Lang.f("%s: recovering %s", [gname, WorldOverlay._clock(Game.hero_recover)]) if Game.hero_recover > 0.0 \
				else Lang.f("%s: marching", gname)
	_army_label.text = Lang.f("Day %d  %s  %s   |   Troops %d   |   %s   |   Marches %d/%d", [Game.day, Game.season_phase()["name"], Game.stage_name(), Game.army_size(), hero,
			Game.marches.size(), Game.march_slots()])
	if _panel.visible and _panel_site == "home":
		_update_training_line()
	_update_effects_line()
	MissionCard.refresh(_missions_btn)
	if _rites_btn:
		var k := Game.rites_ready() + Saga.ready(Game)
		_rites_btn.text = Lang.f("Daily Rites (%d)", k) if k > 0 else "Daily Rites"
		UiKit.fit_button(_rites_btn)
		_rites_btn.visible = Game.tut < 0
		if _panel.visible and _panel_site == "rites" and _rites_shown != _rites_key():
			_rites_panel()
	if _mail_btn:
		var km := Game.mail_unread()
		_mail_btn.text = Lang.f("Mail (%d)", km) if km > 0 else "Mail"
		UiKit.fit_button(_mail_btn)
		_mail_btn.visible = Game.tut < 0
	if _event_btn:
		var ke := Game.event_ready()
		_event_btn.text = Lang.f("Weekly event (%d)", ke) if ke > 0 else "Weekly event"
		UiKit.fit_button(_event_btn)
		_event_btn.visible = Game.tut < 0
		if _panel.visible and _panel_site == "event" and _event_shown != int(Game.event_points) * 10 + Game.event_claimed.size():
			_event_panel()


var _march_list_t := 0.0
var _march_buttons: Array[Button] = []
var _march_ids: Array[int] = []


func _update_march_list() -> void:
	_march_list_t -= get_process_delta_time()
	if _march_list_t > 0.0:
		return
	_march_list_t = 0.25
	var ids: Array[int] = []
	for m in Game.marches:
		ids.append(int(m["id"]))
	if ids != _march_ids:  # rebuild only when marches come or go (never under a finger mid-tap)
		for c in _march_box.get_children():
			c.queue_free()
		_march_buttons.clear()
		_march_ids = ids
		for id in ids:
			var b := Button.new()
			b.custom_minimum_size = Vector2(CHIP_W, 60)
			b.add_theme_font_size_override("font_size", 19)
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 34)
			b.clip_text = true   # the place on the first line, the time left on the second
			b.pressed.connect(func():
				var mm := Game.march_by_id(id)
				if not mm.is_empty():
					var p := Game.march_pos(mm)
					cam.look_at_point(Vector3(p.x, 0, p.y))
					_open_march(id))
			HoldCard.on(b, Details.march.bind(id))
			_march_box.add_child(b)
			_march_buttons.append(b)
	for i in Game.marches.size():
		var m: Dictionary = Game.marches[i]
		var s := gen.site(m["target"])
		var lines: Dictionary = MARCH_LINE.get(m["kind"], MARCH_LINE[""])
		var left := 0.0
		match m["phase"]:
			"out":
				left = (m["length"] - m["dist"]) / (Game.MARCH_SPEED * Game.march_speed(m))
			"work":
				left = m["work"]
			"back":
				left = m["dist"] / (Game.MARCH_SPEED * Game.march_speed(m))
		var label := Lang.f(lines.get(m["phase"], MARCH_LINE[""][m["phase"]]), [site_label(s), WorldOverlay._clock(left)])
		if i < _march_buttons.size():
			# a long place name (most languages): the sentence breaks between words onto a second line, the time
			# below it, at 19 or at least 17 px; the chip grows as tall as its lines
			var font := _march_buttons[i].get_theme_font("font")
			var fs := 19
			var text := _chip_wrap(label, font, fs)
			if text.count("\n") > label.count("\n") + 1:
				fs = 17
				text = _chip_wrap(label, font, fs)
			_march_buttons[i].text = text
			_march_buttons[i].add_theme_font_size_override("font_size", fs)
			_march_buttons[i].custom_minimum_size.y = maxf(60.0, (text.count("\n") + 1) * (fs + 6.0) + 14.0)
			_march_buttons[i].icon = Icons.res({"attack": "ui_attack", "gather": "ui_gather", "scout": "ui_scout"}.get(m["kind"], "ui_march"))
	_refresh_hud()


## A march chip's lines, each broken between words where it is wider than CHIP_ROOM at `fs` (a single word too long
## for a line is cut by the chip, never shrunk).
func _chip_wrap(label: String, font: Font, fs: int) -> String:
	var out: PackedStringArray = []
	for ln in label.split("\n"):
		var cur := ""
		for word in ln.split(" ", false):
			var tryl := word if cur == "" else cur + " " + word
			if cur != "" and font.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > CHIP_ROOM:
				out.append(cur)
				cur = word
			else:
				cur = tryl
		out.append(cur)
	return "\n".join(out)


## Something that cannot be done now: the reason, with the sound of a no.
func _refuse(t: String) -> void:
	SfxBus.play("error")
	_show_toast(t)


func _show_toast(t: String) -> void:
	_toast.text = Lang.t(t)
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_place_toast()
	var tw := create_tween()
	_toast_tween = tw
	tw.tween_interval(2.5)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.8)


## Where the god's subtitle goes while a panel or card reaches up under the top bar: the bar's right half, over the day
## and the troops (Sfx._place_sub).
func subtitle_bar() -> Rect2:
	if UiKit.open_top(_panel) > UiKit.SUBTITLE_FOOT:
		return Rect2()
	var x := _army_label.get_global_rect().position.x - 6.0
	return Rect2(x, 2.0, _panel.get_viewport_rect().size.x - x - 8.0, 60.0)


## Is a panel, a card or a modal open (the toast then goes to the lane at the foot of the left column)?
func _toast_open() -> bool:
	var open := _panel.visible
	if _modal_parent:
		for c in _modal_parent.get_children():
			open = open or (c is Control and c.visible)
	return open


var _toast_room := 0.0     # how wide the lane was then: a wider panel or card since, and it is put there again
var _toast_lane := false   # where the toast on screen was put: in the lane (a panel was open) or free


func _place_toast() -> void:
	# one place (UiKit.place_toast): under the subtitle and the attack line with nothing open; with a panel or a card
	# open, the lane at the foot of the left column, between the marches and the minimap
	var y := 184.0
	var sub = get_node_or_null("/root/Sfx").get("_sub") if get_node_or_null("/root/Sfx") else null
	if sub is Control and sub.visible:
		y = maxf(y, sub.get_global_rect().end.y + 8.0)
	if _guide and _guide.get("_panel") is Control and _guide._panel.is_visible_in_tree():
		y = maxf(y, _guide._panel.get_global_rect().end.y + 8.0)
	var open := _toast_open()
	_toast_lane = open
	var ceil_y := _march_box.get_global_rect().end.y if _march_box.get_child_count() > 0 else _march_box.position.y
	var floor_y := ceil_y + 400.0
	for c in _blockers:
		if is_instance_valid(c) and c is Minimap:   # (the list keeps closed cards too)
			floor_y = c.get_global_rect().position.y
	_toast_room = UiKit.lane_free(_panel)
	UiKit.place_toast(_toast, open, y, SIDE, ceil_y, floor_y, _toast_room)


# ------------------------------------------------------------------------------------------------------ menus

var _modal_parent: Control
var _listen_t := 1.0


## A modal card over the map (UiKit.modal); its backdrop keeps taps off the map while it is open.
func _modal(title: String, width: int = 860, head: String = "") -> VBoxContainer:
	if _modal_parent == null:
		_modal_parent = Control.new()
		_modal_parent.set_anchors_preset(Control.PRESET_FULL_RECT)
		_modal_parent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast.get_parent().add_child(_modal_parent)
	var box := UiKit.modal(_modal_parent, title, width, head)
	for i in range(_blockers.size() - 1, -1, -1):   # closed cards leave the list
		if not is_instance_valid(_blockers[i]):
			_blockers.remove_at(i)
	_blockers.append(box.get_meta("backdrop"))
	return box


func _modal_text(box: VBoxContainer, t: String, size: int = 27) -> void:
	var l := UiKit.label(box, t, size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:  # Android back: the menu (or close the open card / panel)
		if UiKit.back_closes_card(get_tree()):   # the top card first
			return
		if _panel.visible:
			_close_panel()
		else:
			_open_menu()


func _open_menu() -> void:
	var box := _modal("Menu", 620)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	box.add_child(col)
	UiKit.button(col, "Resume", func(): UiKit.close_modal(box), 560)
	UiKit.button(col, "Settings", func():
		UiKit.close_modal(box)
		_blockers.append(UiKit.settings_modal(_modal_parent).get_meta("backdrop")), 560)
	UiKit.button(col, "Save", func():
		Game.save_game()
		UiKit.close_modal(box)
		SfxBus.play("research")
		_show_toast("Realm saved."), 560)
	UiKit.button(col, "Save and exit", func():
		Game.save_game()
		Notify.deliver(Game)
		Game.playing = false
		get_tree().change_scene_to_file("res://scenes/ui/Title.tscn"), 560)
	if not OS.has_feature("editor"):   # test screens are for the workshop, not for players
		return
	var dev := HBoxContainer.new()
	dev.alignment = BoxContainer.ALIGNMENT_CENTER
	dev.add_theme_constant_override("separation", 14)
	box.add_child(dev)
	_button(dev, "Battle test", func(): get_tree().change_scene_to_file(BATTLE))
	_button(dev, "Showcase", func(): get_tree().change_scene_to_file(SHOWCASE))


func _away_panel(r: Dictionary) -> void:
	var secs := int(r.get("secs", 0))
	var h := secs / 3600
	var away := (Lang.f("%d h %d min", [h, (secs % 3600) / 60])) if h > 0 else (Lang.f("%d min", (secs / 60)))
	var box := _modal("Welcome back", 900, "city")
	_modal_text(box, Lang.f("You were away %s (your realm then slept; time away counts up to 3 days)." if secs >= Game.MAX_AWAY - 1 else "You were away %s.", away))
	var lines := PackedStringArray()
	var res: Dictionary = r.get("resources", {})
	if not res.is_empty():
		lines.append(Lang.f("Brought home: %s", _loot_text(res)))
	var tr: Dictionary = r.get("troops", {})
	if not tr.is_empty():
		lines.append(Lang.f("Troops trained or back home: %s", _units_text(tr)))
	var wt: Dictionary = r.get("waiting", {})
	if not wt.is_empty():
		lines.append(Lang.f("Waiting in your city: %s (Enter city to collect)", _loot_text(wt)))
	if lines.is_empty():
		lines.append(Lang.t("Your realm kept watch. Nothing new."))
	_modal_text(box, "\n".join(lines), 26)
	var c := CenterContainer.new()
	box.add_child(c)
	UiKit.button(c, "Continue", func(): UiKit.close_modal(box), 320, 80)


# ------------------------------------------------------------------------------------------- divine powers

var _targeting := ""            # power waiting for a tap on its target
var _effects_label: Label


func _powers_panel() -> void:
	_clear_panel()
	_panel_site = "powers"
	selected_march = -1
	var dm: String = Game.domain
	_title("Divine powers", "powers")
	for id in Divine.ORDER[dm]:
		var p: Dictionary = Divine.POWERS[id]
		var row := _row(16)
		HoldCard.on(row, Details.power.bind(id))
		var ic := TextureRect.new()
		ic.texture = Icons.power(id)
		ic.custom_minimum_size = Vector2(88, 88)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(ic)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var st := Game.power_state(id)
		var head := Label.new()
		var dur := Game.power_secs(id)
		var rk := Game.power_rank(id)
		head.text = Lang.t(p["name"]) + ("  " + Lang.f("(rank %d)", rk) if rk > 1 else "") + "   " + \
				Lang.f("lasts %s, recharges %s" if dur > 0.0 else "recharges %2$s", [WorldOverlay._clock(dur), WorldOverlay._clock(Game.power_recharge(id))])
		head.add_theme_font_size_override("font_size", 28 if _w >= 1080.0 else 24)
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.add_theme_color_override("font_color", UnitDefs.DOMAINS[dm]["col"].lightened(0.25) if st != "locked" \
				else Color(0.6, 0.6, 0.6))
		col.add_child(head)
		var tx := Label.new()
		tx.text = Divine.power_text(id, Game.pw(id)) + ("  " + Lang.t("(Target: a Hollow site.)") if p["target"] == "hollow" else \
				("  " + Lang.t("(Target: a resource field.)") if p["target"] == "node" else ""))
		tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tx.add_theme_font_size_override("font_size", 23)
		col.add_child(tx)
		var b := _button(row, "Cast", func(): _cast(id))
		b.custom_minimum_size = Vector2(250, 76)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 23)
		match st:
			"locked":
				b.text = UnitDefs.STAGES[int(p["stage"])]
				b.disabled = true
			"wounded":
				b.text = "Wounded"
				b.disabled = true
			"wait":
				b.text = WorldOverlay._clock(Game.power_wait(id))
				b.disabled = true
			_:
				if Game.has_effect(id) and Divine.duration_secs(id) > 0.0 and p["target"] == "":
					b.text = "Active"
		# power ranks 2-5 (after Ascendant): +10% effect and -10% recharge each, bought with Faith
		if Game.stage() >= 4 and rk < 5:
			var rr := HBoxContainer.new()
			col.add_child(rr)
			var why := Game.rank_block(id)
			var rb := _button(rr, Lang.f("Rank %d: %s Faith  (+10%% effect, -10%% recharge)", [rk + 1,
					Lang.f("%d,000", Game.RANK_COST[rk + 1] / 1000)]), func():
				var w := Game.buy_rank(id)
				if w == "":
					SfxBus.play("stage_up")
					_show_toast(Lang.f("%s rises to rank %d.", [p["name"], Game.power_rank(id)]))
				else:
					_refuse(w)
				_powers_panel())
			rb.add_theme_font_size_override("font_size", 21)
			var rw := minf(640.0, _w - 88.0 - 250.0 - 40.0)
			rb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # two lines where one is too long
			rb.custom_minimum_size.x = rw
			UiKit.wrap_text(rb, rw)
			rb.disabled = why != ""
	_aspect_rows()
	_panel.visible = true


func _cast(id: String) -> void:
	var p: Dictionary = Divine.POWERS[id]
	if p["target"] == "":
		var why := Game.cast_power(id)
		if why != "":
			_refuse(why)
			return
		_power_fx(id, site_nodes["home"].global_position)
		_show_toast(Lang.f("%s!", p["name"]))
		_powers_panel()
		return
	_targeting = id
	_close_panel()
	SfxBus.play("select")
	_show_toast(Lang.f("%s: tap a place the Hollow hold." if p["target"] == "hollow" else "%s: tap a resource field.", p["name"]))


func _cast_on(s: Dictionary) -> void:
	var id := _targeting
	_targeting = ""
	var p: Dictionary = Divine.POWERS[id]
	var ok := not s.is_empty()
	if ok and p["target"] == "hollow":
		ok = s["kind"] in Divine.HOLLOW_KINDS and Game.site_state(s["id"])["alive"] \
				and not Game.held(s["id"])
	elif ok and p["target"] == "node":
		ok = s["kind"] == "node"
	if not ok:
		_refuse(Lang.f("%s needs a Hollow site. Cast again from Divine powers." if p["target"] == "hollow" else \
				"%s needs a resource field. Cast again from Divine powers.", p["name"]))
		return
	var area: Array = [s["id"]]
	if p.has("area"):
		var tiles: float = p["area"]
		if id == "cataclysm" and Game.has_aspect("suneater"):
			tiles = 3.0
		elif id == "tidalsurge" and Game.has_aspect("deepcrown"):
			tiles = 2.5
		for o in gen.sites:
			if o["id"] != s["id"] and o["kind"] in Divine.HOLLOW_KINDS \
					and o["pos"].distance_to(s["pos"]) <= tiles * Divine.TILE + float(o["r"]):
				area.append(o["id"])
	var why := Game.cast_power(id, s, area)
	if why != "":
		_refuse(why)
		return
	for sid in area:
		if site_nodes.has(sid):
			_power_fx(id, site_nodes[sid].global_position)
	cam.look_at_point(Vector3(s["pos"].x, 0, s["pos"].y))
	_show_toast(Lang.f("%s on %s!" if area.size() < 2 else "%s on %s and %d more!", [p["name"], site_label(s), area.size() - 1]))


func _power_fx(id: String, at: Vector3) -> void:
	SfxBus.god(Game.domain, "power")
	var col: Color = UnitDefs.DOMAINS[Divine.POWERS[id]["domain"]]["col"]
	SkillFX.burst(self, at + Vector3.UP * 2.0, col, 3.0)
	# the god's own circle turns on the ground under it
	var big: float = 12.5 if Divine.POWERS[id]["target"] != "" else 14.0   # just clear of a lair, or of your walls
	SkillFX.ring(self, at, col, big, 2.4, SkillFX.circle_of(Divine.POWERS[id]["domain"])).global_position.y = at.y + 0.5
	if id in ["cataclysm", "meteorbrand", "judgment"]:
		ImpactFX.spawn(self, at + Vector3.UP * 0.5, "fire" if id != "judgment" else "hit", 3.5)
	SfxBus.play("power_" + id)   # each power has its own sound (GDD Audio)


## Active power effects under the top bar ("Warfire 4:12  ·  Stormroad 1:03").
func _update_effects_line() -> void:
	if _effects_label == null:
		_effects_label = Label.new()
		_effects_label.position = Vector2(20, 64)
		_effects_label.add_theme_font_size_override("font_size", 24)
		_effects_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
		_effects_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_effects_label.add_theme_constant_override("outline_size", 6)
		_effects_label.mouse_filter = Control.MOUSE_FILTER_STOP
		HoldCard.on(_effects_label, Details.effects)
		_blockers.append(_effects_label)
		_toast.get_parent().add_child(_effects_label)
		_toast.get_parent().move_child(_effects_label, _panel.get_index())   # under an open panel: it lay on its title
	var parts := PackedStringArray()
	var seen := {}
	for e in Game.effects:
		if seen.has(e["id"]) or not Divine.POWERS.has(e["id"]):
			continue
		seen[e["id"]] = true
		parts.append(Lang.f("%s %s", [Divine.POWERS[e["id"]]["name"], WorldOverlay.clock_nb(Game.effect_left(e["id"]))]))
	if Game.is_wounded():
		parts.append(Lang.f("Your god is Wounded %s", WorldOverlay.clock_nb(Game.god_wounded - Game.clock)))
	if Game.veil_marches > 0:
		parts.append(Lang.f("Veilstep: %d [march|marches]", Game.veil_marches))
	_effects_label.text = "  \u00b7  ".join(parts)


## Asks before a Rite of Rebirth swaps the pick of stage `st` for `to`.
func _rebirth_modal(st: int, to: String, then: Callable) -> void:
	if Game.rebirths <= 0:
		_refuse("The pick holds: the Rite of Rebirth is used for this Age.")
		return
	var box := _modal("Rite of Rebirth", 860, "gods")
	_modal_text(box, Lang.f("Change your %s pick to %s? You have %d [Rite|Rites] of Rebirth this Age. The new pick holds.", [
			UnitDefs.STAGES[st], to, Game.rebirths]))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	UiKit.button(row, "Change", func():
		UiKit.close_modal(box)
		if Game.rebirth(st):
			SfxBus.play("stage_up")
			if st == 2:
				SfxBus.god(Game.domain, "aspect")
			else:
				SfxBus.god(Game.domain, "aspect", Divine.aspect(Game.domain, st, int(Game.aspects[st]))["id"])
		then.call(), 300, 76)
	UiKit.button(row, "Keep it", func(): UiKit.close_modal(box), 300, 76)


## Aspect picks for the god panel: one row per stage after Seed (the Awakened row is the body above).
func _aspect_rows() -> void:
	_text(Lang.t("Aspects: pick one of two at each stage (Awakened: the body, in God & champion).") + " " +
			(Lang.f("Rite of Rebirth: %d left to swap a pick.", Game.rebirths) if Game.rebirths > 0 else Lang.t("The Rite of Rebirth is used.")))
	for st in [1, 3, 4]:
		var row := _row(10)
		var l := Label.new()
		l.text = UnitDefs.STAGES[st]
		l.custom_minimum_size = Vector2(150, 0)
		l.add_theme_font_size_override("font_size", 24)
		row.add_child(l)
		for pick in 2:
			var a: Dictionary = Divine.aspect(Game.domain, st, pick)
			var b := _button(row, Lang.f("%s: %s", [a["name"], a["text"]]) if Game.stage() >= st else a["name"], func():
				if Game.aspects.has(st):
					_rebirth_modal(st, a["name"], _powers_panel)
					return
				if Game.pick_aspect(st, pick):
					SfxBus.play("stage_up")
					SfxBus.god(Game.domain, "aspect", a["id"])
					_show_toast(Lang.f("%s chosen.", a["name"]))
				_powers_panel())
			b.custom_minimum_size = Vector2(0, 70)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 22 if _w >= 1080.0 else 19)
			HoldCard.on(b, Details.aspect.bind(st, pick))
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			UiKit.wrap_text(b, (_w - 150.0 - 20.0) * 0.5)
			var picked: bool = Game.aspects.has(st) and int(Game.aspects[st]) == pick
			b.disabled = Game.stage() < st or picked or (Game.aspects.has(st) and Game.rebirths <= 0)
			if picked:
				b.add_theme_color_override("font_disabled_color", Color(1.0, 0.85, 0.4))
				b.add_theme_stylebox_override("disabled", UiSkin.plate("tab", 20.0, 10.0))
			elif Game.aspects.has(st):
				b.modulate = Color(0.75, 0.75, 0.75)
			elif not b.disabled:
				b.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))


func _city_output_ready() -> bool:
	for id in Game.buildings:
		if Buildings.storage(id, Game.level(id)) > 0.0 and Game.ready_output(id) >= Buildings.storage(id, Game.level(id)) * 0.25:
			return true
	return false
