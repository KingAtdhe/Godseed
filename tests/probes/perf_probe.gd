extends SceneTree
## Rendering cost per view: draw calls, objects, primitives (triangles) and video memory, for the world map
## (whole island, home, Godwell), the battle sandbox and the city. Needs Vulkan (xvfb-run + lavapipe works; numbers are
## the GPU workload, not phone frame times). The distance goes in before the point: until 24 Dec 2026 each view was
## measured from the distance of the one before ("home" from 330 m). SKIP=battle leaves the battle out.
var f := 0
var w: Node
var stage := 0
func _info(tag: String) -> void:
	var rs := RenderingServer
	print("%-14s draws %5d  objects %5d  tris %8d  vram %6.0f MB (tex %5.0f MB, buf %4.0f MB)" % [tag,
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0])
func _process(_d):
	f += 1
	if f == 2:
		if OS.get_environment("SAGA") != "":   # SAGA=1: day 47 with the war, a siege, a caravan, a wanderer and a wave
			var g := root.get_node("Game")
			g._reset()
			g.tut = -1
			g.day = 47
			g.playing = true
			g.faith_total = UnitDefs.STAGE_FAITH[4] + 10
			g.site_state("gate0")["held"] = true
			Saga.patch_map(WorldGen.island().sites, g.age)
			Saga.tick(g, Saga.TICK)
			var now := int(g.clock)
			g.saga["siege"] = {"site": "gate0", "r": 0, "ends": now + 5 * 3600, "last": false}
			g.saga["caravan"] = {"site": "heart_node2", "until": now + 5 * 3600, "raid": true, "who": "The Thornbound"}
			g.saga["wander"] = {"site": "heart_lair1", "until": now + 5 * 3600, "boss": "Ashmaw"}
			g.saga["wave"] = {"sector": 2, "until": now + 5 * 3600}
			for ph in ["awakening", "shrinewars", "tide", "ascension"]:
				g.story_seen.append("1:" + ph)
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
	if f < 10:
		return false
	w = current_scene
	match f:
		15:
			var hide := OS.get_environment("HIDE")
			for c in w.get_children():
				if hide == "forest" and c.name == "Forest":
					c.visible = false
				if hide == "multimesh" and c is Node3D and c.find_children("*", "MultiMeshInstance3D", true, false).size() > 0:
					c.visible = false
				if hide == "terrain" and c is MeshInstance3D:
					c.visible = false
				if hide == "sites" and c is Node3D and not (c is MeshInstance3D) and c.name != "Forest" and not (c is Camera3D) and not (c is DirectionalLight3D):
					c.visible = false
		20:
			w.cam.distance = 330.0; w.cam._zoom_target = 330.0; w.cam.look_at_point(Vector3(0, 0, 10))
		40: _info("world whole")
		45:
			var h: Vector2 = w.gen.site("home")["pos"]
			w.cam.distance = 80.0; w.cam._zoom_target = 80.0; w.cam.look_at_point(Vector3(h.x, 0, h.y - 14))
		65: _info("world home")
		70:
			w.cam.distance = 62.0; w.cam._zoom_target = 62.0; w.cam.look_at_point(Vector3.ZERO)
		90: _info("world godwell")
		95:
			if OS.get_environment("SKIP") == "battle":
				f = 604
			else:
				change_scene_to_file("res://scenes/game/Battlefield.tscn")
		160: _info("battle start")
		161: current_scene.enemy_attack_at = 0.0
		600: _info("battle fight")
		605: change_scene_to_file("res://scenes/city/City.tscn")
		660: _info("city overview")
		661:
			current_scene.cam.distance = 40.0; current_scene.cam._zoom_target = 40.0
			current_scene.cam.look_at_point(Vector3(0, 0, 16))
		700: _info("city close")
		701: return true
	return false
