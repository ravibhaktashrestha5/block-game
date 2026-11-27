class_name UIKit
extends RefCounted
## Factory helpers for consistently styled UI components.

static func style(bg: Color, radius: float = 16.0, border: Color = Color(0, 0, 0, 0), border_width: int = 0, pad_h: float = 0.0, pad_v: float = 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	if border_width > 0:
		sb.border_color = border
		sb.set_border_width_all(border_width)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func label(text: String, font_size: int = 18, color_key: String = "text", bold: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", ThemeManager.color(color_key))
	if bold:
		l.add_theme_font_override("font", ThemeManager.font_bold)
	return l


static func title_label(text: String, font_size: int = 30, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := label(text, font_size, "text", true, align)
	l.add_theme_font_override("font", ThemeManager.font_title)
	return l


static func button(text: String, kind: String = "primary", height: float = 56.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", ThemeManager.font_bold)
	b.add_theme_font_size_override("font_size", 18)
	apply_button_style(b, kind, height)
	add_press_fx(b)
	return b


static func apply_button_style(b: Button, kind: String, height: float = 56.0) -> void:
	var radius := minf(18.0, height * 0.36)
	var bg: Color
	var fg: Color
	var border := Color(0, 0, 0, 0)
	var bw := 0
	match kind:
		"primary":
			bg = ThemeManager.color("accent")
			fg = ThemeManager.color("bg")
		"accent2":
			bg = ThemeManager.color("accent2")
			fg = ThemeManager.color("bg")
		"ghost":
			bg = Color(0, 0, 0, 0)
			fg = ThemeManager.color("text2")
		"danger":
			bg = Color(ThemeManager.color("error"), 0.14)
			fg = ThemeManager.color("error")
			border = Color(ThemeManager.color("error"), 0.5)
			bw = 1
		_:
			bg = ThemeManager.color("surface2")
			fg = ThemeManager.color("text")
			border = Color(ThemeManager.color("cell"), 0.9)
			bw = 1
	var pressed_bg := bg.darkened(0.12) if bg.a > 0.0 else Color(ThemeManager.color("surface2"), 0.8)
	b.add_theme_stylebox_override("normal", style(bg, radius, border, bw, 18, 6))
	b.add_theme_stylebox_override("hover", style(bg.lightened(0.06) if bg.a > 0.0 else bg, radius, border, bw, 18, 6))
	b.add_theme_stylebox_override("pressed", style(pressed_bg, radius, border, bw, 18, 6))
	b.add_theme_stylebox_override("hover_pressed", style(pressed_bg, radius, border, bw, 18, 6))
	b.add_theme_stylebox_override("disabled", style(Color(bg, bg.a * 0.4), radius, Color(border, border.a * 0.4), bw, 18, 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.4))


## Square button showing a drawn icon.
static func icon_button(icon: String, kind: String = "secondary", side: float = 46.0) -> Button:
	var b := button("", kind, side)
	b.custom_minimum_size = Vector2(side, side)
	var glyph := IconGlyph.new(icon, "bg" if kind == "primary" else "text", side * 0.44)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.fill_ratio = 0.44
	b.add_child(glyph)
	b.set_meta("glyph", glyph)
	return b


## Button with an icon and a text label. The label is stored in meta "label".
static func icon_text_button(icon: String, text: String, kind: String = "secondary", height: float = 50.0, width: float = 140.0) -> Button:
	var b := button("", kind, height)
	b.custom_minimum_size = Vector2(width, height)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(center)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	center.add_child(row)
	var fg_key := "bg" if kind == "primary" else "text"
	row.add_child(IconGlyph.new(icon, fg_key, 20.0))
	var l := label(text, 16, fg_key, true)
	row.add_child(l)
	b.set_meta("label", l)
	return b


static func add_press_fx(c: Control) -> void:
	c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
	if c is BaseButton:
		var b := c as BaseButton
		b.button_down.connect(func() -> void: _tween_scale(c, 0.95, 0.08))
		b.button_up.connect(func() -> void: _tween_scale(c, 1.0, 0.22))
		b.pressed.connect(func() -> void:
			AudioManager.play("click")
			HapticManager.light())


static func _tween_scale(c: Control, s: float, d: float) -> void:
	if not c.is_inside_tree():
		return
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2(s, s), d).set_trans(Tween.TRANS_BACK if s >= 1.0 else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func card(color_key: String = "surface", radius: float = 20.0, pad: float = 16.0, border_key: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	var border := Color(0, 0, 0, 0)
	var bw := 0
	if border_key != "":
		border = Color(ThemeManager.color(border_key), 0.8)
		bw = 1
	p.add_theme_stylebox_override("panel", style(ThemeManager.color(color_key), radius, border, bw, pad, pad))
	return p


static func pill(text: String, color_key: String, font_size: int = 13) -> PanelContainer:
	var p := PanelContainer.new()
	var c := ThemeManager.color(color_key)
	p.add_theme_stylebox_override("panel", style(Color(c, 0.14), 14, Color(c, 0.45), 1, 12, 4))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, font_size, color_key, true, HORIZONTAL_ALIGNMENT_CENTER)
	p.add_child(l)
	p.set_meta("label", l)
	return p


static func spacer(height: float = 0.0, expand: bool = false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## Standard screen scaffold: margins + vertical column. Returns the column.
static func screen_column(parent: Control, side: float = 20.0, top: float = 12.0, bottom: float = 16.0, separation: int = 12) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", int(side))
	margin.add_theme_constant_override("margin_right", int(side))
	margin.add_theme_constant_override("margin_top", int(top))
	margin.add_theme_constant_override("margin_bottom", int(bottom))
	parent.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", separation)
	margin.add_child(col)
	return col


## Back button + title header used by secondary screens.
static func header(title: String, on_back: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var back := icon_button("back", "secondary", 44.0)
	back.pressed.connect(on_back)
	row.add_child(back)
	var t := label(title, 22, "text", true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	var balance := spacer()
	balance.custom_minimum_size = Vector2(44, 44)
	row.add_child(balance)
	return row


static func section_label(text: String) -> Label:
	var l := label(text.to_upper(), 12, "text2", true)
	l.add_theme_font_override("font", ThemeManager.font_title)
	return l


## 12345 -> "12,345"
static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out


static func ease_out_back(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	var x := t - 1.0
	return 1.0 + c3 * x * x * x + c1 * x * x


static func ease_out_cubic(t: float) -> float:
	var x := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - x * x * x


## Wraps scrolled content with a right gutter so the scrollbar never covers it.
static func scroll_pad(content: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_right", 10)
	m.add_child(content)
	return m
