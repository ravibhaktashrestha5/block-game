class_name DragLayer
extends Control
## Draws the piece being dragged. It follows the finger with light smoothing,
## grows from tray size to board size, tints red over invalid spots and flies
## back to the tray when dropped somewhere invalid.

var piece: Piece = null
var pitch := 40.0
var _center := Vector2.ZERO
var _target := Vector2.ZERO
var _scale := 1.0
var _scale_target := 1.0
var _invalid := false
var _flying := false
var _fly_done: Callable


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func begin(p: Piece, board_pitch: float, from_global: Vector2, from_scale: float) -> void:
	# Finish any fly-back still in progress so its piece returns to the tray.
	var cb := _fly_done
	_fly_done = Callable()
	if cb.is_valid():
		cb.call()
	piece = p
	pitch = board_pitch
	_center = from_global - global_position
	_target = _center
	_scale = from_scale
	_scale_target = 1.0
	_invalid = false
	_flying = false
	set_process(true)
	queue_redraw()


func move_to(global_center: Vector2) -> void:
	_target = global_center - global_position


func set_invalid(value: bool) -> void:
	if value != _invalid:
		_invalid = value
		queue_redraw()


func is_active() -> bool:
	return piece != null


func end_hide() -> void:
	piece = null
	_flying = false
	set_process(false)
	queue_redraw()
	# A fly-back cut short must still hand its piece back to the tray.
	var cb := _fly_done
	_fly_done = Callable()
	if cb.is_valid():
		cb.call()


func fly_back(global_center: Vector2, to_scale: float, done: Callable) -> void:
	_flying = true
	_invalid = false
	_target = global_center - global_position
	_scale_target = to_scale
	_fly_done = done
	set_process(true)


func _process(delta: float) -> void:
	var follow := 16.0 if _flying else 40.0
	_center = _center.lerp(_target, 1.0 - exp(-delta * follow))
	_scale = lerpf(_scale, _scale_target, 1.0 - exp(-delta * 20.0))
	if _flying and _center.distance_to(_target) < 2.0 and absf(_scale - _scale_target) < 0.03:
		_flying = false
		piece = null
		set_process(false)
		var cb := _fly_done
		_fly_done = Callable()
		if cb.is_valid():
			cb.call()
	queue_redraw()


func _draw() -> void:
	if piece == null:
		return
	var cell := pitch * _scale
	var px := Vector2(piece.width, piece.height) * cell
	var tl := _center - px * 0.5
	var col := ThemeManager.block_color(piece.color)
	if _invalid:
		col = col.lerp(ThemeManager.color("error"), 0.6)
	var style := ThemeManager.block_style()
	var shadow := Color(0, 0, 0, 0.28)
	for c in piece.cells:
		var r := Rect2(tl + Vector2(c) * cell, Vector2(cell, cell)).grow(-cell * 0.045)
		BlockPainter.rounded(self, Rect2(r.position + Vector2(0, cell * 0.14), r.size), shadow, r.size.x * 0.2)
	for c in piece.cells:
		var r := Rect2(tl + Vector2(c) * cell, Vector2(cell, cell)).grow(-cell * 0.045)
		BlockPainter.draw_block(self, r, col, style, 0.82 if _invalid else 1.0)
