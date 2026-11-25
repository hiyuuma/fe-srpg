extends Node
## S03/A02/B02: Chapter flow coordinator — full 16-map campaign:
## title → prologue → ch1..ch6 (academy base between chapters) →
## interlude → timeskip (F08) → ch7 → ch8..ch15 (field camp before each
## sortie; no forced academy returns during the war arc) → ending → END.
## Holds shared session state for UI layers; does not mutate Phase-2 logic classes.

enum Phase { TITLE, DIALOGUE, PREP, MAP, BASE, END }

signal phase_changed(phase: Phase)

## Campaign script. Each step advances the shared state machine.
## kinds: dialogue / map / base / timeskip / end
const SLICE_SCRIPT := [
	{"kind": "dialogue", "id": "prologue"},
	{"kind": "dialogue", "id": "prologue_intro"},
	{"kind": "map", "id": "prologue_training"},
	{"kind": "dialogue", "id": "prologue_outro"},
	{"kind": "base", "ap": "first"},
	{"kind": "dialogue", "id": "ch1_intro"},
	{"kind": "map", "id": "ch1"},
	{"kind": "dialogue", "id": "ch1_outro"},
	{"kind": "base", "ap": "academy"},
	{"kind": "dialogue", "id": "ch2_intro"},
	{"kind": "map", "id": "ch2"},
	{"kind": "dialogue", "id": "ch2_outro"},
	{"kind": "base", "ap": "academy"},
	{"kind": "dialogue", "id": "ch3_intro"},
	{"kind": "map", "id": "ch3"},
	{"kind": "dialogue", "id": "ch3_outro"},
	{"kind": "base", "ap": "academy"},
	{"kind": "dialogue", "id": "ch4_intro"},
	{"kind": "map", "id": "ch4"},
	{"kind": "dialogue", "id": "ch4_outro"},
	{"kind": "base", "ap": "academy"},
	{"kind": "dialogue", "id": "ch5_intro"},
	{"kind": "map", "id": "ch5"},
	{"kind": "dialogue", "id": "ch5_outro"},
	{"kind": "base", "ap": "academy"},
	{"kind": "dialogue", "id": "ch6_intro"},
	{"kind": "map", "id": "ch6"},
	{"kind": "dialogue", "id": "ch6_outro"},
	{"kind": "dialogue", "id": "interlude_intro"},
	{"kind": "timeskip"},
	{"kind": "dialogue", "id": "ch7_intro"},
	{"kind": "map", "id": "ch7"},
	{"kind": "dialogue", "id": "ch7_outro"},
	{"kind": "dialogue", "id": "ch8_intro"},
	{"kind": "base", "ap": "field_camp"},
	{"kind": "map", "id": "ch8"},
	{"kind": "dialogue", "id": "ch8_outro"},
	{"kind": "dialogue", "id": "ch9_intro"},
	{"kind": "base", "ap": "field_camp"},
	{"kind": "map", "id": "ch9"},
	{"kind": "dialogue", "id": "ch9_outro"},
	{"kind": "dialogue", "id": "ch10_intro"},
	{"kind": "base", "ap": "field_camp"},
	{"kind": "map", "id": "ch10"},
	{"kind": "dialogue", "id": "ch10_outro"},
	{"kind": "dialogue", "id": "ch11_intro"},
	{"kind": "base", "ap": "field_camp"},
	{"kind": "map", "id": "ch11"},
	{"kind": "dialogue", "id": "ch11_outro"},
	{"kind": "dialogue", "id": "ch12_intro"},
	{"kind": "base", "ap": "field_camp"},
	{"kind": "map", "id": "ch12"},
	{"kind": "dialogue", "id": "ch12_outro"},
	{"kind": "dialogue", "id": "ch13_intro"},
	{"kind": "base", "ap": "field_camp"},
	{"kind": "map", "id": "ch13"},
	{"kind": "dialogue", "id": "ch13_outro"},
	{"kind": "dialogue", "id": "ch14_intro"},
	{"kind": "base", "ap": "field_camp"},
	{"kind": "map", "id": "ch14"},
	{"kind": "dialogue", "id": "ch14_outro"},
	{"kind": "dialogue", "id": "ch15_intro"},
	{"kind": "base", "ap": "field_camp"},
	{"kind": "map", "id": "ch15"},
	{"kind": "dialogue", "id": "ch15_outro"},
	{"kind": "dialogue", "id": "ending"},
	{"kind": "end"},
]

const SAVE_PATH := "user://slice_save.json"
const SaveSlots = preload("res://src/ui/save_slots.gd")
const DIALOGUE_DIR := "res://data/dialogue/"
const MAP_DIR := "res://data/maps/"

var db: DataDB
var support: SupportSystem
var convos: SupportConversations
var save_system: SaveSystem
var chapter_id: String = "prologue"
var game_phase: String = "academy"
var flags: Dictionary = {}

# U07
var loss_mode: String = "classic"  # classic | casual
var rewinds_left: int = 3
var turn_snapshot: Dictionary = {}
var supports_state: Dictionary = {}

# S03 slice progression state
var step_index: int = 0
var current_dialogue_id: String = "prologue_intro"
var current_map_id: String = "prologue_training"
var current_base_kind: String = "first"
var roster: Dictionary = {}        # char_id -> Unit (persistent across maps)
var map_resume_state: Dictionary = {} # mid-map load payload (cleared after map screen reads)

const DialoguePlayer = preload("res://src/core/dialogue.gd")
const SupportSystem = preload("res://src/core/support.gd")
const SupportConversations = preload("res://src/core/support_conversations.gd")
const SaveSystem = preload("res://src/core/save_system.gd")

func _ready() -> void:
	db = DataDB.load_default()
	support = SupportSystem.new(db)
	convos = SupportConversations.new()
	save_system = SaveSystem.new(db)
	_load_meta_defaults()
	_change(Phase.TITLE)

func _load_meta_defaults() -> void:
	var meta: Dictionary = db.balance.get("meta", {})
	loss_mode = meta.get("loss_mode_default", "classic")
	rewinds_left = int(meta.get("rewind_per_chapter", 3))

func _change(p: Phase) -> void:
	phase_changed.emit(p)

## ----- slice script driver -----

func current_step() -> Dictionary:
	if step_index < SLICE_SCRIPT.size():
		return SLICE_SCRIPT[step_index]
	return {}

func dialogue_path(id: String) -> String:
	return DIALOGUE_DIR + id + ".json"

func map_path(id: String) -> String:
	return MAP_DIR + id + ".json"

## Advance one script step; skips non-interactive steps (timeskip).
func advance() -> void:
	var guard := 0
	while step_index < SLICE_SCRIPT.size() and guard < 64:
		guard += 1
		var step: Dictionary = SLICE_SCRIPT[step_index]
		step_index += 1
		match String(step.get("kind", "")):
			"dialogue":
				current_dialogue_id = step["id"]
				_save_boundary()
				_change(Phase.DIALOGUE)
				return
			"map":
				current_map_id = step["id"]
				chapter_id = String(step["id"])
				_save_boundary()
				_change(Phase.PREP)
				return
			"base":
				current_base_kind = step.get("ap", "academy")
				_change(Phase.BASE)
				return
			"timeskip":
				_apply_timeskip()
				continue
			"end":
				_save_boundary()
				_change(Phase.END)
				return
	_change(Phase.END)

func _apply_timeskip() -> void:
	var state := save_system.make_state(
		roster_units(), support.to_dict(), chapter_id, game_phase, flags)
	var war := save_system.timeskip(state)
	game_phase = "war"
	roster.clear()
	for u in SaveSystem.units_from_state(war):
		roster[u.id] = u
	support.from_dict(war.get("supports", {}))
	# resume AFTER the timeskip step (it must not be re-applied on load)
	_save_boundary(0)

func roster_units() -> Array:
	var out: Array = []
	for id in roster:
		out.append(roster[id])
	return out

## Persistent roster update after a map ends (player units only).
func capture_roster(units: Array) -> void:
	for u in units:
		if u.faction == "player":
			roster[u.id] = u

## Chapter-boundary save (F08 shape + slice step index).
func _save_boundary(back: int = 1) -> void:
	var state := save_system.make_state(
		roster_units(), support.to_dict(), chapter_id, game_phase, flags)
	# resume at the step we just entered (replay its dialogue/map intro)
	state["step"] = maxi(0, step_index - back)
	state["loss_mode"] = loss_mode
	state["read_supports"] = convos.to_dict()
	state["saved_at"] = Time.get_unix_time_from_system()
	if int(turn_snapshot.get("turn", -1)) >= 0:
		state["turn"] = int(turn_snapshot["turn"])
	save_system.save(SAVE_PATH, state)

func has_continue() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func begin_new_game() -> void:
	chapter_id = "prologue"
	game_phase = "academy"
	flags = {}
	support = SupportSystem.new(db)
	convos = SupportConversations.new()
	supports_state = {}
	roster = {}
	step_index = 0
	_load_meta_defaults()
	# fresh run starts from a clean save
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	advance()

func continue_game() -> bool:
	return load_from_slot(0)

func slot_path(index: int) -> String:
	if index < 0 or index >= SaveSlots.SLOT_PATHS.size():
		return ""
	return SaveSlots.SLOT_PATHS[index]

func save_metadata(index: int) -> Dictionary:
	var path := slot_path(index)
	if path.is_empty():
		return {"empty": true}
	return SaveSlots.read_metadata(save_system, path)

func save_manual_slot(index: int, map_extra: Dictionary) -> bool:
	if index <= 0 or index >= SaveSlots.SLOT_PATHS.size():
		return false
	var units: Array = map_extra.get("units", roster_units())
	var state := save_system.make_state(
		units, support.to_dict(), chapter_id, game_phase, flags)
	state["step"] = step_index
	state["loss_mode"] = loss_mode
	state["read_supports"] = convos.to_dict()
	state["saved_at"] = Time.get_unix_time_from_system()
	state["map_id"] = current_map_id
	state["resume"] = "map"
	state["turn"] = int(map_extra.get("turn", 0))
	state["turn_side"] = String(map_extra.get("turn_side", "player"))
	for k in map_extra:
		if k in ["units", "turn", "turn_side"]:
			continue
		state[k] = map_extra[k]
	return save_system.save(SaveSlots.SLOT_PATHS[index], state)

func load_from_slot(index: int) -> bool:
	var path := slot_path(index)
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var state := save_system.load_state(path)
	if state.is_empty():
		return false
	return _apply_loaded_state(state)

func _apply_loaded_state(state: Dictionary) -> bool:
	step_index = int(state.get("step", 0))
	chapter_id = String(state.get("chapter", "prologue"))
	game_phase = String(state.get("phase", "academy"))
	flags = state.get("flags", {})
	loss_mode = String(state.get("loss_mode", loss_mode))
	support.from_dict(state.get("supports", {}))
	convos.from_dict(state.get("read_supports", {}))
	roster.clear()
	for u in SaveSystem.units_from_state(state):
		roster[u.id] = u
	if String(state.get("resume", "")) == "map":
		current_map_id = String(state.get("map_id", current_map_id))
		map_resume_state = state.duplicate(true)
		_change(Phase.MAP)
		return true
	advance()
	return true

## ----- phase callbacks used by the screens -----

func on_dialogue_finished() -> void:
	advance()

func on_prep_finished() -> void:
	_change(Phase.MAP)

func on_map_victory(units: Array = []) -> void:
	capture_roster(units)
	advance()

func on_base_finished() -> void:
	advance()

func is_war_phase() -> bool:
	return game_phase == "war"

func on_end_continue() -> void:
	_change(Phase.TITLE)

func set_loss_mode(mode: String) -> void:
	if mode in ["classic", "casual"]:
		loss_mode = mode

func store_turn_snapshot(units: Array, extra: Dictionary = {}) -> void:
	if rewinds_left <= 0:
		return
	turn_snapshot = save_system.make_state(
		units, support.to_dict(), chapter_id, game_phase, flags
	)
	for k in extra:
		turn_snapshot[k] = extra[k]

func rewind_turn() -> Dictionary:
	if rewinds_left <= 0 or turn_snapshot.is_empty():
		return {}
	rewinds_left -= 1
	return turn_snapshot.duplicate(true)

func handle_unit_death(unit: Unit) -> String:
	## Returns "" if ok, or "lost" / "retreat" signal for UI.
	if loss_mode == "casual":
		return "retreat"
	return "lost"
