class_name Modal
extends Control
## Dimmed full-screen overlay with a centred card. Used for pause, game over
## and confirmation dialogs.

signal closed

var card: PanelContainer
var content: VBoxContainer
var kind := ""
var _closing := false
var _open_tween: Tween


func _init(modal_kind: String = "") -> void:
	kind = modal_kind
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(ThemeManager.color("bg"), 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	card = UIKit.card("surface", 26.0, 24.0, "surface2")
	center.add_child(card)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	card.add_child(content)


func open() -> void:
	var vw := get_viewport_rect().size.x
	card.custom_minimum_size.x = minf(400.0, vw - 40.0)
	modulate.a = 0.0
	card.scale = Vector2(0.92, 0.92)
	# Keep the pivot centred whenever the card is laid out (no frame wait, so
	# opening never depends on the app being in the foreground).
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	_open_tween.tween_property(card, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Snaps the dialog to fully shown, e.g. if its opening animation was
## interrupted by the app going to the background.
func ensure_visible() -> void:
	if _closing:
		return
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	modulate.a = 1.0
	card.scale = Vector2.ONE
	mouse_filter = Control.MOUSE_FILTER_STOP


func close() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	tw.tween_property(card, "scale", Vector2(0.95, 0.95), 0.15)
	await tw.finished
	closed.emit()
	queue_free()


func is_closing() -> bool:
	return _closing


func add_title(text: String, font_size: int = 26) -> Label:
	var l := UIKit.label(text, font_size, "text", true, HORIZONTAL_ALIGNMENT_CENTER)
	content.add_child(l)
	return l


func add_body(text: String) -> Label:
	var l := UIKit.label(text, 16, "text2", false, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(l)
	return l


func add_button(text: String, button_kind: String, on_press: Callable) -> Button:
	var b := UIKit.button(text, button_kind, 54.0)
	b.pressed.connect(on_press)
	content.add_child(b)
	return b


## Simple confirmation dialog added to parent.
static func confirm(parent: Node, title: String, body: String, confirm_text: String, on_confirm: Callable, danger: bool = false) -> Modal:
	var m := Modal.new("confirm")
	parent.add_child(m)
	m.add_title(title, 22)
	m.add_body(body)
	m.content.add_child(UIKit.spacer(4))
	m.add_button(confirm_text, "danger" if danger else "primary", func() -> void:
		m.close()
		on_confirm.call())
	m.add_button("Cancel", "ghost", m.close)
	m.open()
	return m
