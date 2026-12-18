class_name HoldCard
extends CanvasLayer
## Long-press for details (GDD: "hold for details"): a finger held HOLD seconds on anything that has details shows
## them on a card beside the finger; it goes away on release, and the hold never presses the button. One of these
## sits under the root window (GameSettings adds it), over every scene and menu.
##
## Give a control details with HoldCard.on(control, what): `what` is a Callable that returns the card (read when the
## card opens, so numbers are fresh) or a ready dictionary; scripts/ui/details.gd makes the game's cards. A plain
## `tooltip_text` works too. Where no control is under the finger, the scene's `hold_details(at) -> Variant` is asked (a site
## on the map, a unit in battle); `held` tells the scene's tap that the press showed a card. A card is {title, sub, icon, stats: [[name, value], ...], good, bad, lines: [...]}.
## Takes no game state, like the rest of the skin.

const HOLD := 0.4          # s
const SLIP := 15.0         # canvas units the finger may move (the panels' scroll dead zone is 16)
const WIDTH := 640.0
const META := &"hold_card"

static var current: HoldCard

var card: PanelContainer      # the open card, or null
var target: Control           # the control with details under the finger
var under: Control            # the topmost control there (a button inside `target`, or `target` itself)
var shown := 0                # cards shown so far (probes)
var held := false             # this press showed a card: the scene's tap leaves it alone
var _proxy: Control           # stands where the finger is for a scene's own things (no control of theirs)
var _at := Vector2.ZERO
var _rect := Rect2()
var _t := -1.0                # time held; < 0 = not waiting
var _fingers := {}
var _frames := 0


static func on(c: Control, what: Variant) -> void:
	c.set_meta(META, what)


func _init() -> void:
	layer = 120
	name = "HoldCard"
	process_mode = Node.PROCESS_MODE_ALWAYS
	current = self


# ------------------------------------------------------------------------------------------------------ the finger

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			_fingers[e.index] = true
			_hide()
			_t = -1.0
			held = false
			if _fingers.size() == 1:
				_at = e.position
				target = find(e.position)
				if target != null:
					_t = 0.0
					_rect = target.get_global_rect()
		else:
			_fingers.erase(e.index)
			_t = -1.0
			_hide()
	elif e is InputEventScreenDrag:
		if _t >= 0.0 and e.position.distance_to(_at) > SLIP:
			_t = -1.0   # a drag: the panel scrolls
		if card != null:
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and card != null:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if card != null:
		_frames += 1
		_place(_at)
		card.modulate.a = 1.0 if _frames >= 2 else 0.0
	if _t < 0.0:
		return
	if not is_instance_valid(target) or not target.is_visible_in_tree():
		_t = -1.0
		return
	_t += delta / maxf(Engine.time_scale, 0.001)
	if _t < HOLD:
		return
	_t = -1.0
	if target.get_global_rect().get_center().distance_to(_rect.get_center()) > SLIP:   # (the press shrinks a button)
		return   # it scrolled away from under the finger
	var d := data_of(target)
	if d.is_empty():
		return
	if is_instance_valid(under):
		_let_go(under)
	show_card(d, _at)


## Takes the press off the button under the finger: switching it off and on forgets the press, so the release does
## nothing.
func _let_go(c: Node) -> void:
	while is_instance_valid(c):
		var b := c as BaseButton
		if b != null and not b.disabled:
			b.disabled = true
			b.disabled = false
			b.scale = Vector2.ONE
			return
		c = c.get_parent()


func _hide() -> void:
	if card != null:
		card.queue_free()
		card = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_fingers.clear()
		_t = -1.0
		_hide()


# ------------------------------------------------------------------------------------------------------ what is under it

static func has_details(c: Control) -> bool:
	return c.has_meta(META) or c.tooltip_text != ""


static func data_of(c: Control) -> Dictionary:
	if c.has_meta(META):
		var w: Variant = c.get_meta(META)
		if w is Callable:
			return w.call() if (w as Callable).is_valid() else {}
		return w
	return {"lines": [c.tooltip_text]} if c.tooltip_text != "" else {}


## The control with details under `p`: the topmost control there, or the nearest parent that has some.
func find(p: Vector2) -> Control:
	var layers: Array = []
	_layers(get_tree().root, layers)
	layers.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] > b[1])
	for l in layers:
		var hit := _hit(l[2], p, l[2])
		under = hit
		var stops := false   # something on the way catches touches (a menu's backdrop): the map under it is covered
		while hit != null:
			if has_details(hit):
				return hit
			stops = stops or hit.mouse_filter == Control.MOUSE_FILTER_STOP
			var up := hit.get_parent() as Control
			if up == null:
				return null if stops else _scene_thing(p)
			hit = up
	return _scene_thing(p)


## The scene's own thing under the finger (`hold_details`), held by a small control that stands there.
func _scene_thing(p: Vector2) -> Control:
	var sc := get_tree().current_scene
	if sc == null or not sc.has_method("hold_details"):
		return null
	var what: Variant = sc.call("hold_details", p)
	if what == null or (what is Dictionary and (what as Dictionary).is_empty()):
		return null
	if _proxy == null:
		_proxy = Control.new()
		_proxy.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_proxy.size = Vector2(2, 2)
		add_child(_proxy)
	_proxy.position = p - Vector2.ONE
	on(_proxy, what)
	under = null
	return _proxy


## Every canvas layer in the tree (the root is layer 0): [layer, order, node].
func _layers(n: Node, into: Array) -> void:
	if n == self:
		return
	if n is CanvasLayer and not (n as CanvasLayer).visible:
		return
	if n is CanvasLayer or n == get_tree().root:
		into.append([(n as CanvasLayer).layer if n is CanvasLayer else 0, into.size(), n])
	for c in n.get_children():
		_layers(c, into)


## The topmost control at `p` below `n`, the way the engine picks one; controls that let touches through count when
## they carry details.
func _hit(n: Node, p: Vector2, layer_root: Node) -> Control:
	if n is CanvasLayer and n != layer_root:
		return null   # looked at on its own
	var c := n as Control
	if n is CanvasItem and not (n as CanvasItem).visible:
		return null
	if c != null and c.clip_contents and not c.get_global_rect().has_point(p):
		return null
	for i in range(n.get_child_count() - 1, -1, -1):
		var h := _hit(n.get_child(i), p, layer_root)
		if h != null:
			return h
	if c != null and c.get_global_rect().has_point(p) and (c.mouse_filter != Control.MOUSE_FILTER_IGNORE or c.has_meta(META)):
		return c
	return null


# ------------------------------------------------------------------------------------------------------ the card

func show_card(d: Dictionary, at: Vector2) -> void:
	_hide()
	held = true
	shown += 1
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiSkin.panel("panel", 26.0))
	add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(WIDTH, 0)
	card.add_child(box)
	if d.get("title", "") != "":
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 18)
		box.add_child(head)
		if d.get("icon") != null:
			head.add_child(UiKit.picture(d["icon"], 84))
		var names := VBoxContainer.new()
		names.alignment = BoxContainer.ALIGNMENT_CENTER
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.add_theme_constant_override("separation", 0)
		head.add_child(names)
		_line(names, d["title"], 32, UiKit.GOLD).add_theme_font_override("font", UiKit.display_font(700))
		if d.get("sub", "") != "":
			_line(names, d["sub"], 24, Color(0.82, 0.78, 0.7))
	var stats: Array = d.get("stats", [])
	if not stats.is_empty():
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 4)
		box.add_child(grid)
		for s in stats:
			UiKit.label(grid, s[0], 24, Color(0.82, 0.78, 0.7))
			UiKit.label(grid, str(s[1]), 25, Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for e in [["good", Color(0.6, 1.0, 0.6)], ["bad", Color(1.0, 0.62, 0.52)]]:
		if d.get(e[0], "") != "":
			_line(box, d[e[0]], 25, e[1])
	for t in d.get("lines", []):
		if t != "":
			_line(box, t, 25, Color(0.96, 0.93, 0.87))
	for c in card.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameSettings.buzz(20)
	_at = at
	_place(at)
	_frames = 0
	card.modulate.a = 0.0   # wrapped lines find their height in the first frames (_process)


func _line(parent: Node, t: String, size: int, col: Color) -> Label:
	var l := UiKit.label(parent, t, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Beside the finger, never under it: above when there is room, else to the side with more space.
func _place(at: Vector2) -> void:
	if card == null:
		return
	card.size = card.get_combined_minimum_size()
	var v := card.get_viewport_rect().size
	var s := card.size
	var p := Vector2(at.x - s.x * 0.5, at.y - s.y - 70.0)
	if p.y < 12.0:
		p = Vector2(at.x + 90.0 if at.x < v.x * 0.5 else at.x - s.x - 90.0, at.y - s.y * 0.5)
		if at.y + 80.0 + s.y < v.y - 12.0:
			p = Vector2(at.x - s.x * 0.5, at.y + 80.0)
	card.position = Vector2(clampf(p.x, 12.0, maxf(12.0, v.x - s.x - 12.0)), clampf(p.y, 12.0, maxf(12.0, v.y - s.y - 12.0)))
