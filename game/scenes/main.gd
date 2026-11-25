extends Control
## Root viewport host — swaps full-screen UI children per GameFlow phase.

const UiMotion = preload("res://src/ui/ui_motion.gd")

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
	var swap := func() -> void:
		for c in host.get_children():
			c.queue_free()
		var scr: Control
		match phase:
			GameFlow.Phase.TITLE:
				scr = TitleScreen.new()
				AudioManager.play_bgm(AudioManager.BgmKind.TITLE)
			GameFlow.Phase.DIALOGUE:
				scr = DialogueScreen.new()
				AudioManager.play_bgm(AudioManager.BgmKind.CALM)
			GameFlow.Phase.PREP:
				scr = PrepStubScreen.new()
				AudioManager.play_bgm(AudioManager.BgmKind.BATTLE)
			GameFlow.Phase.MAP:
				scr = MapScreen.new()
			GameFlow.Phase.BASE:
				scr = BaseCampScreen.new()
				var kind := AudioManager.BgmKind.CAMP
				if GameFlow.current_base_kind == "academy":
					kind = AudioManager.BgmKind.CALM
				AudioManager.play_bgm(kind)
			GameFlow.Phase.END:
				scr = NextStubScreen.new()
				AudioManager.play_bgm(AudioManager.BgmKind.CALM)
			_:
				scr = TitleScreen.new()
		scr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		host.add_child(scr)
		UiMotion.wire_buttons_in(scr)
		call_deferred("_enter_active_screen")
	if host.get_child_count() == 0:
		swap.call()
	else:
		var on_done := func():
			_enter_active_screen()
		ScreenFade.transition_finished.connect(on_done, CONNECT_ONE_SHOT)
		ScreenFade.fade_out_and_in(swap)

func _enter_active_screen() -> void:
	if host.get_child_count() == 0:
		return
	var scr: Control = host.get_child(0)
	UiMotion.play_screen_enter(scr)