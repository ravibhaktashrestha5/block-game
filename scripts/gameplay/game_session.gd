class_name GameSession
extends RefCounted
## One game in progress: board, tray, score, combo and undo history.
## Pure logic: the gameplay screen drives it and renders the results.

const MODE_CLASSIC := "classic"
const MODE_DAILY := "daily"
const CLASSIC_UNDOS := 3
const DAILY_UNDOS := 1
const HISTORY_LIMIT := 5

var mode: String = MODE_CLASSIC
var daily_date: String = ""
var board: BoardManager = BoardManager.new()
var blocks: BlockManager = BlockManager.new()
var scoring: ScoreManager = ScoreManager.new()
var undos_left: int = CLASSIC_UNDOS
var is_over: bool = false
var moves: int = 0
var blocks_placed: int = 0
var lines_cleared: int = 0
var perfect_clears: int = 0
var best_multi_clear: int = 0
var best_at_start: int = 0
var counted_played: bool = false
var finalized: bool = false
var seed_value: int = 0
## Which block colour palette is active. Advances on every perfect clear.
var palette_index: int = 0
var _history: Array[Dictionary] = []


func start(game_mode: String, seed_override: int = 0, date: String = "") -> void:
	mode = game_mode
	daily_date = date
	board.reset()
	scoring.reset()
	blocks.setup(seed_override)
	seed_value = blocks.rng.seed
	undos_left = DAILY_UNDOS if mode == MODE_DAILY else CLASSIC_UNDOS
	is_over = false
	finalized = false
	counted_played = false
	moves = 0
	blocks_placed = 0
	lines_cleared = 0
	perfect_clears = 0
	best_multi_clear = 0
	palette_index = 0
	_history.clear()
	if mode == MODE_DAILY:
		_place_daily_obstacles()
	blocks.generate_set(board, 0)
	is_over = not blocks.any_piece_fits(board)


## Seeded, mirror-symmetric starting pattern for the daily challenge.
func _place_daily_obstacles() -> void:
	var rng := blocks.rng
	var pairs := rng.randi_range(4, 7)
	for i in pairs:
		var x := rng.randi_range(0, 3)
		var y := rng.randi_range(2, 7)
		var c := rng.randi_range(0, BlockManager.COLOR_COUNT - 1)
		board.set_cell(x, y, c)
		board.set_cell(BoardManager.SIZE - 1 - x, y, c)
	# Never start with a completed line.
	var lines := board.find_full_lines()
	var rows: Array[int] = lines["rows"]
	var cols: Array[int] = lines["cols"]
	board.clear_cells(board.cells_in_lines(rows, cols))


func score() -> int:
	return scoring.score


func can_undo() -> bool:
	return undos_left > 0 and not _history.is_empty()


## Places the tray piece in slot at origin. Returns an empty dictionary when the
## move is invalid, otherwise a full description of what happened.
func try_place(slot: int, origin: Vector2i) -> Dictionary:
	if is_over:
		return {}
	var piece := blocks.get_piece(slot)
	if piece == null or not board.can_place(piece, origin):
		return {}
	_push_history()
	var placed := board.place(piece, origin)
	blocks.take(slot)

	var lines := board.find_full_lines()
	var rows: Array[int] = lines["rows"]
	var cols: Array[int] = lines["cols"]
	var to_clear := board.cells_in_lines(rows, cols)
	var cleared: Array[Dictionary] = []
	for p in to_clear:
		cleared.append({"pos": p, "color": board.get_cell(p.x, p.y)})
	board.clear_cells(to_clear)

	var line_count := rows.size() + cols.size()
	var perfect := line_count > 0 and board.is_empty_board()
	var points := scoring.register_move(piece.cell_count(), line_count, perfect)

	moves += 1
	blocks_placed += piece.cell_count()
	lines_cleared += line_count
	best_multi_clear = maxi(best_multi_clear, line_count)
	if perfect:
		perfect_clears += 1
		palette_index += 1

	var new_set := false
	if blocks.is_empty():
		blocks.generate_set(board, scoring.score)
		new_set = true
	is_over = not blocks.any_piece_fits(board)

	return {
		"slot": slot,
		"piece": piece,
		"origin": origin,
		"placed": placed,
		"rows": rows,
		"cols": cols,
		"cleared": cleared,
		"lines": line_count,
		"perfect": perfect,
		"blocks": piece.cell_count(),
		"place_points": points["place_points"],
		"line_points": points["line_points"],
		"bonus": points["bonus"],
		"points": points["total"],
		"combo": points["combo"],
		"new_set": new_set,
		"assisted": new_set and not blocks.last_assist.is_empty(),
		"game_over": is_over,
		"palette_changed": perfect,
		"palette_index": palette_index,
	}



## Reverts the last move. Returns the stat deltas that were undone
## ({blocks, lines, perfect}), or an empty dictionary if undo is unavailable.
func undo() -> Dictionary:
	if not can_undo():
		return {}
	var snap: Dictionary = _history.pop_back()
	var deltas := {
		"blocks": blocks_placed - int(snap["blocks_placed"]),
		"lines": lines_cleared - int(snap["lines_cleared"]),
		"perfect": perfect_clears - int(snap["perfect_clears"]),
	}
	_restore_snapshot(snap)
	undos_left -= 1
	is_over = false
	return deltas


func _push_history() -> void:
	_history.append(_snapshot())
	while _history.size() > HISTORY_LIMIT:
		_history.pop_front()


func _snapshot() -> Dictionary:
	return {
		"board": board.to_array(),
		"tray": blocks.tray_to_data(),
		"rng_state": str(blocks.rng.state),
		"sets_generated": blocks.sets_generated,
		"assist": blocks.assist_state(),
		"scoring": scoring.to_dict(),
		"moves": moves,
		"blocks_placed": blocks_placed,
		"lines_cleared": lines_cleared,
		"perfect_clears": perfect_clears,
		"best_multi_clear": best_multi_clear,
		"palette_index": palette_index,
	}


func _restore_snapshot(snap: Dictionary) -> void:
	board.from_array(snap["board"])
	blocks.tray_from_data(snap["tray"])
	blocks.rng.state = String(snap["rng_state"]).to_int()
	blocks.sets_generated = int(snap.get("sets_generated", 0))
	var assist: Variant = snap.get("assist", {})
	blocks.restore_assist_state(assist if assist is Dictionary else {})
	scoring.from_dict(snap["scoring"])
	moves = int(snap["moves"])
	blocks_placed = int(snap["blocks_placed"])
	lines_cleared = int(snap["lines_cleared"])
	perfect_clears = int(snap["perfect_clears"])
	best_multi_clear = int(snap.get("best_multi_clear", 0))
	palette_index = int(snap.get("palette_index", 0))


func to_dict() -> Dictionary:
	var d := _snapshot()
	d["version"] = 1
	d["mode"] = mode
	d["daily_date"] = daily_date
	d["seed"] = str(seed_value)
	d["undos_left"] = undos_left
	d["is_over"] = is_over
	d["best_at_start"] = best_at_start
	d["counted_played"] = counted_played
	d["history"] = _history.duplicate(true)
	return d


static func from_dict(d: Dictionary) -> GameSession:
	if not d.has("board") or not d.has("tray"):
		return null
	var s := GameSession.new()
	s.mode = String(d.get("mode", MODE_CLASSIC))
	s.daily_date = String(d.get("daily_date", ""))
	s.seed_value = String(d.get("seed", "1")).to_int()
	s.blocks.rng.seed = s.seed_value
	s._restore_snapshot(d)
	s.undos_left = int(d.get("undos_left", 0))
	s.is_over = bool(d.get("is_over", false))
	s.best_at_start = int(d.get("best_at_start", 0))
	s.counted_played = bool(d.get("counted_played", false))
	var hist: Array = d.get("history", [])
	for h in hist:
		if h is Dictionary:
			s._history.append(h)
	# A tray must never be empty mid-game.
	if s.blocks.is_empty() and not s.is_over:
		s.blocks.generate_set(s.board, s.scoring.score)
	return s
