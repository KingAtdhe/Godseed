extends SceneTree
## Does anybody on a march run into the one before him? (not shipped, pass/fail, 23 Dec 2026.) Every Ascendant god with
## either of his back pieces leads a squad on the real map; then columns of horses and of engines. For 30 frames the
## bones and the pieces a god wears are followed: least way between the last of the one ahead and the first of the one
## behind, where they are not beside each other.
## godot --headless --path . --fixed-fps 30 -s tests/probes/march_room.gd
var game: Node
var f := 0
var t0 := 0
var n := -1
var jobs: Array = []
var least := {}
var bad := 0


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		game._reset()
		game.tut = -1
		for d in ([] if OS.get_environment("ONLY") == "squads" else UnitDefs.DOMAIN_ORDER):
			for b in UnitDefs.DOMAINS[d]["bodies"]:
				for a in 2:
					jobs.append([d, b, a, {"Spearmen": 5, "Bowmen": 5}])
		for a in [{"Knights": 9, "Lancers": 9}, {"Stormriders": 9, "Paragons": 9}, {"Ram": 5, "Catapult": 5}, {"SiegeTower": 5, "TitanEngine": 5}, {"Trebuchet": 9}]:
			jobs.append(["", "", 0, a])
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		return false
	var w := current_scene
	if w == null or w.name != "WorldMap" or f < 20:
		return false
	var k := f - t0
	if t0 == 0 or k > 75:
		if n >= 0:
			_tell()
		n += 1
		if n >= jobs.size():
			print("march_room: %d failed" % bad)
			return true
		var j: Array = jobs[n]
		game.marches.clear()
		game.hero_home = true
		for t in game.army:
			game.army[t] = 0
		if j[0] != "":
			game.domain = j[0]
			game.god_body = j[1]
			game.faith_total = UnitDefs.STAGE_FAITH[4]
			game.buildings["sanctum"] = 20
			game.aspects = {1: j[2], 3: j[2], 4: j[2]}
		for t in j[3]:
			game.army[t] = j[3][t]
		var a: Vector2 = w.gen.site("home")["pos"]
		var best := {}
		for s in w.gen.sites:
			if s["kind"] == "lair" and (best.is_empty() or a.distance_to(s["pos"]) < a.distance_to(best["pos"])):
				best = s
		var got: Dictionary = game.send_march("attack", best["id"], j[3], j[0] != "", w.gen.find_path(a, best["pos"]))
		if got.is_empty():
			print("no march ", j)
			return true
		got["dist"] = minf(got["length"] * 0.3, 20.0)
		t0 = f
		least = {}
		return false
	var p: Vector2 = game.march_pos(game.marches[0])
	w.cam.distance = 14.0
	w.cam._zoom_target = 14.0
	w.cam.look_at_point(Vector3(p.x, 0, p.y))
	if k > 45:
		for v in _views(w):
			_look(v)
	return false


func _look(v: Node) -> void:
	var boxes := []
	for u: Unit in v.squad:
		boxes.append(_box(u, v.squad[0].global_transform.orthonormalized().affine_inverse()))
	for a in boxes.size():
		for b in range(a + 1, boxes.size()):
			var x: float = minf(boxes[a].end.x, boxes[b].end.x) - maxf(boxes[a].position.x, boxes[b].position.x)
			var z: float = maxf(boxes[b].position.z - boxes[a].end.z, boxes[a].position.z - boxes[b].end.z)
			var way := maxf(z, -x)   # beside each other or behind each other, whichever parts them
			var key := "%s > %s" % [v.squad[a].get_meta("type"), v.squad[b].get_meta("type")]
			least[key] = minf(least.get(key, INF), way)


func _box(u: Unit, to: Transform3D) -> AABB:
	var out := AABB(to * u.global_position, Vector3.ZERO)
	for n2 in u.find_children("*", "MeshInstance3D", true, false):
		var mi := n2 as MeshInstance3D
		if mi.mesh == null or not mi.visible or mi.name == "BlobShadow":
			continue
		var worn := false
		var held := false
		var up: Node = mi
		while up != u:
			worn = worn or up.has_meta("aspect_part")
			held = held or up is BoneAttachment3D
			up = up.get_parent()
		if held and not worn:
			continue
		var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin else null
		if sk:
			for i in sk.get_bone_count():
				out = out.expand(to * sk.global_transform * sk.get_bone_global_pose(i).origin)
		else:
			for i in 8:
				out = out.expand(to * mi.global_transform * mi.mesh.get_aabb().get_endpoint(i))
		if OS.get_environment("DEBUG") != "" and f - t0 == 50:
			print("   ", u.get_meta("type"), " ", mi.get_path(), "  ", out)
	return out


func _tell() -> void:
	if OS.get_environment("DEBUG") != "":
		for v in _views(current_scene):
			print("   room ", v.get("_room"), " back ", v.get("_back"), " at ", v.squad.map(func(u): return (v.squad[0].global_transform.orthonormalized().affine_inverse() * u.global_position).z))
	var low := INF
	var who := ""
	for key in least:
		if least[key] < low:
			low = least[key]
			who = key
	if low < 0.05:
		bad += 1
	print("%-10s %-11s %d  least room %+.2f m (%s)%s" % [jobs[n][0], jobs[n][1], jobs[n][2], low, who, "" if low >= 0.05 else "   FAIL"])


func _views(from: Node) -> Array:
	var out := []
	for c in from.get_children():
		if c.get_script() == load("res://scripts/world/march_view.gd"):
			out.append(c)
		else:
			out += _views(c)
	return out
