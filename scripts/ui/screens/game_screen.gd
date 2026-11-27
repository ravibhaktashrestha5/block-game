extends Control
## Gameplay screen. Builds the layout (header, score, board, tray, controls),
## owns drag-and-drop, and turns GameSession results into animation, sound,
## haptics and overlays.

## How far above the finger the dragged piece floats, in board cells.
const LIFT_CELLS := 1.5
const PRAISE := ["", "", "Nice!", "Great!", "Excellent!", "Incredible!", "Unreal!"]

var session: GameSession
var _mode := GameSession.MODE_CLASSIC
var _resume := false

var board_view: BoardView
var slots: Array[TraySlot] = []
var drag_layer: DragLayer
var particles: ParticleLayer
var fx_layer: Control
var score_label: Label
var best_label: Label
var combo_pill: PanelContainer
var undo_button: Button
var _modal: Modal = null

var _shown_score := 0.0
var _score_tween: Tween

var _drag_slot := -1
var _drag_index := -1
var _hover_origin := Vector2i(-99, -99)
var _hover_valid := false
var _hover_on_board := false
var _input_locked := false
var _backgrounded := false
## Show the pause dialog when returning from another app (phones only).
var auto_pause_on_background := OS.has_feature("mobile")


func setup(params: Dictionary) -> void:
	_mode = params.get("mode", GameSession.MODE_CLASSIC)
	_resume = params.get("resume", false)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _resume:
		session = GameManager.resume_session(_mode)
	if session == null:
		session = GameManager.new_session(_mode)
	ThemeManager.set_palette_variant(session.palette_index)
	_build()
	_shown_score = session.score()
	_set_score_text(session.score())
	_update_labels()
	await get_tree().process_frame
	_refresh_tray(true)


func _build() -> void:
	var col := UIKit.screen_column(self, 16.0, 10.0, 14.0, 8)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	col.add_child(header)
	var logo := LogoView.new()
	logo.show_empty = false
	logo.custom_minimum_size = Vector2(26, 26)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(logo)
	var title_text := "BLOCK GAME"
	if session.mode == GameSession.MODE_DAILY:
		title_text = "DAILY  ·  %s" % DateUtils.pretty(session.daily_date).to_upper()
	var title := UIKit.title_label(title_text, 15, HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var pause_btn := UIKit.icon_button("pause", "secondary", 44.0)
	pause_btn.pressed.connect(_open_pause)
	header.add_child(pause_btn)

	# Score block
	var score_box := VBoxContainer.new()
	score_box.add_theme_constant_override("separation", 2)
	col.add_child(score_box)
	score_label = UIKit.label("0", 50, "text", true, HORIZONTAL_ALIGNMENT_CENTER)
	score_label.pivot_offset = Vector2(0, 0)
	score_box.add_child(score_label)
	var info := HBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 10)
	score_box.add_child(info)
	var best_pill := PanelContainer.new()
	best_pill.add_theme_stylebox_override("panel", UIKit.style(ThemeManager.color("surface"), 14, ThemeManager.color("surface2"), 1, 12, 4))
	var best_row := HBoxContainer.new()
	best_row.add_theme_constant_override("separation", 6)
	best_pill.add_child(best_row)
	var trophy := IconGlyph.new("trophy", "warm", 14.0)
	trophy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	best_row.add_child(trophy)
	best_label = UIKit.label("BEST 0", 13, "text2", true)
	best_row.add_child(best_label)
	info.add_child(best_pill)
	combo_pill = UIKit.pill("COMBO x2", "accent2", 13)
	combo_pill.modulate.a = 0.0
	info.add_child(combo_pill)

	# Board
	board_view = BoardView.new()
	board_view.board = session.board
	board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_view.custom_minimum_size = Vector2(0, 260)
	col.add_child(board_view)

	# Tray
	var tray := HBoxContainer.new()
	tray.add_theme_constant_override("separation", 8)
	tray.custom_minimum_size = Vector2(0, 132)
	col.add_child(tray)
	for i in BlockManager.TRAY_SIZE:
		var s := TraySlot.new()
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.resized.connect(_update_slot_scale)
		tray.add_child(s)
		slots.append(s)

	# Bottom controls
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 12)
	col.add_child(bottom)
	undo_button = UIKit.icon_text_button("undo", "Undo", "secondary", 48.0, 132.0)
	undo_button.pressed.connect(_undo)
	bottom.add_child(undo_button)
	var restart := UIKit.icon_text_button("restart", "Restart", "secondary", 48.0, 132.0)
	restart.pressed.connect(_confirm_restart)
	bottom.add_child(restart)

	# Overlay layers (no input)
	particles = ParticleLayer.new()
	particles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(particles)
	fx_layer = Control.new()
	fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_layer)
	drag_layer = DragLayer.new()
	drag_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(drag_layer)
	board_view.resized.connect(_update_slot_scale)


func _update_slot_scale() -> void:
	if slots.is_empty() or board_view == null:
		return
	var slot_size := slots[0].size
	var cell := minf(board_view.pitch * 0.55, minf(slot_size.x / 5.2, slot_size.y / 4.6))
	for s in slots:
		s.cell_size = cell
		s.queue_redraw()


# --- input -----------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if session == null:
		return
	# A release for the active drag is always handled, even behind a dialog,
	# so the drag can never be left half-finished.
	if event is InputEventScreenTouch and not event.pressed and event.index == _drag_index and _drag_slot >= 0:
		if _modal != null or _input_locked or (event as InputEventScreenTouch).canceled:
			_abort_drag()
		else:
			_end_drag()
		get_viewport().set_input_as_handled()
		return
	if _modal != null or _input_locked:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			# A new press with the same finger index means the previous release
			# was lost (for example while switching apps): drop the stale drag.
			if _drag_slot >= 0 and touch.index == _drag_index:
				_abort_drag()
			if _drag_slot == -1:
				_try_begin_drag(touch.index, touch.position)
		elif touch.index == _drag_index:
			if touch.canceled:
				_cancel_drag()
			else:
				_end_drag()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _drag_index:
			_update_drag(d.position)
			get_viewport().set_input_as_handled()


func _try_begin_drag(index: int, pos: Vector2) -> void:
	if session.is_over:
		return
	for i in slots.size():
		var s := slots[i]
		if s.piece != null and s.get_global_rect().has_point(pos):
			_drag_slot = i
			_drag_index = index
			_hover_origin = Vector2i(-99, -99)
			_hover_valid = false
			_hover_on_board = false
			drag_layer.begin(s.piece, board_view.pitch, s.piece_center_global(), s.cell_size / board_view.pitch)
			s.set_hidden(true)
			_update_drag(pos)
			AudioManager.play("pick")
			HapticManager.light()
			get_viewport().set_input_as_handled()
			return


func _update_drag(pos: Vector2) -> void:
	var piece := slots[_drag_slot].piece
	if piece == null:
		return
	var pitch := board_view.pitch
	var piece_px := Vector2(piece.width, piece.height) * pitch
	var center := pos + Vector2(0, -(piece_px.y * 0.5 + pitch * LIFT_CELLS))
	drag_layer.move_to(center)
	var top_left := center - piece_px * 0.5
	var on_board := board_view.global_board_rect().grow(pitch * 0.6).has_point(center)
	var origin := Vector2i(-99, -99)
	var valid := false
	if on_board:
		var candidates := board_view.origin_candidates(top_left)
		for o in candidates:
			if session.board.can_place(piece, o):
				origin = o
				valid = true
				break
	_hover_on_board = on_board
	if origin != _hover_origin or valid != _hover_valid:
		_hover_origin = origin
		_hover_valid = valid
		if valid:
			board_view.set_preview(piece, origin, session.board.lines_if_placed(piece, origin))
		else:
			board_view.clear_preview()
	drag_layer.set_invalid(on_board and not valid)


func _end_drag() -> void:
	var slot := _drag_slot
	var valid := _hover_valid
	var origin := _hover_origin
	var was_on_board := _hover_on_board
	_reset_drag_state()
	board_view.clear_preview()
	if valid:
		var result := session.try_place(slot, origin)
		if not result.is_empty():
			drag_layer.end_hide()
			slots[slot].set_piece(null)
			_on_move(result)
			return
	_return_to_tray(slot, was_on_board)


## Ends any drag immediately with no animation and makes every tray piece
## visible again. Used when the app goes to the background or a stale drag is
## found, so the screen can never be left with a hidden piece.
func _abort_drag() -> void:
	_reset_drag_state()
	board_view.clear_preview()
	drag_layer.end_hide()
	for s in slots:
		s.set_hidden(false)


func _cancel_drag() -> void:
	if _drag_slot < 0:
		return
	var slot := _drag_slot
	_reset_drag_state()
	board_view.clear_preview()
	_return_to_tray(slot, false)


func _reset_drag_state() -> void:
	_drag_slot = -1
	_drag_index = -1
	_hover_origin = Vector2i(-99, -99)
	_hover_valid = false
	_hover_on_board = false


func _return_to_tray(slot: int, rejected: bool) -> void:
	var s := slots[slot]
	drag_layer.fly_back(s.piece_center_global(), s.cell_size / board_view.pitch, func() -> void: s.set_hidden(false))
	if rejected:
		AudioManager.play("invalid")
		HapticManager.medium()
		s.shake()


# --- move feedback ---------------------------------------------------------

func _on_move(r: Dictionary) -> void:
	var placed: Array[Vector2i] = r["placed"]
	board_view.animate_place(placed)
	AudioManager.play("place", randf_range(0.96, 1.04))
	HapticManager.light()

	var focus := Vector2.ZERO
	for p in placed:
		focus += Vector2(p)
	focus /= float(placed.size())
	var focus_global := board_view.global_position + board_view.board_rect.position + (focus + Vector2(0.5, 0.5)) * board_view.pitch

	var lines: int = r["lines"]
	var combo: int = r["combo"]
	if lines > 0:
		var cleared: Array[Dictionary] = r["cleared"]
		board_view.animate_clear(cleared, focus)
		var per_cell := 3 if cleared.size() > 24 else 4
		for c in cleared:
			particles.burst(board_view.global_cell_center(c["pos"]), ThemeManager.block_color(c["color"]), per_cell, 1.0 + lines * 0.08)
		var pitch_up := 1.0 + mini(combo - 1, 6) * 0.06
		AudioManager.play("perfect" if r["perfect"] else "clear", pitch_up)
		if lines >= 3 or combo >= 3 or r["perfect"]:
			HapticManager.heavy()
		else:
			HapticManager.medium()
		board_view.shake(5.0 if lines >= 3 else 2.5)
		_show_clear_feedback(r)
	_popup_points(int(r["points"]), focus_global, lines > 0)
	_animate_score(session.score())
	_refresh_tray(r["new_set"])
	_update_labels()
	if r.get("palette_changed", false):
		_change_palette_after_clear(int(r["palette_index"]))
	GameManager.record_move(session, r)
	if r["game_over"]:
		_on_game_over()


## After a perfect clear: wait for the clear animation, then switch the block
## colours with a wave across the empty board and re-deal the tray visually.
func _change_palette_after_clear(variant: int) -> void:
	await get_tree().create_timer(0.62).timeout
	if not is_inside_tree() or session.palette_index != variant:
		return
	ThemeManager.set_palette_variant(variant)
	board_view.play_wave()
	for i in slots.size():
		if slots[i].piece != null and not slots[i].hidden_piece:
			slots[i].set_piece(slots[i].piece, true, i * 0.06)
	AudioManager.play("unlock", 1.1)
	HapticManager.medium()
	_banner("New colors: %s" % ThemeManager.palette_name(variant), "accent3", 34.0)


## Short centred message over the board. offset_y moves it below the main
## clear/combo message so both can show at once.
func _banner(text: String, color_key: String, offset_y: float = 0.0) -> void:
	var board_center := board_view.global_board_rect().get_center()
	var l := UIKit.label(text, 24, color_key, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", ThemeManager.color("bg"))
	l.add_theme_constant_override("outline_size", 10)
	fx_layer.add_child(l)
	l.size = Vector2(size.x, 40)
	l.position = Vector2(0, board_center.y - 20 + offset_y - global_position.y)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(0.7, 0.7)
	l.modulate.a = 0.0
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 1.0, 0.15)
	tw.chain().tween_interval(1.0)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(l.queue_free)


func _show_clear_feedback(r: Dictionary) -> void:
	var lines: int = r["lines"]
	var combo: int = r["combo"]
	var text := ""
	if r["perfect"]:
		text = "Perfect Clear!"
	elif lines >= 2:
		text = PRAISE[mini(lines, PRAISE.size() - 1)]
	if combo >= 2:
		text = ("Combo x%d" % combo) if text == "" else "%s  Combo x%d" % [text, combo]
	if text == "":
		return
	var board_center := board_view.global_board_rect().get_center()
	var l := UIKit.label(text, 30 if combo < 4 else 34, "accent2" if combo >= 2 else "accent", true, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", ThemeManager.font_title)
	l.add_theme_color_override("font_outline_color", ThemeManager.color("bg"))
	l.add_theme_constant_override("outline_size", 10)
	fx_layer.add_child(l)
	l.size = Vector2(size.x, 50)
	l.position = Vector2(0, board_center.y - 60 - global_position.y)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(0.6, 0.6)
	l.modulate.a = 0.0
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 1.0, 0.15)
	tw.chain().tween_interval(0.55)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(l, "position:y", l.position.y - 30, 0.3)
	tw.chain().tween_callback(l.queue_free)


func _popup_points(points: int, at_global: Vector2, big: bool) -> void:
	if points <= 0:
		return
	var l := UIKit.label("+%s" % UIKit.fmt(points), 26 if big else 18, "text", true, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", ThemeManager.color("bg"))
	l.add_theme_constant_override("outline_size", 8)
	fx_layer.add_child(l)
	l.size = Vector2(160, 36)
	l.position = at_global - global_position - Vector2(80, 18)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 46, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.tween_callback(l.queue_free)


func _animate_score(to: int) -> void:
	if _score_tween != null and _score_tween.is_valid():
		_score_tween.kill()
	_score_tween = create_tween()
	_score_tween.tween_method(_set_shown_score, _shown_score, float(to), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	score_label.pivot_offset = score_label.size * 0.5
	var bump := create_tween()
	bump.tween_property(score_label, "scale", Vector2(1.08, 1.08), 0.08)
	bump.tween_property(score_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_shown_score(v: float) -> void:
	_shown_score = v
	_set_score_text(roundi(v))


func _set_score_text(v: int) -> void:
	score_label.text = UIKit.fmt(v)


func _update_labels() -> void:
	var best := session.best_at_start
	if session.mode == GameSession.MODE_DAILY:
		best = maxi(best, SaveManager.daily_best(session.daily_date))
	else:
		best = maxi(best, SaveManager.best_score())
	best = maxi(best, session.score())
	best_label.text = "%s %s" % ["DAILY BEST" if session.mode == GameSession.MODE_DAILY else "BEST", UIKit.fmt(best)]
	var combo := session.scoring.combo
	var combo_label: Label = combo_pill.get_meta("label")
	if combo >= 2:
		combo_label.text = "COMBO x%d" % combo
		var left := session.scoring.combo_moves_left()
		var target_a := 1.0 if left >= ScoreManager.COMBO_GRACE_MOVES else 0.55 + 0.15 * left
		create_tween().tween_property(combo_pill, "modulate:a", target_a, 0.2)
	else:
		create_tween().tween_property(combo_pill, "modulate:a", 0.0, 0.2)
	var undo_label: Label = undo_button.get_meta("label")
	undo_label.text = "Undo %d" % session.undos_left
	undo_button.disabled = not session.can_undo()


func _refresh_tray(animate: bool) -> void:
	_update_slot_scale()
	for i in slots.size():
		var p := session.blocks.get_piece(i)
		if animate:
			slots[i].set_piece(p, true, i * 0.07)
		elif slots[i].piece != p:
			slots[i].set_piece(p)
		slots[i].set_dimmed(p != null and not session.board.can_fit_anywhere(p))


# --- undo / restart / pause / game over -----------------------------------

func _undo() -> void:
	if not session.can_undo() or _drag_slot >= 0:
		return
	var deltas := session.undo()
	if deltas.is_empty():
		return
	GameManager.record_undo(session, deltas)
	ThemeManager.set_palette_variant(session.palette_index)
	if _modal != null:
		_close_modal()
	_input_locked = false
	board_view.queue_redraw()
	_refresh_tray(true)
	_animate_score(session.score())
	_update_labels()
	AudioManager.play("pick", 0.8)


func _confirm_restart() -> void:
	if session.moves == 0 or session.is_over:
		_restart()
		return
	_close_modal()
	_modal = Modal.confirm(self, "Restart game?", "Your current score of %s will be lost." % UIKit.fmt(session.score()), "Restart", _restart, true)
	_modal.closed.connect(_on_modal_closed.bind(_modal))


func _restart() -> void:
	if _modal != null:
		_close_modal()
	GameManager.abandon(session)
	session = GameManager.new_session(_mode)
	ThemeManager.set_palette_variant(session.palette_index)
	board_view.board = session.board
	board_view.queue_redraw()
	_input_locked = false
	_shown_score = 0.0
	_animate_score(0)
	_refresh_tray(true)
	_update_labels()


func _open_pause() -> void:
	if _modal != null or session.is_over:
		return
	_cancel_drag()
	var m := Modal.new("pause")
	add_child(m)
	m.add_title("Paused", 28)
	m.add_body("Score %s" % UIKit.fmt(session.score()))
	m.content.add_child(UIKit.spacer(2))
	m.content.add_child(_setting_row("sound", "Sound effects", "sound"))
	m.content.add_child(_setting_row("vibrate", "Haptic feedback", "haptics"))
	m.content.add_child(UIKit.spacer(2))
	m.add_button("Resume", "primary", _close_modal)
	m.add_button("Restart", "secondary", _confirm_restart)
	m.add_button("Main menu", "ghost", _go_menu)
	_set_modal(m)


func _setting_row(icon: String, text: String, key: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(IconGlyph.new(icon, "text2", 22.0))
	var l := UIKit.label(text, 17, "text")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var t := ToggleSwitch.new(bool(SaveManager.get_setting(key)))
	t.toggled.connect(func(on: bool) -> void: SaveManager.set_setting(key, on))
	row.add_child(t)
	return row


func _on_game_over() -> void:
	_input_locked = true
	await get_tree().create_timer(0.85).timeout
	if not is_inside_tree() or not session.is_over:
		_input_locked = false
		return
	if _modal != null and _modal.kind == "gameover":
		return
	AudioManager.play("gameover")
	HapticManager.heavy()
	_show_game_over()


func _show_game_over() -> void:
	_close_modal()
	var m := Modal.new("gameover")
	add_child(m)
	var stored_best := SaveManager.daily_best(session.daily_date) if session.mode == GameSession.MODE_DAILY else SaveManager.best_score()
	var new_best := session.score() > 0 and session.score() > session.best_at_start and session.score() >= stored_best
	m.add_title("Out of moves", 24)
	var final := UIKit.label("0", 56, "text", true, HORIZONTAL_ALIGNMENT_CENTER)
	m.content.add_child(final)
	var tw := final.create_tween()
	tw.tween_method(func(v: float) -> void: final.text = UIKit.fmt(roundi(v)), 0.0, float(session.score()), 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if new_best:
		var badge := UIKit.pill("NEW BEST!", "accent3", 14)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		m.content.add_child(badge)
	else:
		var label_text := "Daily best" if session.mode == GameSession.MODE_DAILY else "Best"
		var best_val := SaveManager.daily_best(session.daily_date) if session.mode == GameSession.MODE_DAILY else SaveManager.best_score()
		m.content.add_child(UIKit.label("%s %s" % [label_text, UIKit.fmt(best_val)], 16, "text2", true, HORIZONTAL_ALIGNMENT_CENTER))
	m.content.add_child(UIKit.spacer(4))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for item: Array in [["Lines", session.lines_cleared], ["Blocks", session.blocks_placed], ["Best combo", session.scoring.best_combo], ["Moves", session.moves]]:
		var cell := UIKit.card("surface2", 14.0, 10.0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(UIKit.label(UIKit.fmt(int(item[1])), 20, "text", true, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UIKit.label(String(item[0]).to_upper(), 11, "text2", true, HORIZONTAL_ALIGNMENT_CENTER))
		cell.add_child(v)
		grid.add_child(cell)
	m.content.add_child(grid)
	m.content.add_child(UIKit.spacer(4))
	m.add_button("Play again", "primary", _play_again)
	if session.can_undo():
		m.add_button("Undo last move (%d left)" % session.undos_left, "secondary", _undo)
	m.add_button("Main menu", "ghost", _go_menu)
	_set_modal(m)
	GameManager.save_session(session)


func _play_again() -> void:
	_close_modal()
	_restart()


func _go_menu() -> void:
	if session.is_over:
		GameManager.finalize(session)
	else:
		GameManager.save_session(session)
	UIManager.goto("menu")


func _set_modal(m: Modal) -> void:
	_modal = m
	m.closed.connect(_on_modal_closed.bind(m))
	m.open()


func _on_modal_closed(m: Modal) -> void:
	if _modal == m:
		_modal = null


func _close_modal() -> void:
	if _modal != null:
		var m := _modal
		_modal = null
		m.close()


func on_back() -> bool:
	if _modal != null:
		if _modal.kind == "gameover":
			_go_menu()
		else:
			_close_modal()
		return true
	if _drag_slot >= 0:
		_cancel_drag()
		return true
	_open_pause()
	return true


## Runs once the app is back in front: clears anything a lost touch or an
## interrupted animation could have left behind, then shows the pause dialog
## (or the game over dialog if the game ended just before switching away).
func _recover_after_background() -> void:
	if not _backgrounded or not is_inside_tree():
		return
	_backgrounded = false
	_abort_drag()
	if session.is_over:
		if _modal == null or _modal.kind != "gameover":
			_input_locked = true
			_show_game_over()
		return
	_input_locked = false
	if _modal != null:
		_modal.ensure_visible()
	elif auto_pause_on_background:
		_open_pause()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			if session != null:
				GameManager.save_session(session)
			if what != NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree() and board_view != null:
				_backgrounded = true
				_abort_drag()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if _backgrounded and is_inside_tree():
				_recover_after_background.call_deferred()
		NOTIFICATION_EXIT_TREE:
			ThemeManager.set_palette_variant(0)
			if session != null and not session.finalized:
				if session.is_over:
					GameManager.finalize(session)
				else:
					GameManager.save_session(session)
