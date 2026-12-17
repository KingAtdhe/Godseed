class_name Guide
extends Control
## The tutorial coach: a line from your god at the top of the screen and a pulsing pointer on what to tap next
## (a place in the 3D world or a button). Each scene adds one to its HUD layer and calls show_line / point_*;
## it never blocks input, so the player taps the real thing.

var cam: Camera3D
var _world := Vector3.INF
var _ctrl: Control
var _ctrl_text := ""
var _panel: PanelContainer
var _label: Label
var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # the pointer's gold leaf
	_panel = PanelContainer.new()
	_panel.position = Vector2(0, 170)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", UiSkin.plate("plaque", 56.0, 18.0))
	add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(row)
	var ic := TextureRect.new()
	ic.texture = Icons.domain(Game.domain)
	ic.custom_minimum_size = Vector2(52, 52)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 30)
	_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.8))
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_label)
	_panel.visible = false


func show_line(t: String) -> void:
	_label.text = t
	_panel.visible = t != ""


func point_at_world(p: Vector3) -> void:
	_world = p
	_ctrl = null
	_ctrl_text = ""


## Points at a button found by its English text (searched again while it is not on screen, since panels are rebuilt).
func point_at_button(text: String) -> void:
	_ctrl_text = text
	_ctrl = null
	_world = Vector3.INF


func clear_pointer() -> void:
	_world = Vector3.INF
	_ctrl = null
	_ctrl_text = ""


func _process(delta: float) -> void:
	_t += delta
	_panel.position.x = (get_viewport_rect().size.x - _panel.size.x) * 0.5
	if _ctrl_text != "" and (_ctrl == null or not is_instance_valid(_ctrl) or not _ctrl.is_visible_in_tree()):
		_ctrl = _find_button(get_tree().current_scene, _ctrl_text)
	queue_redraw()


func _find_button(n: Node, text: String) -> Control:
	if n is Button and Lang.en((n as Button).text) == text and (n as Button).is_visible_in_tree():
		return n
	for c in n.get_children():
		var r := _find_button(c, text)
		if r:
			return r
	return null


func _draw() -> void:
	var vs := get_viewport_rect().size   # this Control sits in a CanvasLayer; its own size can read 0
	var at := Vector2.INF
	var rad := 46.0
	if _ctrl != null and is_instance_valid(_ctrl) and _ctrl.is_visible_in_tree():
		var r := _ctrl.get_global_rect()
		at = r.get_center()
		rad = maxf(r.size.x, r.size.y) * 0.62
	elif _world != Vector3.INF and cam != null:
		at = cam.unproject_position(_world) if not cam.is_position_behind(_world) else Vector2(vs.x * 0.5, vs.y * 2.0)
	if at == Vector2.INF or vs.x < 400.0 or vs.y < 400.0:
		return
	# off screen: a pointer on the edge, turned towards the target
	var m := 90.0 if _ctrl == null else 10.0   # a button low on the screen is still on the screen
	var inside := Rect2(m, m + 90.0, vs.x - 2.0 * m, vs.y - 2.0 * m - 90.0)
	if not inside.has_point(at):
		var c := vs * 0.5
		var dir := (at - c).normalized()
		var edge := Vector2(clampf(at.x, inside.position.x, inside.end.x), clampf(at.y, inside.position.y, inside.end.y))
		var pulse0 := 0.5 + 0.5 * sin(_t * 5.0)
		var tip0 := edge + dir * (10.0 * pulse0)
		var side := dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([tip0, tip0 - dir * 50.0 + side * 30.0, tip0 - dir * 50.0 - side * 30.0]),
				Color(1.0, 0.82, 0.3, 0.95))
		draw_circle(tip0 - dir * 80.0, 22.0, Color(1.0, 0.82, 0.3, 0.5 + 0.4 * pulse0))
		return
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	var col := Color(1.0, 0.82, 0.3, 0.55 + 0.4 * pulse)
	var rr := (rad + 16.0 + 10.0 * pulse) * 1.3
	draw_set_transform(at, _t * 0.5)
	draw_texture_rect(UiSkin.fx("ring_target"), Rect2(-Vector2.ONE * rr, Vector2.ONE * rr * 2.0), false, col.lightened(0.25))
	draw_set_transform(Vector2.ZERO)
	# an arrow dropping onto the target from above
	var tip := at - Vector2(0, rad + 18.0 + 14.0 * pulse)
	var pts := PackedVector2Array([tip, tip + Vector2(-26, -34), tip + Vector2(-10, -34), tip + Vector2(-10, -74),
			tip + Vector2(10, -74), tip + Vector2(10, -34), tip + Vector2(26, -34)])
	var gold := UiSkin._load("res://art/textures/T_Gold.png")
	var uv := PackedVector2Array()
	for q in pts:
		uv.append((q - tip) / 110.0)
	draw_colored_polygon(pts, Color(1.15, 1.0, 0.7, 0.97) if gold else Color(1.0, 0.82, 0.3, 0.95), uv, gold)
	draw_polyline(pts + PackedVector2Array([tip]), Color(0.25, 0.12, 0.02), 3.0, true)
