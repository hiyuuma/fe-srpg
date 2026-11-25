extends Control

const SaveLoadPanel = preload("res://scenes/screens/save_load_panel.gd")
const UiMotion = preload("res://src/ui/ui_motion.gd")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art_path := "res://assets/title-key-art.png"
	if ResourceLoader.exists(art_path):
		var bg := TextureRect.new()
		bg.texture = load(art_path)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	else:
		var fb := ColorRect.new()
		fb.color = Color(0.08, 0.1, 0.14)
		fb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(fb)
	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.04, 0.08, 0.55)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var side := VBoxContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	side.offset_left = 80
	side.offset_top = -200
	side.offset_right = 520
	side.offset_bottom = 200
	side.add_theme_constant_override("separation", 18)
	add_child(side)
	var logo := Label.new()
	logo.text = "蒼天と灰の士官学校"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	logo.add_theme_font_size_override("font_size", 48)
	logo.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	side.add_child(logo)
	var sub := Label.new()
	sub.text = "— オルテア戦記 —"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub.add_theme_font_size_override("font_size", 26)
	sub.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
	side.add_child(sub)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 10)
	side.add_child(menu)
	var start := Button.new()
	start.text = "はじめから"
	start.custom_minimum_size = Vector2(280, 48)
	start.pressed.connect(func():
		AudioManager.play_se("decide")
		GameFlow.begin_new_game())
	menu.add_child(start)
	var cont := Button.new()
	cont.text = _continue_label()
	cont.custom_minimum_size = Vector2(320, 56)
	cont.disabled = not GameFlow.has_continue()
	cont.pressed.connect(func():
		AudioManager.play_se("decide")
		GameFlow.continue_game())
	menu.add_child(cont)
	var load_btn := Button.new()
	load_btn.text = "ロード"
	load_btn.custom_minimum_size = Vector2(280, 48)
	load_btn.pressed.connect(_open_load)
	menu.add_child(load_btn)
	var settings := Button.new()
	settings.text = "設定"
	settings.custom_minimum_size = Vector2(280, 48)
	settings.pressed.connect(func():
		AudioManager.play_se("decide")
		_open_settings())
	menu.add_child(settings)
	UiMotion.play_panel_enter(side, false)

func _continue_label() -> String:
	var meta := GameFlow.save_metadata(0)
	if bool(meta.get("empty", true)):
		return "つづきから（章区切りセーブ）"
	return "つづきから — %s" % meta.get("chapter", "")

func _open_load() -> void:
	AudioManager.play_se("decide")
	var dlg := SaveLoadPanel.new()
	dlg.is_save = false
	dlg.slot_picked.connect(func(i: int): GameFlow.load_from_slot(i))
	add_child(dlg)

func _open_settings() -> void:
	var dlg := preload("res://scenes/screens/settings_panel.gd").new()
	add_child(dlg)
	dlg.popup_centered()