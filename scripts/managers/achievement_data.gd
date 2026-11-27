class_name AchievementData
extends RefCounted
## Achievement definitions. Each is unlocked when a saved stat reaches its goal.

const LIST: Array = [
	{"id": "first_clear", "title": "First Clear", "desc": "Clear your first line.", "stat": "lines_cleared", "goal": 1},
	{"id": "line_100", "title": "Line Worker", "desc": "Clear 100 lines in total.", "stat": "lines_cleared", "goal": 100},
	{"id": "line_1000", "title": "Demolition Expert", "desc": "Clear 1,000 lines in total.", "stat": "lines_cleared", "goal": 1000},
	{"id": "blocks_1000", "title": "Builder", "desc": "Place 1,000 blocks.", "stat": "blocks_placed", "goal": 1000},
	{"id": "combo_3", "title": "Chain Reaction", "desc": "Reach a x3 combo.", "stat": "best_combo", "goal": 3},
	{"id": "combo_6", "title": "Unstoppable", "desc": "Reach a x6 combo.", "stat": "best_combo", "goal": 6},
	{"id": "multi_3", "title": "Triple Threat", "desc": "Clear 3 lines with one piece.", "stat": "best_multi_clear", "goal": 3},
	{"id": "perfect", "title": "Clean Slate", "desc": "Clear the entire board.", "stat": "perfect_clears", "goal": 1},
	{"id": "score_1000", "title": "Getting Started", "desc": "Score 1,000 points in one game.", "stat": "top_score_any", "goal": 1000},
	{"id": "score_5000", "title": "High Flyer", "desc": "Score 5,000 points in one game.", "stat": "top_score_any", "goal": 5000},
	{"id": "score_10000", "title": "Grandmaster", "desc": "Score 10,000 points in one game.", "stat": "top_score_any", "goal": 10000},
	{"id": "games_10", "title": "Regular", "desc": "Finish 10 games.", "stat": "games_completed", "goal": 10},
	{"id": "daily_1", "title": "Daily Player", "desc": "Finish a daily challenge.", "stat": "daily_completed", "goal": 1},
	{"id": "daily_streak_7", "title": "Dedicated", "desc": "Play the daily challenge 7 days in a row.", "stat": "daily_best_streak", "goal": 7},
]


static func find(id: String) -> Dictionary:
	for a: Dictionary in LIST:
		if a["id"] == id:
			return a
	return {}
