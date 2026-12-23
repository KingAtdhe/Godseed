extends SceneTree
## Look round 39 (not shipped): close-ups in the real battlefield.
##   SET=skills  every champion's skill, close: the champion, three Husks pulled in front of it, its skill forced
##               soon; two pictures per champion (as it fires, +0.4 s) -> skill_<id>_a/b.png
##   SET=chief   each Hollow kind's named chief among its kind, close and at the battle's own distance
##   SET=sieges  the siege mark on the sites whose old camp spot was steepest, near (camp, ring and banners), and
##               the wave and wandering-Behemoth rings on lairs by the mountain walls
##   SET=camps   (headless is fine) the siege camp spot of every site a siege can fall on: the ground's rise
##               under the camp's footprint before (the old spot) and now (SagaLook.camp_spot)
## IDS=Kael,Mira limits the champions; BIOME=grass|steppe|snow|marsh|ember (skills rotate through them otherwise).
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 960x600 --fixed-fps 30 -s tests/probes/art39_shots.gd
var f := 0
var t0 := 0
var game: Node
var out := OS.get_environment("SHOT_DIR")
var mode := OS.get_environment("SET")
var ids: Array = []
var i := 0
var champ: Unit
var fired := -1
var cam: Camera3D
const BIOMES := ["grass", "steppe", "snow", "marsh", "ember"]
const KINDS := ["Husk", "Stonegrub", "Rotwing", "HollowKnight", "Dreamweaver"]


func _shot(n: String) -> void:
	var rs := RenderingServer
	print("shot %-22s draws %5d" % [n, rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	if out != "":
		root.get_texture().get_image().save_png("%s/%s.png" % [out, n])


func _hide_ui(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer and c.name != "Vignette":
			(c as CanvasLayer).visible = false


func _start() -> void:
	var b := {"march_id": -5, "camp": "x", "level": 7, "biome": "grass", "tier": 2, "site_kind": "lair",
			"player": {"Spearmen": 4, "Bowmen": 2}, "hero": false, "champion": "",
			"foe_mods": game.site_mod(""), "army_mods": game.army_mods(""), "enemy": {"Husk": 6}}
	if mode == "chief":
		var k: String = ids[i]
		b["enemy"] = {k: 6}
		b["chief"] = {"kind": k, "name": HollowKin.CHIEFS[k][0][0], "epithet": HollowKin.CHIEFS[k][0][1]}
		b["biome"] = BIOMES[i % BIOMES.size()]
	else:
		b["champion"] = ids[i]
		b["biome"] = OS.get_environment("BIOME") if OS.get_environment("BIOME") != "" else BIOMES[i % BIOMES.size()]
	game.pending_battle = b
	fired = -1
	change_scene_to_file("res://scenes/game/Battlefield.tscn")


func _camps() -> void:
	var gen: WorldGen = current_scene.gen
	var cm: Node3D = (load("res://scripts/world/map_props.gd") as GDScript).call("camp", 2, 1)   # by name: map_props names Game
	current_scene.add_child(cm)
	var box := AABB()
	for mi in cm.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	print("war camp footprint ", box)
	cm.queue_free()
	var worst0 := 0.0
	var worst1 := 0.0
	var n := 0
	for s in gen.sites:
		if not (s["kind"] in ["pass", "shrine", "gate", "heart"]):
			continue
		var id: String = s["id"]
		var c: Vector3 = Vector3(s["pos"].x, 0, s["pos"].y)
		var big := id == "heart" or id.begins_with("gate")
		var rad := 15.0 if big else 11.5
		var out2 := Vector2(c.x, c.z).normalized() if Vector2(c.x, c.z).length() > 1.0 else Vector2(0, 1)
		var old := Vector2(c.x, c.z) + out2.rotated(0.5) * (rad + 7.0)
		var sl: Variant = load("res://scripts/fx/saga_look.gd")   # by name, so this probe also runs on the old code
		var now: Vector2 = sl.camp_spot(gen, id, rad, sl.trees_of(current_scene))
		var r0: float = sl.rise(gen, old, sl.CAMP_R)
		var r1: float = sl.rise(gen, now, sl.CAMP_R)
		worst0 = maxf(worst0, r0)
		worst1 = maxf(worst1, r1)
		n += 1
		print("camp %-10s rise before %5.2f m  now %5.2f m  (%.1f m from the site)" % [id, r0, r1, now.distance_to(Vector2(c.x, c.z))])
	print("CAMPS %d sites, worst rise before %.2f m, now %.2f m" % [n, worst0, worst1])


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node("Game")
		seed(5)
		game._reset()
		game.tut = -1
		if OS.get_environment("QUALITY") == "low":
			GameSettings.quality = "low"
		game.playing = true
		match mode:
			"chief":
				ids = KINDS.duplicate()
			"camps", "sieges":
				game.age = "ash"
				game.day = 47
				game.buildings["sanctum"] = 20
				for ph in ["awakening", "shrinewars", "tide", "ascension"]:
					game.story_seen.append("1:" + ph)
				change_scene_to_file("res://scenes/world/WorldMap.tscn")
				return false
			_:
				ids = UnitDefs.CHAMPION_ORDER.duplicate()
				if OS.get_environment("IDS") != "":
					ids = Array(OS.get_environment("IDS").split(","))
		_start()
		t0 = f
		return false
	var sc := current_scene
	if sc == null:
		return false
	var k := f - t0
	if mode == "sieges":
		return _sieges(sc, k)
	if mode == "camps":
		if k == 20:
			_camps()
			quit()
			return true
		return false
	if k == 20:
		_hide_ui(sc)
		cam = Camera3D.new()
		cam.fov = 40
		sc.add_child(cam)
		cam.current = true
		if mode == "chief":
			return false
		champ = sc.champ
		if champ == null:
			print(ids[i], " NO CHAMPION")
			fired = 0
			return false
		champ.global_position = Vector3(0, 0, 4)
		var n := 0
		for u in sc._units(1):   # three in front of it, the rest out of the way
			u.global_position = Vector3(-1.6 + 1.6 * n, 0, 4.0 - (5.0 if champ.ranged else 1.5)) if n < 3 else Vector3(20 + n, 0, -40)
			n += 1
		for u in sc._units(0):
			if u != champ:
				u.global_position = Vector3(-12 - u.get_index() % 5, 0, 12)
		champ._skill_t = 0.6
		return false
	if mode == "chief" and k > 20:
		var c: Unit = null
		for u in sc._units(1):
			if u.has_meta("chief"):
				c = u
		if k == 50 and c:
			var p := c.global_position
			var up2 := 1.0 * c.scale.x
			var cr := c.get_node_or_null("ChiefCrown") as Node3D
			if cr:
				up2 = maxf(up2, cr.global_position.y - p.y - 0.6)   # a flyer's head is far over its feet
			cam.look_at_from_position(p + Vector3(3.6, up2 + 2.2, 4.0) * Vector3(c.scale.x, 1, c.scale.x), p + Vector3(0, up2, 0))
		if k == 56:
			_shot("chief_%s_close" % ids[i])
			cam.current = false
			sc.cam.make_current()
		if k == 64:
			_shot("chief_%s_battle" % ids[i])
			i += 1
			if i >= ids.size():
				print("ART39 DONE")
				quit()
				return true
			_start()
			t0 = f
		return false
	if k > 20 and champ != null and is_instance_valid(champ):
		var p2 := champ.global_position
		var fwd := Vector3(0, 0, -1)
		var mid := p2 + fwd * (2.2 if champ.ranged else 1.0)
		cam.look_at_from_position(mid + Vector3(4.5, 4.2, 4.5), mid + Vector3(0, 0.7, 0))
		if fired < 0:
			for c in sc.get_children():
				if c is SkillFX:
					fired = k
					print("%-10s %-7s fired at frame %d" % [ids[i], champ.skill, k])
					break
	if fired >= 0 and (k == fired + 4 or k == fired + 14):
		_shot("skill_%s_%s" % [ids[i], "a" if k == fired + 4 else "b"])
	if (fired >= 0 and k >= fired + 15) or k > 400:
		if fired < 0:
			print(ids[i], " NO SKILL SEEN")
		i += 1
		if i >= ids.size():
			print("ART39 DONE")
			quit()
			return true
		_start()
		t0 = f
	return false


const SIEGES := ["shrine1", "shrine3", "gate0", "gate3", "pass2_3", "pass1_4", "heart"]
# physics frames each mark gets (60 a second): SagaLook looks at the saga twice a second, so 24 (0.4 s) shot some
# marks before they were built (gate3, a wave ring), which looked like marks that never appear
const SIEGE_WAIT := 48
var _rings := []


func _sieges(sc: Node, k: int) -> bool:
	if k == 20:
		_hide_ui(sc)
		# lairs whose ring reaches up a mountainside: the steepest ground 9-11 m out
		var best := []
		for s in sc.gen.sites:
			if s["kind"] != "lair":
				continue
			var p: Vector2 = s["pos"]
			var h0: float = sc.gen.height_at(p.x, p.y)
			var hi := 0.0
			for a in 16:
				var q: Vector2 = p + Vector2.from_angle(TAU * a / 16.0) * 10.0
				hi = maxf(hi, sc.gen.height_at(q.x, q.y) - h0)
			best.append([hi, s["id"]])
		best.sort_custom(func(x, y): return x[0] > y[0])
		_rings = [best[0][1], best[1][1], best[2][1]]
		print("steep lairs ", best.slice(0, 3))
	var step := (k - 30) / SIEGE_WAIT
	var j := (k - 30) % SIEGE_WAIT
	if k < 30:
		return false
	var n := SIEGES.size() + _rings.size()
	if step >= n:
		print("ART39 DONE")
		quit()
		return true
	if j == 0:
		var s: Dictionary = game.saga
		var id: String
		if step < SIEGES.size():
			id = SIEGES[step]
			game.site_state(id)["held"] = true
			if id.begins_with("pass"):
				sc.gen.set_pass_open(id, true)
			s["siege"] = {"site": id, "r": step % 3, "ends": int(game.clock) + 5 * 3600, "last": false}
		else:
			id = _rings[step - SIEGES.size()]
			s["siege"] = {}
			if (step - SIEGES.size()) % 2 == 0:
				s["wander"] = {"site": id, "until": int(game.clock) + 5 * 3600, "boss": "Ashmaw"}
				s["wave"] = {}
			else:
				s["wander"] = {}
				s["wave"] = {"sector": Saga.sector_of(Saga.map[id]["pos"]), "until": int(game.clock) + 5 * 3600}
		var p2: Vector2 = sc.gen.site(id)["pos"]
		if step < SIEGES.size():   # between the site and its camp, old spot or new
			var sl: Variant = load("res://scripts/fx/saga_look.gd")
			var big := id == "heart" or id.begins_with("gate")
			var rad := 15.0 if big else 11.5
			var o2 := p2.normalized() if p2.length() > 1.0 else Vector2(0, 1)
			var cp: Vector2 = sl.camp_spot(sc.gen, id, rad, sl.trees_of(sc)) if (sl as Script).get_script_method_list().any(func(m): return m["name"] == "camp_spot") else p2 + o2.rotated(0.5) * (rad + 7.0)
			p2 = p2.lerp(cp, 0.45)
		var cam: Node = sc.cam
		var d := 52.0 if step < SIEGES.size() else 42.0
		cam.distance = d
		cam._zoom_target = d
		cam.look_at_point(Vector3(p2.x, 0, p2.y))
		set_meta("id", id)
	elif j == SIEGE_WAIT - 1:
		_shot(("siege_" if step < SIEGES.size() else "ring_") + String(get_meta("id")))
	return false
