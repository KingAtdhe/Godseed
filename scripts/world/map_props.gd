class_name MapProps
extends RefCounted
## World map structures. Each builder returns one Node3D: the kit's model (art/world, tools/world/make_buildings.py) plus the live
## gameplay pieces that go with it (Ember Seeds, fires, lights, team banners, the Hollow crystals on Passes).
## Forests, spires and clouds are still built from simple shapes (MultiMesh, cheap on phones).

const BLUE := Color(0.16, 0.42, 0.9)
const RED := Color(0.72, 0.1, 0.08)
const SEED_SCENE := "res://scenes/units/EmberSeed.tscn"

static var _mats := {}
static var _parts := {}      # material -> SurfaceTool while a structure is being built (merged at the end)
static var _prims := {}      # cached primitive meshes


## Structures are merged into one mesh per material: a whole city is a handful of draw calls on a phone.
static func _begin() -> void:
	_parts = {}


static func _finish(root: Node3D) -> void:
	for m in _parts:
		var st: SurfaceTool = _parts[m]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		root.add_child(mi)
	_parts = {}


static func mat(c: Color, rough: float = 0.85, emit: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [c.to_html(), rough, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m


## A textured material from art/textures (ElevenLabs-made tiles, see tools/textures): world-space triplanar
## mapping, one tile every `tile` metres, so any procedural shape (boxes, cylinders, merged batches) gets it.
## emit > 0 lights it with its own texture (crystals, ember cracks).
static func tmat(tex_name: String, tile: float = 4.0, tint: Color = Color.WHITE, emit: float = 0.0,
		rough: float = 0.9) -> StandardMaterial3D:
	var key := "T|%s|%.2f|%s|%.2f|%s" % [tex_name, tile, tint.to_html(), emit, GameSettings.quality]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	var t: Texture2D = load("res://art/textures/%s.png" % tex_name)
	m.albedo_texture = t
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# relief from the generated normal map (tools/textures/make_normals.py); skipped on Low
	var np := "res://art/textures/%s_N.png" % tex_name
	if GameSettings.quality == "high" and ResourceLoader.exists(np):
		m.normal_enabled = true
		m.normal_texture = load(np)
		m.normal_scale = 0.8
	if emit > 0.0:
		m.emission_enabled = true
		m.emission_texture = t
		m.emission = tint
		# multiply: the default adds the tint to the texture, which drowned the crystals' facets in flat colour
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_energy_multiplier = emit * 2.0
	_mats[key] = m
	return m


## Adds one piece. rot = euler angles (YXZ, as Node3D.rotation). Outside a build it makes a MeshInstance3D.
static func _mesh(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot_y: float = 0.0,
		scl: Vector3 = Vector3.ONE, rot_xz: Vector2 = Vector2.ZERO) -> void:
	var b := Basis.from_euler(Vector3(rot_xz.x, rot_y, rot_xz.y)) * Basis.from_scale(scl)
	var xf := Transform3D(b, pos)
	if not _parts.has(m):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[m] = st
	(_parts[m] as SurfaceTool).append_from(mesh, 0, xf)


static func _prim(key: String, make: Callable) -> Mesh:
	if not _prims.has(key):
		_prims[key] = make.call()
	return _prims[key]


## Unit primitives, scaled per piece (one cached mesh per shape).
static func _box(parent: Node3D, size: Vector3, m: Material, pos: Vector3, rot_y: float = 0.0,
		rot_xz: Vector2 = Vector2.ZERO) -> void:
	var mesh := _prim("box", func():
		var b := BoxMesh.new()
		b.size = Vector3.ONE
		return b)
	_mesh(parent, mesh, m, pos, rot_y, size, rot_xz)


static func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, m: Material, pos: Vector3,
		sides: int = 10, rot_xz: Vector2 = Vector2.ZERO, rot_y: float = 0.0) -> void:
	var r := maxf(r_top, r_bot)
	var key := "cyl%d_%.3f" % [sides, r_top / r]
	var mesh := _prim(key, func():
		var c := CylinderMesh.new()
		c.top_radius = r_top / r
		c.bottom_radius = r_bot / r
		c.height = 1.0
		c.radial_segments = sides
		c.rings = 1
		return c)
	_mesh(parent, mesh, m, pos, rot_y, Vector3(r, h, r), rot_xz)


static func _roof(parent: Node3D, size: Vector3, m: Material, pos: Vector3, rot_y: float) -> void:
	var mesh := _prim("prism", func():
		var p := PrismMesh.new()
		p.size = Vector3.ONE
		return p)
	_mesh(parent, mesh, m, pos, rot_y, size)


static func _rock(parent: Node3D, m: Material, pos: Vector3, rot_y: float, scl: Vector3, rot_xz: Vector2) -> void:
	var mesh := _prim("rock", func():
		var sp := SphereMesh.new()
		sp.radius = 1.0
		sp.height = 1.4
		sp.radial_segments = 7
		sp.rings = 4
		return sp)
	_mesh(parent, mesh, m, pos, rot_y, scl, rot_xz)


static func _banner(parent: Node3D, pos: Vector3, team_col: Color, h: float = 3.0) -> void:
	_cyl(parent, 0.06, 0.07, h, tmat("T_WoodPlanks", 1.0), pos + Vector3(0, h * 0.5, 0), 6)
	_box(parent, Vector3(0.05, 1.1, 0.75), tmat("T_Cloth", 0.5, team_col.lightened(0.12)), pos + Vector3(0, h - 0.65, 0.4))


static var _scenes := {}


## Loads a scene once and keeps it (otherwise it is freed and re-read from disk between uses).
static func scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


static func _seed(parent: Node3D, scl: float, pos: Vector3, dm: String = "ember") -> Node3D:
	var u: Node3D = UnitDefs.make_seed(dm)
	u.position = pos
	u.scale = Vector3.ONE * scl
	parent.add_child(u)
	return u


# -------------------------------------------------------------------------------------------------- models

## The finished world models (Tripo, baked with colour / normal / ORM maps) live in art/world/<dir>/SM_<Name>.glb.
## Their front faces local +Z and their origin is on the floor. sink lowers a model's base into the ground.
static func _model(parent: Node3D, dir: String, model_name: String, pos: Vector3 = Vector3.ZERO, scl: float = 1.0,
		rot_y: float = 0.0, foe := false) -> Node3D:
	var n: Node3D = scene("res://art/world/%s/SM_%s.glb" % [dir, model_name]).instantiate()
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scl
	parent.add_child(n)
	var kit_made := wear(n, foe)
	_add_far_lod(n, "res://art/world/%s/SM_%s_far.glb" % [dir, model_name], FAR_AT * maxf(scl, 1.0), kit_made)
	return n


## Kit-made models bring no material: they wear the kit's one (T_PropArray). foe = cloth in the enemy's red. False: a model
## with pictures of its own.
static func wear(n: Node, foe := false) -> bool:
	var any := false
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var src := mi.get_active_material(0) as BaseMaterial3D
		if src == null or src.albedo_texture == null:
			mi.material_override = nat_mat("prop_foe" if foe else "prop")
			any = true
	return any


## Low quality: a model shows its light twin only, and Batch may fold it into its neighbours.
static func plain(n: Node3D, far_path: String) -> void:
	var far := far_mesh_of(far_path)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if far != null:
			(m as MeshInstance3D).mesh = far
		m.set_meta("batch_any", true)


## Distance (m) where world models switch to their far LOD (SM_*_far.glb: ~15% of the triangles, made by the same builder
## with arch.LOD = 1; it also throws the near one's shadow). No margins: they are a dead band in which a model that was hidden
## stays hidden, so a camera that jumped to ~95 m saw neither mesh (whole Pass fortresses and lairs missing).
const FAR_AT := 95.0


static func _add_far_lod(n: Node3D, far_path: String, at: float, shadow_too := false) -> void:
	if not ResourceLoader.exists(far_path):
		return
	var near: Array = n.find_children("*", "MeshInstance3D", true, false)
	if near.is_empty():
		return
	var nm: MeshInstance3D = near[0]
	var mat: Material = nm.get_active_material(0)
	var far_mesh := far_mesh_of(far_path)
	if far_mesh == null:
		return
	for m in near:
		(m as MeshInstance3D).visibility_range_end = at
		if shadow_too:
			(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fm := MeshInstance3D.new()
	fm.mesh = far_mesh
	fm.material_override = mat
	fm.visibility_range_begin = at
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # out there the painted shadows serve
	# the far mesh sits where the near one does inside the GLB
	var xf := Transform3D.IDENTITY
	var p: Node = nm
	while p != n and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	fm.transform = xf
	n.add_child(fm)
	if shadow_too and GameSettings.quality == "high":
		var sh := fm.duplicate() as MeshInstance3D
		sh.visibility_range_begin = 0.0
		sh.visibility_range_end = at
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		n.add_child(sh)


const SMOKE_FAR := 130.0   # smoke and small flames are not drawn beyond this


static var _far_meshes := {}


## The mesh of a far-LOD GLB (loaded once).
static func far_mesh_of(path: String) -> Mesh:
	if _far_meshes.has(path):
		return _far_meshes[path]
	var m: Mesh = null
	if ResourceLoader.exists(path):
		var inst: Node = (load(path) as PackedScene).instantiate()
		var mis: Array = inst.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			m = (mis[0] as MeshInstance3D).mesh
		inst.free()
	_far_meshes[path] = m
	return m


## Hides a model's meshes beyond `dist` metres from the camera.
static func _far_cull(n: Node, dist: float) -> void:
	for mi in n.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).visibility_range_end = dist


# -------------------------------------------------------------------------------------------------- city

const TOWN_FAR := 95.0   # metres from which a map city shows its plain houses
const TOWN_SPECK := 200.0


## Walled town (SM_CityWalls, gate to the front) with cottages, townhouses and the great hall inside, and the
## Ember Seed on its altar in the square. team 0 = blue banners.
static func city(team: int, rng_seed: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var floor_y := 0.30
	var foe := team != 0
	var low := GameSettings.quality != "high"
	if not low:
		_model(root, "city_walls", "CityWalls", Vector3.ZERO, 1.0, 0.0, foe)
	if GameSettings.quality == "high":
		Life.smoke(root, Vector3(-3.0, 4.0, -2.0), 1.6).visibility_range_end = SMOKE_FAR
		Life.smoke(root, Vector3(3.5, 4.0, 1.5), 1.6).visibility_range_end = SMOKE_FAR
	# the great hall at the back of the square, facing the gate
	if not low:
		_model(root, "great_hall", "GreatHall", Vector3(0, floor_y, -5.5), 1.05, 0.0, foe)
	# houses between the square and the wall, keeping the street from the gate clear and facing the square
	var spots: Array[Vector3] = [Vector3(0, 0, -5.6)]
	var town := SurfaceTool.new()
	town.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far_town := SurfaceTool.new()
	far_town.begin(Mesh.PRIMITIVE_TRIANGLES)
	var speck_town := SurfaceTool.new()
	speck_town.begin(Mesh.PRIMITIVE_TRIANGLES)
	var placed := 0
	var tries := 0
	while placed < 12 and tries < 400:
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(3.6, 6.6)
		var p := Vector3(cos(a), 0, sin(a)) * r
		if absf(p.x) < 2.0 and p.z > 0.0:
			continue  # street from the gate to the square
		var ok := true
		for q in spots:
			if p.distance_to(q) < (3.6 if q == spots[0] else 2.7):
				ok = false
				break
		if not ok:
			continue
		spots.append(p)
		var face := atan2(-p.x, -p.z)
		var kind: String = ["cottage1", "house0", "house1", "cottage0"][rng.randi() % 4]
		var hs := rng.randf_range(0.42, 0.49) * (0.92 if kind.begins_with("house") else 1.05)
		var spot := Transform3D(Basis(Vector3.UP, face + rng.randf_range(-0.2, 0.2)) * Basis.from_scale(Vector3.ONE * hs), p + Vector3(0, floor_y, 0))
		town.append_from(kit(kind), 0, spot)
		far_town.append_from(kit(kind + "_f"), 0, spot)
		speck_town.append_from(kit("house_far"), 0, spot)
		placed += 1
	var paved := _disc(8.7, 10)
	speck_town.append_from(paved, 0, Transform3D(Basis(), Vector3(0, floor_y, 0)))
	town.append_from(paved, 0, Transform3D(Basis(), Vector3(0, floor_y, 0)))
	far_town.append_from(paved, 0, Transform3D(Basis(), Vector3(0, floor_y, 0)))
	if low:   # walls, hall and houses in one draw
		far_town.append_from(far_mesh_of("res://art/world/city_walls/SM_CityWalls_far.glb"), 0, Transform3D.IDENTITY)
		far_town.append_from(far_mesh_of("res://art/world/great_hall/SM_GreatHall_far.glb"), 0,
				Transform3D(Basis.from_scale(Vector3.ONE * 1.05), Vector3(0, floor_y, -5.5)))
		var all := MeshInstance3D.new()
		all.mesh = far_town.commit()
		all.material_override = nat_mat("prop_foe" if foe else "prop")
		root.add_child(all)
		_far_cull(_seed(root, 1.6, Vector3(0, floor_y, 0), Game.domain if team == 0 else "ember"), 70.0)
		return root
	var out_there := MeshInstance3D.new()
	out_there.mesh = far_town.commit()
	out_there.material_override = nat_mat("prop")
	out_there.visibility_range_begin = TOWN_FAR
	out_there.visibility_range_end = TOWN_SPECK
	out_there.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(out_there)
	if GameSettings.quality == "high":   # from the height of the whole island: boxes under roofs (Low: the walls alone say town)
		var speck := MeshInstance3D.new()
		speck.mesh = speck_town.commit()
		speck.material_override = nat_mat("prop")
		speck.visibility_range_begin = TOWN_SPECK
		speck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(speck)
	var homes := MeshInstance3D.new()   # the whole town's houses in one draw
	homes.mesh = town.commit()
	homes.material_override = nat_mat("prop")
	homes.visibility_range_end = TOWN_FAR
	homes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(homes)
	if GameSettings.quality == "high":   # the plain houses throw the shadow
		var shade := out_there.duplicate() as MeshInstance3D
		shade.visibility_range_begin = 0.0
		shade.visibility_range_end = TOWN_FAR
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		root.add_child(shade)
	# the square: altar with the Ember Seed (its lava cracks glow; no extra light, phones get few)
	_far_cull(_seed(root, 1.6, Vector3(0, floor_y, 0), Game.domain if team == 0 else "ember"), 220.0)
	return root


## A round floor of kit slice `slice` (T_PropArray), radius r, darker toward its rim.
static func _disc(r: float, slice: int, tint := Color(0.92, 0.84, 0.74)) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		for v in [[0.0, i], [r, i], [r, i + 1]]:
			var a: float = TAU * float(v[1]) / 24.0
			var p := Vector3(cos(a), 0, sin(a)) * float(v[0])
			st.set_normal(Vector3.UP)
			st.set_color(tint if v[0] == 0.0 else tint * 0.72)
			st.set_uv(Vector2(p.x, p.z) / 2.6)
			st.set_uv2(Vector2(slice, 0))
			st.add_vertex(p)
	st.index()   # append_from drops unindexed triangles once the batch has indices
	return st.commit()


# -------------------------------------------------------------------------------------------------- camp

## Enemy war camp (SM_WarCamp: palisade and red tents) with a live campfire and banners (more with level).
static func camp(level: int, rng_seed: int) -> Node3D:
	var root := Node3D.new()
	_model(root, "war_camp", "WarCamp", Vector3(0, -0.15, 0))
	Life.smoke(root, Vector3(1.5, 1.2, 0.5), 1.4).visibility_range_end = SMOKE_FAR  # the camp fire
	_begin()
	for i in mini(level, 3):
		_banner(root, Vector3(-1.2 + i * 1.2, 0, -4.4), RED, 3.2 + level * 0.3)
	_finish(root)
	var f := FireCrown.new()
	f.flame_size = 0.35
	f.flame_count = 24
	f.emit_radius = 0.25
	f.with_light = false
	f.position = Vector3(0, 0.6, 0)
	f.visibility_range_end = SMOKE_FAR
	root.add_child(f)
	return root


# -------------------------------------------------------------------------------------------------- fields

const FIELD_MODELS := {
	"grain": ["grain_farm", "GrainFarm", 1.0, 0.02],
	"timber": ["lumber_camp", "LumberCamp", 1.15, 0.0],
	"stone": ["stone_quarry", "StoneQuarry", 1.05, 0.0],
	"ore": ["ore_mine", "OreMine", 1.1, 0.0],
	"ember": ["ember_crystals", "EmberCrystals", 1.8, 0.0],
}


## A resource field: dir, model, scale, sink per resource. The ember field also casts a warm light.
static func field(res: String, rng_seed: int) -> Node3D:
	var root := Node3D.new()
	var d: Array = FIELD_MODELS[res]
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var yaw := (rng.randi() % 3 - 1) * 0.35
	_model(root, d[0], d[1], Vector3(0, d[3], 0), d[2], yaw)
	if res == "grain" and GameSettings.quality == "high":
		_ears(root, yaw)
	if res == "ember":
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.45, 0.1)
		l.light_energy = 2.5
		l.omni_range = 9.0
		l.position = Vector3(0, 3.0, 0)
		root.add_child(l)
	return root


## Standing corn with its ears on the grain farm's three plots (kit rows that wave), one draw a farm; the model's own swaths
## show from farther out.
static func _ears(root: Node3D, yaw: float) -> void:
	var at := PackedVector3Array()
	for plot in [Vector3(-2.75, 0, 2.5), Vector3(2.75, 0, 2.5), Vector3(-2.75, 0, -2.4)]:
		for r in 6:
			for k in 2:
				at.append(plot + Vector3((k - 0.5) * 1.95, 0.12, (r - 2.5) * 0.62))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = kit("wheat")
	mm.instance_count = at.size()
	var b := Basis(Vector3.UP, yaw)
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(b * Basis.from_scale(Vector3(0.96, 0.92, 0.9)), b * at[i]))
		mm.set_instance_color(i, Color(1.02, 1.0, 0.94))
		mm.set_instance_custom_data(i, Color(1.0, 0, 0, 0))
	_put_multi(root, mm, Vector3.ZERO, nat_mat("cover"), 0.0, 75.0, false)


# -------------------------------------------------------------------------------------------------- temple

## The Ember Sanctum (SM_Sanctum) on its plateau, its two flights of stairs going down to the lava, and the giant Ember
## Seed on the dais in the middle.
static func temple(_ground_h: float, _plateau_h: float, _plateau_r: float) -> Node3D:
	var root := Node3D.new()
	const S := 1.4
	_model(root, "sanctum", "Sanctum", Vector3(0, -0.05, 0), S)
	_seed(root, 4.6, Vector3(0, 2.41 * S - 0.05, 0))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.48, 0.12)
	l.light_energy = 2.2
	l.omni_range = 26.0
	l.position = Vector3(0, 8.0, 0)
	root.add_child(l)
	return root


## A stone bridge over a river (SM_StoneBridge: 14 m long along local Z, its deck about 1.7 m up).
static func bridge() -> Node3D:
	var root := Node3D.new()
	_model(root, "stone_bridge", "StoneBridge", Vector3(0, -0.12, 0), 1.15)
	return root


static func ruin(rng_seed: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	_model(root, "ruins", "Ruins", Vector3(0, 0.0, 0), 1.3, [0.0, 0.5, -0.5, 0.25][rng.randi() % 4])
	return root


# -------------------------------------------------------------------------------------------------- nature

## The painted world (tools/world: paint_world.py composes it once on a computer, pack_world.gd packs it): kit meshes,
## and where every tree, crag, tuft, field row, fence and cottage of the island stands.
const NAT := "res://art/world/nature/"
static var _kit := {}
static var _nat_mats := {}


static func nature() -> Resource:
	return WorldGen.nature()


## A mesh of the kit: oak0, oak_far, pine0, pine_far, cypress, dead, bush, cover, peak0, cliff0, slab, boulder0, stones,
## cottage0, house0, barn, windmill, fence, hay, cart, stall0, well... (tools/world/make_kit.py has the list).
static func kit(n: String, from: Resource = null) -> ArrayMesh:
	if _kit.has(n):
		return _kit[n]
	var d: Dictionary = (from if from != null else nature()).get_meta("meshes")[n]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = d["p"]
	arr[Mesh.ARRAY_NORMAL] = d["n"]
	arr[Mesh.ARRAY_TEX_UV] = d["u"]
	arr[Mesh.ARRAY_TEX_UV2] = d["u2"]
	arr[Mesh.ARRAY_COLOR] = d["c"]
	arr[Mesh.ARRAY_INDEX] = d["i"]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_kit[n] = m
	return m


## The kit's materials: "tree" (leaf cards that turn to the camera), "cover" (grass, reeds, crops), "rock", "prop"
## (houses, fences, carts, every kit-made building; its banners in the player's colour), "prop_foe" (in the enemy's red),
## "sails" (props that turn round their local Z) and "boat" (they rock).
static func nat_mat(k: String) -> ShaderMaterial:
	var hq := GameSettings.quality == "high"
	var fresh := not _nat_mats.has(k)
	if fresh:
		_nat_mats[k] = ShaderMaterial.new()
	var m: ShaderMaterial = _nat_mats[k]
	if fresh:
		m.shader = load("res://shaders/%s.gdshader" % {"tree": "tree", "cover": "tuft", "rock": "rock"}.get(k, "prop"))
		match k:
			"tree", "cover":
				m.set_shader_parameter("albedo_tex", load(NAT + "T_Foliage.png"))
			"rock":
				m.set_shader_parameter("albedo_arr", load("res://art/terrain/T_GroundArray_BC.png"))
			_:
				m.set_shader_parameter("albedo_arr", load(NAT + "T_PropArray.png"))
				m.set_shader_parameter("normal_arr", load(NAT + "T_PropArray_N.png"))
				m.set_shader_parameter("land_shade", load(NAT + "T_IslandForm.png"))
				m.set_shader_parameter("spin", 0.5 if k == "sails" else 0.0)
				m.set_shader_parameter("bob", 1.0 if k == "boat" else 0.0)
	if not k in ["tree", "cover"]:
		m.set_shader_parameter("high_quality", hq)
	if k in ["prop", "prop_foe", "boat"]:
		m.set_shader_parameter("house", Game.banner_colour() if k != "prop_foe" else Color(0.70, 0.13, 0.09))
	var still: bool = GameSettings.reduce_motion
	if not k in ["tree", "cover", "rock"]:
		m.set_shader_parameter("wind", 0.0 if still else 1.0)
		if k == "sails":
			m.set_shader_parameter("spin", 0.0 if still else 0.5)
	elif k != "rock":
		m.set_shader_parameter("sway", 0.0 if still else (0.05 if k == "tree" else 0.09))
	return m


## A generated building's StandardMaterial turned into building.gdshader: real roof tiles, stone and wood close up.
static var _built := {}


static func detail_mat(src: StandardMaterial3D, roofs: float = 0.85) -> ShaderMaterial:
	var key := "%d|%s" % [src.get_instance_id(), GameSettings.quality]
	if _built.has(key):
		return _built[key]
	if _built.size() > 90:   # models are loaded again on every visit: forget the old ones
		_built.clear()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/building.gdshader")
	m.set_shader_parameter("albedo_tex", src.albedo_texture)
	m.set_shader_parameter("normal_tex", src.normal_texture)
	m.set_shader_parameter("orm_tex", src.roughness_texture)
	if src.emission_enabled and src.emission_texture != null:
		m.set_shader_parameter("emission_tex", src.emission_texture)
		m.set_shader_parameter("emission_energy", src.emission_energy_multiplier)
	m.set_shader_parameter("roof_mix", roofs)
	m.set_shader_parameter("detail", load(NAT + "T_PropArray.png"))
	m.set_shader_parameter("high_quality", GameSettings.quality == "high")
	_built[key] = m
	return m


## roofs = 0 for places whose red slopes are cloth (tents, targets, awnings).
static func detail(n: Node, roofs: float = 0.85) -> void:
	for x in n.find_children("*", "MeshInstance3D", true, false):
		var mi := x as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as StandardMaterial3D
			if src != null and src.albedo_texture != null:
				mi.set_surface_override_material(i, detail_mat(src, roofs))


## Kit pieces merged into one mesh with the kit's prop material: list = [[name, position, turn, scale, tint?], ...].
static func kit_group(parent: Node3D, list: Array) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in list:
		st.append_from(kit(q[0]), 0, Transform3D(Basis(Vector3.UP, float(q[2])) * Basis.from_scale(Vector3.ONE * float(q[3])), q[1]))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = nat_mat("prop")
	mi.set_meta("batch_any", true)   # Batch may fold all the yards into one draw
	parent.add_child(mi)
	return mi


## A MultiMesh from half floats, 20 a piece: 12 transform, 4 colour, 4 custom (native conversion: no loop over pieces).
static func _multi(mesh: Mesh, b: PackedByteArray, n: int) -> MultiMesh:
	var img := Image.create_from_data(5, n, false, Image.FORMAT_RGBAH, b)
	img.convert(Image.FORMAT_RGBAF)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.buffer = img.get_data().to_float32_array()
	return mm


## The same pieces with another mesh (a far one).
static func _remesh(mm: MultiMesh, mesh: Mesh) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = mm.instance_count
	m.buffer = mm.buffer
	return m


static func _put_multi(root: Node3D, mm: MultiMesh, at: Vector3, m: Material, from: float, to: float, shadow: bool) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.position = at
	mmi.material_override = m
	mmi.visibility_range_begin = from
	mmi.visibility_range_end = to
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	return mmi


const TREE_FAR_AT := 60.0      # metres from the chunk where the trees switch to their far meshes
const FAR_TREES := {"oak0": "oak_far", "pine0": "pine_far", "cypress": "", "dead": ""}
const FAR_ROCKS := {"peak0": "peak0_far", "peak1": "peak1_far", "cliff0": "cliff0_far", "slab": "slab_far"}
const ROCK_FAR_AT := 88.0
const LOW_TREES := 0.5         # Low plants this share of the trees, all as their far meshes
const COVER_FAR := 92.0        # tufts sink into the ground at 60-78 m (tuft.gdshader); the chunk goes after them


## Plants a painted scene (the island, the city): MultiMeshes per chunk under "Near", the far picture of the woods under
## "Whole", merged props near and far.
static func plant(r: Resource, prop_far: float = 80.0) -> Node3D:
	for k in ["prop", "prop_foe"]:
		nat_mat(k).set_shader_parameter("shade_k", 0.0)   # painted_world turns it on
	var root := Node3D.new()
	root.name = "Forest"
	var hq := GameSettings.quality == "high"
	var near := Node3D.new()
	near.name = "Near"
	root.add_child(near)
	var whole := Node3D.new()   # zoomed right out: all the woods and crags of the island in six draws (world_map.gd swaps)
	whole.name = "Whole"
	whole.visible = false
	# Low: the woods and crags of the whole island in five draws at every distance, instead of two or three a chunk
	var one_wood: bool = not hq and r.get_meta("chunks").any(func(c): return c["k"] == "whole")
	for c in r.get_meta("chunks"):
		var g: String = c["g"]
		var at := Vector3(c["at"].x, 0.0, c["at"].y)
		if c["k"] == "whole":
			var tree := FAR_TREES.has(g)
			if one_wood:
				if g != "slab":
					var lw := _multi(kit({"oak0": "oak_lo", "pine0": "pine_lo"}[g] if tree else FAR_ROCKS[g]), c["b"], c["n"])
					_put_multi(root, lw, at, nat_mat("tree" if tree else "rock"), 0.0, 0.0, false)
				continue
			var wm := _multi(kit({"oak0": "oak_speck", "pine0": "pine_speck"}[g] if tree else FAR_ROCKS[g]), c["b"], c["n"])
			_put_multi(whole, wm, at, nat_mat("tree" if tree else "rock"), 0.0, 0.0, false)
			continue
		if one_wood and String(c["k"]) in ["tree", "rock"]:
			continue
		match String(c["k"]):
			"tree":
				var far: String = FAR_TREES[g]
				if not hq:   # few, light, and no live shadows to throw
					if far == "":
						continue
					var lm := _multi(kit(far), c["b"], c["n"])
					lm.visible_instance_count = ceili(lm.instance_count * LOW_TREES)
					_put_multi(near, lm, at, nat_mat("tree"), 0.0, 0.0, false)
					continue
				var mm := _multi(kit(g), c["b"], c["n"])
				_put_multi(near, mm, at, nat_mat("tree"), 0.0, TREE_FAR_AT if far != "" else 150.0, far == "")
				if far != "":
					var fm := _remesh(mm, kit(far))
					_put_multi(near, fm, at, nat_mat("tree"), TREE_FAR_AT, 0.0, false)
					# the light far mesh throws the near one's shadow
					_put_multi(near, fm, at, nat_mat("tree"), 0.0, TREE_FAR_AT, true).cast_shadow = \
							GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			"bush":
				if hq:
					_put_multi(near, _multi(kit(g), c["b"], c["n"]), at, nat_mat("tree"), 0.0, 116.0, false)
			"rock":
				if not FAR_ROCKS.has(g) or (g == "slab" and not hq):
					if hq:
						_put_multi(near, _multi(kit(g), c["b"], c["n"]), at, nat_mat("rock"), 0.0, 116.0, false)
					continue
				var rm := _multi(kit(g if hq else FAR_ROCKS[g]), c["b"], c["n"])
				_put_multi(near, rm, at, nat_mat("rock"), 0.0, ROCK_FAR_AT if hq else 0.0, false)
				if hq:
					var rf := _remesh(rm, kit(FAR_ROCKS[g]))
					_put_multi(near, rf, at, nat_mat("rock"), ROCK_FAR_AT, 0.0, false)
					_put_multi(near, rf, at, nat_mat("rock"), 0.0, 150.0, true).cast_shadow = \
							GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			"cover", "lily", "crop":
				if hq:
					var cm := _multi(kit(g), c["b"], c["n"])
					if c["k"] == "cover":
						cm.visible_instance_count = GameSettings.thin(cm.instance_count)
					_put_multi(root, cm, at, nat_mat("cover"), 0.0, {"crop": 240.0, "lily": 130.0}.get(c["k"], COVER_FAR), false)
	root.add_child(whole)
	if not hq:
		prop_far *= 0.45
	for p in r.get_meta("props"):
		var mi := MeshInstance3D.new()
		mi.mesh = kit(p["m"], r)
		mi.material_override = nat_mat("prop")
		mi.position = Vector3(p["at"][0], 0.0, p["at"][1])
		if int(p["far"]) == 0:
			mi.visibility_range_end = prop_far
		else:
			mi.visibility_range_begin = prop_far
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if int(p["far"]) == 1 and hq:   # the plain houses throw the near ones' shadow
			var sh := mi.duplicate() as MeshInstance3D
			sh.visibility_range_begin = 0.0
			sh.visibility_range_end = minf(prop_far, 140.0)
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			root.add_child(sh)
		(root if hq else near).add_child(mi)   # Low drops the hamlets from the picture of the whole island
	return root


## The whole painted land for the world map: woods, crags, ground cover, crops, props. Low keeps trees, rocks and
## houses, and drops the ground cover.
static func painted_world() -> Node3D:
	var r := nature()
	var root := plant(r)
	for k in ["prop", "prop_foe"]:
		nat_mat(k).set_shader_parameter("shade_k", 1.0)
	for w in r.get_meta("mills"):
		var s := MeshInstance3D.new()
		s.mesh = kit("sails")
		s.material_override = nat_mat("sails")
		s.position = Vector3(w[0], w[1], w[2]) + Vector3(sin(0.5) * 2.2, 6.6, cos(0.5) * 2.2) * 0.8
		s.rotation.y = 0.5
		s.scale = Vector3.ONE * 0.8
		s.visibility_range_end = 220.0 if GameSettings.quality == "high" else 110.0
		root.add_child(s)
	for kind in (["boat", "rowboat"] if GameSettings.quality == "high" else []):
		var mine: Array = r.get_meta("boats").filter(func(b): return b[0] == kind)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kit(kind)
		mm.instance_count = mine.size()
		for i in mine.size():
			var b: Array = mine[i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, b[3]).scaled(Vector3.ONE * float(b[4])), Vector3(b[1], 0.0, b[2])))
		_put_multi(root, mm, Vector3.ZERO, nat_mat("boat"), 0.0, 0.0, false)
	if GameSettings.quality == "high" and not GameSettings.reduce_motion:
		road_life(root.get_node("Near"), r.get_meta("ways"), 14)      # ("Near" is hidden when the whole island is in the picture)
	folk(root.get_node("Near"), r.get_meta("ways") if not GameSettings.reduce_motion else [], ROAD_FOLK if GameSettings.quality == "high" else {}, _herds(r))
	return root


# ------------------------------------------------------------------------------------------------- people and beasts
## Who walks the island's roads, and how many of each (tools/world/make_folk.py has the models).
const ROAD_FOLK := {"peasant": 17, "trader": 11, "woman": 13, "guard": 9}
const FOLK_GLB := "res://art/world/folk/SM_Folk.glb"
const FOLK_CLOTH := [Color(0.52, 0.17, 0.10), Color(0.17, 0.27, 0.42), Color(0.36, 0.36, 0.15), Color(0.62, 0.45, 0.22), Color(0.20, 0.33, 0.22), Color(0.40, 0.20, 0.32)]
const FOLK_CLOTH_2 := [Color(0.24, 0.20, 0.17), Color(0.33, 0.27, 0.20), Color(0.19, 0.23, 0.30), Color(0.42, 0.34, 0.24), Color(0.30, 0.15, 0.11), Color(0.23, 0.27, 0.19)]
const FOLK_HAIR := [Color(0.16, 0.09, 0.05), Color(0.30, 0.16, 0.07), Color(0.52, 0.33, 0.14), Color(0.06, 0.045, 0.04), Color(0.48, 0.18, 0.06), Color(0.55, 0.52, 0.48)]
const FOLK_SKIN := [Color(0.80, 0.52, 0.37), Color(0.66, 0.40, 0.26), Color(0.86, 0.60, 0.46), Color(0.42, 0.24, 0.15)]
## A beast's joints (y and z of shoulder, elbow, hip, knee; neck; tail), its step in metres, how far its legs swing and its
## head goes down, and its coats (the last list: mane, ears, tail tips).
const BEASTS := {
	"horse": [Vector4(1.22, 0.46, 0.70, 0.485), Vector4(1.25, -0.56, 0.72, -0.64), Vector2(1.30, 0.60), Vector2(1.48, 0.0), 1.9, 0.36, 0.95,
			[Color(0.30, 0.13, 0.055), Color(0.17, 0.085, 0.045), Color(0.52, 0.29, 0.12), Color(0.72, 0.66, 0.57), Color(0.075, 0.058, 0.055), Color(0.42, 0.20, 0.09)],
			[Color(0.035, 0.026, 0.022), Color(0.05, 0.03, 0.02), Color(0.70, 0.58, 0.38), Color(0.58, 0.54, 0.48), Color(0.03, 0.025, 0.025), Color(0.10, 0.05, 0.03)]],
	"cow": [Vector4(1.00, 0.46, 0.58, 0.47), Vector4(1.00, -0.60, 0.58, -0.67), Vector2(1.12, 0.66), Vector2(1.36, 0.0), 1.4, 0.26, 0.85,
			[Color(0.36, 0.17, 0.08), Color(0.25, 0.12, 0.06), Color(0.52, 0.33, 0.16), Color(0.10, 0.08, 0.075), Color(0.44, 0.22, 0.10), Color(0.62, 0.50, 0.36)],
			[Color(0.12, 0.07, 0.04), Color(0.12, 0.07, 0.04), Color(0.35, 0.22, 0.12), Color(0.05, 0.04, 0.04), Color(0.16, 0.09, 0.05), Color(0.5, 0.4, 0.3)]],
	"sheep": [Vector4(0.52, 0.24, 0.31, 0.245), Vector4(0.52, -0.30, 0.31, -0.295), Vector2(0.72, 0.34), Vector2(0.70, 0.0), 0.62, 0.30, 0.80,
			[Color(1.0, 1.0, 1.0), Color(0.92, 0.90, 0.86), Color(1.04, 1.0, 0.92), Color(0.42, 0.34, 0.28), Color(0.97, 0.95, 0.90), Color(1.0, 0.97, 0.90)], []],
	"chicken": [Vector4(0.20, 0.0, 0.1, 0.0), Vector4(0.14, 0.01, 0.07, 0.01), Vector2(0.24, 0.07), Vector2(0.26, 0.0), 0.16, 0.45, 1.25,
			[Color(0.90, 0.84, 0.72), Color(0.46, 0.20, 0.08), Color(0.24, 0.20, 0.18), Color(0.62, 0.36, 0.14), Color(0.88, 0.80, 0.66), Color(0.40, 0.17, 0.08)], []],
	"dog": [Vector4(0.44, 0.16, 0.27, 0.16), Vector4(0.44, -0.24, 0.27, -0.28), Vector2(0.55, 0.24), Vector2(0.60, 0.0), 0.75, 0.50, 0.70,
			[Color(0.45, 0.27, 0.13), Color(0.12, 0.10, 0.09), Color(0.60, 0.48, 0.34), Color(0.32, 0.19, 0.10), Color(0.72, 0.65, 0.55), Color(0.28, 0.25, 0.23)],
			[Color(0.16, 0.09, 0.05), Color(0.06, 0.05, 0.045), Color(0.30, 0.20, 0.12), Color(0.12, 0.07, 0.04), Color(0.38, 0.28, 0.20), Color(0.12, 0.10, 0.09)]]}


## How broad and how long a kind's shadow is, at size 1 (people: 0.62 x 1.55).
const SHADE := {"child": Vector2(0.45, 0.95), "horse": Vector2(1.5, 2.0), "cow": Vector2(1.6, 1.8), "sheep": Vector2(1.0, 0.95), "chicken": Vector2(0.4, 0.45), "dog": Vector2(0.75, 0.75)}
static var _folk_mesh := {}


static func folk_mesh(k: String) -> Mesh:
	if _folk_mesh.is_empty():
		var n: Node = scene(FOLK_GLB).instantiate()
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			_folk_mesh[String(mi.name).to_lower()] = (mi as MeshInstance3D).mesh
		n.free()
	return _folk_mesh[k]


static func _pal(from: Array, n: int) -> PackedColorArray:
	var out := PackedColorArray()
	for i in n:
		out.append((from[i % from.size()] as Color) if not from.is_empty() else Color.WHITE)
	return out


static func folk_mat(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/folk.gdshader")
	var b: Array = BEASTS.get("cow" if kind == "ox" else kind, [])
	m.set_shader_parameter("pal_a", _pal(b[7] if not b.is_empty() else FOLK_CLOTH, 6))
	m.set_shader_parameter("pal_b", _pal(FOLK_CLOTH_2, 6))
	m.set_shader_parameter("pal_hair", _pal(b[8] if not b.is_empty() else FOLK_HAIR, 6))
	m.set_shader_parameter("pal_skin", _pal(FOLK_SKIN, 4))
	m.set_shader_parameter("house", Game.banner_colour())
	m.set_shader_parameter("still", 1.0 if GameSettings.reduce_motion else 0.0)
	if not b.is_empty():
		m.set_shader_parameter("beast", true)
		for i in 7:
			m.set_shader_parameter(["fore", "hind", "neck", "tail", "cycle", "amp", "graze"][i], b[i])
	elif kind == "child":
		m.set_shader_parameter("fore", Vector4(0.82, 0.0, 0.67, 0.0))
		m.set_shader_parameter("hind", Vector4(0.57, 0.0, 0.30, 0.0))
		m.set_shader_parameter("neck", Vector2(0.88, 0.0))
		m.set_shader_parameter("cycle", 0.95)
	return m


## A crowd: walkers = {kind: how many} on `ways` (see road_life), placed = {kind: [[position, turn, what he does (folk.gdshader),
## size], ...]}. One draw a kind and one for all their shadows (they fall `away`). big = people a little larger than life beside the map's small towns.
static func folk(parent: Node3D, ways: Array, walkers: Dictionary, placed: Dictionary = {}, near: float = 100.0, big: float = 0.62,
		away: Vector2 = Vector2(0.93, -0.37)) -> void:
	var tex: ImageTexture = null
	var weight := []
	var reach := 60.0
	if not ways.is_empty():
		var w := _ways_tex(ways)
		tex = w[0]
		weight = w[1]
		reach = w[2]
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var shades := []
	var few := (0.6 if GameSettings.mid else 1.0) if GameSettings.quality == "high" else 0.4
	var kinds := walkers.keys()
	for k in placed:
		if not k in kinds:
			kinds.append(k)
	for kind: String in kinds:
		if GameSettings.quality != "high" and not kind in ["peasant", "guard", "sheep"]:      # Low: fewer kinds, fewer draws, no shadows
			continue
		var go: int = ceili(int(walkers.get(kind, 0)) * few) if tex != null else 0
		var stand: Array = placed.get(kind, [])
		if go + stand.size() == 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = folk_mesh(kind)
		mm.instance_count = go + stand.size()
		for i in go:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * big * rng.randf_range(0.94, 1.07)), Vector3.ZERO))
			mm.set_instance_custom_data(i, Color(weight[rng.randi() % weight.size()], rng.randf(), rng.randf_range(0.85, 1.15) * big * (1.25 if kind != "child" else 1.05),
					rng.randf_range(0.25, 0.85) * (1.0 if rng.randf() < 0.5 else -1.0)))
		for i in stand.size():
			var q: Array = stand[i]
			var at: Vector3 = q[0]
			reach = maxf(reach, maxf(absf(at.x), absf(at.z)))
			mm.set_instance_transform(go + i, Transform3D(Basis(Vector3.UP, float(q[1])).scaled(Vector3.ONE * float(q[3])), at))
			mm.set_instance_custom_data(go + i, Color(-1.0 - float(q[2]), fposmod(i * 0.618 + at.x * 0.13, 1.0), 0.0, 0.0))
		var broad: Vector2 = SHADE.get(kind, Vector2(0.62, 1.55))
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			var k := t.basis.get_scale().y
			shades.append([Transform3D(Basis.from_scale(Vector3(broad.x * k, 1.0, broad.y * k)), t.origin), mm.get_instance_custom_data(i)])
		var mat := folk_mat(kind)
		if tex != null:
			mat.set_shader_parameter("ways", tex)
			mat.set_shader_parameter("rows", float(ways.size()))
		mat.set_shader_parameter("hide_from", near * 0.85)
		mat.set_shader_parameter("hide_to", near)
		var mmi := _put_multi(parent, mm, Vector3.ZERO, mat, 0.0, 0.0, false)
		mmi.name = "Folk_" + kind
		mmi.custom_aabb = AABB(Vector3(-reach, -2, -reach), Vector3(reach * 2.0, 40, reach * 2.0))
		if go == 0:      # all in their places (a paddock, a coop): drawn only when these are in the picture
			var box := AABB(stand[0][0], Vector3.ZERO)
			for q in stand:
				box = box.expand(q[0])
			mmi.custom_aabb = box.grow(2.5)
	if shades.is_empty() or GameSettings.quality != "high":
		return
	var quad := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, -0.14), Vector3(0.5, 0, -0.14), Vector3(0.5, 0, 0.86), Vector3(-0.5, 0, 0.86)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.use_custom_data = true
	sm.mesh = quad
	sm.instance_count = shades.size()
	for i in shades.size():
		sm.set_instance_transform(i, shades[i][0])
		sm.set_instance_custom_data(i, shades[i][1])
	var smat := ShaderMaterial.new()
	smat.shader = load("res://shaders/folk_shade.gdshader")
	if tex != null:
		smat.set_shader_parameter("ways", tex)
		smat.set_shader_parameter("rows", float(ways.size()))
	smat.set_shader_parameter("away", away.normalized())
	smat.set_shader_parameter("still", 1.0 if GameSettings.reduce_motion else 0.0)
	smat.set_shader_parameter("hide_to", near)
	var smi := _put_multi(parent, sm, Vector3.ZERO, smat, 0.0, 0.0, false)
	smi.name = "FolkShade"
	smi.custom_aabb = AABB(Vector3(-reach, -2, -reach), Vector3(reach * 2.0, 40, reach * 2.0))


## Beasts at grass on the island (paint_world.py): {kind: [[place, turn, grazing, size]]}.
static func _herds(r: Resource) -> Dictionary:
	var out := {}
	for h: Array in (r.get_meta("herds") if r.has_meta("herds") else []):
		if h[0] == "dog":      # (a kind of its own for a dozen of them: a draw too many)
			continue
		if not out.has(h[0]):
			out[h[0]] = []
		out[h[0]].append([Vector3(h[1], h[2], h[3]), h[4], 3, h[5]])
	return out


## [the texture of the ways, one entry a stretch of 14 m, how far they reach]
static func _ways_tex(ways: Array) -> Array:
	var img := Image.create(64, ways.size(), false, Image.FORMAT_RGBAF)
	var reach := 0.0
	var weight := []
	for j in ways.size():
		for i in 64:
			var p: Array = ways[j]["pts"][i]
			img.set_pixel(i, j, Color(p[0], p[1], p[2], ways[j]["len"]))
			reach = maxf(reach, maxf(absf(p[0]), absf(p[2])))
		for q in maxi(1, int(float(ways[j]["len"]) / 14.0)):
			weight.append(j)
	return [ImageTexture.create_from_image(img), weight, reach]


## Ox carts on the roads (road_life.gdshader) going to and fro, two draws, no script.
## ways = [{len, pts: 64 x [x, y, z]}, ...]; near = metres to where they are drawn; big = people a little larger than life.
static func road_life(parent: Node3D, ways: Array, carts: int, near: float = 100.0, big: float = 0.62) -> void:
	if ways.is_empty() or carts == 0:
		return
	var w := _ways_tex(ways)
	var reach: float = w[2]
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	for kind in ["oxcart", "ox"]:
		rng.seed = 88
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = kind == "oxcart"
		mm.use_custom_data = true
		mm.mesh = kit("oxcart") if kind == "oxcart" else folk_mesh("ox")
		mm.instance_count = carts
		for i in carts:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * big * 0.95), Vector3.ZERO))
			if kind == "oxcart":
				mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(w[1][rng.randi() % w[1].size()], rng.randf(), rng.randf_range(0.85, 1.15) * 0.8 * big / 0.9,
					rng.randf_range(0.25, 0.85) * (1.0 if rng.randf() < 0.5 else -1.0) * 0.35))
		var mat: ShaderMaterial
		if kind == "ox":
			mat = folk_mat("ox")
			mat.set_shader_parameter("ahead", 1.0)
		else:
			mat = ShaderMaterial.new()
			mat.shader = load("res://shaders/road_life.gdshader")
			mat.set_shader_parameter("albedo_arr", load(NAT + "T_PropArray.png"))
			mat.set_shader_parameter("stride", 0.0)
		mat.set_shader_parameter("ways", w[0])
		mat.set_shader_parameter("rows", float(ways.size()))
		mat.set_shader_parameter("hide_from", near * 0.85)
		mat.set_shader_parameter("hide_to", near)
		var mmi := _put_multi(parent, mm, Vector3.ZERO, mat, 0.0, 300.0, false)
		mmi.name = "RoadLife"
		mmi.custom_aabb = AABB(Vector3(-reach, -2, -reach), Vector3(reach * 2.0, 40, reach * 2.0))


## Trees placed by a scene of its own (battle, city). kinds: 0 pine, 1 oak. cols tint the leaves (around white), snow
## (0..1) whitens their tops. Split into a grid of chunks so the ones off screen are culled.
const TREE_CHUNK := 64.0
const LEAF := [Color(0.62, 0.92, 0.56), Color(0.86, 1.1, 0.40)]


static func forest(xforms: Array[Transform3D], cols: PackedColorArray, kinds: PackedByteArray,
		snow: PackedFloat32Array) -> Node3D:
	var root := Node3D.new()
	root.name = "Forest"
	var chunks := {}
	for i in xforms.size():
		var o := xforms[i].origin
		var key := Vector3i(floori(o.x / TREE_CHUNK), kinds[i], floori(o.z / TREE_CHUNK))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(i)
	for key in chunks:
		var ids: Array = chunks[key]
		var k: int = key.y
		# the chunk node sits at the chunk centre, so its visibility range is measured from there
		var centre := Vector3((key.x + 0.5) * TREE_CHUNK, 0.0, (key.z + 0.5) * TREE_CHUNK)
		for lod in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = kit(["pine0", "oak0"][k] if lod == 0 else ["pine_far", "oak_far"][k])
			mm.instance_count = ids.size()
			for j in ids.size():
				var i: int = ids[j]
				var t: Transform3D = xforms[i]
				t.origin -= centre
				mm.set_instance_transform(j, t)
				mm.set_instance_color(j, cols[i] * LEAF[k])
				mm.set_instance_custom_data(j, Color(snow[i], fposmod(i * 0.37, 1.0), 0, 0))
			_put_multi(root, mm, centre, nat_mat("tree"), TREE_FAR_AT if lod == 1 else 0.0, TREE_FAR_AT if lod == 0 else 0.0, lod == 0)
	return root


## Small things on the ground of a scene of its own (the battlefield): grass tufts and reeds, flowers, rocks.
## lists = [[transforms, colours] for tufts, flowers, rocks]. One MultiMesh per kind and chunk, drawn only up close;
## Low quality keeps the rocks.
const DRESS_FAR := 115.0
const DRESS_CHUNK := 80.0


static func dressing(lists: Array) -> Node3D:
	var root := Node3D.new()
	root.name = "Dressing"
	for k in 3:
		if k < 2 and GameSettings.quality != "high":
			continue
		var xf: Array = lists[k][0]
		var chunks := {}
		for i in xf.size():
			var o: Vector3 = xf[i].origin
			var key := Vector2i(floori(o.x / DRESS_CHUNK), floori(o.z / DRESS_CHUNK))
			if not chunks.has(key):
				chunks[key] = []
			chunks[key].append(i)
		for key in chunks:
			var ids: Array = chunks[key]
			var centre := Vector3((key.x + 0.5) * DRESS_CHUNK, 0.0, (key.y + 0.5) * DRESS_CHUNK)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = kit("cover" if k < 2 else "boulder0")
			mm.instance_count = ids.size()
			for j in ids.size():
				var t: Transform3D = xf[ids[j]]
				t.origin -= centre
				var c: Color = lists[k][1][ids[j]]
				var cell := 0.0
				if k == 0:
					t.basis = t.basis * Basis.from_scale(Vector3(1.0, 0.72, 1.0))
					c = Color(c.r / 0.32, c.g / 0.43, c.b / 0.16)   # blades were a plain colour; the card has its own
					cell = 4.0 if c.g > c.r else 5.0
				elif k == 1:
					cell = 8.0 if c.b < 0.72 and c.r > 0.6 else 12.0
					c = Color(0.95, 0.97, 0.7)
				mm.set_instance_transform(j, t)
				mm.set_instance_color(j, c)
				mm.set_instance_custom_data(j, Color(0.0, 0.0, cell, 0.0))
			_put_multi(root, mm, centre, nat_mat("rock" if k == 2 else "cover"), 0.0, DRESS_FAR if k != 1 else 80.0, false)
	return root


## Black basalt spires with glowing tips for the Ember lands.
static func spires(xforms: Array[Transform3D], tint: Color = Color.WHITE, emit: float = 0.35,
		tex: String = "T_Obsidian") -> Node3D:
	var root := Node3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = 1.0
	c.height = 4.0
	c.radial_segments = 7
	c.rings = 2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = c
	mm.instance_count = xforms.size()
	for i in xforms.size():
		var t := xforms[i]
		t.origin += t.basis.y * 2.0
		mm.set_instance_transform(i, t)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = tmat(tex, 4.0, tint.lightened(0.15), emit * 1.5)
	root.add_child(mmi)
	return root


## Soft white cloud puffs drifting around the edge of the map, like the reference.
static func clouds(count: int, rng_seed: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.render_priority = 1   # over the sea, which is see-through too and has the same centre
	m.albedo_texture = UiSkin.fx("smoke")
	m.albedo_color = Color(1, 1, 1, 0.85)
	var mm := MultiMesh.new()   # every puff in one draw (they were 88)
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = count * 4
	for i in count:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(188.0, 228.0)
		var p := Vector3(cos(a) * rr, rng.randf_range(12, 26), sin(a) * rr)
		for k in 4:
			var s := rng.randf_range(14.0, 26.0)
			mm.set_instance_transform(i * 4 + k, Transform3D(Basis.from_scale(Vector3(s, s * 0.7, s)),
					p + Vector3(rng.randf_range(-9, 9), rng.randf_range(-2, 3), rng.randf_range(-5, 5))))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	return root


# -------------------------------------------------------------------------------------------- design-doc map pieces

static var _crystal_mat: ShaderMaterial
static var _crystal_mesh: ArrayMesh


## Hollow crystal growths: uneven prisms with cut tips, leaning out of one root, dark at the foot, a light inside. One mesh; scale it to its height in metres.
static func _crystals(parent: Node3D, pos: Vector3, h: float, rot_y: float, lean: Vector2 = Vector2.ZERO) -> void:
	if _crystal_mat == null:
		_crystal_mat = ShaderMaterial.new()
		_crystal_mat.shader = load("res://shaders/crystal.gdshader")
	if _crystal_mesh == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for i in 9:      # a great one, its young round it, splinters at the foot
			var tall := 1.0 if i == 0 else (rng.randf_range(0.42, 0.74) if i < 6 else rng.randf_range(0.16, 0.28))
			var rad := tall * (0.13 if i == 0 else rng.randf_range(0.11, 0.17))
			var a := TAU * i / 5.0 + rng.randf_range(-0.3, 0.3) + (0.5 if i > 5 else 0.0)
			var up := (Vector3.UP + Vector3(cos(a), 0, sin(a)) * (0.07 if i == 0 else rng.randf_range(0.30, 0.72) * (1.0 if i < 6 else 1.6))).normalized()
			var foot := Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else (0.09 if i < 6 else 0.20)) - up * 0.10
			var sx := up.cross(Vector3.FORWARD).normalized()
			var sz := sx.cross(up)
			var sides := 6 if i < 6 else 5
			var wide := []      # no regular prism: broad and narrow facets
			var turn := 0.0
			for q in sides:
				wide.append(turn)
				turn += rng.randf_range(0.6, 1.4)
			var rings := []
			for lv in 3:
				var ring := []
				for q in sides:
					var b: float = TAU * float(wide[q]) / turn
					var rr: float = rad * ([0.72, 1.0, 0.90][lv] as float)
					# the shoulder is cut at a slant, so no two tips match
					var y: float = [0.0, tall * 0.42, tall * (0.72 + 0.12 * cos(b + i * 2.0))][lv]
					ring.append(foot + up * y + (sx * cos(b) + sz * sin(b)) * rr)
				rings.append(ring)
			var tip := foot + up * tall + (sx * cos(i * 2.2) + sz * sin(i * 2.2)) * rad * 0.34
			var light := [Color(0, 0, 0), Color(0.45, 0, 0), Color(0.75, 0, 0), Color(1, 0, 0)]
			for q in sides:
				var n := (q + 1) % sides
				for lv in 2:
					for v in [[lv, q, 0.0], [lv + 1, q, 0.0], [lv + 1, n, 1.0], [lv, q, 0.0], [lv + 1, n, 1.0], [lv, n, 1.0]]:
						st.set_color(light[v[0]])
						st.set_uv(Vector2(v[2], 0))
						st.add_vertex(rings[v[0]][v[1]])
				for v in [[rings[2][q], 2, 0.0], [tip, 3, 0.5], [rings[2][n], 2, 1.0]]:
					st.set_color(light[v[1]])
					st.set_uv(Vector2(v[2], 0))
					st.add_vertex(v[0])
		st.generate_normals()
		_crystal_mesh = st.commit()
	_mesh(parent, _crystal_mesh, _crystal_mat, pos, rot_y, Vector3.ONE * h, lean)


## A Pass fortress (SM_PassFortress): a wall across the mountain notch with a gatehouse. Local +X runs along the
## wall, local +Z faces outward (toward the rim). The Hollow crystals ("hollow" child) show while the Hollow hold it.
static func pass_fortress(tier: int) -> Node3D:
	var root := Node3D.new()
	_model(root, "pass_fortress", "PassFortress", Vector3.ZERO, 1.0, 0.0, true)
	var hollow := Node3D.new()
	hollow.name = "hollow"
	root.add_child(hollow)
	_begin()
	for i in 4:
		var h := 2.2 + (i % 2) * 1.1 + tier * 0.3
		_crystals(hollow, Vector3([-7.4, -5.2, 5.4, 7.8][i], -0.1, 3.4 + 0.9 * sin(i * 2.4)), h, i * 1.3)
	_finish(hollow)
	return root


## A shrine of the Shrine ring (SM_Shrine: stepped platform, pillar ring, offering bowl) with its sacred flame.
static func shrine() -> Node3D:
	var root := Node3D.new()
	_model(root, "shrine", "Shrine")
	if GameSettings.quality != "high":
		return root   # its braziers burn in the model
	var f := FireCrown.new()
	f.flame_size = 0.3
	f.flame_count = 22
	f.emit_radius = 0.2
	f.with_light = false
	f.position = Vector3(0, 2.65, 0)
	f.visibility_range_end = SMOKE_FAR
	root.add_child(f)
	return root


## A Gate of the Godwell (SM_GodwellGate): a colossal arch with sealed doors and glowing runes. Local +Z faces outward.
static func gate() -> Node3D:
	var root := Node3D.new()
	_model(root, "godwell_gate", "GodwellGate")
	return root


## A Hollow lair (SM_HollowLair): a ring of jagged grey shards around cold pale-cyan crystals. Higher levels grow
## a few extra cyan shards outside the ring.
## The Behemoth raid lair: a wide Hollow lair ringed with tall crystals and today's Behemoth on top, slowly moving
## through its idle (the same rigged model the battle uses, so no extra files ship).
static func behemoth(id: String) -> Node3D:
	var root := Node3D.new()
	_model(root, "hollow_lair", "HollowLair", Vector3(0, 0.0, 0), 1.45, 0.0)
	_begin()
	for i in 7:
		var a := TAU * i / 7.0 + 0.2 * sin(i * 3.7)
		var h := 2.2 + 1.3 * float((i * 2) % 3)
		_crystals(root, Vector3(cos(a), 0, sin(a)) * (10.2 + 0.8 * sin(i * 5.1)) + Vector3(0, -0.2, 0), h, i * 2.1)
	_finish(root)
	var d: Dictionary = UnitDefs.look(id)   # a Behemoth that has not come yet: the Pass Guardian
	var path: String = d.get("sk", d.get("sm", ""))
	var boss: Node3D = scene(path).instantiate()
	boss.name = "boss"
	boss.scale = Vector3.ONE * 0.75
	boss.rotation.y = PI * 0.15
	boss.position = Vector3(0, 0.4 if d.get("float", "") == "" else 1.3, 3.2)
	root.add_child(boss)
	var ap: AnimationPlayer = boss.find_child("AnimationPlayer", true, false)
	RiggedUnit.stand(ap)
	return root


static func lair(level: int, rng_seed: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	# four kinds of lair: a crown of slabs, ribs over a pit, a drowned temple, a nest of thorns
	_model(root, "hollow_lair", "HollowLair" + ["", "B", "C", "D"][posmod(rng_seed, 4)], Vector3.ZERO, 1.0, [0.0, 0.6, -0.6, 0.3, -0.3][rng.randi() % 5])
	if level > 4 and GameSettings.quality == "high":      # (a draw for each lair: the four kinds tell them apart now)
		_begin()
		for i in mini(level - 3, 6):
			var a := rng.randf() * TAU
			_crystals(root, Vector3(cos(a), 0, sin(a)) * 6.6 + Vector3(0, -0.15, 0), rng.randf_range(1.4, 2.6),
					rng.randf() * TAU)
		_finish(root)
	return root
