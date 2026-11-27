extends Node
## Screen navigation with fade transitions, Android back handling and toasts.

signal screen_changed(screen_name: String)

const SCREENS := {
	"splash": "res://scenes/menu/splash_screen.tscn",
	"menu": "res://scenes/menu/main_menu.tscn",
	"game": "res://scenes/gameplay/game_screen.tscn",
	"settings": "res://scenes/settings/settings_screen.tscn",
	"stats": "res://scenes/menu/stats_screen.tscn",
	"achievements": "res://scenes/menu/achievements_screen.tscn",
}

var host: Control
var current: Control
var current_name := ""

var _layer: CanvasLayer
var _fade: ColorRect
var _toast_root: Control
var _toast_queue: Array[Dictionary] = []
var _toast_busy := false
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 50
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = ThemeManager.color("bg")
	_fade.modulate.a = 0.0
	_layer.add_child(_fade)
	_toast_root = Control.new()
	_toast_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_toast_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_toast_root)
	ThemeManager.theme_changed.connect(func() -> void: _fade.color = ThemeManager.color("bg"))
	GameManager.achievement_unlocked.connect(_on_achievement)
	GameManager.item_unlocked.connect(_on_item_unlocked)


func register_host(h: Control) -> void:
	host = h


func goto(screen: String, params: Dictionary = {}, animate: bool = true) -> void:
	if host == null or not SCREENS.has(screen) or _busy:
		return
	_busy = true
	if animate and current != null:
		_fade.mouse_filter = Control.MOUSE_FILTER_STOP
		var tw_out := create_tween()
		tw_out.tween_property(_fade, "modulate:a", 1.0, 0.14)
		await tw_out.finished
	if current != null:
		current.queue_free()
		current = null
	var scene: PackedScene = load(SCREENS[screen])
	var node := scene.instantiate() as Control
	if node.has_method("setup"):
		node.call("setup", params)
	host.get_screen_root().add_child(node)
	current = node
	current_name = screen
	if animate:
		node.modulate.a = 0.0
		var tw_in := create_tween().set_parallel(true)
		tw_in.tween_property(_fade, "modulate:a", 0.0, 0.2)
		tw_in.tween_property(node, "modulate:a", 1.0, 0.24).set_ease(Tween.EASE_OUT)
		await tw_in.finished
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
	screen_changed.emit(screen)


func is_busy() -> bool:
	return _busy


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		handle_back()
		get_viewport().set_input_as_handled()


func handle_back() -> void:
	if _busy or current == null:
		return
	if current.has_method("on_back") and bool(current.call("on_back")):
		return
	if current_name == "menu":
		get_tree().quit()
	else:
		goto("menu")


## Safe-area insets (top, bottom) in viewport units, for notches and gesture bars.
func safe_margins() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.y <= 0 or safe.size.y <= 0:
		return Vector2.ZERO
	var vp := host.get_viewport().get_visible_rect().size if host else Vector2(480, 960)
	var k := vp.y / float(win.y)
	return Vector2(maxf(0.0, safe.position.y * k), maxf(0.0, (win.y - safe.end.y) * k))


# --- toasts ----------------------------------------------------------------

func toast(title: String, subtitle: String = "", icon: String = "trophy") -> void:
	_toast_queue.append({"title": title, "subtitle": subtitle, "icon": icon})
	if not _toast_busy:
		_show_next_toast()


func _on_achievement(id: String) -> void:
	var a := AchievementData.find(id)
	AudioManager.play("unlock")
	HapticManager.medium()
	toast("Achievement unlocked", a.get("title", id), "trophy")


func _on_item_unlocked(kind: String, _id: String, item_name: String) -> void:
	var what := "theme" if kind == "themes" else "block style"
	toast("New %s unlocked" % what, item_name, "star")


func _show_next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	var info: Dictionary = _toast_queue.pop_front()
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.style(ThemeManager.color("surface2"), 18, Color(ThemeManager.color("accent"), 0.45), 1, 16, 12))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var glyph := IconGlyph.new(info["icon"], "warm", 26.0)
	row.add_child(glyph)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	texts.add_child(UIKit.label(info["title"], 13, "text2", true))
	texts.add_child(UIKit.label(info["subtitle"], 17, "text", true))
	row.add_child(texts)
	_toast_root.add_child(card)
	await get_tree().process_frame
	var vw := _toast_root.size.x
	card.position = Vector2((vw - card.size.x) * 0.5, -card.size.y - 10)
	var top := 14.0 + safe_margins().x
	var tw := create_tween()
	tw.tween_property(card, "position:y", top, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.2)
	tw.tween_property(card, "position:y", -card.size.y - 10, 0.25).set_ease(Tween.EASE_IN)
	await tw.finished
	card.queue_free()
	_show_next_toast()
