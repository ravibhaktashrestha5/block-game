extends Control
## Main menu: best score, play / continue, daily challenge and navigation.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := UIKit.screen_column(self, 28.0, 16.0, 20.0, 12)

	col.add_child(UIKit.spacer(0, true))
	var logo := LogoView.new()
	logo.custom_minimum_size = Vector2(96, 96)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(logo)
	logo.play()
	col.add_child(UIKit.spacer(4))
	col.add_child(UIKit.title_label("BLOCK GAME", 32))
	col.add_child(UIKit.label("Fit. Clear. Repeat.", 15, "text2", false, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.spacer(14))

	# Best score card
	var best_card := UIKit.card("surface", 22.0, 18.0, "surface2")
	var best_row := HBoxContainer.new()
	best_row.add_theme_constant_override("separation", 14)
	best_card.add_child(best_row)
	var trophy := IconGlyph.new("trophy", "warm", 30.0)
	trophy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	best_row.add_child(trophy)
	var best_texts := VBoxContainer.new()
	best_texts.add_theme_constant_override("separation", 0)
	best_texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	best_texts.add_child(UIKit.section_label("Best score"))
	best_texts.add_child(UIKit.label(UIKit.fmt(SaveManager.best_score()), 28, "text", true))
	best_row.add_child(best_texts)
	var streak := GameManager.daily_streak()
	if streak > 0:
		var streak_box := VBoxContainer.new()
		streak_box.add_theme_constant_override("separation", 0)
		streak_box.add_child(UIKit.section_label("Daily streak"))
		streak_box.add_child(UIKit.label("%d day%s" % [streak, "" if streak == 1 else "s"], 20, "accent3", true, HORIZONTAL_ALIGNMENT_RIGHT))
		best_row.add_child(streak_box)
	col.add_child(best_card)
	col.add_child(UIKit.spacer(6))

	# Play buttons
	if GameManager.has_saved_game(GameSession.MODE_CLASSIC):
		var cont := UIKit.button("Continue", "primary", 58.0)
		cont.pressed.connect(func() -> void: UIManager.goto("game", {"mode": GameSession.MODE_CLASSIC, "resume": true}))
		col.add_child(cont)
		var fresh := UIKit.button("New Game", "secondary", 54.0)
		fresh.pressed.connect(_confirm_new_game)
		col.add_child(fresh)
	else:
		var play := UIKit.button("Play", "primary", 58.0)
		play.pressed.connect(func() -> void: UIManager.goto("game", {"mode": GameSession.MODE_CLASSIC}))
		col.add_child(play)

	var today := DateUtils.today()
	var daily_saved := GameManager.has_saved_game(GameSession.MODE_DAILY)
	var daily_text := "Continue Daily" if daily_saved else "Daily Challenge"
	var daily := UIKit.icon_text_button("calendar", "%s  ·  %s" % [daily_text, DateUtils.pretty(today)], "secondary", 54.0, 0.0)
	daily.pressed.connect(func() -> void: UIManager.goto("game", {"mode": GameSession.MODE_DAILY, "resume": daily_saved}))
	col.add_child(daily)
	var daily_best := SaveManager.daily_best(today)
	if daily_best > 0:
		col.add_child(UIKit.label("Today's daily best: %s" % UIKit.fmt(daily_best), 13, "text2", false, HORIZONTAL_ALIGNMENT_CENTER))

	col.add_child(UIKit.spacer(6))
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 10)
	col.add_child(nav)
	for item: Array in [["chart", "Stats", "stats"], ["trophy", "Awards", "achievements"], ["gear", "Settings", "settings"]]:
		var b := UIKit.icon_text_button(item[0], item[1], "secondary", 52.0, 0.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var target: String = item[2]
		b.pressed.connect(func() -> void: UIManager.goto(target))
		nav.add_child(b)

	col.add_child(UIKit.spacer(0, true))
	col.add_child(UIKit.label("Offline  ·  No ads  ·  v%s" % ProjectSettings.get_setting("application/config/version", "1.0.0"), 12, "text2", false, HORIZONTAL_ALIGNMENT_CENTER))


func _confirm_new_game() -> void:
	var start_fresh := func() -> void:
		var old := GameManager.resume_session(GameSession.MODE_CLASSIC)
		GameManager.abandon(old)
		UIManager.goto("game", {"mode": GameSession.MODE_CLASSIC})
	Modal.confirm(self, "Start a new game?", "Your current game will be lost.", "New Game", start_fresh, true)


func on_back() -> bool:
	for c in get_children():
		if c is Modal:
			(c as Modal).close()
			return true
	return false
