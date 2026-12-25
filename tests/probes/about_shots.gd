extends SceneTree
## Settings and the About card, one picture a tab (not shipped).  SHOT_DIR=out GODSEED_LANG=de BIG=1 xvfb-run -a godot --path . --resolution 1600x720 -s tests/probes/about_shots.gd
func _initialize() -> void:
	_run.call_deferred()

func _shot(n: String) -> void:
	for i in 8:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("SHOT_DIR"), n, OS.get_environment("GODSEED_LANG")])

func _run() -> void:
	await process_frame
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.apply()
	change_scene_to_file("res://scenes/ui/Title.tscn")
	for i in 12:
		await process_frame
	var p := Control.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	layer.add_child(p)
	await process_frame
	UiKit.settings_modal(p)
	await _shot("settings")
	for t in ["about", "privacy", "licences"]:
		var b = load("res://scripts/ui/about_card.gd").open(p, t)
		await _shot(t)
		b.get_meta("backdrop").free()
	quit()
