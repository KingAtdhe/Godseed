class_name OnlinePage
extends ColorRect
## A big card of the online world (mail, alliance, chat, army, god ...), framed like the shop: a painted header with its X, a row of tabs, a body that
## scrolls, and what a page keeps at its foot. `fill(page)` builds the body; when the server sends new parts of `me` that the page
## asked for (`cares`), it is built again where it stands. It leaves the top row of the HUD free.

var hud: OnlineHud
var title := ""
var head := "city"
var tabs: Array = []          # [[id, name, icon, badge text], ...] or a Callable that gives them
var tab := ""
var cares: Array = []         # sections of `me` that change what stands here; ["*"] = all
var fill: Callable
var most_w := 1560.0
var w := 0.0                  # the body's room
var room := 0.0
var box: VBoxContainer        # the card's column
var body: VBoxContainer       # inside the scroll
var scroll: ScrollContainer
var bag := {}                 # what a page remembers while it is open
var _card: PanelContainer
var _again := false
var _lift := 0.0
var _t := 0.0


static func open(h: OnlineHud, title_: String, head_: String, fill_: Callable, cares_: Array = [], tabs_: Array = [], tab_ := "", bag_ := {}) -> OnlinePage:
	h.close_panel()
	h.close_page()
	var p := OnlinePage.new()
	p.hud = h
	p.title = title_
	p.head = head_
	p.fill = fill_
	p.cares = cares_
	p.tabs = tabs_
	p.tab = tab_
	p.bag = bag_
	p.color = Color(0.02, 0.012, 0.01, 0.62)
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.add_to_group(UiKit.CARDS)
	h.page = p
	h.blockers.append(p)
	h.cards.add_child(p)
	SfxBus.play("panel_open")
	p.redo()
	UiKit.appear(p._card, p)
	return p


func shut() -> void:
	SfxBus.play("panel_close")
	queue_free()


## Something the page shows has changed: built again in a moment (several changes at once count as one).
func later() -> void:
	_again = true


func _process(d: float) -> void:
	_t -= d
	if _again and _t <= 0.0 and not _writing():
		redo()
	# the phone's keyboard: the line that is written in stays above it
	var kb := OnlineKit.keyboard(self)
	var e := get_viewport().gui_get_focus_owner() as LineEdit
	var lift := 0.0
	if kb > 1.0 and e != null and is_ancestor_of(e):
		lift = maxf(0.0, e.get_global_rect().end.y + _lift + 14.0 - (size.y - kb))
	if not is_equal_approx(lift, _lift) and _card:
		_card.position.y += _lift - lift
		_lift = lift


## While somebody writes, the page is left alone.
func _writing() -> bool:
	var e := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return e is LineEdit and is_ancestor_of(e)


func go_tab(t: String) -> void:
	if t == tab:
		return
	tab = t
	bag.erase("at")
	redo(false)


func redo(keep := true) -> void:
	_again = false
	_t = 0.25
	self_modulate.a = 1.0      # (the first card's coming up may be cut short by this one)
	var at := scroll.scroll_vertical if keep and is_instance_valid(scroll) else 0
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_lift = 0.0
	var view := get_viewport_rect().size
	var cw := minf(most_w, view.x - 60.0)
	var top := Hud.ROW_FOOT + 6.0
	var ch := minf(960.0, view.y - top - 12.0)
	_card = PanelContainer.new()
	_card.name = "Card"
	_card.add_theme_stylebox_override("panel", UiSkin.panel("panel", 24.0))
	_card.custom_minimum_size = Vector2(cw, ch)
	_card.size = Vector2(cw, ch)
	_card.position = Vector2((view.x - cw) * 0.5, top + (view.y - top - 12.0 - ch) * 0.5)
	add_child(_card)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_card.add_child(box)
	w = cw - 60.0
	room = ch - 48.0
	var h := UiSkin.header(box, title, head, 36, 78.0)
	UiKit.shrink(h, w - 150.0)
	UiKit.close_x(h, shut)
	room -= 78.0 + 8.0
	if not tabs.is_empty():
		_tab_row()
	body = null
	scroll = null
	fill.call(self)
	if at > 0 and is_instance_valid(scroll):
		var s := scroll
		(func(): if is_instance_valid(s): s.scroll_vertical = at).call_deferred()


func _tab_row() -> void:
	var row := HBoxContainer.new()
	row.name = "Tabs"
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var tw := minf(330.0, floorf((w - 8.0 * (tabs.size() - 1)) / tabs.size()))
	for t in tabs:
		var b := UiKit.small_button(row, t[1], go_tab.bind(t[0]), Vector2(tw, 62), 23)
		b.icon = Icons.res(t[2])
		b.add_theme_constant_override("icon_max_width", 36)
		b.set_meta("tab", true)
		b.add_theme_font_override("font", UiKit.display_font_kept())
		OnlineKit.fit(b, tw)
		Gallery.choose(b, t[0] == tab)
		if t.size() > 3 and String(t[3]) != "":
			(func(): if is_instance_valid(b): Hud.badge(b, t[3], true, Vector2(b.size.x - 34.0, -8.0))).call_deferred()
	room -= 62.0 + 8.0


## The scrolling body; `less`: what the page keeps free under it.
func column(less := 0.0, gap := 8) -> VBoxContainer:
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 16
	scroll.custom_minimum_size = Vector2(w, room - less)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", gap)
	body.custom_minimum_size = Vector2(w - 14.0, 0)
	scroll.add_child(body)
	return body
