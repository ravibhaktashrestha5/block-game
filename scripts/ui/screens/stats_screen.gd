extends Control
## Statistics overview.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := UIKit.screen_column(self, 20.0, 12.0, 12.0, 14)
	col.add_child(UIKit.header("Statistics", func() -> void: UIManager.goto("menu")))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(UIKit.scroll_pad(body))

	var completed := SaveManager.stat("games_completed")
	var avg := 0
	if completed > 0:
		avg = roundi(float(SaveManager.stat("total_score")) / completed)

	var hero := UIKit.card("surface", 22.0, 18.0, "surface2")
	var hero_col := VBoxContainer.new()
	hero_col.add_theme_constant_override("separation", 2)
	hero.add_child(hero_col)
	hero_col.add_child(UIKit.section_label("Highest score"))
	hero_col.add_child(UIKit.label(UIKit.fmt(maxi(SaveManager.stat("top_score_any"), SaveManager.best_score())), 40, "text", true))
	hero_col.add_child(UIKit.label("Classic best %s" % UIKit.fmt(SaveManager.best_score()), 13, "text2"))
	body.add_child(hero)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	var items := [
		["Games played", SaveManager.stat("games_played"), "accent"],
		["Games completed", completed, "accent"],
		["Blocks placed", SaveManager.stat("blocks_placed"), "accent2"],
		["Lines cleared", SaveManager.stat("lines_cleared"), "accent2"],
		["Best combo", SaveManager.stat("best_combo"), "accent3"],
		["Most lines at once", SaveManager.stat("best_multi_clear"), "accent3"],
		["Perfect clears", SaveManager.stat("perfect_clears"), "warm"],
		["Average score", avg, "warm"],
		["Dailies finished", SaveManager.stat("daily_completed"), "accent"],
		["Best daily streak", SaveManager.stat("daily_best_streak"), "accent"],
	]
	for item: Array in items:
		grid.add_child(_stat_card(item[0], int(item[1]), item[2]))

	var ach := UIKit.label("Achievements: %d / %d" % [GameManager.achievement_count(), AchievementData.LIST.size()], 14, "text2", true, HORIZONTAL_ALIGNMENT_CENTER)
	body.add_child(ach)


func _stat_card(title: String, value: int, accent: String) -> Control:
	var c := UIKit.card("surface", 18.0, 14.0, "surface2")
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	c.add_child(v)
	var bar := ColorRect.new()
	bar.color = ThemeManager.color(accent)
	bar.custom_minimum_size = Vector2(18, 3)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(bar)
	v.add_child(UIKit.spacer(4))
	v.add_child(UIKit.label(UIKit.fmt(value), 26, "text", true))
	var l := UIKit.label(title, 12, "text2", true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	return c
