class_name SagaLook
extends Node3D
## The Saga's events on the world map (technical artist, 18 Dec 2026). Reads Game.saga twice a second and rebuilds
## only what changed; nothing here touches the rules.
##   a collapsed Pass        the fortress sunk and tilted, its gatehouse fallen across the road, a rubble mound, dust
##   a siege on your place   a ring and banners in the alliance's colour, campfires, a war camp, a smoke column
##   the wandering Behemoth  the beast on the lair, a violet ring and beam
##   a Hollow wave           violet mist and a ring over every living lair of the sector
##   a caravan               three wagons rolling on the field's road, a ring (the alliance's colour, or pale gold to save)
##   deep vaults             a stone-framed open stair with cyan light at every ruin whose vault is open today
##   shrine blessings        a beam in the blessing's colour over each shrine
##   the Godwell Crown       a gold crown of light over the Heart (the alliance's colour if they wear it)
##   the late war            a darker, warmer sky and light while an alliance is at war, back in truce
## Draws: each mark is 1-4 calls, all culled off screen; Low drops the mist, dust and the smoke's second layer.

## The alliances' colours, after their letters: Covenant iron-rust, the Drowned Moon's grey-violet wax, the Thornbound green.
const ALLY_COL := [Color(0.72, 0.2, 0.08), Color(0.62, 0.58, 0.86), Color(0.3, 0.6, 0.16)]
const BLESS_COL := {"Blessing of Plenty": Color(0.95, 0.85, 0.3), "Blessing of the Forge": Color(1.0, 0.42, 0.12),
		"Blessing of the Hearth": Color(1.0, 0.62, 0.42), "Blessing of Stone": Color(0.62, 0.72, 0.9),
		"Blessing of Roads": Color(0.95, 0.95, 0.85), "Blessing of the Hunt": Color(0.4, 0.95, 0.6)}
const VIOLET := Color(0.62, 0.3, 0.95)
const GOLD := Color(1.0, 0.72, 0.25)
const BEAM := preload("res://shaders/saga_beam.gdshader")
const RING := preload("res://shaders/saga_ring.gdshader")

var world: Node3D
var _env: Environment
var _sun: DirectionalLight3D
var _calm := {}            # the environment's values before the war
var _war := 0.0            # 0 peace .. 1 war (eased)
var _t := 0.0
var _keys := {}            # mark -> what it was built from
var _marks := {}           # mark -> Node3D
var _wagons: Array = []    # [node, path, phase]
var _trees := PackedVector2Array()   # the world map's trees (x, z), read once for siege camps


func setup(w: Node3D) -> void:
	world = w
	for c in w.get_children():
		if c is WorldEnvironment:
			_env = (c as WorldEnvironment).environment
		elif c is DirectionalLight3D and _sun == null:
			_sun = c
	if _env and _sun:
		_calm = {"bg": _env.background_color, "fog": _env.fog_light_color, "dens": _env.fog_density,
				"amb": _env.ambient_light_color, "sun": _sun.light_color, "energy": _sun.light_energy,
				"sat": _env.adjustment_saturation}
	for s in w.gen.sites:
		if s["kind"] == "pass" and Saga.collapsed(s["id"]):
			_collapse(s)
	_update()


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_update()
	var want := 1.0 if Saga.at_war(Game) else 0.0
	if not is_equal_approx(_war, want):
		_war = move_toward(_war, want, delta / 3.0)
		_mood(_war)
	for wg in _wagons:
		if not is_instance_valid(wg[0]) or not (wg[0] as Node3D).is_visible_in_tree():
			continue
		wg[2] += delta * 0.045
		_place_wagon(wg[0], wg[1], pingpong(wg[2], 1.0))
		if fposmod(wg[2], 2.0) > 1.0:   # on the way back
			(wg[0] as Node3D).rotation.y += PI


# ------------------------------------------------------------------------------------------------ state -> marks

func _update() -> void:
	if Game.saga.is_empty():
		return
	var s: Dictionary = Game.saga
	var now := int(Game.clock)
	var sg: Dictionary = s["siege"]
	_mark("siege", "%s|%d" % [sg["site"], int(sg["r"])] if not sg.is_empty() and now < int(sg["ends"]) and Game.held(sg["site"]) else "",
			func(k): return _siege(String(sg["site"]), int(sg["r"])))
	var wd: Dictionary = s["wander"]
	_mark("wander", "%s|%s" % [wd["site"], wd["boss"]] if not wd.is_empty() and now < int(wd["until"]) else "",
			func(k): return _wander(String(wd["site"]), String(wd["boss"])))
	var wv: Dictionary = s["wave"]
	var wk := ""
	if not wv.is_empty() and now < int(wv["until"]):
		wk = str(int(wv["sector"]))
		for id in Saga.map:   # a cleared lair loses its mist
			if Saga.map[id]["kind"] == "lair" and Saga.sector_of(Saga.map[id]["pos"]) == int(wv["sector"]) and Game.site_state(id)["alive"]:
				wk += "|" + String(id)
	_mark("wave", wk, func(k): return _wave(k))
	var cv: Dictionary = s["caravan"]
	_mark("caravan", "%s|%s|%s" % [cv["site"], cv.get("raid", true), cv.get("who", "")] if not cv.is_empty() and now < int(cv["until"]) else "",
			func(k): return _caravan(String(cv["site"]), bool(cv.get("raid", true)), String(cv.get("who", ""))))
	var vk := ""
	if Saga.open(Game) and int(Game.day) >= Saga.MAP_FROM:
		for site in world.gen.sites:
			if site["kind"] == "ruin" and Game.site_state(site["id"])["alive"] and Saga.vault_open(Game, site["id"]):
				vk += String(site["id"]) + "|"
	_mark("vault", vk, func(k): return _vaults(k))
	var bk := String(Game.age) if Saga.open(Game) else ""
	_mark("bless", bk, func(k): return _blessings())
	_mark("crown", String(s.get("crown", "")), func(k): return _crown(k))


func _mark(id: String, key: String, make: Callable) -> void:
	if _keys.get(id, "") == key:
		return
	_keys[id] = key
	if _marks.has(id) and is_instance_valid(_marks[id]):
		(_marks[id] as Node).queue_free()
	_marks.erase(id)
	if id == "caravan":
		_wagons.clear()
	if key == "":
		return
	var n: Node3D = make.call(key)
	if n:
		n.name = "Saga_" + id
		add_child(n)
		_marks[id] = n


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, world.gen.height_at(p.x, p.y), p.y)


func _site_pos(id: String) -> Vector3:
	var st: Dictionary = world.gen.site(id)
	if st.is_empty():
		return Vector3.ZERO
	if st["kind"] == "heart":
		return Vector3(0, WorldGen.HEART_H, 0)
	return _ground(st["pos"])


# ------------------------------------------------------------------------------------------------ pieces

## A ring painted on the ground (radius r), visible from far. With `gen` it lies on the terrain (a disc whose
## points follow the ground) instead of a flat plane that hills and rock cut through; `origin` is where the parent
## will stand in the world.
static func ring(parent: Node3D, at: Vector3, r: float, col: Color, strength: float = 1.0, gen: WorldGen = null,
		origin := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if gen != null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_disc(st, at, r, Color.WHITE, gen, origin)
		mi.mesh = st.commit()
	else:
		var pm := PlaneMesh.new()
		pm.size = Vector2(r * 2.0, r * 2.0)
		mi.mesh = pm
		mi.position = at + Vector3(0, 0.35, 0)
	var m := ShaderMaterial.new()
	m.shader = RING
	m.set_shader_parameter("colour", col)
	m.set_shader_parameter("strength", strength)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## The fractions of the radius where a draped ring has its circles of points: dense where the band is.
const DISC_RINGS := [0.0, 0.3, 0.55, 0.72, 0.8, 0.86, 0.92, 0.97, 1.0]
const DRAPE := 0.3   # metres over the ground


## A ring's disc lying on the terrain: points every ~1.4 m round (the terrain's grid is 1.6 m), each DRAPE over the
## ground at its spot, UVs as the flat plane's, so saga_ring.gdshader draws the same band.
static func _disc(st: SurfaceTool, at: Vector3, r: float, col: Color, gen: WorldGen, origin: Vector3) -> void:
	var seg := clampi(int(TAU * r / 1.4), 32, 96)
	var pts := []
	for ri in DISC_RINGS.size():
		var row := []
		var f: float = DISC_RINGS[ri]
		for k in (1 if ri == 0 else seg):
			var a := TAU * k / seg
			var o := Vector2(cos(a), sin(a)) * f * r
			var w := Vector3(origin.x + at.x + o.x, 0, origin.z + at.z + o.y)
			var y := gen.height_at(w.x, w.z) - origin.y + DRAPE
			row.append([Vector3(at.x + o.x, y, at.z + o.y), Vector2(0.5 + 0.5 * o.x / r, 0.5 + 0.5 * o.y / r)])
		pts.append(row)
	var tris := []
	for k in seg:   # the middle fan
		var n := (k + 1) % seg
		tris.append_array([pts[0][0], pts[1][k], pts[1][n]])
	for ri in range(1, pts.size() - 1):
		for k in seg:
			var n := (k + 1) % seg
			tris.append_array([pts[ri][k], pts[ri + 1][k], pts[ri + 1][n], pts[ri][k], pts[ri + 1][n], pts[ri][n]])
	for v in tris:
		st.set_color(col)
		st.set_uv(v[1])
		st.set_normal(Vector3.UP)
		st.add_vertex(v[0])


## A soft column of light (additive, brightest at its foot), h metres tall.
static func beam(parent: Node3D, at: Vector3, r: float, h: float, col: Color, strength: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r * 1.25
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 12
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	var m := ShaderMaterial.new()
	m.shader = BEAM
	m.set_shader_parameter("colour", col)
	m.set_shader_parameter("strength", strength)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at + Vector3(0, h * 0.5, 0)
	parent.add_child(mi)
	return mi


## Many rings and beams in one draw each: rings [[at, r, col, strength]], beams [[at, r, h, col, strength]] (the
## colour and strength ride in the vertex colour, strength / 2 in alpha).
## With `gen` the rings lie on the terrain (see ring); `origin` is where the parent stands in the world.
static func glow(parent: Node3D, rings: Array, beams: Array, gen: WorldGen = null, origin := Vector3.ZERO) -> void:
	if not rings.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for g in rings:
			var at: Vector3 = g[0] + Vector3(0, 0.35, 0)
			var r: float = g[1]
			var c := Color(g[2], float(g[3]) * 0.5)
			if gen != null:
				_disc(st, g[0], r, c, gen, origin)
				continue
			var q := [Vector3(-r, 0, -r), Vector3(r, 0, -r), Vector3(r, 0, r), Vector3(-r, 0, r)]
			var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(c)
				st.set_uv(uv[k])
				st.set_normal(Vector3.UP)
				st.add_vertex(at + q[k])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := ShaderMaterial.new()
		m.shader = RING
		m.set_shader_parameter("colour", Color.WHITE)
		m.set_shader_parameter("strength", 2.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
	if not beams.is_empty():
		var st2 := SurfaceTool.new()
		st2.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SEG := 12
		for b in beams:
			var at2: Vector3 = b[0]
			var r2: float = b[1]
			var h: float = b[2]
			var c2 := Color(b[3], float(b[4]) * 0.5)
			for i in SEG:
				var a0 := TAU * i / SEG
				var a1 := TAU * (i + 1) / SEG
				var n0 := Vector3(cos(a0), 0, sin(a0))
				var n1 := Vector3(cos(a1), 0, sin(a1))
				var v := [[at2 + n0 * r2, n0, Vector2(float(i) / SEG, 1)], [at2 + n1 * r2, n1, Vector2(float(i + 1) / SEG, 1)],
						[at2 + n1 * r2 * 1.25 + Vector3(0, h, 0), n1, Vector2(float(i + 1) / SEG, 0)],
						[at2 + n0 * r2 * 1.25 + Vector3(0, h, 0), n0, Vector2(float(i) / SEG, 0)]]
				for k in [0, 1, 2, 0, 2, 3]:
					st2.set_color(c2)
					st2.set_uv(v[k][2])
					st2.set_normal(v[k][1])
					st2.add_vertex(v[k][0])
		var mi2 := MeshInstance3D.new()
		mi2.mesh = st2.commit()
		var m2 := ShaderMaterial.new()
		m2.shader = BEAM
		m2.set_shader_parameter("colour", Color.WHITE)
		m2.set_shader_parameter("strength", 2.0)
		mi2.material_override = m2
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi2)


## A tall column of dark smoke (a burning place), seen from across the island.
static func column(parent: Node3D, at: Vector3, s: float = 1.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "SmokeColumn"
	p.amount = 18 if Life.high() else 9
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.randomness = 0.3
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 1.2 * s
	pm.direction = Vector3(0.1, 1, 0)
	pm.spread = 6.0
	pm.initial_velocity_min = 2.2 * s
	pm.initial_velocity_max = 3.0 * s
	pm.gravity = Vector3(0.45, 0.05, 0.15) * s
	pm.scale_min = 1.6 * s
	pm.scale_max = 2.4 * s
	pm.scale_curve = Life._grow(0.6, 3.2)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.color_ramp = Life._ramp(PackedColorArray([Color(0.2, 0.17, 0.15, 0.0), Color(0.22, 0.19, 0.17, 0.75),
			Color(0.42, 0.4, 0.4, 0.35), Color(0.55, 0.54, 0.54, 0.0)]), PackedFloat32Array([0.0, 0.1, 0.55, 1.0]))
	p.process_material = pm
	p.draw_pass_1 = Life._particle_quad(2.2)
	p.visibility_aabb = AABB(Vector3(-12, -2, -12) * s, Vector3(30, 45, 24) * s)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	parent.add_child(p)
	return p


## Slow drifting mist (the Hollow's breath over a lair, the dust of a collapse): `col`, over a box of `size`.
static func mist(parent: Node3D, at: Vector3, size: Vector3, col: Color, n: int = 10) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Mist"
	p.amount = n
	p.lifetime = 6.0
	p.preprocess = 6.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = size * 0.5
	pm.direction = Vector3(1, 0.3, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.6
	pm.gravity = Vector3(0, 0.05, 0)
	pm.scale_min = 2.5
	pm.scale_max = 4.0
	pm.scale_curve = Life._grow(0.7, 1.4)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.color_ramp = Life._ramp(PackedColorArray([Color(col, 0.0), Color(col, col.a), Color(col, 0.0)]),
			PackedFloat32Array([0.0, 0.4, 1.0]))
	p.process_material = pm
	p.draw_pass_1 = Life._particle_quad(3.0, false, "mist")
	p.visibility_aabb = AABB(-size - Vector3(4, 2, 4), size * 2.0 + Vector3(8, 8, 8))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	parent.add_child(p)
	return p


static func fire(parent: Node3D, at: Vector3, size: float = 0.35) -> FireCrown:
	var f := FireCrown.new()
	f.flame_size = size
	f.flame_count = 16
	f.emit_radius = 0.25
	f.with_light = false
	f.position = at
	f.visibility_range_end = MapProps.SMOKE_FAR
	parent.add_child(f)
	return f


## Rubble: n merged stones (one draw) in a mound of radius r round `at` (local), scattered along +-x by `spread`.
static func rubble(parent: Node3D, at: Vector3, r: float, n: int, spread: float, rng: RandomNumberGenerator,
		tint: Color = Color(0.85, 0.82, 0.78)) -> void:
	MapProps._begin()
	var stone := MapProps.tmat("T_StoneWall", 2.5, tint)
	var rock := MapProps.tmat("T_Rock", 3.0, tint * 0.9)
	for i in n:
		var x := rng.randf_range(-spread, spread)
		var hump := 1.0 - absf(x) / maxf(spread, 0.1) * 0.6
		var p := at + Vector3(x, 0, rng.randf_range(-r, r))
		var sz := rng.randf_range(0.5, 1.4) * hump * (r / 2.5)
		if i % 3 == 0:   # dressed blocks of the fallen wall
			MapProps._box(parent, Vector3(sz * 1.6, sz * 0.8, sz), stone, p + Vector3(0, sz * 0.25, 0), rng.randf() * TAU,
					Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)))
		else:
			MapProps._rock(parent, rock, p + Vector3(0, sz * 0.15, 0), rng.randf() * TAU, Vector3(sz, sz * 0.7, sz * 1.1),
					Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)))
	MapProps._finish(parent)


# ------------------------------------------------------------------------------------------------ the marks

## A collapsed Pass: the fortress sunk and leaning, the gatehouse fallen across the road, rocks wall to wall, dust.
func _collapse(s: Dictionary) -> void:
	var n: Node3D = world.site_nodes.get(s["id"])
	if n == null or n.has_node("Collapse"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(s["id"])
	for c in n.get_children():
		if c.name == "hollow":
			for q in c.get_children():
				q.queue_free()   # nobody holds a heap of rocks
		elif c is Node3D:
			var m := c as Node3D
			m.position.y -= 3.4
			m.rotation = Vector3(0.09, m.rotation.y, -0.11)
			m.scale = Vector3(1.0, 0.52, 1.0)
	var k := Node3D.new()
	k.name = "Collapse"
	n.add_child(k)
	# the towers' drums and slate roofs fallen across the road, a mound of the wall from side to side
	MapProps._begin()
	var stone := MapProps.tmat("T_StoneWall", 2.5, Color(0.62, 0.62, 0.64))
	var slate := MapProps.tmat("T_RoofTiles", 1.5, Color(0.42, 0.46, 0.55))
	for i in 3:
		var x := -4.5 + i * 4.2 + rng.randf_range(-0.6, 0.6)
		MapProps._cyl(k, 1.35, 1.35, rng.randf_range(2.6, 3.6), stone, Vector3(x, 0.9, 3.2 + rng.randf_range(-1.0, 1.2)), 10,
				Vector2(PI * 0.5 + rng.randf_range(-0.2, 0.2), 0), rng.randf_range(-0.6, 0.6))
	for i in 2:
		MapProps._cyl(k, 0.0, 1.8, 2.4, slate, Vector3(-3.0 + i * 6.5, 0.9, 5.6 - i * 0.8), 4,
				Vector2(rng.randf_range(1.0, 1.6), rng.randf_range(-0.4, 0.4)), rng.randf() * TAU)
	MapProps._finish(k)
	rubble(k, Vector3(0, 0.0, 1.6), 3.6, 46, 8.0, rng, Color(0.66, 0.66, 0.68))
	rubble(k, Vector3(0, -0.2, -3.6), 2.2, 18, 6.0, rng, Color(0.6, 0.6, 0.62))
	if Life.high():
		mist(k, Vector3(0, 2.2, 1.6), Vector3(13, 2, 7), Color(0.78, 0.74, 0.68, 0.4), 8).visibility_range_end = MapProps.SMOKE_FAR
	glow(k, [[Vector3(0, -0.2, 1.4), 10.0, Color(0.22, 0.2, 0.2), 1.6]], [])


func _siege(id: String, r: int) -> Node3D:
	var root := Node3D.new()
	var c := _site_pos(id)
	var col: Color = ALLY_COL[clampi(r, 0, 2)]
	var big := id == "heart" or id.begins_with("gate")
	var rad := 15.0 if big else 11.5
	root.position = c
	ring(root, Vector3.ZERO, rad + 2.0, col, 1.2, world.gen, c)
	# banners on stakes all round, in the alliance's colour (two draws for all)
	MapProps._begin()
	for i in 10:
		var a := TAU * i / 10.0 + 0.15
		var p := Vector2(c.x, c.z) + Vector2(cos(a), sin(a)) * rad
		var g := _ground(p) - c
		if id == "heart":
			g.y = world.gen.height_at(p.x, p.y) - c.y
		MapProps._banner(root, g, col, 3.4)
	MapProps._finish(root)
	# their camp outside on the flattest ground near (camp_spot), campfires between the camp and the walls
	if _trees.is_empty():
		_trees = trees_of(world)
	var cp := camp_spot(world.gen, id, rad, _trees)
	var c2 := Vector2(c.x, c.z)
	var ca := (cp - c2).normalized()
	var camp := MapProps.camp(2, hash(id))
	camp.position = Vector3(cp.x, seat(world.gen, cp, CAMP_R), cp.y) - c
	camp.basis = lean(world.gen, cp, CAMP_R) * Basis(Vector3.UP, atan2(-ca.x, -ca.y))   # its gate toward the place it besieges
	root.add_child(camp)
	MapProps._far_cull(camp, 200.0)
	for i in 3:
		var a2 := atan2(ca.y, ca.x) + (i - 1) * 0.55
		var fp := c2 + Vector2(cos(a2), sin(a2)) * (rad - 2.0)
		fire(root, _ground(fp) - c + Vector3(0, 0.3, 0))
	column(root, Vector3(0, 4.0 if not big else 10.0, 0), 1.4 if big else 1.1)
	return root


## The war camp's footprint (MapProps.camp at scale 1: palisade and tents), metres from its middle.
const CAMP_R := 6.5


## How much the ground rises and falls under a round footprint of radius r at p (highest minus lowest of 17 points).
static func rise(gen: WorldGen, p: Vector2, r: float) -> float:
	var lo := gen.height_at(p.x, p.y)
	var hi := lo
	for f in [0.5, 1.0]:
		for k in 8:
			var q: Vector2 = p + Vector2.from_angle(TAU * k / 8.0) * r * float(f)
			var h := gen.height_at(q.x, q.y)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return hi - lo


## The height to set a footprint at so no edge floats: between its lowest point and its middle.
static func seat(gen: WorldGen, p: Vector2, r: float) -> float:
	var lo := gen.height_at(p.x, p.y)
	var sum := lo
	for k in 8:
		var q := p + Vector2.from_angle(TAU * k / 8.0) * r
		var h := gen.height_at(q.x, q.y)
		lo = minf(lo, h)
		sum += h
	return lerpf(lo, sum / 9.0, 0.4)


## A footprint's lean to the ground's mean slope under it, at most 0.1 rad (6 degrees), so what is left of a slope
## (a Pass in its mountain notch) neither buries one side nor lifts the other.
static func lean(gen: WorldGen, p: Vector2, r: float) -> Basis:
	var gx := (gen.height_at(p.x + r, p.y) - gen.height_at(p.x - r, p.y)) / (2.0 * r)
	var gz := (gen.height_at(p.x, p.y + r) - gen.height_at(p.x, p.y - r)) / (2.0 * r)
	var n := Vector3(-gx, 1.0, -gz).normalized()
	var ang := minf(acos(clampf(n.y, -1.0, 1.0)), 0.1)
	var axis := Vector3.UP.cross(n)
	return Basis() if ang < 0.005 or axis.length() < 0.0001 else Basis(axis.normalized(), ang)


## Where the world map's trees stand (x, z), from its near-tree MultiMeshes (tree.gdshader), so a camp is not
## pitched among trunks.
static func trees_of(w: Node) -> PackedVector2Array:
	var out := PackedVector2Array()
	for n in w.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		var sm := mmi.material_override as ShaderMaterial
		if sm == null or sm.shader == null or not sm.shader.resource_path.ends_with("tree.gdshader") or mmi.visibility_range_begin > 0.0:
			continue
		var mm := mmi.multimesh
		for k in mm.instance_count:
			var o: Vector3 = mmi.transform * mm.get_instance_transform(k).origin
			out.append(Vector2(o.x, o.z))
	return out


## Where a besieging alliance pitches its camp round a site: the flattest dry ground 7-20 m outside the ring of
## banners (radius rad), off the roads, out of the woods and clear of other sites, leaning toward the side away from the island's middle
## (where it stood before, which on some sites was a mountainside).
static func camp_spot(gen: WorldGen, id: String, rad: float, trees := PackedVector2Array()) -> Vector2:
	var st: Dictionary = gen.site(id)
	var c: Vector2 = Vector2.ZERO if st.is_empty() else st["pos"]
	var out := c.normalized() if c.length() > 1.0 else Vector2(0, 1)
	var best := c + out.rotated(0.5) * (rad + 7.0)
	var best_s := INF
	var near_trees := PackedVector2Array()
	for t in trees:
		if t.distance_to(c) < rad + 20.0 + CAMP_R + 1.0:
			near_trees.append(t)
	for d in [7.0, 9.5, 12.5, 16.0, 20.0]:
		for ai in 24:
			var a := 0.5 + TAU * ai / 24.0
			var p: Vector2 = c + out.rotated(a) * (rad + float(d))
			var low := INF
			for k in 9:
				var q: Vector2 = p if k == 8 else p + Vector2.from_angle(TAU * k / 8.0) * CAMP_R
				low = minf(low, gen.height_at(q.x, q.y))
			if low < 0.45 or (gen.core_mask(p.x, p.y) > 0.3 and low < WorldGen.LAVA_Y + 0.3):
				continue   # water or lava under it
			var near := false
			for o in gen.sites:
				if o["id"] != id and (o["pos"] as Vector2).distance_to(p) < CAMP_R + 7.0:
					near = true
					break
			if near:
				continue
			var sc: float = rise(gen, p, CAMP_R) + 0.04 * (float(d) - 7.0) + 0.35 * absf(wrapf(a - 0.5, -PI, PI)) / PI
			sc += 0.6 * clampf(1.0 - gen.road_at(p.x, p.y) / CAMP_R, 0.0, 1.0)
			for t in near_trees:
				if t.distance_to(p) < CAMP_R + 0.8:
					sc += 0.5   # a tree inside the palisade
			if sc < best_s:
				best_s = sc
				best = p
	return best


func _wander(id: String, boss: String) -> Node3D:
	var root := Node3D.new()
	root.position = _site_pos(id)
	glow(root, [[Vector3.ZERO, 10.0, VIOLET, 1.4]], [[Vector3.ZERO, 2.2, 38.0, VIOLET, 1.0]], world.gen, root.position)
	var d: Dictionary = UnitDefs.look(boss)
	var path: String = d.get("sk", d.get("sm", ""))
	if path != "" and ResourceLoader.exists(path):
		var b: Node3D = MapProps.scene(path).instantiate()
		b.scale = Vector3.ONE * 0.55
		b.rotation.y = 0.8
		b.position.y = 0.8 if d.get("float", "") == "" else 2.0
		root.add_child(b)
		var ap: AnimationPlayer = b.find_child("AnimationPlayer", true, false)
		if ap != null and not ap.get_animation_list().is_empty():
			var list := ap.get_animation_list()
			var clip: String = "idle" if list.has("idle") else String(list[0])
			ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			ap.play(clip, -1.0, 0.6)
		MapProps._far_cull(b, 170.0)
	return root


func _wave(key: String) -> Node3D:
	var root := Node3D.new()
	var ids := key.split("|")
	var rings := []
	for q in range(1, ids.size()):
		var at := _site_pos(ids[q])
		rings.append([at, 11.0, Color(0.42, 0.2, 0.62), 1.5])
		if Life.high():
			mist(root, at + Vector3(0, 1.6, 0), Vector3(14, 2.5, 14), Color(0.3, 0.16, 0.42, 0.55), 10).visibility_range_end = 160.0
	glow(root, rings, [], world.gen)
	return root


func _caravan(id: String, raid: bool, who: String) -> Node3D:
	var root := Node3D.new()
	var site: Dictionary = world.gen.site(id)
	if site.is_empty():
		return root
	var r := 0
	for i in Season.RIVALS.size():
		if Season.RIVALS[i]["name"] == who:
			r = i
	var col: Color = ALLY_COL[r] if raid else Color(0.9, 0.82, 0.6)
	ring(root, _site_pos(id), 10.0, col if raid else GOLD, 1.1, world.gen)
	# the road from the main road to the field (its spur), wagons rolling up and down it
	var p0: Vector2 = site["pos"]
	var path := PackedVector2Array()
	for rd in world.gen.roads:
		if rd.size() == 3 and rd[0].distance_to(p0) < 0.5:
			path = PackedVector2Array([rd[2], rd[1], rd[0]])
	if path.is_empty() or path[0].distance_to(path[2]) < 12.0:
		var out := p0.normalized().orthogonal() if p0.length() > 1.0 else Vector2.RIGHT
		path = PackedVector2Array([p0 + out * 24.0, p0 + out * 12.0, p0 + out * 4.0])
	var tpl := wagon(col)
	for i in 3:
		var w: Node3D = tpl if i == 0 else tpl.duplicate()
		root.add_child(w)
		w.scale = Vector3.ONE * 1.15
		MapProps._far_cull(w, 170.0)
		_wagons.append([w, path, 0.2 + 0.24 * i])
		_place_wagon(w, path, 0.2 + 0.24 * i)
	if not raid:
		MapProps._begin()
		for i in 4:   # the Hollow's crystals pushing up round the field: it needs saving
			var a := TAU * i / 4.0 + 0.4
			MapProps._crystals(root, _site_pos(id) + Vector3(cos(a), 0, sin(a)) * 8.5, 1.6 + (i % 2) * 0.8, i * 1.7)
		MapProps._finish(root)
	return root


## One wagon: a bed of planks, four wheels, a cloth cover in `col`, crates (three draws, the parts merged).
static func wagon(col: Color) -> Node3D:
	var w := Node3D.new()
	MapProps._begin()
	var wood := MapProps.tmat("T_WoodPlanks", 1.0)
	var dark := MapProps.tmat("T_Timber", 1.0, Color(0.45, 0.36, 0.3))
	var cloth := MapProps.tmat("T_Cloth", 0.6, col.lightened(0.1))
	MapProps._box(w, Vector3(1.6, 0.45, 2.8), wood, Vector3(0, 0.62, 0))
	for sx in [-1.0, 1.0]:
		MapProps._box(w, Vector3(0.1, 0.4, 2.8), wood, Vector3(0.72 * sx, 1.05, 0))
		for sz in [-0.9, 0.9]:
			MapProps._cyl(w, 0.48, 0.48, 0.14, dark, Vector3(0.85 * sx, 0.48, sz), 10, Vector2(0, PI * 0.5))
	MapProps._cyl(w, 0.7, 0.7, 1.6, cloth, Vector3(0, 0.88, -0.5), 8, Vector2(PI * 0.5, 0))
	MapProps._box(w, Vector3(0.6, 0.5, 0.6), dark, Vector3(0.25, 1.15, 1.05), 0.3)
	MapProps._box(w, Vector3(0.08, 0.08, 1.6), dark, Vector3(0, 0.6, 2.1))   # the shaft
	MapProps._finish(w)
	for c in w.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return w


func _place_wagon(w: Node3D, path: PackedVector2Array, t: float) -> void:
	var a: float = path[0].distance_to(path[1])
	var b: float = path[1].distance_to(path[2])
	var d := t * (a + b)
	var p: Vector2
	var dir: Vector2
	if d < a:
		p = path[0].lerp(path[1], d / maxf(a, 0.01))
		dir = path[1] - path[0]
	else:
		p = path[1].lerp(path[2], (d - a) / maxf(b, 0.01))
		dir = path[2] - path[1]
	w.position = _ground(p) - (w.get_parent() as Node3D).position
	w.rotation.y = atan2(dir.x, dir.y)


func _vaults(key: String) -> Node3D:
	var root := Node3D.new()
	var beams := []
	var pits := SurfaceTool.new()
	pits.begin(Mesh.PRIMITIVE_TRIANGLES)
	MapProps._begin()
	var frame := MapProps.tmat("T_StoneWall", 2.0, Color(0.8, 0.78, 0.74))
	var step := MapProps.tmat("T_Paving", 2.0, Color(0.55, 0.55, 0.6))
	for id in key.split("|", false):
		var at := _site_pos(id)
		var p2 := Vector2(at.x, at.z)
		var side := (p2.normalized() if p2.length() > 1.0 else Vector2.RIGHT).orthogonal() * 6.8
		var t := Transform3D(Basis(Vector3.UP, atan2(side.x, side.y)).scaled(Vector3.ONE * 1.3), _ground(p2 + side))
		var ry := atan2(side.x, side.y)
		# an open stair into the dark, framed in old stone, cyan light welling up
		for sx in [-1.0, 1.0]:
			MapProps._box(root, Vector3(0.6, 0.9, 4.0) * 1.3, frame, t * Vector3(1.55 * sx, 0.3, 0), ry)
			MapProps._box(root, Vector3(0.55, 2.2, 0.55) * 1.3, frame, t * Vector3(1.55 * sx, 1.0, 1.9), ry)
		MapProps._box(root, Vector3(3.7, 0.5, 0.6) * 1.3, frame, t * Vector3(0, 2.2, 1.9), ry)   # the lintel
		MapProps._box(root, Vector3(3.7, 0.9, 0.6) * 1.3, frame, t * Vector3(0, 0.3, -2.0), ry)
		for i in 4:   # the top steps, fading into the dark
			MapProps._box(root, Vector3(2.5, 0.12, 0.55) * 1.3, step, t * Vector3(0, 0.16 - i * 0.02, 1.4 - i * 0.62), ry)
		var q := [Vector3(-1.25, 0.12, -1.9), Vector3(1.25, 0.12, -1.9), Vector3(1.25, 0.12, 1.5), Vector3(-1.25, 0.12, 1.5)]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for k in [0, 1, 2, 0, 2, 3]:
			pits.set_uv(uv[k])
			pits.set_normal(Vector3.UP)
			pits.add_vertex(t * q[k])
		beams.append([t * Vector3(0, 0.1, -0.4), 1.4, 11.0, Color(0.3, 0.85, 1.0), 0.9])
	MapProps._finish(root)
	for c in root.get_children():
		(c as GeometryInstance3D).visibility_range_end = 190.0   # far out the light shows where
	var hole := MeshInstance3D.new()
	hole.mesh = pits.commit()
	var hm := ShaderMaterial.new()
	hm.shader = RING
	hm.set_shader_parameter("colour", Color(0.25, 0.85, 1.0))
	hm.set_shader_parameter("pit", true)
	hole.material_override = hm
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.visibility_range_end = 190.0
	root.add_child(hole)
	glow(root, [], beams)
	return root


func _blessings() -> Node3D:
	var root := Node3D.new()
	var rings := []
	var beams := []
	for site in world.gen.sites:
		if site["kind"] != "shrine":
			continue
		var b := Saga.blessing(Game, site["id"])
		var col: Color = BLESS_COL.get(b.get("name", ""), Color.WHITE)
		var at := _site_pos(site["id"])
		beams.append([at + Vector3(0, 2.6, 0), 0.8, 18.0, col, 1.0])
		rings.append([at, 6.5, col, 0.9])
	glow(root, rings, beams, world.gen)
	return root


func _crown(who: String) -> Node3D:
	var root := Node3D.new()
	var col: Color = GOLD if who == "you" else ALLY_COL[clampi(int(who.trim_prefix("r")), 0, 2)]
	root.position = Vector3(0, WorldGen.HEART_H, 0)
	beam(root, Vector3.ZERO, 3.2, 60.0, col, 0.7)
	var crown := Node3D.new()   # a ring with eight points, turning slowly
	crown.position = Vector3(0, 15.0, 0)
	root.add_child(crown)
	var band := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.6
	tm.outer_radius = 4.3
	tm.rings = 24
	tm.ring_segments = 8
	band.mesh = tm
	band.material_override = MapProps.mat(col, 0.4, 3.0)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown.add_child(band)
	MapProps._begin()
	for i in 8:
		var a := TAU * i / 8.0
		MapProps._cyl(crown, 0.0, 0.45, 1.8, MapProps.mat(col, 0.4, 3.0), Vector3(cos(a) * 3.95, 1.2, sin(a) * 3.95), 5)
	MapProps._finish(crown)
	crown.create_tween().set_loops().tween_property(crown, "rotation:y", TAU, 24.0).from(0.0)
	return root


# ------------------------------------------------------------------------------------------------ the war's light

## 0 peace .. 1 war: the sun lower and warmer, the air browner and thicker, a touch less colour.
func _mood(w: float) -> void:
	if _calm.is_empty():
		return
	_env.background_color = (_calm["bg"] as Color).lerp(Color(0.5, 0.5, 0.52), w)
	_env.fog_light_color = (_calm["fog"] as Color).lerp(Color(0.56, 0.5, 0.44), w)
	_env.fog_density = lerpf(_calm["dens"], 0.0006, w)
	_env.ambient_light_color = (_calm["amb"] as Color).lerp(Color(0.62, 0.56, 0.52), w)
	_env.adjustment_saturation = lerpf(_calm["sat"], float(_calm["sat"]) * 0.9, w)
	_sun.light_color = (_calm["sun"] as Color).lerp(Color(1.0, 0.78, 0.6), w)
	_sun.light_energy = lerpf(_calm["energy"], float(_calm["energy"]) * 0.88, w)
