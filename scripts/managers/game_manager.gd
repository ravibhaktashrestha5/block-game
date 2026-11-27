extends Node
## Creates and resumes game sessions and turns game events into persistent
## statistics, best scores, daily records, achievements and unlocks.

signal achievement_unlocked(id: String)
signal item_unlocked(kind: String, id: String, item_name: String)


func new_session(mode: String) -> GameSession:
	# A finished game still sitting in the slot is counted before it is replaced.
	var old := _load_saved(mode)
	if old != null and old.is_over:
		finalize(old)
	var s := GameSession.new()
	if mode == GameSession.MODE_DAILY:
		var d := DateUtils.today()
		s.start(mode, DateUtils.seed_for(d), d)
		s.best_at_start = SaveManager.daily_best(d)
	else:
		s.start(GameSession.MODE_CLASSIC)
		s.best_at_start = SaveManager.best_score()
	SaveManager.clear_game(mode)
	SaveManager.save()
	return s


## Returns the saved in-progress game for mode, or null if there is none.
func resume_session(mode: String) -> GameSession:
	var s := _load_saved(mode)
	if s == null:
		return null
	if s.is_over:
		finalize(s)
		return null
	return s


func has_saved_game(mode: String) -> bool:
	var d := SaveManager.saved_game(mode)
	if d.is_empty() or bool(d.get("is_over", false)):
		return false
	if mode == GameSession.MODE_DAILY and String(d.get("daily_date", "")) != DateUtils.today():
		return false
	return true


func _load_saved(mode: String) -> GameSession:
	var d := SaveManager.saved_game(mode)
	if d.is_empty():
		return null
	var s := GameSession.from_dict(d)
	if s == null:
		SaveManager.clear_game(mode)
		return null
	if mode == GameSession.MODE_DAILY and s.daily_date != DateUtils.today():
		if s.is_over:
			finalize(s)
		SaveManager.clear_game(mode)
		return null
	return s


func save_session(s: GameSession) -> void:
	if s == null or s.finalized:
		return
	if s.moves == 0 and not s.is_over:
		SaveManager.clear_game(s.mode)
	else:
		SaveManager.store_game(s.mode, s.to_dict())
	SaveManager.save()


## Called after every successful placement.
func record_move(s: GameSession, r: Dictionary) -> void:
	if not s.counted_played:
		s.counted_played = true
		SaveManager.add_stat("games_played", 1)
	SaveManager.add_stat("blocks_placed", int(r["blocks"]))
	SaveManager.add_stat("lines_cleared", int(r["lines"]))
	if r["perfect"]:
		SaveManager.add_stat("perfect_clears", 1)
	SaveManager.set_stat_max("best_combo", int(r["combo"]))
	SaveManager.set_stat_max("best_multi_clear", int(r["lines"]))
	SaveManager.set_stat_max("top_score_any", s.score())
	if s.mode == GameSession.MODE_CLASSIC and s.score() > SaveManager.best_score():
		SaveManager.set_best_score(s.score())
	if s.mode == GameSession.MODE_DAILY and s.score() > SaveManager.daily_best(s.daily_date):
		SaveManager.data["daily"]["best"][s.daily_date] = s.score()
	SaveManager.store_game(s.mode, s.to_dict())
	check_progress()
	SaveManager.save()


## Rolls back per-move stats after an undo.
func record_undo(s: GameSession, deltas: Dictionary) -> void:
	SaveManager.add_stat("blocks_placed", -int(deltas.get("blocks", 0)))
	SaveManager.add_stat("lines_cleared", -int(deltas.get("lines", 0)))
	SaveManager.add_stat("perfect_clears", -int(deltas.get("perfect", 0)))
	save_session(s)


## Counts a finished game once: completion stats, daily record and streak.
func finalize(s: GameSession) -> void:
	if s == null or s.finalized:
		return
	s.finalized = true
	if s.moves > 0 or s.counted_played:
		SaveManager.add_stat("games_completed", 1)
		SaveManager.add_stat("total_score", s.score())
		SaveManager.set_stat_max("top_score_any", s.score())
		if s.mode == GameSession.MODE_DAILY and s.daily_date != "":
			_record_daily(s)
	SaveManager.clear_game(s.mode)
	check_progress()
	SaveManager.save()


## A restarted or abandoned game: progress was already counted move by move.
func abandon(s: GameSession) -> void:
	if s == null:
		return
	if s.is_over:
		finalize(s)
		return
	s.finalized = true
	SaveManager.clear_game(s.mode)
	SaveManager.save()


func _record_daily(s: GameSession) -> void:
	var daily: Dictionary = SaveManager.data["daily"]
	var best: Dictionary = daily["best"]
	best[s.daily_date] = maxi(int(best.get(s.daily_date, 0)), s.score())
	var last: String = daily["last_played"]
	if last != s.daily_date:
		if last == DateUtils.previous_day(s.daily_date):
			daily["streak"] = int(daily["streak"]) + 1
		else:
			daily["streak"] = 1
		daily["last_played"] = s.daily_date
	SaveManager.add_stat("daily_completed", 1)
	SaveManager.set_stat_max("daily_best_streak", int(daily["streak"]))


func daily_streak() -> int:
	var daily: Dictionary = SaveManager.data["daily"]
	var last: String = daily["last_played"]
	var today := DateUtils.today()
	if last == today or last == DateUtils.previous_day(today):
		return int(daily["streak"])
	return 0


## Grants achievements and unlocks whose goals are met. Emits signals for each.
func check_progress() -> void:
	for a: Dictionary in AchievementData.LIST:
		var id: String = a["id"]
		if not SaveManager.has_achievement(id) and SaveManager.stat(a["stat"]) >= int(a["goal"]):
			SaveManager.grant_achievement(id)
			achievement_unlocked.emit(id)
	for item: Dictionary in ThemeManager.check_unlocks():
		item_unlocked.emit(item["kind"], item["id"], item["name"])


func achievement_count() -> int:
	return SaveManager.data["achievements"].size()
