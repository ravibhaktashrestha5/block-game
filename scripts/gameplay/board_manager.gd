class_name BoardManager
extends RefCounted
## Pure 8x8 board model. Each cell stores a colour index, or EMPTY.
## Has no node dependencies so it can be unit-tested headless.

const SIZE := 8
const EMPTY := -1

var cells: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	reset()


func reset() -> void:
	cells.resize(SIZE * SIZE)
	cells.fill(EMPTY)


static func index_of(x: int, y: int) -> int:
	return y * SIZE + x


func is_inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < SIZE and y < SIZE


func get_cell(x: int, y: int) -> int:
	if not is_inside(x, y):
		return EMPTY
	return cells[index_of(x, y)]


func set_cell(x: int, y: int, value: int) -> void:
	if is_inside(x, y):
		cells[index_of(x, y)] = value


func is_occupied(x: int, y: int) -> bool:
	return get_cell(x, y) != EMPTY


func can_place(piece: Piece, origin: Vector2i) -> bool:
	if piece == null:
		return false
	for offset in piece.cells:
		var p := origin + offset
		if not is_inside(p.x, p.y) or cells[index_of(p.x, p.y)] != EMPTY:
			return false
	return true


## Writes the piece onto the board. Call can_place() first.
func place(piece: Piece, origin: Vector2i) -> Array[Vector2i]:
	var placed: Array[Vector2i] = []
	for offset in piece.cells:
		var p := origin + offset
		cells[index_of(p.x, p.y)] = piece.color
		placed.append(p)
	return placed


func full_rows() -> Array[int]:
	var rows: Array[int] = []
	for y in SIZE:
		var full := true
		for x in SIZE:
			if cells[index_of(x, y)] == EMPTY:
				full = false
				break
		if full:
			rows.append(y)
	return rows


func full_cols() -> Array[int]:
	var cols: Array[int] = []
	for x in SIZE:
		var full := true
		for y in SIZE:
			if cells[index_of(x, y)] == EMPTY:
				full = false
				break
		if full:
			cols.append(x)
	return cols


func find_full_lines() -> Dictionary:
	return {"rows": full_rows(), "cols": full_cols()}


## Unique cells covered by the given rows and columns. Intersections are counted once.
func cells_in_lines(rows: Array[int], cols: Array[int]) -> Array[Vector2i]:
	var seen := {}
	var result: Array[Vector2i] = []
	for r in rows:
		for x in SIZE:
			var p := Vector2i(x, r)
			if not seen.has(p):
				seen[p] = true
				result.append(p)
	for c in cols:
		for y in SIZE:
			var p := Vector2i(c, y)
			if not seen.has(p):
				seen[p] = true
				result.append(p)
	return result


func clear_cells(list: Array[Vector2i]) -> void:
	for p in list:
		set_cell(p.x, p.y, EMPTY)


## Rows and columns that would complete if the piece were placed at origin.
func lines_if_placed(piece: Piece, origin: Vector2i) -> Dictionary:
	var copy := duplicate_board()
	copy.place(piece, origin)
	return copy.find_full_lines()


func can_fit_anywhere(piece: Piece) -> bool:
	return first_valid_origin(piece) != Vector2i(-1, -1)


func first_valid_origin(piece: Piece) -> Vector2i:
	if piece == null:
		return Vector2i(-1, -1)
	for y in SIZE - piece.height + 1:
		for x in SIZE - piece.width + 1:
			var o := Vector2i(x, y)
			if can_place(piece, o):
				return o
	return Vector2i(-1, -1)


func is_empty_board() -> bool:
	for v in cells:
		if v != EMPTY:
			return false
	return true


func filled_count() -> int:
	var n := 0
	for v in cells:
		if v != EMPTY:
			n += 1
	return n


func duplicate_board() -> BoardManager:
	var b := BoardManager.new()
	b.cells = cells.duplicate()
	return b


func to_array() -> Array:
	return Array(cells)


func from_array(arr: Array) -> void:
	reset()
	for i in mini(arr.size(), SIZE * SIZE):
		cells[i] = int(arr[i])
