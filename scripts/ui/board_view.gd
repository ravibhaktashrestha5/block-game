class_name BoardView
extends Control
## Renders the 8x8 board, the drag preview, the "lines about to clear"
## highlight, and placement / clearing animations. Redraws only while
## something changes.

const SIZE := BoardManager.SIZE
const POP_TIME := 0.2
const CLEAR_TIME := 0.42
const CLEAR_STAGGER := 0.028

var board: BoardManager
var pitch := 40.0
var board_rect := Rect2()

var _frame_rect := Rect2()
var _preview_piece: Piece = null
var _preview_cells: Dictionary = {}
var _preview_lines: Dictionary = {}
var _pops: Dictionary = {}
var _clears: Array[Dictionary] = []
var _clear_t := 0.0
var _shake := 0.0
var _shake_t := 0.0
var _wave_t := -1.0
const WAVE_TIME := 0.9


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	ThemeManager.theme_changed.connect(queue_redraw)
	ThemeManager.palette_changed.connect(queue_redraw)
	_layout()
	set_process(false)


func _layout() -> void:
	var side := minf(size.x, size.y)
	_frame_rect = Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))
	var pad := side * 0.028
	board_rect = _frame_rect.grow(-pad)
	pitch = board_rect.size.x / SIZE
	queue_redraw()


func cell_rect(pos: Vector2i) -> Rect2:
	return Rect2(board_rect.position + Vector2(pos) * pitch, Vector2(pitch, pitch)).grow(-pitch * 0.045)


func global_cell_center(pos: Vector2i) -> Vector2:
	return global_position + cell_rect(pos).get_center()


func global_board_rect() -> Rect2:
	return Rect2(global_position + board_rect.position, board_rect.size)


## Candidate grid origins for a piece whose top-left corner is at a global
## position, nearest first. Lets drops snap to the closest valid spot.
func origin_candidates(top_left_global: Vector2) -> Array[Vector2i]:
	var local := (top_left_global - global_position - board_rect.position) / pitch
	var fx := floori(local.x)
	var fy := floori(local.y)
	var out: Array[Vector2i] = []
	var dist: Array[float] = []
	for dy in 2:
		for dx in 2:
			var o := Vector2i(fx + dx, fy + dy)
			var d := Vector2(o).distance_to(local)
			if d <= 0.78:
				var i := 0
				while i < dist.size() and dist[i] < d:
					i += 1
				out.insert(i, o)
				dist.insert(i, d)
	return out


func set_preview(piece: Piece, origin: Vector2i, lines: Dictionary) -> void:
	_preview_piece = piece
	_preview_cells.clear()
	_preview_lines.clear()
	for c in piece.cells:
		_preview_cells[origin + c] = true
	var rows: Array[int] = lines.get("rows", [] as Array[int])
	var cols: Array[int] = lines.get("cols", [] as Array[int])
	for p in board.cells_in_lines(rows, cols):
		_preview_lines[p] = true
	queue_redraw()


func clear_preview() -> void:
	if _preview_piece == null and _preview_cells.is_empty():
		return
	_preview_piece = null
	_preview_cells.clear()
	_preview_lines.clear()
	queue_redraw()


func animate_place(cells: Array[Vector2i]) -> void:
	for p in cells:
		_pops[p] = 0.0
	set_process(true)


## cleared: [{pos, color}]. Cells animate outward from the placed piece.
func animate_clear(cleared: Array[Dictionary], focus: Vector2) -> void:
	_clear_t = 0.0
	for c in cleared:
		var pos: Vector2i = c["pos"]
		var delay := Vector2(pos).distance_to(focus) * CLEAR_STAGGER
		_clears.append({"pos": pos, "color": int(c["color"]), "delay": delay, "t": 0.0})
		_pops.erase(pos)
	set_process(true)


## Colour wave across the board, used when the block palette changes.
func play_wave() -> void:
	_wave_t = 0.0
	set_process(true)


func shake(amount: float) -> void:
	_shake = amount
	_shake_t = 0.25
	set_process(true)


func is_animating() -> bool:
	return not _clears.is_empty() or not _pops.is_empty()


func _process(delta: float) -> void:
	for p: Vector2i in _pops.keys():
		_pops[p] += delta
		if _pops[p] >= POP_TIME:
			_pops.erase(p)
	var keep: Array[Dictionary] = []
	for c in _clears:
		c["t"] += delta
		if c["t"] < c["delay"] + CLEAR_TIME:
			keep.append(c)
	_clears = keep
	_shake_t = maxf(0.0, _shake_t - delta)
	if _wave_t >= 0.0:
		_wave_t += delta
		if _wave_t > WAVE_TIME:
			_wave_t = -1.0
	if _pops.is_empty() and _clears.is_empty() and _shake_t <= 0.0 and _wave_t < 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if board == null:
		return
	var offset := Vector2.ZERO
	if _shake_t > 0.0:
		var k := _shake_t / 0.25
		offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * k
	draw_set_transform(offset)

	BlockPainter.rounded(self, _frame_rect, ThemeManager.color("surface"), _frame_rect.size.x * 0.045, Color(ThemeManager.color("surface2"), 1.0), 2.0)
	var style := ThemeManager.block_style()
	var empty_col := ThemeManager.color("cell")
	var hl_col := Color.WHITE
	if _preview_piece != null:
		hl_col = ThemeManager.block_color(_preview_piece.color)

	for y in SIZE:
		for x in SIZE:
			var p := Vector2i(x, y)
			var r := cell_rect(p)
			var v := board.get_cell(x, y)
			if v == BoardManager.EMPTY:
				BlockPainter.rounded(self, r, empty_col, r.size.x * 0.2)
				if _wave_t >= 0.0:
					var wk := clampf((_wave_t - (x + y) * 0.035) / 0.4, 0.0, 1.0)
					if wk > 0.0 and wk < 1.0:
						BlockPainter.draw_block(self, r, ThemeManager.block_color(x + y), style, sin(wk * PI) * 0.7)
				if _preview_cells.has(p):
					var a := 0.9 if _preview_lines.has(p) else 0.42
					BlockPainter.draw_block(self, r, hl_col, style, a)
			else:
				var col := ThemeManager.block_color(v)
				if _preview_lines.has(p):
					col = hl_col.lightened(0.12)
				if _pops.has(p):
					var k: float = clampf(_pops[p] / POP_TIME, 0.0, 1.0)
					var sc := lerpf(0.7, 1.0, UIKit.ease_out_back(k))
					r = Rect2(r.get_center() - r.size * sc * 0.5, r.size * sc)
				BlockPainter.draw_block(self, r, col, style)

	for c in _clears:
		var q: float = (c["t"] - c["delay"]) / CLEAR_TIME
		var r := cell_rect(c["pos"])
		var col := ThemeManager.block_color(c["color"])
		if q <= 0.0:
			BlockPainter.draw_block(self, r, col, style)
			continue
		q = clampf(q, 0.0, 1.0)
		var whiten := clampf(1.0 - q * 3.0, 0.0, 1.0) * 0.7
		var sc := 1.0 + 0.12 * sin(minf(q * 3.0, 1.0) * PI) - UIKit.ease_out_cubic(q) * 0.85
		sc = maxf(sc, 0.05)
		var rr := Rect2(r.get_center() - r.size * sc * 0.5, r.size * sc)
		BlockPainter.draw_block(self, rr, col.lerp(Color.WHITE, whiten), style, 1.0 - q * q)
	draw_set_transform(Vector2.ZERO)
