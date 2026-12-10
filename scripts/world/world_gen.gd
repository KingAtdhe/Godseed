class_name WorldGen
extends RefCounted
## The GODSEED world map, generated deterministically (same island every run) from Saba's reference
## (docs/reference/world_map_ref_v1.png): an island in the sea, the Ember lands in the middle (black basalt cut by
## glowing lava channels) ringed by mountains with four passes, the Ember Sanctum on a plateau at the centre,
## a snowy highland in the north-west, a misty marsh in the south-west, green land around.
##
## Produces: the terrain mesh (vertex colours, alpha = lava glow), the road network, a walk grid (AStarGrid2D,
## roads are cheap) and the list of sites. Coordinates: Vector2(x, z) on the ground, -Z is north (up on screen).

const HALF := Vector2(150, 100)        # map spans x -150..150, z -100..100
const STEP := 1.5                      # terrain vertex spacing (m)
const ISLAND := Vector2(135, 88)       # coast ellipse radii
const CORE := Vector2(0, -8)           # Ember lands / Sanctum centre
const CORE_R := 40.0
const RING_R := 50.0                   # mountain ring around the Ember lands
const PLATEAU_R := 13.0
const PLATEAU_H := 5.5
const LAVA_Y := 0.9
const MARSH_Y := 0.28
const CELL := 3.0                      # walk grid cell (m)

## kind: city / camp / field / temple / ruin. team: 0 = player, 1 = rival lord. r = footprint radius.
const SITES := [
	{"id": "home", "kind": "city", "team": 0, "pos": Vector2(28, 70), "r": 11.0, "name": "Your city"},
	{"id": "hrafn", "kind": "city", "team": 1, "pos": Vector2(-95, -48), "r": 11.0, "name": "Lord Hrafn"},
	{"id": "vesna", "kind": "city", "team": 1, "pos": Vector2(88, -55), "r": 11.0, "name": "Lady Vesna"},
	{"id": "oren", "kind": "city", "team": 1, "pos": Vector2(108, 22), "r": 11.0, "name": "Lord Oren"},
	{"id": "mirel", "kind": "city", "team": 1, "pos": Vector2(-45, 66), "r": 11.0, "name": "Lady Mirel"},
	{"id": "sanctum", "kind": "temple", "pos": Vector2(0, -8), "r": 13.0, "name": "The Ember Sanctum"},
	{"id": "camp1", "kind": "camp", "level": 1, "pos": Vector2(50, 62), "r": 7.0},
	{"id": "camp2", "kind": "camp", "level": 1, "pos": Vector2(-8, 74), "r": 7.0},
	{"id": "camp3", "kind": "camp", "level": 2, "pos": Vector2(-82, 18), "r": 7.0},
	{"id": "camp4", "kind": "camp", "level": 2, "pos": Vector2(118, -8), "r": 7.0},
	{"id": "camp5", "kind": "camp", "level": 3, "pos": Vector2(42, -76), "r": 7.0},
	{"id": "camp6", "kind": "camp", "level": 3, "pos": Vector2(-50, -68), "r": 7.0},
	{"id": "camp7", "kind": "camp", "level": 4, "pos": Vector2(24, -22), "r": 7.0},
	{"id": "farm1", "kind": "field", "res": "food", "pos": Vector2(60, 34), "r": 6.5, "size": 1200},
	{"id": "farm2", "kind": "field", "res": "food", "pos": Vector2(-24, 58), "r": 6.5, "size": 1200},
	{"id": "farm3", "kind": "field", "res": "food", "pos": Vector2(92, 40), "r": 6.5, "size": 1600},
	{"id": "wood1", "kind": "field", "res": "wood", "pos": Vector2(-30, 40), "r": 6.5, "size": 1200},
	{"id": "wood2", "kind": "field", "res": "wood", "pos": Vector2(100, -32), "r": 6.5, "size": 1600},
	{"id": "wood3", "kind": "field", "res": "wood", "pos": Vector2(-112, -8), "r": 6.5, "size": 1600},
	{"id": "stone1", "kind": "field", "res": "stone", "pos": Vector2(52, -66), "r": 6.5, "size": 900},
	{"id": "stone2", "kind": "field", "res": "stone", "pos": Vector2(-80, -28), "r": 6.5, "size": 900},
	{"id": "stone3", "kind": "field", "res": "stone", "pos": Vector2(78, 56), "r": 6.5, "size": 900},
	{"id": "ember1", "kind": "field", "res": "ember", "pos": Vector2(-20, 4), "r": 6.0, "size": 500},
	{"id": "ember2", "kind": "field", "res": "ember", "pos": Vector2(20, 8), "r": 6.0, "size": 500},
	{"id": "ember3", "kind": "field", "res": "ember", "pos": Vector2(-8, -32), "r": 6.0, "size": 500},
	{"id": "shrine", "kind": "ruin", "pos": Vector2(-95, 52), "r": 5.0, "name": "Drowned Shrine"},
	{"id": "ruins", "kind": "ruin", "pos": Vector2(66, -66), "r": 5.0, "name": "Old Watch Ruins"},
]

var nx := 0
var nz := 0
var heights := PackedFloat32Array()
var glow := PackedFloat32Array()       # lava glow per vertex (0..1)
var road_d := PackedFloat32Array()     # distance to the nearest road per vertex
var roads: Array[PackedVector2Array] = []
var grid := AStarGrid2D.new()
var gw := 0
var gh := 0

var _n_hill := FastNoiseLite.new()
var _n_coast := FastNoiseLite.new()
var _n_ridge := FastNoiseLite.new()
var _n_lava := FastNoiseLite.new()
var _n_col := FastNoiseLite.new()


func _init() -> void:
	_n_hill.seed = 11
	_n_hill.frequency = 0.02
	_n_coast.seed = 12
	_n_coast.frequency = 0.012
	_n_ridge.seed = 13
	_n_ridge.frequency = 0.035
	_n_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_n_ridge.fractal_octaves = 4
	_n_lava.seed = 14
	_n_lava.frequency = 0.022
	_n_col.seed = 15
	_n_col.frequency = 0.05
	nx = int(HALF.x * 2.0 / STEP) + 1
	nz = int(HALF.y * 2.0 / STEP) + 1
	_build_roads()
	_build_heights()
	_build_grid()


static func site(id: String) -> Dictionary:
	for s in SITES:
		if s["id"] == id:
			return s
	return {}


# ------------------------------------------------------------------------------------------------------ shape

static func _ss(a: float, b: float, v: float) -> float:
	var t := clampf((v - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _island(x: float, z: float) -> float:
	var e := sqrt(pow(x / ISLAND.x, 2.0) + pow(z / ISLAND.y, 2.0))
	return 1.0 - e + _n_coast.get_noise_2d(x, z) * 0.11


func snow_mask(x: float, z: float) -> float:
	return _ss(-46.0, -68.0, x) * _ss(-20.0, -40.0, z)


func marsh_mask(x: float, z: float) -> float:
	return _ss(-50.0, -68.0, x) * _ss(14.0, 30.0, z)


func core_mask(x: float, z: float) -> float:
	return 1.0 - _ss(CORE_R - 6.0, CORE_R + 2.0, Vector2(x, z).distance_to(CORE))


func biome_at(p: Vector2) -> String:
	if core_mask(p.x, p.y) > 0.5:
		return "ember"
	if snow_mask(p.x, p.y) > 0.5:
		return "snow"
	if marsh_mask(p.x, p.y) > 0.5:
		return "marsh"
	return "grass"


## Raw height. ground = true leaves out mountains and lava channels (the level roads and sites sit at).
func _raw(x: float, z: float, ground: bool) -> Array:
	var land := _island(x, z)
	var g := 0.0
	if land <= 0.0:
		return [lerpf(-0.6, -7.0, clampf(-land * 5.0, 0.0, 1.0)), 0.0]
	var h := 2.0 * _ss(0.0, 0.045, land) - 0.6 * (1.0 - _ss(0.0, 0.02, land))
	h += _n_hill.get_noise_2d(x, z) * 1.1 * _ss(0.04, 0.2, land)
	var r := Vector2(x, z).distance_to(CORE)
	if not ground:
		# mountain ring around the Ember lands: irregular, wider and narrower
		var ang := atan2(z - CORE.y, x - CORE.x)
		var rr := RING_R + sin(ang * 3.0 + 0.7) * 3.0 + _n_coast.get_noise_1d(ang * 40.0) * 4.0
		var ring := exp(-pow((r - rr) / (6.0 + 2.0 * sin(ang * 5.0)), 2.0))
		h += ring * (8.0 + 8.0 * absf(_n_ridge.get_noise_2d(x, z)))
		# north-east coastal range
		var ne := _seg_dist(Vector2(x, z), Vector2(60, -84), Vector2(124, -34))
		h += exp(-pow(ne / 7.0, 2.0)) * (6.0 + 6.0 * absf(_n_ridge.get_noise_2d(x + 40.0, z)))
	# snowy highland: raised, with peaks
	var sn := snow_mask(x, z)
	h += sn * 2.5
	if not ground:
		h += sn * maxf(0.0, _n_ridge.get_noise_2d(x * 0.8, z * 0.8) + 0.2) * 14.0 * _ss(0.0, 0.08, land)
	# marsh: low, with pools under the marsh water
	var ma := marsh_mask(x, z)
	h = lerpf(h, 0.42 + _n_hill.get_noise_2d(x * 2.0, z * 2.0) * 0.45, ma * _ss(0.03, 0.1, land))
	# Ember lands: black basalt plain cut by lava channels
	var co := core_mask(x, z)
	if co > 0.0:
		var inner := 1.75 + _n_hill.get_noise_2d(x * 1.5, z * 1.5) * 0.35
		var c := absf(_n_lava.get_noise_2d(x, z))
		var ch := 1.0 - _ss(0.035, 0.085, c)
		g = (1.0 - _ss(0.05, 0.16, c)) * co
		if not ground:
			inner -= ch * 1.45
		h = lerpf(h, inner, co)
	# Sanctum plateau
	var pt := 1.0 - _ss(PLATEAU_R - 2.0, PLATEAU_R + 2.0, r)
	h = lerpf(h, PLATEAU_H, pt)
	g *= 1.0 - pt
	return [h, g]


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ------------------------------------------------------------------------------------------------------ roads

func _build_roads() -> void:
	# ring road around the mountain ring
	var ring := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		ring.append(CORE + Vector2(cos(a) * 72.0, sin(a) * 62.0))
	roads.append(ring)
	# four passes into the Ember lands, winding up to the Sanctum stairs
	for k in 4:
		var a := k * PI * 0.5
		var out := Vector2(cos(a), sin(a))
		var side := out.orthogonal()
		var start := CORE + Vector2(out.x * 72.0, out.y * 62.0) + side * (10.0 if k % 2 == 0 else -9.0)
		var bend1 := CORE + out * 46.0 + side * (7.0 if k % 2 == 0 else -6.0)
		var bend2 := CORE + out * 27.0 - side * (5.0 if k % 2 == 0 else -4.0)
		var stairs := CORE + out * (PLATEAU_R + 1.0)
		var pts := PackedVector2Array([start])
		for seg in [[start, bend1], [bend1, bend2], [bend2, stairs]]:
			for i in range(1, 7):
				pts.append((seg[0] as Vector2).lerp(seg[1], i / 6.0))
		roads.append(pts)
	# a spur from every site to the nearest road
	for s in SITES:
		if s["kind"] == "temple":
			continue
		var p: Vector2 = s["pos"]
		var best := Vector2.ZERO
		var best_d := INF
		for r in roads:
			for i in r.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(p, r[i], r[i + 1])
				var d := p.distance_to(q)
				if d < best_d:
					best_d = d
					best = q
		if best_d > 2.0:
			var mid := (p + best) * 0.5 + (best - p).orthogonal().normalized() * best_d * 0.12  # a gentle bend
			roads.append(PackedVector2Array([p, mid, best]))


# ------------------------------------------------------------------------------------------------------ heights

func _build_heights() -> void:
	var n := nx * nz
	heights.resize(n)
	glow.resize(n)
	road_d.resize(n)
	road_d.fill(1e9)
	var ground := PackedFloat32Array()
	ground.resize(n)
	for j in nz:
		var z := -HALF.y + j * STEP
		for i in nx:
			var x := -HALF.x + i * STEP
			var k := j * nx + i
			var a := _raw(x, z, false)
			heights[k] = a[0]
			glow[k] = a[1]
			ground[k] = _raw(x, z, true)[0]
	# distance to roads, stamped segment by segment
	for r in roads:
		for s in r.size() - 1:
			_stamp_segment(r[s], r[s + 1], 9.0)
	# roads cut through: passes through the mountains, causeways over the lava
	for k in n:
		var d := road_d[k]
		if d > 9.0:
			continue
		var w := 1.0 - _ss(2.6, 7.5, d)
		var rh := ground[k]
		var x := -HALF.x + (k % nx) * STEP
		var z := -HALF.y + (k / nx) * STEP
		if Vector2(x, z).distance_to(CORE) > PLATEAU_R + 3.0:
			rh = clampf(rh, 1.35, 3.4)
		heights[k] = lerpf(heights[k], rh, w)
		glow[k] *= 1.0 - w
	# level ground for every site
	for s in SITES:
		if s["kind"] == "temple":
			continue
		var p: Vector2 = s["pos"]
		var rad: float = s["r"]
		var sh := clampf(_raw(p.x, p.y, true)[0], 1.35, 4.0)
		_flatten(p, rad, rad + 6.0, sh)


func _stamp_segment(a: Vector2, b: Vector2, reach: float) -> void:
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(reach, reach)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(reach, reach)
	var i0 := clampi(int((lo.x + HALF.x) / STEP), 0, nx - 1)
	var i1 := clampi(int((hi.x + HALF.x) / STEP) + 1, 0, nx - 1)
	var j0 := clampi(int((lo.y + HALF.y) / STEP), 0, nz - 1)
	var j1 := clampi(int((hi.y + HALF.y) / STEP) + 1, 0, nz - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var p := Vector2(-HALF.x + i * STEP, -HALF.y + j * STEP)
			var d := _seg_dist(p, a, b)
			var k := j * nx + i
			if d < road_d[k]:
				road_d[k] = d


func _flatten(p: Vector2, inner: float, outer: float, h: float) -> void:
	var i0 := clampi(int((p.x - outer + HALF.x) / STEP), 0, nx - 1)
	var i1 := clampi(int((p.x + outer + HALF.x) / STEP) + 1, 0, nx - 1)
	var j0 := clampi(int((p.y - outer + HALF.y) / STEP), 0, nz - 1)
	var j1 := clampi(int((p.y + outer + HALF.y) / STEP) + 1, 0, nz - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var q := Vector2(-HALF.x + i * STEP, -HALF.y + j * STEP)
			var w := 1.0 - _ss(inner, outer, q.distance_to(p))
			var k := j * nx + i
			heights[k] = lerpf(heights[k], h, w)
			glow[k] *= 1.0 - w


## Terrain height at any ground point (bilinear).
func height_at(x: float, z: float) -> float:
	var fx := clampf((x + HALF.x) / STEP, 0.0, nx - 1.001)
	var fz := clampf((z + HALF.y) / STEP, 0.0, nz - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var k := j * nx + i
	var a := lerpf(heights[k], heights[k + 1], tx)
	var b := lerpf(heights[k + nx], heights[k + nx + 1], tx)
	return lerpf(a, b, tz)


func road_at(x: float, z: float) -> float:
	var i := clampi(int(round((x + HALF.x) / STEP)), 0, nx - 1)
	var j := clampi(int(round((z + HALF.y) / STEP)), 0, nz - 1)
	return road_d[j * nx + i]


func _normal(i: int, j: int) -> Vector3:
	var l := heights[j * nx + maxi(i - 1, 0)]
	var r := heights[j * nx + mini(i + 1, nx - 1)]
	var d := heights[maxi(j - 1, 0) * nx + i]
	var u := heights[mini(j + 1, nz - 1) * nx + i]
	return Vector3(l - r, 2.0 * STEP, d - u).normalized()


# ------------------------------------------------------------------------------------------------------ mesh

## The terrain as one ArrayMesh. COLOR.rgb = ground colour, COLOR.a = lava glow (the terrain shader emits it).
func build_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize(nx * nz)
	norms.resize(nx * nz)
	cols.resize(nx * nz)
	for j in nz:
		var z := -HALF.y + j * STEP
		for i in nx:
			var x := -HALF.x + i * STEP
			var k := j * nx + i
			var h := heights[k]
			var nrm := _normal(i, j)
			verts[k] = Vector3(x, h, z)
			norms[k] = nrm
			cols[k] = _colour(x, z, h, nrm.y, k)
	idx.resize((nx - 1) * (nz - 1) * 6)
	var t := 0
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			var b := a + 1
			var c := a + nx
			var d := c + 1
			idx[t] = a
			idx[t + 1] = b
			idx[t + 2] = c
			idx[t + 3] = b
			idx[t + 4] = d
			idx[t + 5] = c
			t += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _colour(x: float, z: float, h: float, up: float, k: int) -> Color:
	var n := _n_col.get_noise_2d(x, z) * 0.5 + 0.5
	var grass := Color(0.31, 0.46, 0.19).lerp(Color(0.47, 0.56, 0.24), n)
	var sand := Color(0.80, 0.72, 0.52)
	var rock := Color(0.47, 0.44, 0.41).lerp(Color(0.38, 0.36, 0.34), n)
	var c := grass
	var land := _island(x, z)
	if h < 0.55 and land < 0.08:
		c = sand  # beach and shallows
		if h < -1.0:
			c = sand.lerp(Color(0.2, 0.32, 0.36), clampf((-h - 1.0) / 4.0, 0.0, 1.0))
	# marsh greens and mud
	var ma := marsh_mask(x, z)
	if ma > 0.0:
		c = c.lerp(Color(0.26, 0.35, 0.22).lerp(Color(0.32, 0.28, 0.2), n), ma)
	# snow
	var sn := snow_mask(x, z)
	if sn > 0.0:
		var snow := Color(0.93, 0.95, 0.98)
		var cover := sn * clampf(0.55 + (h - 3.0) * 0.15 + (n - 0.5) * 0.4, 0.0, 1.0)
		c = c.lerp(snow, cover)
	# Ember lands: black basalt, glowing red-brown near the lava
	var co := core_mask(x, z)
	if co > 0.0:
		var basalt := Color(0.16, 0.13, 0.12).lerp(Color(0.24, 0.19, 0.16), n)
		basalt = basalt.lerp(Color(0.42, 0.14, 0.05), glow[k])
		c = c.lerp(basalt, co)
	# steep ground and mountains are rock (dark rock in the Ember ring)
	var steep := clampf((0.86 - up) * 5.0, 0.0, 1.0)
	var high := clampf((h - 5.5) * 0.35, 0.0, 1.0)
	var r := Vector2(x, z).distance_to(CORE)
	var mtn := maxf(steep, high if r > PLATEAU_R + 3.0 else steep)
	if mtn > 0.0:
		var rk := rock.lerp(Color(0.25, 0.21, 0.19), _ss(70.0, 48.0, r))
		if sn > 0.3 and h > 7.0:
			rk = rk.lerp(Color(0.93, 0.95, 0.98), clampf((h - 7.0) * 0.25, 0.0, 0.85) * sn)
		c = c.lerp(rk, mtn)
	# Sanctum plateau paving
	if r < PLATEAU_R + 1.0:
		c = c.lerp(Color(0.52, 0.49, 0.45).lerp(Color(0.44, 0.41, 0.38), n), 1.0 - _ss(PLATEAU_R - 1.0, PLATEAU_R + 1.0, r))
	# roads
	var rd := road_d[k]
	if rd < 4.0:
		c = c.lerp(Color(0.58, 0.47, 0.32).lerp(Color(0.5, 0.41, 0.29), n), 1.0 - _ss(2.0, 3.6, rd))
	return Color(c.r, c.g, c.b, glow[k])


# ------------------------------------------------------------------------------------------------------ walking

func _build_grid() -> void:
	gw = int(HALF.x * 2.0 / CELL)
	gh = int(HALF.y * 2.0 / CELL)
	grid.region = Rect2i(0, 0, gw, gh)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = -HALF + Vector2(CELL, CELL) * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for j in gh:
		for i in gw:
			var p := cell_pos(Vector2i(i, j))
			var h := height_at(p.x, p.y)
			var rd := road_at(p.x, p.y)
			var slope := absf(height_at(p.x + 1.5, p.y) - height_at(p.x - 1.5, p.y)) \
					+ absf(height_at(p.x, p.y + 1.5) - height_at(p.x, p.y - 1.5))
			var lava := core_mask(p.x, p.y) > 0.3 and h < LAVA_Y + 0.25
			var water := h < 0.35 or (marsh_mask(p.x, p.y) > 0.5 and h < MARSH_Y + 0.05)
			var solid := rd > 2.5 and (lava or water or h > 6.5 or slope > 2.4)
			grid.set_point_solid(Vector2i(i, j), solid)
			if not solid:
				var w := 1.0 if rd < 3.0 else 3.0
				if snow_mask(p.x, p.y) > 0.5 or marsh_mask(p.x, p.y) > 0.5:
					w = 4.5 if rd >= 3.0 else 1.0
				grid.set_point_weight_scale(Vector2i(i, j), w)
	for s in SITES:  # every site is reachable
		var c := cell_of(s["pos"])
		for dj in range(-2, 3):
			for di in range(-2, 3):
				var q := c + Vector2i(di, dj)
				if grid.is_in_boundsv(q):
					grid.set_point_solid(q, false)


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int((p.x + HALF.x) / CELL), 0, gw - 1), clampi(int((p.y + HALF.y) / CELL), 0, gh - 1))


func cell_pos(c: Vector2i) -> Vector2:
	return -HALF + (Vector2(c) + Vector2(0.5, 0.5)) * CELL


## Walking route between two ground points (roads preferred), smoothed. Empty when unreachable.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := _open_near(cell_of(from))
	var b := _open_near(cell_of(to))
	if a.x < 0 or b.x < 0:
		return PackedVector2Array()
	var cells := grid.get_id_path(a, b)
	if cells.is_empty():
		return PackedVector2Array()
	var pts := PackedVector2Array([from])
	for i in range(1, cells.size() - 1):
		pts.append(cell_pos(cells[i]))
	pts.append(to)
	# corner cutting twice: smooth curves that stay along the roads
	for _it in 2:
		var sm := PackedVector2Array([pts[0]])
		for i in pts.size() - 1:
			sm.append(pts[i].lerp(pts[i + 1], 0.25))
			sm.append(pts[i].lerp(pts[i + 1], 0.75))
		sm.append(pts[pts.size() - 1])
		pts = sm
	return pts


func _open_near(c: Vector2i) -> Vector2i:
	if not grid.is_point_solid(c):
		return c
	for r in range(1, 8):
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				var q := c + Vector2i(di, dj)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q):
					return q
	return Vector2i(-1, -1)
