extends Control
## Animated splash: the logo blocks drop in, then the main menu opens.

const DURATION := 1.7

var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 22)
	center.add_child(col)
	var logo := LogoView.new()
	logo.custom_minimum_size = Vector2(128, 128)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(logo)
	var title := UIKit.title_label("BLOCK GAME", 34)
	title.modulate.a = 0.0
	col.add_child(title)
	var sub := UIKit.label("Fit. Clear. Repeat.", 15, "text2", false, HORIZONTAL_ALIGNMENT_CENTER)
	sub.modulate.a = 0.0
	col.add_child(sub)
	logo.play()
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(title, "modulate:a", 1.0, 0.35)
	tw.tween_property(sub, "modulate:a", 1.0, 0.3)
	get_tree().create_timer(DURATION).timeout.connect(_finish)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_finish()


func _finish() -> void:
	if _done or not is_inside_tree():
		return
	_done = true
	UIManager.goto("menu")


func on_back() -> bool:
	return true
