class_name MapProps
extends RefCounted
## World map structures built from simple shapes, styled after the reference (stone walls, red roofs, banners,
## red tents, crystal clusters...). They are stand-ins: each builder returns one Node3D, so a finished model from
## Tripo can replace it later without touching the rest of the map.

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
	_cyl(parent, 0.06, 0.07, h, mat(Color(0.3, 0.22, 0.15)), pos + Vector3(0, h * 0.5, 0), 6)
	_box(parent, Vector3(0.05, 1.1, 0.75), mat(team_col, 0.7), pos + Vector3(0, h - 0.65, 0.4))


static var _scenes := {}


## Loads a scene once and keeps it (otherwise it is freed and re-read from disk between uses).
static func scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


static func _seed(parent: Node3D, scl: float, pos: Vector3) -> Node3D:
	var ps := scene(SEED_SCENE)
	var u: Node3D = ps.instantiate()
	u.position = pos
	u.scale = Vector3.ONE * scl
	parent.add_child(u)
	return u


# -------------------------------------------------------------------------------------------------- city

## Walled stone town with red roofs and the Ember Seed on its altar in the square. team 0 = blue banners.
static func city(team: int, rng_seed: int) -> Node3D:
	var root := Node3D.new()
	_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var stone := mat(Color(0.6, 0.57, 0.52))
	var dark := mat(Color(0.45, 0.42, 0.39))
	var roof := mat(Color(0.62, 0.22, 0.14))
	var plaster := mat(Color(0.82, 0.76, 0.64))
	var tc := BLUE if team == 0 else RED
	_cyl(root, 9.6, 9.8, 0.3, mat(Color(0.52, 0.47, 0.4)), Vector3(0, 0.1, 0), 24)  # paved ground
	# wall ring with a gate on the south and the north side
	var segs := 20
	var rad := 9.2
	for i in segs:
		var a := TAU * (i + 0.5) / segs
		var gate := absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.2 or absf(wrapf(a + PI * 0.5, -PI, PI)) < 0.2
		if gate:
			continue
		var p := Vector3(cos(a), 0, sin(a)) * rad
		var seg_len := TAU * rad / segs + 0.15
		_box(root, Vector3(seg_len, 2.2, 0.9), stone, p + Vector3(0, 1.1, 0), -a + PI * 0.5)
		_box(root, Vector3(seg_len, 0.35, 1.1), dark, p + Vector3(0, 2.3, 0), -a + PI * 0.5)
	# towers, banners on four of them
	for i in 6:
		var a := TAU * i / 6.0 + 0.26
		var p := Vector3(cos(a), 0, sin(a)) * rad
		_cyl(root, 1.05, 1.2, 3.8, stone, p + Vector3(0, 1.9, 0), 10)
		_cyl(root, 0.0, 1.35, 1.6, roof, p + Vector3(0, 4.6, 0), 10)
		if i % 2 == 0:
			_banner(root, p + Vector3(0, 3.8, 0), tc, 2.6)
	# gatehouses
	for side in [-1.0, 1.0]:
		var g := Vector3(0, 0, side * rad)
		_box(root, Vector3(0.9, 3.0, 1.3), stone, g + Vector3(-1.6, 1.5, 0))
		_box(root, Vector3(0.9, 3.0, 1.3), stone, g + Vector3(1.6, 1.5, 0))
		_box(root, Vector3(4.1, 0.8, 1.4), dark, g + Vector3(0, 3.2, 0))
	# houses between the square and the wall, keeping the gate streets clear
	var placed := 0
	var tries := 0
	while placed < 16 and tries < 200:
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(4.0, 7.4)
		var p := Vector3(cos(a), 0, sin(a)) * r
		if absf(p.x) < 1.8:
			continue  # street from gate to gate
		var w := rng.randf_range(1.6, 2.4)
		var d := rng.randf_range(1.4, 2.0)
		var h := rng.randf_range(1.3, 2.1)
		var face := -a + PI * 0.5
		_box(root, Vector3(w, h, d), plaster if rng.randf() < 0.6 else stone, p + Vector3(0, h * 0.5 + 0.2, 0), face)
		_roof(root, Vector3(w + 0.3, 1.0, d + 0.3), roof, p + Vector3(0, h + 0.7, 0), face)
		placed += 1
	_finish(root)
	# the square: altar with the Ember Seed (its lava cracks glow; no extra light, phones get few)
	_seed(root, 1.6, Vector3(0, 0.25, 0))
	return root


# -------------------------------------------------------------------------------------------------- camp

## Enemy war camp: palisade, red tents, campfire, banners (more tents and banners with level).
static func camp(level: int, rng_seed: int) -> Node3D:
	var root := Node3D.new()
	_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var wood := mat(Color(0.42, 0.29, 0.17))
	var cloth := mat(Color(0.66, 0.13, 0.1), 0.9)
	var cloth2 := mat(Color(0.52, 0.42, 0.3), 0.9)
	_cyl(root, 6.0, 6.2, 0.15, mat(Color(0.45, 0.36, 0.25)), Vector3(0, 0.05, 0), 20)
	var posts := 34
	for i in posts:
		var a := TAU * i / posts
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.22:
			continue  # entrance facing south
		var p := Vector3(cos(a), 0, sin(a)) * 5.8
		var h := rng.randf_range(1.5, 1.9)
		_cyl(root, 0.16, 0.19, h, wood, p + Vector3(0, h * 0.5, 0), 6)
		_cyl(root, 0.0, 0.17, 0.35, wood, p + Vector3(0, h + 0.17, 0), 6)
	var tents := 2 + level
	for i in tents:
		var a := TAU * i / tents + 0.4
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.6, 3.6)
		var s := rng.randf_range(1.6, 2.2)
		if i % 2 == 0:
			_cyl(root, 0.0, s * 0.8, s * 1.1, cloth, p + Vector3(0, s * 0.55, 0), 8)  # round tent
		else:
			_roof(root, Vector3(s * 1.3, s * 0.9, s * 1.6), cloth if i % 3 else cloth2, p + Vector3(0, s * 0.45, 0), a)
	# campfire with live flames
	_cyl(root, 0.5, 0.6, 0.2, mat(Color(0.3, 0.3, 0.3)), Vector3(0, 0.1, 0), 8)
	for i in mini(level, 3):
		_banner(root, Vector3(-1.2 + i * 1.2, 0, -4.6), RED, 3.2 + level * 0.3)
	_finish(root)
	var f := FireCrown.new()
	f.flame_size = 0.35
	f.flame_count = 24
	f.emit_radius = 0.25
	f.with_light = false
	f.position = Vector3(0, 0.3, 0)
	root.add_child(f)
	return root


# -------------------------------------------------------------------------------------------------- fields

static func field(res: String, rng_seed: int) -> Node3D:
	var root := Node3D.new()
	_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	match res:
		"grain":
			var wheat := mat(Color(0.86, 0.68, 0.22), 0.95)
			var soil := mat(Color(0.42, 0.32, 0.2))
			for i in 4:
				var p := Vector3((i % 2) * 5.2 - 2.6, 0, (i / 2) * 4.6 - 2.3)
				_box(root, Vector3(4.6, 0.2, 4.0), soil, p + Vector3(0, 0.08, 0))
				for row in 5:
					_box(root, Vector3(4.2, 0.55, 0.5), wheat, p + Vector3(0, 0.35, -1.6 + row * 0.8))
			_box(root, Vector3(2.2, 1.6, 1.8), mat(Color(0.55, 0.36, 0.22)), Vector3(5.8, 0.8, 2.5))
			_roof(root, Vector3(2.5, 1.0, 2.1), mat(Color(0.62, 0.22, 0.14)), Vector3(5.8, 2.1, 2.5), 0.0)
		"timber":
			for i in 22:
				var a := rng.randf() * TAU
				var r := sqrt(rng.randf()) * 6.0
				_pine(root, Vector3(cos(a) * r, 0, sin(a) * r), rng.randf_range(0.8, 1.3), Color(0.16, 0.36, 0.16))
			for i in 4:  # log pile
				_cyl(root, 0.22, 0.22, 2.4, mat(Color(0.5, 0.34, 0.2)), Vector3(6.4, 0.25 + (i / 3) * 0.4, 1.5 + (i % 3) * 0.45),
						8, Vector2(0, PI * 0.5))
		"stone":
			var rock := mat(Color(0.6, 0.6, 0.62))
			var rock2 := mat(Color(0.5, 0.5, 0.53))
			for i in 14:
				var a := rng.randf() * TAU
				var r := sqrt(rng.randf()) * 5.5
				var s := rng.randf_range(0.7, 1.8)
				_rock(root, rock if i % 2 else rock2, Vector3(cos(a) * r, s * 0.35, sin(a) * r), rng.randf() * TAU,
						Vector3(s, s * rng.randf_range(0.6, 1.0), s * rng.randf_range(0.8, 1.2)),
						Vector2(rng.randf_range(-0.3, 0.3), 0))
			# wooden crane over the pit
			var wood := mat(Color(0.42, 0.29, 0.17))
			_box(root, Vector3(0.25, 3.5, 0.25), wood, Vector3(-4.5, 1.75, -3.5))
			_box(root, Vector3(3.2, 0.2, 0.2), wood, Vector3(-3.2, 3.4, -3.5), 0.0, Vector2(0, -0.2))
		"ore":
			var rock := mat(Color(0.36, 0.34, 0.33))
			var ore := mat(Color(0.62, 0.38, 0.2), 0.5)
			var wood := mat(Color(0.42, 0.29, 0.17))
			_rock(root, rock, Vector3(0, 0.6, -1.0), 0.3, Vector3(5.5, 2.6, 4.2), Vector2.ZERO)
			_box(root, Vector3(2.2, 2.4, 1.0), mat(Color(0.08, 0.07, 0.07)), Vector3(0, 1.2, 2.9))  # tunnel mouth
			_box(root, Vector3(0.35, 2.8, 0.35), wood, Vector3(-1.3, 1.4, 3.3))
			_box(root, Vector3(0.35, 2.8, 0.35), wood, Vector3(1.3, 1.4, 3.3))
			_box(root, Vector3(3.2, 0.35, 0.45), wood, Vector3(0, 2.8, 3.3))
			for i in 6:
				_box(root, Vector3(1.6, 0.08, 0.2), wood, Vector3(0, 0.05, 4.0 + i * 0.6))  # rail sleepers
			_box(root, Vector3(1.3, 0.8, 1.6), mat(Color(0.3, 0.3, 0.32)), Vector3(0, 0.55, 6.2))  # cart
			for i in 7:
				var a := rng.randf() * TAU
				_rock(root, ore if i % 2 == 0 else rock, Vector3(3.0 + cos(a) * 1.2, 0.3, 4.0 + sin(a) * 1.2),
						rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.4, 0.8), Vector2.ZERO)
		"ember":
			var crystal := mat(Color(1.0, 0.45, 0.08), 0.3, 1.3)
			var base := mat(Color(0.18, 0.14, 0.13))
			for i in 11:
				var a := rng.randf() * TAU
				var r := sqrt(rng.randf()) * 4.5
				var h := rng.randf_range(1.2, 3.2)
				_cyl(root, 0.0, h * 0.28, h, crystal, Vector3(cos(a) * r, h * 0.42, sin(a) * r), 6,
						Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35)), rng.randf() * TAU)
				_cyl(root, 0.6, 0.8, 0.4, base, Vector3(cos(a) * r, 0.15, sin(a) * r), 6)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.45, 0.1)
			l.light_energy = 2.5
			l.omni_range = 9.0
			l.position = Vector3(0, 2.0, 0)
			root.add_child(l)
	_finish(root)
	return root


static func _pine(parent: Node3D, p: Vector3, s: float, col: Color) -> void:
	_cyl(parent, 0.12 * s, 0.18 * s, 1.0 * s, mat(Color(0.36, 0.25, 0.16)), p + Vector3(0, 0.5 * s, 0), 6)
	_cyl(parent, 0.0, 1.0 * s, 1.9 * s, mat(col), p + Vector3(0, 1.75 * s, 0), 7)
	_cyl(parent, 0.0, 0.75 * s, 1.5 * s, mat(col.lightened(0.08)), p + Vector3(0, 2.55 * s, 0), 7)


# -------------------------------------------------------------------------------------------------- temple

## The Ember Sanctum on its plateau: broken temple ring, four great arches, stairs on the four roads, and the
## giant Ember Seed on its altar in the middle.
static func temple(ground_h: float, plateau_h: float, plateau_r: float) -> Node3D:
	var root := Node3D.new()
	_begin()
	var stone := mat(Color(0.5, 0.47, 0.43))
	var dark := mat(Color(0.36, 0.33, 0.31))
	# broken ring wall
	var segs := 28
	for i in segs:
		var a := TAU * (i + 0.5) / segs
		var near_road := false
		for k in 4:
			if absf(wrapf(a - k * PI * 0.5, -PI, PI)) < 0.22:
				near_road = true
		if near_road or i % 5 == 3:
			continue
		var p := Vector3(cos(a), 0, sin(a)) * (plateau_r - 1.0)
		var h := 1.4 + 1.2 * absf(sin(i * 2.7))
		_box(root, Vector3(2.9, h, 1.0), stone if i % 2 else dark, p + Vector3(0, h * 0.5, 0), -a + PI * 0.5)
	# four great arches over the stairs
	for k in 4:
		var a := k * PI * 0.5
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var p := out * (plateau_r - 1.5)
		for s in [-1.0, 1.0]:
			_box(root, Vector3(1.3, 7.0, 1.3), stone, p + side * 3.0 * s + Vector3(0, 3.5, 0), -a)
		_box(root, Vector3(1.5, 1.1, 8.2), dark, p + Vector3(0, 7.4, 0), -a)
		# stairs down to the road
		var drop := plateau_h - ground_h
		var steps := 8
		for st in steps:
			var t := (st + 1.0) / steps
			_box(root, Vector3(1.4, 0.4, 5.0), stone, out * (plateau_r + t * 6.0 - 0.6) + Vector3(0, -drop * t + 0.1, 0), -a)
	# dais and the giant seed
	_cyl(root, 5.2, 5.8, 0.8, stone, Vector3(0, 0.4, 0), 16)
	_cyl(root, 3.6, 4.2, 0.8, dark, Vector3(0, 1.2, 0), 16)
	_finish(root)
	_seed(root, 4.6, Vector3(0, 1.6, 0))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.48, 0.12)
	l.light_energy = 5.0
	l.omni_range = 26.0
	l.position = Vector3(0, 8.0, 0)
	root.add_child(l)
	return root


static func ruin(rng_seed: int) -> Node3D:
	var root := Node3D.new()
	_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var stone := mat(Color(0.52, 0.52, 0.48))
	for i in 7:
		var a := TAU * i / 7.0
		var h := rng.randf_range(1.0, 4.5)
		_cyl(root, 0.45, 0.55, h, stone, Vector3(cos(a), 0, sin(a)) * 3.6 + Vector3(0, h * 0.5, 0), 8)
	_box(root, Vector3(3.0, 2.2, 2.2), stone, Vector3(0, 1.1, 0))
	_roof(root, Vector3(3.4, 1.4, 2.6), mat(Color(0.4, 0.4, 0.38)), Vector3(0, 2.9, 0), 0.0)
	_finish(root)
	return root


# -------------------------------------------------------------------------------------------------- nature

## Scattered pines (MultiMesh: two draw calls for the whole map). xforms: transforms on the ground.
static func forest(xforms: Array[Transform3D], cols: PackedColorArray) -> Node3D:
	var root := Node3D.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.18
	trunk.height = 1.0
	trunk.radial_segments = 5
	trunk.rings = 1
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.0
	crown.height = 2.6
	crown.radial_segments = 7
	crown.rings = 1
	var cmat := StandardMaterial3D.new()
	cmat.vertex_color_use_as_albedo = true
	cmat.vertex_color_is_srgb = true
	cmat.roughness = 0.9
	for part in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = part == 1
		mm.mesh = trunk if part == 0 else crown
		mm.instance_count = xforms.size()
		for i in xforms.size():
			var t := xforms[i]
			t.origin += t.basis.y * (0.5 if part == 0 else 1.9)
			mm.set_instance_transform(i, t)
			if part == 1:
				mm.set_instance_color(i, cols[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat(Color(0.36, 0.25, 0.16)) if part == 0 else cmat
		root.add_child(mmi)
	return root


## Black basalt spires with glowing tips for the Ember lands.
static func spires(xforms: Array[Transform3D]) -> Node3D:
	var root := Node3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = 1.0
	c.height = 4.0
	c.radial_segments = 6
	c.rings = 1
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
	mmi.material_override = mat(Color(0.14, 0.11, 0.1))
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
	m.albedo_texture = FireCrown._soft_dot()
	m.albedo_color = Color(1, 1, 1, 0.85)
	for i in count:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(188.0, 228.0)
		var p := Vector3(cos(a) * rr, rng.randf_range(12, 26), sin(a) * rr)
		for k in 4:
			var q := QuadMesh.new()
			var s := rng.randf_range(14.0, 26.0)
			q.size = Vector2(s, s * 0.7)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.material_override = m
			mi.position = p + Vector3(rng.randf_range(-9, 9), rng.randf_range(-2, 3), rng.randf_range(-5, 5))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
	return root


# -------------------------------------------------------------------------------------------- design-doc map pieces

## A Pass fortress: a wall across the mountain notch with a gatehouse. Local +X runs along the wall,
## local +Z faces outward (toward the rim). The Hollow crystals ("hollow" child) show while the Hollow hold it.
static func pass_fortress(tier: int) -> Node3D:
	var root := Node3D.new()
	_begin()
	var stone := mat(Color(0.5, 0.48, 0.45) if tier == 1 else Color(0.4, 0.38, 0.37))
	var dark := mat(Color(0.3, 0.3, 0.32))
	var slate := mat(Color(0.24, 0.25, 0.3))
	for side in [-1.0, 1.0]:
		_box(root, Vector3(9.0, 5.0, 2.6), stone, Vector3(side * 8.0, 2.5, 0))
		_box(root, Vector3(9.4, 0.6, 3.0), dark, Vector3(side * 8.0, 5.2, 0))
		_cyl(root, 1.7, 1.9, 8.0, stone, Vector3(side * 3.4, 4.0, 0), 10)
		_cyl(root, 0.0, 2.1, 2.6, slate, Vector3(side * 3.4, 9.3, 0), 10)
		_cyl(root, 1.5, 1.7, 6.5, stone, Vector3(side * 12.8, 3.25, 0), 10)
		_cyl(root, 0.0, 1.9, 2.2, slate, Vector3(side * 12.8, 7.6, 0), 10)
	_box(root, Vector3(5.0, 1.6, 2.8), dark, Vector3(0, 6.6, 0))           # over the gate
	_box(root, Vector3(4.6, 4.0, 0.4), mat(Color(0.35, 0.24, 0.15)), Vector3(0, 2.0, 0.2))  # the gate doors
	_finish(root)
	var hollow := Node3D.new()
	hollow.name = "hollow"
	root.add_child(hollow)
	_begin()
	var cyan := mat(Color(0.45, 0.9, 1.0), 0.3, 1.6)
	for i in 5:
		var h := 1.5 + (i % 3) * 0.8
		_cyl(hollow, 0.0, h * 0.25, h, cyan, Vector3(-4.0 + i * 2.0, h * 0.4, 3.2), 6,
				Vector2(0.25 * sin(i * 2.1), 0.3 * cos(i * 1.7)), i * 1.3)
	_finish(hollow)
	return root


## A shrine of the Shrine ring: a stepped round platform, a ring of slim pillars and an offering bowl with a
## sacred flame (gold: Faith).
static func shrine() -> Node3D:
	var root := Node3D.new()
	_begin()
	var stone := mat(Color(0.74, 0.72, 0.68))
	var gold := mat(Color(0.85, 0.66, 0.25), 0.4)
	_cyl(root, 4.8, 5.0, 0.4, stone, Vector3(0, 0.2, 0), 20)
	_cyl(root, 4.0, 4.2, 0.4, stone, Vector3(0, 0.6, 0), 20)
	_cyl(root, 3.4, 3.6, 0.4, stone, Vector3(0, 1.0, 0), 20)
	for i in 6:
		var a := TAU * i / 6.0
		var p := Vector3(cos(a), 0, sin(a)) * 2.9
		_cyl(root, 0.28, 0.32, 4.2, stone, p + Vector3(0, 3.3, 0), 8)
		_box(root, Vector3(0.8, 0.3, 0.8), gold, p + Vector3(0, 5.5, 0))
	for i in 12:  # the open ring on top
		var a := TAU * (i + 0.5) / 12.0
		_box(root, Vector3(1.6, 0.35, 0.5), stone, Vector3(cos(a), 0, sin(a)) * 2.9 + Vector3(0, 5.75, 0), -a + PI * 0.5)
	_cyl(root, 0.5, 0.6, 1.3, stone, Vector3(0, 1.85, 0), 10)
	_cyl(root, 0.9, 0.5, 0.35, gold, Vector3(0, 2.6, 0), 12)
	_finish(root)
	var f := FireCrown.new()
	f.flame_size = 0.3
	f.flame_count = 22
	f.emit_radius = 0.2
	f.with_light = false
	f.position = Vector3(0, 2.8, 0)
	root.add_child(f)
	return root


## A Gate of the Godwell: a colossal arch with sealed stone doors and glowing runes. Local +Z faces outward.
static func gate() -> Node3D:
	var root := Node3D.new()
	_begin()
	var stone := mat(Color(0.34, 0.32, 0.31))
	var rune := mat(Color(1.0, 0.5, 0.12), 0.4, 1.8)
	_box(root, Vector3(10.0, 0.6, 5.0), stone, Vector3(0, 0.3, 0))
	_box(root, Vector3(8.6, 0.6, 4.2), stone, Vector3(0, 0.9, 0))
	for side in [-1.0, 1.0]:
		_box(root, Vector3(1.8, 11.0, 2.2), stone, Vector3(side * 3.4, 6.7, 0))
		_box(root, Vector3(0.25, 8.0, 0.1), rune, Vector3(side * 3.4, 6.2, 1.12))
	_box(root, Vector3(9.0, 1.8, 2.6), stone, Vector3(0, 12.9, 0))
	_box(root, Vector3(5.0, 10.0, 0.6), mat(Color(0.26, 0.24, 0.23)), Vector3(0, 6.2, 0))  # sealed doors
	_cyl(root, 1.2, 1.2, 0.15, rune, Vector3(0, 7.0, 0.35), 16, Vector2(PI * 0.5, 0))   # the seed mark
	_finish(root)
	return root


## A Hollow lair (stand-in until the Hollow models exist): cracked ash ground, jagged grey shards and a cluster
## of cold pale-cyan crystals. Higher levels grow more shards.
static func lair(level: int, rng_seed: int) -> Node3D:
	var root := Node3D.new()
	_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var ash := mat(Color(0.3, 0.3, 0.31))
	var shard := mat(Color(0.42, 0.42, 0.44))
	var cyan := mat(Color(0.45, 0.9, 1.0), 0.3, 1.6)
	_cyl(root, 6.0, 6.3, 0.12, ash, Vector3(0, 0.05, 0), 20)
	var n := 8 + level
	for i in n:
		var a := TAU * i / n + rng.randf() * 0.3
		var h := rng.randf_range(1.5, 3.2 + level * 0.15)
		_cyl(root, 0.0, h * 0.28, h, shard, Vector3(cos(a), 0, sin(a)) * rng.randf_range(4.2, 5.6) + Vector3(0, h * 0.42, 0),
				5, Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)), rng.randf() * TAU)
	for i in 5 + level / 2:
		var a := rng.randf() * TAU
		var h := rng.randf_range(1.0, 2.6)
		_cyl(root, 0.0, h * 0.3, h, cyan, Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 1.8) + Vector3(0, h * 0.42, 0),
				6, Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35)), rng.randf() * TAU)
	_finish(root)
	return root
