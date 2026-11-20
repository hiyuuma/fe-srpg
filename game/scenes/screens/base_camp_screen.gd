extends Control
## U06: Base camp UI wired to F07 BaseCamp.

const BaseCamp = preload("res://src/core/base_camp.gd")
const DialoguePlayer = preload("res://src/core/dialogue.gd")
const PortraitDB = preload("res://src/ui/portrait_db.gd")
const SaveSystem = preload("res://src/core/save_system.gd")

var camp: BaseCamp
var units: Array

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camp = BaseCamp.new(GameFlow.db)
	camp.begin("first")
	units = _restore_units()
	_build()

func _restore_units() -> Array:
	if GameFlow.turn_snapshot.has("units"):
		return SaveSystem.units_from_state(GameFlow.turn_snapshot)
	var MapLoader = preload("res://src/ui/map_loader.gd")
	var loaded := MapLoader.load_map(GameFlow.db, "res://data/maps/prologue_training.json")
	return MapLoader.spawn_units(GameFlow.db, loaded["meta"])

func _build() -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.offset_left = -400
	vb.offset_top = -240
	vb.offset_right = 400
	vb.offset_bottom = 240
	add_child(vb)
	var title := Label.new()
	title.text = "学園拠点（序章合間）"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	vb.add_child(title)
	var ap := Label.new()
	ap.text = "残り AP: %d / %d" % [camp.ap, camp.ap_given]
	ap.set_meta("ap", ap)
	vb.add_child(ap)
	vb.add_child(_btn("会話（レン×ディルク）", _talk_pair))
	vb.add_child(_btn("訓練（レン）", _train_ren))
	vb.add_child(_btn("整備", func(): camp.maintain(); _sync_ap(ap)))
	vb.add_child(_btn("完全スキップ", func(): camp.skip(); _go_map()))
	vb.add_child(_btn("次のマップへ（スライス完走）", _go_map))

func _btn(label: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.pressed.connect(cb)
	return b

func _sync_ap(lbl: Label) -> void:
	lbl.text = "残り AP: %d / %d" % [camp.ap, camp.ap_given]

func _talk_pair() -> void:
	if camp.talk("ren", "dirk"):
		GameFlow.support.on_base_talk("ren", "dirk")
		_show_micro_dialogue("ren", "dirk", "今日の演習、悪くなかったな。")
		var ap_lbl: Label = get_child(0).get_child(2)
		_sync_ap(ap_lbl)

func _train_ren() -> void:
	var ren: Unit = null
	for u in units:
		if u.id == "ren":
			ren = u
			break
	if ren and camp.train(ren, "ren"):
		var ap_lbl: Label = get_child(0).get_child(2)
		_sync_ap(ap_lbl)

func _show_micro_dialogue(a: String, b: String, text: String) -> void:
	var win := Window.new()
	win.title = "会話"
	win.size = Vector2i(640, 400)
	var vb := VBoxContainer.new()
	win.add_child(vb)
	var bust := TextureRect.new()
	bust.custom_minimum_size = Vector2(200, 300)
	var path := PortraitDB.bust_for(a)
	if ResourceLoader.exists(path):
		bust.texture = load(path)
	vb.add_child(bust)
	var lbl := Label.new()
	lbl.text = PortraitDB.display_name(GameFlow.db, a) + ": " + text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(lbl)
	var close := Button.new()
	close.text = "閉じる"
	close.pressed.connect(win.queue_free)
	vb.add_child(close)
	add_child(win)

func _go_map() -> void:
	camp.finish()
	GameFlow.on_base_finished()