extends SceneTree
func _initialize(): _r.call_deferred()
func _r():
	await process_frame
	var g=root.get_node("Game"); g._reset(); g.tut=-1; g.story_seen=["1:awakening"]
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	for i in 8: await process_frame
	for b in current_scene._rites_btn.get_parent().get_children():
		print(b.text," cust ",b.custom_minimum_size," min ",b.get_combined_minimum_size()," size ",b.size, " fs ", b.get_theme_font_size("font_size"), " aw ", b.autowrap_mode, " fh ", b.get_theme_font("font").get_height(20), " icon ", b.icon.get_size())
	quit()
