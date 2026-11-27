class_name ParticleLayer
extends Control
## Lightweight square particles for line clears. Capped and drawn in one pass.

const MAX_PARTICLES := 320
const GRAVITY := 620.0

var _parts: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func burst(at_global: Vector2, color: Color, count: int = 4, power: float = 1.0) -> void:
	var local := at_global - global_position
	for i in count:
		if _parts.size() >= MAX_PARTICLES:
			_parts.pop_front()
		var ang := randf() * TAU
		var spd := randf_range(70.0, 230.0) * power
		_parts.append({
			"pos": local,
			"vel": Vector2(cos(ang), sin(ang)) * spd + Vector2(0, -110.0),
			"color": color.lightened(randf_range(0.0, 0.3)),
			"life": 0.0,
			"max": randf_range(0.45, 0.85),
			"size": randf_range(3.0, 7.5),
		})
	set_process(true)


func count() -> int:
	return _parts.size()


func _process(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for p in _parts:
		p["life"] += delta
		if p["life"] >= p["max"]:
			continue
		var v: Vector2 = p["vel"]
		v.y += GRAVITY * delta
		v *= 0.985
		p["vel"] = v
		p["pos"] += v * delta
		keep.append(p)
	_parts = keep
	if _parts.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	for p in _parts:
		var a: float = 1.0 - p["life"] / p["max"]
		var s: float = p["size"] * (0.5 + 0.5 * a)
		var pos: Vector2 = p["pos"]
		BlockPainter.rounded(self, Rect2(pos - Vector2(s, s) * 0.5, Vector2(s, s)), Color(p["color"], a), s * 0.3)
