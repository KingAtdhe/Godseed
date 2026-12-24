class_name SiegeUnit
extends Unit
## A unit from a static model with procedural animation: the siege engines (Catapults, Trebuchets, Siege Towers,
## Titan Engines) and the two god bodies with no skeleton (the Leviathan and the Tempest). An AnimationPlayer with
## Idle / Walk / Attack / Hit / Death clips is built in code, so the Unit state machine runs them like any other.
##   siege   : rocks on its wheels while it rolls, recoils when it throws, falls on its side when destroyed
##   serpent : the Leviathan rears and sways
##   storm   : the Tempest spins as a waterspout, bobbing in the air, and whirls faster when it strikes

var float_style := ""
const STRIKE := 0.5   # seconds into the Attack when a blow with the body lands
## "catapult" / "trebuchet": the throwing arm is cut out of the one-piece model and hinged (ARMS).
var arm := ""
var model_turn := 0.0   # a model made facing backwards
## The arm of each engine in model space (front +Z): hinge, how far it swings (rad), and which vertices belong to it.
const ARMS := {
	"catapult": {"hinge": Vector3(0, 1.2, 1.03), "swing": 1.1},
	"trebuchet": {"hinge": Vector3(0, 2.97, -0.95), "swing": -0.95},
}
## What each engine goes on, in the untouched model's own space ("out": the axis it lies across; beyond `at` on it).
## Wheels are cut out like the arm and turn with the way really covered: [along, height, radius, side (0: both)] of each hub.
## The Titan Engine has four legs, cut at `hip`: [least, most along, side, its place in the stride walking and running].
const GEAR := {
	"SM_Catapult": {"out": 0, "at": 1.125, "wheels": [[1.479, 0.477, 0.448, 1], [1.56, 0.443, 0.43, -1], [-0.596, 0.444, 0.435, 0]]},
	"SM_Trebuchet": {"out": 0, "at": 1.03, "wheels": [[-1.924, 0.422, 0.41, 0], [0.735, 0.42, 0.41, 0]]},
	"SM_Siegetower": {"out": 2, "at": 1.69, "wheels": [[-2.217, 0.658, 0.655, 0], [-0.606, 0.655, 0.655, 0], [1.054, 0.66, 0.655, 0]]},
	"SM_Titanengine": {"out": 2, "at": 0.4, "hip": 1.0, "legs": [[-3.1, -1.5, 1, 0.0, 0.0], [-0.6, 1.2, 1, 0.25, 0.5],
			[-3.1, -1.5, -1, 0.5, 0.5], [-0.6, 1.2, -1, 0.75, 1.0]]},
}
## The Titan's steps (model metres and m/s): how far a foot goes back under it either way, the share of a stride it stands,
## and how high it lifts, walking (battle) and running (a march).
const TITAN_WALK := [1.3, 0.34, 0.62, 0.13]
const TITAN_RUN := [7.4, 0.48, 0.36, 0.22]
var _gear: Array = []          # [node, its row in GEAR, home transform, the axle in it (a leg: the way it steps)]
var _gear_was := Vector3.INF
var _gear_v := 0.0             # model m/s, smoothed
var _gear_t := 0.0             # the Titan's place in its stride
var _gear_on := 0.0            # 0 standing, 1 stepping
var _gear_y := 0.0             # the model's own height: what rattles above it is taken back at the wheels
static var _gear_cut := {}     # source mesh -> [frame mesh, part meshes...]

## The points of a weapon held by a body without a skeleton (the Tempest's trident), in model space.
var _tip := Vector3.ZERO
static var _cut := {}   # source mesh -> [frame mesh, arm mesh]
var static_weapons: Array = []


func _titan() -> bool:
	return model_scene != null and "SM_Titanengine" in model_scene.resource_path


func _prepare_model() -> void:
	model.name = "Model"
	if arm != "":   # ARMS are measured in the untouched model
		model.rotation.y += model_turn
	else:   # turned inside the model node, so that its x axis stays the one it pitches about
		for c in model.get_children():
			if c is Node3D:
				(c as Node3D).transform = Transform3D(Basis(Vector3.UP, model_turn), Vector3.ZERO) * (c as Node3D).transform
	for p in static_weapons:
		if ResourceLoader.exists(p):
			var w: Node3D = (load(p) as PackedScene).instantiate()
			w.position = Vector3(1.3, 0.6, 0.3)
			model.add_child(w)
			var info := WeaponFit.measure(w)
			if not info.is_empty():   # the end that points ahead (the model faces +Z)
				var half: Vector3 = (info["e"] as Vector3) * float(info["len"]) * 0.5
				_tip = w.transform * ((info["centre"] as Vector3) + half * (1.0 if (w.basis * half).z > 0.0 else -1.0))
	if arm != "":
		_hinge_arm()
	_fit_gear()
	if _titan():      # its chimneys smoke (the model's own smoke was stone: tools/blender/repair_models.py)
		for q in [Vector3(-1.95, 3.0, -0.55), Vector3(-1.95, 3.0, 0.55), Vector3(-1.75, 3.2, 0.0)]:
			var gm: Node3D = model.get_child(0)
			FxLayer.puff(model, Vector3.ZERO, {"sprite": "smoke", "n": 7, "life": 2.4, "size": 0.62, "r": 0.06, "up": 1.1, "wind": 0.3, "spin": 20.0, "lit": 1.0, "burst": 0.0, "once": false,
					"heat": Color(1.0, 0.32, 0.05), "grow": [0.4, 1.9], "cols": FxLayer.SMOKE, "offs": [0.0, 0.15, 0.5, 1.0]}).position = gm.transform * q
	var top := 0.0   # the health bar floats over the model, whatever its height
	for m in model.find_children("*", "MeshInstance3D", true, false):
		top = maxf(top, to_local((m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb().end).y)
	bar_height = maxf(bar_height, top + 0.3)
	var ap := AnimationPlayer.new()
	ap.name = "ProcAnim"
	add_child(ap)
	var lib := AnimationLibrary.new()
	var base_y := model.position.y
	match float_style:
		"storm":
			lib.add_animation("Idle", _spin(2.4, 1.0, base_y + 0.4, 0.25))
			lib.add_animation("Walk", _spin(1.6, 1.0, base_y + 0.4, 0.3))
			lib.add_animation("Attack", _spin(0.9, 2.0, base_y + 0.4, 0.5, 0.22))   # surges up as the bolt leaves (hit_time)
			lib.add_animation("Hit", _spin(0.5, 1.0, base_y + 0.4, 0.2))
		"wing":
			# a Rotwing hovers 2.4 m up, wings beating (the model stretches across its span), dives to strike
			lib.add_animation("Idle", _flap(0.5, base_y + 2.4, 0.25))
			lib.add_animation("Walk", _flap(0.35, base_y + 2.4, 0.2))
			lib.add_animation("Attack", _dive(0.9, base_y + 2.4))
			lib.add_animation("Hit", _flap(0.25, base_y + 2.4, 0.1))
		"ghost":
			lib.add_animation("Idle", _sway(3.0, base_y + 0.45, 0.3, 0.04))
			lib.add_animation("Walk", _sway(2.0, base_y + 0.45, 0.35, 0.06))
			lib.add_animation("Attack", _lunge(1.1, base_y + 0.45, 0.7) if ranged else _strike(1.2, base_y + 0.45, 0.9))
			lib.add_animation("Hit", _sway(0.4, base_y + 0.45, 0.1, 0.1))
		"sway":
			lib.add_animation("Idle", _sway(3.4, base_y, 0.05, 0.03))
			lib.add_animation("Walk", _sway(1.8, base_y, 0.15, 0.05))
			lib.add_animation("Attack", _strike(1.3, base_y, 1.2))
			lib.add_animation("Hit", _sway(0.4, base_y, 0.05, 0.06))
		"serpent":
			lib.add_animation("Idle", _sway(2.6, base_y, 0.25, 0.05))
			lib.add_animation("Walk", _sway(1.4, base_y, 0.35, 0.08))
			lib.add_animation("Attack", _strike(1.2, base_y, 1.2))
			lib.add_animation("Hit", _sway(0.4, base_y, 0.1, 0.1))
		_:
			lib.add_animation("Idle", _sway(3.0, base_y, 0.0, 0.004))
			lib.add_animation("Walk", _roll(0.8, base_y))
			lib.add_animation("Attack", (_recoil(1.4, base_y, 0.22) if arm == "" else _lunge(1.4, base_y, -0.5)) if ranged else _strike(1.2, base_y, 0.9))
			lib.add_animation("Hit", _sway(0.3, base_y, 0.0, 0.03))
			if arm != "":   # up in a fifth of a second as the stone leaves, winched down again
				var th := lib.get_animation("Attack")
				var tr := th.add_track(Animation.TYPE_VALUE)
				th.track_set_path(tr, NodePath("Model/Arm:rotation:x"))
				var sw: float = ARMS[arm]["swing"]
				for k in [[0.0, 0.0], [0.18, sw * 0.9], [0.26, sw], [0.45, sw * 0.96], [1.35, 0.0]]:
					th.track_insert_key(tr, k[0], k[1])
	lib.add_animation("Death", _topple(1.6, base_y) if float_style in ["storm", "wing", "ghost", "serpent", "sway"] else _fall_over(base_y))
	ap.add_animation_library("", lib)
	anim = ap
	hit_time = 0.22 if ranged else STRIKE
	attack_cooldown = maxf(attack_cooldown, 3.0 if unit_class == "siege" else 2.0)


## Cuts wheels or legs out of the one-piece model (once per mesh) and hangs each on a node of its own.
func _fit_gear() -> void:
	var g: Dictionary = GEAR.get(model_scene.resource_path.get_file().get_basename(), {}) if model_scene else {}
	var ms := model.find_children("*", "MeshInstance3D", true, false)
	if g.is_empty() or ms.is_empty():
		return
	var mi: MeshInstance3D = ms[0]
	var turned := Transform3D(Basis(Vector3.UP, model_turn), Vector3.ZERO) if arm == "" else Transform3D.IDENTITY   # see _prepare_model
	var raw := turned.affine_inverse() * model.global_transform.affine_inverse() * mi.global_transform
	var rows: Array = g.get("wheels", g.get("legs", []))
	if not _gear_cut.has(mi.mesh):
		_gear_cut[mi.mesh] = _cut_parts(mi.mesh, raw, g, rows)
	var cut: Array = _gear_cut[mi.mesh]
	var front := Basis(Vector3.UP, -model_turn) * Vector3.BACK
	_gear_y = model.position.y
	for i in rows.size():
		var hub := Vector3(0, g.get("hip", 0.0), 0)
		if g.has("wheels"):
			hub = Vector3(0, rows[i][1], 0)
			hub[2 - int(g["out"])] = rows[i][0]
		var n := Node3D.new()
		n.name = "Gear%d" % i
		n.transform = turned * Transform3D(Basis.IDENTITY, hub)
		model.add_child(n)
		var part := MeshInstance3D.new()
		part.mesh = cut[i + 1]
		part.transform = Transform3D(Basis.IDENTITY, -hub) * raw
		for k in mi.get_surface_override_material_count():
			part.set_surface_override_material(k, mi.get_surface_override_material(k))
		n.add_child(part)
		_gear.append([n, rows[i], n.transform, Vector3.UP.cross(front) if g.has("wheels") else front])
	mi.mesh = cut[0]


static func _cut_parts(mesh: Mesh, raw: Transform3D, g: Dictionary, rows: Array) -> Array:
	var out: Array = []
	for i in rows.size() + 1:
		out.append(ArrayMesh.new())
	var ax: int = g["out"]
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var mine := PackedInt32Array()
		mine.resize(vs.size())
		for i in vs.size():
			var p := raw * vs[i]
			if absf(p[ax]) < float(g["at"]):
				continue
			for r in rows.size():
				var row: Array = rows[r]
				if g.has("wheels"):
					if (row[3] == 0 or signf(p[ax]) == row[3]) and Vector2(p[2 - ax] - row[0], p.y - row[1]).length() < row[2] * 1.12:
						mine[i] = r + 1
				elif p.y < float(g["hip"]) and signf(p[ax]) == row[2] and p[2 - ax] > row[0] and p[2 - ax] < row[1]:
					mine[i] = r + 1
		var parts: Array = []
		for r in out.size():
			parts.append(PackedInt32Array())
		for t in range(0, ix.size(), 3):
			var a := mine[ix[t]]
			var b := mine[ix[t + 1]]
			var c := mine[ix[t + 2]]
			parts[a if a == b or a == c else (b if b == c else 0)].append_array([ix[t], ix[t + 1], ix[t + 2]])
		for r in out.size():
			if parts[r].is_empty():
				continue
			var own := arr.duplicate()
			if r > 0:   # a wheel keeps only its own points (the frame's 10,000 would be drawn with each)
				own = _own_points(arr, parts[r])
			else:
				own[Mesh.ARRAY_INDEX] = parts[r]
			(out[r] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, own)
			(out[r] as ArrayMesh).surface_set_material((out[r] as ArrayMesh).get_surface_count() - 1, mesh.surface_get_material(si))
	return out


static func _own_points(arr: Array, ix: PackedInt32Array) -> Array:
	var to := {}
	var from := PackedInt32Array()
	var nx := PackedInt32Array()
	for i in ix:
		if not to.has(i):
			to[i] = from.size()
			from.append(i)
		nx.append(to[i])
	var n := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		if arr[k] == null or k == Mesh.ARRAY_INDEX:
			continue
		var each: int = arr[k].size() / n
		var few: Variant = arr[k].slice(0, 0)
		for i in from:
			for q in each:
				few.append(arr[k][i * each + q])
		out[k] = few
	out[Mesh.ARRAY_INDEX] = nx
	return out


## Wheels turn, and the Titan steps, by the way the engine has really covered since the last frame.
func _process(delta: float) -> void:
	if _gear.is_empty() or not alive or delta <= 0.0:
		return
	var at := global_position
	var size := maxf(global_basis.get_scale().x * model_scale, 0.01)
	var way := 0.0
	if _gear_was != Vector3.INF:
		way = (at - _gear_was).dot(-global_basis.z.normalized()) / size
	_gear_was = at
	if absf(way) > 3.0:   # put somewhere else
		way = 0.0
	var up := (_gear_y - model.position.y) / model_scale   # the frame rattles, what stands on the ground does not
	if not GEAR_LEGS.has(model_scene.resource_path.get_file().get_basename()):
		for g in _gear:
			var n: Node3D = g[0]
			var home: Transform3D = g[2]
			if way != 0.0:
				var a := fmod(float(n.get_meta("a", 0.0)) + way / float(g[1][2]), TAU)
				n.set_meta("a", a)
				n.basis = home.basis * Basis(g[3], a)
			n.position.y = home.origin.y + up
		return
	_gear_v = lerpf(_gear_v, way / delta, minf(delta * 8.0, 1.0))
	_gear_on = move_toward(_gear_on, 1.0 if absf(_gear_v) > 0.15 else 0.0, delta * 4.0)
	var k := clampf((absf(_gear_v) - TITAN_WALK[0]) / (TITAN_RUN[0] - TITAN_WALK[0]), 0.0, 1.0)
	var reach := lerpf(TITAN_WALK[1], TITAN_RUN[1], k)
	var stand := lerpf(TITAN_WALK[2], TITAN_RUN[2], k)
	_gear_t = fposmod(_gear_t + way * stand / (2.0 * reach), 1.0)
	for g in _gear:
		var row: Array = g[1]
		var step := titan_step(fposmod(_gear_t - lerpf(row[3], row[4], k), 1.0), reach, stand, lerpf(TITAN_WALK[3], TITAN_RUN[3], k)) * _gear_on
		var hip: float = (g[2] as Transform3D).origin.y
		# the leg leans (a shear: the sole stays flat, the cut at the hip closed) and draws in to lift
		var lean: Vector3 = (g[3] as Vector3) * (step.x / hip)
		(g[0] as Node3D).basis = (g[2] as Transform3D).basis * Basis(Vector3.RIGHT, Vector3(-lean.x, (hip - step.y - up) / hip, -lean.z), Vector3.BACK)


const GEAR_LEGS := ["SM_Titanengine"]

## Where a foot is at `p` of its stride: x ahead of its hip, y above the ground.
static func titan_step(p: float, reach: float, stand: float, lift: float) -> Vector2:
	if p < stand:
		return Vector2(reach * (1.0 - 2.0 * p / stand), 0.0)
	var u := (p - stand) / (1.0 - stand)
	return Vector2(-reach * cos(PI * u), lift * sin(PI * u))


static func _in_arm(kind: String, p: Vector3) -> bool:
	if kind == "catapult":   # the bar and its bowl, behind the frame
		return (p.z < -0.75 and p.y > 1.1) or (p.z < 0.3 and p.y > 1.42 and p.y < 2.0 and absf(p.x) < 0.3)
	# the beam, the counterweight at one end, the sling ropes at the other
	return (p.y > 2.6 and absf(p.z + 0.95) > 0.22) or (p.z < -1.7 and p.y > 1.25) or (p.z > 0.35 and p.y > 1.75) or (p.z > 1.05 and p.y > 0.9)


func _hinge_arm() -> void:
	var mi: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var rel := model.global_transform.affine_inverse() * mi.global_transform
	if not _cut.has(mi.mesh):
		var frame := ArrayMesh.new()
		var bar := ArrayMesh.new()
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var mine := PackedByteArray()
			mine.resize(vs.size())
			for i in vs.size():
				mine[i] = 1 if _in_arm(arm, rel * vs[i]) else 0
			var parts := [PackedInt32Array(), PackedInt32Array()]
			for t in range(0, ix.size(), 3):
				var w := 1 if mine[ix[t]] + mine[ix[t + 1]] + mine[ix[t + 2]] >= 2 else 0
				parts[w].append_array([ix[t], ix[t + 1], ix[t + 2]])
			for w in 2:
				arr[Mesh.ARRAY_INDEX] = parts[w]
				var to: ArrayMesh = bar if w == 1 else frame
				to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				to.surface_set_material(to.get_surface_count() - 1, mi.mesh.surface_get_material(si))
		_cut[mi.mesh] = [frame, bar]
	var cut: Array = _cut[mi.mesh]
	var hinge := Node3D.new()
	hinge.name = "Arm"
	hinge.position = ARMS[arm]["hinge"]
	model.add_child(hinge)
	var bm := MeshInstance3D.new()
	bm.mesh = cut[1]
	bm.transform = Transform3D(Basis.IDENTITY, -hinge.position) * rel
	for i in mi.get_surface_override_material_count():
		bm.set_surface_override_material(i, mi.get_surface_override_material(i))
	hinge.add_child(bm)
	mi.mesh = cut[0]


func _track(a: Animation, prop: String, keys: Array) -> void:
	var t := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(t, NodePath("Model:" + prop))
	for k in keys:
		a.track_insert_key(t, k[0], k[1])


func _sway(len: float, y: float, bob: float, tilt: float) -> Animation:
	var a := Animation.new()
	a.length = len
	_track(a, "position:y", [[0.0, y], [len * 0.5, y + bob], [len, y]])
	_track(a, "rotation:z", [[0.0, -tilt], [len * 0.5, tilt], [len, -tilt]])
	return a


func _roll(len: float, y: float) -> Animation:
	var a := Animation.new()
	a.length = len
	_track(a, "position:y", [[0.0, y], [len * 0.25, y + 0.05], [len * 0.5, y], [len * 0.75, y + 0.05], [len, y]])
	_track(a, "rotation:x", [[0.0, -0.02], [len * 0.5, 0.02], [len, -0.02]])
	return a


## A blow with the whole body: rears back, comes down on the target at STRIKE, draws back.
func _strike(len: float, y: float, reach: float) -> Animation:
	var a := Animation.new()
	a.length = len
	_track(a, "rotation:x", [[0.0, 0.0], [STRIKE * 0.62, -0.14], [STRIKE, 0.12], [STRIKE + 0.12, 0.1], [len, 0.0]])
	_track(a, "position:z", [[0.0, 0.0], [STRIKE * 0.62, reach * 0.35], [STRIKE, -reach], [STRIKE + 0.12, -reach * 0.95], [len, 0.0]])
	_track(a, "position:y", [[0.0, y], [STRIKE * 0.62, y + 0.12], [STRIKE, y], [len, y]])
	return a


## An engine's stone leaves at the top of the arm.
func _muzzle() -> Vector3:
	if arm == "" and unit_class == "siege" and model != null:   # the Titan Engine: the mouth of its cannon
		var tip := Vector3.ZERO
		var fwd := model.global_basis.inverse() * -global_basis.z
		for p in _hull():
			if p.dot(fwd) > tip.dot(fwd):
				tip = p
		return model.global_transform * tip
	if model != null and _tip != Vector3.ZERO:   # the Tempest: from the points of its trident (not from its chest)
		return model.global_transform * _tip
	if arm == "" or model == null:
		return super._muzzle()
	return model.global_transform * ((ARMS[arm]["hinge"] as Vector3) + Vector3.UP * 1.7)


## Forward is -Z. A throw (dir < 0: the frame kicks back as the arm fires) or a lunge (dir > 0: rolls / rears forward).
func _lunge(len: float, y: float, dir: float) -> Animation:
	var a := Animation.new()
	a.length = len
	var kick := 0.12 * signf(dir)
	_track(a, "rotation:x", [[0.0, 0.0], [len * 0.14, -kick], [len * 0.45, kick * 0.3], [len, 0.0]])
	_track(a, "position:z", [[0.0, 0.0], [len * 0.14, -absf(dir) * 0.4 * signf(dir)], [len, 0.0]])
	_track(a, "position:y", [[0.0, y], [len * 0.14, y + 0.08], [len, y]])
	return a


## A cannon (the Titan Engine): it stands still until the shot leaves at `fire`, then the whole engine is thrown back,
## its muzzle up, and settles again. (With `_lunge` it had already kicked back when the stone left.)
func _recoil(len: float, y: float, fire: float) -> Animation:
	var a := Animation.new()
	a.length = len
	_track(a, "rotation:x", [[0.0, 0.0], [fire, 0.0], [fire + 0.09, -0.1], [fire + 0.45, 0.02], [len, 0.0]])
	_track(a, "position:z", [[0.0, 0.0], [fire, 0.0], [fire + 0.09, 0.3], [fire + 0.25, 0.32], [len - 0.1, 0.0], [len, 0.0]])
	_track(a, "position:y", [[0.0, y], [fire, y], [fire + 0.09, y + 0.1], [fire + 0.4, y], [len, y]])
	return a


## The Tempest: a full turn every `len` seconds (x spins), bobbing at height y.
## peak: when it is highest and widest (the middle; an Attack's at its hit).
func _spin(len: float, spins: float, y: float, bob: float, peak: float = -1.0) -> Animation:
	var m := len * 0.5 if peak < 0.0 else peak
	var a := Animation.new()
	a.length = len
	var t := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(t, NodePath("Model:rotation:y"))
	a.track_insert_key(t, 0.0, PI)
	if peak >= 0.0:   # a blow: one quick turn brings the trident round to the front as the bolt leaves
		a.track_insert_key(t, peak, PI + TAU)
	a.track_insert_key(t, len, PI + TAU * spins)
	a.value_track_set_update_mode(t, Animation.UPDATE_CONTINUOUS)
	_track(a, "position:y", [[0.0, y], [m, y + bob], [len, y]])
	_track(a, "scale", [[0.0, Vector3.ONE * model_scale], [m, Vector3(1.04, 0.97, 1.04) * model_scale],
			[len, Vector3.ONE * model_scale]])
	return a


func _flap(len: float, y: float, bob: float) -> Animation:
	var a := Animation.new()
	a.length = len
	var s0 := Vector3.ONE * model_scale
	_track(a, "scale", [[0.0, s0], [len * 0.5, Vector3(0.82, 1.05, 1.0) * model_scale], [len, s0]])
	_track(a, "position:y", [[0.0, y], [len * 0.5, y + bob], [len, y]])
	return a


func _dive(len: float, y: float) -> Animation:
	var a := Animation.new()
	a.length = len
	_track(a, "position:y", [[0.0, y], [STRIKE, y - 1.6], [len, y]])
	_track(a, "position:z", [[0.0, 0.0], [STRIKE * 0.5, 0.3], [STRIKE, -1.2], [len, 0.0]])
	_track(a, "rotation:x", [[0.0, 0.0], [STRIKE * 0.5, -0.2], [STRIKE, 0.5], [len, 0.0]])
	return a


## Points of the model (its own space), for resting it on the ground and for the cannon's mouth. Kept per model.
static var _hulls := {}

func _hull() -> PackedVector3Array:
	var key := model_scene.resource_path
	if not _hulls.has(key):
		var pts := PackedVector3Array()
		var inv := model.global_transform.affine_inverse()
		for m in model.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var xf := inv * mi.global_transform
			for si in mi.mesh.get_surface_count():
				var vs: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
				for i in range(0, vs.size(), maxi(1, vs.size() / 1500)):
					pts.append(xf * vs[i])
		_hulls[key] = pts
	return _hulls[key]


## An engine goes over on its side and stays on the ground all the way: it used to lean at 34 degrees
## with its wheels sunk in the grass.
func _fall_over(y: float) -> Animation:
	var a := Animation.new()
	a.length = 1.6
	var turn := []
	var up := []
	for k in 17:
		var t := 1.5 * k / 16.0
		var z := 1.42 * pow(minf(t / 1.0, 1.0), 2.4)
		if t > 1.0:   # it lands, and rocks once
			z -= 0.09 * sin(PI * (t - 1.0) / 0.5)
		var low := 0.0
		var b := Basis(Vector3(0, 0, 1), z)
		for p in _hull():
			low = minf(low, (b * p).y)
		turn.append([t, z])
		up.append([t, y - low * model_scale - 0.05])
	_track(a, "rotation:z", turn)
	_track(a, "position:y", up)
	return a


func _topple(len: float, y: float) -> Animation:
	var a := Animation.new()
	a.length = len
	_track(a, "rotation:z", [[0.0, 0.0], [len * 0.6, 0.55], [len, 0.6]])
	_track(a, "position:y", [[0.0, y], [len, y - 0.6]])
	return a
