extends SceneTree
## Draw census (not shipped): every building at level 25, then counts what the city draws, grouped by mesh.
## timeout 600 xvfb-run -a godot --path . --resolution 1600x900 -s tests/probes/draw_census.gd
var f := 0
var game: Node
var counts := {}
var surf := {}
var shadow := 0


func _walk(n: Node) -> void:
	if n is MeshInstance3D and n.visible and n.mesh:
		var key := String(n.mesh.resource_path)
		if key == "" or key.contains("::"):
			key = n.mesh.get_class() + ":" + String(n.name).rstrip("0123456789") + " in " + String(n.get_parent().name).rstrip("0123456789") + (" SH" if n.cast_shadow else "") + " " + (n.get_active_material(0).get_class() + ("/" + n.get_active_material(0).shader.resource_path.get_file() if n.get_active_material(0) is ShaderMaterial else "") if n.get_active_material(0) else "nomat")
		counts[key] = counts.get(key, 0) + 1
		surf[key] = surf.get(key, 0) + n.mesh.get_surface_count()
		if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadow += n.mesh.get_surface_count()
	elif n is MultiMeshInstance3D:
		counts["MULTI:" + String(n.name)] = counts.get("MULTI:" + String(n.name), 0) + 1
		surf["MULTI:" + String(n.name)] = surf.get("MULTI:" + String(n.name), 0) + 1
	elif n is GPUParticles3D or n is CPUParticles3D:
		counts["PARTICLES:" + String(n.name).rstrip("0123456789")] = counts.get("PARTICLES:" + String(n.name).rstrip("0123456789"), 0) + 1
	for ch in n.get_children():
		_walk(ch)


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		game = root.get_node("Game")
		game._reset()
		for id in Buildings.DEFS:
			game.buildings[id] = 25
		change_scene_to_file("res://scenes/city/City.tscn")
	elif f == 60:
		var c := current_scene
		c.cam.distance = 120.0; c.cam._zoom_target = 120.0; c.cam.look_at_point(Vector3(0, 0, 8))
	elif f == 90:
		_walk(current_scene)
		var keys := surf.keys()
		keys.sort_custom(func(a, b): return surf[a] > surf[b])
		var tot := 0
		for k in surf: tot += surf[k]
		print("TOTAL surfaces ", tot, " shadow-casting surfaces ", shadow)
		for k in keys.slice(0, 40):
			print("  ", surf[k], "\t", counts[k], "\t", k)
		for k in counts:
			if k.begins_with("PARTICLES"):
				print("  ", counts[k], "\t", k)
		var rs := RenderingServer
		print("COST draws=", rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" objects=", rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
		return true
	return false
