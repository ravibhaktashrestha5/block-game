class_name TraySlot
extends Control
## One of the three tray positions. Draws its piece at a reduced scale and
## dims it when it cannot fit anywhere on the board.

const APPEAR_TIME := 0.34
const SHAKE_TIME := 0.35

var piece: Piece = null
var cell_size := 24.0
var hidden_piece := false
var dimmed := false
var _appear_t := APPEAR_TIME
var _shake_t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ThemeManager.theme_changed.connect(queue_redraw)
	ThemeManager.palette_changed.connect(queue_redraw)
	set_process(false)


func set_piece(p: Piece, animate: bool = false, delay: float = 0.0) -> void:
	piece = p
	hidden_piece = false
	if animate and p != null:
		_appear_t = -delay
		set_process(true)
	else:
		_appear_t = APPEAR_TIME
	queue_redraw()


func set_hidden(value: bool) -> void:
	hidden_piece = value
	queue_redraw()


func set_dimmed(value: bool) -> void:
	if dimmed != value:
		dimmed = value
		queue_redraw()


func shake() -> void:
	_shake_t = SHAKE_TIME
	set_process(true)


func piece_center_global() -> Vector2:
	return global_position + size * 0.5


func _process(delta: float) -> void:
	_appear_t += delta
	_shake_t = maxf(0.0, _shake_t - delta)
	if _appear_t >= APPEAR_TIME and _shake_t <= 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if piece == null or hidden_piece:
		return
	var a := clampf(_appear_t / APPEAR_TIME, 0.0, 1.0)
	if a <= 0.0:
		return
	var cell := cell_size * lerpf(0.5, 1.0, UIKit.ease_out_back(a))
	var px := Vector2(piece.width, piece.height) * cell
	var off := Vector2.ZERO
	if _shake_t > 0.0:
		off.x = sin(_shake_t * 55.0) * 7.0 * (_shake_t / SHAKE_TIME)
	var tl := (size - px) * 0.5 + off
	var alpha := (0.3 if dimmed else 1.0) * clampf(a * 1.6, 0.0, 1.0)
	var col := ThemeManager.block_color(piece.color)
	var style := ThemeManager.block_style()
	for c in piece.cells:
		var r := Rect2(tl + Vector2(c) * cell, Vector2(cell, cell)).grow(-cell * 0.05)
		BlockPainter.draw_block(self, r, col, style, alpha)
