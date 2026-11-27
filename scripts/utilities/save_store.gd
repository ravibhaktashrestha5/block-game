class_name SaveStore
extends RefCounted
## Reads and writes a JSON save file and merges it onto default values.
## Writes go to a temporary file first and are then moved into place, so a
## crash mid-write never leaves a half-written save behind.

var path: String


func _init(file_path: String = "user://save.json") -> void:
	path = file_path


func load_data(defaults: Dictionary) -> Dictionary:
	var result: Dictionary = defaults.duplicate(true)
	var source := path
	if not FileAccess.file_exists(source):
		source = path + ".tmp"
		if not FileAccess.file_exists(source):
			return result
	var text := FileAccess.get_file_as_string(source)
	if text.is_empty():
		return result
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SaveStore: save file is unreadable, using defaults")
		return result
	return merge(result, parsed)


func save_data(data: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SaveStore: cannot write %s (%s)" % [tmp, FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	var abs_path := ProjectSettings.globalize_path(path)
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_path)
	return DirAccess.rename_absolute(abs_tmp, abs_path) == OK


func delete() -> void:
	for p in [path, path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Recursively merges loaded values onto base. JSON numbers come back as
## floats, so values are converted to the type of the default when possible.
static func merge(base: Dictionary, loaded: Dictionary) -> Dictionary:
	for key: Variant in loaded:
		var value: Variant = loaded[key]
		if not base.has(key):
			base[key] = value
			continue
		var current: Variant = base[key]
		match typeof(current):
			TYPE_DICTIONARY:
				if typeof(value) == TYPE_DICTIONARY:
					base[key] = merge(current, value)
			TYPE_INT:
				if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
					base[key] = int(value)
			TYPE_FLOAT:
				if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
					base[key] = float(value)
			_:
				if typeof(value) == typeof(current):
					base[key] = value
	return base
