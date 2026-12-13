extends SceneTree
## UI audit screenshots (not shipped): title, world map city / site / heroes / menu / settings / welcome panels.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/ui_shots.gd
var f := 0
var out := OS.get_environment("SHOT_DIR")
var w: Node
var steps := ["city", "site", "heroes", "menu", "settings", "welcome"]


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "/ui_" + n + ".png")
	print("shot ", n)


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		change_scene_to_file("res://scenes/ui/Title.tscn")
		return false
	if f == 30:
		_shot("title")
		var game: Node = root.get_node("Game")
		game._reset()
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		return false
	w = current_scene
	if f < 50 or w == null or w.name != "WorldMap":
		return false
	var k := f - 50
	var i := k / 15
	if i >= steps.size():
		return true
	if k % 15 == 0:
		for c in w.find_children("*", "Control", true, false):
			if c.has_meta("backdrop"):
				UiKit.close_modal(c)
		w._close_panel()
		match steps[i]:
			"city": w._open_site(w.gen.site("home"))
			"site": w._open_site(w.gen.site("pass1_1"))
			"heroes": w._heroes_panel()
			"menu": w._open_menu()
			"settings": w._blockers.append(UiKit.settings_modal(w._modal_parent).get_meta("backdrop"))  # as the menu does
			"welcome": w._welcome()
	elif k % 15 == 12:
		_shot(steps[i])
	return false
