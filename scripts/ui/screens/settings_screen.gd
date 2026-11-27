extends Control
## Settings: sound, haptics, board theme, block style, reset statistics.

var _scroll: ScrollContainer
var _restore_scroll := 0


func setup(params: Dictionary) -> void:
	_restore_scroll = int(params.get("scroll", 0))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := UIKit.screen_column(self, 20.0, 12.0, 12.0, 14)
	col.add_child(UIKit.header("Settings", func() -> void: UIManager.goto("menu")))
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	_scroll.add_child(UIKit.scroll_pad(body))

	body.add_child(UIKit.section_label("Feedback"))
	var fb := UIKit.card("surface", 20.0, 16.0, "surface2")
	var fb_col := VBoxContainer.new()
	fb_col.add_theme_constant_override("separation", 14)
	fb.add_child(fb_col)
	fb_col.add_child(_toggle_row("sound", "Sound effects", "sound", ""))
	var haptic_note := "" if HapticManager.is_supported() else "Vibrates on phones only"
	fb_col.add_child(_toggle_row("vibrate", "Haptic feedback", "haptics", haptic_note))
	body.add_child(fb)

	body.add_child(UIKit.spacer(2))
	body.add_child(UIKit.section_label("Board theme"))
	var themes := GridContainer.new()
	themes.columns = 2
	themes.add_theme_constant_override("h_separation", 10)
	themes.add_theme_constant_override("v_separation", 10)
	for id: String in ThemeManager.THEME_ORDER:
		themes.add_child(_choice_card("themes", id, PreviewSwatch.new(id, "")))
	body.add_child(themes)

	body.add_child(UIKit.spacer(2))
	body.add_child(UIKit.section_label("Block style"))
	var styles := GridContainer.new()
	styles.columns = 2
	styles.add_theme_constant_override("h_separation", 10)
	styles.add_theme_constant_override("v_separation", 10)
	for id: String in ThemeManager.STYLE_ORDER:
		styles.add_child(_choice_card("block_styles", id, PreviewSwatch.new("", id)))
	body.add_child(styles)

	body.add_child(UIKit.spacer(2))
	body.add_child(UIKit.section_label("Data"))
	var reset := UIKit.button("Reset statistics", "danger", 52.0)
	reset.pressed.connect(_confirm_reset)
	body.add_child(reset)
	body.add_child(UIKit.label("Everything is stored on this device. No account, no ads, no tracking.", 13, "text2", false, HORIZONTAL_ALIGNMENT_CENTER))
	body.add_child(UIKit.spacer(8))

	if _restore_scroll > 0:
		await get_tree().process_frame
		_scroll.scroll_vertical = _restore_scroll


func _toggle_row(icon: String, text: String, key: String, note: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var glyph := IconGlyph.new(icon, "text2", 22.0)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(UIKit.label(text, 17, "text"))
	if note != "":
		texts.add_child(UIKit.label(note, 12, "text2"))
	row.add_child(texts)
	var t := ToggleSwitch.new(bool(SaveManager.get_setting(key)))
	t.toggled.connect(func(on: bool) -> void: SaveManager.set_setting(key, on))
	row.add_child(t)
	return row


func _choice_card(kind: String, id: String, preview: Control) -> Control:
	var unlocked := ThemeManager.is_unlocked(kind, id)
	var selected := (ThemeManager.theme_id() == id) if kind == "themes" else (ThemeManager.block_style() == id)
	var table := ThemeManager.kind_table(kind)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 112)
	var border := ThemeManager.color("accent") if selected else ThemeManager.color("surface2")
	var sb := UIKit.style(ThemeManager.color("surface"), 18, border, 2 if selected else 1, 12, 10)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	UIKit.add_press_fx(b)
	var inner := VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 12
	inner.offset_right = -12
	inner.offset_top = 10
	inner.offset_bottom = -10
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("separation", 6)
	b.add_child(inner)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.modulate.a = 1.0 if unlocked else 0.35
	inner.add_child(preview)
	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_theme_constant_override("separation", 6)
	var name_label := UIKit.label(table[id]["name"], 15, "text" if unlocked else "text2", true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_label)
	if selected:
		name_row.add_child(IconGlyph.new("check", "accent", 16.0))
	elif not unlocked:
		name_row.add_child(IconGlyph.new("lock", "text2", 14.0))
	inner.add_child(name_row)
	if not unlocked:
		var req := ThemeManager.requirement(kind, id)
		var hint := UIKit.label(String(req.get("label", "Locked")), 11, "text2")
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		inner.add_child(hint)
		b.custom_minimum_size.y = 128
	b.pressed.connect(func() -> void: _choose(kind, id))
	return b


func _choose(kind: String, id: String) -> void:
	if not ThemeManager.is_unlocked(kind, id):
		var req := ThemeManager.requirement(kind, id)
		UIManager.toast("Locked", String(req.get("label", "Keep playing to unlock")), "lock")
		return
	var changed := ThemeManager.set_theme(id) if kind == "themes" else ThemeManager.set_block_style(id)
	if changed:
		UIManager.goto("settings", {"scroll": _scroll.scroll_vertical}, false)


func _confirm_reset() -> void:
	Modal.confirm(self, "Reset statistics?", "This clears your best score, statistics and daily records. Unlocked themes and achievements are kept.", "Reset", _do_reset, true)


func _do_reset() -> void:
	SaveManager.reset_statistics()
	UIManager.toast("Statistics reset", "Fresh start", "restart")


func on_back() -> bool:
	for c in get_children():
		if c is Modal:
			(c as Modal).close()
			return true
	return false
