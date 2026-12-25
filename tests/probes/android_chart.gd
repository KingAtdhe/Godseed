extends Node
## What the renderer makes of known colours (not shipped; the emulator run's APK carries it, tools/android_run.sh opens it).
## Each patch is a 32x32 picture of its own, read back and printed: "CHART <name> r g b". Run it on two machines and compare the
## lines: the first group that differs is the cause. Here: xvfb-run -a godot --path . res://tests/probes/AndroidChart.tscn
##   tex_*   the same picture stored in several formats, read as colour (srgb) and as plain numbers (raw)
##   art_*   the game's own ground and building tiles, the same two ways
##   lit_*   grey surfaces under the sun alone, the sky alone (from above, from the side), both, and a glossy one
##   col_*   a colour written in a shader, one set from a script, a vertex colour
##   grade_* a grey of 25, 50, 75 % through Look.grade
const DIR := "res://tests/chart/"     # (the workflow copies script, scene and pictures into res://emu/: tests/ is not exported)
const SRC := [94, 140, 58]      # the picture: one even green, grass in sunlight
var out: PackedStringArray


## Called on the computer that builds the APK (android_run_files.gd): the picture in every format, phones cannot pack.
static func make() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color8(SRC[0], SRC[1], SRC[2]))
	img.generate_mipmaps()
	for n in ["rgb8", "etc2", "astc4", "astc8", "s3tc"]:
		var c := img.duplicate() as Image
		match n:
			"etc2": c.compress(Image.COMPRESS_ETC2)
			"astc4": c.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC, Image.ASTC_FORMAT_4x4)
			"astc8": c.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC, Image.ASTC_FORMAT_8x8)
			"s3tc": c.compress(Image.COMPRESS_S3TC)
		ResourceSaver.save(ImageTexture.create_from_image(c), DIR + n + ".res")


func _ready() -> void:
	await get_tree().process_frame
	var dir: String = "res://emu/chart/" if (get_script() as Script).resource_path.begins_with("res://emu/") else DIR
	print("CHART device ", RenderingServer.get_video_adapter_name(), ", api ", RenderingServer.get_video_adapter_api_version(),
			", quality ", GameSettings.level(), ", scale ", get_tree().root.scaling_3d_scale)
	for k in ["reflections/sky_reflections/texture_array_reflections", "reflections/sky_reflections/ggx_samples", "reflections/sky_reflections/roughness_layers",
			"shading/overrides/force_lambert_over_burley", "shading/overrides/force_vertex_shading", "reflections/specular_occlusion/enabled"]:
		print("CHART setting ", k, " = ", ProjectSettings.get_setting_with_override("rendering/" + k))
	for n in ["rgb8", "etc2", "astc4", "astc8", "s3tc"]:
		var t: Texture2D = load(dir + n + ".res")
		if t == null:
			continue
		await _patch("tex_%s_srgb" % n, _unshaded("texture(t, UV).rgb", "sampler2D t : source_color", t))
		await _patch("tex_%s_raw" % n, _unshaded("texture(t, UV).rgb", "sampler2D t", t))
	for a in [["ground", "res://art/terrain/T_GroundArray_BC.png", 0], ["prop", "res://art/world/nature/T_PropArray.png", 1]]:
		var arr: Resource = load(a[1])
		print("CHART format %s: %d" % [a[0], arr.get_format()])
		var look := "textureLod(t, vec3(UV, %d.0), 8.0).rgb" % a[2]
		await _patch("art_%s_srgb" % a[0], _unshaded(look, "sampler2DArray t : source_color", arr))
		await _patch("art_%s_raw" % a[0], _unshaded(look, "sampler2DArray t", arr))
	await _patch("col_default", _unshaded("c", "vec3 c : source_color = vec3(0.37, 0.55, 0.23)"))
	var m := _unshaded("c", "vec3 c : source_color")
	m.set_shader_parameter("c", Color(0.37, 0.55, 0.23))
	await _patch("col_set", m)
	await _patch("col_vertex", _unshaded("COLOR.rgb", "float unused"))
	var grey := _lit(0.9)
	await _patch("lit_sun", grey, 1.75, 0.0)
	await _patch("lit_sky_above", grey, 0.0, 0.62)
	await _patch("lit_sky_side", grey, 0.0, 0.62, Vector3(90, 0, 0))
	await _patch("lit_both", grey, 1.75, 0.62)
	await _patch("lit_glossy", _lit(0.35), 1.75, 0.62)
	for v in [0.25, 0.5, 0.75]:
		var g := _unshaded("c", "vec3 c : source_color")
		g.set_shader_parameter("c", Color(v, v, v))
		await _patch("grade_%d" % int(v * 100.0), g, 0.0, 0.0, Vector3.ZERO, true)
	print("CHART done")
	if DisplayServer.get_name() != "android" and OS.get_name() != "Android":
		get_tree().quit()


func _unshaded(what: String, uniform_: String, t: Resource = null) -> ShaderMaterial:
	var s := Shader.new()
	s.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled;\nuniform %s;\nvoid fragment() { ALBEDO = %s; }\n" % [uniform_, what]
	var m := ShaderMaterial.new()
	m.shader = s
	if t:
		m.set_shader_parameter("t", t)
	return m


func _lit(rough: float) -> ShaderMaterial:
	var s := Shader.new()
	s.code = "shader_type spatial;\nrender_mode cull_disabled;\nvoid fragment() { ALBEDO = vec3(0.09, 0.22, 0.05); ROUGHNESS = %.2f; SPECULAR = 0.25; }\n" % rough
	var m := ShaderMaterial.new()
	m.shader = s
	return m


## A level floor seen from straight above, or turned.
func _patch(n: String, m: Material, sun := 0.0, sky := 0.0, turn := Vector3.ZERO, grade := false) -> void:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(32, 32)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	if sky > 0.0:
		Look.sky_ambient(e, sky)
	if grade:
		Look.grade(e, 1.10, 1.04, 1.0, 1.2)
	var we := WorldEnvironment.new()
	we.environment = e
	vp.add_child(we)
	if sun > 0.0:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = Vector3(-50, -40, 0)
		l.light_energy = sun
		l.light_color = Color(1.0, 0.90, 0.74)
		l.shadow_enabled = false
		vp.add_child(l)
	var turned := Node3D.new()
	turned.rotation_degrees = turn
	vp.add_child(turned)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0, 1, 2, 0, 2, 3]:
		var c: Vector2 = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][i]
		st.set_color(Color(0.37, 0.55, 0.23))
		st.set_normal(Vector3.UP)
		st.set_uv(c)
		st.add_vertex(Vector3(c.x * 4.0 - 2.0, 0.0, c.y * 4.0 - 2.0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	turned.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.0
	cam.position = Vector3(0, 5, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	turned.add_child(cam)
	add_child(vp)
	e.glow_enabled = false       # (GameSettings switches it on for every environment that enters the tree)
	cam.make_current()
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if OS.get_environment("SHOT_DIR") != "":
		img.save_png(OS.get_environment("SHOT_DIR") + "/chart_%s.png" % n)
	var c := img.get_pixel(16, 16)
	print("CHART %-16s %3d %3d %3d" % [n, c.r8, c.g8, c.b8])
	vp.queue_free()
