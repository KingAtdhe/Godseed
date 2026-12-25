class_name OnlineArmy
extends RefCounted
## Troops: the march composer (OnlineHud.compose), and the page with the training yards, the wounded, the marches on their way and the allies'
## troops in the city.

const TIER_COL := [Color(0.72, 0.62, 0.48), Color(0.62, 0.80, 0.56), Color(0.48, 0.70, 1.0), Color(0.80, 0.52, 1.0), Color(1.0, 0.74, 0.28)]
static var picks := {}         # what was sent last by kind: {type: n}
static var many := 5           # how many a tap on Train orders (0: all the stocks pay for)
static var cls := "infantry"


# ------------------------------------------------------------------------------------------------------ the composer

static func compose(h: OnlineHud, kind: String, to: Dictionary) -> void:
	var bag := {"kind": kind, "to": to, "units": {}, "god": false, "way": 0.0}
	var at := OnlinePlaces.here()
	if to.has("site"):
		if Online.land == null:
			return
		var s := Online.land.site(int(to["site"]))
		bag["name"] = OnlineWords.place_lv(s)
		bag["level"] = OnlineRules.lair_level(int(s["level"]), String(Online.season.get("phase", ""))) if s["kind"] == "lair" else int(s["level"])
		at = Vector2i(s["q"], s["r"])
	else:
		var c := Online.city_of(int(to["city"]))
		if c.is_empty():      # not on the screen: ask where it stands first
			Online.ask("city", {"city": int(to["city"])}, func(ok: bool, d: Dictionary, code: String):
				if not is_instance_valid(h):
					return
				if not ok:
					h.refuse(OnlineWords.refusal(code))
					return
				bag["name"] = String(d["n"])
				bag["way"] = _way(Vector2i(int(d["q"]), int(d["r"])))
				_begin(h, bag), true)
			return
		bag["name"] = String(c["n"])
		at = Vector2i(int(c["q"]), int(c["r"]))
	bag["way"] = _way(at)
	_begin(h, bag)


static func _way(to: Vector2i) -> float:
	var from := OnlinePlaces.here()
	return Online.land.way(from, to) if Online.land != null else float(OnlineLand.dist(from, to))


static func _begin(h: OnlineHud, bag: Dictionary) -> void:
	if bag["kind"] != "scout":
		bag["units"] = _wish(bag)
	_compose(h, bag)


static func _cap() -> int:
	return int(OnlineRules.part(Online.me, "limits").get("march", 0))


## The first pick: what went last time as far as it is home, else the troops that suit: carriers for a field, the strongest for a fight.
static func _wish(bag: Dictionary) -> Dictionary:
	var home := OnlineRules.army(Online.me, Online.now())
	var last: Dictionary = picks.get(bag["kind"], {})
	var out := {}
	var room := _cap()
	for t in last:
		var n := mini(mini(int(last[t]), int(home.get(t, 0))), room)
		if n > 0:
			out[t] = n
			room -= n
	if not out.is_empty():
		return out
	return best(bag["kind"], home, room, bag)


static func best(kind: String, home: Dictionary, room: int, bag := {}) -> Dictionary:
	var ids := UnitDefs.TROOP_ORDER.filter(func(t): return int(home.get(t, 0)) > 0)
	var out := {}
	if kind == "gather":
		var need := INF
		if bag.has("to") and bag["to"].has("site"):
			need = float(Online.site_state(int(bag["to"]["site"]))[0]) / OnlineRules.gather_bonus(Online.me, String(Online.season.get("age", "")))
		ids.sort_custom(func(a, b): return UnitDefs.carry(a) > UnitDefs.carry(b))
		for t in ids:
			var n := mini(mini(int(home[t]), room), ceili(need / UnitDefs.carry(t)) if need < INF else room)
			if n > 0:
				out[t] = n
				room -= n
				need -= n * UnitDefs.carry(t)
		return out
	ids.sort_custom(func(a, b): return UnitDefs.weight(a) > UnitDefs.weight(b))
	for t in ids:
		if UnitDefs.TROOPS[t]["cls"] == "siege":
			continue
		var n := mini(int(home[t]), room)
		if n > 0:
			out[t] = n
			room -= n
	if kind == "attack":      # as many engines as open the walls, in the place of the weakest
		for t in ids:
			while UnitDefs.TROOPS[t]["cls"] == "siege" and int(out.get(t, 0)) < int(home[t]) and UnitDefs.breach(out) < 1.0:
				if room > 0:
					room -= 1
				else:
					var weak: Array = ids.filter(func(x): return UnitDefs.TROOPS[x]["cls"] != "siege" and int(out.get(x, 0)) > 0)
					if weak.is_empty():
						break
					out[weak[-1]] -= 1
				out[t] = int(out.get(t, 0)) + 1
	return out


static func _compose(h: OnlineHud, bag: Dictionary) -> void:
	var kind: String = bag["kind"]
	h.clear_panel(h, func(): _keep(h, bag), ["army", "limits", "marches", "god", "train", "who"])
	var t := h.panel_title("%s: %s" % [Lang.t(OnlineWords.KIND[kind]), bag["name"]], {"gather": "fields", "scout": "pass"}.get(kind, "war"))
	OnlineKit.said(t)
	bag["home"] = OnlineRules.army(Online.me, Online.now())
	var top := h.panel_row(12)
	var send := UiKit.button(top, {"gather": "Send them", "hunt": "To the hunt", "scout": "Send scouts", "attack": "Attack", "reinforce": "Send help"}[kind], func(): _send(h, bag), 290, 76)
	send.set_meta("primary", true)
	send.set_meta("fit_w", 310.0)
	send.name = "Send"
	bag["send"] = send
	if kind == "scout":
		OnlineKit.pic(top, Icons.res("grain"), 44)
		UiKit.label(top, str(OnlineRules.SCOUT_COST), 25, OnlineKit.CREAM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bag["time"] = Gallery.fact(top, Icons.res("ui_wait"), "")
		OnlineKit.words(h.pbox, "Scouts ride alone and fast. They look at the place and bring a letter home." if bag["to"].has("site")
				else "Scouts count the army, the walls and the stocks. A Watchtower higher than yours blurs the numbers, and they will know that you looked.", 23, OnlineKit.CREAM, h.pw)
		_tell(bag)
		return
	bag["sum"] = Gallery.bar(top, 0.0, 1.0, " ", 44.0, 22)
	bag["time"] = Gallery.fact(top, Icons.res("ui_wait"), "")
	if kind in ["hunt", "attack"] and OnlineRules.stage(Online.me) >= 2:
		var g := UiKit.toggle(top, "God leads", bag["god"], func(): pass)
		g.custom_minimum_size = Vector2(190, 68)
		g.set_meta("fit_w", 210.0)
		g.disabled = not OnlineRules.god_free(Online.me, Online.now())
		g.toggled.connect(func(on: bool):
			bag["god"] = on
			_tell(bag))
	bag["note"] = OnlineKit.words(h.pbox, " ", 23, OnlineKit.CREAM, h.pw)
	if kind == "attack" and OnlineRules.shielded(Online.me, Online.now()):
		var warn := OnlineKit.row(h.pbox, h.pw, 62.0, true)
		OnlineKit.pic(warn, Icons.res("ui_defend"), 46)
		OnlineKit.words(warn, "An attack ends your own newcomer's shield the moment it leaves.", 23, Color(1.0, 0.80, 0.55), h.pw - 100.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ids := UnitDefs.TROOP_ORDER.filter(func(x): return int(bag["home"].get(x, 0)) > 0)
	if ids.is_empty():
		OnlineKit.words(h.pbox, "No troops are at home.", 25, OnlineKit.BAD, h.pw)
	var grid := GridContainer.new()
	grid.name = "Troops"
	var cols := 3 if h.pw >= 1060.0 else 2
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	h.pbox.add_child(grid)
	var cw := floorf((h.pw - 12.0 * (cols - 1)) / cols)
	bag["rows"] = {}
	for x in ids:
		_picker(h, bag, grid, x, cw)
	var foot := h.panel_row(10)
	OnlineKit.act(foot, "Best", func(): _fill(h, bag, best(kind, bag["home"], _cap(), bag)), 180.0, false, "ui_star", 60.0, 21)
	OnlineKit.act(foot, "Nobody", func(): _fill(h, bag, {}), 180.0, false, "", 60.0, 21)
	_tell(bag)


## The state behind the open composer changed: new numbers, the same pick.
static func _keep(h: OnlineHud, bag: Dictionary) -> void:
	bag["home"] = OnlineRules.army(Online.me, Online.now())
	for t in bag["units"].keys():
		bag["units"][t] = mini(int(bag["units"][t]), int(bag["home"].get(t, 0)))
	var held := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)      # not under a finger on a slider
	if held:
		_tell(bag)
	else:
		_compose(h, bag)


static func _fill(_h: OnlineHud, bag: Dictionary, units: Dictionary) -> void:
	bag["units"] = units.duplicate()
	for t in bag["rows"]:
		(bag["rows"][t][0] as HSlider).set_value_no_signal(int(units.get(t, 0)))
	_tell(bag)


## One kind of troop: its face, a slider from none to all, and the number.
static func _picker(h: OnlineHud, bag: Dictionary, parent: Node, t: String, cw: float) -> void:
	var hb := OnlineKit.row(parent, cw, 74.0)
	hb.add_theme_constant_override("separation", 8)
	var f := Gallery.face(hb, t, "", 58.0, Color(0.16, 0.34, 0.66), troop_card.bind(t))
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var n := OnlineKit.line(top, UnitDefs.TROOPS[t]["name"], 21, Color(1.0, 0.90, 0.66), cw - 200.0)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var num := UiKit.label(top, "", 21, OnlineKit.CREAM)
	var s := HSlider.new()
	s.name = "Pick_" + t
	s.max_value = int(bag["home"][t])
	s.step = 1
	s.value = int(bag["units"].get(t, 0))
	s.custom_minimum_size = Vector2(0, 44)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for g in ["grabber", "grabber_highlight"]:
		s.add_theme_icon_override(g, UiSkin.tex("knob"))
	v.add_child(s)
	bag["rows"][t] = [s, num]
	s.value_changed.connect(func(x: float):
		var others := OnlineRules.count(bag["units"]) - int(bag["units"].get(t, 0))
		var most := maxi(0, _cap() - others)
		if x > most:
			s.set_value_no_signal(most)
			if is_instance_valid(h) and not bag.has("told"):
				bag["told"] = true
				h.toast(Lang.f("A march holds %d troops (War Camp %d).", [_cap(), OnlineRules.level(Online.me, "warcamp")]))
		bag["units"][t] = mini(int(x), most)
		_tell(bag))


## The numbers over the pickers: how many, how long, what for.
static func _tell(bag: Dictionary) -> void:
	var kind: String = bag["kind"]
	var u: Dictionary = bag["units"]
	var n := OnlineRules.count(u)
	var secs := OnlineRules.walk_secs(Online.me, kind, u, bag["way"])
	(bag["time"] as Label).text = Lang.f("about %s", Season.clock(maxf(1.0, secs)))
	var send := bag["send"] as Button
	send.disabled = OnlineRules.slots(Online.me) == 0 or (kind != "scout" and n == 0) \
			or (kind == "scout" and OnlineRules.have(Online.me, "grain", Online.now()) < OnlineRules.SCOUT_COST)
	if kind == "scout":
		return
	var bar := bag["sum"] as ProgressBar
	bar.max_value = maxi(1, _cap())
	bar.value = n
	(bar.get_child(0) as Label).text = Lang.f("Sending %d / %d troops", [n, _cap()])
	for t in bag["rows"]:
		(bag["rows"][t][1] as Label).text = "%s / %s" % [Lang.group(int(u.get(t, 0))), Lang.group(int(bag["home"].get(t, 0)))]
	var note := bag["note"] as Label
	var col := OnlineKit.CREAM
	var words := " "
	if OnlineRules.slots(Online.me) == 0:
		words = OnlineWords.refusal("no_slot")
		col = OnlineKit.BAD
	elif kind == "gather":
		var most := int(OnlineRules.carry(u) * OnlineRules.gather_bonus(Online.me, String(Online.season.get("age", ""))))
		var there := int(Online.site_state(int(bag["to"]["site"]))[0])
		words = Lang.f("They can load %d. The field holds %d.", [most, there])
	elif kind == "hunt":
		var lv := int(bag["level"])
		var ours := OnlineRules.march_strength(Online.me, u, bag["god"], String(Online.season.get("age", "")))
		var o := OnlineRules.odds(ours, OnlineRules.strength(Game.garrison(lv), lv))
		words = ["The Hollow are far stronger. Nobody dies on a hunt, but many come home wounded.", "The Hollow are a little stronger than this march.",
				"This march is stronger than the Hollow.", "An easy hunt for this march."][o]
		col = [OnlineKit.BAD, Color(1.0, 0.82, 0.55), OnlineKit.CREAM, OnlineKit.GOOD][o]
	elif kind == "attack":
		var br := UnitDefs.breach(u, 1.05 if OnlineRules.level(Online.me, "greatforge") > 0 else 1.0)
		words = Lang.t("Your siege opens their walls.") if br >= 1.0 else Lang.f("Your siege opens %d%% of their walls.", int(br * 100.0)) if br > 0.0 else Lang.t("Without siege their walls stand: one engine in ten troops opens them.")
		words += " " + Lang.f("They can carry %d home.", OnlineRules.carry(u))
	elif kind == "reinforce":
		words = "They stay in your ally's city and fight for it until you call them home."
	note.text = words
	note.add_theme_color_override("font_color", col)


static func _send(h: OnlineHud, bag: Dictionary) -> void:
	var units := {}
	for t in bag["units"]:
		if int(bag["units"][t]) > 0:
			units[t] = int(bag["units"][t])
	var d: Dictionary = {"kind": bag["kind"]}
	d.merge(bag["to"])
	if bag["kind"] != "scout":
		d["units"] = units
		picks[bag["kind"]] = units
	if bag["god"]:
		d["god"] = true
	var go := func():
		if is_instance_valid(bag["send"]):
			(bag["send"] as Button).disabled = true
		Online.ask("march", d, func(ok: bool, _a: Dictionary, _code: String):
			if not is_instance_valid(h):
				return
			if ok:
				SfxBus.play("march_out")
				h.close_panel()
			elif is_instance_valid(bag["send"]):
				(bag["send"] as Button).disabled = false)
	if bag["kind"] == "attack" and OnlineRules.shielded(Online.me, Online.now()):
		h.confirm("Give up your shield?", "Nobody can attack you while the newcomer's shield stands. The moment this attack leaves, it is gone for good.", "Attack", go, "Keep the shield")
	else:
		go.call()


# ------------------------------------------------------------------------------------------------------ the page

static func open(h: OnlineHud, tab := "train") -> void:
	OnlinePage.open(h, "Your army", "yard", _fill_page, ["army", "train", "wounded", "marches", "guests", "incoming", "stock", "limits", "levels", "god"],
			[["train", "Training", "ui_train"], ["marches", "Marches", "ui_march"], ["guests", "Guests and wounded", "ui_heal"]], tab)


static func _fill_page(p: OnlinePage) -> void:
	match p.tab:
		"train": _train(p)
		"marches": _marches(p)
		"guests": _guests(p)


static func _train(p: OnlinePage) -> void:
	var m: Dictionary = Online.me
	var now := Online.now()
	# what is being trained
	var queue := OnlineRules.rows(m, "train").filter(func(b): return float(b["end"]) > now)
	var qr := HBoxContainer.new()
	qr.add_theme_constant_override("separation", 10)
	qr.custom_minimum_size = Vector2(p.w, 66)
	p.box.add_child(qr)
	if queue.is_empty():
		OnlineKit.pic(qr, Icons.res("ui_wait"), 44)
		var l := UiKit.label(qr, "Nobody is in training.", 24, OnlineKit.SOFT)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		var b: Dictionary = queue[0]
		Gallery.face(qr, b["type"], str(int(b["n"]) - OnlineRules.trained(b, now)), 64.0, Color(0.16, 0.34, 0.66), troop_card.bind(b["type"]))
		var bar := OnlineKit.timer(qr, float(b["next"]) - float(b["unit"]), b["end"], "Training: %s", 40.0, 22)
		bar.custom_minimum_size.x = 380.0
		for k in queue.slice(1, 9):
			Gallery.face(qr, k["type"], str(int(k["n"])), 64.0, Color(0.30, 0.28, 0.26), troop_card.bind(k["type"]))
		if queue.size() > 1:
			OnlineKit.clock(Gallery.fact(qr, Icons.res("ui_wait"), ""), queue[-1]["end"], "all in %s")
	p.room -= 66.0 + 8.0
	# classes, and how many a tap orders
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	p.box.add_child(row)
	var cw := floorf((p.w - 4 * 96.0 - 8 * 8.0 - 12.0) / 5.0)
	for c in [["infantry", "Infantry", "class_infantry"], ["cavalry", "Cavalry", "class_cavalry"], ["archers", "Archers", "class_archers"], ["siege", "Siege", "class_siege"], ["special", "Special", "domain_" + OnlineRules.domain(m)]]:
		var b := OnlineKit.act(row, c[1], func():
			cls = c[0]
			p.redo(), cw, false, c[2], 62.0, 22)
		b.set_meta("tab", true)
		Gallery.choose(b, cls == c[0])
	var gap := Control.new()
	gap.custom_minimum_size.x = 4.0
	row.add_child(gap)
	for n in [1, 5, 25, 0]:
		var b := OnlineKit.act(row, "×%d" % n if n > 0 else "Max", func():
			many = n
			p.redo(), 96.0, false, "", 62.0, 23)
		b.set_meta("tab", true)
		Gallery.choose(b, many == n)
	p.room -= 62.0 + 8.0
	var ids := UnitDefs.TROOP_ORDER.filter(func(t):
		var d: Dictionary = UnitDefs.TROOPS[t]
		var odd: bool = d.has("elite") or d.get("special", false)
		if cls == "special":
			return odd and (d.get("elite", "ember") == OnlineRules.domain(m))
		return not odd and d["cls"] == cls)
	var col := p.column(0.0, 10)
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 10)
	col.add_child(grid)
	var w := floorf((p.w - 14.0 - 40.0) / 5.0)
	for t in ids:
		_card(p, grid, t, w, clampf(p.room - 170.0, 190.0, minf(420.0, w * 1.3)), now)
	if cls == "special" and ids.size() < 3:
		OnlineKit.words(grid, "Each god has troops of his own. The elites come when yours is Ascendant.", 23, OnlineKit.SOFT, p.w - 40.0 - ids.size() * (w + 10.0))


static func _card(p: OnlinePage, parent: Node, t: String, w: float, h: float, now: int) -> void:
	var m: Dictionary = Online.me
	var d: Dictionary = UnitDefs.TROOPS[t]
	var ok := OnlineRules.unlocked(m, t)
	var pc_box := PanelContainer.new()
	pc_box.add_theme_stylebox_override("panel", UiSkin.tray("row" if ok else "slot", 7.0, 7.0))
	pc_box.custom_minimum_size = Vector2(w, 0)
	pc_box.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(pc_box)
	HoldCard.on(pc_box, troop_card.bind(t))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc_box.add_child(v)
	var pc := PortraitCard.new()
	pc.pic = PortraitCard.picture_of(t)
	pc.title = d["name"]
	pc.custom_minimum_size = Vector2(w - 14.0, h)
	pc.mark = Lang.f("T%d", int(d["tier"]))
	pc.dim = not ok
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.name_size = 23
	pc.frame = TIER_COL[int(d["tier"]) - 1]
	v.add_child(pc)
	var home := UiKit.label(pc, Lang.group(int(OnlineRules.army(m, now).get(t, 0))), 24, Color(1.0, 0.95, 0.78))
	home.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	home.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	home.offset_right = -16
	home.offset_left = -16
	home.offset_top = 8
	home.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.01, 0.95))
	home.add_theme_constant_override("outline_size", 10)
	if not ok:
		var lock := HBoxContainer.new()
		lock.alignment = BoxContainer.ALIGNMENT_CENTER
		lock.custom_minimum_size = Vector2(0, 104)
		v.add_child(lock)
		OnlineKit.pic(lock, Icons.res("ui_lock"), 34)
		OnlineKit.words(lock, OnlineRules.lock_text(m, t), 21, OnlineKit.SOFT, w - 70.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return
	var most := OnlineRules.affordable(m, t, now)
	var n := many if many > 0 else maxi(1, most)
	var cost := UnitDefs.cost(t)
	var pay := HFlowContainer.new()
	pay.alignment = FlowContainer.ALIGNMENT_CENTER
	pay.add_theme_constant_override("h_separation", 6)
	pay.add_theme_constant_override("v_separation", 0)
	pay.custom_minimum_size = Vector2(w - 14.0, 34)
	pay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pay)
	for r in OnlineRules.RES:
		if int(cost.get(r, 0)) > 0:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 1)
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pay.add_child(hb)
			OnlineKit.pic(hb, Icons.res(r), 26)
			UiKit.label(hb, UiKit.short(int(cost[r]) * n), 20, OnlineKit.CREAM if OnlineRules.have(m, r, now) >= int(cost[r]) * n else OnlineKit.BAD)
	var b := OnlineKit.act(v, Lang.f("Train %d", n), func():
		Online.ask("train", {"type": t, "n": n}, func(o: bool, _d: Dictionary, _c: String):
			if o:
				SfxBus.play("train")), w - 14.0, true, "", 62.0, 23)
	b.name = "Train_" + t
	b.disabled = most < n
	b.tooltip_text = ""
	p.bag["any"] = true


static func _marches(p: OnlinePage) -> void:
	var m: Dictionary = Online.me
	var col := p.column()
	var w := p.w - 14.0
	for a in OnlineRules.rows(m, "incoming"):
		var r := OnlineKit.row(col, w, 84.0, true, OnlinePlaces.incoming.bind(p.hud, a))
		OnlineKit.pic(r, Icons.res("ui_horn"))
		OnlineKit.two(r, Lang.f("%s attacks your city", String(a["name"])), OnlineWords.SIZE[clampi(int(a.get("size", 0)), 0, 3)], w - 380.0, OnlineKit.BAD)
		_time(r, a["end"], "Here in %s")
	var list := OnlineRules.rows(m, "marches")
	var slots := int(OnlineRules.part(m, "limits").get("slots", 0))
	Gallery.section(col, Lang.f("Your marches  %d / %d", [list.size(), slots]))
	if list.is_empty():
		OnlineKit.empty(col, "ui_march", "Nobody is on the road. Tap a field, a lair or a city on the map to send a march.", w)
	for x in list:
		var r := OnlineKit.row(col, w, 90.0, false, func():
			p.shut()
			OnlinePlaces.march(p.hud, int(x["i"])))
		OnlineKit.pic(r, Icons.res(OnlineWords.KIND_ICON.get(x["k"], "ui_march")))
		var n := OnlineRules.count(x.get("units", {}))
		OnlineKit.two(r, OnlineWords.march(x, OnlinePlaces.goal(x)), Lang.f("%d [troop|troops]", n) if n > 0 else "Scouts", w - 620.0)
		var carry: Dictionary = x.get("carry", {}) if x.get("carry") is Dictionary else {}
		if not carry.is_empty():
			var lt := Gallery.loot(r, carry, 20, 28.0)
			lt.size_flags_horizontal = Control.SIZE_SHRINK_END
			lt.custom_minimum_size.x = 150.0
		if x["ph"] != "camp":
			_time(r, x["e"], {"out": "There in %s", "work": "Loaded in %s", "back": "Home in %s"}.get(x["ph"], "%s"))
		if x["ph"] != "back":
			OnlineKit.act(r, "Recall", OnlinePlaces.recall.bind(p.hud, int(x["i"])), 170.0, false, "", 62.0, 22)


static func _time(r: Node, at: Variant, words: String) -> void:
	var l := UiKit.label(r, "", 22, Color(1.0, 0.86, 0.52))
	l.custom_minimum_size.x = 190.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	OnlineKit.clock(l, at, words)


static func _guests(p: OnlinePage) -> void:
	var m: Dictionary = Online.me
	var col := p.column()
	var w := p.w - 14.0
	var hurt: Dictionary = OnlineRules.part(OnlineRules.part(m, "wounded"), "units")
	Gallery.section(col, Lang.f("Wounded  %d / %d beds", [OnlineRules.count(hurt), int(OnlineRules.part(m, "limits").get("beds", 0))]))
	if OnlineRules.count(hurt) == 0:
		OnlineKit.words(col, "Nobody is wounded.", 24, OnlineKit.SOFT, w)
	else:
		Gallery.host(col, hurt, false, 66.0)
		var nx := float(OnlineRules.part(m, "wounded").get("next", 0))
		if OnlineRules.part(m, "stock").get("starving", false):
			OnlineKit.words(col, "Without Grain nobody heals and nobody trains.", 23, OnlineKit.BAD, w)
		elif nx > 0:
			var r := OnlineKit.row(col, w, 62.0)
			OnlineKit.pic(r, Icons.res("ui_heal"), 44)
			OnlineKit.clock(UiKit.label(r, "", 23, OnlineKit.GOOD), nx, "The Hospital heals them one by one. The next in %s.")
	Gallery.section(col, Lang.f("Allies in your city  %d / %d", [_guest_count(m), int(OnlineRules.part(m, "limits").get("guests", 0))]))
	var g := OnlineRules.rows(m, "guests")
	if g.is_empty():
		OnlineKit.words(col, "No ally's troops stand with you. The Embassy makes more room for them.", 24, OnlineKit.SOFT, w)
	for x in g:
		var r := OnlineKit.row(col, w, 90.0)
		OnlineKit.pic(r, Icons.res("ui_defend"))
		OnlineKit.two(r, String(x["name"]), Lang.f("%d [troop|troops]", OnlineRules.count(x["units"])), w - 320.0, Color(1.0, 0.90, 0.66), true)
		OnlineKit.act(r, "Send home", func(): Online.ask("send_home", {"march": int(x["march"])}), 220.0, false, "", 62.0, 22)


static func _guest_count(m: Dictionary) -> int:
	var n := 0
	for x in OnlineRules.rows(m, "guests"):
		n += OnlineRules.count(x["units"])
	return n


# ------------------------------------------------------------------------------------------------------ hold cards

## A troop's card with the online numbers (Details.troop is the same for the one-player realm).
static func troop_card(t: String) -> Dictionary:
	if not UnitDefs.TROOPS.has(t):
		return {}
	var m: Dictionary = Online.me
	var d: Dictionary = UnitDefs.TROOPS[t]
	var s := UnitDefs.troop_stats(t)
	var now := Online.now()
	var cost := UnitDefs.cost(t)
	var strong := Details._against(d["cls"], true)
	var weak := Details._against(d["cls"], false, d.get("full", false))
	return {"title": d["name"], "sub": Details.kind_text(t), "icon": Icons.troop(t),
			"stats": [["Attack", Details.num(s["atk"])], ["Health", Details.num(s["hp"])], ["Defence", Details.num(s["def"])], ["Speed", Lang.f("%.2f", s["speed"])],
			["Carries", UnitDefs.carry(t)], ["Eats", Lang.f("%d Grain an hour", UnitDefs.upkeep(t))],
			["At home", int(OnlineRules.army(m, now).get(t, 0))], ["Wounded", int(OnlineRules.part(OnlineRules.part(m, "wounded"), "units").get(t, 0))]],
			"good": Lang.f("Strong against %s.", strong) if strong != "" else "", "bad": Lang.f("Weak against %s.", weak) if weak != "" else "",
			"lines": [Lang.f("Cost: %s; %s s to train.", [Details.amounts(cost), Details.num(OnlineRules.train_secs(m, t, now))]),
			"" if OnlineRules.unlocked(m, t) else OnlineRules.lock_text(m, t)]}
