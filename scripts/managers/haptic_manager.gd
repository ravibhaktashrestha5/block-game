extends Node
## Short vibrations on supported devices (Android/iOS). No-op on desktop.

func light() -> void:
	_vibrate(12, 0.3)


func medium() -> void:
	_vibrate(24, 0.6)


func heavy() -> void:
	_vibrate(45, 1.0)


func is_supported() -> bool:
	return OS.has_feature("mobile")


func _vibrate(ms: int, amplitude: float) -> void:
	if not SaveManager.get_setting("haptics") or not is_supported():
		return
	Input.vibrate_handheld(ms, amplitude)
