extends SceneTree
## Generates the app icons from code (no third-party artwork).
## Run: godot --headless --path . --script res://tools/generate_icons.gd

const BG := Color("#090D16")
const CELL := Color("#202B3D")
const COLORS := [Color("#70D6FF"), Color("#A78BFA"), Color("#65E6B2")]
const BLOCKS := [[0, 0, 0], [1, 0, 0], [0, 1, 0], [2, 1, 1], [2, 2, 1], [1, 2, 2]]


func _init() -> void:
	_save(_icon(512, true, true), "res://assets/icons/icon_512.png")
	_save(_icon(192, true, true), "res://assets/icons/icon.png")
	_save(_icon(432, false, false, 0.5), "res://assets/icons/icon_foreground.png")
	var bg := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	bg.fill(BG)
	_save(bg, "res://assets/icons/icon_background.png")
	print("Icons written to res://assets/icons/")
	quit()


func _save(img: Image, path: String) -> void:
	var err := img.save_png(path)
	if err != OK:
		push_error("Could not save %s: %s" % [path, err])


## mark_fraction: share of the icon the 3x3 mark occupies (adaptive icons need a
## safe zone, so the foreground uses a smaller mark on a transparent canvas).
func _icon(px: int, with_bg: bool, rounded_bg: bool, mark_fraction: float = 0.62) -> Image:
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if with_bg:
		_rounded(img, Rect2(0, 0, px, px), px * (0.22 if rounded_bg else 0.0), BG)
	var side := px * mark_fraction
	var cell := side / 3.0
	var o := Vector2((px - side) * 0.5, (px - side) * 0.5)
	var gap := cell * 0.08
	for y in 3:
		for x in 3:
			_rounded(img, Rect2(o + Vector2(x, y) * cell, Vector2(cell, cell)).grow(-gap), cell * 0.2, Color(CELL, 0.8))
	for b: Array in BLOCKS:
		var r := Rect2(o + Vector2(b[0], b[1]) * cell, Vector2(cell, cell)).grow(-gap)
		var col: Color = COLORS[b[2]]
		_rounded(img, r, cell * 0.2, col.darkened(0.34))
		_rounded(img, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.88)), cell * 0.2, col)
		var hl := Rect2(r.position + Vector2(r.size.x * 0.16, r.size.y * 0.1), Vector2(r.size.x * 0.68, r.size.y * 0.15))
		_rounded(img, hl, hl.size.y * 0.5, Color(col.lightened(0.5), 0.5))
	return img


## Anti-aliased rounded rectangle, alpha-blended onto img.
func _rounded(img: Image, rect: Rect2, radius: float, color: Color) -> void:
	var x0 := maxi(0, floori(rect.position.x))
	var y0 := maxi(0, floori(rect.position.y))
	var x1 := mini(img.get_width(), ceili(rect.end.x))
	var y1 := mini(img.get_height(), ceili(rect.end.y))
	var rad := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	for y in range(y0, y1):
		for x in range(x0, x1):
			var p := Vector2(x + 0.5, y + 0.5)
			var cx := clampf(p.x, rect.position.x + rad, rect.end.x - rad)
			var cy := clampf(p.y, rect.position.y + rad, rect.end.y - rad)
			var d := p.distance_to(Vector2(cx, cy)) - rad
			var edge := minf(minf(p.x - rect.position.x, rect.end.x - p.x), minf(p.y - rect.position.y, rect.end.y - p.y))
			var cov := clampf(0.5 - d, 0.0, 1.0) * clampf(edge + 0.5, 0.0, 1.0)
			if cov <= 0.0:
				continue
			var a := color.a * cov
			var dst := img.get_pixel(x, y)
			var out_a := a + dst.a * (1.0 - a)
			if out_a <= 0.0:
				continue
			var rgb := (Color(color.r, color.g, color.b) * a + Color(dst.r, dst.g, dst.b) * dst.a * (1.0 - a)) / out_a
			img.set_pixel(x, y, Color(rgb.r, rgb.g, rgb.b, out_a))
