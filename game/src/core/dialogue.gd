class_name DialoguePlayer
extends RefCounted
## Scenario playback logic (F06): advance / skip / auto / backlog.
## Data format (JSON):
##   {"id": str, "scenes": [
##      {"speaker": id, "expression": str, "text": str,
##       "bg": str?, "bgm": str?}, ...]}

var data: Dictionary = {}
var scenes: Array = []
var index: int = -1               # -1 = not started
var auto: bool = false
var backlog: Array = []           # every scene shown, for the log
var skipped: bool = false

static func load_file(path: String) -> DialoguePlayer:
	var p: DialoguePlayer = load("res://src/core/dialogue.gd").new()
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	p.load_string(f.get_as_text())
	return p

func load_string(json_text: String) -> void:
	var parsed = JSON.parse_string(json_text)
	assert(parsed is Dictionary, "dialogue JSON must be an object")
	data = parsed
	scenes = data.get("scenes", [])
	index = -1
	backlog = []
	skipped = false

func current() -> Dictionary:
	if index < 0 or index >= scenes.size():
		return {}
	return scenes[index]

func is_finished() -> bool:
	return skipped or index + 1 >= scenes.size()

## Advance one line. Returns the shown scene, or {} at end.
func next() -> Dictionary:
	if is_finished():
		return {}
	index += 1
	var s := current()
	if not s.is_empty():
		backlog.append(s)
	return s

func skip() -> void:
	skipped = true

func set_auto(v: bool) -> void:
	auto = v

func remaining() -> int:
	return maxi(0, scenes.size() - maxi(index, 0) - (0 if index < 0 else 1)) if not skipped else 0
