class_name BattleHud
extends RefCounted
## The battle's HUD (interface round 50): both hosts' strength across the top, a card for each kind of troop you brought (tap: all
## of that kind), the god's power on a great medal with its recharge ring, and the end: victory or defeat over a painted
## band with who fell and what the march carries home. The rules stay in battlefield.gd. Names Game: scenes only.

const POWER_ICON := {"ember": "warfire", "tide": "tidalsurge", "verdant": "thornwall", "umbra": "gravecall", "aurum": "judgment"}
const MINE := Color(0.38, 0.74, 1.0)
const FOE := Color(1.0, 0.36, 0.22)


# ------------------------------------------------------------------------------------------------------ both hosts

class Versus:
	extends Control
	var place := ""
	var names := ["", ""]
	var heads := [0, 0]
	var part := [1.0, 1.0]
	var pics: Array = [null, null]
	var _late := [1.0, 1.0]     # the pale share the last blows took
	var _was := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		anchor_left = 0.5
		anchor_right = 0.5
		offset_top = 8.0
		offset_bottom = 104.0

	func set_state(p: String, n: Array, h: Array, s: Array) -> void:
		var key := "%s%s%s%d%d" % [p, n, h, int(s[0] * 400.0), int(s[1] * 400.0)]
		if key != _was:
			_was = key
			place = p
			names = n
			heads = h
			part = s
			queue_redraw()

	func _process(d: float) -> void:
		for i in 2:
			if _late[i] > float(part[i]) + 0.001:
				_late[i] = maxf(float(part[i]), _late[i] - d * 0.22)
				queue_redraw()

	func _draw() -> void:
		var b := QuadBatch.new(get_canvas_item())
		var w := size.x
		var mid := w * 0.5
		var d := 84.0
		var gap := 84.0          # the crossed swords between them
		var bw := mid - gap * 0.5 - d + 10.0
		var font := ThemeDB.fallback_font
		var disp := UiKit.display_font_kept()
		var ink := Color(0.03, 0.015, 0.01, 0.92)
		var trough := UiSkin.tex("bar")
		var fill := UiSkin.tex("bar_white")
		b.plate(Rect2(mid - w * 0.24, 0, w * 0.48, 34), UiSkin.tex("chip"), 34.0)
		for i in 2:
			var x := d - 10.0 if i == 0 else mid + gap * 0.5
			b.plate(Rect2(x, 40, bw, 32), trough, 22.0)
		for i in 2:
			var x := d - 10.0 if i == 0 else mid + gap * 0.5
			for e in [[_late[i], Color(1, 0.96, 0.85, 0.55)], [part[i], MINE if i == 0 else FOE]]:
				var fw := (bw - 12.0) * clampf(float(e[0]), 0.0, 1.0)
				if fw > 6.0:      # yours runs out toward the edge, theirs too: both shrink away from the middle
					b.plate(Rect2(x + 6.0 + (bw - 12.0 - fw if i == 0 else 0.0), 46, fw, 20), fill, 16.0, e[1])
		b.rect(Icons.res("ui_attack"), Rect2(mid - 33, 28, 66, 66))
		for i in 2:
			var x := 0.0 if i == 0 else w - d
			b.rect(UiSkin.tex("medal"), Rect2(x - 4, 6, d + 8, d + 8), Color(0.75, 0.9, 1.25) if i == 0 else Color(1.3, 0.72, 0.62))
			if pics[i]:
				b.rect(pics[i], Rect2(x + 12, 20, d - 24, d - 24))
		b.flush()
		var pl := FastText.line(disp, Lang.t(place), 21)
		var fs := 21
		while pl.size.x > w * 0.48 - 40.0 and fs > 13:
			fs -= 1
			pl = FastText.line(disp, Lang.t(place), fs)
		PortraitCard._line(b, pl, Vector2(mid - pl.size.x * 0.5, 24), UiKit.GOLD, ink)
		for i in 2:
			var n := FastText.line(font, str(heads[i]), 25)
			var nx: float = mid - gap * 0.5 - 16.0 - n.size.x if i == 0 else mid + gap * 0.5 + 16.0
			PortraitCard._line(b, n, Vector2(nx, 64), Color.WHITE, ink)
			var fs2 := 20
			var room := bw - 30.0
			while fs2 > 13 and font.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x > room:
				fs2 -= 1
			var l := FastText.line(font, names[i], fs2)
			PortraitCard._line(b, l, Vector2(d + 4.0 if i == 0 else w - d - 4.0 - l.size.x, 91), Color(0.96, 0.92, 0.84), ink)
		b.flush()


# ------------------------------------------------------------------------------------------------------ your troops

## A kind of troop on the field: its portrait, how many stand, their health together. Lit while they are picked.
class UnitCard:
	extends Button
	var id := ""
	var pic: Texture2D
	var n := 0
	var part := 1.0
	var on := false
	var _was := ""
	var _face: Control

	func _init() -> void:
		set_meta("bare", true)
		focus_mode = Control.FOCUS_NONE
		for s in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		_face = Control.new()
		_face.set_anchors_preset(Control.PRESET_FULL_RECT)
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.draw.connect(_paint)
		add_child(_face)

	func set_state(count: int, health: float, picked: bool) -> void:
		var key := "%d %d %s" % [count, int(health * 60.0), picked]
		if key != _was:
			_was = key
			n = count
			part = health
			on = picked
			disabled = count <= 0
			_face.queue_redraw()

	func _paint() -> void:
		var ci := _face.get_canvas_item()
		UiSkin.tray("row_gold" if on else "slot").draw(ci, Rect2(Vector2.ZERO, size))
		var b := QuadBatch.new(ci)
		var s := minf(size.x - 10.0, size.y - 24.0)
		if pic:
			b.rect(pic, Rect2((size.x - s) * 0.5, 5, s, s), Color(0.30, 0.30, 0.34) if n <= 0 else Color.WHITE)
		if n > 0:
			b.plate(Rect2(7, size.y - 18, size.x - 14, 12), UiSkin.tex("bar"), 22.0)
			b.plate(Rect2(9, size.y - 16, maxf(8.0, (size.x - 18) * part), 8), UiSkin.tex("bar_white"), 16.0, MINE if part > 0.35 else Color(1.0, 0.62, 0.25))
		var l := FastText.line(ThemeDB.fallback_font, str(n), 23)
		PortraitCard._line(b, l, Vector2(size.x - l.size.x - 9.0, size.y - 24.0), Color.WHITE if n > 0 else Color(0.7, 0.4, 0.36), Color(0.03, 0.015, 0.01, 0.95))
		b.flush()


## The god's power: a great medal, a ring that fills while it recharges, the seconds on it.
static func power(ui: Node, domain: String, cb: Callable) -> Button:
	var b := Hud.medal(ui, "Fire Burst", Icons.power(POWER_ICON.get(domain, "warfire")), cb, 140.0, "medal_big", 220.0)
	b.name = "Power"
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN
	b.offset_right = -14
	b.offset_bottom = -10
	b.offset_left = -14 - 220
	b.offset_top = -10 - 180
	var arc := TextureProgressBar.new()
	arc.name = "Ring"
	arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arc.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	arc.nine_patch_stretch = true
	arc.texture_progress = UiSkin.tex("arc")
	arc.texture_under = UiSkin.tex("arc")
	arc.tint_under = Color(0.08, 0.05, 0.04, 0.85)
	arc.tint_progress = (UnitDefs.DOMAINS[domain]["col"] as Color).lightened(0.15)
	arc.max_value = 1.0
	arc.step = 0.004
	arc.size = Vector2(152, 152)
	arc.position = Vector2(34, -6)
	b.add_child(arc)
	var t := UiKit.label(b, "", 44, Color.WHITE)
	t.name = "Secs"
	t.position = Vector2(40, 30)
	t.size = Vector2(140, 80)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.01))
	t.add_theme_constant_override("outline_size", 12)
	return b


## `left` seconds of `whole` still to wait; `ready`: it can be used now.
static func set_power(b: Button, name_: String, left: float, whole: float, ready: bool) -> void:
	if b.text != name_:
		Hud.name_medal(b, name_, 220.0)
	b.disabled = not ready
	(b.get_node("Ring") as TextureProgressBar).value = 1.0 if left <= 0.0 else 1.0 - clampf(left / maxf(0.1, whole), 0.0, 1.0)
	var t := b.get_node("Secs") as Label
	var words := str(ceili(left)) if left > 0.0 else ""
	if t.text != words:
		t.text = words
		if words == "" and ready and not GameSettings.reduce_motion:   # it is back: a flash
			b.modulate = Color(1.8, 1.6, 1.2)
			b.create_tween().tween_property(b, "modulate", Color.WHITE, 0.5)


# ------------------------------------------------------------------------------------------------------ the end

## Under the band: who fell and what the march brings home, coming in one after another, and the way back.
static func result(ui: Node, won: bool, lost: Dictionary, paid: Dictionary, xp: String, back: Callable) -> Button:
	var col := VBoxContainer.new()
	col.name = "Result"
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 0.36
	col.anchor_bottom = 0.36
	col.offset_top = 168.0
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.add_theme_constant_override("separation", 14)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	ui.add_child(col)
	var parts := []
	if won and not paid.is_empty():
		parts.append(["Spoils", paid, true])
	parts.append(["Fallen and wounded" if not lost.is_empty() else "Nobody fell", lost, false])
	for p in parts:
		var plate := PanelContainer.new()
		plate.add_theme_stylebox_override("panel", UiSkin.panel("panel", 18.0))
		plate.custom_minimum_size = Vector2(760, 0)
		col.add_child(plate)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		plate.add_child(v)
		Gallery.centred(v, p[0], 24, UiKit.GOLD, true)
		if (p[1] as Dictionary).is_empty():
			continue
		var f: HFlowContainer = Gallery.loot(v, p[1], 28, 54.0) if p[2] else Gallery.host(v, p[1], false, 74.0)
		f.alignment = FlowContainer.ALIGNMENT_CENTER
		f.custom_minimum_size = Vector2(720, 0)
		if not GameSettings.reduce_motion:
			var i := 0
			for c in f.get_children():
				(c as Control).modulate.a = 0.0
				var tw := c.create_tween()
				tw.tween_interval(0.55 + 0.09 * i + (0.0 if p[2] else 0.25))
				tw.tween_property(c, "modulate:a", 1.0, 0.16)
				i += 1
	if xp != "":
		Gallery.centred(col, xp, 24, Color(1.0, 0.94, 0.80))
	var cc := CenterContainer.new()
	col.add_child(cc)
	return UiKit.button(cc, "Return to map", back, 400, 88)
