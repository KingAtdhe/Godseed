extends SceneTree
## The automatic choice of graphics (not shipped): what a phone's chip and memory start with, what slow frames do, that the player's own
## setting is never touched, and that settings from before round 50 load. godot --headless --path . -s tests/probes/quality_probe.gd
const GB := 1000000000
const CHIPS := [["Adreno (TM) 610", 4, 1], ["Adreno (TM) 619", 6, 1], ["Adreno (TM) 642L", 8, 1], ["Adreno (TM) 660", 8, 2], ["Adreno (TM) 740", 12, 2], ["Adreno (TM) 506", 4, 0],
		["Adreno (TM) 710", 8, 1], ["Mali-G57 MC2", 6, 1], ["Mali-G57", 3, 0], ["Mali-G68 MC4", 8, 1], ["Mali-G52 MC2", 4, 0], ["Mali-G78 MP14", 8, 2], ["Mali-T880", 4, 0],
		["Mali-G715-Immortalis MC11", 12, 2], ["Mali-G610 MC6", 8, 1], ["Mali-G76 MC4", 6, 1], ["Samsung Xclipse 920", 8, 2], ["Samsung Xclipse 530", 6, 1], ["PowerVR Rogue GE8320", 4, 0],
		["Something New 9000", 12, 1]]
var bad := 0


func _is(what: String, got: Variant, want: Variant) -> void:
	if got != want:
		bad += 1
		print("FAIL %s: %s, not %s" % [what, got, want])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var keep := FileAccess.get_file_as_bytes(GameSettings.PATH)
	for c in CHIPS:
		_is(c[0], GameSettings.guess(c[0], int(c[1] * GB * 0.93), true), c[2])
	_is("a computer", GameSettings.guess("llvmpipe", -1, false), 2)
	# what the guard does to slow frames
	var g := QualityGuard.new()
	root.add_child(g)
	GameSettings.auto = true
	GameSettings.trim = 0
	GameSettings.set_level(2)
	var run := func(ms: float, secs: float) -> void:
		for i in int(secs * 1000.0 / ms):
			g.feed(ms)
	run.call(17.0, 60.0)
	_is("smooth: level", [GameSettings.level(), GameSettings.trim], [2, 0])
	run.call(34.0, 11.0)
	run.call(17.0, 6.0)
	_is("a slow patch of 10 s is forgiven", [GameSettings.level(), GameSettings.trim], [2, 0])
	for i in 200:      # hitches: one long frame in eight
		g.feed(90.0 if i % 8 == 0 else 17.0)
	_is("hitches do not count", [GameSettings.level(), GameSettings.trim], [2, 0])
	g.rest()
	var steps := []
	for k in 12:
		run.call(40.0, 21.0)
		steps.append("%d-%d" % [GameSettings.level(), GameSettings.trim])
	print("steps down at a steady 40 ms: ", steps)
	_is("the end of the ladder", [GameSettings.level(), GameSettings.trim], [0, 2])
	_is("the 3D is drawn at 57%", roundi(root.scaling_3d_scale * 100.0), 57)
	# the player's own word
	GameSettings.pick("high")
	_is("picked", [GameSettings.level(), GameSettings.auto, GameSettings.trim], [2, false, 0])
	GameSettings.set_level(0)
	GameSettings.auto = true
	GameSettings.load_and_apply(null)
	_is("picked, loaded again", [GameSettings.level(), GameSettings.auto], [2, false])
	GameSettings.pick("medium")
	GameSettings.set_level(2)
	GameSettings.load_and_apply(null)
	_is("medium, loaded again", [GameSettings.level(), GameSettings.mid], [1, true])
	# settings of an older version
	for q in [["low", false, 0], ["high", true, 2]]:
		var c := ConfigFile.new()
		c.set_value("video", "quality", q[0])
		c.set_value("audio", "music", 0.3)
		c.save(GameSettings.PATH)
		GameSettings.auto = true
		GameSettings.load_and_apply(null)
		_is("old settings, " + q[0], [GameSettings.auto, GameSettings.level()], [q[1], q[2]])
	if keep.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.PATH))
	else:
		var f := FileAccess.open(GameSettings.PATH, FileAccess.WRITE)
		f.store_buffer(keep)
	print("quality_probe: %d failed" % bad)
	quit(1 if bad else 0)
