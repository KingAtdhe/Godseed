class_name OnlineAlliance
extends RefCounted
## The alliance: to find, found or join one; its members and their ranks, who is waiting at the door, help for everybody's timers, its words, and
## the way out. What a rank may do is the server's business; the buttons only follow it.

static var info := {}          # the last answer of alliance_info, of our own
static var list: Array = []    # alliances as last listed
static var asked := {}         # alliances we knock at (this session)
static var seek := ""


static func open(h: OnlineHud, tab := "") -> void:
	var mine := _in()
	if tab == "":
		tab = "members" if mine else "find"
	info = {} if int(info.get("id", 0)) != int(OnlineRules.part(Online.me, "ally").get("id", 0)) else info
	OnlinePage.open(h, "Alliance", "war", _fill, ["ally"], [], tab, {"in": mine})
	_ask(h)


static func _in() -> bool:
	return not OnlineRules.part(Online.me, "ally").is_empty()


static func _ask(h: OnlineHud) -> void:
	var back := func():
		if is_instance_valid(h) and is_instance_valid(h.page) and h.page.fill == _fill:
			h.page.later()
	if _in():
		Online.ask("alliance_info", {}, func(ok: bool, d: Dictionary, _c: String):
			if ok:
				info = d
				back.call(), true)
	Online.ask("alliance_list", {"name": seek} if seek != "" else {}, func(ok: bool, d: Dictionary, _c: String):
		if ok:
			list = d.get("alliances", [])
			back.call(), true)


static func _fill(p: OnlinePage) -> void:
	var a := OnlineRules.part(Online.me, "ally")
	if bool(p.bag.get("in", false)) != _in():      # let in, sent away, founded: the other set of tabs
		p.bag["in"] = _in()
		p.tab = "members" if _in() else "find"
		_ask(p.hud)
	var asks := int(a.get("asks", 0))
	if asks != int(p.bag.get("asks", asks)) or int(a.get("size", 0)) != int(p.bag.get("size", int(a.get("size", 0)))) or int(a.get("rank", 0)) != int(p.bag.get("rank", int(a.get("rank", 0)))):
		_ask(p.hud)
	p.bag["asks"] = asks
	p.bag["size"] = int(a.get("size", 0))
	p.bag["rank"] = int(a.get("rank", 0))
	if _in():
		p.tabs = [["members", "Members", "ui_god"], ["about", "About us", "ui_banner"], ["find", "Others", "ui_scout"]]
		if int(a.get("rank", 1)) >= 4:
			p.tabs.insert(1, ["asks", "At the door", "ui_horn", str(asks) if asks > 0 else ""])
		if p.tab == "found" or (p.tab == "asks" and int(a.get("rank", 1)) < 4):
			p.tab = "members"
	else:
		p.tabs = [["find", "Join one", "ui_scout"], ["found", "Found one", "ui_banner"]]
		if not p.tab in ["find", "found"]:
			p.tab = "find"
	if p.box.get_node_or_null("Tabs") == null:      # (these tabs depend on the state, so the page draws them here)
		p._tab_row()
	p.tabs = []
	match p.tab:
		"members": _members(p, a)
		"asks": _door(p)
		"about": _about(p, a)
		"find": _find(p)
		"found": _found(p)


# ------------------------------------------------------------------------------------------------------ ours

static func _members(p: OnlinePage, a: Dictionary) -> void:
	var r := OnlineKit.row(p.box, p.w, 84.0, int(a.get("help", 0)) > 0)
	OnlineKit.pic(r, Icons.res("ui_banner"), 56)
	OnlineKit.two(r, OnlineKit.tagged(a.get("tag"), String(a.get("name", ""))), Lang.f("%d [member|members]  ·  you are %s", [int(a.get("size", 1)), OnlineWords.rank(int(a.get("rank", 1)))]), p.w - 420.0, UiKit.GOLD, true)
	var n := int(a.get("help", 0))
	var b := OnlineKit.act(r, Lang.f("Help all: %d", n) if n > 0 else "Nobody needs help", func():
		Online.ask("help_all", {}, func(ok: bool, d: Dictionary, _c: String):
			if ok and is_instance_valid(p):
				SfxBus.play("claim")
				p.hud.toast(Lang.f("You helped with %d [timer|timers].", int(d.get("helped", 0))))), 320.0, n > 0, "ui_build", 66.0, 23)
	b.name = "HelpAll"
	b.disabled = n == 0
	p.room -= 92.0
	var col := p.column()
	var w := p.w - 14.0
	if info.is_empty():
		OnlineKit.empty(col, "ui_wait", "Asking the world ...", w)
		return
	var ms: Array = info.get("members", []).duplicate()
	ms.sort_custom(func(x, y): return int(x["rank"]) > int(y["rank"]) if int(x["rank"]) != int(y["rank"]) else float(x["power"]) > float(y["power"]))
	for m in ms:
		var id := int(m["id"])
		var row := OnlineKit.row(col, w, 84.0, id == Online.account, func(): _member(p.hud, m))
		OnlineKit.pic(row, Icons.res("ui_crown" if int(m["rank"]) == 5 else "ui_god"), 52)
		OnlineKit.two(row, String(m["name"]), Lang.t(OnlineWords.rank(int(m["rank"]))) + "  ·  " + Lang.t(UnitDefs.STAGES[clampi(int(m.get("stage", 0)), 0, 4)]), w - 560.0, Color(1.0, 0.90, 0.66), true)
		Gallery.fact(row, Icons.res("ui_crown"), Lang.group(int(m["power"])), Color(1.0, 0.88, 0.62))
		var on := bool(m.get("online", false))
		var l := UiKit.label(row, Lang.t("online") if on else _since(m), 21, OnlineKit.GOOD if on else OnlineKit.DIM)
		l.custom_minimum_size.x = 190.0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


static func _since(m: Dictionary) -> String:
	var s := maxf(0.0, (Online.now() - float(m.get("seen", 0))) / 1000.0)
	return Lang.f("%d min ago", int(s / 60.0)) if s < 3600.0 else (Lang.f("%d h ago", int(s / 3600.0)) if s < 86400.0 else Lang.f("%d [day|days] ago", int(s / 86400.0)))


## A member: what everybody can do, and what my rank may.
static func _member(h: OnlineHud, m: Dictionary) -> void:
	var id := int(m["id"])
	if id == Online.account:
		return
	var n := String(m["name"])
	var mine := int(OnlineRules.part(Online.me, "ally").get("rank", 1))
	var his := int(m["rank"])
	var b := h.modal(n, 920)
	OnlineKit.words(b, Lang.t(OnlineWords.rank(his)), 26, OnlineKit.CREAM, 820, true)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	b.add_child(grid)
	var acts := [["Who is that?", func(): OnlinePlaces.city(h, id)], ["Reinforce", func(): OnlineArmy.compose(h, "reinforce", {"city": id})]]
	if mine == 5:
		if his < 4:
			acts.append([Lang.f("Raise to %s", OnlineWords.rank(his + 1)), _rank.bind(h, id, his + 1)])
		if his > 1:
			acts.append([Lang.f("Lower to %s", OnlineWords.rank(his - 1)), _rank.bind(h, id, his - 1)])
		acts.append(["Hand over the lead", func(): h.confirm("Hand over the lead?", Lang.f("%s becomes High Keeper and you step down to Hierophant.", n), "Hand it over", _rank.bind(h, id, 5))])
	if mine >= 4 and his < mine:
		acts.append(["Send away", func(): h.confirm("Send away?", Lang.f("%s leaves the alliance at once. Troops you lent each other go home.", n), "Send away", func():
			Online.ask("alliance_kick", {"player": id}, func(ok: bool, _d: Dictionary, _c: String):
				if ok: _ask(h)))])
	for a in acts:
		UiKit.button(grid, a[0], func():
			UiKit.close_modal(b)
			a[1].call(), 400, 78).set_meta("fit_w", 410.0)
	UiKit.button(b, "Close", func(): UiKit.close_modal(b), 300, 76).size_flags_horizontal = Control.SIZE_SHRINK_CENTER


static func _rank(h: OnlineHud, id: int, r: int) -> void:
	Online.ask("alliance_rank", {"player": id, "rank": r}, func(ok: bool, _d: Dictionary, _c: String):
		if ok:
			_ask(h))


static func _door(p: OnlinePage) -> void:
	var col := p.column()
	var w := p.w - 14.0
	var l: Array = info.get("asks", []) if info.get("asks") is Array else []
	if l.is_empty():
		OnlineKit.empty(col, "ui_horn", "Nobody is waiting at the door.", w)
	for m in l:
		var id := int(m["id"])
		var row := OnlineKit.row(col, w, 90.0)
		OnlineKit.pic(row, Icons.res("ui_god"), 52)
		OnlineKit.two(row, String(m["name"]), UnitDefs.STAGES[clampi(int(m.get("stage", 0)), 0, 4)], w - 800.0, Color(1.0, 0.90, 0.66), true)
		Gallery.fact(row, Icons.res("ui_crown"), Lang.group(int(m["power"])), Color(1.0, 0.88, 0.62))
		OnlineKit.act(row, "Let in", _answer.bind(p.hud, id, true), 200.0, true, "", 64.0, 23)
		OnlineKit.act(row, "Refuse", _answer.bind(p.hud, id, false), 200.0, false, "", 64.0, 23)


static func _answer(h: OnlineHud, id: int, yes: bool) -> void:
	Online.ask("alliance_answer", {"player": id, "yes": yes}, func(_ok: bool, _d: Dictionary, _c: String): _ask(h))


static func _about(p: OnlinePage, a: Dictionary) -> void:
	var col := p.column(0.0, 14)
	var w := p.w - 14.0
	if info.is_empty():
		OnlineKit.empty(col, "ui_wait", "Asking the world ...", w)
		return
	var office := int(a.get("rank", 1)) >= 4
	var facts := HBoxContainer.new()
	facts.add_theme_constant_override("separation", 10)
	col.add_child(facts)
	OnlineKit.said(Gallery.fact(facts, Icons.res("ui_banner"), OnlineKit.tagged(info.get("tag"), String(info["name"])), UiKit.GOLD))
	Gallery.fact(facts, Icons.res("ui_crown"), Lang.group(int(info.get("power", 0))), Color(1.0, 0.88, 0.62))
	Gallery.fact(facts, Icons.res("ui_god"), "%d / 50" % int(info.get("size", 0)))
	Gallery.section(col, "Our words")
	if not office:
		OnlineKit.said(OnlineKit.words(col, String(info.get("text", "")) if String(info.get("text", "")) != "" else Lang.t("Nothing is written here yet."), 25, OnlineKit.CREAM, w))
		OnlineKit.words(col, "Everybody may join." if info.get("open", true) else "Who wants to join has to ask.", 23, OnlineKit.SOFT, w)
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		col.add_child(row)
		var e := OnlineKit.field(row, "A few words about you ...", 200, w - 230.0)
		e.text = String(info.get("text", ""))
		var state := {"open": bool(info.get("open", true))}
		OnlineKit.act(row, "Save", func():
			Online.ask("alliance_edit", {"text": e.text.strip_edges(), "open": state["open"]}, func(ok: bool, _d: Dictionary, _c: String):
				if ok and is_instance_valid(p):
					info["text"] = e.text.strip_edges() if is_instance_valid(e) else info["text"]
					info["open"] = state["open"]
					SfxBus.play("research")
					p.hud.toast("Saved.")), 220.0, true, "ui_check", 66.0, 24)
		OnlineKit.box(col, "Everybody may join without asking", state["open"], func(v: bool): state["open"] = v, minf(w, 760.0))
	Gallery.section(col, "Leave")
	OnlineKit.words(col, "Troops you lent your allies come home, and theirs leave your city.", 23, OnlineKit.SOFT, w)
	OnlineKit.act(col, "Leave the alliance", func(): p.hud.confirm("Leave the alliance?", "You can join another one at once.", "Leave", func():
		Online.ask("alliance_leave", {}, func(ok: bool, _d: Dictionary, _c: String):
			if ok:
				info = {}))
		, 420.0, false, "", 68.0, 24).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


# ------------------------------------------------------------------------------------------------------ the others

static func _find(p: OnlinePage) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.box.add_child(row)
	var e := OnlineKit.field(row, "Name or tag", 24, p.w - 230.0)
	e.text = seek
	var go := func():
		seek = e.text.strip_edges()
		e.release_focus()
		_ask(p.hud)
	e.text_submitted.connect(func(_t: String): go.call())
	OnlineKit.act(row, "Search", go, 220.0, false, "ui_scout", 66.0, 24)
	p.room -= 74.0
	var col := p.column()
	var w := p.w - 14.0
	if list.is_empty():
		OnlineKit.empty(col, "ui_banner", "No alliance goes by that name." if seek != "" else "There is no alliance yet. Found the first one!", w)
	for a in list:
		var id := int(a["id"])
		var r := OnlineKit.row(col, w, 96.0, id == int(OnlineRules.part(Online.me, "ally").get("id", 0)))
		OnlineKit.pic(r, Icons.res("ui_banner"), 56)
		var v := OnlineKit.two(r, OnlineKit.tagged(a.get("tag"), String(a["name"])), "", w - 720.0, Color(1.0, 0.90, 0.66), true)
		var tx := String(a.get("text", ""))
		OnlineKit.said(OnlineKit.line(v, tx if tx != "" else Lang.t("Everybody may join." if a.get("open", true) else "Who wants to join has to ask."), 20, OnlineKit.SOFT, w - 720.0))
		Gallery.fact(r, Icons.res("ui_god"), "%d / 50" % int(a.get("size", 0)))
		Gallery.fact(r, Icons.res("ui_crown"), Lang.group(int(a.get("power", 0))), Color(1.0, 0.88, 0.62))
		if not _in():
			var b := OnlineKit.act(r, "Asked" if asked.has(id) else ("Join" if a.get("open", true) else "Ask to join"), func():
				Online.ask("alliance_join", {"alliance": id}, func(ok: bool, d: Dictionary, _c: String):
					if not ok or not is_instance_valid(p):
						return
					if d.get("joined", false):
						SfxBus.play("capture")
						p.hud.toast(Lang.f("You belong to %s now.", String(a["name"])))
					else:
						asked[id] = true
						p.hud.toast("They have to let you in. You will hear from them.")
						p.redo()), 220.0, true, "", 66.0, 23)
			b.disabled = asked.has(id)


static func _found(p: OnlinePage) -> void:
	var col := p.column(0.0, 14)
	var w := p.w - 14.0
	var draft: Dictionary = p.bag.get("draft", {"name": "", "tag": "", "text": "", "open": true})
	p.bag["draft"] = draft
	OnlineKit.words(col, "An alliance is up to 50 Keepers who help each other's builders, stand in each other's cities and see through each other's eyes.", 24, OnlineKit.CREAM, w)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var n := OnlineKit.field(row, "Name (3 to 24 letters)", 24, w - 272.0)
	n.text = draft["name"]
	var t := OnlineKit.field(row, "Tag (3 or 4)", 4, 260.0)
	t.text = draft["tag"]
	var tx := OnlineKit.field(col, "A few words about you (optional)", 200, w)
	tx.text = draft["text"]
	OnlineKit.box(col, "Everybody may join without asking", draft["open"], func(v: bool): draft["open"] = v, minf(w, 760.0))
	var note := OnlineKit.words(col, " ", 23, OnlineKit.BAD, w)
	var pay := HBoxContainer.new()
	pay.add_theme_constant_override("separation", 14)
	col.add_child(pay)
	var b := OnlineKit.act(pay, "Found the alliance", func():
		Online.ask("alliance_new", {"name": draft["name"].strip_edges(), "tag": draft["tag"].strip_edges(), "text": draft["text"].strip_edges(), "open": draft["open"]}, func(ok: bool, _d: Dictionary, code: String):
			if ok:
				SfxBus.play("capture")
				if is_instance_valid(p):
					p.hud.toast("Your alliance stands.")
			elif is_instance_valid(note):
				SfxBus.play("error")
				note.text = OnlineWords.refusal(code, "alliance_new"), true), 440.0, true, "ui_banner", 76.0, 26)
	b.name = "Found"
	Gallery.loot(pay, OnlineRules.ALLIANCE_COST, 24, 38.0)
	var see := func(_x = null):
		draft["name"] = n.text
		draft["tag"] = t.text
		draft["text"] = tx.text
		var nl: int = n.text.strip_edges().length()
		b.disabled = nl < 3 or t.text.strip_edges().length() < 3 or not OnlineRules.can_pay(Online.me, OnlineRules.ALLIANCE_COST, Online.now())
		note.text = "Not enough resources" if not OnlineRules.can_pay(Online.me, OnlineRules.ALLIANCE_COST, Online.now()) else " "
	for f in [n, t, tx]:
		f.text_changed.connect(see)
	see.call()
