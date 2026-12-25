extends SceneTree
## The small map's picture: the island itself from straight above, without marks, places or air (art/ui/skin/minimap.png).
## Again after the world changes:  xvfb-run -a godot --path . --resolution 1080x1080 -s tools/ui/render_minimap.gd
## then python3 tools/ui/paint_minimap.py (tones for a picture 250 units wide).
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var game := root.get_node("Game")
	game._reset()
	game.tut = -1
	game.story_seen = ["1:awakening"]
	var w: Node = load("res://scenes/world/WorldMap.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	for i in 4:
		await process_frame
	w.set_process(false)
	w._nature.get_node("Whole").visible = true
	w._nature.get_node("Near").visible = false
	for c in w.get_children():
		if c is CanvasLayer:
			c.visible = false
		if c is WorldEnvironment:
			(c as WorldEnvironment).environment.fog_enabled = false
	for id in w.site_nodes:
		w.site_nodes[id].visible = false
	for c in root.get_children():
		if c is CanvasLayer:
			c.visible = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = load("res://scripts/world/minimap.gd").HALF * 2.0
	cam.near = 1.0
	cam.far = 600.0
	w.add_child(cam)
	cam.position = Vector3(0, 300, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.make_current()
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_environment("OUT") + "/minimap_raw.png")
	quit()
