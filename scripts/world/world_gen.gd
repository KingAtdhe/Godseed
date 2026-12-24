class_name WorldGen
extends RefCounted
## The GODSEED world, laid out as in the design document (Design tab, "World map"), at prototype scale:
## a round world in the sea, in four rings from the rim inward:
##   Outer Wilds   (WALL1_R .. ISLAND_R)  safe starts, level 1-3 nodes, Hollow lairs Lv 1-4
##   Heartlands    (WALL2_R .. WALL1_R)   level 3-5 nodes (Ore appears), ruins, lairs Lv 5-8
##   Shrine ring   (GODWELL_R .. WALL2_R) the six shrines, level 5-6 nodes, lairs Lv 9-12
##   The Godwell   (0 .. GODWELL_R)       six Gates around the Heart: the season's win condition
## Mountain walls separate the outer three rings; each wall has six Passes, fortresses held by Hollow Guardians.
## A Pass is closed to marches until it is captured. Six sectors around the centre each have their own land:
## grass, marsh, snow, golden steppe, forest. The Godwell basin keeps the reference's black basalt and lava.
## Everything is generated from fixed seeds, so the same world (and the same site ids) comes back every run.
## Coordinates: Vector2(x, z) on the ground, -Z is north (up on screen).

const HALF := Vector2(190, 190)        # map square half size
const STEP := 1.6                      # terrain vertex spacing (m)
const ISLAND_R := 172.0                # coast radius
const WALL1_R := 108.0                 # mountain wall: Outer Wilds | Heartlands
const WALL2_R := 58.0                  # mountain wall: Heartlands | Shrine ring
const GODWELL_R := 26.0                # the Godwell basin
const HEART_R := 9.0                   # the Heart's plateau
const HEART_H := 5.5
const GATE_R := 21.0                   # ring of the six Gates
const LAVA_Y := 0.9
const MARSH_Y := 0.28
const MARSH_POOL_Y := 0.62               # where the marsh water is drawn: ankle-deep pools over the low ground
const CELL := 3.2                      # walk grid cell (m)
const PASS1_ANG := 30.0                # Outer wall passes at 30 + 60k degrees
const PASS2_ANG := 0.0                 # inner wall passes at 60k degrees (routes zig-zag inward)
const ROAD_OUTER := 140.0
const ROAD_HEART := 83.0
const ROAD_SHRINE := 42.0
## Sector landscapes by angle (atan2(z, x), degrees; +90 = south, bottom of the screen).
const SECTORS := [
	{"ang": 90.0, "biome": "grass"},
	{"ang": 150.0, "biome": "marsh"},
	{"ang": 210.0, "biome": "snow"},
	{"ang": 270.0, "biome": "steppe"},
	{"ang": 330.0, "biome": "forest"},
	{"ang": 30.0, "biome": "grass"},
]
const RIVAL_NAMES := ["Lord Hrafn", "Lady Vesna", "Lord Oren", "Lady Mirel", "Lord Tavik", "Lady Ilse", "Lord Aurek",
		"Lady Sefa", "Lord Yorvan", "Lady Wren"]

var nx := 0
var nz := 0
var heights := PackedFloat32Array()
var glow := PackedFloat32Array()       # lava glow per vertex (0..1)
var road_d := PackedFloat32Array()     # distance to the nearest road per vertex
var roads: Array[PackedVector2Array] = []
## Rivers of the Outer Wilds: from the foot of the outer mountain wall to the sea (polylines, world XZ).
var rivers: Array[PackedVector2Array] = []
## Where a road crosses a river: [position, road direction] (stone bridges stand there).
var bridges: Array = []
const RIVER_ANGS := [0.0, 120.0, 240.0]
const RIVER_W := 2.6        # full-depth half width (m); the banks rise over the next 3 m
var sites: Array[Dictionary] = []
var grid := AStarGrid2D.new()
var gw := 0
var gh := 0
var pass_cells := {}                   # pass id -> Array[Vector2i] closed until the Pass is captured
var bw := []                           # per vertex sector weights: [snow, marsh, steppe, forest] (PackedFloat32Array each)
var from_cache := false
var _walk_solid := PackedByteArray()   # cached walk grid (1 = blocked)
var _walk_w := PackedFloat32Array()

## Bump when anything that shapes the terrain changes: the saved terrain on devices is then rebuilt once.
const VERSION := 6
const CACHE := "user://world_terrain.bin"

var _n_hill := FastNoiseLite.new()
var _n_coast := FastNoiseLite.new()
var _n_ridge := FastNoiseLite.new()
var _n_lava := FastNoiseLite.new()
var _n_col := FastNoiseLite.new()
var _by_id := {}
static var _shared: WorldGen     # the island never changes: made once, kept while battles and the city are open


## The one island of the game (the world map and the Saga's map events share it; about 0.45 s to make).
static func island() -> WorldGen:
	if _shared == null:
		_shared = WorldGen.new()
	return _shared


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
	_n_lava.frequency = 0.03
	_n_col.seed = 15
	_n_col.frequency = 0.05
	nx = int(HALF.x * 2.0 / STEP) + 1
	nz = int(HALF.y * 2.0 / STEP) + 1
	_build_main_roads()
	_build_sites()
	_build_spurs()
	_plan_rivers()
	var cached := _load_cache()
	if not cached:
		_build_heights()
	_build_grid()
	if not cached:
		_save_cache()


func site(id: String) -> Dictionary:
	return _by_id.get(id, {})


## Where a march stops for a site. A Pass is attacked from the near side of its wall (the outer side).
func approach(s: Dictionary) -> Vector2:
	if s["kind"] == "pass":
		var wr: float = WALL1_R if s["tier"] == 1 else WALL2_R
		return polar(s["ang"], wr + 11.0)
	return s["pos"]


static func polar(ang_deg: float, r: float) -> Vector2:
	var a := deg_to_rad(ang_deg)
	return Vector2(cos(a), sin(a)) * r


static func ring_of(p: Vector2) -> String:
	var r := p.length()
	if r < GODWELL_R:
		return "godwell"
	if r < WALL2_R:
		return "shrine"
	if r < WALL1_R:
		return "heart"
	return "outer"


const RING_NAME := {"outer": "Outer Wilds", "heart": "Heartlands", "shrine": "Shrine ring", "godwell": "The Godwell"}


# ------------------------------------------------------------------------------------------------------ shape

static func _ss(a: float, b: float, v: float) -> float:
	var t := clampf((v - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _ang_dist(a: float, b: float) -> float:
	return absf(wrapf(a - b, -180.0, 180.0))


func _island(x: float, z: float) -> float:
	return 1.0 - Vector2(x, z).length() / ISLAND_R + _n_coast.get_noise_2d(x, z) * 0.07


## Weight of a sector landscape at a point (0..1), only outside the Shrine ring.
func biome_w(x: float, z: float, biome: String) -> float:
	var r := Vector2(x, z).length()
	var outside := _ss(WALL2_R - 4.0, WALL2_R + 10.0, r)
	if outside <= 0.0:
		return 0.0
	var ang := rad_to_deg(atan2(z, x)) + _n_coast.get_noise_2d(x * 0.5, z * 0.5) * 18.0
	var w := 0.0
	for s in SECTORS:
		if s["biome"] == biome:
			w = maxf(w, 1.0 - _ss(18.0, 34.0, _ang_dist(ang, s["ang"])))
	return w * outside


func core_mask(x: float, z: float) -> float:
	return 1.0 - _ss(GODWELL_R - 4.0, GODWELL_R + 3.0, Vector2(x, z).length())


func snow_mask(x: float, z: float) -> float:
	return biome_w(x, z, "snow")


func marsh_mask(x: float, z: float) -> float:
	return biome_w(x, z, "marsh")


func biome_at(p: Vector2) -> String:
	if core_mask(p.x, p.y) > 0.5:
		return "ember"
	for b in ["snow", "marsh", "steppe", "forest"]:
		if biome_w(p.x, p.y, b) > 0.5:
			return b
	return "grass"


## How much of a mountain wall stands at a point (0 = clear, 1 = full wall); passes cut it.
func _wall(x: float, z: float, wall_r: float, pass_ang: float) -> float:
	var r := Vector2(x, z).length()
	var ang := rad_to_deg(atan2(z, x))
	var rr := wall_r + sin(deg_to_rad(ang) * 4.0 + wall_r) * 2.5 + _n_coast.get_noise_1d(ang * 3.0 + wall_r) * 3.0
	var w := exp(-pow((r - rr) / 6.0, 2.0))
	# the six passes: a notch about 14 m wide
	var gap := 1e9
	for k in 6:
		gap = minf(gap, _ang_dist(ang, pass_ang + k * 60.0))
	var gap_m := deg_to_rad(gap) * r
	return w * _ss(5.0, 11.0, gap_m)


## Sector weights at a point in one go: [snow, marsh, steppe, forest].
func _sectors(x: float, z: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var r := Vector2(x, z).length()
	var outside := _ss(WALL2_R - 4.0, WALL2_R + 10.0, r)
	if outside <= 0.0:
		return out
	var ang := rad_to_deg(atan2(z, x)) + _n_coast.get_noise_2d(x * 0.5, z * 0.5) * 18.0
	var names := ["snow", "marsh", "steppe", "forest"]
	for sct in SECTORS:
		var i := names.find(sct["biome"])
		if i >= 0:
			out[i] = maxf(out[i], (1.0 - _ss(18.0, 34.0, _ang_dist(ang, sct["ang"]))) * outside)
	return out


## Height with and without the mountains and lava channels (roads and sites sit on the second), plus lava glow.
## Returns [h, h_ground, glow, snow, marsh, steppe, forest].
func _raw(x: float, z: float) -> Array:
	var land := _island(x, z)
	if land <= 0.0:
		var sea := lerpf(-0.6, -7.0, clampf(-land * 5.0, 0.0, 1.0))
		return [sea, sea, 0.0, 0.0, 0.0, 0.0, 0.0]
	var w := _sectors(x, z)
	var sn := w[0]
	var ma := w[1]
	var h := 2.0 * _ss(0.0, 0.035, land) - 0.6 * (1.0 - _ss(0.0, 0.015, land))
	var hills := _n_hill.get_noise_2d(x, z) * _ss(0.03, 0.15, land)
	h += hills * (0.5 if w[2] > 0.5 else 1.1)
	h += sn * 2.0
	var r := Vector2(x, z).length()
	var extra := 0.0  # what only the full height has
	var near1 := absf(r - WALL1_R) < 24.0
	var near2 := absf(r - WALL2_R) < 24.0
	if near1 or near2:
		var ridge := absf(_n_ridge.get_noise_2d(x, z))
		if near1:
			extra += _wall(x, z, WALL1_R, PASS1_ANG) * (9.0 + 8.0 * ridge)
		if near2:
			extra += _wall(x, z, WALL2_R, PASS2_ANG) * (9.0 + 8.0 * ridge)
	if sn > 0.0:
		extra += sn * maxf(0.0, _n_ridge.get_noise_2d(x * 0.8, z * 0.8) + 0.15) * 11.0 * _ss(0.0, 0.06, land)
	var hg := h
	h += extra
	if ma > 0.0:
		var low := 0.42 + _n_hill.get_noise_2d(x * 2.0, z * 2.0) * 0.45
		var mw := ma * _ss(0.03, 0.1, land) * 0.9
		h = lerpf(h, low, mw)
		hg = lerpf(hg, low, mw)
	var g := 0.0
	var co := core_mask(x, z)
	if co > 0.0:
		var inner := 1.75 + _n_hill.get_noise_2d(x * 1.5, z * 1.5) * 0.3
		var c := absf(_n_lava.get_noise_2d(x, z))
		g = (1.0 - _ss(0.05, 0.16, c)) * co
		hg = lerpf(hg, inner, co)
		h = lerpf(h, inner - (1.0 - _ss(0.04, 0.09, c)) * 1.45, co)
	var pt := 1.0 - _ss(HEART_R - 2.0, HEART_R + 2.0, r)
	h = lerpf(h, HEART_H, pt)
	hg = lerpf(hg, HEART_H, pt)
	g *= 1.0 - pt
	return [h, hg, g, w[0], w[1], w[2], w[3]]


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ------------------------------------------------------------------------------------------------------ roads

func _circle(r: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		pts.append(polar(360.0 * i / n, r + sin(i * 1.7) * 2.0))
	return pts


func _radial(ang: float, r0: float, r1: float, bend: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		var a := ang + sin(t * PI) * bend
		pts.append(polar(a, lerpf(r0, r1, t)))
	return pts


func _build_main_roads() -> void:
	roads.append(_circle(ROAD_OUTER, 72))
	roads.append(_circle(ROAD_HEART, 48))
	roads.append(_circle(ROAD_SHRINE, 28))
	for k in 6:
		roads.append(_radial(PASS1_ANG + k * 60.0, ROAD_OUTER, ROAD_HEART, 4.0 if k % 2 else -4.0))
		roads.append(_radial(PASS2_ANG + k * 60.0, ROAD_HEART, ROAD_SHRINE, -5.0 if k % 2 else 5.0))
		roads.append(_radial(PASS1_ANG + k * 60.0, ROAD_SHRINE, GATE_R + 3.0, 0.0))  # up to each Gate


func _near_roads(p: Vector2) -> float:
	var best := INF
	for r in roads:
		for i in r.size() - 1:
			best = minf(best, _seg_dist(p, r[i], r[i + 1]))
	return best


func _build_spurs() -> void:
	var main := roads.size()
	for s in sites:
		if s["kind"] in ["heart", "gate", "pass"]:
			continue
		var p: Vector2 = s["pos"]
		var best := Vector2.ZERO
		var best_d := INF
		for ri in main:
			var r := roads[ri]
			for i in r.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(p, r[i], r[i + 1])
				# never connect across a mountain wall
				if ring_of(q) != ring_of(p):
					continue
				var d := p.distance_to(q)
				if d < best_d:
					best_d = d
					best = q
		if best_d > 2.0 and best_d < 60.0:
			var mid := (p + best) * 0.5 + (best - p).orthogonal().normalized() * best_d * 0.12
			roads.append(PackedVector2Array([p, mid, best]))


# ------------------------------------------------------------------------------------------------------ sites

func _add(s: Dictionary) -> void:
	sites.append(s)
	_by_id[s["id"]] = s


func _build_sites() -> void:
	_add({"id": "heart", "kind": "heart", "pos": Vector2.ZERO, "r": HEART_R, "name": "The Heart", "level": 18})
	for k in 6:
		var a := PASS1_ANG + k * 60.0
		_add({"id": "gate%d" % k, "kind": "gate", "pos": polar(a, GATE_R), "r": 3.5, "ang": a,
				"name": "Gate of the Godwell", "level": 14})
	for k in 6:
		var a1 := PASS1_ANG + k * 60.0
		_add({"id": "pass1_%d" % k, "kind": "pass", "tier": 1, "level": 6, "pos": polar(a1, WALL1_R), "r": 7.0,
				"ang": a1, "name": "Outer Pass"})
		var a2 := PASS2_ANG + k * 60.0
		_add({"id": "pass2_%d" % k, "kind": "pass", "tier": 2, "level": 10, "pos": polar(a2, WALL2_R), "r": 7.0,
				"ang": a2, "name": "Inner Pass"})
	for k in 6:
		var a := 18.0 + k * 60.0   # clear of the Inner Pass fortress's rock wings
		_add({"id": "shrine%d" % k, "kind": "shrine", "level": 8, "pos": polar(a, 42.0), "r": 5.0,
				"name": "Shrine"})
	_add({"id": "home", "kind": "city", "team": 0, "pos": polar(90.0, 152.0), "r": 11.0, "name": "Your city"})
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	# rival lords: seven in the Outer Wilds, three who already broke into the Heartlands
	var ni := 0
	for a in [128.0, 168.0, 205.0, 242.0, 290.0, 335.0, 18.0]:
		_add({"id": "lord%d" % ni, "kind": "city", "team": 1, "pos": polar(a, rng.randf_range(146.0, 156.0)),
				"r": 11.0, "name": RIVAL_NAMES[ni]})
		ni += 1
	for a in [120.0, 240.0, 0.0]:  # between the Passes, never right behind one
		_add({"id": "lord%d" % ni, "kind": "city", "team": 1, "pos": polar(a, 92.0), "r": 11.0,
				"name": RIVAL_NAMES[ni]})
		ni += 1
	# the Behemoth's lair in the Heartlands: the weekly raid boss (a different one each day of the week here)
	_add({"id": "behemoth", "kind": "behemoth", "level": 12, "pos": polar(284.0, 85.0), "r": 9.0, "name": "Behemoth"})
	# resource nodes, Hollow lairs and ruins, scattered by ring
	_scatter(rng, "outer", WALL1_R + 10.0, ISLAND_R - 14.0, 22, 11, 0)
	_scatter(rng, "heart", WALL2_R + 9.0, WALL1_R - 9.0, 14, 7, 4)
	_scatter(rng, "shrine", GODWELL_R + 8.0, WALL2_R - 8.0, 6, 3, 0)


const NODE_LEVELS := {"outer": [1, 3], "heart": [3, 5], "shrine": [5, 6]}
const LAIR_LEVELS := {"outer": [1, 4], "heart": [5, 8], "shrine": [9, 12]}


func _scatter(rng: RandomNumberGenerator, ring: String, r0: float, r1: float, nodes: int, lairs: int,
		ruins: int) -> void:
	var made := {"node": 0, "lair": 0, "ruin": 0}
	var want := {"node": nodes, "lair": lairs, "ruin": ruins}
	var tries := 0
	while tries < 4000 and (made["node"] < nodes or made["lair"] < lairs or made["ruin"] < ruins):
		tries += 1
		var kind := "node"
		if made["lair"] < lairs and (made["node"] >= nodes or rng.randf() < 0.35):
			kind = "lair"
		if made["ruin"] < ruins and rng.randf() < 0.15:
			kind = "ruin"
		if made[kind] >= want[kind]:
			continue
		var p := polar(rng.randf() * 360.0, sqrt(rng.randf_range(r0 * r0, r1 * r1)))
		var rad := 6.5 if kind == "node" else (7.0 if kind == "lair" else 5.0)
		if _island(p.x, p.y) < 0.09 or _near_roads(p) < rad + 4.0:
			continue
		if absf(p.length() - WALL1_R) < 12.0 or absf(p.length() - WALL2_R) < 12.0:
			continue
		var clash := false
		for s in sites:
			if p.distance_to(s["pos"]) < rad + float(s["r"]) + 6.0:
				clash = true
				break
		if clash:
			continue
		var b := biome_at(p)
		var id := "%s_%s%d" % [ring, kind, made[kind]]
		match kind:
			"node":
				var lv := rng.randi_range(NODE_LEVELS[ring][0], NODE_LEVELS[ring][1])
				var res := _node_res(rng, b, ring)
				_add({"id": id, "kind": "node", "res": res, "level": lv, "pos": p, "r": rad,
						"size": 500 + lv * 350})
			"lair":
				var lv2 := rng.randi_range(LAIR_LEVELS[ring][0], LAIR_LEVELS[ring][1])
				_add({"id": id, "kind": "lair", "level": lv2, "pos": p, "r": rad})
			"ruin":
				_add({"id": id, "kind": "ruin", "pos": p, "r": rad, "name": "Ruins",
						"level": {"outer": 3, "heart": 7, "shrine": 11}.get(ring, 3)})
		made[kind] += 1


static func _node_res(rng: RandomNumberGenerator, biome: String, ring: String) -> String:
	var pool := ["grain", "grain", "timber", "timber", "stone"]
	match biome:
		"snow":
			pool = ["stone", "stone", "timber"]
		"forest":
			pool = ["timber", "timber", "timber", "grain"]
		"marsh":
			pool = ["timber", "grain", "stone"]
		"steppe":
			pool = ["grain", "grain", "grain", "stone"]
	if ring != "outer":  # Ore is found from the Heartlands inward (the Mine opens at Awakened)
		pool.append_array(["ore", "ore"])
	return pool[rng.randi() % pool.size()]


# ------------------------------------------------------------------------------------------------------ heights

func _build_heights() -> void:
	var n := nx * nz
	heights.resize(n)
	glow.resize(n)
	road_d.resize(n)
	road_d.fill(1e9)
	var ground := PackedFloat32Array()
	ground.resize(n)
	var w0 := PackedFloat32Array()
	var w1 := PackedFloat32Array()
	var w2 := PackedFloat32Array()
	var w3 := PackedFloat32Array()
	w0.resize(n)  # one by one: a packed array inside a for-loop is a copy
	w1.resize(n)
	w2.resize(n)
	w3.resize(n)
	for j in nz:
		var z := -HALF.y + j * STEP
		for i in nx:
			var x := -HALF.x + i * STEP
			var k := j * nx + i
			var a := _raw(x, z)
			heights[k] = a[0]
			ground[k] = a[1]
			glow[k] = a[2]
			w0[k] = a[3]
			w1[k] = a[4]
			w2[k] = a[5]
			w3[k] = a[6]
	bw = [w0, w1, w2, w3]
	for r in roads:
		for s in r.size() - 1:
			_stamp_segment(r[s], r[s + 1], 9.0)
	for k in n:
		var d := road_d[k]
		if d > 9.0:
			continue
		var w := 1.0 - _ss(2.6, 7.5, d)
		var rh := ground[k]
		var x := -HALF.x + (k % nx) * STEP
		@warning_ignore("integer_division")
		var z := -HALF.y + (k / nx) * STEP
		if Vector2(x, z).length() > HEART_R + 3.0:
			rh = clampf(rh, 1.35, 3.4)
		heights[k] = lerpf(heights[k], rh, w)
		glow[k] *= 1.0 - w
	for s in sites:
		if s["kind"] == "heart":
			continue
		var p: Vector2 = s["pos"]
		var rad: float = s["r"]
		var sh := clampf(_raw(p.x, p.y)[1], 1.35, 4.0)
		var outer := rad + (10.0 if s["kind"] == "pass" else 6.0)
		_flatten(p, rad, outer, sh)
	_carve_rivers()


## Three rivers wind from the outer mountain wall down to the coast (between the Passes); their beds drop below the
## sea level so the sea plane fills them. Roads cross them on stone bridges (the road keeps them walkable).
func _plan_rivers() -> void:
	rivers.clear()
	bridges.clear()
	for a0 in RIVER_ANGS:
		var pts := PackedVector2Array()
		for i in 25:
			var t := i / 24.0
			var a: float = a0 + sin(t * 7.0 + a0) * 5.0 + t * 4.0
			var q := polar(a, lerpf(WALL1_R + 8.0, ISLAND_R + 6.0, t))
			# bend around sites (cities, fields, lairs): the river never runs through one
			for _it in 3:
				for st in sites:
					var c: Vector2 = st["pos"]
					var need: float = float(st["r"]) + RIVER_W + 7.0
					var dv := q - c
					if dv.length() < need:
						q = c + (dv.normalized() if dv.length() > 0.01 else Vector2(1, 0)) * need
			pts.append(q)
		rivers.append(pts)
	for rv in rivers:
		for r in roads:
			for ri in r.size() - 1:
				for si in rv.size() - 1:
					var x: Variant = Geometry2D.segment_intersects_segment(r[ri], r[ri + 1], rv[si], rv[si + 1])
					if x != null:
						var dup := false
						for b in bridges:
							if (b[0] as Vector2).distance_to(x) < 14.0:
								dup = true
						if not dup:
							bridges.append([x, (r[ri + 1] - r[ri]).normalized()])


func _carve_rivers() -> void:
	for rv in rivers:
		for si in rv.size() - 1:
			var a: Vector2 = rv[si]
			var b: Vector2 = rv[si + 1]
			var reach := RIVER_W + 3.0
			var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(reach, reach)
			var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(reach, reach)
			for j in range(clampi(int((lo.y + HALF.y) / STEP), 0, nz - 1), clampi(int((hi.y + HALF.y) / STEP) + 1, 0, nz - 1) + 1):
				for i in range(clampi(int((lo.x + HALF.x) / STEP), 0, nx - 1), clampi(int((hi.x + HALF.x) / STEP) + 1, 0, nx - 1) + 1):
					var q := Vector2(-HALF.x + i * STEP, -HALF.y + j * STEP)
					var near_site := false
					for st in sites:
						if q.distance_to(st["pos"]) < float(st["r"]) + 5.0:
							near_site = true
							break
					if near_site:
						continue
					var w := 1.0 - _ss(RIVER_W, RIVER_W + 3.0, _seg_dist(q, a, b))
					var k := j * nx + i
					heights[k] = minf(heights[k], lerpf(heights[k], -0.7, w))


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


func _load_cache() -> bool:
	if not FileAccess.file_exists(CACHE):
		return false
	var f := FileAccess.open(CACHE, FileAccess.READ)
	if f == null:
		return false
	var d = f.get_var()
	if typeof(d) != TYPE_DICTIONARY or d.get("version", -1) != VERSION or d.get("n", 0) != nx * nz:
		return false
	heights = d["heights"]
	glow = d["glow"]
	road_d = d["road_d"]
	bw = d["bw"]
	_walk_solid = d.get("walk_solid", PackedByteArray())
	_walk_w = d.get("walk_w", PackedFloat32Array())
	from_cache = true
	return true


func _save_cache() -> void:
	var f := FileAccess.open(CACHE, FileAccess.WRITE)
	if f == null:
		return
	f.store_var({"version": VERSION, "n": nx * nz, "heights": heights, "glow": glow, "road_d": road_d, "bw": bw,
			"walk_solid": _walk_solid, "walk_w": _walk_w})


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

## Ground layers painted by the terrain shader (hand-painted tiling textures in art/terrain/T_GroundArray_*.png,
## one slice each, in this order).
const LAYERS := ["grass", "forest", "marsh", "steppe", "snow", "sand", "rock", "basalt", "road", "paving"]


## The terrain as a grid of meshes (CHUNK quads a side, ~96 m), so a phone draws only the ground it sees. Squares of
## deep sea floor are left out: the water is opaque there.
## CUSTOM0 = weights of grass, forest, marsh, steppe; CUSTOM1 = snow, sand, rock, basalt;
## COLOR = (road, paving, sea-floor depth, lava glow). The weights of the ten layers add up to 1.
const CHUNK := 60


func build_chunks() -> Array[ArrayMesh]:
	var walked := heights
	heights = drawn_heights()
	var out := _chunks()
	heights = walked
	return out


## The heights the map draws: bluffs carry the land to their edge and the mountains have ribs, only where nobody walks
## (tools/world/paint_world.py). Walking, sites and the saved terrain keep `heights`.
func drawn_heights() -> PackedFloat32Array:
	var d: PackedFloat32Array = nature().get_meta("heights", PackedFloat32Array())
	return d if d.size() == nx * nz and int(nature().get_meta("version")) == VERSION else heights


static var _nature: Resource


## The painted world's one file (tools/world/pack_world.gd): meshes, places of everything, drawn heights.
static func nature() -> Resource:
	if _nature == null:
		_nature = load("res://art/world/nature/Nature.res")
	return _nature


func _chunks() -> Array[ArrayMesh]:
	var n := nx * nz
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	norms.resize(n)
	cols.resize(n)
	c0.resize(n * 4)
	c1.resize(n * 4)
	var pads := _pads()
	for j in nz:
		var z := -HALF.y + j * STEP
		for i in nx:
			var x := -HALF.x + i * STEP
			var k := j * nx + i
			var h := heights[k]
			var nrm := _normal(i, j)
			norms[k] = nrm
			var w := _weights(x, z, h, nrm.y, k)
			_over(w, 9, pads[1][k])
			_over(w, 2, pads[2][k])
			for q in 4:
				c0[k * 4 + q] = w[q]
				c1[k * 4 + q] = w[4 + q]
			cols[k] = Color(w[8], w[9], w[10], glow[k])
	var out: Array[ArrayMesh] = []
	var fmt := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
			| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	for cj in range(0, nz - 1, CHUNK):
		for ci in range(0, nx - 1, CHUNK):
			var w := mini(CHUNK, nx - 1 - ci)
			var d := mini(CHUNK, nz - 1 - cj)
			var top := -INF
			var verts := PackedVector3Array()
			var ns := PackedVector3Array()
			var cs := PackedColorArray()
			var a0 := PackedFloat32Array()
			var a1 := PackedFloat32Array()
			for j in d + 1:
				var k0 := (cj + j) * nx + ci
				for i in w + 1:
					var h := heights[k0 + i]
					top = maxf(top, h)
					verts.append(Vector3(-HALF.x + (ci + i) * STEP, h, -HALF.y + (cj + j) * STEP))
				ns.append_array(norms.slice(k0, k0 + w + 1))
				cs.append_array(cols.slice(k0, k0 + w + 1))
				a0.append_array(c0.slice(k0 * 4, (k0 + w + 1) * 4))
				a1.append_array(c1.slice(k0 * 4, (k0 + w + 1) * 4))
			if top < -4.5:
				continue
			var idx := PackedInt32Array()
			idx.resize(w * d * 6)
			var t := 0
			for j in d:
				for i in w:
					var a := j * (w + 1) + i
					var c := a + w + 1
					idx[t] = a
					idx[t + 1] = a + 1
					idx[t + 2] = c
					idx[t + 3] = a + 1
					idx[t + 4] = c + 1
					idx[t + 5] = c
					t += 6
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_NORMAL] = ns
			arr[Mesh.ARRAY_COLOR] = cs
			arr[Mesh.ARRAY_CUSTOM0] = a0
			arr[Mesh.ARRAY_CUSTOM1] = a1
			arr[Mesh.ARRAY_INDEX] = idx
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
			out.append(m)
	return out


## Worn ground round the sites, per vertex: [trodden earth, loose flagstones, the Hollow's dead ground].
func _pads() -> Array:
	var out := []
	for q in 3:   # the first (trodden earth) is painted by tools/world/paint_world.py now
		var a := PackedFloat32Array()
		a.resize(nx * nz)
		out.append(a)
	var kinds := {"city": [0, 1.5, 0.66], "node": [0, 1.5, 0.62], "pass": [0, 0.0, 0.6], "ruin": [1, 2.0, 0.5], "shrine": [1, 1.5, 0.55],
			"lair": [2, 3.5, 1.0], "behemoth": [2, 7.0, 1.0]}
	for s in sites:
		if not kinds.has(s["kind"]):
			continue
		var kd: Array = kinds[s["kind"]]
		var p: Vector2 = s["pos"]
		var rad: float = float(s["r"]) + float(kd[1])
		var a: PackedFloat32Array = out[kd[0]]
		for j in range(maxi(0, int((p.y - rad - 4.0 + HALF.y) / STEP)), mini(nz, int((p.y + rad + 4.0 + HALF.y) / STEP) + 2)):
			for i in range(maxi(0, int((p.x - rad - 4.0 + HALF.x) / STEP)), mini(nx, int((p.x + rad + 4.0 + HALF.x) / STEP) + 2)):
				var d := Vector2(-HALF.x + i * STEP, -HALF.y + j * STEP).distance_to(p)
				var k := j * nx + i
				a[k] = maxf(a[k], (1.0 - _ss(rad - 3.5, rad + 2.5, d)) * float(kd[2]))
		out[kd[0]] = a
	return out


## The terrain heights as a texture, for the sea's depth colours and foam.
func height_texture() -> ImageTexture:
	var img := Image.create_from_data(nx, nz, false, Image.FORMAT_RF, heights.to_byte_array())
	img.convert(Image.FORMAT_RH)   # half floats filter on every phone
	return ImageTexture.create_from_image(img)


## Paint layer `i` over the others with coverage `a` (like a brush stroke: everything below fades by 1 - a).
static func _over(w: PackedFloat32Array, i: int, a: float) -> void:
	if a <= 0.0:
		return
	a = minf(a, 1.0)
	for q in 10:
		w[q] *= 1.0 - a
	w[i] += a


## Layer weights at a vertex: [grass, forest, marsh, steppe, snow, sand, rock, basalt, road, paving, sea_depth].
## Same rules as the old flat colours: sector landscapes, beach, the black Godwell basin, rock on steep or high
## ground (snow-capped in the snow sector), the Heart's paving and the roads.
func _weights(x: float, z: float, h: float, up: float, k: int) -> PackedFloat32Array:
	var w := PackedFloat32Array([1.0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	var n := _n_col.get_noise_2d(x, z) * 0.5 + 0.5
	_over(w, 3, bw[2][k])
	_over(w, 1, bw[3][k])
	_over(w, 2, bw[1][k])
	var sn: float = bw[0][k]
	if sn > 0.0:
		_over(w, 4, sn * clampf(0.55 + (h - 3.0) * 0.15 + (n - 0.5) * 0.4, 0.0, 1.0))
	var land := _island(x, z)
	if h < 1.3:   # beaches and river banks (a smooth fade: a hard limit drew the coast as saw teeth)
		# (inland the river's bed is mostly the land's own colour: on its steep banks full sand made a row of yellow teeth)
		_over(w, 5, (1.0 - _ss(0.35, 1.3, h)) * (1.0 - maxf(bw[1][k], 0.75) * _ss(0.05, 0.1, land)) * (1.0 - core_mask(x, z)))
		if h < -1.0 and land < 0.07:
			w[10] = clampf((-h - 1.0) / 4.0, 0.0, 1.0)
	_over(w, 7, core_mask(x, z))
	var r := Vector2(x, z).length()
	var steep := clampf((0.86 - up) * 5.0, 0.0, 1.0)
	var high := clampf((h - 5.5) * 0.35, 0.0, 1.0) if r > HEART_R + 3.0 else 0.0
	var mtn := maxf(steep, high)
	if mtn > 0.0:
		_over(w, 6, mtn)
		if sn > 0.3 and h > 7.0:
			_over(w, 4, clampf((h - 7.0) * 0.25, 0.0, 0.85) * sn * mtn)
	if r < HEART_R + 1.0:
		_over(w, 6, 1.0)   # black crag round the plateau, flagstones on top
		_over(w, 9, 1.0 - _ss(HEART_R - 3.0, HEART_R - 1.5, r))
	return w   # roads, yards and ploughland are painted at 19 cm a pixel (T_IslandTint's alpha), not per vertex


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
	var cached := _walk_solid.size() == gw * gh and _walk_w.size() == gw * gh
	if not cached:
		_walk_solid.resize(gw * gh)
		_walk_w.resize(gw * gh)
	for j in gh:
		for i in gw:
			var ci := j * gw + i
			if cached:
				grid.set_point_solid(Vector2i(i, j), _walk_solid[ci] == 1)
				if _walk_solid[ci] == 0:
					grid.set_point_weight_scale(Vector2i(i, j), _walk_w[ci])
				continue
			var p := cell_pos(Vector2i(i, j))
			var h := height_at(p.x, p.y)
			var rd := road_at(p.x, p.y)
			var slope := absf(height_at(p.x + 1.6, p.y) - height_at(p.x - 1.6, p.y)) \
					+ absf(height_at(p.x, p.y + 1.6) - height_at(p.x, p.y - 1.6))
			var lava := core_mask(p.x, p.y) > 0.3 and h < LAVA_Y + 0.25
			var water := h < 0.35 or (marsh_mask(p.x, p.y) > 0.5 and h < MARSH_Y + 0.05)
			# the walls block everywhere except their passes, even where a road crosses
			var in_wall := maxf(_wall(p.x, p.y, WALL1_R, PASS1_ANG), _wall(p.x, p.y, WALL2_R, PASS2_ANG)) > 0.35
			var solid := in_wall or (rd > 2.5 and (lava or water or h > 6.5 or slope > 2.4))
			grid.set_point_solid(Vector2i(i, j), solid)
			_walk_solid[ci] = 1 if solid else 0
			if not solid:
				var w := 1.0 if rd < 3.0 else 3.0
				if rd >= 3.0 and (snow_mask(p.x, p.y) > 0.5 or marsh_mask(p.x, p.y) > 0.5):
					w = 4.5
				grid.set_point_weight_scale(Vector2i(i, j), w)
				_walk_w[ci] = w
	for s in sites:  # every site can be walked up to
		var c := cell_of(s["pos"])
		for dj in range(-2, 3):
			for di in range(-2, 3):
				var q := c + Vector2i(di, dj)
				if grid.is_in_boundsv(q):
					grid.set_point_solid(q, false)
	# each pass is a door in its wall: closed until captured
	for s in sites:
		if s["kind"] != "pass":
			continue
		var cells: Array[Vector2i] = []
		var c := cell_of(s["pos"])
		for dj in range(-5, 6):
			for di in range(-5, 6):
				var q := c + Vector2i(di, dj)
				if not grid.is_in_boundsv(q):
					continue
				var p := cell_pos(q)
				# the band across the wall line, within the notch
				if absf(p.length() - (WALL1_R if s["tier"] == 1 else WALL2_R)) < 7.5 and p.distance_to(s["pos"]) < 13.0:
					cells.append(q)
		pass_cells[s["id"]] = cells
		set_pass_open(s["id"], false)


## Opens or closes a Pass for marches.
func set_pass_open(id: String, open: bool) -> void:
	for q in pass_cells.get(id, []):
		grid.set_point_solid(q, not open)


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
	if cells.is_empty() or cells[cells.size() - 1] != b:
		return PackedVector2Array()
	var pts := PackedVector2Array([from])
	for i in range(1, cells.size() - 1):
		pts.append(cell_pos(cells[i]))
	pts.append(to)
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
