extends SceneTree
## Do the steps cover the ground? (not shipped, pass/fail.) Everyone is really moved, at a battle's pace and as on a march
## (6 m/s, x1.35, Unit.travel), and what touches the ground is followed in the world: for legs the vertices of the mesh
## itself under each foot (a joint can look planted while the hoof it carries sweeps through the ground: the Tripo horses),
## for wheels the way their rim turns. 100% = nothing slides. Off by more than 15% counts as a failure, unless in KNOWN.
## IDS=Lancers,Ram godot --headless --path . --fixed-fps 60 -s tests/probes/pace_probe.gd
const MARCH := 6.0
const KNOWN := {"Leviathan": "swims", "Tempest": "floats"}
var ids: Array = []
var bad := 0
var f := 0
var i := -1
var mode := 0
var u: Unit
var pts: Array = []       # [[skeleton, [bone, weight, place]...]...] of the vertices near the ground
var was: PackedVector3Array = []
var got := []
var lowest := INF
var ang := []
var wheel := 0.0
var ground := 0.0


func _initialize() -> void:
	ids = ["Outrider", "Lancers", "Knights", "DreadRiders", "Paragons", "Stormriders", "Ram", "Catapult", "Trebuchet", "SiegeTower",
			"TitanEngine", "Huntmother", "EmberSapling", "Flameborn", "Militia", "Slinger", "Spearmen", "Kilnwalker", "Leviathan"]
	if OS.get_environment("IDS") != "":
		ids = Array(OS.get_environment("IDS").split(","))


func _process(delta: float) -> bool:
	if u == null:
		i += 1
		if i >= ids.size() * 2:
			print("pace_probe: %d failed" % bad)
			return true
		mode = i % 2
		u = UnitDefs.make(ids[i / 2])
		root.add_child(u)
		ground = u.move_speed
		if mode == 1:
			u.scale = Vector3.ONE * 1.35
			ground = MARCH
			u.travel(MARCH)
		else:
			u.play(u._move_state())
		f = 0
		pts = _soles()
		was = PackedVector3Array()
		got = []
		ang = []
		wheel = 0.0
		lowest = INF
		return false
	f += 1
	u.position.z -= ground * delta
	if f > 60:
		_look(delta)
	if f > 60 + 240:
		_report()
		u.free()
		u = null
	return false


## The vertices that are low in the bind pose, with what moves them.
func _soles() -> Array:
	var out := []
	for n in u.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin else null
		if sk == null or mi.name.contains("Rider"):
			continue
		var mine := []
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var each := bo.size() / maxi(vs.size(), 1)
			for v in vs.size():
				var row := []
				var at := Vector3.ZERO
				for k in each:
					var w := we[v * each + k]
					if w <= 0.0:
						continue
					var b := mi.skin.get_bind_bone(bo[v * each + k])
					if b < 0:
						b = sk.find_bone(mi.skin.get_bind_name(bo[v * each + k]))
					var p := mi.skin.get_bind_pose(bo[v * each + k]) * vs[v]
					row.append([b, w, p])
					at += sk.get_bone_global_rest(b) * p * w
				at = u.to_local(sk.global_transform * at)
				mine.append([at.y, at, row])
		mine.sort_custom(func(a, b): return a[0] < b[0])
		var floor_y: float = mine[0][0]
		var few := mine.filter(func(a): return a[0] < floor_y + 0.03)
		var step := maxi(1, few.size() / 240)
		for k in range(0, few.size(), step):
			out.append([sk, few[k][2], few[k][1]])
	return out


func _look(delta: float) -> void:
	var now := PackedVector3Array()
	for p in pts:
		var sk: Skeleton3D = p[0]
		var at := Vector3.ZERO
		for r in p[1]:
			at += sk.get_bone_global_pose(r[0]) * (r[2] as Vector3) * float(r[1])
		now.append(sk.global_transform * at)
	if not was.is_empty():
		for k in now.size():
			lowest = minf(lowest, now[k].y)
			if now[k].y < 0.025 * u.scale.x and was[k].y < 0.025 * u.scale.x:   # on the ground: how far did it slide in the world?
				got.append((was[k].z - now[k].z) / delta)
	was = now
	var turns := _wheels()
	if not ang.is_empty() and not turns.is_empty():
		for k in turns.size():
			wheel += absf(wrapf(turns[k][0] - ang[k][0], -PI, PI)) * turns[k][1] / delta / turns.size()
	ang = turns


## [angle, radius in the world] of each wheel; the Titan's legs count as feet
func _wheels() -> Array:
	var out := []
	if u is SiegeUnit:
		for g in u._gear:
			if SiegeUnit.GEAR_LEGS.has(u.model_scene.resource_path.get_file().get_basename()):
				var sole: Vector3 = (g[0] as Node3D).global_transform * Vector3(0, -(g[2] as Transform3D).origin.y, 0)
				if sole.y < 0.025 * u.scale.x:
					if g[0].has_meta("was"):
						got.append(((g[0].get_meta("was") as Vector3).z - sole.z) * Engine.physics_ticks_per_second)
					g[0].set_meta("was", sole)
				else:
					g[0].remove_meta("was")
				lowest = minf(lowest, sole.y)
			else:
				out.append([float(g[0].get_meta("a", 0.0)), float(g[1][2]) * u.model_scale * u.scale.x])
		return out
	var sk := Unit.find_skeleton(u.model)
	if sk:
		for b in sk.get_bone_count():
			if sk.get_bone_name(b).begins_with("wheel"):
				var spoke := sk.get_bone_global_rest(b).affine_inverse().basis * Vector3.UP
				var d := (sk.global_transform.basis * (sk.get_bone_global_pose(b).basis * spoke))
				out.append([atan2(d.z, d.y), (sk.global_transform * sk.get_bone_global_pose(b).origin).y])
	return out


func _report() -> void:
	var share := 0.0
	var what := "?"
	if wheel > 0.0:
		share = wheel / 240.0 / ground
		what = "wheels"
	elif not got.is_empty():
		got.sort()
		share = 1.0 - float(got[got.size() / 2]) / ground
		what = "feet  (half of it within %+.2f to %+.2f m/s, lowest %+.0f cm)" % [got[got.size() / 4], got[got.size() * 3 / 4], lowest * 100.0]
	var rate := u.anim.get_playing_speed()
	var clip := u.state
	var r := u as RiggedUnit
	if r and r.horse_anim:
		rate = r.horse_anim.get_playing_speed()
		clip = r.horse_anim.current_animation
	var id: String = ids[i / 2]
	var ok := absf(share - 1.0) < 0.15 or KNOWN.has(id)
	if not ok:
		bad += 1
	print("%-13s %-6s %.2f m/s  %-7s x %.2f  steps cover %3.0f%%  %s%s" % [id, "march" if mode == 1 else "battle", ground, clip, rate, share * 100.0,
			KNOWN.get(id, what), "" if ok else "   FAIL"])
