extends Control
## S03: slice-complete screen (end of the vertical slice script).

const UiMotion = preload("res://src/ui/ui_motion.gd")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.offset_left = -300
	vb.offset_top = -80
	vb.offset_right = 300
	vb.offset_bottom = 80
	add_child(vb)
	UiMotion.play_panel_enter(vb)
	var lbl := Label.new()
	lbl.text = "完走おめでとうございます\n序章〜第15章＋エンディングまで走破しました。\n——再建が始まったルヴェンの白橋へ。"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(lbl)
	var btn := Button.new()
	btn.text = "タイトルへ"
	btn.pressed.connect(func(): GameFlow.on_end_continue())
	vb.add_child(btn)
