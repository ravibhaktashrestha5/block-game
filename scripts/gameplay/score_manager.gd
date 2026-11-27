class_name ScoreManager
extends RefCounted
## Scoring rules.
##
## - Every placed cell is worth POINTS_PER_BLOCK.
## - Clearing n lines in one move is worth LINE_BASE * n * (n + 1) / 2
##   (1 line = 10, 2 = 30, 3 = 60, 4 = 100 ...), so multi-line clears pay more.
## - Consecutive clearing moves build a combo. Line points are multiplied by the
##   combo level. The combo survives up to COMBO_GRACE_MOVES - 1 moves without a
##   clear and resets on the COMBO_GRACE_MOVES-th.
## - Emptying the whole board adds PERFECT_CLEAR_BONUS.

const POINTS_PER_BLOCK := 1
const LINE_BASE := 10
const PERFECT_CLEAR_BONUS := 300
const COMBO_GRACE_MOVES := 3

var score: int = 0
var combo: int = 0
var moves_since_clear: int = 0
var best_combo: int = 0


func reset() -> void:
	score = 0
	combo = 0
	moves_since_clear = 0
	best_combo = 0


static func line_points(lines: int) -> int:
	if lines <= 0:
		return 0
	return LINE_BASE * ((lines * (lines + 1)) >> 1)


## Applies a move and returns the breakdown of points earned.
func register_move(blocks: int, lines: int, perfect: bool) -> Dictionary:
	var place_points := blocks * POINTS_PER_BLOCK
	var line_score := 0
	var bonus := 0
	if lines > 0:
		combo += 1
		moves_since_clear = 0
		line_score = line_points(lines) * combo
		if perfect:
			bonus = PERFECT_CLEAR_BONUS
	else:
		moves_since_clear += 1
		if moves_since_clear >= COMBO_GRACE_MOVES:
			combo = 0
	best_combo = maxi(best_combo, combo)
	var total := place_points + line_score + bonus
	score += total
	return {
		"place_points": place_points,
		"line_points": line_score,
		"bonus": bonus,
		"total": total,
		"combo": combo,
	}


## How many more moves without a clear the current combo survives.
func combo_moves_left() -> int:
	if combo <= 0:
		return 0
	return COMBO_GRACE_MOVES - moves_since_clear


func to_dict() -> Dictionary:
	return {"score": score, "combo": combo, "moves_since_clear": moves_since_clear, "best_combo": best_combo}


func from_dict(d: Dictionary) -> void:
	score = int(d.get("score", 0))
	combo = int(d.get("combo", 0))
	moves_since_clear = int(d.get("moves_since_clear", 0))
	best_combo = int(d.get("best_combo", 0))
