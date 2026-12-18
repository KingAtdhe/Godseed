class_name CityOverlay
extends Control
## The building names over the city, on the same gold-rimmed plaques as the world map: blue for what stands, green for
## what can be built, amber while a builder is at work. The text comes from each plot's label (city_view._update_label).

var plots: Dictionary
var cam: Camera3D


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
		if l == null or l.text == "" or not is_instance_valid(l) or cam.is_position_behind(l.global_position):
			continue
		var p := cam.unproject_position(l.global_position)
		if not view.has_point(p):
			continue
		var bg := Color(0.1, 0.2, 0.42, 0.85)
		if l.text.contains("→"):
			bg = Color(0.45, 0.27, 0.06, 0.9)
		elif Lang.en(l.text).begins_with("Build "):
			bg = Color(0.14, 0.26, 0.1, 0.8)
		UiSkin.plaque(b, font, p, l.text, l.modulate, bg, fs)
	b.flush()
