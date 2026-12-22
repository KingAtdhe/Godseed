class_name CityOverlay
extends Control
## The building names over the city, on the same gold-rimmed plaques as the world map: blue for what stands, green for
## what can be built, amber while a builder is at work. The text comes from each plot's label (city_view._update_label).

var plots: Dictionary
var walls: Callable        # -> [Vector3, text, busy]: the wall ring's plaque over the gatehouse (it has no plot)
var cam: Camera3D
var blockers: Array = []   # the HUD (top bar, buttons, cards): a plaque under one moves aside a little or is left out


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Drawn again when the camera moves, and ten times a second for what the labels say.
var _seen: Array = []
var _t := 0.0

func _process(delta: float) -> void:
	_t -= delta
	var now := [cam.global_transform, cam.fov, size] if is_instance_valid(cam) else []
	if _t <= 0.0 or now != _seen:
		_t = 0.1
		_seen = now
		queue_redraw()


func _draw() -> void:
	if cam == null:
		return
	var view := get_viewport_rect().grow(60)
	var font := ThemeDB.fallback_font
	var fs := int(clampf(2300.0 / maxf(1.0, float(cam.get("distance"))), 15.0, 22.0))
	var b := QuadBatch.new(get_canvas_item())
	for id in plots:
		var l: Label3D = plots[id].get("label")
		if l == null or l.text == "" or not is_instance_valid(l):
			continue
		_name(b, font, fs, view, l.global_position, l.text, l.modulate, l.get_meta("busy", false))
	if walls.is_valid():
		var w: Array = walls.call()
		_name(b, font, fs, view, w[0], w[1], Color(1.0, 0.85, 0.45) if w[2] else Color.WHITE, w[2], true)
	b.flush()


func _name(b: QuadBatch, font: Font, fs: int, view: Rect2, at3: Vector3, text: String, col: Color, busy: bool, keep := false) -> void:
	if cam.is_position_behind(at3):
		return
	var p := cam.unproject_position(at3)
	if not view.has_point(p):
		return
	if keep:   # the gatehouse stands on the screen's lower edge in the overview: its name stays whole above it
		p.y = minf(p.y, get_viewport_rect().size.y - 26.0)
	var bg := Color(0.1, 0.2, 0.42, 0.85)
	if busy:
		bg = Color(0.45, 0.27, 0.06, 0.9)
	elif Lang.en(text).begins_with("Build "):
		bg = Color(0.14, 0.26, 0.1, 0.8)
	var at := _clear_of_hud(p, FastText.line(font, text, fs).size + Vector2(44, 16))
	if at.x > -1e8:
		UiSkin.plaque(b, font, at, text, col, bg, fs)


## Where a plaque of `size` centred at `p` can stand clear of the HUD: moved out from under a control by at most
## PUSH, else (-1e9, -1e9) and it is not drawn.
const PUSH := 70.0
func _clear_of_hud(p: Vector2, size: Vector2) -> Vector2:
	if blockers.is_empty():
		return p
	var rects: Array[Rect2] = []
	for c in blockers:
		if is_instance_valid(c) and c is Control and (c as Control).is_visible_in_tree():
			var h := (c as Control).get_global_rect()
			if h.get_area() < size.x * size.y * 40.0 and h.get_area() < get_viewport_rect().get_area() * 0.5:   # not a screen-wide layer
				rects.append(h.grow(4.0))
	var at := p
	for i in 3:
		var r := Rect2(at - size * 0.5, size)
		var hit := false
		for h in rects:
			if not h.intersects(r):
				continue
			hit = true
			# the shortest way out of this one
			var moves := [Vector2(h.position.x - r.end.x, 0), Vector2(h.end.x - r.position.x, 0),
					Vector2(0, h.position.y - r.end.y), Vector2(0, h.end.y - r.position.y)]
			moves.sort_custom(func(a, b): return a.length() < b.length())
			at += moves[0]
			break
		if not hit:
			return at if at.distance_to(p) <= PUSH and get_viewport_rect().has_point(at) else Vector2(-1e9, -1e9)
	return Vector2(-1e9, -1e9)
