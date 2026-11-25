extends Control

const UiMotion = preload("res://src/ui/ui_motion.gd")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -360
	panel.offset_top = -160
	panel.offset_right = 360
	panel.offset_bottom = 160
	add_child(panel)
	UiMotion.play_panel_enter(panel)
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	var title := Label.new()
	title.text = "出撃準備（スタブ）"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	vb.add_child(title)
	var body := Label.new()
	body.text = "出撃準備（スタブ）\n次のマップ: %s" % GameFlow.current_map_id
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(body)
	var go := Button.new()
	go.text = "演習場へ"
	go.custom_minimum_size.y = 44
	go.pressed.connect(func():
		AudioManager.play_se("decide")
		GameFlow.on_prep_finished())
	vb.add_child(go)