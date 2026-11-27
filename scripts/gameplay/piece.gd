class_name Piece
extends RefCounted
## A tray piece: a shape from PieceShapes plus a colour index.

var shape_id: String = ""
var cells: Array[Vector2i] = []
var color: int = 0
var width: int = 1
var height: int = 1


static func create(id: String, shape_cells: Array[Vector2i], color_index: int) -> Piece:
	var p := Piece.new()
	p.shape_id = id
	p.cells = shape_cells.duplicate()
	p.color = color_index
	p._compute_bounds()
	return p


func _compute_bounds() -> void:
	var w := 0
	var h := 0
	for c in cells:
		w = maxi(w, c.x + 1)
		h = maxi(h, c.y + 1)
	width = maxi(w, 1)
	height = maxi(h, 1)


func cell_count() -> int:
	return cells.size()


func to_dict() -> Dictionary:
	return {"shape": shape_id, "color": color}


static func from_dict(d: Dictionary) -> Piece:
	var id := String(d.get("shape", ""))
	var shape := PieceShapes.get_shape(id)
	if shape.is_empty():
		return null
	return Piece.create(id, shape, int(d.get("color", 0)))
