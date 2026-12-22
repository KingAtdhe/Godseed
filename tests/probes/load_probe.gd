extends SceneTree
## How long the title, the world map, the city and a battle take to open (first visit, then again), and the memory
## after each. Run it with pictures (xvfb-run: the graphics card's uploads count), from the project or from an exported
## app pack (tools/pack_test.sh). BIG=1: a late city and a battle of 400 a side. SHOT_DIR saves a picture of each.
##   xvfb-run -a godot --path . --resolution 1600x900 -s tests/probes/load_probe.gd
##   xvfb-run -a godot --main-pack <out>/app.pck --resolution 1600x900 -s res://tests/probes/load_probe.gd
## A software renderer on 2 cores: compare two builds on the same machine, not with a phone.
const SCENES := [["title", "res://scenes/ui/Title.tscn"], ["world", "res://scenes/world/WorldMap.tscn"],
		["city", "res://scenes/city/City.tscn"], ["battle", "res://scenes/game/Battlefield.tscn"]]
var _bad := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	await process_frame
	print("to the first frame: %d ms after start" % Time.get_ticks_msec())
	var g := root.get_node_or_null("Game")
	if g == null:
		print("FAIL: no Game autoload")
		quit(1)
		return
	g._reset()
	g.tut = -1
	g.playing = true
	if OS.get_environment("BIG") != "":
		g.day = 47
		g.faith_total = UnitDefs.STAGE_FAITH[4] + 10
		for b: String in g.buildings:
			g.buildings[b] = 25
	for turn in ["first", "again"]:
		for s: Array in SCENES:
			if not ResourceLoader.exists(s[1]):
				print("FAIL: missing ", s[1])
				_bad += 1
				continue
			if s[0] == "battle":
				g.pending_battle = _battle()
			var t0 := Time.get_ticks_usec()
			if change_scene_to_file(s[1]) != OK:
				_bad += 1
				continue
			await process_frame   # the old scene goes, the new one is built
			await process_frame
			var shown := Time.get_ticks_usec()   # its first picture is drawn
			for i in 15:
				await process_frame
			var frames := (Time.get_ticks_usec() - shown) / 15000.0
			await create_timer(1.0).timeout
			print("%-6s %-6s opens in %5d ms, then %4d ms a frame | static %4d MB, process %4d MB, video %4d MB, nodes %d" % [
					s[0], turn, (shown - t0) / 1000, frames, OS.get_static_memory_usage() / 1048576, _rss(),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
					get_node_count()])
			if current_scene == null or current_scene.scene_file_path != s[1]:
				print("FAIL: ", s[0], " is not the open scene")
				_bad += 1
			var out := OS.get_environment("SHOT_DIR")
			if out != "" and DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/load_%s_%s.png" % [out, s[0], turn])
	print("load_probe: %d failed" % _bad)
	quit(_bad)


func _battle() -> Dictionary:
	var big := OS.get_environment("BIG") != ""
	return {"march_id": -1, "camp": "", "level": 8 if big else 1, "biome": "grass", "site_kind": "lair", "name": "load test",
			"tier": 3 if big else 1, "hero": true, "champion": "Kael", "second": "", "foe_mods": {}, "army_mods": {}, "left": {},
			"player": {"Militia": 200, "Slinger": 150, "Outrider": 50} if big else {"Militia": 30, "Slinger": 20},
			"enemy": {"Husk": 400} if big else {"Husk": 40}}


func _rss() -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	while f != null and not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("VmRSS"):
			return int(l) / 1024
	return 0
