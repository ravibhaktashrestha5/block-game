extends Control
## Achievement list with progress bars.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := UIKit.screen_column(self, 20.0, 12.0, 12.0, 14)
	col.add_child(UIKit.header("Achievements", func() -> void: UIManager.goto("menu")))
	col.add_child(UIKit.label("%d of %d unlocked" % [GameManager.achievement_count(), AchievementData.LIST.size()], 14, "text2", true, HORIZONTAL_ALIGNMENT_CENTER))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(UIKit.scroll_pad(body))
	for a: Dictionary in AchievementData.LIST:
		body.add_child(_row(a))


func _row(a: Dictionary) -> Control:
	var done := SaveManager.has_achievement(a["id"])
	var goal := int(a["goal"])
	var value := mini(SaveManager.stat(a["stat"]), goal)
	var c := UIKit.card("surface", 18.0, 14.0, "accent3" if done else "surface2")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	c.add_child(row)
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(46, 46)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var badge_col := ThemeManager.color("warm") if done else ThemeManager.color("cell")
	badge.add_theme_stylebox_override("panel", UIKit.style(Color(badge_col, 0.18 if done else 0.6), 14))
	var glyph := IconGlyph.new("trophy" if done else "lock", "warm" if done else "text2", 22.0)
	glyph.fill_ratio = 0.5
	badge.add_child(glyph)
	row.add_child(badge)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 2)
	row.add_child(texts)
	texts.add_child(UIKit.label(a["title"], 17, "text" if done else "text", true))
	var desc := UIKit.label(a["desc"], 13, "text2")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(desc)
	if not done and goal > 1:
		var bar := ProgressBar.new()
		bar.max_value = goal
		bar.value = value
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 6)
		bar.add_theme_stylebox_override("background", UIKit.style(ThemeManager.color("cell"), 3))
		bar.add_theme_stylebox_override("fill", UIKit.style(ThemeManager.color("accent"), 3))
		texts.add_child(UIKit.spacer(2))
		texts.add_child(bar)
		texts.add_child(UIKit.label("%s / %s" % [UIKit.fmt(value), UIKit.fmt(goal)], 11, "text2"))
	return c
