extends Node
## Design system: colour palettes (board themes), block styles, fonts and the
## shared UI Theme resource. Emits theme_changed when the look changes.

signal theme_changed
## The in-game block palette changed (after a perfect clear).
signal palette_changed

const THEMES := {
	"midnight": {
		"name": "Midnight",
		"bg": "#090D16", "surface": "#111827", "surface2": "#182337", "cell": "#202B3D",
		"text": "#F3F6FC", "text2": "#8996AA", "accent": "#70D6FF", "accent2": "#A78BFA",
		"accent3": "#65E6B2", "warm": "#FFC857", "error": "#FF7188",
		"blocks": ["#70D6FF", "#A78BFA", "#65E6B2", "#FF8F7A", "#FFC857", "#F472B6", "#5B8DEF"],
		"unlock": {},
	},
	"aurora": {
		"name": "Aurora",
		"bg": "#061311", "surface": "#0D1F1C", "surface2": "#132C28", "cell": "#1B3934",
		"text": "#EEFBF7", "text2": "#86A89F", "accent": "#5EEAD4", "accent2": "#A3E635",
		"accent3": "#34D399", "warm": "#FDE68A", "error": "#FF7188",
		"blocks": ["#5EEAD4", "#34D399", "#A3E635", "#38BDF8", "#FDE68A", "#C4B5FD", "#F9A8D4"],
		"unlock": {"stat": "top_score_any", "goal": 1500, "label": "Score 1,500 in one game"},
	},
	"ember": {
		"name": "Ember",
		"bg": "#110A0A", "surface": "#1C1212", "surface2": "#281A19", "cell": "#352321",
		"text": "#FBF1EE", "text2": "#AA918B", "accent": "#FF9F6E", "accent2": "#FFC857",
		"accent3": "#FB7185", "warm": "#FFC857", "error": "#FF5D73",
		"blocks": ["#FF9F6E", "#FFC857", "#F87171", "#FB7185", "#FDBA74", "#FCD34D", "#E879F9"],
		"unlock": {"stat": "lines_cleared", "goal": 150, "label": "Clear 150 lines"},
	},
	"nebula": {
		"name": "Nebula",
		"bg": "#0B0816", "surface": "#15102A", "surface2": "#1E1838", "cell": "#2A2248",
		"text": "#F5F3FF", "text2": "#9B92B8", "accent": "#C084FC", "accent2": "#818CF8",
		"accent3": "#67E8F9", "warm": "#FDE68A", "error": "#FF7188",
		"blocks": ["#C084FC", "#818CF8", "#67E8F9", "#F0ABFC", "#A5B4FC", "#F9A8D4", "#7DD3FC"],
		"unlock": {"stat": "games_completed", "goal": 10, "label": "Finish 10 games"},
	},
}
const THEME_ORDER := ["midnight", "aurora", "ember", "nebula"]

const BLOCK_STYLES := {
	"gem": {"name": "Gem", "unlock": {}},
	"flat": {"name": "Flat", "unlock": {}},
	"glass": {"name": "Glass", "unlock": {"stat": "best_combo", "goal": 4, "label": "Reach a x4 combo"}},
	"neon": {"name": "Neon", "unlock": {"stat": "top_score_any", "goal": 4000, "label": "Score 4,000 in one game"}},
}
const STYLE_ORDER := ["gem", "flat", "glass", "neon"]

## Block colour sets cycled through on every perfect clear. Variant 0 is the
## active board theme's own palette; the rest are these, in order.
const BLOCK_PALETTES := [
	{"name": "Sunset", "blocks": ["#FF8A65", "#FFB74D", "#FFD54F", "#F06292", "#BA68C8", "#FF7043", "#F48FB1"]},
	{"name": "Ocean", "blocks": ["#4FC3F7", "#4DD0E1", "#4DB6AC", "#7986CB", "#64B5F6", "#80DEEA", "#9FA8DA"]},
	{"name": "Candy", "blocks": ["#F9A8D4", "#C4B5FD", "#A7F3D0", "#FDE68A", "#93C5FD", "#FCA5A5", "#D8B4FE"]},
	{"name": "Forest", "blocks": ["#86EFAC", "#4ADE80", "#BEF264", "#FCD34D", "#5EEAD4", "#A3E635", "#FDBA74"]},
	{"name": "Neon Pop", "blocks": ["#22D3EE", "#E879F9", "#A3E635", "#FB7185", "#FACC15", "#818CF8", "#34D399"]},
]

const FONT_NAMES := ["Inter", "Roboto", "SF Pro Display", "Segoe UI", "Helvetica Neue", "Arial", "sans-serif"]

var font_regular: SystemFont
var font_bold: SystemFont
var font_title: FontVariation
var ui_theme: Theme = Theme.new()

var _palette: Dictionary = {}
var _block_colors: Array[Color] = []
var _theme_id := "midnight"
var _palette_variant := 0
var _theme_blocks: Array[Color] = []


func _ready() -> void:
	_create_fonts()
	var id: String = SaveManager.get_setting("theme")
	if not THEMES.has(id) or not is_unlocked("themes", id):
		id = "midnight"
	_apply(id)


func _create_fonts() -> void:
	font_regular = SystemFont.new()
	font_regular.font_names = PackedStringArray(FONT_NAMES)
	font_regular.font_weight = 400
	font_regular.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	font_bold = SystemFont.new()
	font_bold.font_names = PackedStringArray(FONT_NAMES)
	font_bold.font_weight = 700
	font_title = FontVariation.new()
	font_title.base_font = font_bold
	font_title.spacing_glyph = 3


func _apply(id: String) -> void:
	_theme_id = id
	var t: Dictionary = THEMES[id]
	_palette.clear()
	for key: String in t:
		if t[key] is String and String(t[key]).begins_with("#"):
			_palette[key] = Color(String(t[key]))
	_theme_blocks.clear()
	for hex: String in t["blocks"]:
		_theme_blocks.append(Color(hex))
	_refresh_block_colors()
	_build_ui_theme()


func _refresh_block_colors() -> void:
	_block_colors.clear()
	if _palette_variant <= 0:
		_block_colors.assign(_theme_blocks)
		return
	var pal: Dictionary = BLOCK_PALETTES[(_palette_variant - 1) % BLOCK_PALETTES.size()]
	for hex: String in pal["blocks"]:
		_block_colors.append(Color(hex))


## Selects the block palette for the current game (0 = the theme's own).
func set_palette_variant(variant: int) -> void:
	variant = maxi(variant, 0)
	if variant == _palette_variant:
		return
	_palette_variant = variant
	_refresh_block_colors()
	palette_changed.emit()


func palette_variant() -> int:
	return _palette_variant


func palette_name(variant: int) -> String:
	if variant <= 0:
		return THEMES[_theme_id]["name"]
	return BLOCK_PALETTES[(variant - 1) % BLOCK_PALETTES.size()]["name"]


func color(key: String) -> Color:
	return _palette.get(key, Color.MAGENTA)


func block_color(index: int) -> Color:
	if _block_colors.is_empty():
		return Color.WHITE
	return _block_colors[posmod(index, _block_colors.size())]


func theme_id() -> String:
	return _theme_id


func block_style() -> String:
	var s: String = SaveManager.get_setting("block_style")
	return s if BLOCK_STYLES.has(s) else "gem"


func kind_table(kind: String) -> Dictionary:
	return THEMES if kind == "themes" else BLOCK_STYLES


func is_unlocked(kind: String, id: String) -> bool:
	return id in SaveManager.unlocked_list(kind)


func requirement(kind: String, id: String) -> Dictionary:
	return kind_table(kind).get(id, {}).get("unlock", {})


func set_theme(id: String) -> bool:
	if not THEMES.has(id) or not is_unlocked("themes", id):
		return false
	SaveManager.set_setting("theme", id)
	_apply(id)
	theme_changed.emit()
	return true


func set_block_style(id: String) -> bool:
	if not BLOCK_STYLES.has(id) or not is_unlocked("block_styles", id):
		return false
	SaveManager.set_setting("block_style", id)
	theme_changed.emit()
	return true


## Grants any theme or block style whose requirement is now met.
## Returns [{kind, id, name}] for the newly unlocked items.
func check_unlocks() -> Array:
	var gained: Array = []
	for kind: String in ["themes", "block_styles"]:
		var table := kind_table(kind)
		for id: String in table:
			var req: Dictionary = table[id]["unlock"]
			var met := req.is_empty() or SaveManager.stat(req["stat"]) >= int(req["goal"])
			if met and SaveManager.add_unlock(kind, id):
				gained.append({"kind": kind, "id": id, "name": table[id]["name"]})
	return gained


func _build_ui_theme() -> void:
	var t := ui_theme
	t.default_font = font_regular
	t.default_font_size = 18
	t.set_color("font_color", "Label", color("text"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color("surface2") if state != "pressed" else color("surface")
		sb.set_corner_radius_all(16)
		sb.anti_aliasing = true
		t.set_stylebox(state, "Button", sb)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", color("text"))
	t.set_color("font_hover_color", "Button", color("text"))
	t.set_color("font_pressed_color", "Button", color("text"))
	t.set_color("font_focus_color", "Button", color("text"))
	t.set_color("font_disabled_color", "Button", color("text2"))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(color("text2"), 0.35)
	grabber.set_corner_radius_all(3)
	grabber.content_margin_left = 3
	grabber.content_margin_right = 3
	var track := StyleBoxEmpty.new()
	track.content_margin_left = 3
	track.content_margin_right = 3
	t.set_stylebox("grabber", "VScrollBar", grabber)
	t.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	t.set_stylebox("grabber_pressed", "VScrollBar", grabber)
	t.set_stylebox("scroll", "VScrollBar", track)
