class_name PlateBox
extends StyleBox
## A painted plate (button, tab, plaque, bar) that keeps its end ornaments in proportion at any size: the two ends
## scale with the height and only the middle stretches. Plates that are tall or nearly square use a second,
## square texture cut as a nine-patch instead.

var tex: Texture2D
var cap := 60.0            # width of each end piece, in texture pixels
var tall: Texture2D        # for tall / square plates (optional)
var tall_margin := 26.0
var always_tall := false
var tint := Color.WHITE
var tint_tall := Color.WHITE   # the square texture comes in one colour: warmed when pressed, greyed when disabled


static func make(t: Texture2D, cap_px: float, pad_x: float, pad_y: float, tall_tex: Texture2D = null,
		col: Color = Color.WHITE) -> PlateBox:
	var s := PlateBox.new()
	s.tex = t
	s.cap = cap_px
	s.tall = tall_tex
	s.tint = col
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


func _draw(ci: RID, rect: Rect2) -> void:
	if tex == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var w := rect.size.x
	var h := rect.size.y
	if tall != null and (always_tall or h > 120.0 or w < h * 1.7):
		var m := minf(tall_margin, minf(w, h) * 0.4)
		RenderingServer.canvas_item_add_nine_patch(ci, rect, Rect2(Vector2.ZERO, tall.get_size()), tall.get_rid(),
				Vector2(m, m), Vector2(m, m), RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH,
				true, tint * tint_tall)
		return
	plate(ci, rect, tex, cap, tint)


## The three pieces, for anything that draws itself (map plaques, health bars).
static func plate(ci: RID, rect: Rect2, t: Texture2D, cap_px: float, col: Color = Color.WHITE) -> void:
	var ts := t.get_size()
	var c := minf(cap_px * rect.size.y / ts.y, rect.size.x * 0.5)
	var x0 := rect.position.x
	var x1 := rect.end.x
	var y := rect.position.y
	var h := rect.size.y
	var rid := t.get_rid()
	RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(x0, y, c, h), rid, Rect2(0, 0, cap_px, ts.y), col)
	if x1 - x0 > 2.0 * c:
		RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(x0 + c, y, x1 - x0 - 2.0 * c, h), rid,
				Rect2(cap_px, 0, ts.x - 2.0 * cap_px, ts.y), col)
	RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(x1 - c, y, c, h), rid,
			Rect2(ts.x - cap_px, 0, cap_px, ts.y), col)
