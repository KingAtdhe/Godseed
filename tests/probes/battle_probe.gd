extends SceneTree
## Headless gameplay probe (not shipped). Plays Battlefield.tscn with scripted touch input and logs what happens.
## godot --headless --path . --fixed-fps 60 -s tests/probes/battle_probe.gd   (PROBE_SCEN=defend: hold and use Fire Burst)


var bf: Node
var frame := 0
var log_every := 120
var last_pos := {}
var stuck := {}
var dmg_by := {}
var deaths: Array[String] = []
var flame_states: Array[String] = []
var casts := 0
var projectiles_seen := 0


var _opened := false


func _init() -> void:
	pass  # opened on the first frame: autoloads (Game) are registered after _init


## Injected events are in window space; the headless window is tiny, so map viewport -> window.
func _win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func _touch(p: Vector2, pressed: bool, idx: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = _win(p)
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag(p: Vector2, rel: Vector2, idx: int = 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = _win(p)
	e.relative = root.get_final_transform().basis_xform(rel)
	Input.parse_input_event(e)


func _tap(p: Vector2) -> void:
	_touch(p, true)
	_touch(p, false)


func _units(team: int) -> Array:
	var out := []
	for n in root.get_tree().get_nodes_in_group("units"):
		if n.team == team and n.alive:
			out.append(n)
	return out


func _screen(u: Node3D) -> Vector2:
	return bf.cam.unproject_position(u.global_position + Vector3.UP * 1.0)


func _physics_process(_delta: float) -> bool:
	if not _opened:
		_opened = true
		change_scene_to_file("res://scenes/game/Battlefield.tscn")
		return false
	frame += 1
	if bf == null:
		bf = current_scene
		if bf == null:
			return false
		for n in root.get_tree().get_nodes_in_group("units"):
			n.damaged.connect(func(u, a): dmg_by[u.display_name + "#" + str(u.team)] = dmg_by.get(u.display_name + "#" + str(u.team), 0.0) + a)
			n.died.connect(func(u): deaths.append("%.1fs %s(team %d)" % [frame / 60.0, u.display_name, u.team]))
		print("units spawned: ", root.get_tree().get_nodes_in_group("units").size(), "  viewport ", root.get_visible_rect().size)
	var t := frame / 60.0
	var defend := OS.get_environment("PROBE_SCEN") == "defend"

	# --- scripted input through the real touch path ---
	if frame == 30:
		var hero: Node3D = bf.hero
		print("tap hero at ", _screen(hero))
		_tap(_screen(hero))
	if frame == 40:
		print("selection after tap: ", bf.selection.map(func(u): return u.display_name))
		_tap(_screen(bf.hero))  # second tap = all of that type
	if frame == 50:
		print("selection after 2nd tap: ", bf.selection.size())
		# drag pan: 200 px right
		var a := Vector2(900, 500)
		_touch(a, true)
		for i in 10:
			_drag(a + Vector2(20 * (i + 1), 0), Vector2(20, 0))
		_touch(a + Vector2(200, 0), false)
	if frame == 60:
		print("camera focus after pan: ", bf.cam.focus, "  selection still ", bf.selection.size())
		bf.cam.look_at_point(Vector3(0, 0, 0))
		bf._select_all()
		print("select all: ", bf.selection.size())
	if frame == 70:
		# tap the ground in front of the enemy line: formation move
		var p: Vector2 = bf.cam.unproject_position(Vector3(0, 0, 2 if defend else -4))
		_tap(p)
		var pts := []
		for u in bf.selection:
			pts.append("%s->(%.1f,%.1f)" % [u.display_name, u.move_point.x, u.move_point.z])
		print("move orders: ", pts)
	if defend and frame > 70 and frame % 30 == 0 and is_instance_valid(bf.hero) and bf.hero.alive:
		var near := 0
		for e in _units(1):
			if bf.hero.edge_distance(e) < 4.0:
				near += 1
		if near >= 2 and bf.hero.call("cast_fire"):
			casts += 1
			print("t=%.1f Fire Burst on %d enemies" % [t, near])
	if not defend and frame == 60 * 14:
		print("cast fire burst: ", bf.hero.call("cast_fire"), "  hero state ", bf.hero.state, " drawn ", bf.hero.drawn)
		casts += 1
	if not defend and frame == 60 * 16:
		# tap the enemy seed with all selected: attack order
		bf._select_all()
		var es: Node3D = bf.enemy_seed
		bf.cam.look_at_point(es.global_position)
	if not defend and frame == 60 * 16 + 2:
		_tap(_screen(bf.enemy_seed))
		var tgt := 0
		for u in bf.selection:
			if u.target == bf.enemy_seed:
				tgt += 1
		print("units ordered onto the enemy seed: ", tgt, "/", bf.selection.size())

	# --- monitoring ---
	for n in root.get_tree().get_nodes_in_group("units"):
		if n.is_structure:
			continue
		var key: String = "%s#%d@%d" % [n.display_name, n.team, n.get_instance_id() % 1000]
		var p: Vector3 = n.global_position
		if n.is_moving_state():
			var lp: Vector3 = last_pos.get(key, p)
			if lp.distance_to(p) < 0.0005:
				stuck[key] = stuck.get(key, 0) + 1
		last_pos[key] = p
		if n.display_name == "Flameborn":
			var s: String = n.state
			if flame_states.is_empty() or flame_states[-1].split(" ")[1] != s:
				flame_states.append("%.1f %s" % [t, s])
	for n in bf.get_children():
		if n is Projectile:
			projectiles_seen += 1

	if frame % log_every == 0:
		var line := "t=%5.1f  blue %d  red %d" % [t, _units(0).size(), _units(1).size()]
		var hero = bf.hero
		if is_instance_valid(hero):
			line += "  hero %s hp %.0f drawn %s at (%.1f, %.1f)" % [hero.state, hero.hp, hero.drawn, hero.global_position.x, hero.global_position.z]
		line += "  over=%s %s" % [bf.over, bf._banner.text if bf.over else ""]
		print(line)
	if bf.over and not get_meta("printed_end", false):
		set_meta("printed_end", true)
		print("GAME OVER at %.1fs: %s" % [t, bf._banner.text])
	if frame >= 60 * 150 or (bf.over and frame > get_meta("end_frame", 1e9)):
		_report()
		return true
	if bf.over and not has_meta("end_frame"):
		set_meta("end_frame", frame + 120)
	return false


func _report() -> void:
	print("\n=== deaths ===")
	for d in deaths:
		print("  ", d)
	print("=== damage taken ===")
	for k in dmg_by:
		print("  %s %.0f" % [k, dmg_by[k]])
	print("=== frames in a move state without moving (>30 = suspicious) ===")
	for k in stuck:
		if stuck[k] > 30:
			print("  ", k, " ", stuck[k])
	print("=== Flameborn states ===")
	print("  ", " | ".join(flame_states))
	print("projectile-frames seen: ", projectiles_seen)
