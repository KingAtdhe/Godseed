extends SceneTree
## Changes the language in the settings card, on the title screen and on the world map (not shipped): the card follows
## at once, the scene behind it is made again when the card closes, and the realm stays.
## godot --headless --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/lang_switch_probe.gd
var f := 0
var bad := 0
var n := 0
var g: Node
var old: Node
var before := ""


func _check(ok: bool, what: String) -> void:
	n += 1
	bad += 0 if ok else 1
	print(("ok    " if ok else "FAIL  ") + what)


func _pick(code: String) -> void:
	for ob in root.find_children("Language", "OptionButton", true, false):
		for i in ob.item_count:
			if ob.get_item_metadata(i) == code:
				ob.select(i)
				ob.item_selected.emit(i)


func _shown() -> String:
	var t := PackedStringArray()
	for c in root.find_children("*", "Control", true, false):
		if (c is Label or c is Button) and c.is_visible_in_tree() and c.text != "":
			t.append(c.atr(c.text))
	return " | ".join(t)


func _done() -> void:
	for b in root.find_children("*", "Button", true, false):
		if b.text == "Done" and b.is_visible_in_tree():
			b.pressed.emit()


func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		1:
			g = root.get_node("Game")
			before = GameSettings.language
			g._reset()
			g.tut = -1
			g.day = 3
			g.story_seen = ["1:awakening"]
			change_scene_to_file("res://scenes/ui/Title.tscn")
		20:
			old = current_scene
			UiKit.settings_modal(current_scene)
		25: _pick("de")
		30:
			_check("Einstellungen" in _shown() and "Sprache" in _shown() and Lang.code == "de", "title: the card follows at once")
			_check(current_scene == old, "title: nothing is loaded while the card is open")
			_done()
		50:
			_check(current_scene != null and current_scene != old and "Neues Reich" in _shown(), "title: made again in German")
			g.playing = true
			g.army["Militia"] = 77
			change_scene_to_file("res://scenes/world/WorldMap.tscn")
		110:
			old = current_scene
			_check("Truppen 78" in _shown() or "Truppen 7" in _shown(), "map in German: " + current_scene._army_label.text)
			current_scene._open_menu()
		115:
			for b in root.find_children("*", "Button", true, false):
				if b.text == "Settings" and b.is_visible_in_tree():
					b.pressed.emit()
					break
		120: _pick("fr")
		125: _done()
		190:
			_check(current_scene != old and current_scene.name == "WorldMap" and "Troupes" in current_scene._army_label.text, "map made again in French: " + current_scene._army_label.text)
			_check(int(g.army["Militia"]) == 77 and g.day == 3, "the realm is the same")
			UiKit.settings_modal(current_scene._modal_parent if current_scene._modal_parent else current_scene._hud)
		195: _done()
		200: _check(current_scene.name == "WorldMap", "closing without a change loads nothing")
		205:
			GameSettings.language = before
			GameSettings.save()
			print("SWITCH %s  %d checks, %d failed" % ["PASS" if bad == 0 else "FAIL", n, bad])
			return true
	return false
