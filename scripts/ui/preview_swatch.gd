class_name PreviewSwatch
extends Control
## Small preview used on the settings screen: either a theme's block palette or
## a 2x2 sample of a block style.

var theme_key := ""
var style_key := ""


func _init(theme_id: String = "", block_style: String = "") -> void:
	theme_key = theme_id
	style_key = block_style
	custom_minimum_size = Vector2(0, 44)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	ThemeManager.theme_changed.connect(queue_redraw)


func _draw() -> void:
	if theme_key != "":
		var t: Dictionary = ThemeManager.THEMES[theme_key]
		BlockPainter.rounded(self, Rect2(Vector2.ZERO, size), Color(t["bg"]), 12)
		var colors: Array = t["blocks"]
		var n := 5
		var cell := minf((size.x - 16.0) / n, size.y - 16.0)
		var total := cell * n
		var o := Vector2((size.x - total) * 0.5, (size.y - cell) * 0.5)
		for i in n:
			var r := Rect2(o + Vector2(i * cell, 0), Vector2(cell, cell)).grow(-cell * 0.08)
			BlockPainter.draw_block(self, r, Color(colors[i]), "gem")
	elif style_key != "":
		var cell := minf(size.x, size.y) * 0.5
		var o := (size - Vector2(cell, cell) * 2.0) * 0.5
		var keys := ["accent", "accent2", "accent3", "warm"]
		for i in 4:
			var r := Rect2(o + Vector2(i % 2, i >> 1) * cell, Vector2(cell, cell)).grow(-cell * 0.06)
			BlockPainter.draw_block(self, r, ThemeManager.color(keys[i]), style_key)
