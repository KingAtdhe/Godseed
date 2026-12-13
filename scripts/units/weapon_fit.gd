class_name WeaponFit
extends RefCounted
## Fits a separate weapon GLB into a hand. The weapon models come in different poses (lying along X, Y or Z, head
## either way), so the fit is measured from the mesh: the long axis, which end is the head (the wider end) or, for
## blades and lances, where the guard is (the widest slice), and from that the grip point:
##   blade / lance : just behind the guard        short : near the butt       pole : a third of the way up
##   bow / crossbow / held : the middle           shield : centre, on the forearm       quiver : centre, on the back
## The hand frame (which bone axis the weapon points along) was found with tests/probes/weapon_probe.gd.

## Bone-space axis the weapon's head points along in the right / left hand (perpendicular to the fingers, the
## thumb side of the fist), and the bone axis its flat side faces.
static var axis_r := Vector3(1, -0.6, 0).normalized()
static var axis_l := Vector3(0, 0, 1)
static var flat_r := Vector3(1, 0, 0)
## A couched lance points forward more than a sword is raised.
static var lance_r := Vector3(1, -0.15, 0).normalized()
static var flat_l := Vector3(1, 0, 0)
## Shield on the left forearm: its face points along shield_out, its top along shield_up (bone space).
static var shield_out := Vector3(1, 0, 0)
static var shield_up := Vector3(0, 0, 1)
## Quiver on Spine2: behind the back.
static var back_dir := Vector3(0, 0, -1)
## Grip point from the hand joint, bone space (metres at character scale 1): along the fingers to the palm.
static var grip_offset := Vector3(0, 0.08, 0.02)


static func measure(w: Node3D) -> Dictionary:
	var pts := PackedVector3Array()
	for mi in w.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = m
		while n != w and n is Node3D:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for si in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var step := maxi(1, vs.size() / 3000)
			for i in range(0, vs.size(), step):
				pts.append(xf * vs[i])
	if pts.is_empty():
		return {}
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = mn.min(p)
		mx = mx.max(p)
	var size := mx - mn
	var ax := 0
	for i in 3:
		if size[i] > size[ax]:
			ax = i
	var thin := 0 if ax != 0 else 1
	for i in 3:
		if i != ax and size[i] < size[thin]:
			thin = i
	var mid := 3 - ax - thin
	var centre := (mn + mx) * 0.5
	# width profile along the long axis
	const BINS := 20
	var width := PackedFloat32Array()
	width.resize(BINS)
	for p in pts:
		var t := (p[ax] - mn[ax]) / maxf(size[ax], 0.0001)
		var b := clampi(int(t * BINS), 0, BINS - 1)
		var q := p - centre
		q[ax] = 0.0
		width[b] = maxf(width[b], q.length())
	var a_end := 0.0
	var b_end := 0.0
	for i in 5:
		a_end = maxf(a_end, width[i])
		b_end = maxf(b_end, width[BINS - 1 - i])
	var guard := 0
	for i in BINS:
		if width[i] > width[guard]:
			guard = i
	var e := Vector3.ZERO
	e[ax] = 1.0
	var t_unit := Vector3.ZERO
	t_unit[thin] = 1.0
	var m_unit := Vector3.ZERO
	m_unit[mid] = 1.0
	return {"min": mn, "max": mx, "size": size, "centre": centre, "e": e, "ax": ax, "thin": t_unit, "mid": m_unit,
			"head_plus": b_end >= a_end, "guard_t": (guard + 0.5) / BINS, "len": size[ax]}


## Weapon transform inside the BoneAttachment3D. k = weapon scale (keeps it at its size in metres), unit = bone
## units per metre (for the grip offset).
static func grip_transform(info: Dictionary, kind: String, k: float, unit: float) -> Transform3D:
	var e: Vector3 = info["e"]
	var head_plus: bool = info["head_plus"]
	var gt: float = info["guard_t"]
	var point := e if head_plus else -e      # toward the head / blade tip
	var grip_t := 0.5                        # 0 = min end, 1 = max end along the long axis
	match kind:
		"blade", "lance":
			# the point is the end away from the guard; the grip sits just behind the guard
			point = e if gt < 0.5 else -e
			grip_t = gt - 0.07 if gt < 0.5 else gt + 0.07
			if kind == "lance":
				grip_t = gt - 0.1 if gt < 0.5 else gt + 0.1
		"short":
			grip_t = 0.1 if head_plus else 0.9
		"pole":
			grip_t = 0.35 if head_plus else 0.65
		"crossbow":
			grip_t = 0.4 if head_plus else 0.6
	grip_t = clampf(grip_t, 0.03, 0.97)
	var mn: Vector3 = info["min"]
	var size: Vector3 = info["size"]
	var grip: Vector3 = info["centre"]
	var ax: int = info["ax"]
	grip[ax] = mn[ax] + size[ax] * grip_t
	var flat: Vector3 = info["thin"]
	var basis: Basis
	var off := grip_offset / maxf(unit, 0.000001)
	match kind:
		"shield":
			# face (thin axis) outward, the long side up the forearm, centred a little out from the arm
			basis = _frame(e, flat, shield_up, shield_out)
			off = (Vector3(0, 0.14, 0) + shield_out * 0.09) / maxf(unit, 0.000001)
			grip = info["centre"]
		"quiver":
			basis = _frame(e, flat, Vector3(0, 1, 0), back_dir)
			off = (back_dir * 0.18 + Vector3(0, 0.05, 0)) / maxf(unit, 0.000001)
			grip = info["centre"]
		"bow", "held":
			basis = _frame(point, flat, axis_l, flat_l)
		"lance":
			basis = _frame(point, flat, lance_r, flat_r)
		_:
			basis = _frame(point, flat, axis_r, flat_r)
	basis = basis.scaled(Vector3.ONE * k)
	return Transform3D(basis, off - basis * grip)


## Grip point (weapon space) for a kind, as grip_transform places it.
static func grip_point(info: Dictionary, kind: String) -> Vector3:
	var head_plus: bool = info["head_plus"]
	var t := 0.5
	if kind == "pole":
		t = 0.35 if head_plus else 0.65
	var g: Vector3 = info["centre"]
	var ax: int = info["ax"]
	g[ax] = info["min"][ax] + info["size"][ax] * t
	return g


## Rotation taking weapon axis `a` onto bone axis `to_a`, and weapon axis `b` as close as possible onto `to_b`.
static func _frame(a: Vector3, b: Vector3, to_a: Vector3, to_b: Vector3) -> Basis:
	var a1 := a.normalized()
	var b1 := (b - a1 * a1.dot(b)).normalized()
	var c1 := a1.cross(b1)
	var a2 := to_a.normalized()
	var b2 := (to_b - a2 * a2.dot(to_b)).normalized()
	var c2 := a2.cross(b2)
	var src := Basis(a1, b1, c1)
	var dst := Basis(a2, b2, c2)
	return dst * src.inverse()
