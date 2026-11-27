extends SceneTree
## Headless logic tests.
## Run: godot --headless --path . --script res://tests/run_tests.gd
## Exit code is 0 when every test passes, 1 otherwise.

var _passed := 0
var _failed := 0
var _current := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	# Isolate persistence from the real save file.
	var sm: Node = root.get_node("SaveManager")
	sm.store = SaveStore.new("user://test_save_gm.json")
	sm.store.delete()
	sm.data = SaveStore.new("user://does_not_exist.json").load_data(sm.defaults())

	var tests := [
		"test_shapes_catalog",
		"test_valid_and_invalid_placement",
		"test_board_boundaries",
		"test_row_clear",
		"test_column_clear",
		"test_intersection_not_double_counted",
		"test_multi_line_clear",
		"test_line_points_table",
		"test_combo_scoring",
		"test_combo_grace_reset",
		"test_perfect_clear_bonus",
		"test_session_place_and_reject",
		"test_new_set_after_three",
		"test_game_over_detection",
		"test_full_board_no_fit",
		"test_empty_board_everything_fits",
		"test_undo",
		"test_session_serialization_roundtrip",
		"test_daily_determinism",
		"test_daily_obstacles_no_full_lines",
		"test_save_store_roundtrip_and_merge",
		"test_save_store_corrupt_file",
		"test_game_manager_stats_and_best",
		"test_game_manager_resume",
		"test_daily_streak",
		"test_achievements_and_unlocks",
		"test_random_play_invariants",
		"test_best_clearing_move",
		"test_assist_frequency_and_cooldown",
		"test_assist_state_persistence",
		"test_assist_score_impact",
		"test_assist_prefers_perfect_clear",
		"test_clear_plan_finder",
		"test_clear_plan_dealt",
		"test_palette_changes_on_perfect_clear",
	]
	for t: String in tests:
		_current = t
		var before := _failed
		call(t)
		print("%s %s" % ["PASS" if _failed == before else "FAIL", t])
	sm.store.delete()
	print("\n%d checks passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("  [%s] %s" % [_current, msg])


func piece(id: String, color: int = 0) -> Piece:
	return Piece.create(id, PieceShapes.get_shape(id), color)


func shape_by_rows(rows: Array) -> Piece:
	var cells: Array[Vector2i] = PieceShapes._parse(rows)
	var key := PieceShapes._key(cells)
	for e in PieceShapes.entries():
		if PieceShapes._key(PieceShapes.get_shape(e["id"])) == key:
			return piece(e["id"])
	assert(false, "no shape for %s" % [rows])
	return null


func fill_row(b: BoardManager, y: int, except_x: int = -1) -> void:
	for x in BoardManager.SIZE:
		if x != except_x:
			b.set_cell(x, y, 1)


func fill_col(b: BoardManager, x: int, except_y: int = -1) -> void:
	for y in BoardManager.SIZE:
		if y != except_y:
			b.set_cell(x, y, 2)


# --- shapes ----------------------------------------------------------------

func test_shapes_catalog() -> void:
	var entries := PieceShapes.entries()
	var ids := {}
	var families := {}
	for e in entries:
		check(not ids.has(e["id"]), "duplicate id %s" % e["id"])
		ids[e["id"]] = true
		families[e["family"]] = int(families.get(e["family"], 0)) + 1
		var cells := PieceShapes.get_shape(e["id"])
		var min_x := 99
		var min_y := 99
		for c in cells:
			min_x = mini(min_x, c.x)
			min_y = mini(min_y, c.y)
		check(min_x == 0 and min_y == 0, "%s not normalized" % e["id"])
	check(families["dot"] == 1, "dot variants")
	check(families["duo"] == 2, "duo variants (h/v)")
	check(families["square2"] == 1, "square2 variants")
	check(families["corner3"] == 4, "corner3 variants")
	check(families["tee4"] == 4, "tee4 variants")
	check(families["ell4"] == 8, "ell4 variants incl. mirror")
	check(families["zig4"] == 4, "zig4 variants (S and Z, both orientations)")
	check(families["rect23"] == 2, "rect23 variants")
	check(families.size() == PieceShapes.FAMILIES.size(), "all families present")


# --- board -----------------------------------------------------------------

func test_valid_and_invalid_placement() -> void:
	var b := BoardManager.new()
	var sq := shape_by_rows(["##", "##"])
	check(b.can_place(sq, Vector2i(3, 3)), "square fits on empty board")
	b.place(sq, Vector2i(3, 3))
	check(b.filled_count() == 4, "4 cells filled")
	check(not b.can_place(sq, Vector2i(4, 4)), "overlap rejected")
	check(not b.can_place(sq, Vector2i(3, 3)), "same spot rejected")
	check(b.can_place(sq, Vector2i(5, 3)), "adjacent fits")
	check(not b.can_place(null, Vector2i.ZERO), "null piece rejected")


func test_board_boundaries() -> void:
	var b := BoardManager.new()
	var line5 := shape_by_rows(["#####"])
	check(b.can_place(line5, Vector2i(3, 0)), "fits flush to right edge")
	check(not b.can_place(line5, Vector2i(4, 0)), "overflows right edge")
	check(not b.can_place(line5, Vector2i(-1, 0)), "negative x rejected")
	check(not b.can_place(line5, Vector2i(0, -1)), "negative y rejected")
	check(b.can_place(line5, Vector2i(0, 7)), "fits on bottom row")
	check(not b.can_place(line5, Vector2i(0, 8)), "below board rejected")
	var big := shape_by_rows(["###", "###", "###"])
	check(b.can_place(big, Vector2i(5, 5)), "3x3 fits bottom-right corner")
	check(not b.can_place(big, Vector2i(6, 5)), "3x3 overflow")
	check(b.get_cell(-1, 0) == BoardManager.EMPTY and b.get_cell(8, 8) == BoardManager.EMPTY, "out of range reads empty")


func test_row_clear() -> void:
	var s := GameSession.new()
	s.start(GameSession.MODE_CLASSIC, 42)
	s.board.reset()
	fill_row(s.board, 7, 7)
	s.blocks.tray = [piece("dot_0"), piece("dot_0"), piece("dot_0")]
	var r := s.try_place(0, Vector2i(7, 7))
	check(not r.is_empty(), "move accepted")
	check(r["lines"] == 1 and r["rows"] == [7] and r["cols"].is_empty(), "one row cleared")
	check(r["cleared"].size() == 8, "8 cells cleared")
	check(s.board.is_empty_board(), "board empty after clear")
	check(r["perfect"], "perfect clear detected")


func test_column_clear() -> void:
	var s := GameSession.new()
	s.start(GameSession.MODE_CLASSIC, 42)
	s.board.reset()
	fill_col(s.board, 2, 0)
	s.board.set_cell(6, 6, 3)
	var vline := shape_by_rows(["#"])
	s.blocks.tray = [vline, null, piece("dot_0")]
	var r := s.try_place(0, Vector2i(2, 0))
	check(r["lines"] == 1 and r["cols"] == [2] and r["rows"].is_empty(), "one column cleared")
	check(s.board.filled_count() == 1, "unrelated cell kept")
	check(not r["perfect"], "not a perfect clear")


func test_intersection_not_double_counted() -> void:
	var s := GameSession.new()
	s.start(GameSession.MODE_CLASSIC, 42)
	s.board.reset()
	fill_row(s.board, 4, 4)
	fill_col(s.board, 4, 4)
	s.board.set_cell(0, 0, 5)
	s.blocks.tray = [piece("dot_0"), piece("dot_0"), piece("dot_0")]
	var r := s.try_place(0, Vector2i(4, 4))
	check(r["lines"] == 2, "row and column both cleared")
	check(r["cleared"].size() == 15, "intersection counted once (15 cells, got %d)" % r["cleared"].size())
	check(s.board.filled_count() == 1, "only the corner block remains")
	check(r["line_points"] == ScoreManager.line_points(2), "2-line score")


func test_multi_line_clear() -> void:
	var s := GameSession.new()
	s.start(GameSession.MODE_CLASSIC, 42)
	s.board.reset()
	for y in [5, 6, 7]:
		fill_row(s.board, y, 0)
	fill_col(s.board, 0, -1)
	for y in [5, 6, 7]:
		s.board.set_cell(0, y, BoardManager.EMPTY)
	var tri := shape_by_rows(["#", "#", "#"])
	s.blocks.tray = [tri, piece("dot_0"), piece("dot_0")]
	var r := s.try_place(0, Vector2i(0, 5))
	check(r["lines"] == 4, "3 rows + 1 column (got %d)" % r["lines"])
	check(r["cleared"].size() == 8 * 3 + 5, "29 unique cells cleared (got %d)" % r["cleared"].size())
	check(s.board.is_empty_board(), "board emptied")


# --- scoring ---------------------------------------------------------------

func test_line_points_table() -> void:
	check(ScoreManager.line_points(0) == 0, "0 lines")
	check(ScoreManager.line_points(1) == 10, "1 line = 10")
	check(ScoreManager.line_points(2) == 30, "2 lines = 30")
	check(ScoreManager.line_points(3) == 60, "3 lines = 60")
	check(ScoreManager.line_points(4) == 100, "4 lines = 100")


func test_combo_scoring() -> void:
	var sc := ScoreManager.new()
	var a := sc.register_move(4, 1, false)
	check(a["combo"] == 1 and a["total"] == 4 + 10, "first clear x1")
	var b := sc.register_move(3, 1, false)
	check(b["combo"] == 2 and b["total"] == 3 + 20, "second clear x2")
	var c := sc.register_move(2, 2, false)
	check(c["combo"] == 3 and c["total"] == 2 + 30 * 3, "third clear x3 on 2 lines")
	check(sc.score == 14 + 23 + 92, "running total")
	check(sc.best_combo == 3, "best combo tracked")


func test_combo_grace_reset() -> void:
	var sc := ScoreManager.new()
	sc.register_move(1, 1, false)
	sc.register_move(1, 0, false)
	check(sc.combo == 1 and sc.combo_moves_left() == 2, "combo survives 1 miss")
	sc.register_move(1, 0, false)
	check(sc.combo == 1 and sc.combo_moves_left() == 1, "combo survives 2 misses")
	var r := sc.register_move(1, 1, false)
	check(r["combo"] == 2, "clear within grace extends combo")
	sc.register_move(1, 0, false)
	sc.register_move(1, 0, false)
	sc.register_move(1, 0, false)
	check(sc.combo == 0, "3 misses reset combo")


func test_perfect_clear_bonus() -> void:
	var sc := ScoreManager.new()
	var r := sc.register_move(1, 1, true)
	check(r["bonus"] == ScoreManager.PERFECT_CLEAR_BONUS, "perfect bonus")
	check(r["total"] == 1 + 10 + ScoreManager.PERFECT_CLEAR_BONUS, "perfect total")


# --- session ---------------------------------------------------------------

func test_session_place_and_reject() -> void:
	var s := GameSession.new()
	s.start(GameSession.MODE_CLASSIC, 7)
	check(s.blocks.remaining().size() == 3, "three pieces at start")
	var p := s.blocks.get_piece(0)
	check(s.try_place(0, Vector2i(9, 9)).is_empty(), "out of bounds rejected")
	check(s.blocks.get_piece(0) == p, "piece stays in tray after rejection")
	var r := s.try_place(0, Vector2i(0, 0))
	check(not r.is_empty(), "valid placement accepted")
	check(r["points"] == p.cell_count(), "points per block")
	check(s.score() == p.cell_count(), "score updated")
	check(s.blocks.get_piece(0) == null, "used piece removed")
	check(s.try_place(0, Vector2i(4, 4)).is_empty(), "empty slot rejected")
	check(s.moves == 1, "move counted once")


func test_new_set_after_three() -> void:
	var s := GameSession.new()
	s.start(GameSession.MODE_CLASSIC, 11)
	s.blocks.tray = [piece("dot_0"), piece("dot_0"), piece("dot_0")]
	check(not s.try_place(0, Vector2i(0, 0))["new_set"], "no refill after 1")
	check(not s.try_place(1, Vector2i(2, 0))["new_set"], "no refill after 2")
	var r := s.try_place(2, Vector2i(4, 0))
	check(r["new_set"], "refill after 3")
	check(s.blocks.remaining().size() == 3, "tray has 3 new pieces")
	check(s.blocks.sets_generated == 2, "two sets generated")


func test_game_over_detection() -> void:
	var s := GameSession.new()
	s.start(GameSession.MODE_CLASSIC, 5)
	s.board.reset()
	# Checkerboard leaves only isolated single holes: nothing but a dot fits.
	for y in 8:
		for x in 8:
			if (x + y) % 2 == 0:
				s.board.set_cell(x, y, 0)
	var sq := shape_by_rows(["##", "##"])
	var duo := shape_by_rows(["##"])
	s.blocks.tray = [piece("dot_0"), sq, duo]
	check(s.blocks.any_piece_fits(s.board), "dot fits")
	var r := s.try_place(0, Vector2i(1, 0))
	check(not r.is_empty() and r["game_over"], "game over once only non-fitting pieces remain")
	check(s.is_over, "session flagged over")
	check(s.try_place(1, Vector2i(0, 0)).is_empty(), "no moves after game over")


func test_full_board_no_fit() -> void:
	var b := BoardManager.new()
	for i in b.cells.size():
		b.cells[i] = 1
	for e in PieceShapes.entries():
		check(not b.can_fit_anywhere(piece(e["id"])), "%s does not fit on full board" % e["id"])
	check(b.find_full_lines()["rows"].size() == 8 and b.find_full_lines()["cols"].size() == 8, "full board = 16 lines")


func test_empty_board_everything_fits() -> void:
	var b := BoardManager.new()
	for e in PieceShapes.entries():
		check(b.can_fit_anywhere(piece(e["id"])), "%s fits on empty board" % e["id"])


func test_undo() -> void:
	var s := GameSession.new()
	s.start(GameSession.MODE_CLASSIC, 99)
	check(not s.can_undo(), "nothing to undo at start")
	var before_board := s.board.to_array()
	var before_tray := s.blocks.tray_to_data()
	var r := s.try_place(0, s.board.first_valid_origin(s.blocks.get_piece(0)))
	check(not r.is_empty(), "move made")
	var deltas := s.undo()
	check(not deltas.is_empty(), "undo returned deltas")
	check(deltas["blocks"] == r["blocks"], "undo reports block delta")
	check(s.board.to_array() == before_board, "board restored")
	check(s.blocks.tray_to_data() == before_tray, "tray restored")
	check(s.score() == 0 and s.moves == 0, "score and moves restored")
	check(s.undos_left == GameSession.CLASSIC_UNDOS - 1, "undo consumed")
	# Undo across a refill restores the old tray and the rng.
	s.blocks.tray = [piece("dot_0"), piece("dot_0"), piece("dot_0")]
	s.try_place(0, Vector2i(0, 0))
	s.try_place(1, Vector2i(1, 0))
	var r3 := s.try_place(2, Vector2i(2, 0))
	var next_set := s.blocks.tray_to_data()
	check(r3["new_set"], "refill happened")
	s.undo()
	check(s.blocks.remaining().size() == 1, "tray back to one piece")
	s.try_place(2, Vector2i(2, 0))
	check(s.blocks.tray_to_data() == next_set, "same refill after undo (rng restored)")
	s.undo()
	check(s.undos_left == 0 and not s.can_undo(), "undo limit reached")


func test_session_serialization_roundtrip() -> void:
	var s := GameSession.new()
	s.start(GameSession.MODE_CLASSIC)
	for i in 5:
		for slot in 3:
			var p := s.blocks.get_piece(slot)
			if p != null and s.board.can_fit_anywhere(p):
				s.try_place(slot, s.board.first_valid_origin(p))
				break
	var json := JSON.stringify(s.to_dict())
	var d: Dictionary = JSON.parse_string(json)
	var s2 := GameSession.from_dict(d)
	check(s2 != null, "restored")
	check(s2.board.to_array() == s.board.to_array(), "board equal")
	check(s2.blocks.tray_to_data() == s.blocks.tray_to_data(), "tray equal")
	check(s2.score() == s.score() and s2.scoring.combo == s.scoring.combo, "score/combo equal")
	check(s2.undos_left == s.undos_left and s2.moves == s.moves, "counters equal")
	check(s2.blocks.rng.state == s.blocks.rng.state, "rng state preserved exactly (int64)")
	check(s2.can_undo() == s.can_undo(), "history restored")
	s.blocks.generate_set(s.board, 0)
	s2.blocks.generate_set(s2.board, 0)
	check(s2.blocks.tray_to_data() == s.blocks.tray_to_data(), "future pieces identical after reload")


func test_daily_determinism() -> void:
	var date := "2026-11-27"
	var a := GameSession.new()
	a.start(GameSession.MODE_DAILY, DateUtils.seed_for(date), date)
	var b := GameSession.new()
	b.start(GameSession.MODE_DAILY, DateUtils.seed_for(date), date)
	check(a.board.to_array() == b.board.to_array(), "same obstacles")
	check(a.blocks.tray_to_data() == b.blocks.tray_to_data(), "same first tray")
	check(not a.board.is_empty_board(), "daily has obstacles")
	check(a.undos_left == GameSession.DAILY_UNDOS, "daily undo count")
	var c := GameSession.new()
	c.start(GameSession.MODE_DAILY, DateUtils.seed_for("2026-11-28"), "2026-11-28")
	check(c.board.to_array() != a.board.to_array() or c.blocks.tray_to_data() != a.blocks.tray_to_data(), "different day differs")


func test_daily_obstacles_no_full_lines() -> void:
	for day in 60:
		var date := Time.get_date_string_from_unix_time(1767225600 + day * 86400)
		var s := GameSession.new()
		s.start(GameSession.MODE_DAILY, DateUtils.seed_for(date), date)
		var lines := s.board.find_full_lines()
		check(lines["rows"].is_empty() and lines["cols"].is_empty(), "%s starts without full lines" % date)
		check(not s.is_over, "%s is playable" % date)


# --- persistence -----------------------------------------------------------

func test_save_store_roundtrip_and_merge() -> void:
	var store := SaveStore.new("user://test_save_store.json")
	store.delete()
	var defaults := {"a": 1, "nested": {"x": 2, "y": true}, "list": [1, 2]}
	var loaded := store.load_data(defaults)
	check(loaded == defaults, "missing file -> defaults")
	loaded["a"] = 42
	loaded["nested"]["x"] = 7
	loaded["extra"] = "kept"
	check(store.save_data(loaded), "saved")
	var defaults2 := {"a": 1, "nested": {"x": 2, "y": true, "z": "new"}, "list": [], "added": 5}
	var again := store.load_data(defaults2)
	check(typeof(again["a"]) == TYPE_INT and again["a"] == 42, "int survives JSON as int")
	check(again["nested"]["x"] == 7 and again["nested"]["z"] == "new", "nested merge keeps old and adds new keys")
	check(again["added"] == 5, "new default key added")
	check(again["extra"] == "kept", "unknown key kept")
	check(not FileAccess.file_exists("user://test_save_store.json.tmp"), "temp file cleaned up")
	store.delete()


func test_save_store_corrupt_file() -> void:
	var store := SaveStore.new("user://test_corrupt.json")
	var f := FileAccess.open("user://test_corrupt.json", FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	var d := store.load_data({"ok": 1})
	check(d == {"ok": 1}, "corrupt file falls back to defaults")
	store.delete()


func test_game_manager_stats_and_best() -> void:
	var sm: Node = root.get_node("SaveManager")
	var gm: Node = root.get_node("GameManager")
	sm.reset_statistics()
	var s: GameSession = gm.new_session(GameSession.MODE_CLASSIC)
	s.board.reset()
	fill_row(s.board, 0, 0)
	s.blocks.tray = [piece("dot_0"), piece("dot_0"), piece("dot_0")]
	var r := s.try_place(0, Vector2i(0, 0))
	gm.record_move(s, r)
	check(sm.stat("games_played") == 1, "game counted as played")
	check(sm.stat("blocks_placed") == 1 and sm.stat("lines_cleared") == 1, "move stats")
	check(sm.best_score() == s.score(), "best score updated live")
	var r2 := s.try_place(1, Vector2i(3, 3))
	gm.record_move(s, r2)
	check(sm.stat("games_played") == 1, "played counted once")
	var deltas := s.undo()
	gm.record_undo(s, deltas)
	check(sm.stat("blocks_placed") == 1, "undo rolls back block stat")
	# Best score persists through a save/load cycle.
	var best: int = sm.best_score()
	sm.save()
	var reloaded: Dictionary = sm.store.load_data(sm.defaults())
	check(int(reloaded["best_score"]) == best, "best score persisted to disk")
	s.is_over = true
	gm.finalize(s)
	check(sm.stat("games_completed") == 1, "completed counted")
	gm.finalize(s)
	check(sm.stat("games_completed") == 1, "finalize is idempotent")
	check(sm.saved_game(GameSession.MODE_CLASSIC).is_empty(), "slot cleared after finish")


func test_game_manager_resume() -> void:
	var sm: Node = root.get_node("SaveManager")
	var gm: Node = root.get_node("GameManager")
	var s: GameSession = gm.new_session(GameSession.MODE_CLASSIC)
	var r := s.try_place(0, s.board.first_valid_origin(s.blocks.get_piece(0)))
	gm.record_move(s, r)
	check(gm.has_saved_game(GameSession.MODE_CLASSIC), "saved after move")
	# Simulate app restart: reload from disk.
	sm.data = sm.store.load_data(sm.defaults())
	var s2: GameSession = gm.resume_session(GameSession.MODE_CLASSIC)
	check(s2 != null, "resumed")
	check(s2.board.to_array() == s.board.to_array() and s2.score() == s.score(), "resumed state matches")
	gm.abandon(s2)
	check(not gm.has_saved_game(GameSession.MODE_CLASSIC), "abandon clears slot")


func test_daily_streak() -> void:
	check(DateUtils.previous_day("2026-03-01") == "2026-02-28", "previous day across month")
	check(DateUtils.previous_day("2026-01-01") == "2025-12-31", "previous day across year")
	check(DateUtils.pretty("2026-11-27") == "Nov 27", "pretty date")
	var sm: Node = root.get_node("SaveManager")
	var gm: Node = root.get_node("GameManager")
	sm.reset_statistics()
	for date: String in ["2026-11-25", "2026-11-26", "2026-11-27"]:
		var s := GameSession.new()
		s.start(GameSession.MODE_DAILY, DateUtils.seed_for(date), date)
		s.moves = 3
		s.scoring.score = 100
		s.is_over = true
		gm.finalize(s)
	check(int(sm.data["daily"]["streak"]) == 3, "3-day streak")
	check(sm.stat("daily_best_streak") == 3, "best streak stat")
	check(sm.daily_best("2026-11-26") == 100, "daily best stored")
	var gap := GameSession.new()
	gap.start(GameSession.MODE_DAILY, 1, "2026-11-30")
	gap.moves = 1
	gap.is_over = true
	gm.finalize(gap)
	check(int(sm.data["daily"]["streak"]) == 1, "streak resets after a gap")


func test_achievements_and_unlocks() -> void:
	var sm: Node = root.get_node("SaveManager")
	var gm: Node = root.get_node("GameManager")
	var got: Array = []
	var cb := func(id: String) -> void: got.append(id)
	gm.achievement_unlocked.connect(cb)
	sm.data["achievements"] = {}
	sm.data["stats"]["lines_cleared"] = 150
	sm.data["stats"]["best_combo"] = 4
	gm.check_progress()
	check("first_clear" in got and "line_100" in got, "line achievements granted")
	check("combo_3" in got and not "combo_6" in got, "combo achievements by goal")
	check(root.get_node("ThemeManager").is_unlocked("themes", "ember"), "ember unlocked at 150 lines")
	check(root.get_node("ThemeManager").is_unlocked("block_styles", "glass"), "glass unlocked at x4 combo")
	got.clear()
	gm.check_progress()
	check(got.is_empty(), "achievements granted once")
	gm.achievement_unlocked.disconnect(cb)


# --- simulation ------------------------------------------------------------

## Plays many random games and checks invariants after every move.
func test_random_play_invariants() -> void:
	var games := 120
	var total_moves := 0
	var ended := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for g in games:
		var s := GameSession.new()
		s.start(GameSession.MODE_CLASSIC if g % 3 else GameSession.MODE_DAILY, 1000 + g, "2026-01-%02d" % (g % 28 + 1))
		var last_score := 0
		for m in 3000:
			if s.is_over:
				break
			var options: Array = []
			for slot in 3:
				var p := s.blocks.get_piece(slot)
				if p == null:
					continue
				for y in 8:
					for x in 8:
						if s.board.can_place(p, Vector2i(x, y)):
							options.append([slot, Vector2i(x, y)])
			if options.is_empty():
				check(false, "no options but not over (game %d)" % g)
				break
			var pick: Array = options[rng.randi_range(0, options.size() - 1)]
			var r := s.try_place(pick[0], pick[1])
			if r.is_empty():
				check(false, "listed option rejected")
				break
			total_moves += 1
			var lines := s.board.find_full_lines()
			if not (lines["rows"].is_empty() and lines["cols"].is_empty()):
				check(false, "full line left on board")
			if s.score() < last_score:
				check(false, "score decreased")
			last_score = s.score()
			var brute := false
			for p in s.blocks.remaining():
				if s.board.can_fit_anywhere(p):
					brute = true
			if brute == s.is_over:
				check(false, "game-over flag disagrees with brute force")
			if s.blocks.remaining().is_empty():
				check(false, "tray empty after a move")
		if s.is_over:
			ended += 1
	check(ended > games * 0.9, "random play reaches game over (%d/%d)" % [ended, games])
	print("  simulated %d games, %d moves, %d reached game over" % [games, total_moves, ended])


# --- assisted clears -------------------------------------------------------

func test_best_clearing_move() -> void:
	var bm := BlockManager.new()
	bm.setup(3)
	var b := BoardManager.new()
	check(bm.best_clearing_move(b).is_empty(), "no assist on empty board")
	fill_row(b, 7)
	b.set_cell(6, 7, BoardManager.EMPTY)
	b.set_cell(7, 7, BoardManager.EMPTY)
	var m := bm.best_clearing_move(b)
	check(m.get("lines", 0) == 1, "finds the single-line finisher")
	var p := piece(m["id"])
	check(b.can_place(p, m["origin"]), "assist move is placeable")
	var sim := b.duplicate_board()
	sim.place(p, m["origin"])
	check(sim.full_rows() == [7], "assist move completes row 7")
	# Two rows missing the same column: a vertical piece clears both.
	var b2 := BoardManager.new()
	fill_row(b2, 6, 0)
	fill_row(b2, 7, 0)
	var m2 := bm.best_clearing_move(b2)
	check(m2.get("lines", 0) == 2, "prefers the double clear (got %s)" % m2.get("lines", 0))
	# Row + column through one hole: a dot clears both.
	var b3 := BoardManager.new()
	fill_row(b3, 3, 5)
	fill_col(b3, 5, 3)
	var m3 := bm.best_clearing_move(b3)
	check(m3.get("lines", 0) == 2 and m3.get("cells", 0) == 15, "row+column cross clear, 15 cells")


## Feeds the generator a board with near-complete lines many times and checks
## how often it assists, that the cooldown holds, and that assists really clear.
func test_assist_frequency_and_cooldown() -> void:
	var b := BoardManager.new()
	for y in [4, 5, 6, 7]:
		fill_row(b, y, y)
	var bm := BlockManager.new()
	bm.setup(77)
	bm.generate_set(b, 0)
	var assists := 0
	var chained := 0
	var last_at := -100
	var min_gap := 100
	var sets := 2000
	for i in sets:
		bm.generate_set(b, 500)
		if bm.last_assist.is_empty():
			continue
		assists += 1
		if bm.last_assist["chained"]:
			chained += 1
		min_gap = mini(min_gap, i - last_at)
		last_at = i
		var p: Piece = bm.tray[bm.last_assist["slot"]]
		var o: Vector2i = bm.last_assist["origin"]
		check(b.can_place(p, o), "assisted piece fits at its origin")
		check(b.lines_if_placed(p, o)["rows"].size() + b.lines_if_placed(p, o)["cols"].size() >= 1, "assisted piece clears a line")
	var rate := float(assists) / sets
	print("  assist rate %.1f%% of sets (%d/%d), %d chained, min gap %d sets" % [rate * 100.0, assists, sets, chained, min_gap])
	check(min_gap > BlockManager.ASSIST_COOLDOWN, "cooldown respected (min gap %d)" % min_gap)
	check(rate > 0.35 and rate < 0.75, "assists are frequent but not every set (%.2f)" % rate)
	check(chained > 0 and chained < assists, "some assists set up a combo")
	var off := BlockManager.new()
	off.setup(77)
	off.assist_enabled = false
	for i in 50:
		off.generate_set(b, 500)
		check(off.last_assist.is_empty(), "disabled assist never fires")


func test_assist_state_persistence() -> void:
	var s := GameSession.new()
	s.start(GameSession.MODE_CLASSIC, 555)
	s.blocks.sets_since_assist = 4
	s.blocks.assists_given = 2
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var s2 := GameSession.from_dict(d)
	check(s2.blocks.sets_since_assist == 4 and s2.blocks.assists_given == 2, "assist state saved and loaded")
	# Undo restores the assist counters, so the refill after undo is identical.
	s.blocks.tray = [piece("dot_0"), piece("dot_0"), piece("dot_0")]
	s.try_place(0, Vector2i(0, 0))
	s.try_place(1, Vector2i(1, 0))
	var before := s.blocks.assist_state()
	s.try_place(2, Vector2i(2, 0))
	var refill := s.blocks.tray_to_data()
	s.undo()
	check(s.blocks.assist_state() == before, "undo restores assist counters")
	s.try_place(2, Vector2i(2, 0))
	check(s.blocks.tray_to_data() == refill, "same refill after undo")


## Greedy bot (prefers moves that clear lines) with the assist on and off.
func test_assist_score_impact() -> void:
	var results := {}
	for enabled in [false, true]:
		var total_score := 0
		var total_lines := 0
		var total_moves := 0
		var assisted_sets := 0
		var total_perfect := 0
		var games := 100
		for g in games:
			var s := GameSession.new()
			s.blocks.assist_enabled = enabled
			s.start(GameSession.MODE_CLASSIC, 9000 + g)
			s.blocks.assist_enabled = enabled
			for m in 400:
				if s.is_over:
					break
				var mv := _greedy_move(s)
				if mv.is_empty():
					break
				var r := s.try_place(mv[0], mv[1])
				if r.get("assisted", false):
					assisted_sets += 1
			total_score += s.score()
			total_perfect += s.perfect_clears
			total_lines += s.lines_cleared
			total_moves += s.moves
		results[enabled] = {"score": total_score / float(games), "lines": total_lines / float(games), "moves": total_moves / float(games), "assisted": assisted_sets, "perfect": total_perfect / float(games)}
	var off: Dictionary = results[false]
	var on: Dictionary = results[true]
	print("  greedy bot, 100 games each:")
	print("    all help off: avg score %.0f, lines %.1f, moves %.1f, board clears %.2f/game" % [off["score"], off["lines"], off["moves"], off["perfect"]])
	print("    help on:      avg score %.0f, lines %.1f, moves %.1f, board clears %.2f/game, assisted sets %d" % [on["score"], on["lines"], on["moves"], on["perfect"], on["assisted"]])
	check(on["assisted"] > 0, "assists happen in real games")

	check(on["lines"] > off["lines"], "assist increases lines cleared")
	check(on["score"] > off["score"], "assist increases average score")
	check(on["perfect"] > off["perfect"] * 2.0, "board clears are much more common with help")


## Follows a dealt board-clear plan when one is pending (a player who spots
## it), otherwise picks the move that clears the most lines.
func _greedy_move(s: GameSession) -> Array:
	var plan: Array = s.blocks.last_assist.get("plan", [])
	var plan_slots: Array = s.blocks.last_assist.get("plan_slots", [])
	for k in plan.size():
		var slot: int = plan_slots[k]
		var p := s.blocks.get_piece(slot)
		if p != null and p.shape_id == plan[k]["id"] and s.board.can_place(p, plan[k]["origin"]):
			return [slot, plan[k]["origin"]]
	var best: Array = []
	var best_lines := -1
	for slot in 3:
		var p := s.blocks.get_piece(slot)
		if p == null:
			continue
		for y in 8:
			for x in 8:
				var o := Vector2i(x, y)
				if not s.board.can_place(p, o):
					continue
				var l := s.board.lines_if_placed(p, o)
				var n: int = l["rows"].size() + l["cols"].size()
				if n > best_lines:
					best_lines = n
					best = [slot, o]
	return best


func test_assist_prefers_perfect_clear() -> void:
	var bm := BlockManager.new()
	bm.setup(8)
	var b := BoardManager.new()
	# Row 7 missing two cells; a stray block elsewhere would survive a plain clear.
	fill_row(b, 7, 3)
	b.set_cell(4, 7, BoardManager.EMPTY)
	var m := bm.best_clearing_move(b)
	check(m.get("perfect", false), "finisher on an otherwise empty board is a perfect clear")
	b.set_cell(0, 0, 4)
	var m2 := bm.best_clearing_move(b)
	check(m2.get("lines", 0) == 1 and not m2.get("perfect", true), "no perfect clear when a stray block remains")


func test_palette_changes_on_perfect_clear() -> void:
	var s := GameSession.new()
	s.start(GameSession.MODE_CLASSIC, 42)
	s.board.reset()
	fill_row(s.board, 7, 7)
	s.blocks.tray = [piece("dot_0"), piece("dot_0"), piece("dot_0")]
	check(s.palette_index == 0, "starts on theme palette")
	var r := s.try_place(0, Vector2i(7, 7))
	check(r["palette_changed"] and s.palette_index == 1, "perfect clear advances palette")
	var r2 := s.try_place(1, Vector2i(0, 0))
	check(not r2["palette_changed"] and s.palette_index == 1, "normal move keeps palette")
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	check(GameSession.from_dict(d).palette_index == 1, "palette saved with the game")
	s.undo()
	s.undo()
	check(s.palette_index == 0, "undo of the perfect clear restores the palette")
	var tm: Node = root.get_node("ThemeManager")
	var base: Color = tm.block_color(0)
	tm.set_palette_variant(1)
	check(tm.block_color(0) != base, "palette variant changes block colours")
	check(tm.palette_name(1) == "Sunset", "palette name")
	tm.set_palette_variant(0)
	check(tm.block_color(0) == base, "variant 0 restores theme colours")


func test_clear_plan_finder() -> void:
	var bm := BlockManager.new()
	bm.setup(21)
	# Row 7 has 5 blocks: a 3-long piece finishes it and empties the board.
	var b := BoardManager.new()
	for x in 5:
		b.set_cell(x, 7, 1)
	var plan := bm.find_clear_plan(b)
	check(not plan.is_empty(), "plan found for a single partial row")
	check(_plan_empties(b, plan), "single-row plan empties the board")
	# Scattered blocks in two rows need up to three pieces.
	var b2 := BoardManager.new()
	for x in [0, 2, 5, 7]:
		b2.set_cell(x, 3, 2)
	for x in [1, 4, 6]:
		b2.set_cell(x, 4, 3)
	var plan2 := bm.find_clear_plan(b2)
	if not plan2.is_empty():
		check(_plan_empties(b2, plan2), "two-row plan empties the board")
		check(plan2.size() <= 3, "plan uses at most 3 pieces")
	# A row plus a column through one cell.
	var b3 := BoardManager.new()
	for x in [0, 1, 2]:
		b3.set_cell(x, 2, 4)
	for y in [5, 6, 7]:
		b3.set_cell(6, y, 4)
	var plan3 := bm.find_clear_plan(b3)
	if not plan3.is_empty():
		check(_plan_empties(b3, plan3), "cross plan empties the board")
	# Blocks spread over many rows and columns: no plan.
	var b4 := BoardManager.new()
	for i in 6:
		b4.set_cell(i, i, 1)
	check(bm.find_clear_plan(b4).is_empty(), "no plan when blocks are scattered")
	# Random sparse boards: every plan found must really work, and be fast.
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var found := 0
	var t0 := Time.get_ticks_usec()
	for i in 300:
		var rb := BoardManager.new()
		for k in rng.randi_range(2, 14):
			if rng.randf() < 0.5:
				rb.set_cell(rng.randi_range(0, 7), rng.randi_range(5, 7), 1)
			else:
				rb.set_cell(rng.randi_range(0, 2), rng.randi_range(0, 7), 1)
		var pl := bm.find_clear_plan(rb)
		if not pl.is_empty():
			found += 1
			if not _plan_empties(rb, pl):
				check(false, "random plan %d does not empty the board" % i)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("  plan finder: %d/300 random sparse boards solvable, %.2f ms per board" % [found, ms / 300.0])
	check(found > 20, "plans are found on clustered sparse boards")
	check(ms / 300.0 < 25.0, "plan search is fast enough for a phone")


func _plan_empties(board: BoardManager, plan: Array) -> bool:
	var sim := board.duplicate_board()
	for step: Dictionary in plan:
		var p := piece(step["id"])
		if not sim.can_place(p, step["origin"]):
			return false
		sim.place(p, step["origin"])
		var lines := sim.find_full_lines()
		var lr: Array[int] = lines["rows"]
		var lc: Array[int] = lines["cols"]
		sim.clear_cells(sim.cells_in_lines(lr, lc))
	return sim.is_empty_board()


## The dealer puts a board-clear plan into the tray most of the time, and the
## tray pieces match the plan's shapes in the recorded slots.
func test_clear_plan_dealt() -> void:
	var dealt := 0
	var runs := 200
	for i in runs:
		var bm := BlockManager.new()
		bm.setup(500 + i)
		var b := BoardManager.new()
		for x in 5:
			b.set_cell(x, 7, 1)
		bm.generate_set(b, 0)  # first set never assists
		bm.generate_set(b, 100)
		var plan: Array = bm.last_assist.get("plan", [])
		if plan.is_empty():
			continue
		dealt += 1
		var slots: Array = bm.last_assist["plan_slots"]
		for k in plan.size():
			var p: Piece = bm.tray[slots[k]]
			check(p.shape_id == plan[k]["id"], "plan piece %d is in its slot" % k)
		check(_plan_empties(b, plan), "dealt plan empties the board")
	var rate := float(dealt) / runs
	print("  board-clear plan dealt in %d/%d chances" % [dealt, runs])
	check(rate > 0.6 and rate < 0.9, "plan dealt most of the time, not always (%.2f)" % rate)
