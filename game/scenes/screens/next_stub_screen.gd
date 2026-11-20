extends Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.offset_left = -300
	vb.offset_top = -80
	vb.offset_right = 300
	vb.offset_bottom = 80
	add_child(vb)
	var lbl := Label.new()
	lbl.text = "第1章（スタブ）\nスライスではタイトルへ戻ります。"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(lbl)
	var btn := Button.new()
	btn.text = "タイトルへ"
	btn.pressed.connect(func(): GameFlow.on_next_stub_continue())
	vb.add_child(btn)