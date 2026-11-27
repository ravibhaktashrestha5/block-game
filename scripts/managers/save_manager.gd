extends Node
## Persists settings, statistics, unlocks, achievements and in-progress games
## to user://save.json. Everything is local; nothing leaves the device.

signal settings_changed(key: String, value: Variant)
signal data_reset

const SAVE_PATH := "user://save.json"

var store: SaveStore
var data: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	store = SaveStore.new(SAVE_PATH)
	data = store.load_data(defaults())


static func default_stats() -> Dictionary:
	return {
		"games_played": 0,
		"games_completed": 0,
		"blocks_placed": 0,
		"lines_cleared": 0,
		"best_combo": 0,
		"best_multi_clear": 0,
		"perfect_clears": 0,
		"total_score": 0,
		"top_score_any": 0,
		"daily_completed": 0,
		"daily_best_streak": 0,
	}


static func default_daily() -> Dictionary:
	return {"best": {}, "last_played": "", "streak": 0}


static func defaults() -> Dictionary:
	return {
		"version": 1,
		"best_score": 0,
		"settings": {
			"sound": true,
			"haptics": true,
			"theme": "midnight",
			"block_style": "gem",
		},
		"stats": default_stats(),
		"unlocks": {
			"themes": ["midnight"],
			"block_styles": ["gem", "flat"],
		},
		"achievements": {},
		"daily": default_daily(),
		"current_game": {"classic": {}, "daily": {}},
	}


func save() -> void:
	store.save_data(data)


# --- settings ---------------------------------------------------------------

func get_setting(key: String) -> Variant:
	return data["settings"].get(key, defaults()["settings"].get(key))


func set_setting(key: String, value: Variant) -> void:
	data["settings"][key] = value
	save()
	settings_changed.emit(key, value)


# --- stats ------------------------------------------------------------------

func stat(key: String) -> int:
	return int(data["stats"].get(key, 0))


func add_stat(key: String, amount: int) -> void:
	data["stats"][key] = maxi(0, stat(key) + amount)


## Raises a stat to value if it is higher. Returns true when it changed.
func set_stat_max(key: String, value: int) -> bool:
	if value > stat(key):
		data["stats"][key] = value
		return true
	return false


func best_score() -> int:
	return int(data.get("best_score", 0))


func set_best_score(value: int) -> void:
	data["best_score"] = value


func reset_statistics() -> void:
	data["stats"] = default_stats()
	data["best_score"] = 0
	data["daily"] = default_daily()
	save()
	data_reset.emit()


# --- unlocks / achievements ------------------------------------------------

func unlocked_list(kind: String) -> Array:
	return data["unlocks"].get(kind, [])


func add_unlock(kind: String, id: String) -> bool:
	var list: Array = data["unlocks"].get(kind, [])
	if id in list:
		return false
	list.append(id)
	data["unlocks"][kind] = list
	return true


func has_achievement(id: String) -> bool:
	return data["achievements"].has(id)


func grant_achievement(id: String) -> void:
	data["achievements"][id] = int(Time.get_unix_time_from_system())


# --- in-progress games -----------------------------------------------------

func saved_game(mode: String) -> Dictionary:
	var d: Variant = data["current_game"].get(mode, {})
	return d if d is Dictionary else {}


func store_game(mode: String, game: Dictionary) -> void:
	data["current_game"][mode] = game


func clear_game(mode: String) -> void:
	data["current_game"][mode] = {}


# --- daily -----------------------------------------------------------------

func daily_best(date: String) -> int:
	return int(data["daily"]["best"].get(date, 0))
