extends Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.1, 0.14)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := VBoxContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.offset_left = -280
	center.offset_top = -120
	center.offset_right = 280
	center.offset_bottom = 120
	add_child(center)
	var logo := Label.new()
	logo.text = "蒼天と灰の士官学校"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_size_override("font_size", 42)
	center.add_child(logo)
	var sub := Label.new()
	sub.text = "— オルテア戦記 —"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 28)
	center.add_child(sub)
	var start := Button.new()
	start.text = "はじめから（序章）"
	start.custom_minimum_size.y = 44
	start.pressed.connect(func(): GameFlow.begin_new_game())
	center.add_child(start)
	var cont := Button.new()
	cont.text = "つづきから（章区切りセーブ）"
	cont.custom_minimum_size.y = 44
	cont.disabled = not GameFlow.has_continue()
	cont.pressed.connect(func(): GameFlow.continue_game())
	center.add_child(cont)
	var settings := Button.new()
	settings.text = "設定（ロスト／巻き戻し）"
	settings.custom_minimum_size.y = 44
	settings.pressed.connect(_open_settings)
	center.add_child(settings)

func _open_settings() -> void:
	var dlg := preload("res://scenes/screens/settings_panel.gd").new()
	add_child(dlg)
	dlg.popup_centered()