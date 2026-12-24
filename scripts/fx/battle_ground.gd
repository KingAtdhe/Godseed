class_name BattleGround
extends Node3D
## The battlefield's land (technical artist, 24 Dec 2026): the ground at a man's scale (GroundMat.battle), grass that
## stands ankle high where the painting shows grass, cut stones, the litter of older fights, woods or spires on low banks
## all round. Everything is MultiMeshes in squares of CELL metres: only what is in view is drawn.
## Every battle lies on another piece of the land: the masks shift and the placement follows them (`seed_of` the camp).

const SIZE := 170.0
const CELL := 18.0
const MASK_M := 62.0      # metres per repeat of T_FieldMask (as in the shader)

## Per land: grass clumps a square metre, their colours (from .. to), height; the share of tall plants and flowers;
## the stones' tint, what covers them; how many stones; the banks' height.
const LANDS := {
	"grass": {"turf": 1.45, "c0": Color(0.13, 0.27, 0.05), "c1": Color(0.30, 0.42, 0.10), "h": 1.0, "tall": 0.10, "bloom": 0.05,
			"tc": Color(0.36, 0.40, 0.14), "rock": Color(0.86, 0.85, 0.80), "cover": Color(0.22, 0.34, 0.09), "cov": 0.75, "stones": 46, "bank": 2.6},
	"steppe": {"turf": 1.0, "c0": Color(0.46, 0.32, 0.09), "c1": Color(0.68, 0.53, 0.22), "h": 1.15, "tall": 0.22, "bloom": 0.0,
			"tc": Color(0.72, 0.58, 0.28), "rock": Color(0.98, 0.82, 0.62), "cover": Color(0.62, 0.48, 0.25), "cov": 0.35, "stones": 60, "bank": 2.0},
	"snow": {"turf": 0.16, "c0": Color(0.34, 0.31, 0.24), "c1": Color(0.56, 0.53, 0.46), "h": 0.9, "tall": 0.1, "bloom": 0.0,
			"tc": Color(0.46, 0.42, 0.34), "rock": Color(0.66, 0.72, 0.84), "cover": Color(0.82, 0.88, 0.97), "cov": 1.0, "stones": 64, "bank": 3.2},
	"marsh": {"turf": 1.3, "c0": Color(0.12, 0.17, 0.05), "c1": Color(0.27, 0.32, 0.10), "h": 1.1, "tall": 0.30, "bloom": 0.02,
			"tc": Color(0.36, 0.34, 0.15), "rock": Color(0.52, 0.55, 0.48), "cover": Color(0.18, 0.27, 0.07), "cov": 0.9, "stones": 40, "bank": 1.4},
	"ember": {"turf": 0.20, "c0": Color(0.035, 0.03, 0.03), "c1": Color(0.13, 0.10, 0.085), "h": 1.0, "tall": 0.15, "bloom": 0.0,
			"tc": Color(0.10, 0.08, 0.07), "rock": Color(0.26, 0.23, 0.23), "cover": Color(0.20, 0.17, 0.16), "cov": 0.5, "stones": 84, "bank": 2.6},
	"cave": {"turf": 0.0, "c0": Color.BLACK, "c1": Color.BLACK, "h": 1.0, "tall": 0.0, "bloom": 0.0,
			"tc": Color.BLACK, "rock": Color(0.40, 0.44, 0.54), "cover": Color(0.22, 0.26, 0.34), "cov": 0.3, "stones": 90, "bank": 2.2}}

static var _meshes := {}
static var _mask: Image

var land := "grass"
var kind := ""
var shift := Vector2.ZERO
var bank := 2.0
var amount_c := 0.12
var lane := 0.5
var track := 0.9
var rng := RandomNumberGenerator.new()


## camp: the battle (its name decides which piece of land); kind: SagaScene.kind; biome: a LANDS key ("cave" in a vault).
static func build(camp: Dictionary, saga_kind: String, biome: String) -> BattleGround:
	var g := BattleGround.new()
	g.name = "Land"
	g.land = biome if LANDS.has(biome) else "steppe"
	g.kind = saga_kind
	g.rng.seed = hash(String(camp.get("camp", "")) + biome) % 100003
	g.shift = Vector2(g.rng.randf() * MASK_M, g.rng.randf() * MASK_M).round()
	g.bank = float(LANDS[g.land]["bank"])
	if saga_kind != "" or String(camp.get("site_kind", "")) in ["defend", "city", "pass"]:
		g.bank *= 0.0    # walls, camps and palisades stand there
	return g


## Only teeth of rock at the places given (the walls of a vault, SagaScene).
static func teeth(at: Array[Transform3D], where: String) -> BattleGround:
	var g := BattleGround.new()
	g.land = where
	g.bank = 0.0
	g.rng.seed = at.size()
	g.only = at
	return g


var only: Array[Transform3D] = []


func _ready() -> void:
	if not only.is_empty():
		spires(only)
		return
	var m := GroundMat.battle(land, shift)
	amount_c = float(m.get_shader_parameter("amount_c"))
	lane = float(m.get_shader_parameter("lane"))
	if kind in ["caravan", "vault"]:
		track = 0.0      # (a paved road of its own; no road in a cave)
	m.set_shader_parameter("track", track)
	if _mask == null:
		_mask = GroundMat.tex("T_FieldMask").get_image()
		if _mask.is_compressed():
			_mask.decompress()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = _relief()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_plants()
	_stones()
	_litter()
	_works()
	_scars()
	ImpactFX.ground = self


# ---------------------------------------------------------------------------------------------------- the ground

## Flat where they fight; low banks beyond (units, rings and marks all lie at 0).
func height(x: float, z: float) -> float:
	if bank <= 0.0:
		return 0.0
	var out := maxf(smoothstep(24.0, 44.0, absf(x)), smoothstep(34.0, 52.0, absf(z)))
	return out * bank * (0.55 + 0.9 * _m(Vector2(x, z) * 0.6, 3))


func _relief() -> ArrayMesh:
	var n := 68 if bank > 0.0 else 8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_tangent(Plane(1, 0, 0, 1))
	var s := SIZE / n
	for j in n + 1:
		for i in n + 1:
			var x := -SIZE * 0.5 + i * s
			var z := -SIZE * 0.5 + j * s
			var h := height(x, z)
			st.set_normal(Vector3(h - height(x + 1.0, z), 1.0, h - height(x, z + 1.0)).normalized())
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, h, z))
	for j in n:
		for i in n:
			var q := j * (n + 1) + i
			for k in [q, q + 1, q + n + 2, q, q + n + 2, q + n + 1]:
				st.add_index(k)
	return st.commit()


## One channel of the mask texture at a texture place (repeats), smoothed between texels.
static func _px(uv: Vector2, ch: int) -> float:
	var w := _mask.get_width()
	var h := _mask.get_height()
	return _mask.get_pixel(posmod(int(uv.x * w), w), posmod(int(uv.y * h), h))[ch]


func _m(p: Vector2, ch: int) -> float:
	return _px((p + shift) / MASK_M, ch)


## How bare the earth is here, as in battle_ground.gdshader: > 0 soil, just below 0 the turf's border.
func bare(p: Vector2) -> float:
	var q := Vector2(p.x * 0.055, (p.y + 2.0) * 0.045)
	var tx := p.x - 3.4 * sin(p.y * 0.085 + shift.x) - 1.3 * sin(p.y * 0.21 + shift.y)
	var trod := lane * (1.0 - smoothstep(0.25, 1.15, q.length()))
	return _m(p, 1) * 0.62 + _px((Vector2(p.y, p.x) - shift) / 9.5, 1) * 0.38 + trod * 0.42 - (1.0 - amount_c) \
			+ track * (0.30 * (1.0 - smoothstep(0.22, 0.95, absf(absf(tx) - 0.85))) + 0.16 * (1.0 - smoothstep(0.6, 2.6, absf(tx))))


# -------------------------------------------------------------------------------------------------- what grows

func _plants() -> void:
	var d: Dictionary = LANDS[land]
	if float(d["turf"]) <= 0.0:
		return
	if GameSettings.quality != "high":
		return      # Low: the painting has to do
	var per := float(d["turf"])
	var put := {"turf": [], "tall": [], "bloom": []}
	var half := Vector2(37.0, 40.0)
	var n := int(per * half.x * half.y * 4.0)
	for i in n:
		var p := Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y + 4.0))
		var b := bare(p)
		if b > 0.004:
			continue
		var tuft := _px((p + shift * 0.5) / 13.0, 0)          # they grow in drifts, thickest along the bare earth
		var want := clampf(tuft * 1.5 - 0.42, 0.04, 1.0)
		if b > -0.07:
			want = maxf(want, 0.85)
		var off := clampf(maxf((absf(p.x) - 15.0) / 9.0, (absf(p.y) - 22.0) / 9.0), 0.0, 1.0)
		if rng.randf() > want:
			continue
		var s := rng.randf_range(0.65, 1.15) * float(d["h"]) * lerpf(0.8, 1.35, off)
		var c: Color = (d["c0"] as Color).lerp(d["c1"], clampf(rng.randf() * 0.6 + _m(p, 3) * 0.6 - 0.1, 0.0, 1.0))
		var what := "turf"
		var roll := rng.randf()
		if roll < float(d["bloom"]) * (0.4 + off) and tuft > 0.55:
			what = "bloom"
			c = [Color(0.92, 0.90, 0.80), Color(0.95, 0.72, 0.16), Color(0.55, 0.38, 0.85), Color(0.86, 0.30, 0.24)][
					int(_m(p * 1.7, 0) * 3.99)]
		elif roll < float(d["tall"]) * (0.10 + off * 1.3):
			what = "tall"
			c = (d["tc"] as Color) * rng.randf_range(0.75, 1.15)
		put[what].append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.2), s)),
				Vector3(p.x, height(p.x, p.y) - 0.01, p.y)), c])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/battle_grass.gdshader")
	for k in put:
		_spread(_mesh_of(k), put[k], mat, 62.0 if k != "tall" else 90.0)


## Instances [[transform, colour], ...] as MultiMeshes, one per square of the field.
func _spread(mesh: Mesh, list: Array, mat: Material, far: float, shadow: bool = false, cell: float = CELL) -> void:
	var sq := {}
	for it in list:
		var o: Vector3 = it[0].origin
		var key := Vector2i(floori(o.x / cell), floori(o.z / cell))
		if not sq.has(key):
			sq[key] = []
		sq[key].append(it)
	for key in sq:
		var mid := Vector3((key.x + 0.5) * cell, 0, (key.y + 0.5) * cell)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = sq[key].size()
		for i in sq[key].size():
			var t: Transform3D = sq[key][i][0]
			t.origin -= mid
			mm.set_instance_transform(i, t)
			mm.set_instance_color(i, sq[key][i][1])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = mat
		n.position = mid
		n.visibility_range_end = far
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)


static func _mesh_of(k: String) -> Mesh:
	if not _meshes.has(k):
		match k:
			"turf": _meshes[k] = _clump(12, 0.17, 0.36, 0.021, 0.30, 0.55)
			"tall": _meshes[k] = _clump(11, 0.55, 1.05, 0.020, 0.16, 0.42)
			"bloom": _meshes[k] = _flowers()
			"rock0": _meshes[k] = _rock(3, 9)
			"rock1": _meshes[k] = _rock(8, 6, 1)
			"pebble": _meshes[k] = _rock(12, 5, 1)
	return _meshes[k]


## A clump of `n` blades (3 triangles each), h0 .. h1 high, w wide at the root, standing within r, leaning out by `lean`.
static func _clump(n: int, h0: float, h1: float, w: float, r: float, lean: float) -> ArrayMesh:
	var rg := RandomNumberGenerator.new()
	rg.seed = n * 7 + int(h1 * 100)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var a := TAU * i / n * 2.4 + rg.randf() * 0.7
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x).rotated(Vector3.UP, rg.randf_range(-0.9, 0.9)) * w * rg.randf_range(0.8, 1.35)
		var foot := out * r * sqrt(rg.randf())
		var h := rg.randf_range(h0, h1)
		var l := lean * rg.randf_range(0.35, 1.0) * h
		var knee := foot + out * l * 0.32 + Vector3.UP * h * 0.58
		var top := foot + out * l * 1.1 + Vector3.UP * h
		var tone := rg.randf_range(0.8, 1.2)
		st.set_color(Color(tone, tone, tone * 0.95))
		st.set_normal(out)
		for v in [[foot - side, 0.0], [foot + side, 0.0], [knee + side * 0.8, 0.6], [foot - side, 0.0], [knee + side * 0.8, 0.6],
				[knee - side * 0.8, 0.6], [knee - side * 0.8, 0.6], [knee + side * 0.8, 0.6], [top, 1.0]]:
			st.set_uv(Vector2(0, v[1]))
			st.add_vertex(v[0])
	return st.commit()


static func _flowers() -> ArrayMesh:
	var rg := RandomNumberGenerator.new()
	rg.seed = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in 6:
		var a := TAU * i / 6.0 + rg.randf()
		var c := Vector3(cos(a), 0, sin(a)) * rg.randf_range(0.05, 0.34) + Vector3.UP * rg.randf_range(0.16, 0.30)
		var r := rg.randf_range(0.035, 0.055)
		for q in 5:      # five petals round a dark eye
			var b := TAU * q / 5.0 + a
			st.set_color(Color(1, 1, 1))
			st.set_uv(Vector2(0, 0.45))
			st.add_vertex(c)
			st.set_uv(Vector2(0, 0.95))
			st.add_vertex(c + Vector3(cos(b - 0.5), 0.25, sin(b - 0.5)) * r)
			st.add_vertex(c + Vector3(cos(b + 0.5), 0.25, sin(b + 0.5)) * r)
	return st.commit()


# ------------------------------------------------------------------------------------------------------- stones

## A stone cut by planes: a ball whose points are pressed flat against `cuts` random faces, each face lit as one.
static func _rock(sd: int, cuts: int, subdiv: int = 2) -> ArrayMesh:
	var rg := RandomNumberGenerator.new()
	rg.seed = sd
	var planes: Array = []
	for i in cuts:
		var a := TAU * i / cuts + rg.randf_range(-0.3, 0.3)
		planes.append([Vector3(cos(a), rg.randf_range(-0.1, 0.75), sin(a)).normalized(), rg.randf_range(0.62, 0.86)])
	planes.append([Vector3(rg.randf_range(-0.25, 0.25), 1, rg.randf_range(-0.25, 0.25)).normalized(), 0.6])
	var t := (1.0 + sqrt(5.0)) / 2.0
	var vs: Array = []
	for v in [[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]]:
		vs.append(Vector3(v[0], v[1], v[2]).normalized())
	var tri := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6,
			3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var faces: Array = []
	for i in range(0, 60, 3):
		faces.append([vs[tri[i]], vs[tri[i + 1]], vs[tri[i + 2]]])
	for s in subdiv:
		var next: Array = []
		for f in faces:
			var ab: Vector3 = ((f[0] + f[1]) * 0.5).normalized()
			var bc: Vector3 = ((f[1] + f[2]) * 0.5).normalized()
			var ca: Vector3 = ((f[2] + f[0]) * 0.5).normalized()
			next.append_array([[f[0], ab, ca], [f[1], bc, ab], [f[2], ca, bc], [ab, bc, ca]])
		faces = next
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var pts: Array = []
		for v: Vector3 in f:
			for pl in planes:
				var over: float = v.dot(pl[0]) - float(pl[1])
				if over > 0.0:
					v -= pl[0] * over
			pts.append(v)
		if pts.all(func(v): return v.y < -0.35):
			continue      # under the ground
		var nn: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0])
		if nn.length() < 0.00001:
			continue
		st.set_normal(nn.normalized())
		for i in [0, 2, 1]:      # (Godot's front faces run clockwise)
			st.add_vertex(pts[i])
	return st.commit()


## Tall broken rock where no tree grows (ember, a cave): at each place a tooth of stone, its lesser ones and its rubble.
func spires(at: Array[Transform3D]) -> void:
	var mat := _rock_mat("T_BasaltSlab" if land == "ember" else "T_Rock")
	if land == "ember":
		mat.set_shader_parameter("tint", Color(0.72, 0.66, 0.68))
	var list: Array = []
	for t in at:
		var k: float = t.basis.get_scale().x
		for q in 4:
			var r := k * (1.0 if q == 0 else rng.randf_range(0.35, 0.7))
			var tall := r * (rng.randf_range(2.6, 3.8) if q < 2 else rng.randf_range(0.8, 1.6))
			var off := Vector2.ZERO if q == 0 else Vector2.from_angle(rng.randf() * TAU) * k * rng.randf_range(0.8, 1.5)
			var tone := rng.randf_range(0.8, 1.1)
			list.append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.16, 0.16), rng.randf() * TAU, rng.randf_range(-0.16, 0.16)))
					.scaled(Vector3(r, tall, r * rng.randf_range(0.75, 1.1))), t.origin + Vector3(off.x, tall * 0.25, off.y)), Color(tone, tone, tone)])
	_spread(_mesh_of("rock0"), list, mat, 160.0, true, 48.0)


func _rock_mat(tex_name: String = "T_Rock") -> ShaderMaterial:
	var d: Dictionary = LANDS[land]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/battle_rock.gdshader")
	mat.set_shader_parameter("tex", GroundMat.tex(tex_name))
	mat.set_shader_parameter("tint", d["rock"])
	mat.set_shader_parameter("cover", d["cover"])
	mat.set_shader_parameter("cover_amount", d["cov"])
	return mat


func _stones() -> void:
	var d: Dictionary = LANDS[land]
	var mat := _rock_mat()
	var put := {"rock0": [], "rock1": [], "pebble": []}
	var tries := 0
	var made := 0
	var stones := int(d["stones"]) if GameSettings.quality == "high" else int(d["stones"]) / 2
	while made < stones and tries < 900:
		tries += 1
		var p := Vector2(rng.randf_range(-46, 46), rng.randf_range(-42, 46))
		var out := maxf((absf(p.x) - 14.0) / 12.0, (absf(p.y) - 24.0) / 10.0)
		if out <= 0.0 or (absf(p.x) < 13.0 and kind == "caravan"):
			continue
		made += 1
		var big := rng.randf_range(0.35, 1.0) * lerpf(0.6, 1.9, clampf(out, 0.0, 1.0))
		for q in rng.randi_range(2, 5):      # a stone and what broke off it
			var r := big * (1.0 if q == 0 else rng.randf_range(0.18, 0.5))
			var at := p + (Vector2.ZERO if q == 0 else Vector2.from_angle(rng.randf() * TAU) * big * rng.randf_range(0.9, 1.7))
			var tone := rng.randf_range(0.82, 1.12)
			put["rock%d" % (rng.randi() % 2)].append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU,
					rng.randf_range(-0.2, 0.2))).scaled(Vector3(r, r * rng.randf_range(0.6, 1.05), r * rng.randf_range(0.7, 1.2))),
					Vector3(at.x, height(at.x, at.y) + r * 0.12, at.y)), Color(tone, tone, tone)])
	# pebbles in the bare earth, the size of a fist and up
	var pebbles := 420 if GameSettings.quality == "high" else 0
	for i in pebbles * 3:
		if put["pebble"].size() >= pebbles:
			break
		var p := Vector2(rng.randf_range(-26, 26), rng.randf_range(-30, 30))
		var b := bare(p)
		if b < -0.01 or b > 0.16:
			continue      # they gather along the borders, where no foot kicks them away
		var r := rng.randf_range(0.03, 0.10) * (2.0 if rng.randf() < 0.06 else 1.0)
		var tone := rng.randf_range(0.7, 1.15)
		put["pebble"].append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * 0.7, r * rng.randf_range(0.7, 1.2))),
				Vector3(p.x, r * 0.15, p.y)), Color(tone, tone, tone)])
	_spread(_mesh_of("rock0"), put["rock0"], mat, 120.0, true, 40.0)
	_spread(_mesh_of("rock1"), put["rock1"], mat, 120.0, true, 40.0)
	_spread(_mesh_of("pebble"), put["pebble"], mat, 42.0, false, 27.0)


# ---------------------------------------------------------------------------------------- the litter of older fights

## Spears left standing in the ground, shields that lie where they fell: round the field, never on it.
func _litter() -> void:
	if GameSettings.quality != "high":
		return
	var list := {"res://art/troops/troop_spearmen_spear/SM_SpearmenSpear.glb": 6, "res://art/troops/troop_spearmen_shield/SM_SpearmenShield.glb": 3}
	for path in list:
		var inst: Node3D = (load(path) as PackedScene).instantiate()
		var mi: MeshInstance3D = inst.find_children("*", "MeshInstance3D", true, false)[0]
		var info := WeaponFit.measure(inst)
		var long: float = info["len"]
		var spear: bool = "Spear.glb" in path and not "Shield" in path
		var k := (2.1 if spear else 0.95) / maxf(long, 0.01)
		var up: Vector3 = info["e"] * (1.0 if info["head_plus"] else -1.0)
		var place: Array = []
		for i in int(list[path]):
			var side := -1.0 if i % 2 == 0 else 1.0
			var p := Vector2(side * rng.randf_range(13.0, 23.0), rng.randf_range(-20.0, 14.0))
			var b: Basis
			if spear:    # head down in the earth, leaning
				b = WeaponFit._frame(up, info["thin"], Vector3(rng.randf_range(-0.35, 0.35), -1.0, rng.randf_range(-0.35, 0.35)), Vector3.RIGHT)
			else:        # on its back, a little tilted
				b = Basis(Vector3.UP, rng.randf() * TAU) * WeaponFit._frame(info["thin"], info["e"], Vector3(rng.randf_range(-0.25, 0.25), 1.0, rng.randf_range(-0.3, 0.1)), Vector3.RIGHT)
			b = b.scaled(Vector3.ONE * k)
			var at := Vector3(p.x, height(p.x, p.y) + (long * k * 0.42 if spear else 0.10), p.y)
			place.append([Transform3D(b, at - b * (info["centre"] as Vector3)) * _under(inst, mi), Color.WHITE])
		var mat := mi.get_active_material(0)
		if mat is StandardMaterial3D:
			mat = Look._unit_mat(mat, false, GameSettings.quality != "high")
			(mat as ShaderMaterial).set_shader_parameter("albedo_col", Color(0.42, 0.38, 0.36))   # weathered
		_spread(mi.mesh, place, mat, 70.0, spear, 200.0)
		inst.free()


## What each side set up before the fight: sharpened stakes at the ends of its line and standards in its colour behind
## them; the Hollow have neither: crystals break out of the ground where they gather. They frame the field.
func _works() -> void:
	if kind == "vault":
		return
	var hollow := foe_colour.a <= 0.0
	var logs: Array = []
	var poles: Array = []
	var flags := [[], []]
	for side in [0, 1]:
		var z0 := 5.0 if side == 0 else -11.0
		var fwd := -1.0 if side == 0 else 1.0
		if side == 1 and (hollow or kind == "siege" or kind == "night"):
			continue
		for x0 in [-15.0, 15.0]:
			for i in 8:      # crossed in pairs over a beam
				var p := Vector3(x0 + (i / 2 - 1.5) * 1.05 + rng.randf_range(-0.08, 0.08), 0.75, z0)
				logs.append([Transform3D(Basis.from_euler(Vector3((0.78 if i % 2 == 0 else -0.78) + rng.randf_range(-0.08, 0.08),
						rng.randf_range(-0.12, 0.12), 0)).scaled(Vector3(1, rng.randf_range(0.82, 1.0), 1)), p), Color.WHITE])
			poles.append([Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(0.5, 1.5, 1.5)), Vector3(x0, 0.86, z0)), Color.WHITE])
		for x in [-11.5, 11.5, -17.5, 17.5]:
			var at := Vector3(x + rng.randf_range(-0.6, 0.6), 0, z0 - fwd * rng.randf_range(4.0, 6.0))
			var lean := Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), 0.0, rng.randf_range(-0.06, 0.06)))
			poles.append([Transform3D(lean, at), Color.WHITE])
			flags[side].append([Transform3D(lean, at + lean * Vector3(0.66, 3.35, 0.0)), Color.WHITE])
	var wood := MapProps.tmat("T_Timber", 1.1, Color(0.72, 0.60, 0.50))
	var stake := CylinderMesh.new()
	stake.top_radius = 0.0
	stake.bottom_radius = 0.12
	stake.height = 2.9
	stake.radial_segments = 6
	stake.rings = 1
	_spread(stake, logs, wood, 120.0, true, 400.0)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.045
	pole.bottom_radius = 0.06
	pole.height = 9.0       # half of it in the ground
	pole.radial_segments = 6
	pole.rings = 1
	_spread(pole, poles, wood, 120.0, true, 400.0)
	var cloth := PlaneMesh.new()
	cloth.size = Vector2(1.25, 2.1)
	cloth.subdivide_width = 5
	cloth.subdivide_depth = 5
	cloth.orientation = PlaneMesh.FACE_Z
	for side in [0, 1]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/banner.gdshader")
		m.set_shader_parameter("colour", our_colour if side == 0 else foe_colour)
		m.set_shader_parameter("width", 1.25)
		m.set_shader_parameter("weave", GroundMat.tex("T_Cloth"))
		_spread(cloth, flags[side], m, 120.0, false, 400.0)
	if hollow and kind == "":
		MapProps._begin()
		var root := Node3D.new()
		add_child(root)
		for x in [-15.5, -12.5, 13.0, 16.0]:
			MapProps._crystals(root, Vector3(x, -0.25, -13.5 + rng.randf_range(-3.5, 3.5)), rng.randf_range(1.2, 2.6), rng.randf() * TAU)
		MapProps._finish(root)


var our_colour := Color(0.62, 0.12, 0.08)
var foe_colour := Color(0, 0, 0, 0)      # alpha 0: the Hollow, who carry none


static func _under(top: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != top:
		xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf


# ------------------------------------------------------------------------------------------- what the fight leaves

const SCARS := 72
var _scar_mm: MultiMesh
var _scar_i := 0


func _scars() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/battle_scar.gdshader")
	m.set_shader_parameter("mask", GroundMat.tex("T_FieldMask"))
	m.render_priority = -6     # under every road, ring and shadow
	pm.material = m
	_scar_mm = MultiMesh.new()
	_scar_mm.transform_format = MultiMesh.TRANSFORM_3D
	_scar_mm.use_colors = true
	_scar_mm.mesh = pm
	_scar_mm.instance_count = SCARS
	_scar_mm.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.multimesh = _scar_mm
	n.custom_aabb = AABB(Vector3(-60, -1, -60), Vector3(120, 2, 120))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## A blow at `p` churns the ground (kind "hit", "dust", "stone"), fire burns it. The oldest marks are used again.
func scar(p: Vector3, size: float, what: String) -> void:
	if p.y > 3.0:
		return
	var g := self
	var i := g._scar_i % SCARS
	g._scar_i += 1
	g._scar_mm.visible_instance_count = mini(g._scar_i, SCARS)
	var r: float = size * {"hit": 0.85, "fire": 0.95, "dust": 1.1}.get(what, 0.6)
	var a := g._scar_i * 2.4       # (not the shared random numbers: they are the rules')
	var at := Vector3(p.x + cos(a) * 0.35, 0.008, p.z + sin(a) * 0.35)
	g._scar_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, a).scaled(Vector3(r, 1, r * 0.8)), at))
	var c: Color = {"grass": Color(0.13, 0.085, 0.05), "steppe": Color(0.30, 0.20, 0.11), "snow": Color(0.34, 0.36, 0.44), "marsh": Color(0.07, 0.055, 0.035),
			"ember": Color(0.035, 0.028, 0.026), "cave": Color(0.06, 0.065, 0.08)}.get(g.land, Color(0.13, 0.09, 0.05))
	c.a = 0.34
	if what == "fire":
		c = Color(0.02, 0.016, 0.014, 0.85)
	g._scar_mm.set_instance_color(i, c)
