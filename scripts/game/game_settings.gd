class_name GameSettings
extends RefCounted
## Player settings, kept in user://settings.cfg: music and sound volume, graphics quality and the battery saver.
## Static, so any script can read or change them; the Game autoload loads and applies them at start.
##   high: full resolution, 4x MSAA, sharper mipmaps, soft shadows, glow, vignette, normal maps.
##   medium: the same picture at 75-80% resolution with 2x MSAA, a shadow map of a quarter of the size, half the grass and the crowd, no
##     vignette and no light shafts. Scripts still read quality == "high"; what they thin out asks `mid` (or thin()).
##   low: 3D drawn at 75% resolution, 2x MSAA, no shadows, no glow / vignette / ground and prop normal maps (see Look).
## The player picks one, or leaves it to the game (`auto`, the default): the first start chooses by the phone's graphics chip and
## memory (guess()), and QualityGuard takes a step down when the frames stay slow. A picked one is never changed by the game.
##   battery saver: 30 frames a second instead of 60.

const PATH := "user://settings.cfg"
static var music := 0.8
static var sound := 0.9
static var quality := "high"        # "high" (also when `mid`) or "low"
static var mid := false             # medium: high, thinned out
static var auto := true             # the game chooses; false: the player did
static var trim := 0                # automatic only: how many steps of resolution QualityGuard took off (0..2)
static var battery_saver := false
static var notifications := false   # opt-in phone notifications (Notify)
static var notify_asked := false   # the offer after the first long build was answered (Notify.offer)
static var subtitles := true        # every god line has a subtitle (GDD Accessibility)
static var reduce_motion := false   # no button springs, birds or weather
static var haptics := true          # short vibrations: buttons, a new stage, an attack
static var big_text := false        # the whole interface 15% larger
static var language := ""          # "" = the phone's, or one of Lang.NAMES
static var _hooked := false


static func load_and_apply(tree: SceneTree) -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		music = clampf(float(c.get_value("audio", "music", music)), 0.0, 1.0)
		sound = clampf(float(c.get_value("audio", "sound", sound)), 0.0, 1.0)
		quality = String(c.get_value("video", "quality", quality))
		mid = bool(c.get_value("video", "mid", false)) and quality == "high"
		trim = clampi(int(c.get_value("video", "trim", 0)), 0, 2)
		# (settings from before round 50: "low" was picked by hand, "high" was only the default)
		auto = bool(c.get_value("video", "auto", not c.has_section_key("video", "quality") or quality == "high"))
		battery_saver = bool(c.get_value("video", "battery_saver", battery_saver))
		notifications = bool(c.get_value("alerts", "notifications", notifications))
		subtitles = bool(c.get_value("access", "subtitles", subtitles))
		reduce_motion = bool(c.get_value("access", "reduce_motion", reduce_motion))
		haptics = bool(c.get_value("access", "haptics", haptics))
		big_text = bool(c.get_value("access", "big_text", big_text))
		language = String(c.get_value("access", "language", language))
		notify_asked = bool(c.get_value("alerts", "asked", notify_asked))
	if auto and not (c.has_section_key("video", "auto") and bool(c.get_value("video", "auto"))):      # the first start with a choice to make
		set_level(guess(RenderingServer.get_video_adapter_name(), int(OS.get_memory_info().get("physical", -1)), OS.has_feature("mobile")))
		trim = 0
		save()
	Lang.use(OS.get_environment("GODSEED_LANG") if OS.has_environment("GODSEED_LANG") else language)
	if not _hooked and tree != null:
		_hooked = true
		tree.node_added.connect(_on_node_added)
		# art direction: stone-and-gold skin for every control. Merged into the default theme (not set on the root
		# window) because HUDs sit under CanvasLayers, which stop theme inheritance.
		ThemeDB.get_default_theme().merge_with(UiKit.game_theme())
		tree.root.add_child.call_deferred(HoldCard.new())   # long-press for details, over every scene
		tree.root.add_child.call_deferred(QualityGuard.new())   # watches the frames while `auto`
		if OS.get_name() == "Android" and OS.is_debug_build():   # the emulator run waits for these lines (tools/android_run.sh)
			var said := func(): print("SCENE ", tree.current_scene.scene_file_path if tree.current_scene else "")
			tree.scene_changed.connect(said)
			tree.process_frame.connect(said, CONNECT_ONE_SHOT)
			if FileAccess.file_exists("user://open.txt"):   # and may ask for a scene of its own (the colour chart)
				var scene := FileAccess.get_file_as_string("user://open.txt").strip_edges()
				DirAccess.remove_absolute(ProjectSettings.globalize_path("user://open.txt"))
				tree.process_frame.connect(func(): tree.change_scene_to_file(scene), CONNECT_ONE_SHOT)
	apply()


static func save() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "music", music)
	c.set_value("audio", "sound", sound)
	c.set_value("video", "quality", quality)
	c.set_value("video", "mid", mid)
	c.set_value("video", "auto", auto)
	c.set_value("video", "trim", trim)
	c.set_value("video", "battery_saver", battery_saver)
	c.set_value("alerts", "notifications", notifications)
	c.set_value("alerts", "asked", notify_asked)
	c.set_value("access", "subtitles", subtitles)
	c.set_value("access", "reduce_motion", reduce_motion)
	c.set_value("access", "haptics", haptics)
	c.set_value("access", "big_text", big_text)
	c.set_value("access", "language", language)
	c.save(PATH)


## 0 low, 1 medium, 2 high.
static func level() -> int:
	return 0 if quality != "high" else (1 if mid else 2)


static func set_level(l: int) -> void:
	quality = "high" if l > 0 else "low"
	mid = l == 1


## The player's own choice in the settings: "auto", "high", "medium" or "low".
static func pick(what: String) -> void:
	auto = what == "auto"
	trim = 0
	if auto:
		set_level(guess(RenderingServer.get_video_adapter_name(), int(OS.get_memory_info().get("physical", -1)), OS.has_feature("mobile")))
	else:
		set_level(["low", "medium", "high"].find(what))
	apply()
	save()


## How much of something plentiful to show: n on High, k of it on Medium.
static func thin(n: int, k: float = 0.5) -> int:
	return n if not mid else ceili(n * k)


## What a phone can be trusted with, by the name of its graphics chip and its memory (bytes, -1 unknown). A guess on the careful side:
## the 2022 middle class (Adreno 610-619, Mali-G57 / G68, Xclipse of the A series) starts on Medium, only chips with room to spare on High.
static func guess(gpu: String, memory: int, phone: bool) -> int:
	if not phone:
		return 2
	var g := gpu.to_lower()
	var l := 1
	var n := 0
	for w in g.replace("(tm)", " ").replace("-", " ").replace("_", " ").split(" ", false):
		var d := w.trim_prefix("g").trim_prefix("t")
		if d.left(1).is_valid_int() and d.to_int() >= 30:      # ("642L" too)
			n = d.to_int()
			break
	if "adreno" in g:
		l = 2 if n >= 730 or n in [650, 660, 680, 690] else (1 if n >= 610 else 0)
	elif "immortalis" in g:
		l = 2
	elif "mali" in g:
		if "mali-t" in g.replace(" ", "-"):
			l = 0
		else:      # G78, G710, G715 have room; G57, G68, G610, G615, G76, G77 are the middle; G31, G51, G52, G71, G72 are not
			l = 2 if n in [78, 710, 715, 720, 725] else (1 if n in [57, 68, 76, 77, 610, 615, 620] else 0)
	elif "xclipse" in g:
		l = 2 if n >= 900 else 1
	elif "powervr" in g:
		l = 0
	if memory > 0 and memory < 3500000000:      # a "4 GB" phone reports about 3.7
		l = 0
	elif memory > 0 and memory < 5000000000:
		l = mini(l, 1)
	return l


## A short vibration on phones, when the player has them on.
static func buzz(ms: int) -> void:
	if haptics and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


static func _db(v: float) -> float:
	return -80.0 if v <= 0.01 else linear_to_db(v)


static func apply() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var sfx := tree.root.get_node_or_null("Sfx")
	if sfx != null and sfx.has_method("set_volumes"):
		sfx.set_volumes(-8.0 + _db(music), -2.0 + _db(sound))
	var hq := quality == "high"
	# (what the 3D is drawn at: a 1080 x 2400 screen has 2.6 million pixels, Medium shades 1.5 of them; the interface stays sharp)
	var res: float = [0.75, 0.77, 1.0][level()] - trim * [0.09, 0.09, 0.12][level()]
	tree.root.scaling_3d_scale = res
	tree.root.msaa_3d = Viewport.MSAA_4X if hq and not mid else Viewport.MSAA_2X      # (phones resolve MSAA in their tile memory)
	tree.root.mesh_lod_threshold = [8.0, 5.0, 3.5][level()]
	tree.root.texture_mipmap_bias = [0.0, -0.2, -0.35][level()]      # a crisper mipmap: MSAA and the new atlases can take it
	RenderingServer.directional_shadow_atlas_set_size(2048 if mid else 4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW if mid else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	tree.root.content_scale_factor = 1.15 if big_text else 1.0
	Engine.max_fps = 30 if battery_saver else 60
	for n in tree.root.find_children("*", "DirectionalLight3D", true, false):
		_on_node_added(n)
	for n in tree.root.find_children("*", "WorldEnvironment", true, false):
		_on_node_added(n)
	for n in tree.get_nodes_in_group("vignette"):
		(n as CanvasLayer).visible = hq and not mid


static func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		UiKit.press_juice(n)
	elif n is DirectionalLight3D:
		if not n.has_meta("shadow_wanted"):
			n.set_meta("shadow_wanted", (n as DirectionalLight3D).shadow_enabled)
		(n as DirectionalLight3D).shadow_enabled = bool(n.get_meta("shadow_wanted")) and quality == "high"
	elif n is WorldEnvironment and (n as WorldEnvironment).environment != null:
		Look.apply_quality((n as WorldEnvironment).environment)
