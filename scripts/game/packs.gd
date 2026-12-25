class_name Packs
extends RefCounted
## The extra pack (docs/GODOT.md "Download split"): champions (but the starting ones), troops tier 3-5 and elites, every god's second body
## and Aspect parts, the Behemoths, Grand buildings, domain themes and most god lines are not in the APK. After the
## first start they are fetched as one .zip pack from URL (deflated: smaller than a .pck) and loaded with ProjectSettings.load_resource_pack; until then
## the game shows stand-ins (UnitDefs.look) and nothing waits for it.
## In the editor and the probes every file is there and nothing is fetched. GODSEED_NO_PACK=1 makes the pack's
## files count as missing (the same globs as tools/packs.py), for testing the stand-ins.

## Where the pack is fetched from: the GitHub release the workflow publishes it to. Change here to move the host.
const URL := "https://github.com/KingAtdhe/godseed/releases/download/test-apk/godseed_more.zip"
## Written by the workflow next to project.godot: "<sha256> <bytes>" of the pack built with this APK. No file: a
## build that carries everything (the editor, the probes, an APK built before the split).
const VERSION_FILE := "res://pack_version.txt"
const LOCAL := "user://godseed_more.zip"
const RETRY_S := 30.0

## The same lists as tools/packs.py (MORE and KEEP); `python3 tools/packs.py --check` compares them.
const PACK_GLOBS := ["art/champions/champ_*", "art/troops/troop_shieldwardens*", "art/troops/troop_templars*",
		"art/troops/troop_godguard*", "art/troops/troop_knights*", "art/troops/troop_dreadriders*",
		"art/troops/troop_paragons*", "art/troops/troop_longbows*", "art/troops/troop_arbalests*",
		"art/troops/troop_starshot*", "art/troops/troop_trebuchet*", "art/troops/troop_siegetower*",
		"art/troops/troop_titanengine*", "art/troops/elite_*", "art/gods/god_ember_kilnwalker*",
		"art/gods/god_tide_tempest*", "art/gods/god_verdant_huntmother*", "art/gods/god_umbra_wraithlord*",
		"art/gods/god_aurum_radiant*", "art/gods/parts/*", "art/hollow/behemoth_*", "art/city/*/*Grand*",
		"audio/music/theme_*", "audio/voice/*_*", "art/ui/figures/*"]
const KEEP_GLOBS := ["art/champions/champ_kael/*", "art/champions/champ_kael_*", "art/champions/champ_dorran/*",
		"art/champions/champ_dorran_*", "art/champions/champ_nerys/*", "art/champions/champ_nerys_*",
		"art/champions/champ_fenn/*", "art/champions/champ_fenn_*", "art/champions/champ_vesper/*",
		"art/champions/champ_vesper_*", "art/champions/champ_tavian/*", "art/champions/champ_tavian_*", "audio/voice/god_*",
		"audio/voice/*_greet_soft.*", "audio/voice/*_stage1.*", "audio/voice/*_chapter1.*",
		"art/ui/figures/Kael.*", "art/ui/figures/Dorran.*", "art/ui/figures/Nerys.*", "art/ui/figures/Fenn.*",
		"art/ui/figures/Vesper.*", "art/ui/figures/Tavian.*", "art/ui/figures/Flameborn.*", "art/ui/figures/Leviathan.*",
		"art/ui/figures/Elderwood.*", "art/ui/figures/Reaper.*", "art/ui/figures/Sunknight.*", "art/ui/figures/seed_*"]

## "" (not needed or not started), "fetch", "ready", "offline"
static var state := ""
static var progress := 0.0          # 0..1 while fetching
static var _simulate := OS.get_environment("GODSEED_NO_PACK") == "1"
static var _node: Node = null


## Is this resource there now? Use it (not ResourceLoader.exists) for anything the pack may hold.
static func has(path: String) -> bool:
	if _simulate and in_pack(path):
		return false
	return ResourceLoader.exists(path)


static func in_pack(path: String) -> bool:
	var p := path.trim_prefix("res://")
	for g in KEEP_GLOBS:
		if p.match(g):
			return false
	for g in PACK_GLOBS:
		if p.match(g):
			return true
	return false


## True while stand-ins may show (the pack is needed and not loaded yet).
static func waiting() -> bool:
	return _simulate or (state != "" and state != "ready")


## Nodes in this group get `_on_pack_loaded()` called every time a pack is loaded (drop caches of missing files).
## A group, not stored callables: static references to lambdas outlive their objects at exit.
const GROUP := "pack_listeners"


## The pack this build needs: [sha256, bytes], or [] when it needs none.
static func wanted() -> Array:
	if not FileAccess.file_exists(VERSION_FILE):
		return []
	var parts := FileAccess.get_file_as_string(VERSION_FILE).strip_edges().split(" ")
	if parts.size() < 2 or parts[0].length() != 64:
		return []
	return [parts[0], int(parts[1])]


## On the title screen: load the pack if it is on the phone, else fetch it in the background (kept going across
## scenes; a failed fetch tries again every RETRY_S seconds and on retry()).
static func start(tree: SceneTree) -> void:
	if _node != null or state == "ready":
		return
	var w := wanted()
	if w.is_empty():
		return
	if FileAccess.file_exists(LOCAL) and FileAccess.get_sha256(LOCAL) == w[0]:
		install(LOCAL)
		return
	_node = Node.new()
	_node.name = "PackFetch"
	_node.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(_node)
	_fetch.call_deferred()


## URL, or GODSEED_PACK_URL for tests (a local server, a dead address).
static func url() -> String:
	var e := OS.get_environment("GODSEED_PACK_URL")
	return e if e != "" else URL


static func retry() -> void:
	if state == "offline" and _node != null:
		_fetch()


static func _fetch() -> void:
	if _node == null or not _node.is_inside_tree():
		return
	for c in _node.get_children():
		c.queue_free()
	var http := HTTPRequest.new()
	http.download_file = LOCAL + ".part"
	http.max_redirects = 8
	http.use_threads = true
	http.timeout = 0.0
	_node.add_child(http)
	http.request_completed.connect(_done.bind(http))
	state = "fetch"
	progress = 0.0
	if http.request(url()) != OK:
		_fail()
		return
	var t := Timer.new()
	t.wait_time = 0.25
	t.autostart = true
	t.timeout.connect(func():
		if is_instance_valid(http) and http.get_body_size() > 0:
			progress = clampf(float(http.get_downloaded_bytes()) / float(http.get_body_size()), 0.0, 1.0))
	_node.add_child(t)


static func _done(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray, _http: HTTPRequest) -> void:
	var w := wanted()
	var part := LOCAL + ".part"
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or w.is_empty() or FileAccess.get_sha256(part) != w[0]:
		push_warning("pack fetch failed: result %d, HTTP %d" % [result, code])
		DirAccess.remove_absolute(ProjectSettings.globalize_path(part))
		_fail()
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCAL))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(part), ProjectSettings.globalize_path(LOCAL))
	install(LOCAL)


static func _fail() -> void:
	state = "offline"
	if _node == null or not _node.is_inside_tree():
		return
	var t := _node.get_tree().create_timer(RETRY_S)
	t.timeout.connect(retry)


## Loads a pack file and lets everything that waits for it know. Also used by the probes with a pack they exported.
static func install(path: String) -> bool:
	# replace_files false: the scripts and settings a pack carries along never replace the app's own
	if not ProjectSettings.load_resource_pack(path, false):
		push_warning("pack did not load: " + path)
		state = "offline"
		return false
	state = "ready"
	progress = 1.0
	_simulate = false
	if _node != null:
		_node.queue_free()
		_node = null
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(GROUP, "_on_pack_loaded")
	return true


## The title screen's line ("" when there is nothing to say).
static func status_line() -> String:
	match state:
		"fetch":
			return Lang.f("Fetching the rest of the world: %d%%", [int(progress * 100.0)])
		"offline":
			return Lang.t("The rest of the world waits for a connection (tap to retry)")
		"ready":
			return ""
	return ""


## For tests: count the pack's files as missing again (as on a phone before the fetch).
static func simulate_missing(on: bool) -> void:
	_simulate = on
	state = "" if not on else "offline"
