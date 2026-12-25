class_name OnlinePlaces
extends RefCounted
## The panels of the online map: a field or lair, another Keeper's city (the player card), a march, an attack on its way.
## Called by OnlineHud.open_site / open_city / open_march.


## What a march of mine goes to, in words ("Hollow lair Lv 3", a player's name).
static func goal(m: Dictionary) -> String:
	var to: Dictionary = m.get("to", {}) if m.get("to") is Dictionary else {}
	if int(to.get("city", 0)) > 0:
		var n := Online.name_of(int(to["city"]))
		return n if n != "" else Lang.t("a city")
	if Online.land == null:
		return Lang.t("a place")
	return OnlineWords.place_lv(Online.land.site(int(to.get("site", 0))))


static func here() -> Vector2i:
	var w := OnlineRules.part(Online.me, "who")
	return Vector2i(int(w.get("q", 0)), int(w.get("r", 0)))


## "12 tiles away, about 25 s for your scouts"
static func _far(h: OnlineHud, parent: Node, q: int, r: int) -> void:
	var d := OnlineLand.dist(here(), Vector2i(q, r))
	Gallery.fact(parent, Icons.res("ui_march"), Lang.f("%d [tile|tiles] away", d))
	var b := OnlineKit.act(parent, "Show on the map", func(): h.look_at_tile(q, r), 250.0, false, "ui_map", 60.0, 21)
	b.visible = h.place != "map" or h.page != null


# ------------------------------------------------------------------------------------------------------ fields and lairs

static func site(h: OnlineHud, id: int) -> void:
	if Online.land == null:
		h.toast("The land is still on its way.")
		return
	var s := Online.land.site(id)
	if s.is_empty():
		return
	h.clear_panel(h, site.bind(h, id), ["place", "marches", "levels", "god"])
	h.watch_me = {"site": id}
	var kind: String = s["kind"]
	var st := Online.site_state(id)
	var gone := int(st[1]) > Online.now()
	var phase := String(Online.season.get("phase", ""))
	var lv := OnlineRules.lair_level(int(s["level"]), phase) if kind == "lair" else int(s["level"])
	var shown := s.duplicate()
	shown["level"] = lv
	h.panel_title(OnlineWords.place_lv(shown), {"node": "fields", "lair": "lair", "shrine": "rites", "heart": "powers", "gate": "powers"}.get(kind, "pass"))
	var facts := h.panel_row(10)
	Gallery.fact(facts, Icons.res("ui_map"), OnlineWords.RING[OnlineLand.ring(s["q"], s["r"])])
	Gallery.fact(facts, Icons.res("ui_scout"), OnlineWords.spot(s["q"], s["r"]))
	_far(h, facts, s["q"], s["r"])
	match kind:
		"node":
			var full := OnlineLand.field_size(int(s["level"]))
			var row := h.panel_row()
			OnlineKit.pic(row, Icons.res(s["good"]), 56)
			if gone:
				OnlineKit.timer(row, int(st[1]) - 120000, st[1], "Grown back in %s", 40.0, 22)
			else:
				Gallery.bar(row, float(st[0]), full, "%s / %s" % [Lang.group(int(st[0])), Lang.group(full)], 40.0, 22)
			_go(h, [["gather", "Gather", not gone], ["scout", "Scout", true]], {"site": id})
		"lair":
			var row := h.panel_row()
			UiKit.label(row, "Enemy", 23, OnlineKit.SOFT).custom_minimum_size.x = 90.0
			Gallery.host(row, Game.garrison(lv), true, 62.0)
			var loot := h.panel_row()
			UiKit.label(loot, "Loot", 23, OnlineKit.SOFT).custom_minimum_size.x = 90.0
			Gallery.loot(loot, Game.loot(lv))
			if gone:
				OnlineKit.timer(h.panel_row(), int(st[1]) - 150000, st[1], "Cleared. The Hollow return in %s", 40.0, 22)
			_go(h, [["hunt", "Hunt", not gone], ["scout", "Scout", true]], {"site": id})
		_:
			OnlineKit.words(h.pbox, _closed(id, kind), 24, OnlineKit.CREAM, h.pw)


## What a Pass, Gate, shrine or the Heart is for now.
static func _closed(id: int, kind: String) -> String:
	var open := (int(Online.season.get("open", 0)) >> (id - 1)) & 1 == 1 if id >= 1 and id <= 18 else false
	match kind:
		"pass1", "pass2":
			if open:
				return "The way is open for everybody."
			return Lang.f("Closed. It opens for everybody on day %d.", Season.OUTER_PASS_DAY if kind == "pass1" else Season.INNER_DAY)
		"gate":
			return "The way into the Godwell is open." if open else "Closed. The Gates open in Ascension."
		"shrine":
			return "A shrine of the old gods. It cannot be taken yet."
	return "Here the last war ends. It cannot be taken yet."


## The things to do, side by side; each opens the composer.
static func _go(h: OnlineHud, acts: Array, to: Dictionary) -> void:
	var row := h.panel_row(14)
	for a in acts:
		var b := UiKit.button(row, a[1], func(): OnlineArmy.compose(h, a[0], to), 270, 76)
		b.icon = Icons.res(OnlineWords.KIND_ICON[a[0]])
		b.disabled = not a[2]
		b.set_meta("fit_w", 300.0)
		b.add_theme_font_size_override("font_size", 27)
		if a[0] in ["gather", "hunt", "attack"]:
			b.set_meta("primary", true)
	if OnlineRules.slots(Online.me) == 0:
		var l := OnlineKit.words(row, "All your marches are out.", 22, OnlineKit.BAD, 300.0)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


# ------------------------------------------------------------------------------------------------------ a Keeper

## The player card. `known`: a city as `find` or a list gave it.
static func city(h: OnlineHud, id: int, known := {}) -> void:
	if id == Online.account:
		_mine(h)
		return
	var c: Dictionary = known if not known.is_empty() else Online.city_of(id)
	_city(h, id, c)
	Online.ask("city", {"city": id}, func(ok: bool, d: Dictionary, code: String):
		if not is_instance_valid(h) or h.watch_me.get("city", -1) != id:
			return
		if ok:
			Online.names[id] = String(d["n"])
			_city(h, id, d)
		elif code == "not_found":
			h.refuse(OnlineWords.refusal(code))
			h.close_panel(), true)


static func _city(h: OnlineHud, id: int, c: Dictionary) -> void:
	h.clear_panel(h, _city.bind(h, id, c), ["ally"])
	h.watch_me = {"city": id}
	if c.is_empty():
		h.panel_title("Another Keeper", "city")
		OnlineKit.words(h.pbox, "Asking the world ...", 25, OnlineKit.SOFT, h.pw)
		return
	var dm := OnlineRules.domain_of(int(c["d"]))
	var st := clampi(int(c.get("s", 0)), 0, 4)
	var t := h.panel_title(OnlineKit.tagged(c.get("t"), String(c["n"])), "city")
	OnlineKit.said(t)
	var body := h.panel_row(18)
	OnlineKit.god_face(body, dm, st, 132.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(v)
	var facts := HFlowContainer.new()
	facts.add_theme_constant_override("h_separation", 10)
	facts.add_theme_constant_override("v_separation", 8)
	v.add_child(facts)
	Gallery.fact(facts, Icons.domain(dm), Lang.f("%s, %s", [UnitDefs.DOMAINS[dm]["name"], UnitDefs.STAGES[st]]), (UnitDefs.DOMAINS[dm]["col"] as Color).lightened(0.35))
	Gallery.fact(facts, Icons.res("ui_crown"), Lang.group(int(c.get("p", 0))), Color(1.0, 0.88, 0.62))
	Gallery.fact(facts, Icons.res("ui_march"), Lang.f("%d [tile|tiles] away", OnlineLand.dist(here(), Vector2i(int(c["q"]), int(c["r"])))))
	if c.has("alliance"):
		OnlineKit.said(Gallery.fact(facts, Icons.res("ui_banner"), "%s · %s" % [c["alliance"], Lang.t(OnlineWords.rank(int(c.get("rank", 1))))]))
	if float(c.get("w", 0)) > Online.now():
		OnlineKit.clock(Gallery.fact(facts, Icons.res("ui_defend"), "", OnlineKit.GOOD), c["w"], "Shield %s", "No shield")
	if int(c.get("b", 0)) == 1:
		Gallery.fact(facts, Icons.res("ui_menu"), "Played by the world", OnlineKit.SOFT)
	var ally := int(c.get("a", 0)) != 0 and int(c.get("a", 0)) == int(OnlineRules.part(Online.me, "ally").get("id", 0))
	var why := ""
	if not ally:
		if float(c.get("w", 0)) > Online.now():
			why = OnlineWords.refusal("shielded")
		elif OnlineRules.stage(Online.me) - st >= OnlineRules.STAGE_GAP:
			why = OnlineWords.refusal("stage_gap")
	if why != "":
		OnlineKit.words(v, why, 22, OnlineKit.SOFT, h.pw - 160.0)
	_go(h, ([["reinforce", "Reinforce", true]] if ally else [["attack", "Attack", why == ""]]) + [["scout", "Scout", true]], {"city": id})
	var row := h.panel_row(10)
	var bw := floorf((h.pw - 30.0) / 4.0)
	OnlineKit.act(row, "Talk", func(): OnlineChat.open(h, "world", "@%s " % c["n"]), bw, false, "ui_horn", 62.0, 21)
	OnlineKit.act(row, "Unblock" if Online.blocked.has(id) else "Block", func(): OnlineChat.block(h, id, String(c["n"])), bw, false, "ui_lock", 62.0, 21)
	OnlineKit.act(row, "Report", func(): OnlineChat.report(h, id, String(c["n"])), bw, false, "ui_mail", 62.0, 21)
	OnlineKit.act(row, "Show on the map", func(): h.look_at_tile(int(c["q"]), int(c["r"])), bw, false, "ui_map", 62.0, 21)


static func _mine(h: OnlineHud) -> void:
	h.clear_panel(h, _mine.bind(h), ["who", "power", "army", "guests"])
	h.watch_me = {"city": Online.account}
	var m: Dictionary = Online.me
	h.panel_title("Your city", "city")
	var facts := h.panel_row(10)
	Gallery.fact(facts, Icons.res("ui_city"), Lang.f("Sanctum %d", OnlineRules.level(m, "sanctum")))
	Gallery.fact(facts, Icons.res("class_infantry"), Lang.group(OnlineRules.count(OnlineRules.army(m, Online.now()))))
	Gallery.fact(facts, Icons.res("ui_scout"), OnlineWords.spot(here().x, here().y))
	if OnlineRules.shielded(m, Online.now()):
		OnlineKit.clock(Gallery.fact(facts, Icons.res("ui_defend"), "", OnlineKit.GOOD), OnlineRules.part(m, "who")["shield"], "Shield %s", "No shield")
	var row := h.panel_row(14)
	if h.place == "map":
		var b := UiKit.button(row, "Enter city", func(): OnlineHud.to_city(h.get_tree()), 300, 76)
		b.set_meta("primary", true)
	UiKit.button(row, "Army", func(): OnlineArmy.open(h, "train"), 250, 76)
	UiKit.button(row, "Marches", func(): OnlineArmy.open(h, "marches"), 250, 76)


# ------------------------------------------------------------------------------------------------------ marches

static func march(h: OnlineHud, id: int) -> void:
	var m := Online.march_of(id)
	if m.is_empty():
		h.toast("That march is out of sight.")
		return
	h.clear_panel(h, march.bind(h, id), ["marches"])
	h.watch_me = {"march": id}
	var mine := int(m["o"]) == Online.account
	if mine:
		h.panel_title(OnlineWords.march(m, goal(m)), "war")
		var row := h.panel_row(12)
		OnlineKit.pic(row, Icons.res(OnlineWords.KIND_ICON.get(m["k"], "ui_march")), 56)
		if m["ph"] == "camp":
			OnlineKit.words(row, "Your troops stand in your ally's city until you call them.", 23, OnlineKit.CREAM, h.pw - 80.0)
		else:
			OnlineKit.timer(row, m["s"], m["e"], {"out": "There in %s", "work": "Loaded in %s", "back": "Home in %s"}.get(m["ph"], "%s"), 40.0, 22)
		if OnlineRules.count(m.get("units", {})) > 0:
			Gallery.host(h.pbox, m["units"], false, 60.0)
		var carry: Dictionary = m.get("carry", {}) if m.get("carry") is Dictionary else {}
		if not carry.is_empty():
			var lr := h.panel_row()
			UiKit.label(lr, "They carry", 23, OnlineKit.SOFT)
			Gallery.loot(lr, carry)
		if m["ph"] != "back":
			UiKit.button(h.panel_row(), "Recall", func(): recall(h, id), 300, 76)
		return
	OnlineKit.said(h.panel_title(OnlineKit.tagged(m.get("t"), String(m.get("n", ""))), "war"))
	var row2 := h.panel_row(18)
	OnlineKit.god_face(row2, OnlineRules.domain_of(int(m.get("d", 0))), 2 if m.has("g") else 0, 96.0)
	var v := OnlineKit.two(row2, OnlineWords.SIZE[clampi(int(m.get("z", 0)), 0, 3)], {"out": "On its way", "work": "At work in a field", "back": "On its way home"}.get(m["ph"], ""), h.pw - 130.0)
	if m.has("g"):
		OnlineKit.line(v, "Their god leads it.", 21, Color(1.0, 0.82, 0.55), h.pw - 130.0)
	UiKit.button(h.panel_row(), "Who is that?", func(): city(h, int(m["o"])), 300, 76)


static func recall(h: OnlineHud, id: int) -> void:
	Online.ask("recall", {"march": id}, func(ok: bool, _d: Dictionary, _code: String):
		if ok and is_instance_valid(h):
			SfxBus.play("order_move")
			h.toast("Your march turns for home."))


## An attack on my city: who, how many, how long, and what can still be done.
static func incoming(h: OnlineHud, a: Dictionary) -> void:
	h.clear_panel(h, func():
		for x in OnlineRules.rows(Online.me, "incoming"):
			if int(x["march"]) == int(a["march"]):
				return
		h.close_panel(), ["incoming"])
	h.panel_title(Lang.f("%s attacks your city", String(a["name"])), "defeat")
	var row := h.panel_row(12)
	OnlineKit.pic(row, Icons.res("ui_horn"), 64)
	var v := OnlineKit.two(row, OnlineWords.SIZE[clampi(int(a.get("size", 0)), 0, 3)], "", h.pw - 90.0, Color(1.0, 0.72, 0.6))
	OnlineKit.clock(UiKit.label(v, "", 28, Color.WHITE), a["end"], "Here in %s", "They are here.")
	var home_ := OnlineRules.count(OnlineRules.army(Online.me, Online.now()))
	OnlineKit.words(h.pbox, Lang.f("%d [troop stands|troops stand] at home behind walls of level %d. Marches you call back in time fight beside them.", [home_, OnlineRules.level(Online.me, "walls")]), 23, OnlineKit.CREAM, h.pw)
	var row2 := h.panel_row(14)
	UiKit.button(row2, "Marches", func(): OnlineArmy.open(h, "marches"), 290, 76).set_meta("primary", true)
	UiKit.button(row2, "Who is that?", func(): city(h, int(a["by"])), 290, 76)
	if not OnlineRules.part(Online.me, "ally").is_empty():
		UiKit.button(row2, "Tell the alliance", func(): OnlineChat.open(h, "ally", Lang.f("%s attacks my city! Help!", String(a["name"]))), 330, 76).set_meta("fit_w", 350.0)
