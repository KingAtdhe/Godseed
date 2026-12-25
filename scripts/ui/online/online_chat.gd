class_name OnlineChat
extends RefCounted
## Talking: the world's channel and the alliance's, with block and report on every line. The server keeps the last 50 lines for a phone that
## opens the chat, and pushes the world's lines only while it is on the screen.

const WHY := ["Insults or hate", "Threats", "Spam", "Cheating", "A bad name", "Something else"]


static func open(h: OnlineHud, channel := "", draft := "") -> void:
	if channel == "":
		channel = "ally" if not OnlineRules.part(Online.me, "ally").is_empty() else "world"
	var p := OnlinePage.open(h, "Chat", "mail", _fill, [], [["world", "World", "ui_godwell"], ["ally", "Alliance", "ui_banner"]], channel, {"draft": draft})
	var again := func(c: String):
		if is_instance_valid(p) and c == p.tab:
			_lines(p)
	Online.chat_changed.connect(again)
	p.tree_exiting.connect(func():
		Online.chat_changed.disconnect(again)
		Online.close_chat())
	if Online.blocked.is_empty():
		Online.ask_blocked()


static func _fill(p: OnlinePage) -> void:
	Online.open_chat(p.tab)
	if p.tab == "ally" and OnlineRules.part(Online.me, "ally").is_empty():
		Online.close_chat()
		OnlineKit.empty(p.box, "ui_banner", "You are in no alliance yet.", p.w)
		var c := CenterContainer.new()
		p.box.add_child(c)
		UiKit.button(c, "Find an alliance", func(): OnlineAlliance.open(p.hud), 420, 78).set_meta("primary", true)
		return
	p.column(66.0 + 10.0, 4)
	_lines(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.box.add_child(row)
	var e := OnlineKit.field(row, "Write to everybody ..." if p.tab == "world" else "Write to your alliance ...", 200, p.w - 230.0)
	e.name = "Say"
	e.text = String(p.bag.get("draft", ""))
	e.caret_column = e.text.length()
	e.text_changed.connect(func(t: String): p.bag["draft"] = t)
	var send := func():
		var t := e.text.strip_edges()
		if t == "":
			return
		e.text = ""
		p.bag["draft"] = ""
		Online.ask("chat", {"to": p.tab, "text": t}, func(ok: bool, _d: Dictionary, _c: String):
			if not ok and is_instance_valid(e) and e.text == "":      # the words are not lost
				e.text = t
				p.bag["draft"] = t)
	e.text_submitted.connect(func(_t: String): send.call())
	OnlineKit.act(row, "Send", send, 220.0, true, "ui_check", 66.0, 25)


static func _lines(p: OnlinePage) -> void:
	if p.body == null or not is_instance_valid(p.body):
		return
	var sc := p.scroll
	var bar := sc.get_v_scroll_bar()
	var low := bar.max_value - bar.page - sc.scroll_vertical < 60.0 or p.body.get_child_count() == 0
	for c in p.body.get_children():
		p.body.remove_child(c)
		c.queue_free()
	var l: Array = Online.lines[p.tab]
	var w := p.w - 14.0
	if l.is_empty():
		OnlineKit.empty(p.body, "ui_horn", "Nobody has spoken yet. Say hello.", w)
	for x in l:
		_line(p, x, w)
	if low:
		_to_foot(sc)


static func _to_foot(sc: ScrollContainer) -> void:
	for i in 3:
		await sc.get_tree().process_frame
		if not is_instance_valid(sc) or not sc.is_inside_tree():
			return
	sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)


static func _line(p: OnlinePage, x: Dictionary, w: float) -> void:
	var mine := int(x["f"]) == Online.account
	var b := Button.new()
	b.set_meta("bare", true)
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, UiSkin.tray("row_gold", 0, 0, Color(1, 1, 1, 0.35)) if mine else StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed", UiSkin.tray("row"))
	p.body.add_child(b)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.position = Vector2(12, 6)
	b.add_child(hb)
	var name_ := OnlineKit.said(OnlineKit.line(hb, OnlineKit.tagged(x.get("tag"), String(x.get("n", "?"))), 22, Color(0.70, 0.92, 1.0) if x.get("c") == "ally" else Color(1.0, 0.86, 0.52), 290.0))
	name_.custom_minimum_size.x = 290.0
	name_.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var tw := w - 290.0 - 150.0 - 52.0
	var t := OnlineKit.said(OnlineKit.words(hb, String(x["t"]), 23, OnlineKit.CREAM, tw))
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var at := UiKit.label(hb, OnlineWords.ago(float(x["at"])), 18, OnlineKit.DIM)
	at.custom_minimum_size.x = 140.0
	at.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	at.mouse_filter = Control.MOUSE_FILTER_IGNORE
	at.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var th := t.get_theme_font("font").get_multiline_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, tw, 23).y
	b.custom_minimum_size = Vector2(w, maxf(60.0, th + 16.0))
	if th < 48.0:      # one line: in the middle of its row
		for c: Control in [name_, t, at]:
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.size = Vector2(w - 24.0, b.custom_minimum_size.y - 12.0)
	if mine:
		b.disabled = true
	else:
		b.pressed.connect(func(): _about(p.hud, x))


## What can be done about a line.
static func _about(h: OnlineHud, x: Dictionary) -> void:
	var who := int(x["f"])
	var n := String(x.get("n", "?"))
	var b := h.modal(OnlineKit.tagged(x.get("tag"), n), 900)
	OnlineKit.said(OnlineKit.words(b, "\u201C%s\u201D" % x["t"], 25, OnlineKit.CREAM, 800, true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	b.add_child(grid)
	for a in [["Who is that?", func(): OnlineCards.city(h, who)], ["Answer", func(): open(h, "ally" if x.get("c") == "ally" else "world", "@%s " % n)],
			["Block", func(): block(h, who, n)], ["Report", func(): report(h, who, n, int(x["i"]))]]:
		UiKit.button(grid, a[0], func():
			UiKit.close_modal(b)
			a[1].call(), 380, 78).set_meta("fit_w", 390.0)
	UiKit.button(b, "Close", func(): UiKit.close_modal(b), 300, 76).size_flags_horizontal = Control.SIZE_SHRINK_CENTER


static func block(h: OnlineHud, id: int, n: String) -> void:
	if Online.blocked.has(id):
		Online.block(id, n, false, func(ok: bool):
			if ok and is_instance_valid(h):
				h.toast(Lang.f("You hear %s again.", n)))
		return
	h.confirm("Block this player?", Lang.f("You will not see what %s writes any more. They are not told. The settings of your account list everybody you blocked.", n), "Block", func():
		Online.block(id, n, true, func(ok: bool):
			if ok and is_instance_valid(h):
				h.toast(Lang.f("%s is blocked.", n))))


## A report goes to the people who run the world, with the line it is about.
static func report(h: OnlineHud, id: int, n: String, msg := 0) -> void:
	var b := h.modal(Lang.f("Report %s", n), 940)
	OnlineKit.words(b, "What is wrong? The people who run this world read every report.", 25, OnlineKit.CREAM, 840, true)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	b.add_child(grid)
	for why in WHY:
		UiKit.button(grid, why, func():
			UiKit.close_modal(b)
			var d := {"player": id, "why": why}
			if msg > 0:
				d["msg"] = msg
			Online.ask("report", d, func(ok: bool, _d: Dictionary, _c: String):
				if ok and is_instance_valid(h):
					h.toast("Thank you. Your report is on its way.")), 410, 76).set_meta("fit_w", 420.0)
	UiKit.button(b, "Close", func(): UiKit.close_modal(b), 300, 76).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
