class_name MarchView
extends Node3D
## One march on the world map: a small squad of real unit models (the hero leads when he marches), a team banner
## and the route drawn on the ground. Reads its state from the Game autoload every frame.

const SCALE := 1.35
const MAX_SHOWN := 4

var march_id := -1
var gen: WorldGen
var squad: Array[Unit] = []
var _route: MeshInstance3D
var _banner: Node3D
var _trail: CPUParticles3D
var _phase := ""
var _players: Array[AnimationPlayer] = []
var _pace := 1        # 1: animated every frame, FAR_STEP: every third one, 0: not at all
var _tick := 0
var _owed := 0.0
var _room: Array = []   # of each in the squad: [ahead of its middle, behind it, to each side] in metres
var _back: Array = []   # how far behind the leader's middle each one goes


func setup(m: Dictionary, g: WorldGen) -> void:
	march_id = m["id"]
	gen = g
	var kinds: Array[String] = []
	if m["hero"]:
		kinds.append(Game.god_body)
	if m.get("champion", "") != "":
		kinds.append(m["champion"])
	var order := Game.TROOPS.duplicate()
	order.reverse()  # highest tiers first: the strongest-looking lead, then fill with the rest
	for t in order:
		if int(m["units"].get(t, 0)) > 0 and kinds.size() < MAX_SHOWN:
			kinds.append(t)
	var extra := 0
	while kinds.size() < MAX_SHOWN and extra < 8:
		extra += 1
		for t in Game.TROOPS:
			var have := 0
			for k in kinds:
				if k == t:
					have += 1
			if int(m["units"].get(t, 0)) > have and kinds.size() < MAX_SHOWN:
				kinds.append(t)
	for k in kinds:
		var u := UnitDefs.make(k)
		if u == null:
			continue
		u.scale = Vector3.ONE * SCALE
		add_child(u)
		squad.append(u)
		if k == Game.god_body and m["hero"]:
			u.scale *= GodLook.battle_scale(Game.stage())
			GodLook.dress(u, Game.domain, Game.stage(), Game.aspects)
			Skins.dress(u, Game.domain)
		for ap in u.find_children("*", "AnimationPlayer", true, false):
			_players.append(ap)
	_make_room()
	# banner carried over the squad
	_banner = Node3D.new()
	add_child(_banner)
	var pole := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.05
	c.bottom_radius = 0.05
	c.height = 4.2
	pole.mesh = c
	pole.material_override = MapProps.tmat("T_WoodPlanks", 1.0)
	pole.position.y = 2.1
	_banner.add_child(pole)
	var flag := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.05, 1.2, 0.9)
	flag.mesh = b
	flag.material_override = MapProps.tmat("T_Cloth", 0.5, Game.banner_colour().lightened(0.08))
	flag.position = Vector3(0, 3.5, 0.48)
	_banner.add_child(flag)
	_trail = Trails.make(self, Store.trail_on)
	Store.changed.connect(func():      # another banner or trail put on while they are out
		if is_instance_valid(flag):
			flag.material_override = MapProps.tmat("T_Cloth", 0.5, Game.banner_colour().lightened(0.08))
		if is_instance_valid(_trail):
			_trail.queue_free()
		_trail = Trails.make(self, Store.trail_on))
	_build_route(m)


const ROW := 2.4
const LANE := 1.1
const GAP := 0.3

## A short column: the leader in front, the rest two abreast behind, ROW metres apart, further where one would touch the
## one before (the wings and the sun disc of an Ascendant god reached into the troops behind him; horses are longer than
## a row).
func _make_room() -> void:
	for u in squad:
		_room.append(_room_of(u))
	_back.resize(squad.size())
	for i in squad.size():
		var row := (i + 1) / 2
		var back := row * ROW
		for k in i:
			if (k + 1) / 2 < row and absf(_lane(i) - _lane(k)) < _room[k][2] + _room[i][2] + GAP:
				back = maxf(back, _back[k] + _room[k][1] + _room[i][0] + GAP)
		_back[i] = back
		if i > 0 and i % 2 == 0:   # two abreast stay abreast
			_back[i] = maxf(back, _back[i - 1])
			_back[i - 1] = _back[i]


## Beside the middle line: two broad engines side by side stood in each other.
func _lane(i: int) -> float:
	return 0.0 if i == 0 else maxf(LANE, _room[i][2] + 0.2) * (-1.0 if i % 2 == 1 else 1.0)


## How far a body reaches from its middle while it runs, gallops or rolls: itself, its horse and what a god wears on his
## back, not the weapons in hands. (A few poses of its march, taken once as it sets out.)
static func _room_of(u: Unit) -> Array:
	u.travel(Game.MARCH_SPEED)
	var by: Array = [u.anim]
	if u is RiggedUnit and (u as RiggedUnit).horse_anim:
		(u as RiggedUnit)._step_horse()
		by.append((u as RiggedUnit).horse_anim)
	var inv := u.global_transform.affine_inverse()
	var body: Array = []    # [node, its skeleton (null: a stiff part), the bone it hangs on or -1]
	for n in u.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.visible or mi.name == "BlobShadow":
			continue
		var on: BoneAttachment3D = null
		var worn := false
		var up: Node = mi
		while up != u:
			worn = worn or up.has_meta("aspect_part")
			if up is BoneAttachment3D:
				on = up
			up = up.get_parent()
		if on != null and not worn:
			continue
		if on != null:
			body.append([mi, on.get_parent() as Skeleton3D, on.bone_idx, on.global_transform.affine_inverse() * mi.global_transform])
		else:
			body.append([mi, mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin else null, -1, Transform3D.IDENTITY])
	var box := AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 1, 0.6))
	for pose in 6:
		for ap: AnimationPlayer in by:
			if ap:
				ap.advance(0.6 if pose == 0 else 0.11)   # out of the blend, then on through the stride
		for b in body:
			var skel: Skeleton3D = b[1]
			if skel == null:
				box = box.merge((inv * (b[0] as Node3D).global_transform) * (b[0] as MeshInstance3D).mesh.get_aabb())
			elif b[2] >= 0:
				box = box.merge((inv * skel.global_transform * skel.get_bone_global_pose(b[2]) * (b[3] as Transform3D)) * (b[0] as MeshInstance3D).mesh.get_aabb())
			else:   # a skinned mesh's own box says nothing: its bones do, and a hand's breadth
				var to := inv * skel.global_transform
				for i in skel.get_bone_count():
					box = box.merge(AABB(to * skel.get_bone_global_pose(i).origin, Vector3.ZERO).grow(0.1 if i > 0 else 0.0))
	var out := [-box.position.z, box.end.z, maxf(-box.position.x, box.end.x)]
	if u is SiegeUnit and u.model_scene.resource_path.get_file().get_basename() in SiegeUnit.GEAR_LEGS:   # its legs step by the way it goes
		out[0] += SiegeUnit.TITAN_RUN[1] * u.model_scale
		out[1] += SiegeUnit.TITAN_RUN[1] * u.model_scale
	if u is SiegeUnit and (u as SiegeUnit).float_style == "storm":   # it whirls round: as far to every side
		var r := maxf(maxf(out[0], out[1]), out[2])
		out = [r, r, r]
	return out.map(func(x): return x * u.scale.x)


func _build_route(m: Dictionary) -> void:
	var p: PackedVector2Array = m["path"]
	var col := Color(0.95, 0.35, 0.25, 0.75) if m["kind"] == "attack" else Color(0.45, 0.85, 1.0, 0.75)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.35
	# dashes: 1.6 m on, 1.0 m off
	var acc := 0.0
	for i in p.size() - 1:
		var a := p[i]
		var bb := p[i + 1]
		var seg := a.distance_to(bb)
		if seg < 0.001:
			continue
		var d := (bb - a) / seg
		var n := d.orthogonal() * w
		var s := 0.0
		while s < seg:
			var on := fmod(acc + s, 2.6) < 1.6
			var e := minf(seg, s + 0.5)
			if on:
				var q0 := a + d * s
				var q1 := a + d * e
				var y0 := gen.height_at(q0.x, q0.y) + 0.12
				var y1 := gen.height_at(q1.x, q1.y) + 0.12
				var v := [Vector3(q0.x - n.x, y0, q0.y - n.y), Vector3(q0.x + n.x, y0, q0.y + n.y),
						Vector3(q1.x - n.x, y1, q1.y - n.y), Vector3(q1.x + n.x, y1, q1.y + n.y)]
				for vi in [0, 1, 2, 1, 3, 2]:
					im.surface_set_color(col)
					im.surface_add_vertex(v[vi])
			s = e
		acc += seg
	im.surface_end()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_route = MeshInstance3D.new()
	_route.mesh = im
	_route.material_override = mat
	_route.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the route is drawn in world space: keep it out of this node's transform
	_route.top_level = true
	add_child(_route)


## Bodies nobody can see are not animated, and from high above (a soldier is a few pixels) they move every third frame:
## since every body animates all the time (23 Dec 2026) four marches cost the map almost half as much work again.
const FAR := 110.0
const FAR_STEP := 3
const MARGIN := 16.0   # room for the column, the banner and the shadows

func _spare(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or squad.is_empty():
		return
	var at := squad[0].global_position
	var pace := FAR_STEP if cam.global_position.distance_squared_to(at) > FAR * FAR else 1
	for pl in cam.get_frustum():
		if pl.distance_to(at) > MARGIN:
			pace = 0
			break
	if pace != _pace:
		_pace = pace
		_owed = 0.0
		for u in squad:
			u.process_mode = Node.PROCESS_MODE_DISABLED if pace == 0 else Node.PROCESS_MODE_INHERIT
		for ap in _players:
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if pace == FAR_STEP \
					else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	if pace == FAR_STEP:
		_owed += delta
		_tick += 1
		if (_tick + march_id) % FAR_STEP == 0:   # the marches take turns
			for ap in _players:
				ap.advance(_owed)
			_owed = 0.0


func _process(delta: float) -> void:
	var m := Game.march_by_id(march_id)
	if m.is_empty():
		queue_free()
		return
	var pos := Game.march_pos(m)
	var dir := Game.march_dir(m)
	var phase: String = m["phase"]
	var moving := phase in ["out", "back"]
	_route.visible = phase == "out"
	var fwd3 := Vector3(dir.x, 0, dir.y)
	var side := Vector3(-dir.y, 0, dir.x)
	var yaw := atan2(-dir.x, -dir.y)
	for i in squad.size():
		var u := squad[i]
		var off: Vector3
		if phase == "work" or phase == "battle":
			var a := TAU * i / maxf(1.0, squad.size()) + 0.6
			off = Vector3(cos(a), 0, sin(a)) * 3.2
		else:
			off = -fwd3 * _back[i] + side * _lane(i)
		var p3 := Vector3(pos.x, 0, pos.y) + off
		p3.y = gen.height_at(p3.x, p3.z)
		u.global_position = p3
		if moving:
			u.rotation.y = yaw
			u.travel(Game.MARCH_SPEED * Game.march_speed(m))
		elif phase == "work":
			var to := Vector3(pos.x, 0, pos.y) - Vector3(p3.x, 0, p3.z)
			u.rotation.y = atan2(-to.x, -to.z)
			if not u.has_state("Attack"):
				u.loop("Idle")
			elif u.state != "Attack" or not u.anim.is_playing():
				u.play("Attack")  # chopping, quarrying, harvesting
		else:
			u.loop("Idle")
	if not squad.is_empty():
		var lead := squad[0].global_position
		_banner.global_position = lead - fwd3 * 1.0 + side * 0.9
		if _trail:
			_trail.global_position = lead - fwd3 * (_back[-1] * 0.6 if not _back.is_empty() else 1.0) + Vector3.UP * 0.5
			_trail.emitting = moving and _pace == 1
	_phase = phase
	_spare(delta)


## Seen, and from near enough to be animated every frame.
func near() -> bool:
	return _pace == 1 and _phase in ["out", "back"]


## Screen anchor for the 2D marker.
func anchor() -> Vector3:
	return (squad[0].global_position if not squad.is_empty() else global_position) + Vector3.UP * 4.6
