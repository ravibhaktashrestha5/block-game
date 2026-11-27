class_name PieceShapes
extends RefCounted
## Catalogue of block shapes.
##
## Each family is written as ASCII rows ("#" filled, "." gap). Rotations and
## mirrors are generated automatically and de-duplicated, so every variant gets
## a stable id such as "ell4_3" that is safe to store in save files.

const FAMILIES: Array = [
	{"id": "dot", "rows": ["#"], "weight": 2.0},
	{"id": "duo", "rows": ["##"], "weight": 3.0, "rotate": true},
	{"id": "trio", "rows": ["###"], "weight": 3.0, "rotate": true},
	{"id": "quad", "rows": ["####"], "weight": 2.4, "rotate": true},
	{"id": "penta", "rows": ["#####"], "weight": 1.5, "rotate": true, "big": true},
	{"id": "square2", "rows": ["##", "##"], "weight": 3.0},
	{"id": "square3", "rows": ["###", "###", "###"], "weight": 1.0, "big": true},
	{"id": "rect23", "rows": ["###", "###"], "weight": 1.6, "rotate": true, "big": true},
	{"id": "corner3", "rows": ["##", "#."], "weight": 3.0, "rotate": true},
	{"id": "ell4", "rows": ["#.", "#.", "##"], "weight": 2.6, "rotate": true, "mirror": true},
	{"id": "ell5", "rows": ["#..", "#..", "###"], "weight": 1.5, "rotate": true, "big": true},
	{"id": "tee4", "rows": ["###", ".#."], "weight": 2.2, "rotate": true},
	{"id": "zig4", "rows": ["##.", ".##"], "weight": 1.8, "rotate": true, "mirror": true},
]

static var _shapes: Dictionary = {}
static var _entries: Array[Dictionary] = []


## All shape variants: [{id, weight, big, family}].
static func entries() -> Array[Dictionary]:
	_ensure()
	return _entries


static func get_shape(id: String) -> Array[Vector2i]:
	_ensure()
	var result: Array[Vector2i] = []
	if _shapes.has(id):
		result.assign(_shapes[id])
	return result


static func has_shape(id: String) -> bool:
	_ensure()
	return _shapes.has(id)


static func _ensure() -> void:
	if not _entries.is_empty():
		return
	for fam: Dictionary in FAMILIES:
		var base := _parse(fam["rows"])
		var variants: Array = [base]
		if fam.get("mirror", false):
			variants.append(_mirror(base))
		if fam.get("rotate", false):
			var extra: Array = []
			for v: Array[Vector2i] in variants:
				var r := v
				for i in 3:
					r = _rotate(r)
					extra.append(r)
			variants.append_array(extra)
		var seen := {}
		var unique: Array = []
		for v: Array[Vector2i] in variants:
			var key := _key(v)
			if not seen.has(key):
				seen[key] = true
				unique.append(v)
		var w: float = float(fam["weight"]) / float(unique.size())
		for i in unique.size():
			var id := "%s_%d" % [fam["id"], i]
			_shapes[id] = unique[i]
			_entries.append({"id": id, "weight": w, "big": fam.get("big", false), "family": fam["id"]})


static func _parse(rows: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] == "#":
				cells.append(Vector2i(x, y))
	return _normalize(cells)


static func _rotate(cells: Array[Vector2i]) -> Array[Vector2i]:
	var max_y := 0
	for c in cells:
		max_y = maxi(max_y, c.y)
	var out: Array[Vector2i] = []
	for c in cells:
		out.append(Vector2i(max_y - c.y, c.x))
	return _normalize(out)


static func _mirror(cells: Array[Vector2i]) -> Array[Vector2i]:
	var max_x := 0
	for c in cells:
		max_x = maxi(max_x, c.x)
	var out: Array[Vector2i] = []
	for c in cells:
		out.append(Vector2i(max_x - c.x, c.y))
	return _normalize(out)


static func _normalize(cells: Array[Vector2i]) -> Array[Vector2i]:
	var min_x := 99
	var min_y := 99
	for c in cells:
		min_x = mini(min_x, c.x)
		min_y = mini(min_y, c.y)
	var out: Array[Vector2i] = []
	for c in cells:
		out.append(Vector2i(c.x - min_x, c.y - min_y))
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


static func _key(cells: Array[Vector2i]) -> String:
	var parts := PackedStringArray()
	for c in cells:
		parts.append("%d,%d" % [c.x, c.y])
	return ";".join(parts)
