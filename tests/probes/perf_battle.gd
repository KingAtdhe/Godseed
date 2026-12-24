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
		if OS.get_environment("CENSUS") != "":
			_census()
	return f > 41


## Every texture the scene's materials hold, the largest first; the rest of the figure above is render targets and shadow maps.
func _census() -> void:
	var seen := {}
	var mats := {}
	for n in current_scene.find_children("*", "", true, false):
		if n is MeshInstance3D and n.mesh:
			for i in n.mesh.get_surface_count():
				mats[n.get_active_material(i)] = true
		elif n is GeometryInstance3D:
			mats[n.material_override] = true
			if n is GPUParticles3D and n.draw_pass_1:
				mats[n.draw_pass_1.surface_get_material(0)] = true
	for m in mats:
		if m is ShaderMaterial and m.shader:
			for u in RenderingServer.get_shader_parameter_list(m.shader.get_rid()):
				_tex(m.get_shader_parameter(u["name"]), seen)
		elif m is BaseMaterial3D:
			for k in BaseMaterial3D.TEXTURE_MAX:
				_tex(m.get_texture(k), seen)
	var list := seen.values()
	list.sort_custom(func(a, b): return a[0] > b[0])
	var sum := 0.0
	for x in list:
		sum += x[0]
	print("textures of the scene: %d, %.0f MB here, %.0f MB on a phone (this computer unpacks ASTC); so in all %.0f MB there" % [list.size(), sum, _phone,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0 - sum + _phone])
	for x in list.slice(0, int(OS.get_environment("CENSUS"))):
		print("   %6.2f MB  %s" % x)


var _phone := 0.0


func _tex(t: Variant, seen: Dictionary) -> void:
	if not t is Texture or seen.has(t):
		return
	var b := 0.0
	var size := ""
	if t is Texture2D and not t is GradientTexture1D and not t is CurveTexture:
		var i := (t as Texture2D).get_image()
		if i and i.get_width() > 0:
			b = i.get_data().size()
			size = "%dx%d f%d" % [i.get_width(), i.get_height(), i.get_format()]
	elif t is TextureLayered:
		for l in t.get_layers():
			b += t.get_layer_data(l).get_data().size()
		size = "%dx%dx%d f%d" % [t.get_width(), t.get_height(), t.get_layers(), t.get_format()]
	# a texture's file holds just what the phone's chip gets (ASTC, ETC2, EAC), unless it is a lossless one
	var own := b
	var path := String(t.load_path) if t is CompressedTexture2D or t is CompressedTexture2DArray else ""
	if path.ends_with(".s3tc.ctex") or path.ends_with(".s3tc.ctexarray"):
		var f := FileAccess.open(path, FileAccess.READ)
		if f:
			own = minf(b, f.get_length())
	_phone += own / 1048576.0
	seen[t] = [b / 1048576.0, size + "  " + t.resource_path.get_file()]
