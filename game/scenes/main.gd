extends Control
## Root viewport host — swaps full-screen UI children per GameFlow phase.

@onready var host: Control = $Host

var screens: Dictionary = {}

const TitleScreen = preload("res://scenes/screens/title_screen.gd")
const PrepStubScreen = preload("res://scenes/screens/prep_stub_screen.gd")
const DialogueScreen = preload("res://scenes/screens/dialogue_screen.gd")
const MapScreen = preload("res://scenes/screens/map_screen.gd")
const BaseCampScreen = preload("res://scenes/screens/base_camp_screen.gd")
const NextStubScreen = preload("res://scenes/screens/next_stub_screen.gd")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameFlow.phase_changed.connect(_on_phase)
	_on_phase(GameFlow.Phase.TITLE)

func _on_phase(phase: int) -> void:
	for c in host.get_children():
		c.queue_free()
	var scr: Control
	match phase:
		GameFlow.Phase.TITLE:
			scr = TitleScreen.new()
		GameFlow.Phase.DIALOGUE:
			scr = DialogueScreen.new()
		GameFlow.Phase.PREP:
			scr = PrepStubScreen.new()
		GameFlow.Phase.MAP:
			scr = MapScreen.new()
		GameFlow.Phase.BASE:
			scr = BaseCampScreen.new()
		GameFlow.Phase.NEXT_STUB:
			scr = NextStubScreen.new()
		_:
			scr = TitleScreen.new()
	scr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(scr)