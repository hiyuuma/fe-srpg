extends Node
## U01: Chapter flow coordinator — title → dialogue → prep → map → base → next stub.
## Holds shared session state for UI layers; does not mutate Phase-2 logic classes.

enum Phase { TITLE, DIALOGUE, PREP, MAP, BASE, NEXT_STUB }

signal phase_changed(phase: Phase)

var db: DataDB
var support: SupportSystem
var save_system: SaveSystem
var chapter_id: String = "prologue"
var game_phase: String = "academy"
var flags: Dictionary = {}

# U07
var loss_mode: String = "classic"  # classic | casual
var rewinds_left: int = 3
var turn_snapshot: Dictionary = {}
var supports_state: Dictionary = {}

const DialoguePlayer = preload("res://src/core/dialogue.gd")
const SupportSystem = preload("res://src/core/support.gd")
const SaveSystem = preload("res://src/core/save_system.gd")

func _ready() -> void:
	db = DataDB.load_default()
	support = SupportSystem.new(db)
	save_system = SaveSystem.new(db)
	_load_meta_defaults()
	_change(Phase.TITLE)

func _load_meta_defaults() -> void:
	var meta: Dictionary = db.balance.get("meta", {})
	loss_mode = meta.get("loss_mode_default", "classic")
	rewinds_left = int(meta.get("rewind_per_chapter", 3))

func _change(p: Phase) -> void:
	phase_changed.emit(p)

func begin_new_game() -> void:
	chapter_id = "prologue"
	game_phase = "academy"
	flags = {}
	support = SupportSystem.new(db)
	supports_state = {}
	_load_meta_defaults()
	_change(Phase.DIALOGUE)

func on_dialogue_finished() -> void:
	_change(Phase.PREP)

func on_prep_finished() -> void:
	_change(Phase.MAP)

func on_map_victory() -> void:
	_change(Phase.BASE)

func on_base_finished() -> void:
	_change(Phase.NEXT_STUB)

func on_next_stub_continue() -> void:
	# Slice: loop back to title for demo; real game would load next chapter.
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