extends SceneTree
## What tools/android_run.sh needs for the game on an emulator (not shipped), made on the computer that starts it:
##   map.dat     a realm of day 20, nothing under way: Continue opens the island
##   battle.dat  the same with Lord Varric at the gates in a few seconds: the island opens, then the battle, without a tap
##   taps.txt    where the buttons stand, as thousandths of the screen: "<name> <x> <y>" a line
## OUT=<absolute dir> SIZE=1280x576 godot --headless --path . --fixed-fps 30 -s tests/probes/android_run_files.gd
var g: Node
var out := OS.get_environment("OUT")
var size := Vector2i(1280, 576)
var taps: PackedStringArray


func _initialize() -> void:
	_run.call_deferred()


func _f(n: int) -> void:
	for i in n:
		await process_frame


func _tap(n: String, c: Control) -> void:
	if c == null or not c.is_visible_in_tree():
		printerr("NOT FOUND ", n)
		return
	var p := c.get_global_transform_with_canvas() * (c.size * 0.5) / root.get_visible_rect().size
	taps.append("%s %d %d" % [n, roundi(p.x * 1000.0), roundi(p.y * 1000.0)])


func _button(text: String) -> Control:
	for b in root.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	return null


func _go(path: String) -> void:
	change_scene_to_file(path)
	await _f(12)


func _keep(name: String) -> void:
	g.save_game()
	var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(g.SAVE_PATH))
	d["time"] = float(d["time"]) + 7.0 * 86400.0      # the emulator's clock is not this one's: no time away to play through
	var f := FileAccess.open(out + "/" + name, FileAccess.WRITE)
	f.store_buffer(var_to_bytes(d))
	f.close()


func _run() -> void:
	await _f(2)
	if OS.get_environment("SIZE") != "":
		size = Vector2i(int(OS.get_environment("SIZE").get_slice("x", 0)), int(OS.get_environment("SIZE").get_slice("x", 1)))
	root.size = size
	g = root.get_node("Game")
	seed(5)
	g._reset()
	if FileAccess.file_exists(g.SAVE_PATH):
		DirAccess.remove_absolute(g.SAVE_PATH)
	await _go("res://scenes/ui/Title.tscn")
	_tap("new_realm", _button("New realm"))
	g.new_game()
	await _go("res://scenes/ui/Intro.tscn")
	current_scene._to_cards()
	await _f(12)
	_tap("card", current_scene._cards["verdant"])
	_tap("plant", current_scene._plant)

	g._reset()
	g.new_game()
	g.tut = -1
	g.day = 20
	g.clock = 20 * 86400.0 + 3600.0
	g.faith_total = 61000
	g.god_body = UnitDefs.DOMAINS[g.domain]["bodies"][0]
	for b in {"sanctum": 16, "barracks": 12, "academy": 9, "farm": 8, "forge": 7, "walls": 10}:
		g.buildings[b] = {"sanctum": 16, "barracks": 12, "academy": 9, "farm": 8, "forge": 7, "walls": 10}[b]
	for t in {"Spearmen": 40, "Knights": 20, "Longbows": 30, "Militia": 30}:
		g.army[t] = {"Spearmen": 40, "Knights": 20, "Longbows": 30, "Militia": 30}[t]
	g.story_seen = ["1:awakening", "1:expansion", "1:shrinewars"]
	g.saga = Saga.fresh()
	g._raid_next = g.clock + 86400.0
	_keep("map.dat")
	await _go("res://scenes/ui/Title.tscn")
	_tap("continue", _button("Continue"))
	await _go("res://scenes/world/WorldMap.tscn")
	_tap("corner", _button("My city"))      # the city from the island, the world map from the city: the same place
	current_scene._open_site(current_scene.gen.site("home"))      # at home a tap there opens the city's card, and its button goes in
	await process_frame
	await process_frame
	_tap("enter_city", _button("Enter city"))
	await _go("res://scenes/city/City.tscn")
	_tap("corner_city", _button("World map"))
	g.raid = {"lord": "lord1", "name": "Lord Varric", "level": 8, "army": g.raid_army(8, 0.8), "arrive": g.clock + 12.0}
	_keep("battle.dat")
	var f := FileAccess.open(out + "/taps.txt", FileAccess.WRITE)
	f.store_string("\n".join(taps) + "\n")
	f.close()
	load("res://tests/probes/android_chart.gd").make()   # the colour chart's pictures, in the project: the APK carries them
	print("FILES in ", out, ": ", ", ".join(taps))
	quit(0 if taps.size() == 7 else 1)
