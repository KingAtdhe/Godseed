extends SceneTree
## What a picture costs a graphics chip, as far as a computer without one can tell (not shipped). For each view: draws, triangles, how many
## times the average pixel is painted (Godot's overdraw picture, read back), and the milliseconds the software Vulkan needs. Those are not a
## phone's, but shares hold roughly: then each part of the scene is hidden in turn, each expensive habit switched off in turn, and the
## difference printed as a share of the whole.
##   SCENES=battle,city,world LEVEL=high|medium|low PARTS=1 xvfb-run -a godot --path . --resolution 1600x720 -s tests/probes/gpu_cost.gd
const N := 5
var level := "high"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## The render time the driver itself reports (time stamps in the command buffer), the middle one of N frames.
func _ms() -> float:
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await _frames(4)
	var l := []
	for i in N:
		await process_frame
		l.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	l.sort()
	return l[N / 2]


func _layers() -> float:
	var we := current_scene.find_children("*", "WorldEnvironment", true, false)
	var cam := root.get_camera_3d()
	var plain := Environment.new()
	plain.background_mode = Environment.BG_COLOR
	plain.background_color = Color.BLACK
	var old: Environment = cam.environment
	cam.environment = plain
	root.debug_draw = Viewport.DEBUG_DRAW_OVERDRAW
	var hid := []
	for c in root.find_children("*", "CanvasLayer", true, false):
		if c.visible:
			c.visible = false
			hid.append(c)
	await _frames(4)
	var img := root.get_texture().get_image()
	var s := 0.0
	for y in 144:
		for x in 320:
			s += img.get_pixel(x * img.get_width() / 320, y * img.get_height() / 144).srgb_to_linear().r
	root.debug_draw = Viewport.DEBUG_DRAW_DISABLED
	cam.environment = old
	for c in hid:
		c.visible = true
	await _frames(2)
	return s / (320.0 * 144.0) / 0.049      # one layer, measured on the battle's bare ground, which fills the picture (nothing hides anything here: an upper bound)


func _kind(n: Node) -> String:
	if n is GPUParticles3D or n is CPUParticles3D:
		return "particles"
	var m: Material = n.material_override
	if m == null and n is MeshInstance3D and n.mesh and n.mesh.get_surface_count() > 0:
		m = n.get_active_material(0)
	if m is ShaderMaterial and m.shader:
		var p: String = m.shader.resource_path.get_file().get_basename()
		return p if p != "" else ("ground" if "tex_a" in m.shader.code and "plan" in m.shader.code else "unit")
	return "standard"


func _view(tag: String) -> void:
	if OS.get_environment("VIEWS") != "" and not tag in OS.get_environment("VIEWS").split(","):
		return
	await _frames(8)
	var rs := RenderingServer
	var draws := rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris := rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	paused = true
	var lay := await _layers()
	var all := await _ms()
	print("%-16s %-6s draws %4d  tris %7d  layers %.2f  %6.0f ms  tex %4.0f MB buf %3.0f MB" % [tag, level, draws, tris, lay, all, rs.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0])
	if OS.get_environment("PARTS") != "":
		var by := {}
		for n in current_scene.find_children("*", "GeometryInstance3D", true, false):
			if n.is_visible_in_tree():
				var k := _kind(n)
				if not by.has(k):
					by[k] = []
				by[k].append(n)
		var out := []
		for k in by:
			for n in by[k]:
				n.visible = false
			await _frames(2)
			var ms := await _ms()
			for n in by[k]:
				n.visible = true
			out.append([all - ms, "   %-16s x%4d  %5.1f%% of the time" % [k, by[k].size(), 100.0 * (all - ms) / all]])
		out.sort_custom(func(a, b): return a[0] > b[0])
		for o in out:
			print(o[1])
		var we: Array = current_scene.find_children("*", "WorldEnvironment", true, false)
		var env: Environment = we[0].environment if not we.is_empty() else null
		var sun: DirectionalLight3D = current_scene.find_children("*", "DirectionalLight3D", true, false)[0]
		for t in [["MSAA 4x -> 2x", func(): root.msaa_3d = Viewport.MSAA_2X, func(): root.msaa_3d = Viewport.MSAA_4X], ["3D at 77%", func(): root.scaling_3d_scale = 0.77, func(): root.scaling_3d_scale = 1.0],
				["no live shadows", func(): sun.shadow_enabled = false, func(): sun.shadow_enabled = true], ["shadow map 2048", func(): RenderingServer.directional_shadow_atlas_set_size(2048, true), func(): RenderingServer.directional_shadow_atlas_set_size(4096, true)],
				["no glow", func(): if env: env.glow_enabled = false, func(): if env: env.glow_enabled = level != "low"]]:
			t[1].call()
			await _frames(3)
			var ms := await _ms()
			t[2].call()
			await _frames(3)
			print("   %-16s        %5.1f%% of the time" % [t[0], 100.0 * (all - ms) / all])
	paused = false


func _look(p: Vector3, d: float) -> void:
	var cam: Node = current_scene.cam
	cam.distance = d
	cam._zoom_target = d
	cam.look_at_point(p)


func _run() -> void:
	await _frames(2)
	level = OS.get_environment("LEVEL") if OS.get_environment("LEVEL") != "" else "high"
	GameSettings.auto = false
	GameSettings.trim = 0
	GameSettings.set_level(["low", "medium", "high"].find(level))
	GameSettings.apply()
	var game := root.get_node("Game")
	seed(3)
	game._reset()
	game.tut = -1
	game.faith_total = 130000
	for id in Buildings.DEFS:
		game.buildings[id] = 16
	var want := (OS.get_environment("SCENES") if OS.get_environment("SCENES") != "" else "battle,city,world").split(",")
	if "battle" in want:
		change_scene_to_file("res://scenes/game/Battlefield.tscn")
		await _frames(30)
		await _view("battle start")
		_look(Vector3(0, 0, 2), 11.0)
		await _view("battle close")
	if "city" in want:
		var t0 := Time.get_ticks_msec()
		change_scene_to_file("res://scenes/city/City.tscn")
		await _frames(12)
		_look(Vector3(0, 0, 8), 110.0)
		await _view("city far")
		_look(Vector3(0, 0, 16), 34.0)
		await _view("city near")
	if "world" in want:
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		await _frames(12)
		var h: Vector2 = current_scene.gen.site("home")["pos"]
		_look(Vector3(h.x, 0, h.y - 14), 80.0)
		await _view("map home")
		_look(Vector3(0, 0, 10), 330.0)
		await _view("map whole")
	quit()
