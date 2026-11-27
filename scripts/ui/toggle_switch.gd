class_name ToggleSwitch
extends Control
## Animated on/off switch.

signal toggled(on: bool)

var on := false
var _k := 0.0


func _init(initial: bool = false) -> void:
	on = initial
	_k = 1.0 if initial else 0.0
	custom_minimum_size = Vector2(54, 32)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func set_on(value: bool) -> void:
	on = value
	set_process(true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and Rect2(Vector2.ZERO, size).has_point(mb.position):
			on = not on
			set_process(true)
			AudioManager.play("click")
			HapticManager.light()
			toggled.emit(on)
			accept_event()


func _process(delta: float) -> void:
	var target := 1.0 if on else 0.0
	_k = move_toward(_k, target, delta * 7.0)
	if is_equal_approx(_k, target):
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var h := minf(size.y, 32.0)
	var track := Rect2(Vector2(0, (size.y - h) * 0.5), Vector2(size.x, h))
	var off_col := ThemeManager.color("cell")
	var on_col := ThemeManager.color("accent")
	var e := UIKit.ease_out_cubic(_k)
	BlockPainter.rounded(self, track, off_col.lerp(on_col, e), h * 0.5)
	var knob_r := h * 0.5 - 4.0
	var x := lerpf(track.position.x + 4.0 + knob_r, track.end.x - 4.0 - knob_r, e)
	draw_circle(Vector2(x, track.get_center().y), knob_r, ThemeManager.color("text"))
