class_name BlockPainter
extends RefCounted
## Draws rounded rectangles and styled blocks onto any CanvasItem.
## A single StyleBoxFlat is reused: draw_style_box() records geometry
## immediately, so changing it between calls is safe and allocation-free.

static var _sb: StyleBoxFlat = null


static func _box() -> StyleBoxFlat:
	if _sb == null:
		_sb = StyleBoxFlat.new()
		_sb.anti_aliasing = true
		_sb.anti_aliasing_size = 0.8
	return _sb


static func rounded(ci: CanvasItem, rect: Rect2, color: Color, radius: float, border_color: Color = Color(0, 0, 0, 0), border_width: float = 0.0, shadow_color: Color = Color(0, 0, 0, 0), shadow_size: int = 0) -> void:
	if rect.size.x <= 0.5 or rect.size.y <= 0.5:
		return
	var sb := _box()
	sb.bg_color = color
	sb.draw_center = color.a > 0.0
	sb.set_corner_radius_all(int(round(minf(radius, minf(rect.size.x, rect.size.y) * 0.5))))
	sb.set_border_width_all(int(round(border_width)))
	sb.border_color = border_color
	sb.shadow_color = shadow_color
	sb.shadow_size = shadow_size
	sb.shadow_offset = Vector2.ZERO
	ci.draw_style_box(sb, rect)


## Draws one block in the given style: gem, flat, glass or neon.
static func draw_block(ci: CanvasItem, rect: Rect2, color: Color, block_style: String, alpha: float = 1.0) -> void:
	var w := rect.size.x
	var r := w * 0.2
	match block_style:
		"flat":
			rounded(ci, rect, Color(color, alpha), r)
		"glass":
			rounded(ci, rect, Color(color, 0.24 * alpha), r, Color(color, 0.95 * alpha), maxf(1.5, w * 0.065))
			var gl := Rect2(rect.position + Vector2(w * 0.2, rect.size.y * 0.16), Vector2(w * 0.32, rect.size.y * 0.12))
			rounded(ci, gl, Color(1, 1, 1, 0.45 * alpha), gl.size.y * 0.5)
		"neon":
			rounded(ci, rect, Color(color.darkened(0.74), alpha), r, Color(color, alpha), maxf(1.5, w * 0.075), Color(color, 0.4 * alpha), int(w * 0.16))
		_:
			rounded(ci, rect, Color(color.darkened(0.34), alpha), r)
			var top := Rect2(rect.position, Vector2(w, rect.size.y * 0.88))
			rounded(ci, top, Color(color, alpha), r)
			var hl := Rect2(rect.position + Vector2(w * 0.16, rect.size.y * 0.1), Vector2(w * 0.68, rect.size.y * 0.15))
			rounded(ci, hl, Color(color.lightened(0.5), 0.5 * alpha), hl.size.y * 0.5)
