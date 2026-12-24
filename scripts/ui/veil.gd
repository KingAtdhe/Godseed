class_name Veil
extends CanvasLayer
## Between two scenes (interface round 50): a dark field with the god's sign in a gold ring closes over the old one, the new one is
## made behind it, and it opens. Nothing jumps and no half-built scene is seen. `big`: a painting with a word of advice,
## for the long loads from the title. Touches wait meanwhile. Less motion: it is there and gone without a fade.
## Takes no game state: the sign is `sign`, set by whoever knows the domain.

static var sign := "ember"
static var _open: Veil
const TIPS := ["Hold your finger on anything to read about it.", "Your realm goes on while you are away.",
	"A champion of your god's domain leads a stronger march.", "Bring siege against walls: one engine in ten troops is enough.",
	"Scout first: a report shows exactly who waits.", "Infantry beats cavalry, cavalry beats archers, archers beat infantry.",
	"Speed-ups and Ichor finish what cannot wait.", "Daily Rites pay Faith, and Faith is how your god grows."]

var _t := 0.0
var _ring: TextureRect
var _all: Control
var _done := false


## Closes over the screen and opens `path`. A second call while one is under way is dropped.
static func go(tree: SceneTree, path: String, big := false, title := "") -> void:
	if is_instance_valid(_open) and not _open._done:
		return
	var v := Veil.new()
	_open = v
	v.layer = 110
	v.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(v)
	v._build(big, title)
	if not GameSettings.reduce_motion:
		v._all.modulate.a = 0.0
		var tw := v.create_tween()
		tw.tween_property(v._all, "modulate:a", 1.0, 0.14)
		await tw.finished
	await tree.process_frame      # drawn once whole before the old scene stands still
	await tree.process_frame
	tree.change_scene_to_file(path)
	v._done = true
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(v):
		return
	if GameSettings.reduce_motion:
		v.queue_free()
		return
	var tw2 := v.create_tween()
	tw2.tween_property(v._all, "modulate:a", 0.0, 0.32)
	tw2.tween_callback(v.queue_free)


func _build(big: bool, title: String) -> void:
	_all = Control.new()
	_all.set_anchors_preset(Control.PRESET_FULL_RECT)
	_all.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_all)
	var field := ColorRect.new()
	field.color = Color(0.045, 0.03, 0.026)
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_all.add_child(field)
	if big and UiSkin.scene("intro3") != null:
		var pic := TextureRect.new()
		pic.texture = UiSkin.scene(["intro1", "intro3", "title"][randi() % 3])
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.modulate = Color(0.72, 0.70, 0.70)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_all.add_child(pic)
		var g := Gradient.new()
		g.set_color(0, Color(0.03, 0.02, 0.015, 0.0))
		g.set_color(1, Color(0.03, 0.02, 0.015, 0.95))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 8
		gt.fill_from = Vector2(0, 0.45)
		gt.fill_to = Vector2(0, 1)
		var fall := TextureRect.new()
		fall.texture = gt
		fall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fall.set_anchors_preset(Control.PRESET_FULL_RECT)
		fall.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_all.add_child(fall)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_END if big else BoxContainer.ALIGNMENT_CENTER
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_bottom = -44.0 if big else 0.0
	col.add_theme_constant_override("separation", 12)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_all.add_child(col)
	var d := 132.0
	var seal := Control.new()
	seal.custom_minimum_size = Vector2(d, d)
	seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(seal)
	var icon := UiKit.picture(load("res://art/ui/icons/domain_%s.png" % sign) if ResourceLoader.exists("res://art/ui/icons/domain_%s.png" % sign) else null, d * 0.62)
	icon.position = Vector2(d, d) * 0.19
	icon.size = Vector2(d, d) * 0.62
	seal.add_child(icon)
	_ring = TextureRect.new()
	_ring.texture = UiSkin.tex("map_ring")
	_ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ring.size = Vector2(d, d)
	_ring.pivot_offset = Vector2(d, d) * 0.5
	seal.add_child(_ring)
	if title != "":
		var t := UiKit.label(col, title, 40, UiKit.GOLD, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if big:
		UiSkin.rule(col, 22.0)
		var tip := UiKit.label(col, TIPS[randi() % TIPS.size()], 27, Color(0.96, 0.91, 0.80))
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		tip.add_theme_constant_override("outline_size", 6)


func _process(d: float) -> void:
	_t += minf(d, 0.05)
	if _ring and not GameSettings.reduce_motion:
		_ring.rotation = _t * 0.9
