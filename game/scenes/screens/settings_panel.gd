extends Window
## Loss mode, rewind, text speed, BGM/SE volume.

const UiMotion = preload("res://src/ui/ui_motion.gd")

func _ready() -> void:
	title = "設定"
	min_size = Vector2i(440, 480)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 12
	vb.offset_top = 12
	vb.offset_right = -12
	vb.offset_bottom = -12
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)
	var loss := OptionButton.new()
	loss.add_item("クラシック（死亡＝ロスト）", 0)
	loss.add_item("カジュアル（撤退）", 1)
	loss.select(0 if GameFlow.loss_mode == "classic" else 1)
	loss.item_selected.connect(func(i: int):
		GameFlow.set_loss_mode("classic" if i == 0 else "casual")
		AudioManager.play_se("cursor"))
	vb.add_child(_caption("ロストモード"))
	vb.add_child(loss)
	var rw := Label.new()
	rw.text = "巻き戻し残り（章ごと）: %d" % GameFlow.rewinds_left
	vb.add_child(rw)
	vb.add_child(_caption("文字送り速度"))
	vb.add_child(_slider_row(0.5, 2.0, GameSettings.text_speed, func(v: float):
		GameSettings.text_speed = v
		GameSettings.save()))
	vb.add_child(_caption("BGM 音量"))
	vb.add_child(_slider_row(0.0, 1.0, GameSettings.bgm_volume, func(v: float):
		GameSettings.bgm_volume = v
		GameSettings.save()))
	vb.add_child(_caption("SE 音量"))
	vb.add_child(_slider_row(0.0, 1.0, GameSettings.se_volume, func(v: float):
		GameSettings.se_volume = v
		GameSettings.save()))
	var anim := CheckButton.new()
	anim.text = "戦闘アニメーション"
	anim.button_pressed = GameSettings.battle_animation
	anim.toggled.connect(func(on: bool):
		GameSettings.battle_animation = on
		GameSettings.save()
		AudioManager.play_se("cursor"))
	vb.add_child(anim)
	var dz := CheckButton.new()
	dz.text = "デンジャーゾーン（マップ開始時 ON）"
	dz.button_pressed = GameSettings.danger_zone_default
	dz.toggled.connect(func(on: bool):
		GameSettings.danger_zone_default = on
		GameSettings.save()
		AudioManager.play_se("cursor"))
	vb.add_child(dz)
	var hint := Label.new()
	hint.text = "マップ画面でターン開始時のスナップショットへ復帰できます。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hint)
	var close := Button.new()
	close.text = "閉じる"
	close.pressed.connect(func():
		AudioManager.play_se("cancel")
		queue_free())
	vb.add_child(close)
	UiMotion.play_panel_enter(vb)

func _caption(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l

func _slider_row(lo: float, hi: float, val: float, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value = val
	var v := Label.new()
	v.custom_minimum_size.x = 48
	v.text = "%.0f%%" % (val * 100.0 if hi <= 1.0 else val * 100.0)
	s.value_changed.connect(func(vv: float):
		v.text = "%.0f%%" % (vv * 100.0 if hi <= 1.0 else vv * 100.0)
		cb.call(vv)
		AudioManager.play_se("cursor"))
	h.add_child(s)
	h.add_child(v)
	return h