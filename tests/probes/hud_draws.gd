extends SceneTree
## Where the interface's draw calls come from (not shipped). The world map at home, the battle and the city stand
## still; each part of the HUD is hidden in turn and the difference printed. SCENE=world|battle|city.
## COMPARE=1: shoots the same standing screens with Godot's own text and with FastText and counts differing pixels
## (SHOT_DIR keeps the pictures). GODSEED_PLAIN_TEXT=1 measures with Godot's text.
## SWITCH=1: turns "Larger text" on, resizes the window and changes the language while a panel is open, and compares what
## stands there (not redrawn by hand) with Godot's own drawing after each.
## timeout 300 xvfb-run -a godot --path . --resolution 1920x1080 --fixed-fps 30 -s tests/probes/hud_draws.gd
var f := 0
var sc := OS.get_environment("SCENE")
var out := OS.get_environment("SHOT_DIR")
var w: Node
var parts: Array = []
var full := 0
var at := 0
var panels := ["", "city", "site", "heroes", "powers", "season", "rites", "mail", "event", "menu", "settings"]
var pics := {}
var worst := 0


func _draws() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)


## A 1-second look at plain controls: what one label, a plate and a button cost.
func _small() -> void:
	var l := Label.new()
	l.text = "Ten letters"
	root.add_child(l)
	var b := Button.new()
	b.text = "Daily Rites"
	b.position.y = 100
	root.add_child(b)


func _hud() -> Array:
	var r := []
	for c in w.get_children():
		if c is CanvasLayer and c.visible:
			for k in c.get_children():
				if k is CanvasItem and k.is_visible_in_tree():
					r.append(k)
	return r


func _name(c: Node) -> String:
	var s: Script = c.get_script()
	var t := (s.resource_path.get_file() if s else c.get_class())
	for l in c.find_children("*", "", true, false):
		if (l is Label or l is Button) and l.text != "":
			return t + " \"" + l.text.left(24).replace("\n", " ") + "\""
	return t


func _open(p: String) -> void:
	for c in w.find_children("*", "Control", true, false):
		if c.has_meta("backdrop"):
			UiKit.close_modal(c)
	w._close_panel()
	match p:
		"city": w._open_site(w.gen.site("home"))
		"site": w._open_site(w.gen.site("pass1_1"))
		"heroes": w._heroes_panel()
		"powers": w._powers_panel()
		"season": w._season_panel()
		"rites": w._rites_panel()
		"mail": w._mail_panel()
		"event": w._event_panel()
		"menu": w._open_menu()
		"settings": UiKit.settings_modal(w._modal_parent)


func _redraw_all() -> void:
	for c in root.find_children("*", "Control", true, false):
		c.queue_redraw()


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		_small()
	if f == 6:
		print("label of 10 letters + button of 10: ", _draws(), " draws")
		var g := root.get_node("Game")
		g._reset()
		g.tut = -1
		change_scene_to_file({"battle": "res://scenes/game/Battlefield.tscn", "city": "res://scenes/city/City.tscn"}
				.get(sc, "res://scenes/world/WorldMap.tscn"))
		for c in root.get_children():
			if c is Label or c is Button:
				c.queue_free()
	if f == 20 and sc in ["", "world"]:
		w = current_scene
		var h: Vector2 = w.gen.site("home")["pos"]
		w.cam.look_at_point(Vector3(h.x, 0, h.y - 14)); w.cam.distance = 80.0; w.cam._zoom_target = 80.0
	if f < 90:
		return false
	w = current_scene
	if OS.get_environment("SWITCH") == "1":
		return _switch()
	if OS.get_environment("COMPARE") == "1":
		return _compare()
	if f == 90:
		paused = true
		parts = _hud()
	if f == 93:
		full = _draws()
		print("everything ", full)
		for c in parts: c.visible = false
	if f == 96:
		print("  %5d  the world without its HUD" % _draws())
		for c in parts: c.visible = true
	if f >= 99:
		var k := (f - 99) / 3
		if (f - 99) % 3 == 2:
			if full - _draws() != 0:
				print("  %5d  %s" % [full - _draws(), _name(parts[k])])
			parts[k].visible = true
			if k + 1 >= parts.size():
				return true
			parts[k + 1].visible = false
		elif f == 99:
			parts[0].visible = false
	return false


func _differ(a: Image, b: Image) -> Array:
	var da := a.get_data()
	var db := b.get_data()
	var bad := 0
	var most := 0
	var bpp := 3 if a.get_format() == Image.FORMAT_RGB8 else 4
	if da != db:
		for i in range(0, da.size(), bpp):
			var d := maxi(absi(da[i] - db[i]), maxi(absi(da[i + 1] - db[i + 1]), absi(da[i + 2] - db[i + 2])))
			if d > 2:
				bad += 1
				most = maxi(most, d)
	return [bad, most]


func _switch() -> bool:
	var what := ["larger text", "window 2400x1080", "window 1280x720", "normal text", "German"]
	var k := (f - 90) / 20
	if k >= what.size():
		print("SWITCH worst %d differing pixels" % worst)
		return true
	match (f - 90) % 20:
		0:
			root.disable_3d = true
			paused = false
			FastText.on = not OS.has_environment("GODSEED_PLAIN_TEXT")
			if k == 0:
				_open("city")
		4:
			match k:
				0, 3:
					root.get_node("Game")   # (as the settings card does)
					GameSettings.big_text = k == 0
					GameSettings.apply()
				1: DisplayServer.window_set_size(Vector2i(2400, 1080))
				2: DisplayServer.window_set_size(Vector2i(1280, 720))
				4: Lang.use("de")
		12:
			paused = true
		14:
			pics["fast"] = root.get_texture().get_image()
			FastText.on = false
			_redraw_all()
		17:
			var b := root.get_texture().get_image()
			var d := _differ(pics["fast"], b)
			worst = maxi(worst, d[0])
			print("%-18s %s: %d pixels differ, most %d/255" % [what[k], b.get_size(), d[0], d[1]])
			if out != "":
				pics["fast"].save_png("%s/switch_%d_fast.png" % [out, k])
				b.save_png("%s/switch_%d_plain.png" % [out, k])
			FastText.on = not OS.has_environment("GODSEED_PLAIN_TEXT")
			_redraw_all()
	return false


func _compare() -> bool:
	if f == 90 and w.get_node_or_null("/root/HoldCard") != null:   # nothing under the mouse
		Input.warp_mouse(Vector2(2, 1060))
	var k := (f - 90) / 14
	if sc in ["battle", "city"]:
		panels = [""]
	if k >= panels.size():
		print("COMPARE screens %d, worst %d differing pixels" % [panels.size(), worst])
		return true
	match (f - 90) % 14:
		0:
			root.disable_3d = true   # grass, water and smoke never stand still
			paused = false
			if sc in ["", "world"]:
				_open(panels[k])
		6:
			paused = true
			FastText.on = false
			_redraw_all()
		9:
			pics["plain"] = root.get_texture().get_image()
			pics["n"] = _draws()
			FastText.on = true
			_redraw_all()
		12:
			var a: Image = pics["plain"]
			var b := root.get_texture().get_image()
			var d := _differ(a, b)
			var bad: int = d[0]
			var most: int = d[1]
			worst = maxi(worst, bad)
			for c in root.find_children("*", "Control", true, false):
				if (c is Label or c is Button) and c.is_visible_in_tree() and c.text != "" and c.has_meta("fast_text") \
						and not c.get_meta("fast_text"):
					print("    left to Godot: ", c.get_class(), " ", c.text.left(40))
			print("%-10s plain %5d draws, fast %5d; %d pixels differ, most %d/255" % [panels[k] if panels[k] else "hud", pics["n"], _draws(), bad, most])
			if out != "":
				a.save_png("%s/%s_%s_plain.png" % [out, sc if sc else "world", panels[k]])
				b.save_png("%s/%s_%s_fast.png" % [out, sc if sc else "world", panels[k]])
	return false
