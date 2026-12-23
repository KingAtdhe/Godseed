extends SceneTree
## A villager on a city street, close up, eight pictures a fifth of a second apart (not shipped), and in numbers: does he
## look where he goes, do his feet stay where they are put, does he turn round without a snap?
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 400x300 --fixed-fps 30 -s tests/probes/villager_film.gd
var f := 0
var was := {}
var worst_side := 0.0
var worst_turn := 0.0
var slips: Array = []
var strip: Image
var bad := 0


func _process(_d: float) -> bool:
	f += 1
	if f == 1:
		var g := root.get_node("Game")
		g._reset()
		g.tut = -1
		change_scene_to_file("res://scenes/city/City.tscn")
		return false
	var c := current_scene
	if c == null or c.name != "City":
		return false
	var vs := c.find_children("Villager*", "", true, false)
	for v: Villager in vs:
		var face := v.global_basis.x.normalized()   # the model faces +X
		var sk := Unit.find_skeleton(v)
		var feet := []
		for n in ["LeftFoot", "RightFoot"]:
			feet.append(sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_" + n)).origin)
		if was.has(v) and f > 60:
			var step: Vector3 = v.global_position - was[v][0]
			worst_turn = maxf(worst_turn, rad_to_deg(face.angle_to(was[v][1])))
			if step.length() > 0.01 and v._yaw == was[v][3] and absf(angle_difference(v.rotation.y, v._yaw)) < 0.1:
				worst_side = maxf(worst_side, rad_to_deg(face.angle_to(step.normalized())))
				var low := 0 if feet[0].y < feet[1].y else 1
				slips.append(Vector2(feet[low].x - was[v][2][low].x, feet[low].z - was[v][2][low].z).length() / step.length())
		was[v] = [v.global_position, face, feet, v._yaw]
	if f >= 60 and not vs.is_empty():
		var v: Villager = vs[0]
		c.cam.distance = 25.0
		c.cam._zoom_target = 25.0
		c.cam.look_at_point(v.global_position)
	var shot := (f - 90) / 6
	if DisplayServer.get_name() != "headless" and f >= 90 and (f - 90) % 6 == 0 and shot < 8:
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		if strip == null:
			strip = Image.create(im.get_width() * 4, im.get_height() * 2, false, Image.FORMAT_RGB8)
		strip.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(shot % 4 * im.get_width(), shot / 4 * im.get_height()))
		if shot == 7:
			strip.save_png(OS.get_environment("SHOT_DIR") + "/villagers.png")
	if f < (900 if DisplayServer.get_name() == "headless" else 150):
		return false
	slips.sort()
	var slip: float = slips[slips.size() / 2] if not slips.is_empty() else 1.0
	bad = int(worst_side > 20.0) + int(worst_turn > 25.0) + int(slip > 0.3)
	print("villagers: %d; furthest from looking where he goes %.0f deg; largest turn in a frame %.0f deg; the lower foot slides %.0f%% of the way (median); %d failed" % [
			vs.size(), worst_side, worst_turn, slip * 100.0, bad])
	quit(1 if bad else 0)
	return true
