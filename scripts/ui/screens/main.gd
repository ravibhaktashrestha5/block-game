extends Control
## Root scene: themed background, safe-area-aware screen container.

var _bg: ColorRect
var _glow: TextureRect
var _screen_root: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = ThemeManager.ui_theme
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_glow = TextureRect.new()
	_glow.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_glow.offset_bottom = 520
	_glow.offset_top = -160
	_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow)
	_screen_root = Control.new()
	_screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen_root)
	_apply_colors()
	ThemeManager.theme_changed.connect(_apply_colors)
	get_viewport().size_changed.connect(_apply_safe_area)
	UIManager.register_host(self)
	_apply_safe_area()
	UIManager.goto("splash", {}, false)


func get_screen_root() -> Control:
	return _screen_root


func _apply_colors() -> void:
	_bg.color = ThemeManager.color("bg")
	var grad := Gradient.new()
	grad.set_color(0, Color(ThemeManager.color("accent2"), 0.10))
	grad.set_color(1, Color(ThemeManager.color("accent2"), 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.3)
	tex.fill_to = Vector2(1.0, 0.3)
	tex.width = 128
	tex.height = 128
	_glow.texture = tex


func _apply_safe_area() -> void:
	var m := UIManager.safe_margins()
	_screen_root.offset_top = m.x
	_screen_root.offset_bottom = -m.y
