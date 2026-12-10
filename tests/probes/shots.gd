extends SceneTree
## Renders screenshots of the battle (and showcase close-ups) at set times. Needs a display (xvfb-run) and a GPU or
## Mesa lavapipe: SHOT_DIR=out [SHOT_MODE=showcase] xvfb-run godot --path . --resolution 1280x720 --fixed-fps 60 -s tests/probes/shots.gd
var bf
var f := 0
var out := OS.get_environment("SHOT_DIR")
var mode := OS.get_environment("SHOT_MODE")
var _opened := false


func _init() -> void:
	pass  # opened on the first frame: autoloads (Game) are registered after _init
func _shot(n: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(out + "/" + n + ".png")
	print("shot ", n, " ", img.get_size())
func _physics_process(_d: float) -> bool:
	if not _opened:
		_opened = true
		change_scene_to_file("res://scenes/test/UnitShowcase.tscn" if mode == "showcase" else "res://scenes/game/Battlefield.tscn")
		return false
	f += 1
	if bf == null:
		bf = current_scene
		return false
	if mode == "showcase":
		if f == 5:
			bf.cam_dist = 7.0
		if f == 6:
			# frame Flameborn (last) and the Sapling
			bf.cam.position.x = 9.0
			bf._place_camera()
		if f == 8:
			var tgt := Vector3(9, 1.3, 0)
			bf.cam.position = tgt + Vector3(0, 1.2, -6.5)
			bf.cam.look_at(tgt)
		if f == 90: _shot("showcase_flameborn_sapling")
		if f == 100:
			var tgt := Vector3(12, 1.9, 0)
			bf.cam.position = tgt + Vector3(-0.8, 0.5, -2.6)
			bf.cam.look_at(tgt)
		if f == 140: _shot("showcase_crown_close")
		if f == 150:
			var tgt := Vector3(8, 1.0, 0)
			bf.cam.position = tgt + Vector3(0.5, 0.6, -3.2)
			bf.cam.look_at(tgt)
		if f == 190: _shot("showcase_sapling_close")
		if f == 200:
			var tgt := Vector3(4, 0.7, 0)
			bf.cam.position = tgt + Vector3(0.4, 1.4, -3.4)
			bf.cam.look_at(tgt)
		if f == 240: _shot("showcase_seed_altar")
		if f == 250:
			var tgt := Vector3(12, 0.5, 0)
			bf.cam.position = tgt + Vector3(0, 6.5, -7.5)
			bf.cam.look_at(tgt)
			ImpactFX.spawn(bf, Vector3(12, 0.2, 0), "fire", 4.5)
		if f == 264: _shot("fx_fire_burst")
		if f == 290: _shot("fx_fire_burst_late")
		if f == 300:
			var tgt := Vector3(0, 1.0, 0)
			bf.cam.position = tgt + Vector3(0, 1.5, -4.5)
			bf.cam.look_at(tgt)
			ImpactFX.spawn(bf, Vector3(-0.3, 1.1, -0.4), "hit")
			ImpactFX.spawn(bf, Vector3(1.2, 0.2, -0.3), "dust", 1.0)
			ImpactFX.spawn(bf, Vector3(-1.4, 0.3, -0.3), "stone")
		if f == 308: _shot("fx_hit_dust_stone")
		return f > 310
	if f == 60: _shot("b01_start")
	if f == 70:
		bf._select_all()
	if f == 75:
		bf._formation_move(Vector3(0, 0, 1))
		bf._marker(Vector3(0, 0, 1), Color(0.45, 1.0, 0.45), 1.0)
	if f == 80: _shot("b02_selected_move")
	if f == 90:
		bf.enemy_attack_at = 0.0
		for n in get_nodes_in_group_safe():
			if n.team == 1 and not n.is_structure:
				n.global_position.z += 10.0
		bf.cam.distance = 16.0
		bf.cam._zoom_target = 16.0
	if f > 90 and is_instance_valid(bf.hero):
		bf.cam.look_at_point(bf.cam.focus.lerp(bf.hero.global_position, 0.05))
	if f > 90 and f % 20 == 0 and is_instance_valid(bf.hero) and bf.hero.alive and not has_meta("cast_f"):
		var near := 0
		for n in get_nodes_in_group_safe():
			if n.team == 1 and bf.hero.edge_distance(n) < 4.0: near += 1
		if near >= 2 and bf.hero.call("cast_fire"):
			set_meta("cast_f", f)
	for c in bf.get_children():
		if c is ImpactFX and c.kind == "fire" and not has_meta("fire_f"):
			set_meta("fire_f", f)
	if has_meta("fire_f") and f == int(get_meta("fire_f")) + 14: _shot("b04_fire_burst")
	if has_meta("fire_f") and f == int(get_meta("fire_f")) + 30: _shot("b04b_fire_burst_late")
	if f == 90 + 60 * 6: _shot("b03_melee")
	if f == 90 + 60 * 14: _shot("b05_melee_later")
	if f >= 90 + 60 * 15 and not has_meta("fire_f"): return true
	if has_meta("fire_f") and f > int(get_meta("fire_f")) + 31 and f > 90 + 60 * 14: return true
	return f > 60 * 120 or (has_meta("end") and f > int(get_meta("end")) + 70)
func get_nodes_in_group_safe() -> Array:
	return root.get_tree().get_nodes_in_group("units")
