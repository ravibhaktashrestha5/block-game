class_name LogoView
extends Control
## The Block Game mark: a 3x3 grid with six blocks. Optionally animates the
## blocks dropping in one after another.

const BLOCKS := [
	[Vector2i(0, 0), 0], [Vector2i(1, 0), 0], [Vector2i(0, 1), 0],
	[Vector2i(2, 1), 1], [Vector2i(2, 2), 1], [Vector2i(1, 2), 2],
]
const STAGGER := 0.09
const DROP_TIME := 0.38

var show_empty := true
var _t := 99.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func play() -> void:
	_t = 0.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _t > STAGGER * BLOCKS.size() + DROP_TIME:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var side := minf(size.x, size.y)
	var cell := side / 3.0
	var o := (size - Vector2(side, side)) * 0.5
	var gap := cell * 0.08
	var style := ThemeManager.block_style()
	if show_empty:
		for y in 3:
			for x in 3:
				var r := Rect2(o + Vector2(x, y) * cell, Vector2(cell, cell)).grow(-gap)
				BlockPainter.rounded(self, r, Color(ThemeManager.color("cell"), 0.7), r.size.x * 0.2)
	for i in BLOCKS.size():
		var pos: Vector2i = BLOCKS[i][0]
		var col := ThemeManager.color(["accent", "accent2", "accent3"][BLOCKS[i][1]])
		var k := clampf((_t - i * STAGGER) / DROP_TIME, 0.0, 1.0)
		if k <= 0.0:
			continue
		var e := UIKit.ease_out_back(k)
		var r := Rect2(o + Vector2(pos) * cell, Vector2(cell, cell)).grow(-gap)
		r.position.y -= (1.0 - e) * cell * 0.9
		BlockPainter.draw_block(self, r, col, style, clampf(k * 2.0, 0.0, 1.0))
