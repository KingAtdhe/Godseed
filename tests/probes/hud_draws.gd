extends SceneTree
## Where the interface's draw calls come from (not shipped). The world map at home, the battle and the city stand
## still; each part of the HUD is hidden in turn and the difference printed. SCENE=world|battle|city.
## timeout 300 xvfb-run -a godot --path . --resolution 1920x1080 --fixed-fps 30 -s tests/probes/hud_draws.gd
var f := 0
var sc := OS.get_environment("SCENE")
var w: Node
var parts: Array = []
var full := 0
var at := 0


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
