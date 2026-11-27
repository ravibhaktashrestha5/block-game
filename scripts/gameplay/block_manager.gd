class_name BlockManager
extends RefCounted
## Generates and holds the three tray pieces.
##
## Generation is seeded, so the daily challenge produces the same pieces for
## every player. Sets are "fair": early attempts require that all three pieces
## can be placed one after another, later attempts accept any set where at least
## one piece fits. Large pieces become more common as the score grows.
##
## Assisted clears: every so often a set includes a piece that exactly
## completes the most rows/columns on the current board (and sometimes a second
## piece that sets up a follow-up clear for a combo). Assists are spaced out by
## a cooldown and a rising chance, so they feel like a lucky break, not a rule.
##
## Board-clear plans: when only a few blocks are left, the dealer looks for up
## to three pieces that, placed in the right spots, empty the whole board, and
## deals them most of the time. Near game over (crowded board) the cooldown is
## skipped so the next deal is very likely to contain a clearing piece. All help
## happens through what is dealt; pieces already in the tray never change.

const TRAY_SIZE := 3
const COLOR_COUNT := 7
const SOLVABLE_ATTEMPTS := 8
const FIT_ATTEMPTS := 20

## Sets that must pass after an assist before another can happen.
const ASSIST_COOLDOWN := 1
## Chance on the first eligible set, and how much it grows per extra set.
const ASSIST_BASE_CHANCE := 0.45
const ASSIST_CHANCE_STEP := 0.25
## Extra chance when the board is crowded (help when things get tight).
const ASSIST_CROWDED_BONUS := 0.25
const ASSIST_CROWDED_FILL := 0.45
const ASSIST_MAX_CHANCE := 0.9
## Near game over: above this fill the cooldown is ignored and the chance is
## at least ASSIST_DANGER_CHANCE.
const ASSIST_DANGER_FILL := 0.55
const ASSIST_DANGER_CHANCE := 0.85
## Board-clear plans are searched when at most this many blocks remain.
const PLAN_MAX_FILLED := 22
## Largest empty region the plan search will try to fill with 3 pieces.
const PLAN_MAX_REGION := 18
## Chance to deal a board-clear plan when one exists.
const PLAN_CHANCE := 0.75
## Below this fill, single-line assists are skipped (nothing worth rescuing).
const ASSIST_MIN_FILL := 0.2
## Chance that an assist also includes a piece for a follow-up clear (combo).
const ASSIST_CHAIN_CHANCE := 0.45

## Can be switched off (used by tests to measure the assist's effect).
var assist_enabled: bool = true
var rng := RandomNumberGenerator.new()
var tray: Array = [null, null, null]
var sets_generated: int = 0
var sets_since_assist: int = 0
var assists_given: int = 0
## Details of the last set's assist ({} when it had none): {slot, origin, lines, chained}.
var last_assist: Dictionary = {}


func setup(seed_value: int = 0) -> void:
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	tray = [null, null, null]
	sets_generated = 0
	sets_since_assist = 0
	assists_given = 0
	last_assist = {}


func assist_state() -> Dictionary:
	return {"since": sets_since_assist, "given": assists_given}


func restore_assist_state(d: Dictionary) -> void:
	sets_since_assist = int(d.get("since", 0))
	assists_given = int(d.get("given", 0))


func get_piece(slot: int) -> Piece:
	if slot < 0 or slot >= tray.size():
		return null
	return tray[slot]


func take(slot: int) -> Piece:
	var p := get_piece(slot)
	if p != null:
		tray[slot] = null
	return p


func is_empty() -> bool:
	for p in tray:
		if p != null:
			return false
	return true


func remaining() -> Array:
	var out: Array = []
	for p in tray:
		if p != null:
			out.append(p)
	return out


func any_piece_fits(board: BoardManager) -> bool:
	for p in tray:
		if p != null and board.can_fit_anywhere(p):
			return true
	return false


func can_slot_fit(slot: int, board: BoardManager) -> bool:
	var p := get_piece(slot)
	return p != null and board.can_fit_anywhere(p)


func generate_set(board: BoardManager, score: int = 0) -> void:
	var difficulty := clampf(float(score) / 4000.0, 0.0, 1.0)
	var candidate: Array = []
	for attempt in FIT_ATTEMPTS + 1:
		candidate = _random_set(difficulty)
		if attempt < SOLVABLE_ATTEMPTS:
			if _set_solvable(board, candidate):
				break
		elif attempt < FIT_ATTEMPTS:
			if _any_fits(board, candidate):
				break
	last_assist = {}
	if assist_enabled and sets_generated > 0:
		if not _apply_clear_plan(board, candidate) and _should_assist(board):
			_apply_assist(board, candidate)
	if last_assist.is_empty():
		sets_since_assist += 1
	else:
		sets_since_assist = 0
		assists_given += 1
	tray = candidate
	sets_generated += 1


## Rolls whether this set gets an assist. Always consumes exactly one random
## number so seeded (daily) games stay reproducible.
func _should_assist(board: BoardManager) -> bool:
	var roll := rng.randf()
	var fill := float(board.filled_count()) / float(BoardManager.SIZE * BoardManager.SIZE)
	if fill >= ASSIST_DANGER_FILL:
		var danger := maxf(ASSIST_DANGER_CHANCE, ASSIST_BASE_CHANCE + ASSIST_CHANCE_STEP * float(sets_since_assist))
		return roll < minf(danger, 0.95)
	if sets_since_assist < ASSIST_COOLDOWN:
		return false
	var chance := ASSIST_BASE_CHANCE + ASSIST_CHANCE_STEP * float(sets_since_assist - ASSIST_COOLDOWN)
	if fill >= ASSIST_CROWDED_FILL:
		chance += ASSIST_CROWDED_BONUS
	return roll < minf(chance, ASSIST_MAX_CHANCE)


## Replaces one piece of the set with the best line-clearing piece, and
## sometimes a second one with a piece that clears again afterwards.
func _apply_assist(board: BoardManager, pieces: Array) -> void:
	var fill := float(board.filled_count()) / float(BoardManager.SIZE * BoardManager.SIZE)
	var best := best_clearing_move(board)
	if best.is_empty():
		return
	if int(best["lines"]) < 2 and fill < ASSIST_MIN_FILL:
		return
	var slot := rng.randi_range(0, TRAY_SIZE - 1)
	var keep_color: int = (pieces[slot] as Piece).color
	var first := Piece.create(best["id"], PieceShapes.get_shape(best["id"]), keep_color)
	pieces[slot] = first
	last_assist = {"slot": slot, "origin": best["origin"], "lines": best["lines"], "chained": false}

	if rng.randf() >= ASSIST_CHAIN_CHANCE:
		return
	var after := board.duplicate_board()
	after.place(first, best["origin"])
	var lines := after.find_full_lines()
	var rows: Array[int] = lines["rows"]
	var cols: Array[int] = lines["cols"]
	after.clear_cells(after.cells_in_lines(rows, cols))
	var follow := best_clearing_move(after)
	if follow.is_empty():
		return
	var slot2 := (slot + 1 + rng.randi_range(0, TRAY_SIZE - 2)) % TRAY_SIZE
	var color2: int = (pieces[slot2] as Piece).color
	pieces[slot2] = Piece.create(follow["id"], PieceShapes.get_shape(follow["id"]), color2)
	last_assist["chained"] = true
	last_assist["chain_slot"] = slot2


## The placement that completes the most lines (then clears the most cells).
## Ties are broken randomly for variety. Returns {id, origin, lines, cells}
## or {} when no single piece can complete a line.
func best_clearing_move(board: BoardManager) -> Dictionary:
	var n := BoardManager.SIZE
	var row_empty := PackedInt32Array()
	var col_empty := PackedInt32Array()
	row_empty.resize(n)
	col_empty.resize(n)
	for y in n:
		for x in n:
			if board.cells[BoardManager.index_of(x, y)] == BoardManager.EMPTY:
				row_empty[y] += 1
				col_empty[x] += 1
	# Skip work entirely when no line is close to complete.
	var closest := n
	for i in n:
		if row_empty[i] > 0:
			closest = mini(closest, row_empty[i])
		if col_empty[i] > 0:
			closest = mini(closest, col_empty[i])
	if closest > 5:
		return {}

	var filled := board.filled_count()
	var best: Dictionary = {}
	var best_key := -1
	var ties := 0
	var row_hits := PackedInt32Array()
	var col_hits := PackedInt32Array()
	row_hits.resize(n)
	col_hits.resize(n)
	for e in PieceShapes.entries():
		var p := Piece.create(e["id"], PieceShapes.get_shape(e["id"]), 0)
		for oy in n - p.height + 1:
			for ox in n - p.width + 1:
				var origin := Vector2i(ox, oy)
				if not board.can_place(p, origin):
					continue
				row_hits.fill(0)
				col_hits.fill(0)
				for c in p.cells:
					row_hits[oy + c.y] += 1
					col_hits[ox + c.x] += 1
				var full_rows := 0
				var full_cols := 0
				for i in n:
					if row_hits[i] > 0 and row_hits[i] == row_empty[i]:
						full_rows += 1
					if col_hits[i] > 0 and col_hits[i] == col_empty[i]:
						full_cols += 1
				var lines := full_rows + full_cols
				if lines == 0:
					continue
				var cleared := (full_rows + full_cols) * n - full_rows * full_cols
				var perfect := filled + p.cell_count() - cleared == 0
				var key := lines * 1000 + cleared * 10 + p.cell_count() + (1000000 if perfect else 0)
				if key > best_key:
					best_key = key
					ties = 1
					best = {"id": e["id"], "origin": origin, "lines": lines, "cells": cleared, "perfect": perfect}
				elif key == best_key:
					ties += 1
					if rng.randi_range(1, ties) == 1:
						best = {"id": e["id"], "origin": origin, "lines": lines, "cells": cleared, "perfect": perfect}
	return best



func _random_set(difficulty: float) -> Array:
	var colors: Array = range(COLOR_COUNT)
	# Deterministic shuffle using our own rng so seeded games replay identically.
	for i in range(colors.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = colors[i]
		colors[i] = colors[j]
		colors[j] = tmp
	var out: Array = []
	for i in TRAY_SIZE:
		var id := _pick_shape(difficulty)
		out.append(Piece.create(id, PieceShapes.get_shape(id), int(colors[i])))
	return out


func _pick_shape(difficulty: float) -> String:
	var entries := PieceShapes.entries()
	var total := 0.0
	for e in entries:
		total += _weight(e, difficulty)
	var roll := rng.randf() * total
	for e in entries:
		roll -= _weight(e, difficulty)
		if roll <= 0.0:
			return e["id"]
	return entries[entries.size() - 1]["id"]


func _weight(e: Dictionary, difficulty: float) -> float:
	var w: float = e["weight"]
	if e["big"]:
		w *= 1.0 + difficulty * 0.8
	return w


func _any_fits(board: BoardManager, pieces: Array) -> bool:
	for p in pieces:
		if board.can_fit_anywhere(p):
			return true
	return false


## True when some ordering of the pieces can be placed one after another,
## using a greedy first-fit placement and applying line clears in between.
func _set_solvable(board: BoardManager, pieces: Array) -> bool:
	var orders := [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
	for order: Array in orders:
		var sim := board.duplicate_board()
		var ok := true
		for idx: int in order:
			var p: Piece = pieces[idx]
			var o := sim.first_valid_origin(p)
			if o.x < 0:
				ok = false
				break
			sim.place(p, o)
			var lines := sim.find_full_lines()
			var rows: Array[int] = lines["rows"]
			var cols: Array[int] = lines["cols"]
			sim.clear_cells(sim.cells_in_lines(rows, cols))
		if ok:
			return true
	return false


func tray_to_data() -> Array:
	var out: Array = []
	for p in tray:
		out.append(null if p == null else (p as Piece).to_dict())
	return out


func tray_from_data(data: Array) -> void:
	tray = [null, null, null]
	for i in mini(data.size(), TRAY_SIZE):
		if data[i] is Dictionary:
			tray[i] = Piece.from_dict(data[i])

# --- board-clear plans -----------------------------------------------------

## Deals a board-clear plan into the set when one exists (PLAN_CHANCE).
## Returns true when it did.
func _apply_clear_plan(board: BoardManager, pieces: Array) -> bool:
	var filled := board.filled_count()
	if filled == 0 or filled > PLAN_MAX_FILLED:
		return false
	var plan := find_clear_plan(board)
	if plan.is_empty():
		return false
	if rng.randf() >= PLAN_CHANCE:
		return false
	var order: Array = range(TRAY_SIZE)
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = order[i]
		order[i] = order[j]
		order[j] = tmp
	var slots: Array = []
	for k in plan.size():
		var slot: int = order[k]
		var color: int = (pieces[slot] as Piece).color
		pieces[slot] = Piece.create(plan[k]["id"], PieceShapes.get_shape(plan[k]["id"]), color)
		slots.append(slot)
	last_assist = {"slot": slots[0], "origin": plan[0]["origin"], "lines": 0, "chained": plan.size() > 1, "plan": plan, "plan_slots": slots}
	return true


## Finds up to three placements that leave the board completely empty.
## Returns [{id, origin}] in an order that works, or [] if none was found.
func find_clear_plan(board: BoardManager) -> Array:
	var n := BoardManager.SIZE
	var rows := {}
	var cols := {}
	for y in n:
		for x in n:
			if board.cells[BoardManager.index_of(x, y)] != BoardManager.EMPTY:
				rows[y] = true
				cols[x] = true
	if rows.is_empty():
		return []
	# Candidate target line sets that cover every remaining block.
	var targets: Array = []
	if rows.size() <= 3:
		targets.append({"rows": rows.keys(), "cols": []})
	if cols.size() <= 3:
		targets.append({"rows": [], "cols": cols.keys()})
	for r: int in rows:
		for c: int in cols:
			if _covers(board, [r], [c]):
				targets.append({"rows": [r], "cols": [c]})
	# Smallest regions first: they are the most likely to tile.
	var regions: Array = []
	for t: Dictionary in targets:
		var region := {}
		for r: int in t["rows"]:
			for x in n:
				if board.get_cell(x, r) == BoardManager.EMPTY:
					region[Vector2i(x, r)] = true
		for c: int in t["cols"]:
			for y in n:
				if board.get_cell(c, y) == BoardManager.EMPTY:
					region[Vector2i(c, y)] = true
		if region.size() > 0 and region.size() <= PLAN_MAX_REGION:
			regions.append(region)
	regions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.size() < b.size())
	for region: Dictionary in regions:
		var tiling: Variant = _tile(region, TRAY_SIZE)
		if tiling == null:
			continue
		var ordered := _working_order(board, tiling)
		if not ordered.is_empty():
			return ordered
	return []


func _covers(board: BoardManager, rows: Array, cols: Array) -> bool:
	for y in BoardManager.SIZE:
		for x in BoardManager.SIZE:
			if board.get_cell(x, y) != BoardManager.EMPTY and not (y in rows or x in cols):
				return false
	return true


## Exact cover of region with at most max_pieces shapes. Returns
## [{id, origin}] or null. Ties between equally big shapes are shuffled.
func _tile(region: Dictionary, max_pieces: int) -> Variant:
	if region.is_empty():
		return []
	if max_pieces <= 0:
		return null
	var first := Vector2i(99, 99)
	for c: Vector2i in region:
		if c.y < first.y or (c.y == first.y and c.x < first.x):
			first = c
	var entries: Array = PieceShapes.entries().duplicate()
	for i in range(entries.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = entries[i]
		entries[i] = entries[j]
		entries[j] = tmp
	# Bigger pieces first: fewer pieces, more satisfying. Stable for equal sizes
	# is not guaranteed, but the shuffle above already provides variety.
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return PieceShapes.get_shape(a["id"]).size() > PieceShapes.get_shape(b["id"]).size())
	for e: Dictionary in entries:
		var cells := PieceShapes.get_shape(e["id"])
		if cells.size() > region.size():
			continue
		# cells[0] is the shape's top-left-most cell, so it must land on first.
		var origin := first - cells[0]
		var ok := true
		for c in cells:
			if not region.has(origin + c):
				ok = false
				break
		if not ok:
			continue
		var rest := region.duplicate()
		for c in cells:
			rest.erase(origin + c)
		var sub: Variant = _tile(rest, max_pieces - 1)
		if sub != null:
			var out: Array = [{"id": e["id"], "origin": origin}]
			out.append_array(sub)
			return out
	return null


## Finds an order in which the planned placements are all legal and the board
## ends empty (placing one piece may clear a line before the next).
func _working_order(board: BoardManager, plan: Array) -> Array:
	var orders: Array = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
	if plan.size() == 1:
		orders = [[0]]
	elif plan.size() == 2:
		orders = [[0, 1], [1, 0]]
	for order: Array in orders:
		var sim := board.duplicate_board()
		var ok := true
		for idx: int in order:
			var p := Piece.create(plan[idx]["id"], PieceShapes.get_shape(plan[idx]["id"]), 0)
			if not sim.can_place(p, plan[idx]["origin"]):
				ok = false
				break
			sim.place(p, plan[idx]["origin"])
			var lines := sim.find_full_lines()
			var lr: Array[int] = lines["rows"]
			var lc: Array[int] = lines["cols"]
			sim.clear_cells(sim.cells_in_lines(lr, lc))
		if ok and sim.is_empty_board():
			var out: Array = []
			for idx: int in order:
				out.append(plan[idx])
			return out
	return []
