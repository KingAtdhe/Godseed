class_name MissionCard
extends RefCounted
## The Missions tab (22 Dec 2026, ux; Saba: "a mission tab: touched, it takes you to the next mission; done, it rewards
## you; then, if you have the requirements, the next one starts"). The button in the right-hand column of the world map
## and the city (a thin progress bar on it, a badge when a mission waits to be claimed, the day or need it waits for),
## its hold card, the card it opens (chapter, mission, progress, reward with icons, one big Go / Claim button) and the
## toasts when a waiting mission starts or a mission is done. The rules are Missions (scripts/game/missions.gd).
## A scene that shows the tab gives: `_modal(title, width, head) -> VBoxContainer` (a card over the screen whose
## backdrop the Android back closes), `mission_go(go: Dictionary)` (takes the player there) and `_show_toast(text)`.
## Names Game, so only scenes may use it (like Details).

const WIDTH := 900
## Where Go took the player last (probes): {"to": .., "building" / "site" / "panel": ..}.
static var went := {}
## A Go that needs the other scene: the world map or the city does it when it opens.
static var pending := {}
## The mission as the toasts last saw it: "id|running|done" ("" = not looked yet).
static var _seen := ""
static var claims := 0     # probes


# ------------------------------------------------------------------------------------------------------ the button

## The tracker under the god's plate (round 50; it was a button among eleven): the mission's name, its progress and Go or Claim.
## A tap on it opens the card, Go goes there at once. `host` is the scene.
const W := 326.0
const H := 92.0

static func tracker(parent: Node, host: Node) -> Button:
	var b := Button.new()
	b.name = "Missions"
	b.set_meta("bare", true)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(W, H)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, UiSkin.panel("panel", 12.0) if st != "pressed" else UiSkin.panel("panel", 12.0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func(): open(host))
	var ic := UiKit.picture(Icons.res("ui_banner"), 50.0)
	ic.name = "Icon"
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2(8, 8)
	ic.size = Vector2(50, 50)
	b.add_child(ic)
	var title := Label.new()
	title.name = "Title"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.position = Vector2(62, 8)
	title.size = Vector2(W - 62.0 - 86.0, 52)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("line_spacing", -4)
	title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.82))
	b.add_child(title)
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.position = Vector2(14, 62)
	bar.size = Vector2(W - 100.0, 18)
	bar.custom_minimum_size = Vector2(0, 18)
	b.add_child(bar)
	var need := Label.new()   # "3 / 10", or what the chain waits for ("Day 15")
	need.name = "Need"
	need.mouse_filter = Control.MOUSE_FILTER_IGNORE
	need.position = Vector2(14, 57)
	need.size = Vector2(W - 100.0, 26)
	need.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	need.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	need.add_theme_font_size_override("font_size", 19)
	need.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	need.add_theme_constant_override("outline_size", 7)
	b.add_child(need)
	var go := Button.new()
	go.name = "Act"
	go.text = ""
	go.set_meta("bare", true)
	go.set_meta("primary", true)
	go.clip_text = true      # the plate keeps its size, the letters give way
	go.focus_mode = Control.FOCUS_NONE
	go.add_theme_font_size_override("font_size", 23)
	go.custom_minimum_size = Vector2(76, 70)
	go.position = Vector2(W - 84.0, 10)
	go.size = Vector2(76, 70)
	UiKit.tight_plate(go, true)
	b.add_child(go)
	go.pressed.connect(func():
		var cur := Missions.current(Game)
		if cur["done"]:   # what it paid, and the next one, on the card
			_claim(host, open(host))
		elif cur["id"] != "" and cur["waiting"] == "":
			went = cur["go"].duplicate()
			host.get_tree().create_timer(0.08).timeout.connect(host.mission_go.bind(cur["go"]))
		else:
			open(host))
	HoldCard.on(b, details)
	parent.add_child(b)
	refresh(b)
	return b


## Brings the tracker up to date (the scenes call it twice a second and on every change).
static func refresh(b: Button) -> void:
	if b == null or not is_instance_valid(b):
		return
	b.visible = Game.tut < 0   # like Rites, Mail and the event: not during the first lessons
	if not b.visible:
		return
	var cur := Missions.current(Game)
	var running: bool = cur["id"] != "" and cur["waiting"] == ""
	var bar := b.get_node("Bar") as ProgressBar
	bar.max_value = maxi(1, int(cur["need"])) if running else 1
	bar.value = int(cur["have"]) if running else 0
	# the button first: a long word ("Abholen") takes the picture's place, the name what is left
	var go := b.get_node("Act") as Button
	var word := "Claim" if cur["done"] else ("Go" if running else "Open")
	var gf := UiKit.display_font_kept()
	var fs2 := 23
	while fs2 > 17 and gf.get_string_size(Lang.t(word), HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x > 58.0:
		fs2 -= 1
	var gw := clampf(ceilf(gf.get_string_size(Lang.t(word), HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x) + 20.0, 76.0, 124.0)
	while fs2 > 11 and gf.get_string_size(Lang.t(word), HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x > gw - 18.0:
		fs2 -= 1
	if go.text != word or go.size.x != gw:
		go.text = word
		go.add_theme_font_size_override("font_size", fs2)
		go.custom_minimum_size.x = gw
		go.size.x = gw
		go.position.x = W - gw - 8.0
	var wide := gw > 92.0
	(b.get_node("Icon") as Control).visible = not wide
	bar.size.x = W - gw - 24.0
	var words := Lang.t(cur["title"]) if cur["id"] != "" else Lang.t("Missions")
	var title := b.get_node("Title") as Label
	if title.text != words or title.get_meta("wide", false) != wide:
		title.text = ""
		title.set_meta("wide", wide)
		title.position.x = 14.0 if wide else 62.0
		title.size.x = W - title.position.x - gw - 12.0
		var f := title.get_theme_font("font")
		var fs := 22   # two lines, smaller letters for a long name
		var longest := ""
		for wd in words.split(" "):
			longest = wd if wd.length() > longest.length() else longest
		while fs > 14 and (f.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, title.size.x, fs).y > 2.0 * ceilf(f.get_height(fs)) + 1.0 \
				or f.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > title.size.x - 2.0):
			fs -= 1
		title.add_theme_font_size_override("font_size", fs)
		title.text = words       # after its letters: a long name in the last one's large ones made it three lines tall, for good
		title.size.y = 52.0
	var need := b.get_node("Need") as Label
	need.size.x = W - gw - 24.0
	need.text = "%s / %s" % [Lang.group(int(cur["have"])), Lang.group(int(cur["need"]))] if running else short_need(cur)
	need.add_theme_color_override("font_color", Color.WHITE if running else Color(1.0, 0.82, 0.55))
	Hud.badge(b, "!" if cur["done"] else "", true, Vector2(W - 30.0, -12.0))


## What the chain waits for, in a word or two for the button ("Day 15", "Sanctum 12"); "" when it does not wait.
static func short_need(cur: Dictionary) -> String:
	if cur["id"] == "":
		return Lang.t("All done") if Game.tut < 0 else ""
	if cur["waiting"] == "":
		return ""
	var req: Dictionary = {}
	for d in Missions.CHAIN:
		if d["id"] == cur["id"]:
			req = d.get("req", {})
	if int(req.get("day", 0)) > Game.day:
		return Lang.f("Day %d", int(req["day"]))
	if int(req.get("sanctum", 0)) > Game.level("sanctum"):
		return Lang.f("Sanctum %d", int(req["sanctum"]))
	if int(req.get("stage", 0)) > Game.stage():
		return Lang.t(UnitDefs.STAGES[int(req["stage"])])
	return ""


## The button's hold card.
static func details() -> Dictionary:
	var cur := Missions.current(Game)
	var lines: Array = ["Your god's missions, one at a time. Tap for the mission: Go takes you there, Claim takes the reward and the next one starts."]
	var stats := []
	if cur["id"] != "":
		stats.append(["Chapter", Lang.f("%d of %d: %s", [int(cur["chapter"]), int(cur["chapters"]), cur["chapter_title"]])])
		stats.append(["Mission", Lang.f("%d of %d", [int(cur["index"]), int(cur["count"])])])
		lines.push_front(cur["title"])
		if cur["waiting"] != "":
			stats.append(["Opens", cur["waiting"]])
		else:
			stats.append(["Done", Lang.f("%d of %d", [int(cur["have"]), int(cur["need"])])])
		lines.append(Lang.f("Pays: %s.", cur["reward_text"]))
	else:
		lines.append(cur["waiting"])
	return {"title": "Missions", "icon": Icons.res("ui_banner"), "stats": stats, "lines": lines,
			"good": Lang.t("Done: claim the reward.") if cur["done"] else ""}


# ------------------------------------------------------------------------------------------------------ the toasts

## Toasts when a waiting mission starts by itself and when the running one is done (once each). Scenes call it once
## a second; the first look after a start only remembers.
static func watch(host: Node) -> void:
	if not Game.playing:
		return
	var cur := Missions.current(Game)
	_follow(host, cur)
	var key := _key(cur)
	if Game.tut >= 0:   # the first mission waits for the first lessons: its toast comes as they end
		_seen = key
		return
	if _seen == "" or key == _seen:
		_seen = key
		return
	var old := _seen.split("|")
	_seen = key
	if cur["id"] == "":
		return
	if cur["done"] and not (old[0] == cur["id"] and old[2] == "1"):
		host._show_toast(Lang.f("Mission done: %s. Claim it in Missions.", cur["title"]))
		SfxBus.soft("order_done")   # gives way to a Saga moment's own sound
	elif cur["waiting"] == "" and not cur["done"] and old[0] == cur["id"] and old[1] == "0":
		host._show_toast(Lang.f("A new mission: %s", cur["title"]))
		SfxBus.soft("saga_step")


## The open card follows the realm: a mission done, begun or a step on, the day's Behemoth back. (It kept "Go" on a done
## mission and "slain" after midnight until it was closed; QA 23 Dec 2026.)
static func _follow(host: Node, cur: Dictionary) -> void:
	for back in host.get_tree().get_nodes_in_group(&"mission_card"):
		var box := back.get_meta("card_box", null) as VBoxContainer
		if back.is_queued_for_deletion() or box == null or box.get_meta("shown", "") == _shown(cur):
			continue
		var b := box.find_child("Main", true, false) as Button
		if b == null or not b.button_pressed and not b.is_pressed():   # (not under a finger)
			_fill(host, box, box.get_meta("done_now", ""))


static func _shown(cur: Dictionary) -> String:
	return "%s|%d|%s" % [_key(cur), int(cur["have"]), Game.behemoth_down()]


static func _key(cur: Dictionary) -> String:
	return "%s|%d|%d" % [cur["id"], 1 if cur["waiting"] == "" else 0, 1 if cur["done"] else 0]


# ------------------------------------------------------------------------------------------------------ the card

## Opens the mission card over the scene (`host._modal`). Returns its box.
static func open(host: Node, done_now: String = "") -> VBoxContainer:
	var box: VBoxContainer = host._modal("", WIDTH)
	box.name = "MissionCard"
	box.get_meta("backdrop").set_meta("card_box", box)
	box.get_meta("backdrop").add_to_group(&"mission_card")   # Sfx: the god's words stand here, no subtitle meanwhile
	box.add_theme_constant_override("separation", 12)
	box.get_child(0).visible = false   # (the modal's own title: the card draws its own strip)
	_fill(host, box, done_now)
	return box


## (Re)fills the card: the chapter strip, the god's line, the mission, its progress, the reward and the button.
## `done_now`: the claim just made ("mission" / "chapter" / "chain") and its message, as "sound|message".
static func _fill(host: Node, box: VBoxContainer, done_now: String) -> void:
	for i in range(box.get_child_count() - 1, 0, -1):   # keep the modal's hidden title
		var c := box.get_child(i) as Control
		c.visible = false   # (out of the layout now, freed at the frame's end: the pressed button's tween ends with it)
		c.name = "old%d" % i
		c.queue_free()
	var cur := Missions.current(Game)
	box.set_meta("shown", _shown(cur))
	box.set_meta("done_now", done_now)
	var big := done_now.get_slice("|", 0) in ["chapter", "chain"]
	var w := float(WIDTH) - 110.0
	var head: String = cur["chapter_title"] if cur["id"] != "" else Lang.t("Missions")
	if big:   # a chapter's end: its own strip, the victory painting
		head = Lang.t("Chapter complete!") if done_now.get_slice("|", 0) == "chapter" else Lang.t("Every mission of the Age is done!")
	var strip := UiSkin.header(box, head, "victory" if big else "rites", 32, 96.0)
	strip.name = "Head"
	UiKit.shrink(strip, w - 170.0)   # clear of the X and the strip's margins
	if cur["id"] != "" and not big:   # "Chapter 1 of 10" small over the chapter's title: in one line it ran to the X
		var num := UiKit.label(strip.get_parent(), Lang.f("Chapter %d of %d", [int(cur["chapter"]), int(cur["chapters"])]), 21, Color(1.0, 0.93, 0.8))
		num.name = "Chapter"
		num.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.95))
		num.add_theme_constant_override("outline_size", 8)
		num.size_flags_vertical = Control.SIZE_FILL
		var up := StyleBoxEmpty.new()
		up.content_margin_left = 24.0
		up.content_margin_top = 12.0
		num.add_theme_stylebox_override("normal", up)
		strip.get_theme_stylebox("normal").content_margin_top = 26.0
	UiKit.close_x(strip, func(): UiKit.close_modal(box))
	if done_now != "":
		var got := UiKit.label(box, done_now.get_slice("|", 1), 24, Color(0.75, 1.0, 0.7))
		got.name = "Got"
		got.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		got.custom_minimum_size = Vector2(w, 0)
		got.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if cur["id"] == "":   # the chain of this Age is finished
		var l := UiKit.label(box, cur["waiting"], 26)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(w, 0)
		_big_button(box, "Close", func(): UiKit.close_modal(box))
		return
	if big:   # the next chapter begins: its title over its line
		var nt := UiKit.label(box, Lang.f("Chapter %d of %d: %s", [int(cur["chapter"]), int(cur["chapters"]), cur["chapter_title"]]),
				28, UiKit.GOLD, true)
		nt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nt.custom_minimum_size = Vector2(w, 0)
		UiKit.shrink(nt, w)
	_speak(cur, 2.0 if big else 0.6)   # after the chapter's horn (1.7 s) or the card's own sound
	var lrow := HBoxContainer.new()
	lrow.name = "LineRow"
	lrow.add_theme_constant_override("separation", 10)
	box.add_child(lrow)
	var lw := w
	if SfxBus.has_chapter(Game.domain, int(cur["chapter"])):   # tap the words: he says them again
		var horn := UiKit.picture(Icons.res("ui_horn"), 34)
		horn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lrow.add_child(horn)
		lw -= 44.0
		lrow.mouse_filter = Control.MOUSE_FILTER_STOP
		lrow.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and not (HoldCard.current != null and HoldCard.current.held) \
					and Rect2(Vector2.ZERO, lrow.size).has_point(e.position):
				SfxBus.chapter(Game.domain, int(cur["chapter"]), 0.0))
		HoldCard.on(lrow, {"title": cur["chapter_title"], "icon": Icons.res("ui_horn"), "lines": ["Tap the words to hear your god say them again."]})
	var line := UiKit.label(lrow, cur["chapter_text"], 22, Color(0.86, 0.8, 0.68))
	line.name = "Line"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(lw, 0)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var n := UiKit.label(box, Lang.f("Mission %d of %d", [int(cur["index"]), int(cur["count"])]), 20, Color(0.7, 0.68, 0.62))
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title := UiKit.label(box, cur["title"], 30, UiKit.GOLD, true)
	title.name = "Title"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(w, 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var text := UiKit.label(box, cur["text"], 23, Color(0.9, 0.88, 0.84))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(w, 0)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if cur["waiting"] != "":   # it waits: what for, and the button only closes
		var wrow := HBoxContainer.new()
		wrow.alignment = BoxContainer.ALIGNMENT_CENTER
		wrow.add_theme_constant_override("separation", 10)
		box.add_child(wrow)
		wrow.add_child(UiKit.picture(Icons.res("ui_lock"), 36))
		var wl := UiKit.label(wrow, cur["waiting"], 25, Color(1.0, 0.78, 0.5))   # "Opens on day 15 of the Age."
		wl.name = "Waiting"
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wl.custom_minimum_size = Vector2(minf(w - 50.0, 760.0), 0)
		_rewards(box, cur, w)
		_big_button(box, "Close", func(): UiKit.close_modal(box))
		return
	var prow := HBoxContainer.new()   # the progress bar, have / need on it
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(prow)
	var bar := ProgressBar.new()
	bar.name = "Progress"
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(minf(w, 620.0), 40)
	bar.max_value = maxi(1, int(cur["need"]))
	bar.value = int(cur["have"])
	prow.add_child(bar)
	var pl := Label.new()
	pl.name = "Count"
	pl.text = Lang.f("%d / %d", [int(cur["have"]), int(cur["need"])])
	pl.set_anchors_preset(Control.PRESET_FULL_RECT)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pl.add_theme_font_size_override("font_size", 22)
	pl.add_theme_color_override("font_outline_color", Color.BLACK)
	pl.add_theme_constant_override("outline_size", 6)
	bar.add_child(pl)
	_rewards(box, cur, w)
	if cur["done"]:
		_big_button(box, "Claim", func(): _claim(host, box))
	else:
		_big_button(box, "Go", func():
			UiKit.close_modal(box)
			went = cur["go"].duplicate()
			# after the press's own little animation: a scene change in the middle of it leaves its tween orphaned
			host.get_tree().create_timer(0.08).timeout.connect(host.mission_go.bind(cur["go"])))


## The god speaks the line of a chapter that the card shows for the first time in this Age: once, remembered in the save
## as it begins (with the sound off too: the words were there to read). Without a recording nothing is remembered.
static func _speak(cur: Dictionary, delay: float) -> void:
	var ch := int(cur["chapter"])
	var m: Dictionary = Game.missions
	if Game.tut >= 0 or ch <= int(m.get("said", 0)):
		return
	SfxBus.chapter(Game.domain, ch, delay, func(): m["said"] = ch)


static func _big_button(box: VBoxContainer, text: String, cb: Callable) -> Button:
	var cc := CenterContainer.new()
	box.add_child(cc)
	var b := UiKit.button(cc, text, cb, 420, 84)
	b.name = "Main"
	return b


## The reward as pictures and numbers (the chapter's gifts too on its last mission).
static func _rewards(box: VBoxContainer, cur: Dictionary, w: float) -> void:
	var head := UiKit.label(box, "Reward and the chapter's gifts" if cur["chapter_end"] else "Reward", 20, Color(0.7, 0.68, 0.62))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var flow := HFlowContainer.new()
	flow.name = "Reward"
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.custom_minimum_size = Vector2(w, 0)
	flow.add_theme_constant_override("h_separation", 22)
	flow.add_theme_constant_override("v_separation", 6)
	box.add_child(flow)
	HoldCard.on(flow, {"title": "Reward", "icon": Icons.res("ui_check"), "lines": [Lang.f("Pays: %s.", cur["reward_text"])]})
	var r: Dictionary = cur["reward"]
	var items := []
	for k in Missions.RES:
		if int(r.get(k, 0)) > 0:
			items.append([Icons.res(k), Lang.group(int(r[k]))])
	if int(r.get("ichor", 0)) > 0:
		items.append([Icons.res("ichor"), Lang.group(int(r["ichor"]))])
	if int(r.get("sigils", 0)) > 0:
		items.append([Icons.res("ui_sigil"), Lang.group(int(r["sigils"]))])
	if int(r.get("relics", 0)) > 0:
		items.append([Icons.res("ui_relic"), Lang.group(int(r["relics"]))])
	for k in Missions.SPEEDUP_NAME:
		if int(r.get(k, 0)) > 0:
			items.append([Icons.res("speedup"), Lang.f("%d x %s", [int(r[k]), Lang.t(Missions.SPEEDUP_NAME[k])])])
	if r.has("champion"):
		if String(r["champion"]) != "":
			items.append([Icons.portrait(r["champion"]), Lang.t(UnitDefs.CHAMPIONS[r["champion"]]["name"])])
		else:   # every champion of that kind is yours: Sigils instead
			items.append([Icons.res("ui_sigil"), str(Missions.ALL_OWNED)])
	if String(r.get("banner", "")) != "":
		items.append([Icons.res("ui_banner"), Lang.t(Missions.BANNERS[0][1])])
	for it in items:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 6)
		flow.add_child(cell)
		if it[0] != null:
			cell.add_child(UiKit.picture(it[0], 40))
		var l := UiKit.label(cell, it[1], 24, Color(1.0, 0.95, 0.85))
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.auto_translate = false


## Claim: pays (Missions.claim), the sound and the toast, then the card shows the next mission at once.
static func _claim(host: Node, box: VBoxContainer) -> void:
	var got := Missions.claim(Game)
	if got[0] == "":
		return
	claims += 1
	match got[1]:
		"chapter":
			SfxBus.soft("claim")   # the chapter's horn instead of the chime, not both at once
			SfxBus.cue("deed", true)
		"chain":
			SfxBus.soft("claim")
			SfxBus.cue("saga_end", true)
		_:
			SfxBus.soft("claim")   # (a reward's Faith can raise the god: his chime then)
	_seen = _key(Missions.current(Game))   # the next one started with the claim: no toast for it
	host._show_toast(got[0])
	_fill(host, box, "%s|%s" % [got[1], got[0]])
	if got[1] != "mission" and not GameSettings.reduce_motion:   # a chapter's end: the card glows up once
		var card := box.get_parent() as Control
		card.pivot_offset = card.size * 0.5
		card.modulate = Color(1.6, 1.4, 0.9)
		card.scale = Vector2(1.04, 1.04)
		var tw := card.create_tween().set_parallel()
		tw.tween_property(card, "modulate", Color.WHITE, 0.8)
		tw.tween_property(card, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------------------------------------------ Go

## The place on the map a mission's Go points at: of that kind and at least that level, the nearest to the city among
## those your marches can reach (beyond a Pass you hold), not yet beaten or held; a Saga event where it is now. {} =
## none on the map now.
static func find_site(sites: Array, go: Dictionary, home: Vector2) -> Dictionary:
	var kind: String = go.get("site", "lair")
	var lv := int(go.get("level", 0))
	var heart := false
	var shrine := false
	for s in sites:
		if s["kind"] == "pass" and Game.held(s["id"]):
			heart = heart or int(s["tier"]) == 1
			shrine = shrine or int(s["tier"]) == 2
	var best := {}
	var best_score := INF
	for s in sites:
		var id: String = s["id"]
		var fresh := true   # still to do (alive, not held)
		match kind:
			"caravan", "siege":
				if Saga.event_at(Game, id) != kind:
					continue
			"vault":
				if s["kind"] != "ruin" or not Game.site_state(id)["alive"] or not Saga.vault_open(Game, id):
					continue
			"city":
				if s["kind"] != "city" or int(s.get("team", 0)) == 0:
					continue
				fresh = Game.site_state(id)["alive"]
			"gate":
				if s["kind"] != "gate" and not (s["kind"] == "heart" and Game.gates_held() >= 2):   # the Heart counts too
					continue
				fresh = not Game.held(id)
			"pass", "shrine":
				if s["kind"] != kind or int(s.get("level", 0)) < lv or (kind == "pass" and Saga.collapsed(id)):
					continue
				fresh = not Game.held(id)
			"lair":   # at the level it fights at now (the Tide, a Hollow wave), as the mission counts it
				if s["kind"] != "lair":
					continue
				var at := Saga.lair_level(Game, id, int(s.get("level", 1)))
				fresh = Game.site_state(id)["alive"]
				if at < lv:   # none high enough: the strongest there is, last
					if not fresh:
						continue
					fresh = false
			"behemoth":   # in its own lair (down until tomorrow once beaten), or one that wanders now
				var wander := Saga.event_at(Game, id) == "wander"
				if s["kind"] != kind and not wander:
					continue
				fresh = wander or Game.site_state(id)["alive"]
			_:
				if s["kind"] != kind or int(s.get("level", 0)) < lv:
					continue
				fresh = Game.site_state(id)["alive"]
		var ring := WorldGen.ring_of(s["pos"])
		var reach := ring == "outer" or (ring == "heart" and heart) or (ring in ["shrine", "godwell"] and heart and shrine)
		var score: float = (s["pos"] as Vector2).distance_to(home) + (0.0 if fresh else 5000.0) + (0.0 if reach else 2000.0)
		if kind == "lair" and Saga.lair_level(Game, id, int(s.get("level", 1))) < lv:
			score += 20000.0 - 1000.0 * Saga.lair_level(Game, id, int(s.get("level", 1)))
		if s["kind"] == "heart":   # its guardians are the strongest: a Gate first while one is left
			score += 1000.0
		if score < best_score:
			best_score = score
			best = s
	return best
