extends SceneTree
## Lays every weapon GLB flat with its measured "point" (head / blade tip) toward +X (screen right) and its grip
## marked with a red ball: checks WeaponFit's head / guard detection.
## SHOT_DIR=out xvfb-run godot --path . --resolution 1800x1000 -s tests/probes/weapon_probe.gd
var f := 0
func _initialize() -> void:
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.25, 0.25, 0.28)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.9
	env.environment = e
	w.add_child(env)
	var paths := []
	for d in ["res://art/troops/", "res://art/champions/", "res://art/gods/"]:
		var da := DirAccess.open(d)
		for sub in da.get_directories():
			var kinds := ["shield","sword","spear","axe","axes","bow","quiver","crossbow","halberd","lance","flail","longbow","trident","staff","anchor","lantern","hammer","club","tome","horn","hook","cutlass","sling","mace","daggers","scythe"]
			var last: String = sub.get_slice("_", sub.get_slice_count("_") - 1)
			if last in kinds:
				var dd := DirAccess.open(d + sub)
				for fn in dd.get_files():
					if fn.begins_with("SM_") and fn.ends_with(".glb"):
						paths.append([d + sub + "/" + fn, sub, last])
	var kind_of := {"sword": "blade", "cutlass": "blade", "daggers": "blade", "lance": "lance", "spear": "pole",
			"staff": "pole", "halberd": "pole", "trident": "pole", "scythe": "pole", "axe": "short", "axes": "short",
			"hammer": "short", "club": "short", "mace": "short", "flail": "short", "hook": "short", "anchor": "short",
			"bow": "bow", "longbow": "bow", "crossbow": "crossbow", "shield": "shield", "lantern": "held", "tome": "held",
			"horn": "held", "sling": "held", "quiver": "quiver"}
	WeaponFit.axis_r = Vector3(1, 0, 0)
	WeaponFit.axis_l = Vector3(1, 0, 0)
	WeaponFit.flat_r = Vector3(0, 1, 0)
	WeaponFit.flat_l = Vector3(0, 1, 0)
	WeaponFit.grip_offset = Vector3.ZERO
	var cols := 6
	for i in paths.size():
		var p: Array = paths[i]
		var wn: Node3D = load(p[0]).instantiate()
		var info := WeaponFit.measure(wn)
		var kind: String = kind_of[p[2]]
		var tf := WeaponFit.grip_transform(info, kind, 1.0, 1.0)
		# grip_transform maps point -> axis_r (= +X here) and puts the grip at grip_offset (0 here)
		var holder := Node3D.new()
		holder.position = Vector3((i % cols) * 3.2 - 8.0, 0, (i / cols) * 1.5 - 7.0)
		var sc := 1.4 / maxf(info["len"], 0.1)
		holder.scale = Vector3.ONE * sc
		w.add_child(holder)
		wn.transform = tf
		holder.add_child(wn)
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06 / sc
		sm.height = 0.12 / sc
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color.RED
		mm.no_depth_test = true
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = mm
		ball.mesh = sm
		holder.add_child(ball)
		var l := Label3D.new()
		l.text = String(p[1]).replace("troop_", "").replace("champ_", "").replace("god_", "") + " (" + kind + ")"
		l.font_size = 40
		l.pixel_size = 0.005 / sc
		l.rotation.x = -PI * 0.5
		l.position = Vector3(0, 0.5, 0.55) / sc
		holder.add_child(l)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 19.0
	w.add_child(cam)
	cam.look_at_from_position(Vector3(1.0, 20, 0.5), Vector3(1.0, 0, 0.5), Vector3(0, 0, -1))
func _process(_d: float) -> bool:
	f += 1
	if f == 10:
		root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/weapons.png")
		return true
	return false
