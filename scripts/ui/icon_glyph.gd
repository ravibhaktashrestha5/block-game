class_name IconGlyph
extends Control
## Vector icons drawn in code, so they stay crisp at any resolution and follow
## the active colour theme. No icon font or image assets needed.

var icon := "pause"
var color_key := "text"
var tint := Color(0, 0, 0, 0)
## Fraction of the control's smaller side used by the icon.
var fill_ratio := 1.0


func _init(icon_name: String = "pause", key: String = "text", px: float = 22.0) -> void:
	icon = icon_name
	color_key = key
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	ThemeManager.theme_changed.connect(queue_redraw)


func set_icon(icon_name: String) -> void:
	icon = icon_name
	queue_redraw()


func _draw() -> void:
	var c := tint if tint.a > 0.0 else ThemeManager.color(color_key)
	var s := minf(size.x, size.y) * fill_ratio
	var o := (size - Vector2(s, s)) * 0.5
	var w := maxf(2.0, s * 0.11)
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match icon:
		"pause":
			BlockPainter.rounded(self, Rect2(P.call(0.2, 0.12), Vector2(0.2, 0.76) * s), c, s * 0.06)
			BlockPainter.rounded(self, Rect2(P.call(0.6, 0.12), Vector2(0.2, 0.76) * s), c, s * 0.06)
		"play":
			draw_colored_polygon(PackedVector2Array([P.call(0.22, 0.1), P.call(0.88, 0.5), P.call(0.22, 0.9)]), c)
		"undo":
			_arc_arrow(P.call(0.55, 0.56), s * 0.32, PI, TAU + PI * 0.3, false, c, w)
		"restart":
			_arc_arrow(P.call(0.5, 0.5), s * 0.36, -PI * 0.35, PI * 1.35, true, c, w)
		"back":
			draw_polyline(PackedVector2Array([P.call(0.62, 0.15), P.call(0.28, 0.5), P.call(0.62, 0.85)]), c, w, true)
		"close":
			draw_line(P.call(0.2, 0.2), P.call(0.8, 0.8), c, w, true)
			draw_line(P.call(0.8, 0.2), P.call(0.2, 0.8), c, w, true)
		"check":
			draw_polyline(PackedVector2Array([P.call(0.15, 0.52), P.call(0.4, 0.76), P.call(0.86, 0.26)]), c, w, true)
		"lock":
			draw_arc(P.call(0.5, 0.42), s * 0.2, PI, TAU, 16, c, w, true)
			draw_line(P.call(0.3, 0.42), P.call(0.3, 0.5), c, w, true)
			draw_line(P.call(0.7, 0.42), P.call(0.7, 0.5), c, w, true)
			BlockPainter.rounded(self, Rect2(P.call(0.18, 0.48), Vector2(0.64, 0.44) * s), c, s * 0.08)
		"trophy":
			draw_colored_polygon(PackedVector2Array([P.call(0.24, 0.12), P.call(0.76, 0.12), P.call(0.7, 0.42), P.call(0.58, 0.56), P.call(0.42, 0.56), P.call(0.3, 0.42)]), c)
			draw_arc(P.call(0.24, 0.28), s * 0.12, PI * 0.5, PI * 1.5, 10, c, w * 0.8, true)
			draw_arc(P.call(0.76, 0.28), s * 0.12, -PI * 0.5, PI * 0.5, 10, c, w * 0.8, true)
			draw_rect(Rect2(P.call(0.45, 0.55), Vector2(0.1, 0.2) * s), c)
			BlockPainter.rounded(self, Rect2(P.call(0.28, 0.74), Vector2(0.44, 0.14) * s), c, s * 0.04)
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI * 0.5 + i * PI / 5.0
				var rad := 0.46 if i % 2 == 0 else 0.2
				pts.append(P.call(0.5 + cos(a) * rad, 0.53 + sin(a) * rad))
			draw_colored_polygon(pts, c)
		"gear":
			draw_arc(P.call(0.5, 0.5), s * 0.24, 0, TAU, 24, c, w, true)
			for i in 8:
				var a := i * TAU / 8.0
				draw_line(P.call(0.5 + cos(a) * 0.32, 0.5 + sin(a) * 0.32), P.call(0.5 + cos(a) * 0.46, 0.5 + sin(a) * 0.46), c, w * 1.3, true)
		"chart":
			BlockPainter.rounded(self, Rect2(P.call(0.12, 0.5), Vector2(0.2, 0.38) * s), c, s * 0.05)
			BlockPainter.rounded(self, Rect2(P.call(0.4, 0.14), Vector2(0.2, 0.74) * s), c, s * 0.05)
			BlockPainter.rounded(self, Rect2(P.call(0.68, 0.34), Vector2(0.2, 0.54) * s), c, s * 0.05)
		"calendar":
			BlockPainter.rounded(self, Rect2(P.call(0.12, 0.2), Vector2(0.76, 0.7) * s), Color(0, 0, 0, 0), s * 0.12, c, w)
			draw_line(P.call(0.14, 0.4), P.call(0.86, 0.4), c, w, true)
			draw_line(P.call(0.34, 0.1), P.call(0.34, 0.26), c, w, true)
			draw_line(P.call(0.66, 0.1), P.call(0.66, 0.26), c, w, true)
			BlockPainter.rounded(self, Rect2(P.call(0.3, 0.54), Vector2(0.16, 0.16) * s), c, s * 0.03)
		"sound":
			draw_colored_polygon(PackedVector2Array([P.call(0.1, 0.38), P.call(0.28, 0.38), P.call(0.5, 0.16), P.call(0.5, 0.84), P.call(0.28, 0.62), P.call(0.1, 0.62)]), c)
			draw_arc(P.call(0.5, 0.5), s * 0.18, -PI * 0.3, PI * 0.3, 10, c, w * 0.8, true)
			draw_arc(P.call(0.5, 0.5), s * 0.34, -PI * 0.3, PI * 0.3, 12, c, w * 0.8, true)
		"vibrate":
			BlockPainter.rounded(self, Rect2(P.call(0.32, 0.12), Vector2(0.36, 0.76) * s), Color(0, 0, 0, 0), s * 0.08, c, w)
			draw_line(P.call(0.14, 0.32), P.call(0.14, 0.68), c, w, true)
			draw_line(P.call(0.86, 0.32), P.call(0.86, 0.68), c, w, true)
		"grid":
			for gy in 2:
				for gx in 2:
					BlockPainter.rounded(self, Rect2(P.call(0.12 + gx * 0.42, 0.12 + gy * 0.42), Vector2(0.34, 0.34) * s), c, s * 0.08)
		"home":
			draw_polyline(PackedVector2Array([P.call(0.12, 0.5), P.call(0.5, 0.14), P.call(0.88, 0.5)]), c, w, true)
			draw_polyline(PackedVector2Array([P.call(0.24, 0.42), P.call(0.24, 0.86), P.call(0.76, 0.86), P.call(0.76, 0.42)]), c, w, true)
		"flame":
			var fl := PackedVector2Array()
			for i in 24:
				var a := i * TAU / 24.0
				var rr := 0.3 + 0.12 * maxf(0.0, -sin(a))
				fl.append(P.call(0.5 + cos(a) * 0.3, 0.6 + sin(a) * rr))
			draw_colored_polygon(fl, c)
		_:
			draw_circle(P.call(0.5, 0.5), s * 0.3, c)


## Arc with an arrow head at its start (or end).
func _arc_arrow(center: Vector2, radius: float, a0: float, a1: float, head_at_end: bool, c: Color, w: float) -> void:
	draw_arc(center, radius, a0, a1, 28, c, w, true)
	var a := a1 if head_at_end else a0
	var tip := center + Vector2(cos(a), sin(a)) * radius
	var dir := Vector2(-sin(a), cos(a))
	if not head_at_end:
		dir = -dir
	var side := Vector2(-dir.y, dir.x)
	var hl := radius * 0.62
	var p1 := tip + dir * hl * 0.55
	var p2 := tip - dir * hl * 0.5 + side * hl * 0.6
	var p3 := tip - dir * hl * 0.5 - side * hl * 0.6
	draw_colored_polygon(PackedVector2Array([p1, p2, p3]), c)
