extends RefCounted
## Save slot paths and human-readable metadata (optional fields; old saves still load).

const SLOT_PATHS := [
	"user://slice_save.json",
	"user://manual_save_1.json",
	"user://manual_save_2.json",
]

const CHAPTER_TITLES := {
	"prologue": "序章",
	"prologue_training": "序章・演習",
	"ch1": "第1章",
	"ch2": "第2章",
	"ch3": "第3章",
	"ch4": "第4章",
	"ch5": "第5章",
	"ch6": "第6章",
	"ch7": "第7章",
	"ch8": "第8章",
	"ch9": "第9章",
	"ch10": "第10章",
	"ch11": "第11章",
	"ch12": "第12章",
	"ch13": "第13章",
	"ch14": "第14章",
	"ch15": "第15章",
}

static func slot_label(index: int) -> String:
	match index:
		0: return "章区切りセーブ"
		1: return "スロット 2"
		2: return "スロット 3"
		_: return "スロット %d" % (index + 1)

static func chapter_title(chapter_id: String) -> String:
	return CHAPTER_TITLES.get(chapter_id, chapter_id)

static func format_saved_at(unix: int) -> String:
	if unix <= 0:
		return "—"
	var dt := Time.get_datetime_dict_from_unix_time(unix)
	return "%04d/%02d/%02d %02d:%02d" % [dt.year, dt.month, dt.day, dt.hour, dt.minute]

static func describe_save(state: Dictionary) -> Dictionary:
	if state.is_empty():
		return {"empty": true, "title": "（空）", "chapter": "", "when": "", "turn": ""}
	var ch := chapter_title(String(state.get("chapter", "？")))
	var when := format_saved_at(int(state.get("saved_at", 0)))
	var turn_n := int(state.get("turn", -1))
	var turn := "ターン %d" % turn_n if turn_n >= 0 else "ターン —"
	return {
		"empty": false,
		"title": ch,
		"chapter": ch,
		"when": when,
		"turn": turn,
		"resume_map": String(state.get("resume", "")) == "map",
	}

static func read_metadata(save_sys, path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"empty": true}
	var state: Dictionary = save_sys.load_state(path)
	return describe_save(state)