extends Window
## U07: loss mode + rewind count display (values stored on GameFlow).

func _ready() -> void:
	title = "設定"
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 12
	vb.offset_top = 12
	vb.offset_right = -12
	vb.offset_bottom = -12
	add_child(vb)
	var loss := OptionButton.new()
	loss.add_item("クラシック（死亡＝ロスト）", 0)
	loss.add_item("カジュアル（撤退）", 1)
	loss.select(0 if GameFlow.loss_mode == "classic" else 1)
	loss.item_selected.connect(func(i: int):
		GameFlow.set_loss_mode("classic" if i == 0 else "casual"))
	vb.add_child(Label.new())
	vb.get_child(vb.get_child_count() - 1).text = "ロストモード"
	vb.add_child(loss)
	var rw := Label.new()
	rw.text = "巻き戻し残り（章ごと）: %d" % GameFlow.rewinds_left
	vb.add_child(rw)
	var hint := Label.new()
	hint.text = "マップ画面でターン開始時のスナップショットへ復帰できます。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hint)
	var close := Button.new()
	close.text = "閉じる"
	close.pressed.connect(queue_free)
	vb.add_child(close)