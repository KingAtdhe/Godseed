extends SceneTree
## Pictures of every screen of the online world with a real server behind it, and the checks of lang_shots on each (cut, off the screen, too small,
## on one another; copied: that file names scripts that need the autoloads, and loading them this early breaks them). One run plays a realm on the server (an alliance, marches, letters, an attack) and then takes all sizes and languages.
##   GODSEED_PORT=7450 SHOT_DIR=out [ONLY=mail,chat] [LANGS=en,de] [SIZES2=1600x900,2000x900] [BIGS=0,1] xvfb-run -a -s "-screen 0 2000x900x24" godot --path . -s tests/probes/online_shots.gd
## (no --fixed-fps: the server's time is real)

const TOOL := "res://server/tools/local_world.sh"
var port := OS.get_environment("GODSEED_PORT") if OS.has_environment("GODSEED_PORT") else "7450"
var on: Node
var friend: Node
var foe: Node
var R: Script
var Hu: Script
var only: PackedStringArray
var g: Node
var out := OS.get_environment("SHOT_DIR")
var bad := {}
var unknown := {}
var looked := 0
var known := RegEx.create_from_string("[A-Za-z]{3}")
var stage_: Node
var hud: Node
var tag := ""


func _initialize() -> void:
	_go.call_deferred()


func tool_(args: Array) -> String:
	var o := []
	OS.execute(ProjectSettings.globalize_path(TOOL), args, o, true)
	return "".join(o).strip_edges()


func rest(secs: float, until := Callable()) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if until.is_valid() and until.call():
			return true
		await process_frame
		OS.delay_msec(4)
	return until.is_valid() and until.call()


func ask(n: Node, cmd: String, d := {}) -> Array:
	var got := []
	n.ask(cmd, d, func(ok: bool, a: Dictionary, code: String): got.append([ok, a, code]), true)
	await rest(15.0, func(): return not got.is_empty())
	if got.is_empty() or not got[0][0]:
		print("   (%s %s: %s)" % [cmd, d, got])
	return got[0] if not got.is_empty() else [false, {}, "nothing"]


func phone(n_: int) -> Node:      # another drawer for the key: another account
	OS.set_environment("GODSEED_ONLINE_URL", "ws://127.0.0.1:%s/v1/ws?p=%d" % [port, n_])
	var n: Node = load("res://scripts/net/online.gd").new()
	root.add_child(n)
	return n


func found(n: Node, name_: String, dm: String) -> void:
	var got := []
	n.found(name_, dm, func(ok: bool, _a: Dictionary, code: String): got.append([ok, code]))
	await rest(20.0, func(): return not got.is_empty() and n.me.has("mail") and n.land != null)
	print("   founded %s: %s" % [name_, got])


func raise(n: Node, id: String, to: int) -> void:
	for i in 80:
		var lv: int = R.level(n.me, id)
		if lv >= to:
			return
		if R.build_block(n.me, id, n.now()) == "":
			await ask(n, "build", {"id": id})
		await rest(0.25)


func grant(who: String, what: String) -> void:
	tool_(["admin", "grant?player=" + who.uri_encode(), what])


# ------------------------------------------------------------------------------------------------------ the realm

func _realm_online() -> void:
	print(tool_(["stop"]), " ", tool_(["start", "-seed", "7", "-bots", "10", "-think", "400ms"]))
	await found(on, "Mirabel", "ember")
	await rest(3.0)
	friend = phone(2)
	await found(friend, "Old Tomas", "verdant")
	foe = phone(3)
	await found(foe, "Varric", "umbra")
	OS.set_environment("GODSEED_ONLINE_URL", "ws://127.0.0.1:" + port)


func _grow() -> void:
	grant("Mirabel", "grain=90000&timber=90000&stone=70000&ore=9000&faith=26000&Spearmen=40&Slinger=36&Ram=4&Bowmen=22&Outrider=9")
	grant("Varric", "grain=30000&timber=30000&stone=30000&faith=2600&Militia=60&Slinger=30&Ram=8")
	grant("Old Tomas", "grain=9000&timber=9000&stone=5000")
	tool_(["admin", "speed?x=3000"])
	for e in [["sanctum", 5], ["academy", 3], ["farm", 4], ["hospital", 2], ["watchtower", 2], ["temple", 3], ["warcamp", 4], ["barracks", 3], ["embassy", 1], ["stables", 1]]:
		await raise(on, e[0], e[1])
	await raise(on, "sanctum", 10)
	await raise(foe, "sanctum", 5)
	await raise(foe, "watchtower", 3)
	await rest(100.0, func(): return not R.shielded(on.me, on.now()))      # the newcomers' three days
	tool_(["admin", "speed?x=1"])
	for w in ["Mirabel", "Varric", "Old Tomas"]:      # three days have eaten the Grain
		grant(w, "grain=60000&timber=40000&stone=30000&ore=4000&Militia=12&Slinger=8")
	await rest(1.0)
	print("   day %s, stage %d" % [on.season["day"], R.stage(on.me)])
	await ask(on, "alliance_new", {"name": "The Morning Court", "tag": "DAWN", "text": "We rise early. Help first, then ask.", "open": false})
	await ask(friend, "alliance_join", {"alliance": int(R.part(on.me, "ally").get("id", 0))})
	await ask(on, "alliance_answer", {"player": friend.account, "yes": true})
	await ask(foe, "alliance_join", {"alliance": int(R.part(on.me, "ally").get("id", 0))})
	# letters: a field, a lair, a city; a battle
	var at := Vector2i(int(on.me["who"]["q"]), int(on.me["who"]["r"]))
	tool_(["admin", "speed?x=40"])
	var lair: Array = R.nearest(on.land, at, "lair", 3)
	var node: Array = R.nearest(on.land, at, "node", 3)
	await ask(on, "march", {"kind": "hunt", "site": lair[0], "units": {"Spearmen": 30, "Slinger": 20}})
	await ask(on, "march", {"kind": "scout", "site": node[1]})
	await ask(on, "march", {"kind": "scout", "city": foe.account})
	await rest(20.0, func(): return (on.me["marches"] as Array).is_empty())
	await ask(on, "march", {"kind": "attack", "city": foe.account, "units": {"Spearmen": 30, "Slinger": 30, "Ram": 4}})
	await rest(20.0, func(): return (on.me["marches"] as Array).is_empty())
	await ask(foe, "march", {"kind": "scout", "city": on.account})
	await rest(20.0, func(): return (foe.me["marches"] as Array).is_empty())
	tool_(["admin", "speed?x=1"])
	for l in [["world", "Is the Outer Pass in the north open yet?"], ["ally", "Good morning! I need help with my Sanctum."], ["world", "Day five, they say. Bring siege, the walls there are no joke, and whoever holds the road behind it holds the whole forest."]]:
		await ask(friend, "chat", {"to": l[0], "text": l[1]})
	await ask(on, "chat", {"to": "ally", "text": "On my way."})
	await ask(foe, "chat", {"to": "world", "text": "Mirabel, sleep well tonight."})


## What moves while the pictures are taken: timers, marches, an attack on its way.
func _busy() -> void:
	for id in ["warcamp", "farm"]:
		await ask(on, "build", {"id": id})
	await ask(on, "help_ask", {"id": "warcamp"})
	await ask(on, "research", {"id": "harvest"})
	await ask(on, "train", {"type": "Spearmen", "n": 25})
	await ask(on, "train", {"type": "Bowmen", "n": 60})
	await ask(on, "train", {"type": "Outrider", "n": 12})
	await ask(friend, "build", {"id": "sanctum"})
	await ask(friend, "help_ask", {"id": "sanctum"})
	await ask(friend, "march", {"kind": "reinforce", "city": on.account, "units": {"Militia": 3, "Slinger": 2}})
	var at := Vector2i(int(on.me["who"]["q"]), int(on.me["who"]["r"]))
	var node: Array = R.nearest(on.land, at, "node", 12)
	for u in [{"Militia": 4, "Outrider": 4}, {"Slinger": 6}]:      # (the bots have been to some)
		while not node.is_empty() and not (await ask(on, "march", {"kind": "gather", "site": node.pop_back(), "units": u}))[0]:
			pass
	await ask(foe, "march", {"kind": "attack", "city": on.account, "units": {"Militia": 30, "Ram": 1}})
	tool_(["admin", "speed?x=0.02"])      # and nearly holds its breath
	await rest(1.5)


# ------------------------------------------------------------------------------------------------------ the pictures

func _want(n: String) -> bool:
	return only.is_empty() or only.has(n)


func _set_map() -> void:
	if is_instance_valid(stage_):
		stage_.queue_free()
		await process_frame
	if is_instance_valid(current_scene) and current_scene != stage_:
		current_scene.queue_free()
	stage_ = Node.new()
	stage_.name = "Stage"
	root.add_child(stage_)
	current_scene = stage_
	var c := CanvasLayer.new()
	c.layer = 0
	stage_.add_child(c)
	var pic := TextureRect.new()
	pic.texture = UiSkin.scene("title")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(pic)
	hud = Hu.new("map")
	stage_.add_child(hud)
	await rest(0.4)


func _pic(n: String, secs := 0.35) -> void:
	if not _want(n):
		return
	await rest(secs)
	var name_ := "%s_%s%s_%s" % [n, Lang.code, "_big" if GameSettings.big_text else "", "%dx%d" % [root.size.x, root.size.y]]
	if out != "":
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name_], 0.9)
	_look(name_)
	var hid := []
	if is_instance_valid(hud) and is_instance_valid(hud.page) and not hud.page.is_queued_for_deletion():
		for c in hud.get_children():
			if c != hud.cards and c is CanvasItem and c.visible:
				c.visible = false
				hid.append(c)
	_layout(name_)
	for c in hid:
		c.visible = true
	print("shot ", name_)


func _shut() -> void:
	if is_instance_valid(hud):
		for c in hud.cards.get_children():
			c.queue_free()
		hud.close_page()
		hud.close_panel()
	for n in get_nodes_in_group(UiKit.CARDS):
		n.queue_free()
	await process_frame


func _all_pages() -> void:
	var L := func(n: String) -> Script: return load("res://scripts/ui/online/online_%s.gd" % n)
	var at := Vector2i(int(on.me["who"]["q"]), int(on.me["who"]["r"]))
	var lair: int = R.nearest(on.land, at, "lair", 3)[1]
	var node: int = R.nearest(on.land, at, "node", 3)[2]
	await _set_map()
	await _pic("hud")
	hud.toast("The Outer Passes are open: the road to the Heartlands is free for everybody.")
	await _pic("toast", 0.1)
	Hu.open_site(lair)
	await _pic("lair")
	Hu.open_site(node)
	await _pic("node")
	Hu.open_site(1)
	await _pic("pass")
	Hu.compose("hunt", {"site": lair})
	await _pic("hunt")
	Hu.compose("scout", {"city": foe.account})
	await _pic("scout", 1.2)
	Hu.compose("attack", {"city": foe.account})
	await _pic("attack", 1.2)
	Hu.open_city(foe.account)
	await _pic("city", 1.2)
	Hu.open_city(friend.account)
	await _pic("friend", 1.2)
	Hu.open_city(on.account)
	await _pic("mine")
	if not (on.me["marches"] as Array).is_empty():
		Hu.open_march(int(on.me["marches"][0]["i"]))
		await _pic("march")
	if not (on.me["incoming"] as Array).is_empty():
		L.call("places").incoming(hud, on.me["incoming"][0])
		await _pic("incoming")
	await _shut()
	for t in ["train", "marches", "guests"]:
		L.call("army").open(hud, t)
		await _pic("army_" + t)
	L.call("god").open(hud)
	await _pic("god")
	L.call("mail").open(hud)
	await rest(1.0)
	await _pic("mail")
	var M: Script = L.call("mail")
	var done := {}
	for m in M.letters:
		if not done.has(m["k"]) or (m["k"] == "scout" and m["d"].has("city") and not done.has("scout_city")):
			var k: String = "scout_city" if m["k"] == "scout" and m["d"].has("city") else m["k"]
			done[k] = true
			hud.page.bag["open"] = int(m["i"])
			hud.page.redo()
			await _pic("letter_" + k)
	for t in ["members", "asks", "about", "find"]:
		L.call("alliance").open(hud, t)
		await rest(0.8)
		await _pic("alliance_" + t)
	for m in L.call("alliance").info.get("members", []):
		if int(m["id"]) == friend.account:
			L.call("alliance")._member(hud, m)
			await _pic("member")
			await _shut()
	for t in ["world", "ally"]:
		L.call("chat").open(hud, t)
		await rest(0.8)
		await _pic("chat_" + t)
	if not on.lines["ally"].is_empty():
		L.call("chat")._about(hud, {"f": friend.account, "n": "Old Tomas", "tag": "DAWN", "t": "Good morning! I need help with my Sanctum.", "i": 5, "c": "ally"})
		await _pic("line")
		await _shut()
	L.call("chat").report(hud, foe.account, "Varric")
	await _pic("report")
	await _shut()
	L.call("menu").find(hud)
	hud.page.bag["name"] = "Va"
	hud.page.bag["hits"] = [on.city_of(foe.account)] if not on.city_of(foe.account).is_empty() else []
	hud.page.redo()
	await _pic("find")
	await _shut()
	L.call("menu").open(hud)
	await _pic("menu")
	await _shut()
	L.call("menu").season(hud)
	await _pic("season")
	await _shut()
	L.call("menu").shield(hud)
	await _pic("shield")
	await _shut()
	L.call("account_card").open(hud.cards)
	await _pic("account")
	L.call("account_card")._delete(hud.cards)
	await _pic("delete")
	await _shut()
	UiKit.settings_modal(hud.cards)
	await _pic("settings")
	await _shut()
	hud._end_card("Playing on another phone", "Your account signed in on another phone. One city, one phone at a time.", "Play here", func(): pass)
	await _pic("replaced")
	await _shut()
	if _want("line_down"):
		var was: int = on.status
		on.lost_at = Time.get_ticks_msec() - 9000
		on.problem = "no_answer"
		on.retry_at = Time.get_ticks_msec() + 7600
		on.status = on.RECONNECTING
		hud._tell_line()
		await _pic("line_down", 0.3)
		on.status = was
		on.problem = ""
		on.lost_at = 0
	# the realm of somebody in no alliance yet
	if _want("lonely"):
		var ally: Variant = on.me["ally"]
		on.me["ally"] = null
		L.call("alliance").open(hud, "find")
		await rest(0.8)
		await _pic("lonely")
		L.call("alliance").open(hud, "found")
		await _pic("found")
		on.me["ally"] = ally
		await _shut()


func _gates() -> void:
	for s in ["form", "wait", "stuck"]:
		if not _want("gate_" + s):
			continue
		if is_instance_valid(stage_):
			stage_.queue_free()
		stage_ = load("res://scripts/ui/online/online_gate.gd").new()
		stage_._gone = true      # it looks, it does not leave
		root.add_child(stage_)
		current_scene = stage_
		hud = null
		stage_._state = -1
		if s == "form":
			stage_._wish = "Mirabel"
			stage_._show(1)
		elif s == "wait":
			stage_._founding = true
			stage_._show(2)
			stage_._note.text = "The world looks for free ground."
		else:
			on.problem = "no_answer"
			stage_._news = "The world does not answer."
			stage_._show(3)
			on.problem = ""
		await _pic("gate_" + s, 0.5)


func _cities() -> void:
	if not ["town", "town_card", "town_study", "town_hospital"].any(_want):
		return
	if is_instance_valid(stage_):
		stage_.queue_free()
	change_scene_to_file("res://scenes/city/OnlineCity.tscn")
	stage_ = null
	await rest(6.0, func(): return current_scene != null and current_scene.get("hud") != null)
	hud = current_scene.hud
	await _pic("town", 3.0)
	current_scene.show_building("farm")
	await _pic("town_card", 2.0)
	current_scene._open("academy")
	await _pic("town_study", 1.0)
	current_scene._open("hospital")
	await _pic("town_hospital", 1.0)


func _title_shot() -> void:
	if not _want("title"):
		return
	if is_instance_valid(stage_):
		stage_.queue_free()
	change_scene_to_file("res://scenes/ui/Title.tscn")
	hud = null
	await _pic("title", 1.0)


func _go() -> void:
	await process_frame
	on = root.get_node("Online")
	g = root.get_node("Game")
	R = load("res://scripts/net/online_rules.gd")
	Hu = load("res://scripts/ui/online/online_hud.gd")
	only = OS.get_environment("ONLY").split(",", false)
	OS.set_environment("GODSEED_ONLINE_URL", "ws://127.0.0.1:" + port)
	GameSettings.quality = "low" if OS.has_environment("LOW") else "high"
	GameSettings.auto = false
	for u in ["", "/v1/ws?p=2", "/v1/ws?p=3"]:
		OnlineAccount.forget(OnlineAccount.whole("ws://127.0.0.1:%s%s" % [port, u]))
	await _realm_online()
	await _grow()
	await _busy()
	var langs := (OS.get_environment("LANGS") if OS.has_environment("LANGS") else "en,de").split(",")
	var sizes := (OS.get_environment("SIZES2") if OS.has_environment("SIZES2") else "1600x900,2000x900").split(",")
	var bigs := (OS.get_environment("BIGS") if OS.has_environment("BIGS") else "0,1").split(",")
	for l in langs:
		Lang.use(l)
		for s in sizes:
			root.size = Vector2i(int(s.get_slice("x", 0)), int(s.get_slice("x", 1)))
			for b in bigs:
				GameSettings.big_text = b == "1"
				GameSettings.apply()
				await rest(0.3)
				await _all_pages()
				await _gates()
				await _title_shot()
				await _cities()
	for n in [on, friend, foe]:
		n.stop()
	print(tool_(["stop"]))
	print("online_shots: %d texts looked at, %d found" % [looked, bad.size()])
	quit()


# ------------------------------------------------------------------------------------------------------ the checks (lang_shots.gd)

func _look(n: String) -> void:
	var view := root.get_visible_rect().grow(2.0)
	for c in root.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is Button) or c.text == "" or c.modulate.a < 0.05:
			continue
		looked += 1
		var shown: String = c.atr(c.text) if c.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else c.text
		if c is OptionButton:
			shown = c.atr(c.get_item_text(c.selected)) if c.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else c.get_item_text(c.selected)
		if OS.has_environment("DUMP"):
			print("TEXT %s %s @%d" % [n, shown.c_escape(), c.get_theme_font_size("font_size")])
		var r: Rect2 = c.get_global_rect()
		var scroll := false
		var p: Node = c.get_parent()
		while p != null:
			scroll = scroll or p is ScrollContainer
			p = p.get_parent()
		if not view.encloses(r) and not (scroll and r.position.x >= view.position.x and r.end.x <= view.end.x):
			_bad("OFF", n, shown, "%s" % r)
		# text over the bottom of the card or panel it sits in
		var box: Node = c.get_parent()
		while box != null and not (box is Button or box is PanelContainer or box is ScrollContainer):
			box = box.get_parent()
		if box is Button and c is Label and r.end.y > (box as Control).get_global_rect().end.y - 6.0:
			_bad("LOW", n, shown, "ends %d, the card %d" % [r.end.y, (box as Control).get_global_rect().end.y])
		var up: Node = c.get_parent()   # the card or panel round it
		while up != null and not up is PanelContainer:
			up = up.get_parent()
		if up != null:
			var ur: Rect2 = (up as Control).get_global_rect().grow(1.0)
			if r.position.x < ur.position.x or r.end.x > ur.end.x or (not scroll and (r.position.y < ur.position.y or r.end.y > ur.end.y)):
				_bad("SPILL", n, shown, "%s out of %s" % [r, ur])
		var f: Font = c.get_theme_font("font")
		var fs: int = c.get_theme_font_size("font_size")
		var need := 0.0
		if c.autowrap_mode == TextServer.AUTOWRAP_OFF:
			for line in shown.split("\n"):
				need = maxf(need, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		else:   # the longest word must fit
			for word in shown.replace("\n", " ").split(" "):
				need = maxf(need, f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var room: float = c.size.x
		if c is Button:
			var sb: StyleBox = c.get_theme_stylebox("normal")
			room -= sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)
			if c.icon != null and c.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT:
				var iw := float(c.get_theme_constant("icon_max_width"))
				var ih: float = c.size.y - sb.get_margin(SIDE_TOP) - sb.get_margin(SIDE_BOTTOM)   # an expanded icon fills the height inside the margins
				var ew: float = ih * c.icon.get_width() / maxf(1.0, c.icon.get_height()) if c.expand_icon else minf(c.icon.get_width(), c.size.y)
				room -= (iw if iw > 0.0 else ew) + c.get_theme_constant("h_separation")
			if c is OptionButton:
				room -= 24.0
		var x := c.get_parent().get_node_or_null("X") as Control   # a painted strip: the words end before its X
		if x != null and x != c and c is Label:
			var room2 := x.get_global_rect().position.x - r.position.x - 30.0
			if need > room2 and c.autowrap_mode == TextServer.AUTOWRAP_OFF:
				_bad("HEAD", n, shown, "needs %d, has %d (font %d)" % [need, room2, fs])
		if need > room + 3.0:
			_bad("CUT", n, shown, "needs %d, has %d (font %d)" % [need, room, fs])
		if Lang.code == Lang.PSEUDO:
			var rest := RegEx.create_from_string("‹[^‹›]*›").sub(shown, "", true)
			while rest.contains("‹") and rest != RegEx.create_from_string("‹[^‹›]*›").sub(rest, "", true):
				rest = RegEx.create_from_string("‹[^‹›]*›").sub(rest, "", true)
			if known.search(rest) != null and not unknown.has(shown):
				unknown[shown] = n
				print("UNKNOWN  %s: %s" % [n, shown.left(160).c_escape()])
		# letters the font has not
		for ch in shown:
			if ch.unicode_at(0) > 126 and not f.has_char(ch.unicode_at(0)) and not ThemeDB.fallback_font.has_char(ch.unicode_at(0)) and not unknown.has("glyph " + ch):
				unknown["glyph " + ch] = n
				print("GLYPH  %s: no letter for %s (%x)" % [n, ch, ch.unicode_at(0)])


func _bad(kind: String, n: String, t: String, why: String) -> void:
	var k := kind + (n if kind in ["OVER", "TOAST"] else "") + t
	if not bad.has(k):
		bad[k] = true
		print("%s  %s: '%s' %s" % [kind, n, t.left(90).c_escape(), why])


func _w() -> Node:
	return current_scene




func _layout(n: String) -> void:
	var top: Node = root
	for c in root.find_children("*", "ColorRect", true, false):   # a card is open: only what is on it counts
		if c.is_visible_in_tree() and not c.is_queued_for_deletion() and c.get_child_count() > 0 and c.get_child(0) is CenterContainer:
			top = c
	var btns: Array = []
	for c in top.find_children("*", "BaseButton", true, false):
		if not c.is_visible_in_tree() or c.modulate.a < 0.05:
			continue
		var clip := false
		var p: Node = c.get_parent()
		while p != null and not clip:   # scrolled out of sight
			clip = p is ScrollContainer and not p.get_global_rect().grow(2.0).encloses(c.get_global_rect())
			p = p.get_parent()
		if clip:
			continue
		btns.append(c)
		if c.size.x < 59.5 or c.size.y < 55.5:
			_bad("SMALL", n, _said(c), "%s" % c.size)
		if not root.get_visible_rect().grow(1.0).encloses(c.get_global_rect()):
			_bad("OFF", n, _said(c), "%s" % c.get_global_rect())
	for i in btns.size():
		for j in range(i + 1, btns.size()):
			var x: Rect2 = btns[i].get_global_rect().intersection(btns[j].get_global_rect())
			if btns[i].is_ancestor_of(btns[j]) or btns[j].is_ancestor_of(btns[i]):   # Go stands in the mission tracker
				continue
			if x.size.x > 3.0 and x.size.y > 3.0:
				_bad("OVER", n, "%s / %s" % [_said(btns[i]), _said(btns[j])], "%s" % x)
	for name in ["_panel", "_card"]:
		var pn = _w().get(name) if _w() else null
		if pn is Control and pn.is_visible_in_tree():
			var pr: Rect2 = pn.get_global_rect()
			if OS.has_environment("SIZES"):
				print("panel %s, room %s asked %s, holds %s" % [pn.size, pn.get_child(0).size, pn.get_child(0).custom_minimum_size, pn.get_child(0).get_child(0).get_combined_minimum_size()])
				for c in pn.get_child(0).get_child(0).get_children():
					print("   %s %s %s" % [c.get_class(), c.size, c.get_combined_minimum_size()])
			for b in btns:
				if not pn.is_ancestor_of(b) and top == root and pr.intersection(b.get_global_rect()).get_area() > 60.0:
					_bad("OVER", n, "panel / " + _said(b), "%s" % pr.intersection(b.get_global_rect()))
			for c in pn.get_children():
				if c is ScrollContainer and c.get_child_count() > 0:
					var need: float = c.get_child(0).get_combined_minimum_size().y
					if need > c.size.y + 1.0:
						print("SCROLLS  %s: %d of %d" % [n, need, c.size.y])
	var t = _w().get("_toast") if _w() else null
	if t is Label and t.modulate.a > 0.3 and t.text != "":
		var tr: Rect2 = t.get_global_rect()
		var sb: StyleBox = t.get_theme_stylebox("normal")
		if tr.size.y > tr.size.x * 0.62:
			_bad("TOAST", n, t.text, "narrow and tall, %s" % tr.size)
		if not root.get_visible_rect().encloses(tr):
			_bad("TOAST", n, t.text, "off the screen %s" % tr)
		if t.get_line_count() * t.get_line_height() + sb.get_minimum_size().y > tr.size.y + 1.0:
			_bad("TOAST", n, t.text, "%d lines over its frame %s" % [t.get_line_count(), tr.size])
		for b in btns:
			if tr.intersection(b.get_global_rect()).get_area() > 60.0:
				_bad("TOAST", n, t.text, "on %s %s" % [_said(b), tr.intersection(b.get_global_rect())])


func _said(c: Control) -> String:
	return "%s '%s'" % [c.name, String(c.get("text") if c.get("text") != null else "").left(30).c_escape()]
