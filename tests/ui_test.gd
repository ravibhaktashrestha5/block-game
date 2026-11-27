extends Node
## End-to-end UI test. Boots the real main scene, navigates every screen and
## plays the game through simulated touch events (press, drag, release).
##
## Headless:  godot --headless --path . res://tests/ui_test.tscn
## With screenshots (needs a window):
##            godot --path . res://tests/ui_test.tscn -- --shots
## Screenshots are written to tests/screenshots/.

var _passed := 0
var _failed := 0
var _shots := false
var _ui: Node
var _sm: Node


func _ready() -> void:
	_shots = "--shots" in OS.get_cmdline_user_args()
	_run.call_deferred()


func check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("  FAIL: " + msg)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func shot(file_name: String) -> void:
	if not _shots:
		return
	await frames(3)
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/screenshots"))
	img.save_png("res://tests/screenshots/%s.png" % file_name)


func touch(index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	get_tree().root.push_input(e, true)


func drag(index: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	get_tree().root.push_input(e, true)


func screen() -> Control:
	return _ui.current


func _run() -> void:
	await get_tree().process_frame
	_sm = get_tree().root.get_node("SaveManager")
	_ui = get_tree().root.get_node("UIManager")
	_sm.store = SaveStore.new("user://test_ui_save.json")
	_sm.store.delete()
	_sm.data = SaveStore.new("user://none.json").load_data(_sm.defaults())

	var main: Control = load("res://scenes/main/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(5)
	check(_ui.current_name == "splash", "splash shown first")
	await shot("01_splash")
	await wait(2.3)
	check(_ui.current_name == "menu", "splash continues to menu")
	await shot("02_menu")

	for s: String in ["stats", "achievements", "settings"]:
		_ui.goto(s)
		await wait(0.6)
		check(_ui.current_name == s, "%s screen opens" % s)
		await shot("03_%s" % s)
		_ui.handle_back()
		await wait(0.6)
		check(_ui.current_name == "menu", "back from %s returns to menu" % s)

	_ui.goto("game", {"mode": "classic"})
	await wait(0.8)
	check(_ui.current_name == "game", "game screen opens")
	var game := screen()
	await shot("04_game_start")
	var session: GameSession = game.session
	var board_view: BoardView = game.board_view

	# 1. Drag a piece onto a known valid spot.
	var slot_index := 0
	var piece := session.blocks.get_piece(slot_index)
	var origin := session.board.first_valid_origin(piece)
	var finger := _finger_for(game, piece, origin)
	var start: Vector2 = game.slots[slot_index].piece_center_global()
	touch(0, start, true)
	await frames(2)
	for i in 6:
		drag(0, start.lerp(finger, (i + 1) / 6.0))
		await frames(1)
	await frames(4)
	check(game._hover_valid, "hover over valid cell shows preview")
	await shot("05_drag_preview")
	touch(0, finger, false)
	await frames(2)
	check(session.moves == 1, "touch drag placed the piece")
	for c in piece.cells:
		check(session.board.is_occupied(origin.x + c.x, origin.y + c.y), "cell %s filled" % (origin + c))
	check(game.slots[slot_index].piece == null, "used piece removed from tray")
	await wait(0.5)

	# 2. Drop outside the board: rejected, piece returns.
	var other := 1 if session.blocks.get_piece(1) != null else 2
	var p2 := session.blocks.get_piece(other)
	var s2: Vector2 = game.slots[other].piece_center_global()
	var moves_before := session.moves
	touch(0, s2, true)
	await frames(2)
	drag(0, Vector2(s2.x, 30))
	await frames(4)
	touch(0, Vector2(s2.x, 30), false)
	await wait(0.6)
	check(session.moves == moves_before, "drop off-board rejected")
	check(session.blocks.get_piece(other) == p2, "rejected piece stays in tray")
	check(not game.slots[other].hidden_piece, "rejected piece visible again in tray")

	# 3. Drop onto an occupied cell: rejected.
	var occupied := origin
	var bad_finger := _finger_for(game, p2, occupied)
	touch(0, s2, true)
	await frames(2)
	drag(0, bad_finger)
	await frames(4)
	var rejected: bool = not session.board.can_place(p2, occupied) and not game._hover_valid or game._hover_origin != occupied
	touch(0, bad_finger, false)
	await wait(0.6)
	check(rejected, "occupied target not accepted as-is")

	# 4. Line clear through the UI: set up a nearly full row and drop a dot.
	session.board.reset()
	for x in 7:
		session.board.set_cell(x, 7, 2)
	session.blocks.tray = [Piece.create("dot_0", PieceShapes.get_shape("dot_0"), 1), session.blocks.get_piece(1), session.blocks.get_piece(2)]
	game._refresh_tray(false)
	board_view.queue_redraw()
	await frames(2)
	var score_before := session.score()
	var dot := session.blocks.get_piece(0)
	var f2 := _finger_for(game, dot, Vector2i(7, 7))
	var s0: Vector2 = game.slots[0].piece_center_global()
	touch(0, s0, true)
	await frames(2)
	drag(0, f2)
	await frames(3)
	touch(0, f2, false)
	await frames(6)
	await shot("06_line_clear")
	check(session.board.is_empty_board(), "row cleared via UI")
	check(session.score() > score_before + 10, "score increased by line points")
	check(game.particles.count() > 0, "particles emitted on clear")
	await wait(1.0)
	check(game.score_label.text == UIKit.fmt(session.score()), "score label animates to final value")
	var tm: Node = get_tree().root.get_node("ThemeManager")
	check(tm.palette_variant() == 1, "perfect clear switched block colours")
	await shot("06b_new_colors")
	check(_sm.best_score() == session.score(), "best score updated")

	# 5. Undo through the button.
	var before_undo := session.moves
	game.undo_button.emit_signal("pressed")
	await frames(3)
	check(session.moves == before_undo - 1, "undo button reverts a move")
	check(tm.palette_variant() == 0, "undoing the perfect clear restores colours")

	# 5b. Switching apps mid-drag: the release is lost, the game must recover.
	game.auto_pause_on_background = true
	var live := -1
	for i in 3:
		if session.blocks.get_piece(i) != null:
			live = i
			break
	var sp: Vector2 = game.slots[live].piece_center_global()
	touch(0, sp, true)
	await frames(2)
	drag(0, sp + Vector2(0, -120))
	await frames(2)
	check(game._drag_slot == live, "drag in progress before switching apps")
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(2)
	check(game._drag_slot == -1, "drag dropped when the app goes to the background")
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await wait(0.5)
	var hidden := 0
	for sl: TraySlot in game.slots:
		if sl.hidden_piece:
			hidden += 1
	check(hidden == 0, "every tray piece visible after returning")
	check(not game.drag_layer.is_active(), "no floating piece left after returning")
	check(game._modal != null and game._modal.kind == "pause", "pause shown after returning")
	check(game._modal != null and is_equal_approx(game._modal.modulate.a, 1.0), "pause dialog fully visible")
	await shot("07a_after_app_switch")
	_ui.handle_back()
	await wait(0.4)
	check(game._modal == null and not game._input_locked, "game playable after resuming")
	# A release that never arrives, then a new press with the same finger.
	var moves_now := session.moves
	touch(0, game.slots[live].piece_center_global(), true)
	await frames(2)
	drag(0, game.slots[live].piece_center_global() + Vector2(0, -80))
	await frames(2)
	var target := -1
	for i in 3:
		if session.blocks.get_piece(i) != null:
			target = i
	var tp := session.blocks.get_piece(target)
	var to := session.board.first_valid_origin(tp)
	var tf := _finger_for(game, tp, to)
	var ts: Vector2 = game.slots[target].piece_center_global()
	touch(0, ts, true)
	await frames(2)
	check(game._drag_slot == target, "new press replaces a stale drag")
	drag(0, tf)
	await frames(3)
	touch(0, tf, false)
	await frames(3)
	check(session.moves == moves_now + 1, "piece placed after a lost release")
	hidden = 0
	for sl: TraySlot in game.slots:
		if sl.hidden_piece and sl.piece != null:
			hidden += 1
	check(hidden == 0, "no tray piece stuck hidden after a lost release")
	game.auto_pause_on_background = false
	await wait(0.5)

	# 6. Pause via back button, then resume.
	_ui.handle_back()
	await wait(0.4)
	check(game._modal != null and game._modal.kind == "pause", "back opens pause")
	await shot("07_pause")
	_ui.handle_back()
	await wait(0.4)
	check(game._modal == null, "back closes pause")

	# 7. Force a game over and check the overlay.
	session.board.reset()
	for y in 8:
		for x in 8:
			if (x + y) % 2 == 0:
				session.board.set_cell(x, y, (x + y) % 7)
	var sq := Piece.create("square2_0", PieceShapes.get_shape("square2_0"), 3)
	session.blocks.tray = [Piece.create("dot_0", PieceShapes.get_shape("dot_0"), 0), sq, null]
	game._refresh_tray(false)
	board_view.queue_redraw()
	await frames(2)
	var f3 := _finger_for(game, session.blocks.get_piece(0), Vector2i(1, 0))
	var s3: Vector2 = game.slots[0].piece_center_global()
	touch(0, s3, true)
	await frames(2)
	drag(0, f3)
	await frames(3)
	touch(0, f3, false)
	await wait(1.6)
	check(session.is_over, "game over detected")
	check(game._modal != null and game._modal.kind == "gameover", "game over overlay shown")
	await shot("08_game_over")
	var completed_before: int = _sm.stat("games_completed")
	game._play_again()
	await wait(0.6)
	check(game.session != session and not game.session.is_over, "restart starts a fresh game")
	check(game.session.score() == 0 and game.session.board.is_empty_board(), "fresh board and score")
	check(_sm.stat("games_completed") == completed_before + 1, "finished game counted")

	# 8. Themes and block styles render.
	for id: String in ["aurora", "ember", "nebula"]:
		_sm.add_unlock("themes", id)
	for id: String in ["glass", "neon"]:
		_sm.add_unlock("block_styles", id)
	var gs: GameSession = game.session
	gs.board.reset()
	for i in 20:
		gs.board.set_cell(i % 8, 3 + (i >> 3), i % 7)
	board_view.queue_redraw()
	var combos := [["aurora", "glass"], ["ember", "neon"], ["nebula", "flat"], ["midnight", "gem"]]
	for c: Array in combos:
		check(tm.set_theme(c[0]), "theme %s applied" % c[0])
		check(tm.set_block_style(c[1]), "style %s applied" % c[1])
		await frames(3)
		await shot("09_theme_%s_%s" % [c[0], c[1]])

	# 9. Daily mode.
	_ui.goto("game", {"mode": "daily"})
	await wait(0.8)
	var daily := screen()
	check(daily.session.mode == "daily", "daily mode starts")
	check(not daily.session.board.is_empty_board(), "daily has starting blocks")
	await shot("10_daily")

	# 10. Different aspect ratios (window only).
	if _shots:
		_ui.goto("game", {"mode": "classic", "resume": true})
		await wait(0.8)
		for sz: Vector2i in [Vector2i(360, 800), Vector2i(432, 960), Vector2i(480, 854), Vector2i(600, 800)]:
			DisplayServer.window_set_size(sz)
			await wait(0.4)
			var g := screen()
			var br: Rect2 = g.board_view.global_board_rect()
			var vis := get_tree().root.get_visible_rect()
			check(vis.encloses(br), "board fully visible at %s" % sz)
			var tray_bottom: float = g.slots[0].get_global_rect().end.y
			check(tray_bottom <= vis.size.y, "tray visible at %s" % sz)
			await shot("11_size_%dx%d" % [sz.x, sz.y])

	_ui.goto("menu")
	await wait(0.6)
	check(_ui.current_name == "menu", "back to menu")
	await shot("12_menu_after")
	_sm.store.delete()
	print("\nUI test: %d checks passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


## Finger position that makes the dragged piece's top-left land on origin.
func _finger_for(game: Control, p: Piece, origin: Vector2i) -> Vector2:
	var bv: BoardView = game.board_view
	var pitch := bv.pitch
	var tl := bv.global_position + bv.board_rect.position + Vector2(origin) * pitch
	var px := Vector2(p.width, p.height) * pitch
	var center := tl + px * 0.5
	return center + Vector2(0, px.y * 0.5 + pitch * game.LIFT_CELLS)
