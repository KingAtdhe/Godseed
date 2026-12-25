class_name OnlineMail
extends RefCounted
## The mail: reports of battles, scouts, helpers. The list on the left, the open letter on the right. The letters live on the server (40 of them);
## the phone keeps the pages it has seen until the app closes.

static var letters: Array = []      # newest first
static var more := false            # the server has older ones
static var last := 0                # `mail.last` when they were fetched
static var whose := 0
const LIST_W := 520.0


static func open(h: OnlineHud) -> void:
	OnlinePage.open(h, "Mail", "mail", _fill, ["mail"], [], "", {"open": -1})
	fetch(h)


## A letter that came while the app is open.
static func came(d: Dictionary) -> void:
	if whose == Online.account and not letters.is_empty() and int(d.get("i", 0)) > int(letters[0]["i"]):
		letters.push_front(d)


static func fetch(h: OnlineHud, older := false) -> void:
	if whose != Online.account:
		letters = []
		whose = Online.account
	var d := {}
	if older and not letters.is_empty():
		d["before"] = int(letters[-1]["i"])
	Online.ask("mail_list", d, func(ok: bool, a: Dictionary, _code: String):
		if not ok:
			return
		var got: Array = a.get("mail", [])
		letters = letters + got if older else got
		more = bool(a.get("more", false))
		if is_instance_valid(h) and is_instance_valid(h.page) and h.page.fill == _fill:
			h.page.redo())


static func _fill(p: OnlinePage) -> void:
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	p.box.add_child(body)
	var room := p.room - 8.0
	if letters.is_empty():
		OnlineKit.empty(body, "ui_mail", "No letters yet. Reports of hunts, scouts and battles come here.", p.w)
		return
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 16
	sc.custom_minimum_size = Vector2(LIST_W, room - 70.0)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	left.add_child(sc)
	p.scroll = sc
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	sc.add_child(col)
	var on := int(p.bag.get("open", -1))
	var shown := {}
	for m in letters:
		var head := OnlineWords.mail_head(m, Online.land)
		var is_open := int(m["i"]) == on
		if is_open:
			shown = m
		var fresh := not bool(m.get("r", false))
		var r := OnlineKit.row(col, LIST_W - 14.0, 84.0, is_open, func():
			p.bag["open"] = int(m["i"])
			_read(m)
			p.redo())
		var ic := OnlineKit.pic(r, Icons.res(head[1]), 50)
		ic.modulate = [Color(1.0, 0.62, 0.55), Color.WHITE, Color(0.75, 1.0, 0.72)][int(head[2]) + 1]
		var v := OnlineKit.two(r, head[0], OnlineWords.ago(float(m["at"])), LIST_W - 130.0, UiKit.GOLD if fresh else Color(0.82, 0.77, 0.69), true)
		if fresh:
			(v.get_node("Under") as Label).text = Lang.t("New") + "  ·  " + OnlineWords.ago(float(m["at"]))
	if more:
		OnlineKit.act(col, "Older letters", func(): fetch(p.hud, true), LIST_W - 14.0, false, "", 64.0, 23)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	left.add_child(foot)
	OnlineKit.act(foot, "Read all", func():
		Online.ask("mail_read", {"all": true}, func(ok: bool, _d: Dictionary, _c: String):
			if ok:
				for m in letters:
					m["r"] = true
				if is_instance_valid(p): p.redo()), floorf((LIST_W - 8.0) * 0.5), false, "ui_check", 62.0, 21)
	OnlineKit.act(foot, "Delete read", func():
		Online.ask("mail_delete", {"all": true}, func(ok: bool, _d: Dictionary, _c: String):
			if ok:
				letters = letters.filter(func(x): return not bool(x.get("r", false)))
				if is_instance_valid(p): p.redo()), floorf((LIST_W - 8.0) * 0.5), false, "", 62.0, 21)
	var w := p.w - LIST_W - 14.0
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", UiSkin.tray("slot", 22.0, 18.0))
	tray.custom_minimum_size = Vector2(w, room)
	body.add_child(tray)
	if shown.is_empty():
		var c := CenterContainer.new()
		tray.add_child(c)
		OnlineKit.empty(c, "ui_mail", "Tap a letter to read it.", w - 60.0)
		return
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rs.scroll_deadzone = 16
	tray.add_child(rs)
	var v2 := VBoxContainer.new()
	v2.name = "Letter"
	v2.add_theme_constant_override("separation", 10)
	v2.custom_minimum_size = Vector2(w - 58.0, 0)
	rs.add_child(v2)
	_letter(p, v2, shown, w - 58.0)


static func _read(m: Dictionary) -> void:
	if bool(m.get("r", false)):
		return
	m["r"] = true
	Online.ask("mail_read", {"ids": [int(m["i"])]}, Callable(), true)


static func _letter(p: OnlinePage, v: VBoxContainer, m: Dictionary, w: float) -> void:
	var d: Dictionary = m.get("d", {}) if m.get("d") is Dictionary else {}
	var kind := String(m["k"])
	var head := OnlineWords.mail_head(m, Online.land)
	var t := OnlineKit.words(v, head[0], 32, [OnlineKit.BAD, UiKit.GOLD, OnlineKit.GOOD][int(head[2]) + 1], w)
	t.add_theme_font_override("font", UiKit.display_font_kept())
	OnlineKit.said(t)
	UiKit.label(v, OnlineWords.ago(float(m["at"])), 20, OnlineKit.SOFT)
	UiSkin.rule(v, 14.0)
	var other := 0        # the player it is about
	var at := Vector2i(0, 0)
	var has_at := false
	match kind:
		"hunt":
			_odds(v, int(d.get("ours", 0)), int(d.get("theirs", 0)), w)
			_side(v, "Your march", d.get("sent", {}), false, w)
			_fell(v, d.get("wounded", {}), {}, w)
			_side(v, "The Hollow", d.get("foes", {}), true, w)
			_loot(v, "They bring home", d.get("loot", {}), w)
		"attack", "defence":
			other = int(d.get("foe", 0))
			var o: Dictionary = d.get("odds", {}) if d.get("odds") is Dictionary else {}
			_odds(v, int(o.get("ours", 0)), int(o.get("theirs", 0)), w)
			_side(v, "Your march" if kind == "attack" else "Your defenders", d.get("sent", {}), false, w)
			_fell(v, d.get("wounded", {}), d.get("dead", {}), w)
			_side(v, Lang.f("The troops of %s", OnlineWords.who(m, other)), d.get("foe_sent", {}), true, w)
			var lost: Dictionary = d.get("foe_lost", {}) if d.get("foe_lost") is Dictionary else {}
			OnlineKit.words(v, Lang.f("They lost %d.", OnlineRules.count(lost)), 22, OnlineKit.CREAM, w)
			var helpers: Array = d["helpers"] if d.get("helpers") is Array else []
			for x in helpers:
				OnlineKit.words(v, Lang.f("%s helped the defence: %d sent, %d lost.", [OnlineWords.who(m, x["id"]), OnlineRules.count(x.get("sent", {})), OnlineRules.count(x.get("lost", {}))]), 22, OnlineKit.CREAM, w)
			_loot(v, "Plunder", d.get("loot", {}), w)
			if int(d.get("faith", 0)) > 0:
				OnlineKit.words(v, Lang.f("Your god is wounded and lost %d Faith.", int(d["faith"])), 22, OnlineKit.BAD, w)
			at = _tile(d.get("at"))
			has_at = true
		"relief":
			other = int(d.get("foe", 0))
			OnlineKit.words(v, Lang.f("%s attacked.", OnlineWords.who(m, other)), 23, OnlineKit.CREAM, w)
			_side(v, "Your troops there", d.get("sent", {}), false, w)
			_fell(v, d.get("wounded", {}), d.get("dead", {}), w)
		"scout":
			if d.has("city"):
				other = int(d["city"])
				at = _tile(d.get("at"))
				has_at = true
				_scouted_city(v, d, w)
			else:
				_scouted_site(v, d, w)
				var s := Online.land.site(int(d.get("site", -1))) if Online.land != null else {}
				if not s.is_empty():
					at = Vector2i(s["q"], s["r"])
					has_at = true
		"scouted":
			other = int(d.get("by", 0))
			at = _tile(d.get("at"))
			has_at = true
			OnlineKit.words(v, "Their scouts counted your army, your walls and your stocks. An attack may follow. A higher Watchtower than theirs blurs what they see.", 23, OnlineKit.CREAM, w)
	if kind in ["hunt"] and Online.land != null:
		var s := Online.land.site(int(d.get("site", -1)))
		if not s.is_empty():
			at = Vector2i(s["q"], s["r"])
			has_at = true
	UiSkin.rule(v, 14.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var bw := floorf((w - 20.0) / 3.0)
	if other > 0 and (m.get("names", {}) as Dictionary).has(str(other)):
		OnlineKit.act(row, "Who is that?", func():
			p.shut()
			OnlinePlaces.city(p.hud, other), bw, true, "ui_god", 64.0, 22)
	if has_at:
		OnlineKit.act(row, "Show on the map", func(): p.hud.look_at_tile(at.x, at.y), bw, false, "ui_map", 64.0, 22)
	OnlineKit.act(row, "Delete", func():
		Online.ask("mail_delete", {"ids": [int(m["i"])]}, func(ok: bool, _d: Dictionary, _c: String):
			if ok:
				letters.erase(m)
				if is_instance_valid(p):
					p.bag["open"] = -1
					p.redo()), bw, false, "", 64.0, 22)


## A place in a letter comes as {"q", "r"} or, from Go's own struct, {"Q", "R"}.
static func _tile(x: Variant) -> Vector2i:
	if not x is Dictionary:
		return Vector2i.ZERO
	return Vector2i(int(x.get("q", x.get("Q", 0))), int(x.get("r", x.get("R", 0))))


static func _side(v: Control, name_: String, units: Variant, foe: bool, w: float) -> void:
	var u: Dictionary = units if units is Dictionary else {}
	OnlineKit.said(Gallery.section(v, "%s  ·  %s" % [Lang.t(name_), Lang.group(OnlineRules.count(u))], 23))
	if OnlineRules.count(u) == 0:
		OnlineKit.words(v, "Nobody.", 22, OnlineKit.SOFT, w)
		return
	Gallery.host(v, u, foe, 62.0)


static func _fell(v: Control, hurt: Variant, dead: Variant, w: float) -> void:
	var h := OnlineRules.count(hurt) if hurt is Dictionary else 0
	var x := OnlineRules.count(dead) if dead is Dictionary else 0
	if h == 0 and x == 0:
		OnlineKit.words(v, "Nobody fell.", 22, OnlineKit.GOOD, w)
		return
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	v.add_child(r)
	if h > 0:
		Gallery.fact(r, Icons.res("ui_wounded"), Lang.f("%d wounded", h), Color(1.0, 0.82, 0.62))
	if x > 0:
		Gallery.fact(r, Icons.res("ui_attack"), Lang.f("%d dead", x), OnlineKit.BAD)


static func _loot(v: Control, words: String, l: Variant, _w: float) -> void:
	if not l is Dictionary or (l as Dictionary).is_empty():
		return
	Gallery.section(v, words, 23)
	Gallery.loot(v, l, 23, 36.0)


## Two strengths on one bar: more blue, more ours.
static func _odds(v: Control, ours: int, theirs: int, w: float) -> void:
	if ours + theirs <= 0:
		return
	var top := HBoxContainer.new()
	top.custom_minimum_size.x = w
	v.add_child(top)
	var a := UiKit.label(top, Lang.f("Our strength %d", ours), 22, Color(0.72, 0.86, 1.0))
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiKit.label(top, Lang.f("Theirs %d", theirs), 22, OnlineKit.BAD)
	var b := Gallery.bar(v, ours, ours + theirs, "", 24.0)
	b.custom_minimum_size.x = w
	b.add_theme_stylebox_override("background", _red())
	b.add_theme_stylebox_override("fill", UiSkin.bar("bar_blue"))


static func _red() -> StyleBox:
	var t := UiSkin.tex("bar_white")
	return PlateBox.make(t, 22.0, 4.0, 6.0, null, Color(0.85, 0.24, 0.17)) if t != null else UiKit.style(Color(0.6, 0.15, 0.1), 2, 6)


static func _scouted_city(v: Control, d: Dictionary, w: float) -> void:
	var facts := HFlowContainer.new()
	facts.add_theme_constant_override("h_separation", 10)
	facts.add_theme_constant_override("v_separation", 8)
	v.add_child(facts)
	Gallery.fact(facts, Icons.res("ui_god"), UnitDefs.STAGES[clampi(int(d.get("stage", 0)), 0, 4)])
	Gallery.fact(facts, Icons.res("ui_defend"), Lang.f("Walls %d", int(d.get("walls", 0))))
	if int(d.get("guests", 0)) > 0:
		Gallery.fact(facts, Icons.res("ui_banner"), Lang.f("%d allied [troop|troops]", int(d["guests"])), OnlineKit.BAD)
	if not bool(d.get("exact", true)):
		OnlineKit.words(v, "Their Watchtower is higher than yours: these numbers are guesses.", 22, Color(1.0, 0.82, 0.55), w)
	if bool(d.get("veiled", false)):
		OnlineKit.words(v, "An Ossuary hides their army. Nobody can tell how strong it is.", 23, Color(0.82, 0.72, 1.0), w)
	else:
		_side(v, "Their army", d.get("army", {}), true, w)
		Gallery.fact(v, Icons.res("ui_attack"), Lang.f("Strength %d", int(d.get("strength", 0))), OnlineKit.BAD).get_parent().get_parent().size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_loot(v, "In their stores", d.get("stock", {}), w)
	OnlineKit.words(v, Lang.f("The Storehouse keeps %d of each safe.", int(d.get("hidden", 0))), 21, OnlineKit.SOFT, w)


static func _scouted_site(v: Control, d: Dictionary, w: float) -> void:
	var gone := float(d.get("back", 0)) > Online.now()
	if d.has("foes"):
		if gone:
			OnlineKit.clock(UiKit.label(v, "", 23, OnlineKit.CREAM), d["back"], "Cleared. The Hollow return in %s", "The Hollow are back.")
			return
		_side(v, "The Hollow", d["foes"], true, w)
		Gallery.fact(v, Icons.res("ui_attack"), Lang.f("Strength %d", int(d.get("strength", 0))), OnlineKit.BAD).get_parent().get_parent().size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_loot(v, "Loot", Game.loot(int(d.get("level", 1))), w)
		return
	if gone:
		OnlineKit.clock(UiKit.label(v, "", 23, OnlineKit.CREAM), d["back"], "Empty. Grown back in %s", "Grown back.")
	else:
		OnlineKit.words(v, Lang.f("The field holds %d.", int(d.get("left", 0))), 24, OnlineKit.CREAM, w)
