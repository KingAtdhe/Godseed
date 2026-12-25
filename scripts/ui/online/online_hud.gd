class_name OnlineHud
extends CanvasLayer
## The HUD of the online world: the same layer over the shared map (scripts/world/online_map.gd) and over your city. The god's plate, the
## stocks, the day; on the left what is under way (attacks coming, marches, timers); on the right the medals; the last chat line at the
## foot; panels for a place, a city, a march and the march composer; the big pages (OnlinePage). It reads Online and sends wishes; it
## keeps nothing of the world itself.
##
## For the map view: add `OnlineHud.new()` to the scene. It gives
##   OnlineHud.open_city(id), open_site(id), open_march(id), compose(kind, target), say(text), close_panel_now()
##   signals `home` (centre on my city), `whole_world` (zoom out / in), `show_tile(q, r)` (centre there), `panel_opened`, `panel_closed`
##   `blockers`: the controls under which a touch does not belong to the map (over(point) asks them all)
##   `OnlineHud.pending`: {"q", "r"} where to look when the map opens (it takes it and empties it), else at my own city.

signal home
signal whole_world
signal show_tile(q: int, r: int)
signal panel_opened
signal panel_closed

const MAP := "res://scenes/world/OnlineMap.tscn"
const CITY := "res://scenes/city/OnlineCity.tscn"
const GATE := "res://scenes/ui/OnlineGate.tscn"
const TITLE := "res://scenes/ui/Title.tscn"
const NAV_W := 144.0

static var current: OnlineHud
static var pending := {}

var place := "map"            # "map" or "city": which medals stand on the right
var blockers: Array[Control] = []
var cards: Control            # big pages and cards over the screen
var page: OnlinePage
var panel: PanelContainer     # the panel at the foot: a place, a city, a march, the composer, a building
var pbox: VBoxContainer
var panel_owner: Object       # who filled the panel last (the city scene does too)
var pw := 0.0                 # the panel's width for its contents
var tight := false            # a low screen (larger text at 16:9)
var again := Callable()       # builds the panel's contents anew
var again_for: Array = []     # sections of `me` that ask for it
var watch_me := {}            # when the panel shows a site or a city: {"site": id} or {"city": id}

var _god: Plate
var _day: Day
var _row: Hud.Row
var _chips := {}
var _left: VBoxContainer
var _nav: VBoxContainer
var _medals := {}
var _chat: Button
var _chat_l: Label
var _line: PanelContainer     # "The line is down ..."
var _line_l: Label
var _toast: Label
var _toast_tween: Tween
var _toast_lane := false
var _dirty := {}
var _t := 0.0
var _slow := 0.0
var _seen_in := {}            # attacks already announced
var _left_key := ""


func _init(where := "map") -> void:
	place = where
	name = "OnlineHud"
	layer = 5


# ------------------------------------------------------------------------------------------------------ for the map view

static func open_city(id: int) -> void:
	if is_instance_valid(current):
		OnlineCards.city(current, id)


static func open_site(id: int) -> void:
	if is_instance_valid(current):
		OnlineCards.site(current, id)


static func open_march(id: int) -> void:
	if is_instance_valid(current):
		OnlineCards.march(current, id)


## `kind`: gather, hunt, scout, attack or reinforce. `target`: {"site": id} or {"city": id}; a plain number is a site for gather and hunt, a
## city for attack and reinforce.
static func compose(kind: String, target: Variant) -> void:
	if is_instance_valid(current):
		var to: Dictionary = target if target is Dictionary else ({"city": int(target)} if kind in ["attack", "reinforce"] else {"site": int(target)})
		OnlineArmy.compose(current, kind, to)


static func say(t: String) -> void:
	if is_instance_valid(current):
		current.toast(t)


static func close_panel_now() -> void:
	if is_instance_valid(current):
		current.close_panel()


## Does a touch here belong to the HUD?
func over(p: Vector2) -> bool:
	for c in blockers:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			return true
	return false


## Android's back: the topmost card, the page, the panel; false when nothing was open.
func back() -> bool:
	if UiKit.back_closes_card(get_tree()):
		return true
	if panel.visible:
		close_panel()
		return true
	return false


# ------------------------------------------------------------------------------------------------------ going places

## Into the online world: the one-player realm stands still meanwhile (its clock is the phone's, not the server's).
static func arrive(tree: SceneTree) -> void:
	var game := tree.root.get_node_or_null("Game")
	if game:
		game.set_process(false)
	Veil.sign = OnlineRules.domain(Online.me)


static func leave_world(tree: SceneTree) -> void:
	Online.stop()
	var game := tree.root.get_node_or_null("Game")
	if game:
		game.set_process(true)
	Veil.go(tree, TITLE)


static func to_map(tree: SceneTree, look := {}) -> void:
	pending = look
	if ResourceLoader.exists(MAP):
		Veil.sign = OnlineRules.domain(Online.me)
		Veil.go(tree, MAP)
	else:
		say("The shared map is not in this build.")


static func to_city(tree: SceneTree) -> void:
	Veil.sign = OnlineRules.domain(Online.me)
	Veil.go(tree, CITY)


## Shows a tile on the map, from wherever we are.
func look_at_tile(q: int, r: int) -> void:
	close_page()
	close_panel()
	if place == "map":
		show_tile.emit(q, r)
	else:
		to_map(get_tree(), {"q": q, "r": r})


# ------------------------------------------------------------------------------------------------------ building it

func _ready() -> void:
	current = self
	_top()
	_left = VBoxContainer.new()
	_left.name = "Left"
	_left.position = Vector2(12, Hud.TOP_FOOT)
	_left.add_theme_constant_override("separation", 6)
	_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_left)
	_build_nav()
	_build_chat()
	_build_panel()
	cards = Control.new()
	cards.set_anchors_preset(Control.PRESET_FULL_RECT)
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cards)
	_line = PanelContainer.new()
	_line.name = "Line"
	_line.add_theme_stylebox_override("panel", UiSkin.plate("plaque", 40.0, 9.0, Color(1.35, 0.72, 0.60)))
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.anchor_left = 0.5
	_line.anchor_right = 0.5
	_line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_line.offset_top = 8.0
	_line.visible = false
	add_child(_line)
	_line_l = UiKit.label(_line, "", 24, Color(1.0, 0.93, 0.85))
	_line_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast = UiKit.label(self, "", 30, Color.WHITE)
	_toast.name = "Toast"
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	Online.me_changed.connect(_on_me)
	Online.status_changed.connect(_on_status)
	Online.pushed.connect(_on_push)
	Online.refused.connect(_on_refused)
	Online.marches_changed.connect(_on_marches)
	Online.chat_changed.connect(_on_chat)
	Online.chunk_changed.connect(_on_chunk)
	for a in OnlineRules.rows(Online.me, "incoming"):
		_seen_in[int(a["march"])] = true
	refresh()
	_on_status()


func _exit_tree() -> void:
	if current == self:
		current = null


func _top() -> void:
	var shade := TextureRect.new()
	shade.texture = UiSkin.tex("shade_top")
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.anchor_right = 1.0
	shade.offset_bottom = 128.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var bar := Control.new()
	bar.anchor_right = 1.0
	bar.offset_bottom = Hud.ROW_FOOT
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	_god = Plate.new()
	bar.add_child(_god)
	_god.pressed.connect(func(): OnlineGod.open(self))
	var menu := Hud.medal(bar, "", Icons.res("ui_menu"), open_menu, 68.0)
	menu.name = "Menu"
	menu.anchor_left = 1.0
	menu.anchor_right = 1.0
	menu.offset_left = -80.0
	menu.offset_right = -12.0
	menu.offset_top = 6.0
	menu.offset_bottom = 74.0
	_day = Day.new()
	bar.add_child(_day)
	_day.anchor_left = 1.0
	_day.anchor_right = 1.0
	_day.offset_left = -80.0 - Hud.DayPlate.W - 8.0
	_day.offset_right = -88.0
	_day.offset_top = 6.0
	_day.offset_bottom = 72.0
	_day.pressed.connect(func(): OnlineMenu.season(self))
	HoldCard.on(_day, OnlineMenu.day_card)
	_row = Hud.Row.new()
	_row.anchor_right = 1.0
	_row.offset_left = Hud.GOD_W + 14.0
	_row.offset_right = -(88.0 + Hud.DayPlate.W + 20.0)
	_row.offset_top = 10.0
	_row.offset_bottom = 66.0
	bar.add_child(_row)
	for r in OnlineRules.RES:
		_chips[r] = _row.chip(Icons.res(r), OnlineMenu.stock_card.bind(r))
	_chips["power"] = _row.chip(Icons.res("ui_crown"), {"title": "Power", "icon": Icons.res("ui_crown"),
			"lines": ["What your buildings, research and troops are worth together. Every Keeper sees yours, and you see theirs."]}, Color(1.0, 0.88, 0.62))
	_chips["troops"] = _row.chip(Icons.res("class_infantry"), OnlineMenu.army_card)
	_chips["marches"] = _row.chip(Icons.res("ui_march"), OnlineMenu.army_card)
	_row._lay.call_deferred()
	blockers.append_array([_god, _row, _day, menu])


func _build_nav() -> void:
	_nav = VBoxContainer.new()
	_nav.name = "Nav"
	_nav.add_theme_constant_override("separation", 5)
	_nav.anchor_left = 1.0
	_nav.anchor_right = 1.0
	_nav.anchor_top = 1.0
	_nav.anchor_bottom = 1.0
	_nav.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_nav.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_nav.offset_left = -6 - NAV_W
	_nav.offset_right = -6
	_nav.offset_top = -6
	_nav.offset_bottom = -6
	add_child(_nav)
	blockers.append(_nav)
	_medal("mail", "Mail", "ui_mail", func(): OnlineMail.open(self))
	_medal("alliance", "Alliance", "ui_banner", func(): OnlineAlliance.open(self))
	if place == "map":
		_medal("army", "Marches", "ui_march", func(): OnlineArmy.open(self, "marches"))
		_medals["city"] = Hud.medal(_nav, "My city", Icons.res("ui_city"), func(): to_city(get_tree()), 122.0, "medal_big", NAV_W)
		var col := VBoxContainer.new()      # beside the corner where the map keeps its small map
		col.name = "Corner"
		col.anchor_top = 1.0
		col.anchor_bottom = 1.0
		col.grow_vertical = Control.GROW_DIRECTION_BEGIN
		col.offset_left = 12
		col.offset_right = 12 + 150
		col.offset_bottom = -8
		col.offset_top = -8
		col.add_theme_constant_override("separation", 4)
		add_child(col)
		_medals["home"] = Hud.medal(col, "To my city", Icons.res("ui_tower"), func(): home.emit(), 76.0, "medal", 150.0)
		_medals["world"] = Hud.medal(col, "Whole world", Icons.res("ui_godwell"), func(): whole_world.emit(), 76.0, "medal", 150.0)
		blockers.append(col)
	else:
		_medal("train", "Army", "ui_train", func(): OnlineArmy.open(self, "train"))
		_medal("collect", "Collect all", "ui_gather", collect_all)
		_medals["map"] = Hud.medal(_nav, "World map", Icons.res("ui_map"), func(): to_map(get_tree()), 122.0, "medal_big", NAV_W)


func _medal(key: String, words: String, icon: String, cb: Callable) -> void:
	_medals[key] = Hud.medal(_nav, words, Icons.res(icon), cb, 88.0, "medal", NAV_W)


## The last chat line at the foot of the screen; a tap opens the chat.
func _build_chat() -> void:
	_chat = Button.new()
	_chat.name = "Chat"
	_chat.set_meta("bare", true)
	_chat.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled"]:
		_chat.add_theme_stylebox_override(st, UiSkin.plate("plaque", 0.0, 0.0, Color.WHITE if st != "pressed" else Color(1.4, 1.2, 0.8)))
	_chat.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_chat.custom_minimum_size = Vector2(300, 60)
	_chat.anchor_left = 0.0
	_chat.anchor_right = 1.0
	_chat.anchor_top = 1.0
	_chat.anchor_bottom = 1.0
	_chat.offset_top = -68
	_chat.offset_bottom = -8
	add_child(_chat)
	blockers.append(_chat)
	_chat_l = UiKit.label(_chat, "", 22, OnlineKit.CREAM)
	OnlineKit.said(_chat_l)
	_chat_l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chat_l.offset_left = 76
	_chat_l.offset_right = -30
	_chat_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chat_l.clip_text = true
	_chat_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_chat_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := UiKit.picture(Icons.res("ui_horn"), 46)
	ic.position = Vector2(24, 7)
	ic.size = Vector2(46, 46)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat.add_child(ic)
	_chat.pressed.connect(func(): OnlineChat.open(self))
	get_viewport().size_changed.connect(_lay_chat)
	_lay_chat()


## As wide as the room between the corners, 860 at most.
func _lay_chat() -> void:
	if not is_instance_valid(_chat) or not _chat.is_inside_tree():
		return
	var v := _chat.get_viewport_rect().size.x
	var l := Hud.SIDE_L + 14.0
	var free := v - l - Hud.SIDE_R - 14.0
	var cw := minf(free, 860.0)
	_chat.offset_left = l + (free - cw) * 0.5
	_chat.offset_right = -(v - _chat.offset_left - cw)


func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.name = "Panel"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_top = -20
	panel.offset_bottom = -20
	panel.add_theme_stylebox_override("panel", UiSkin.panel())
	panel.visible = false
	add_child(panel)
	blockers.append(panel)
	pbox = VBoxContainer.new()
	pbox.add_theme_constant_override("separation", 10)
	UiKit.scroll_into(panel, pbox)


# ------------------------------------------------------------------------------------------------------ the panel at the foot

## Empties the panel for new contents. `again_`: builds them anew when one of the sections `for_` of `me` changes.
func clear_panel(who: Object, again_ := Callable(), for_: Array = []) -> void:
	close_page()
	if not panel.visible:
		SfxBus.play("panel_open")
		UiKit.appear(panel)
	panel_owner = who
	again = again_
	again_for = for_
	watch_me = {}
	pw = clampf(panel.get_viewport_rect().size.x - Hud.SIDE_L - Hud.SIDE_R - 86.0, 720.0, 1180.0)
	tight = panel.get_viewport_rect().size.y < 1000.0
	panel.set_meta("shift", (Hud.SIDE_L - Hud.SIDE_R) * 0.5)
	pbox.add_theme_constant_override("separation", 6 if tight else 10)
	for c in pbox.get_children():
		pbox.remove_child(c)
		c.queue_free()
	panel.visible = true
	_chat.visible = false
	panel_opened.emit()


func close_panel() -> void:
	if not panel.visible:
		return
	SfxBus.play("panel_close")
	panel.visible = false
	panel_owner = null
	again = Callable()
	watch_me = {}
	_chat.visible = true
	panel_closed.emit()


func close_page() -> void:
	if is_instance_valid(page) and not page.is_queued_for_deletion():
		page.queue_free()
	page = null


## The painted strip over the panel, with its X.
func panel_title(t: String, head: String) -> Label:
	var h := UiSkin.header(pbox, t, head, 36 if not tight else 33, 92.0 if not tight else 76.0)
	UiKit.shrink(h, pw - 84.0 - 62.0)
	UiKit.close_x(h, close_panel)
	return h


func panel_row(gap := 12) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	r.custom_minimum_size = Vector2(pw, 0)
	pbox.add_child(r)
	return r


## A card in the middle (UiKit.modal), over a page too. Back closes it.
func modal(title: String, width := 860, head := "") -> VBoxContainer:
	var b := UiKit.modal(cards, title, width, head)
	blockers = blockers.filter(func(c): return is_instance_valid(c))
	blockers.append(b.get_meta("backdrop"))
	if head != "":
		UiKit.close_x(b.get_child(0).get_child(-1), func(): UiKit.close_modal(b))
	return b


## A question with two answers.
func confirm(title: String, words: String, yes: String, cb: Callable, no := "No") -> void:
	var b := modal(title, 900)
	OnlineKit.words(b, words, 27, OnlineKit.CREAM, 800, true)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	b.add_child(row)
	for a in [[yes, cb], [no, Callable()]]:
		UiKit.button(row, a[0], func():
			UiKit.close_modal(b)
			if (a[1] as Callable).is_valid():
				a[1].call(), 340, 78).set_meta("fit_w", 360.0)


# ------------------------------------------------------------------------------------------------------ toasts

func toast(t: String) -> void:
	if t == "":
		return
	_toast.text = Lang.t(t)
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_place_toast()
	var tw := create_tween()
	_toast_tween = tw
	tw.tween_interval(2.6)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.8)


func refuse(t: String) -> void:
	SfxBus.play("error")
	toast(t)


func _open_card() -> bool:
	if panel.visible:
		return true
	for c in cards.get_children():
		if not c.is_queued_for_deletion():
			return true
	return false


func _place_toast() -> void:
	_toast_lane = _open_card()
	if is_instance_valid(page) and not page.is_queued_for_deletion():      # a page fills the screen: over its foot
		var v := _toast.get_viewport_rect().size
		UiKit.place_toast(_toast, false, 0.0, 200.0)
		_toast.position.y = v.y - _toast.size.y - 24.0
		_toast_lane = true
		return
	var v2 := _toast.get_viewport_rect().size
	var corner := get_node_or_null("Corner") as Control      # the map's two medals: the lane ends over them
	var foot := corner.get_global_rect().position.y - 10.0 if corner else v2.y - 20.0
	UiKit.place_toast(_toast, _toast_lane, 132.0, 340.0, _left.get_global_rect().end.y, foot, UiKit.lane_free(panel) if _toast_lane else 0.0)


# ------------------------------------------------------------------------------------------------------ keeping it true

func _on_me(sections: PackedStringArray) -> void:
	for s in sections:
		_dirty[s] = true


func _on_marches() -> void:
	_dirty["marches"] = true


func _on_chunk(_c: int) -> void:
	if not watch_me.is_empty():
		_dirty["place"] = true


func _on_chat(_channel: String) -> void:
	_last_line()


func _process(d: float) -> void:
	_t -= d
	_slow -= d
	if _toast.modulate.a > 0.01 and _open_card() != _toast_lane:
		_place_toast()
	if _t > 0.0:
		return
	_t = 0.25
	OnlineKit.tick(get_tree())
	_tell_line()
	if not _dirty.is_empty():
		var was := _dirty
		_dirty = {}
		refresh()
		if is_instance_valid(page) and not page.is_queued_for_deletion() and (page.cares.has("*") or page.cares.any(func(s): return was.has(s))):
			page.later()
		if panel.visible and again.is_valid() and again_for.any(func(s): return was.has(s)):
			again.call()
	elif _slow <= 0.0:      # Grain is eaten, output grows, troops come out of the yards by themselves
		refresh()
	if _slow <= 0.0:
		_slow = 1.0


func refresh() -> void:
	var m: Dictionary = Online.me
	if m.is_empty():
		return
	var now := Online.now()
	_god.refresh()
	_day.refresh()
	for r in OnlineRules.RES:
		_chips[r].text = _short(OnlineRules.have(m, r, now))
	_chips["grain"].col = OnlineKit.BAD if OnlineRules.part(m, "stock").get("starving", false) else Color.WHITE
	_chips["power"].text = _short(int(m.get("power", 0)))
	_chips["troops"].text = UiKit.short(OnlineRules.count(OnlineRules.army(m, now)))
	_chips["marches"].text = "%d/%d" % [OnlineRules.rows(m, "marches").size(), int(OnlineRules.part(m, "limits").get("slots", 0))]
	var mail := int(OnlineRules.part(m, "mail").get("unread", 0))
	Hud.badge(_medals["mail"], str(mini(mail, 99)) if mail > 0 else "")
	var al := OnlineRules.part(m, "ally")
	var todo := int(al.get("help", 0)) + int(al.get("asks", 0))
	Hud.badge(_medals["alliance"], str(mini(todo, 99)) if todo > 0 else "", true)
	if _medals.has("collect"):
		var full := 0
		for id in OnlineRules.part(m, "prod"):
			var w := OnlineRules.waiting(m, id, now)
			full += 1 if w[1] > 0.0 and w[0] >= w[1] * 0.25 else 0
		Hud.badge(_medals["collect"], str(full) if full > 0 else "", true)
	_fill_left(m, now)
	_last_line()


## Eight chips in the row, not seven: "120k" instead of "120.1k".
static func _short(n: int) -> String:
	return "%dk" % (n / 1000) if n >= 100000 and n < 1000000 else UiKit.short(n)


# ------------------------------------------------------------------------------------------------------ what is under way (left)

func _fill_left(m: Dictionary, now: int) -> void:
	var list := []      # [key, icon, words, until (0 = no time), tone, what a tap does]
	for a in OnlineRules.rows(m, "incoming"):
		list.append(["in%d" % int(a["march"]), "ui_horn", Lang.f("%s attacks your city", String(a["name"])), a["end"], "alarm", OnlineCards.incoming.bind(self, a)])
	var mine := OnlineRules.rows(m, "marches")
	var room := 5 if not tight else 4
	if place == "map":
		for x in mine:
			list.append(["m%d%s" % [int(x["i"]), x["ph"]], OnlineWords.KIND_ICON.get(x["k"], "ui_march"), OnlineWords.march(x, OnlineCards.goal(x)),
					x["e"] if x["ph"] != "camp" else 0, "", open_march.bind(int(x["i"]))])
	elif not mine.is_empty():
		var next := INF
		for x in mine:
			if x["ph"] == "back":
				next = minf(next, float(x["e"]))
		list.append(["marches%d" % mine.size(), "ui_march", Lang.f("%d [march|marches] out", mine.size()), next if next < INF else 0, "", func(): OnlineArmy.open(self, "marches")])
	if place == "city":
		for j in OnlineRules.rows(m, "build"):
			list.append(["b%s%d" % [j["id"], int(j["to"])], "ui_build", Lang.f("%s to level %d", [Buildings.DEFS[j["id"]]["name"], int(j["to"])]), j["end"], "", _show_building.bind(j["id"])])
		if m.get("study") is Dictionary:
			var j: Dictionary = m["study"]
			list.append(["s%s" % j["id"], "ui_codex", Lang.f("%s to level %d", [Buildings.RESEARCH[j["id"]]["name"], int(j["to"])]), j["end"], "", _show_building.bind("academy")])
		var tr := OnlineRules.rows(m, "train").filter(func(b): return float(b["end"]) > now)
		if not tr.is_empty():
			list.append(["t%d" % tr.size(), "ui_train", Lang.f("Training %s", Lang.count(int(tr[0]["n"]) - OnlineRules.trained(tr[0], now), UnitDefs.TROOPS[tr[0]["type"]]["name"])), tr[-1]["end"], "",
					func(): OnlineArmy.open(self, "train")])
	if OnlineRules.shielded(m, now):
		list.append(["shield", "ui_defend", Lang.t("Newcomer's shield"), OnlineRules.part(m, "who")["shield"], "good", OnlineMenu.shield.bind(self)])
	if list.size() > room:
		list = list.slice(0, room - 1) + [["more%d" % list.size(), "ui_march", Lang.f("%d more", list.size() - room + 1), 0, "", func(): OnlineArmy.open(self, "marches")]]
	var key := "|".join(list.map(func(e): return "%s:%s:%s" % [e[0], e[2], e[3]]))
	if key == _left_key:
		return
	_left_key = key
	for c in _left.get_children():
		blockers.erase(c)
		_left.remove_child(c)
		c.queue_free()
	for e in list:
		_left_chip(e)


const CHIP_W := 326.0

func _left_chip(e: Array) -> void:
	var b := Button.new()
	b.set_meta("bare", true)
	b.name = "Chip_" + String(e[0])
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(CHIP_W, 62)
	var tint: Color = {"alarm": Color(1.75, 0.72, 0.62), "good": Color(0.82, 1.08, 0.86)}.get(e[4], Color.WHITE)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, UiSkin.plate("chip", 0.0, 0.0, tint if st != "pressed" else tint * 1.3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(e[5])
	_left.add_child(b)
	blockers.append(b)
	var ic := UiKit.picture(Icons.res(e[1]), 48)
	ic.position = Vector2(10, 7)
	ic.size = Vector2(48, 48)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	var timed := float(e[3]) > 0.0
	var l := UiKit.label(b, e[2], 21, Color(1.0, 0.96, 0.88))
	OnlineKit.said(l)
	l.position = Vector2(62, 5 if timed else 0)
	l.size = Vector2(CHIP_W - 84.0, 28 if timed else 62)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UiKit.shrink(l, CHIP_W - 86.0)
	if timed:
		var c := UiKit.label(b, "", 21, Color(1.0, 0.86, 0.52))
		c.position = Vector2(62, 30)
		c.size = Vector2(CHIP_W - 84.0, 26)
		c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		OnlineKit.clock(c, e[3])
	if e[4] == "alarm" and not GameSettings.reduce_motion:
		var tw := b.create_tween().set_loops()
		tw.tween_property(b, "modulate", Color(1.35, 1.2, 1.15), 0.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(b, "modulate", Color.WHITE, 0.5).set_trans(Tween.TRANS_SINE)


func _show_building(id: String) -> void:
	var sc := get_tree().current_scene
	if sc.has_method("show_building"):
		sc.show_building(id)


# ------------------------------------------------------------------------------------------------------ the line, the chat

func _last_line() -> void:
	var best := {}
	for c in ["ally", "world"]:
		var l: Array = Online.lines[c]
		if not l.is_empty() and (best.is_empty() or int(l[-1]["i"]) > int(best["i"])):
			best = l[-1]
	_chat_l.text = Lang.t("Talk to the other Keepers") if best.is_empty() else "%s: %s" % [OnlineKit.tagged(best.get("tag"), String(best.get("n", "?"))), best["t"]]
	_chat_l.add_theme_color_override("font_color", OnlineKit.SOFT if best.is_empty() else (Color(0.70, 0.92, 1.0) if best.get("c") == "ally" else OnlineKit.CREAM))


## Only a line of words in the top row: everything stays readable, the last state stays on the screen.
func _tell_line() -> void:
	var down := Online.status in [Online.RECONNECTING, Online.CONNECTING]
	var secs := (Time.get_ticks_msec() - Online.lost_at) / 1000.0
	if not down or secs < 1.2:      # a hiccup nobody has to know of
		_line.visible = false
		return
	var wait := ceili((Online.retry_at - Time.get_ticks_msec()) / 1000.0) if Online.retry_at > 0 else 0
	var t := Lang.t("The world is starting again.") if Online.problem == "restart" else Lang.t("The line to the world is down.")
	t += " " + (Lang.f("Next try in %d s.", wait) if wait > 0 else Lang.t("Trying now ..."))
	if _line_l.text != t:
		_line_l.text = t
		_line.reset_size()
	_line.visible = true


func _on_status() -> void:
	_tell_line()
	match Online.status:
		Online.REPLACED:
			_end_card("Playing on another phone", "Your account signed in on another phone. One city, one phone at a time.", "Play here", func(): Online.again())
		Online.UPDATE_NEEDED:
			_end_card("A new version is needed", "The world has moved on. Update the app to play online again. Your city waits for you.", "", Callable())
		Online.OFF:
			match Online.problem:
				"banned":
					_end_card("This account is locked", Lang.f("It may play again from %s on.", String(Online.season.get("banned", "")).get_slice("T", 0)), "", Callable())
				"deleted":
					_end_card("The account is deleted", "Your city and everything the world knew about you are gone.", "", Callable())
				"sign_in":
					_end_card("Not signed in", "This world does not know the account on this phone.", "", Callable())


## A card that cannot be passed: here again, or back to the title.
func _end_card(title: String, words: String, go: String, cb: Callable) -> void:
	for c in cards.get_children():
		if c.has_meta("end"):
			c.queue_free()
	var b := modal(title, 900)
	var bk: Control = b.get_meta("backdrop")
	bk.set_meta("end", true)
	bk.set_meta("on_back", func(): leave_world(get_tree()))
	OnlineKit.words(b, words, 27, OnlineKit.CREAM, 800, true)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	b.add_child(row)
	if go != "":
		UiKit.button(row, go, func():
			bk.queue_free()
			cb.call(), 340, 78).set_meta("primary", true)
	UiKit.button(row, "To the title", func(): leave_world(get_tree()), 340, 78)


# ------------------------------------------------------------------------------------------------------ what comes by itself

func _on_refused(code: String, command: String) -> void:
	refuse(OnlineWords.refusal(code, command))


func _on_push(kind: String, d: Dictionary) -> void:
	match kind:
		"done":
			if d.has("research"):
				SfxBus.soft("build_done")
				toast(Lang.f("%s reached level %d.", [Buildings.RESEARCH[d["research"]]["name"], int(d["to"])]))
			elif d.has("build") and place == "map":
				SfxBus.soft("build_done")
				toast(Lang.f("%s reached level %d.", [Buildings.DEFS[d["build"]]["name"], int(d["to"])]))
			elif d.has("train"):
				SfxBus.soft("train")
				toast(Lang.f("Training done: %s.", UnitDefs.TROOPS[d["train"]]["name"]))
		"stage":
			SfxBus.play("stage_up")
			GameSettings.buzz(80)
			toast(Lang.f("Your god grows: %s! New troops unlocked.", UnitDefs.STAGES[clampi(int(d["stage"]), 0, 4)]))
		"home":
			SfxBus.play("march_home")
			var got := Details.amounts(d.get("got", {}))
			toast(Lang.f("March home. %s", "+" + got.replace(", ", "  +") if got != "" else "Nothing gained."))
		"march":
			SfxBus.play("error")
			toast(OnlineWords.turned(String(d.get("why", ""))))
		"relief":
			SfxBus.play("march_home")
			toast(Lang.f("Help has arrived: %s stands with you.", Online.name_of(int(d["by"]))))
		"mail":
			SfxBus.soft("mail")
			var h := OnlineWords.mail_head(d, Online.land)
			toast(h[0])
			OnlineMail.came(d)
		"alliance":
			SfxBus.play("panel_open")
			toast(Lang.f("%s let you in.", String(d["name"])) if d.has("joined") else Lang.f("You are no longer in %s.", String(d.get("name", ""))))
		"notice":
			var b := modal("A word from the world", 900)
			OnlineKit.said(OnlineKit.words(b, String(d.get("text", "")), 27, OnlineKit.CREAM, 800, true))
			var c := CenterContainer.new()
			b.add_child(c)
			UiKit.button(c, "Thank you", func(): UiKit.close_modal(b), 300, 76)
	for a in OnlineRules.rows(Online.me, "incoming"):
		if not _seen_in.has(int(a["march"])):
			_alarm(a)


func _alarm(a: Dictionary) -> void:
	_seen_in[int(a["march"])] = true
	SfxBus.play("alarm")
	GameSettings.buzz(120)
	toast(Lang.f("%s is marching on your city!", String(a["name"])))


func collect_all() -> void:
	Online.ask("collect", {}, func(ok: bool, d: Dictionary, _code: String):
		if not ok:
			return
		var got := Details.amounts(d.get("got", {}))
		if got == "":
			refuse("Nothing to collect yet.")
		else:
			SfxBus.play("collect")
			toast(Lang.f("Collected %s", got)))


func open_menu() -> void:
	OnlineMenu.open(self)


# ------------------------------------------------------------------------------------------------------ the plates

## The god's plate with the online state: the Keeper's name over his god's stage and Faith.
class Plate:
	extends Hud.GodPlate

	func refresh() -> void:
		var m: Dictionary = Online.me
		var g := OnlineRules.part(m, "god")
		var dm := OnlineRules.domain(m)
		var st := OnlineRules.stage(m)
		var now := Online.now()
		_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_name.text = OnlineKit.tagged(OnlineRules.part(m, "ally").get("tag"), String(OnlineRules.part(m, "who").get("name", "")))
		var col := Color(0.93, 0.88, 0.78)
		var words := Lang.t(UnitDefs.STAGES[st])
		var away := int(g.get("out", 0)) != 0 or float(g.get("rest", 0)) > now
		if float(g.get("wounded", 0)) > now:
			words = Lang.f("Wounded %s", Season.clock(Online.left(g["wounded"])))
			col = Color(1.0, 0.6, 0.5)
		elif away:
			words = Lang.f("Recovering %s", Season.clock(Online.left(g["rest"]))) if int(g.get("out", 0)) == 0 else Lang.t("On the march")
			col = Color(1.0, 0.82, 0.55)
		elif st < 4:
			words += "  %s / %s" % [UiKit.short(int(g.get("faith", 0))), UiKit.short(int(g.get("next", 0)))]
		_state.text = words
		_state.add_theme_color_override("font_color", col)
		var from := float(UnitDefs.STAGE_FAITH[st])
		_arc.value = 1000.0 if st >= 4 else 1000.0 * clampf((float(g.get("faith", 0)) - from) / maxf(1.0, float(UnitDefs.STAGE_FAITH[st + 1]) - from), 0.0, 1.0)
		var key := "%s%d" % [dm, st]
		if key != _shown:
			_shown = key
			var c: Color = UnitDefs.DOMAINS[dm]["col"]
			_arc.tint_progress = c.lightened(0.15)
			_pic.texture = Icons.portrait(OnlineKit.god_id(dm, st))
			_pic.material = Hud.round_material(c)
		_pic.modulate = Color(0.62, 0.62, 0.70) if away or float(g.get("wounded", 0)) > now else Color.WHITE


class Day:
	extends Hud.DayPlate

	func refresh() -> void:
		_day.text = Lang.f("Day %d", int(Online.season.get("day", 1)))
		_age.text = OnlineMenu.phase().get("name", "")
