extends SceneTree
## perf_probe's "battle start" alone (not shipped; perf_probe takes ten minutes on software Vulkan): the sandbox battle at the
## play view: draws, triangles, texture memory. QUALITY=low. xvfb-run -a godot --path . --resolution 1600x900 -s tests/probes/perf_battle.gd
var f := 0


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		if OS.get_environment("QUALITY") == "low":
			GameSettings.quality = "low"
			GameSettings.apply()
		change_scene_to_file("res://scenes/game/Battlefield.tscn")
	if f == 40:
		var rs := RenderingServer
		print("battle %s  draws %d  tris %d  tex %.0f MB" % [GameSettings.quality, rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), rs.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
	return f > 41
