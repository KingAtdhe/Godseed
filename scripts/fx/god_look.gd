class_name GodLook
extends RefCounted
## How the god looks as it grows (GDD Art: "Bodies grow at Exalted and Ascendant and gain added parts"; Godseed
## stages: a glowing seed, a young tree-god sprouting, a walking god in the city, a god that towers over the
## skyline, a colossus seen from anywhere nearby).
##   city_god(parent, pos, domain, stage, body, aspects, ascended)  the god in front of the Sanctum
##   dress(u, domain, stage, aspects)                                Aspect parts and aura on a god body
##   battle_scale(stage)                                             how much bigger the god marches when grown
## The Sapling Aspect gives an aura in the domain colour, the Exalted Aspect a head piece (crown, horns, antlers,
## halo) and the Ascendant Aspect a back piece (wings, fins, a halo ring). Parts live in art/gods/parts/<id>/.
## Takes the state as arguments (no Game reference), so probes can use it.

const PARTS_DIR := "res://art/gods/parts/"
## Aspect id -> slot. Exalted picks sit on the head, Ascendant picks on the back. "w" = width of the part as a
## share of the body's height, "z" = how much further back it stands (a thick sun disc swallowed the head), "cut" = a
## loose scrap of the model, floating by the god's feet, that is not drawn.
const PARTS := {
	"pyrelord": {"slot": "head", "w": 0.17}, "ashcaller": {"slot": "head", "w": 0.17},
	"suneater": {"slot": "back", "w": 1.05}, "worldsmith": {"slot": "back", "w": 0.6},
	"undertow": {"slot": "head", "w": 0.17}, "maelstrom": {"slot": "head", "w": 0.17},
	"deepcrown": {"slot": "back", "w": 0.85}, "skyrender": {"slot": "back", "w": 1.05},
	"bloomward": {"slot": "head", "w": 0.17}, "wildbloom": {"slot": "head", "w": 0.3},
	"worldroot": {"slot": "back", "w": 0.9}, "greencrown": {"slot": "back", "w": 1.0,
			"cut": AABB(Vector3(0.1, -0.52, -0.1), Vector3(0.27, 0.29, 0.2))},
	"soulbinder": {"slot": "head", "w": 0.17}, "nightveil": {"slot": "head", "w": 0.2},
	"endlessnight": {"slot": "back", "w": 1.05,
			"cut": AABB(Vector3(-0.34, -0.48, -0.1), Vector3(0.2, 0.33, 0.12))}, "deathless": {"slot": "back", "w": 0.55},
	"arbiter": {"slot": "head", "w": 0.17}, "bulwark": {"slot": "head", "w": 0.17},
	"dawnbringer": {"slot": "back", "w": 0.6, "z": 0.075}, "highsun": {"slot": "back", "w": 0.85},
}
## Where a head piece sits on each rigged body, measured from its skinned head vertices: [seat height above the
## head bone, crown width, forward offset], all as shares of the body's height (crown width for a plain crown,
## PARTS "w" 0.17; wider pieces grow in proportion).
const HEAD_FIT := {
	"Flameborn": [0.055, 0.19, -0.008], "Kilnwalker": [0.025, 0.2, -0.03], "Elderwood": [0.105, 0.3, 0.03],
	"Huntmother": [0.1, 0.18, -0.04], "Reaper": [0.034, 0.12, -0.012], "Wraithlord": [0.069, 0.13, -0.008],
	"Sunknight": [0.085, 0.17, -0.004], "Radiant": [0.1, 0.17, 0.004],
}
## The bodies without a skeleton, measured on their models: [head piece height, z, back piece height, z], as shares of
## the model's height (-z is forward). The middle of their box is air: the crown hung behind the Leviathan's head and
## the wings on its tail and at the tips of the Tempest's hair.
const FLOAT_FIT := {"Leviathan": [0.86, -0.17, 0.62, 0.03], "Tempest": [0.91, -0.06, 0.68, 0.03]}
## Height (m) of the god in the city at Awakened, Exalted, Ascendant.
const CITY_HEIGHT := [0.0, 0.0, 6.0, 12.0, 20.0]
## Battle / march size of the god body at Awakened, Exalted, Ascendant (x its normal battle size).
const BATTLE_GROWTH := [1.0, 1.0, 1.0, 1.15, 1.3]


static func battle_scale(stage: int) -> float:
	return BATTLE_GROWTH[clampi(stage, 0, 4)]


static func part_path(id: String) -> String:
	return PARTS_DIR + "%s/SM_Part_%s.glb" % [id, id.capitalize().replace(" ", "")]


## The id of the Aspect picked at `st` (or "").
static func picked(domain: String, aspects: Dictionary, st: int) -> String:
	if not aspects.has(st):
		return ""
	return Divine.ASPECTS[domain][st][int(aspects[st])]["id"]


## The god in the city for the stage: the Seed on its altar (Seed), the Sapling on the altar (Sapling), then the
## Awakened body standing on the plaza, growing at Exalted and Ascendant. Returns the holder node.
static func city_god(parent: Node3D, pos: Vector3, domain: String, stage: int, body: String, aspects: Dictionary,
		ascended: bool = false) -> Node3D:
	var holder := Node3D.new()
	holder.name = "God"
	holder.position = pos
	parent.add_child(holder)
	GodStage.build(holder, domain, stage)
	if stage <= 0 or body == "":
		var seed := UnitDefs.make_seed(domain)
		seed.scale = Vector3.ONE * 3.2
		holder.add_child(seed)
		seed.rotation.y = PI
		return holder
	if stage == 1:
		var altar: Node3D = (load("res://art/ember_seed/SM_Ember_Altar.glb") as PackedScene).instantiate()
		altar.scale = Vector3.ONE * 3.2
		holder.add_child(altar)
		var sap := UnitDefs.make(UnitDefs.DOMAINS[domain]["sapling"])
		if sap:
			holder.add_child(sap)
			sap.rotation.y = PI
			sap.position.y = 0.528 * 3.2
			_fit_height(sap, 3.4)
			dress(sap, domain, stage, aspects)
		return holder
	var u := UnitDefs.make(body)
	if u == null:
		return holder
	holder.add_child(u)
	u.rotation.y = PI   # face the gate (south, +Z)
	u.position.z = 1.5  # a step out from the altar's spot, clear of the Sanctum's stairs
	_fit_height(u, CITY_HEIGHT[clampi(stage, 2, 4)])
	dress(u, domain, stage, aspects)
	if ascended:
		gild(u)
	GodStage.live(u)
	return holder


## Scales a unit already in the tree so its model stands `h` metres tall.
static func _fit_height(u: Node3D, h: float) -> void:
	var box := _aabb(u)
	if box.size.y <= 0.01:
		return
	u.scale *= h / box.size.y


## The bounding box of every mesh under `u`, in `u`'s parent space (rest pose).
static func _aabb(u: Node3D, space: Node3D = null) -> AABB:
	var ref: Node3D = space if space else (u.get_parent() as Node3D)
	var inv := ref.global_transform.affine_inverse() if ref else Transform3D.IDENTITY
	var box := AABB()
	var first := true
	for n in u.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.visible or mi.name == "BlobShadow":
			continue
		var b: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
		var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin else null
		if skel:
			# a skinned mesh's own box is in bind space (often 100x off): measure the posed skeleton instead
			var sx := inv * skel.global_transform
			b = AABB(sx * skel.get_bone_global_pose(0).origin, Vector3.ZERO)
			for i in skel.get_bone_count():
				b = b.expand(sx * skel.get_bone_global_pose(i).origin)
			var pad := b.size.y * 0.06
			b = b.grow(pad)
			b.position.y += pad   # feet sit on the lowest bone; the head reaches above the top one
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	return box


## The Ascended look: a golden glow over the god's own colours.
static func gild(u: Node) -> void:
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gold.albedo_color = Color(1.0, 0.75, 0.25, 0.28)
	for mi in u.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = gold
	if u is Unit:
		(u as Unit).rest_overlay = gold


## Puts the Aspect parts and the aura on a god body (or Sapling) that is already in the tree.
static func dress(u: Node3D, domain: String, stage: int, aspects: Dictionary) -> void:
	if u.has_meta("dressed"):
		return
	u.set_meta("dressed", true)
	var box := _aabb(u, u)
	var h := box.size.y
	if h <= 0.01:
		return
	var sap_pick := picked(domain, aspects, 1)
	if sap_pick != "":
		_aura(u, box, UnitDefs.DOMAINS[domain]["col"], int(aspects[1]))
	for st in [3, 4]:
		var id := picked(domain, aspects, st)
		if id == "" or stage < st or not PARTS.has(id):
			continue
		var p := part_path(id)
		if not Packs.has(p) or u.has_meta("stand_in"):   # parts come with the extra pack, and fit their own body
			continue
		_attach(u, (load(p) as PackedScene).instantiate(), PARTS[id], box, String(u.get_meta("type", "")))


## Head pieces ride the head bone, back pieces the upper spine; bodies without a skeleton (the floating
## Leviathan and Tempest) carry them on the model at the top / the back of their box.
static func _attach(u: Node3D, part: Node3D, info: Dictionary, box: AABB, body: String = "") -> void:
	var h := box.size.y
	var head: bool = info["slot"] == "head"
	var fit: Array = HEAD_FIT.get(body, [0.075, 0.17, 0.0])
	if info.has("cut"):
		_cut(part, info["cut"])
	# the part's own size, measured once it is in the tree
	u.add_child(part)
	var pbox := _aabb(part, part)
	var pw := maxf(pbox.size.x, 0.01)
	var w: float = float(info["w"]) * (float(fit[1]) / 0.17 if head else 1.0)
	if not head and _skeleton(u) == null:
		w *= 0.65   # the floating Leviathan and Tempest are wide for their height
	var k := w * h / pw   # in u-space units
	u.remove_child(part)
	var skel := _skeleton(u)
	var bone := -1
	if skel:
		bone = _bone(skel, ["head"] if head else ["spine2", "spine_03", "spine_3", "spine_2", "spine1"])
	# where the part goes, in u-space: the unit faces -Z, so the back is +Z
	var at: Vector3
	if bone >= 0:
		var bg: Transform3D = u.global_transform.affine_inverse() * skel.global_transform * skel.get_bone_global_pose(bone)
		at = bg.origin + (Vector3(0, h * float(fit[0]), h * float(fit[2])) if head else Vector3(0, h * 0.02, h * (0.06 + float(info.get("z", 0.0)))))
	else:
		at = Vector3(box.get_center().x, box.end.y - h * (0.06 if head else 0.4),
				box.get_center().z + (0.0 if head else box.size.z * 0.35))
		if FLOAT_FIT.has(body):
			var ff: Array = FLOAT_FIT[body]
			at = Vector3(0, box.position.y + h * float(ff[0 if head else 2]), h * float(ff[1 if head else 3]))
	# upright, facing the unit's forward, at the right size: the parts face +Z like every asset
	var want := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * k), at - Vector3(0, pbox.position.y * k, 0) \
			if head else at - Vector3(0, (pbox.position.y + pbox.size.y * 0.5) * k, 0))
	if bone >= 0:
		var ba := BoneAttachment3D.new()
		ba.bone_idx = bone
		skel.add_child(ba)
		var bone_u: Transform3D = u.global_transform.affine_inverse() * skel.global_transform * skel.get_bone_global_pose(bone)
		ba.add_child(part)
		part.transform = bone_u.affine_inverse() * want
	else:
		var host: Node3D = (u as Unit).model if u is Unit and (u as Unit).model else u
		var host_u: Transform3D = u.global_transform.affine_inverse() * host.global_transform
		host.add_child(part)
		part.transform = host_u.affine_inverse() * want
	part.set_meta("aspect_part", info["slot"])


static var _trimmed := {}   # source mesh -> the mesh without its scrap


static func _cut(part: Node3D, box: AABB) -> void:
	for n in part.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not _trimmed.has(mi.mesh):
			var out := ArrayMesh.new()
			for s in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var keep := PackedInt32Array()
				var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				for t in range(0, ix.size(), 3):
					if not (box.has_point(vs[ix[t]]) and box.has_point(vs[ix[t + 1]]) and box.has_point(vs[ix[t + 2]])):
						keep.append_array([ix[t], ix[t + 1], ix[t + 2]])
				arr[Mesh.ARRAY_INDEX] = keep
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				out.surface_set_material(s, mi.mesh.surface_get_material(s))
			_trimmed[mi.mesh] = out
		mi.mesh = _trimmed[mi.mesh]


static func _skeleton(u: Node) -> Skeleton3D:
	var s := u.find_children("*", "Skeleton3D", true, false)
	return s[0] if not s.is_empty() else null


## The first bone whose name (lower case, without the "mixamorig_" / "tripo__" prefix) matches one of `names` in order;
## "head" skips HeadTop_End. Tripo's beast rig has Head_0 (neck end) and Head_1 (skull): the last one wins.
static func _bone(skel: Skeleton3D, names: Array) -> int:
	for want in names:
		var hit := -1
		for i in skel.get_bone_count():
			var n := skel.get_bone_name(i).to_lower()
			for pre in ["mixamorig:", "mixamorig_", "tripo::", "tripo__"]:
				n = n.trim_prefix(pre)
			if n.contains("top") or n.contains("end"):
				continue
			if n == want or (want == "head" and n.begins_with("head")):
				hit = i
		if hit >= 0:
			return hit
	return -1


## A small painted star that keeps its colour on bright ground (mixed, unshaded).
static func _mote(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size) * 2.2
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = UiSkin.fx("sparkle")
	m.disable_receive_shadows = true
	q.material = m
	return q


## The Sapling Aspect's aura: motes in the domain colour, rising (first pick) or circling (second pick).
static func _aura(u: Node3D, box: AABB, col: Color, pick: int) -> void:
	var h := box.size.y
	var p := GPUParticles3D.new()
	p.name = "AspectAura"
	p.amount = 30 if GameSettings.quality == "high" else 14
	p.lifetime = 2.6
	p.preprocess = 2.6
	p.local_coords = true
	p.visibility_aabb = AABB(Vector3(-h, -0.2, -h), Vector3(2 * h, 1.6 * h, 2 * h))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = maxf(box.size.x, box.size.z) * 0.45
	m.emission_ring_inner_radius = m.emission_ring_radius * 0.7
	m.emission_ring_height = 0.0
	m.gravity = Vector3.ZERO
	if pick == 0:
		m.direction = Vector3.UP
		m.spread = 12.0
		m.initial_velocity_min = h * 0.22
		m.initial_velocity_max = h * 0.38
	else:
		m.direction = Vector3.UP
		m.spread = 4.0
		m.initial_velocity_min = h * 0.08
		m.initial_velocity_max = h * 0.14
		m.orbit_velocity_min = 0.35
		m.orbit_velocity_max = 0.5
	m.scale_min = 0.6
	m.scale_max = 1.0
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(col, 0.0), Color(col.lightened(0.35), 0.95), Color(col, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = g
	m.color_ramp = ramp
	p.process_material = m
	p.draw_pass_1 = _mote(maxf(h * 0.05, 0.08))
	p.position = Vector3(box.get_center().x, box.position.y + h * 0.05, box.get_center().z)
	u.add_child(p)
