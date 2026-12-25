class_name CityOverlay
extends Control
## The building names over the city, on the same tags as the world map (MapTags): dark wood with the level in a gem for what
## stands, green with a hammer for what can be built, amber while a builder is at work. The text comes from each plot's label (city_view._update_label).

var plots: Dictionary
var walls: Callable        # -> [Vector3, text, busy]: the wall ring's plaque over the gatehouse (it has no plot)
var cam: Camera3D
var blockers: Array = []   # the HUD (stocks, buttons, cards): no tag stands under one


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
	var view := get_viewport_rect()
	var tags := MapTags.new()
	tags.fs = int(clampf(2050.0 / maxf(1.0, float(cam.get("distance"))), 16.0, 21.0))
	for id in plots:
		var l: Label3D = plots[id].get("label")
		if l == null or l.text == "" or not is_instance_valid(l):
			continue
		_name(tags, view, l.global_position, l.get_meta("words", l.text), l.get_meta("level", ""), l.get_meta("busy", false), l.get_meta("build", false), id == "sanctum")
	if walls.is_valid():
		var w: Array = walls.call()
		_name(tags, view, w[0], w[3] if w.size() > 3 else w[1], w[4] if w.size() > 4 else "", w[2], false, false, true)
	tags.draw(get_canvas_item(), view, blockers)


func _name(tags: MapTags, view: Rect2, at3: Vector3, words: String, level: String, busy: bool, build: bool, first: bool, keep := false) -> void:
	if cam.is_position_behind(at3):
		return
	var p := cam.unproject_position(at3)
	if not view.grow(20).has_point(p):
		return
	if keep:   # the gatehouse stands on the screen's lower edge in the overview: its name stays whole above it
		p.y = minf(p.y, view.size.y - 30.0)
	var face := Color(0.17, 0.13, 0.11)
	var col := Color(1.0, 0.95, 0.84)
	if busy:
		face = Color(0.50, 0.29, 0.05)
		col = Color(1.0, 0.92, 0.65)
	elif build:
		face = Color(0.15, 0.32, 0.09)
		col = Color(0.90, 1.0, 0.78)
	tags.add(p, Icons.res("ui_build") if busy or build else null, words, level, col, face, 6 if busy else (5 if first else (2 if build else 3)))
