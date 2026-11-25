extends Node
## Tracks which dialogue lines were already seen (for skip-read on auto-advance).

const SAVE_PATH := "user://dialogue_read.json"

var seen: Dictionary = {}  # key -> true

func _ready() -> void:
	_load()

func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		seen = parsed

func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(seen))

func line_key(dialogue_id: String, index: int) -> String:
	return "%s:%d" % [dialogue_id, index]

func is_seen(dialogue_id: String, index: int) -> bool:
	return seen.get(line_key(dialogue_id, index), false)

func mark_seen(dialogue_id: String, index: int) -> void:
	seen[line_key(dialogue_id, index)] = true
	_save()

func clear_dialogue(dialogue_id: String) -> void:
	var prefix := dialogue_id + ":"
	var drop: Array = []
	for k in seen:
		if String(k).begins_with(prefix):
			drop.append(k)
	for k in drop:
		seen.erase(k)
	_save()