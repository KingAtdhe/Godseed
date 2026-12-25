extends SceneTree
## Art direction mockups (not shipped, changes nothing in the game): opens the city and restyles it at runtime to
## the "GODSEED — Art direction" doc: yards instead of round pads, curving paths, cottages and trees in the
## streets, crates and fences, warm rim light, the Seed's divine light, and two stage moods (Seed, Ascendant).
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/artdir_mock.gd
var f := 0
var out := OS.get_environment("SHOT_DIR")
var game: Node
var c: Node
var started := false
var styled := false
var omni: OmniLight3D
var sun: DirectionalLight3D
var env: Environment


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n)


func _physics_process(_d: float) -> bool:
	f += 1
	if not started:
		started = true
		game = root.get_node_or_null("Game")
		game._reset()
		for id in ["farm", "lumbercamp", "temple", "barracks", "archeryrange", "warcamp", "walls"]:
			game.buildings[id] = 4
		for id in ["academy", "quarry", "stables", "hospital"]:
			game.buildings[id] = 2
		change_scene_to_file("res://scenes/city/City.tscn")
		return false
	c = current_scene
	if c == null or c.name != "City":
		return false
	if not styled:
		styled = true
		_restyle()
		_mood("seed")
		f = 0
		return false
	match f:
		40:
			_shot("mock_city_seed_stage")
			_mood("ascendant")
		70:
			_shot("mock_city_ascendant")
			c.cam.distance = 30.0
			c.cam._zoom_target = 30.0
			c.cam.look_at_point(Vector3(14, 0, 14))
		100:
			_shot("mock_city_closeup")
			return true
	return false


func _mood(stage: String) -> void:
	if stage == "seed":
		sun.light_color = Color(0.96, 0.93, 0.92)
		sun.light_energy = 1.1
		env.adjustment_saturation = 0.84
		env.adjustment_brightness = 0.95
		env.ambient_light_color = Color(0.62, 0.66, 0.78)
		omni.light_energy = 2.0
	else:
		sun.light_color = Color(1.0, 0.86, 0.68)
		sun.light_energy = 1.35
		env.adjustment_saturation = 1.0
		env.adjustment_brightness = 1.04
		env.ambient_light_color = Color(0.8, 0.72, 0.7)
		omni.light_energy = 6.0


func _restyle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	sun = c.find_children("*", "DirectionalLight3D", true, false)[0]
	env = (c.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.8, 0.88)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.0
	# the round ring roads and straight spokes go; the central plaza stays
	var first_ring := true
	for n in c.get_children():
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh is ArrayMesh:
				if first_ring:
					first_ring = false
				else:
					mi.visible = false
			elif mi.mesh is BoxMesh:
				mi.visible = false
	var plaza := Vector3.ZERO
	var dirt := GroundMat.make("plot")
	var wood = _mp().tmat("T_WoodPlanks", 1.0, Color(0.85, 0.75, 0.65))
	var hay = _mp().tmat("T_Steppe", 1.0, Color(1.0, 0.9, 0.6))
	var fence_root := Node3D.new()
	c.add_child(fence_root)
	_mp()._begin()
	var yards: Array = []
	for id in c.plots:
		var p: Dictionary = c.plots[id]
		var node: Node3D = p["node"]
		var pos := node.position
		var is_sanctum: bool = id == "sanctum"
		var foot := 20.0 if is_sanctum else 12.0
		yards.append([Vector2(pos.x, pos.z), foot * 0.75])
		# round stone pad -> a packed-earth yard, flush with the ground
		for ch in node.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is CylinderMesh:
				var mi := ch as MeshInstance3D
				if is_sanctum:
					mi.material_override = _mp().tmat("T_Cobblestone", 3.0, Color(0.95, 0.9, 0.82))
				elif game.level(id) > 0:
					mi.visible = false  # the building's own base sits on the grass inside its fence
		# warm rim on the building models, a little warmth in their colour (the colour-match pass, approximated)
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			if m3.mesh == null or m3.mesh is CylinderMesh or m3.mesh is BoxMesh:
				continue
			for s in m3.mesh.get_surface_count():
				var src := m3.get_active_material(s) as StandardMaterial3D
				if src == null:
					continue
				var m := src.duplicate() as StandardMaterial3D
				m.albedo_color = src.albedo_color * Color(1.03, 0.98, 0.93)
				m.rim_enabled = true
				m.rim = 0.35
				m.rim_tint = 0.6
				m3.set_surface_override_material(s, m)
		if is_sanctum:
			continue
		# a low fence round the yard, open toward the Sanctum, and a few props inside
		var r := foot * 0.66
		var face := atan2(-pos.x, -pos.z)
		var posts := 22
		for k in posts:
			var a := TAU * k / posts
			if absf(wrapf(a - (PI * 0.5 - face) , -PI, PI)) < 0.45 and p.get("node") != null:
				pass
			var dir := Vector3(sin(a), 0, cos(a))
			var to_c := (plaza - pos).normalized()
			if dir.dot(to_c) > 0.88:
				continue  # the gate
			var pp := pos + dir * r
			_mp()._box(fence_root, Vector3(0.18, 0.9, 0.18), wood, pp + Vector3(0, 0.45, 0))
			var a2 := TAU * (k + 1) / posts
			var dir2 := Vector3(sin(a2), 0, cos(a2))
			if dir2.dot(to_c) > 0.88:
				continue
			var p2 := pos + dir2 * r
			var mid := (pp + p2) * 0.5
			_mp()._box(fence_root, Vector3(0.08, 0.1, pp.distance_to(p2)), wood, mid + Vector3(0, 0.62, 0),
					atan2(p2.x - pp.x, p2.z - pp.z))
		for k in 3:
			var a := rng.randf() * TAU
			var dir := Vector3(sin(a), 0, cos(a))
			if dir.dot((plaza - pos).normalized()) > 0.5:
				dir = -dir
			var pp := pos + dir * (r - 1.0)
			if rng.randf() < 0.5:
				_mp()._box(fence_root, Vector3(0.8, 0.8, 0.8), wood, pp + Vector3(0, 0.4, 0), rng.randf() * TAU)
				_mp()._box(fence_root, Vector3(0.6, 0.6, 0.6), wood, pp + Vector3(0.5, 1.1, 0.2), rng.randf() * TAU)
			else:
				_mp()._cyl(fence_root, 0.55, 0.55, 0.8, hay, pp + Vector3(0, 0.4, 0), 10, Vector2(PI / 2, 0), rng.randf() * TAU)
		# a curving path from the plaza to the yard gate
		_path(Vector3(pos.x, 0, pos.z).normalized() * 19.0, pos - (pos.normalized()) * r, rng.randf_range(-0.35, 0.35),
				_mp().tmat("T_Cobblestone", 2.5, Color(0.95, 0.86, 0.72)))
	_mp()._finish(fence_root)
	# cottages and trees fill the streets between the yards, keeping the paths and yards clear
	var cottage: PackedScene = _mp().scene("res://art/world/cottage/SM_Cottage.glb")
	var town: PackedScene = _mp().scene("res://art/world/townhouse/SM_Townhouse.glb")
	var oak: PackedScene = _mp().scene("res://art/world/tree_oak/SM_TreeOak.glb")
	var placed: Array = []
	var tries := 0
	while placed.size() < 62 and tries < 4000:
		tries += 1
		var a := rng.randf() * TAU
		var rr := rng.randf_range(22.0, 61.0)
		var q := Vector2(cos(a), sin(a)) * rr
		var ok := true
		for y in yards:
			if q.distance_to(y[0]) < float(y[1]) + 2.5:
				ok = false
				break
		for o in placed:
			if q.distance_to(o) < 4.2:
				ok = false
				break
		if not ok:
			continue
		placed.append(q)
		var house := placed.size() <= 30
		var n: Node3D = (cottage if rng.randf() < 0.6 else town).instantiate() if house else oak.instantiate()
		n.position = Vector3(q.x, 0, q.y)
		n.rotation.y = atan2(-q.x, -q.y) + rng.randf_range(-0.3, 0.3) if house else rng.randf() * TAU
		n.scale = Vector3.ONE * (rng.randf_range(2.3, 2.8) if house else rng.randf_range(2.2, 3.2))
		c.add_child(n)
	# the Seed's divine light over the Sanctum
	omni = OmniLight3D.new()
	omni.light_color = Color(1.0, 0.6, 0.25)
	omni.omni_range = 48.0
	omni.omni_attenuation = 1.4
	omni.position = Vector3(0, 14.0, 9.0)
	omni.shadow_enabled = false
	c.add_child(omni)
	var seed = _mp()._seed(c, 3.2, Vector3(0, 0.3, 13.0))
	seed.rotation.y = PI
	# chimney smoke over a few houses
	for k in mini(6, placed.size()):
		var q: Vector2 = placed[k * 4 % placed.size()]
		_smoke(Vector3(q.x, 5.5, q.y))


func _path(a: Vector3, b: Vector3, bend: float, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := (b - a).cross(Vector3.UP).normalized()
	var ctrl := (a + b) * 0.5 + side * bend * a.distance_to(b)
	var seg := 24
	var pts: Array = []
	for i in seg + 1:
		var t := float(i) / seg
		pts.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	for i in seg:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var sd := (p1 - p0).cross(Vector3.UP).normalized()
		var w0 := 1.15 + 0.15 * sin(i * 1.7)
		var w1 := 1.15 + 0.15 * sin((i + 1) * 1.7)
		var q := [p0 - sd * w0, p0 + sd * w0, p1 + sd * w1, p1 - sd * w1]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.add_vertex((q[k] as Vector3) + Vector3(0, 0.035, 0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	c.add_child(mi)


func _smoke(at: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.amount = 14
	p.lifetime = 4.0
	p.preprocess = 4.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.2, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0.25, 0.1, 0)
	pm.scale_min = 0.8
	pm.scale_max = 1.4
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 2.2))
	var ct := CurveTexture.new()
	ct.curve = sc
	pm.scale_curve = ct
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(0.75, 0.72, 0.7, 0.0), Color(0.75, 0.72, 0.7, 0.45), Color(0.8, 0.78, 0.76, 0.0)])
	gr.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 1.2)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var rg := GradientTexture2D.new()
	var g2 := Gradient.new()
	g2.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	rg.gradient = g2
	rg.fill = GradientTexture2D.FILL_RADIAL
	rg.fill_from = Vector2(0.5, 0.5)
	rg.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = rg
	q.material = m
	p.draw_pass_1 = q
	p.position = at
	c.add_child(p)


## (by its path: a probe is compiled before the autoloads that MapProps names)
func _mp() -> Variant:
	return load("res://scripts/world/map_props.gd")
