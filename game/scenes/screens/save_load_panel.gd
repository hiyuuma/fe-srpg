extends Window
## Save / load slot picker with chapter, timestamp, and turn metadata.

const SaveSlots = preload("res://src/ui/save_slots.gd")
const UiMotion = preload("res://src/ui/ui_motion.gd")

signal slot_picked(index: int)

var is_save: bool = false
var map_extra: Dictionary = {}

func _ready() -> void:
	title = "セーブ" if is_save else "ロード"
	min_size = Vector2i(520, 420)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 14
	vb.offset_top = 14
	vb.offset_right = -14
	vb.offset_bottom = -14
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)
	var hint := Label.new()
	hint.text = "スロットを選んでください。"
	vb.add_child(hint)
	for i in range(SaveSlots.SLOT_PATHS.size()):
		vb.add_child(_slot_row(i))
	var close := Button.new()
	close.text = "閉じる"
	close.pressed.connect(func():
		AudioManager.play_se("cancel")
		queue_free())
	vb.add_child(close)
	UiMotion.wire_buttons_in(vb)
	popup_centered()
	UiMotion.play_panel_enter(vb)

func _slot_row(index: int) -> PanelContainer:
	var meta := GameFlow.save_metadata(index)
	var p := PanelContainer.new()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	p.add_child(hb)
	var head := VBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(head)
	var title_l := Label.new()
	title_l.text = SaveSlots.slot_label(index)
	title_l.add_theme_font_size_override("font_size", 20)
	head.add_child(title_l)
	var detail := Label.new()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if bool(meta.get("empty", true)):
		detail.text = "データなし"
		detail.add_theme_color_override("font_color", Color(0.55, 0.58, 0.65))
	else:
		detail.text = "%s\n%s　%s" % [
			meta.get("chapter", "？"),
			meta.get("when", "—"),
			meta.get("turn", ""),
		]
	head.add_child(detail)
	var act := Button.new()
	if not is_save:
		act.text = "ロード"
		act.disabled = bool(meta.get("empty", true))
		act.pressed.connect(func():
			AudioManager.play_se("decide")
			slot_picked.emit(index)
			queue_free())
	else:
		act.text = "上書き"
		if index == 0:
			act.text = "—"
			act.disabled = true
		else:
			act.pressed.connect(func():
				if GameFlow.save_manual_slot(index, map_extra):
					AudioManager.play_se("decide")
				queue_free())
	hb.add_child(act)
	return p