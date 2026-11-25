extends Control
## U06/S03/C01: Base camp UI wired to F07 BaseCamp + slice flow
## (AP kind) plus the 交流 menu that plays unlocked support talks.

const BaseCamp = preload("res://src/core/base_camp.gd")
const DialoguePlayer = preload("res://src/core/dialogue.gd")
const PortraitDB = preload("res://src/ui/portrait_db.gd")
const SaveSystem = preload("res://src/core/save_system.gd")
const CharacterCard = preload("res://scenes/screens/character_card.gd")
const StatusPanel = preload("res://scenes/screens/status_panel.gd")
const UiMotion = preload("res://src/ui/ui_motion.gd")

var camp: BaseCamp
var units: Array
var ap_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camp = BaseCamp.new(GameFlow.db)
	camp.begin(GameFlow.current_base_kind)
	units = _restore_units()
	_build()

func _restore_units() -> Array:
	if not GameFlow.roster.is_empty():
		return GameFlow.roster_units()
	if GameFlow.turn_snapshot.has("units"):
		return SaveSystem.units_from_state(GameFlow.turn_snapshot)
	var MapLoader = preload("res://src/ui/map_loader.gd")
	var loaded := MapLoader.load_map(GameFlow.db, GameFlow.map_path(GameFlow.current_map_id))
	return MapLoader.spawn_units(GameFlow.db, loaded["meta"])

func _base_title() -> String:
	match GameFlow.current_base_kind:
		"first": return "学園拠点（序章合間）"
		"field_camp": return "前線野営地"
		_: return "学園拠点（章合間）"

func _build() -> void:
	var root := PanelContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	root.offset_left = -520
	root.offset_top = -300
	root.offset_right = 520
	root.offset_bottom = 300
	add_child(root)
	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 20)
	root.add_child(outer)
	var roster_col := VBoxContainer.new()
	roster_col.custom_minimum_size = Vector2(400, 0)
	roster_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(roster_col)
	var roster_head := Label.new()
	roster_head.text = "部隊一覧"
	roster_head.add_theme_font_size_override("font_size", 22)
	roster_col.add_child(roster_head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(380, 360)
	roster_col.add_child(scroll)
	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 8)
	scroll.add_child(cards)
	for u in units:
		if u.faction != "player":
			continue
		var card: PanelContainer = CharacterCard.new()
		card.set_unit(u)
		card.card_pressed.connect(_open_unit_detail)
		cards.add_child(card)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(vb)
	var title := Label.new()
	title.text = _base_title()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	vb.add_child(title)
	var ap := Label.new()
	ap.text = "残り AP: %d / %d" % [camp.ap, camp.ap_given]
	ap_label = ap
	vb.add_child(ap)
	# B03 layer-4: fallen classmates linger at the field camp.
	var notes := _aftermath_notes()
	for n in notes:
		var nl := Label.new()
		nl.text = n
		vb.add_child(nl)
	vb.add_child(_btn("交流（支援会話）", _open_supports))
	vb.add_child(_btn("訓練（レン）", _train_ren))
	vb.add_child(_btn("整備（クラスチェンジ）", _open_promote))
	vb.add_child(_btn("完全スキップ", func(): camp.skip(); _go_map()))
	vb.add_child(_btn("次へ", _go_map))
	UiMotion.play_panel_enter(root)

func _open_unit_detail(u: Unit) -> void:
	var panel := StatusPanel.new(u)
	add_child(panel)
	panel.popup_centered()

func _btn(label: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size.y = 44   # minimum touch tap target
	b.pressed.connect(cb)
	return b

func _sync_ap(lbl: Label) -> void:
	if lbl == null:
		lbl = ap_label
	lbl.text = "残り AP: %d / %d" % [camp.ap, camp.ap_given]

## C01: 交流 — list support talks unlocked by the pair's current rank
## and not yet read; selecting one plays it back and records it read.
func _open_supports() -> void:
	var win := Window.new()
	win.title = "交流：支援会話"
	win.size = Vector2i(640, 480)
	var vb := VBoxContainer.new()
	win.add_child(vb)
	var entries: Array = GameFlow.convos.unlocked(
		GameFlow.support, GameFlow.is_war_phase())
	var any := false
	for e in entries:
		if GameFlow.convos.is_read(e["id"]):
			continue
		any = true
		var label := "%s × %s（支援%s）" % [
			_char_name(e["a"]), _char_name(e["b"]), e["rank"]]
		var b := Button.new()
		b.text = label
		var entry: Dictionary = e
		b.pressed.connect(func():
			win.queue_free()
			_play_support(entry))
		vb.add_child(b)
	if not any:
		var none := Label.new()
		none.text = "見られる支援会話はありません。"
		vb.add_child(none)
	var close := Button.new()
	close.text = "閉じる"
	close.pressed.connect(win.queue_free)
	vb.add_child(close)
	add_child(win)
	win.popup_centered()

## Play one delivered support talk, then mark it read and persist the
## read set into the chapter-boundary save.
func _play_support(entry: Dictionary) -> void:
	var win := Window.new()
	win.title = "%s × %s（支援%s）" % [
		_char_name(entry["a"]), _char_name(entry["b"]), entry["rank"]]
	win.size = Vector2i(720, 480)
	var vb := VBoxContainer.new()
	win.add_child(vb)
	var bust := TextureRect.new()
	bust.custom_minimum_size = Vector2(160, 240)
	var path := PortraitDB.bust_for(entry["a"])
	if ResourceLoader.exists(path):
		bust.texture = load(path)
	vb.add_child(bust)
	var rt := RichTextLabel.new()
	rt.custom_minimum_size = Vector2(0, 200)
	rt.fit_content = true
	rt.scroll_active = false
	var lines := ""
	if FileAccess.file_exists(entry["path"]):
		var dp := DialoguePlayer.load_file(entry["path"])
		while not dp.is_finished():
			var s: Dictionary = dp.next()
			var n := PortraitDB.display_name(GameFlow.db, s.get("speaker", ""))
			lines += (n if n else "") + ": " + s.get("text", "") + "\n\n"
	else:
		lines = "（会話データ未着）"
	rt.text = lines
	vb.add_child(rt)
	var close := Button.new()
	close.text = "閉じる"
	close.pressed.connect(func():
		GameFlow.convos.mark_read(entry["id"])
		GameFlow._save_boundary()
		win.queue_free())
	vb.add_child(close)
	add_child(win)
	win.popup_centered()

func _train_ren() -> void:
	var ren: Unit = null
	for u in units:
		if u.id == "ren":
			ren = u
			break
	if ren:
		var lv0 := ren.level
		if camp.train(ren, "ren"):
			_sync_ap(ap_label)
			if ren.level > lv0:
				AudioManager.play_se("levelup")

## B03: 追悼メモ — flags saved as fell_<id> / saved_<id> reach the
## next camp so the map's outcome follows the army into the bivouac.
func _aftermath_notes() -> Array:
	var out := []
	for f in GameFlow.flags:
		var fs := String(f)
		if fs.begins_with("fell_") and GameFlow.flags[f]:
			var id := fs.trim_prefix("fell_")
			out.append("（%s の墓標が野営地の外れに立っている）" % _char_name(id))
		elif fs.begins_with("saved_") and GameFlow.flags[f]:
			var id := fs.trim_prefix("saved_")
			out.append("（%s は生きて、この野営でともに過ごしている）" % _char_name(id))
	return out

func _char_name(id: String) -> String:
	return String(GameFlow.db.char_def(id).get("name", id))

## B04: 整備 — branch class change picker (1 AP per promotion).
func _open_promote() -> void:
	var win := Window.new()
	win.title = "整備：クラスチェンジ"
	win.size = Vector2i(640, 480)
	var vb := VBoxContainer.new()
	win.add_child(vb)
	var any := false
	for u in units:
		if u.faction != "player" or not u.is_alive():
			continue
		var opts: Array = camp.growth.promote_options(u)
		if not camp.growth.can_promote(u):
			continue
		any = true
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s（%s Lv%d）→" % [
			_char_name(u.id),
			String(GameFlow.db.class_def(u.class_id).get("name", u.class_id)),
			u.level,
		]
		lbl.custom_minimum_size = Vector2(240, 0)
		row.add_child(lbl)
		for cls in opts:
			var cid := String(cls)
			var b := Button.new()
			b.text = String(GameFlow.db.class_def(cid).get("name", cid))
			b.disabled = camp.ap <= 0
			b.pressed.connect(func():
				if camp.maintain() and camp.growth.promote(u, cid):
					win.queue_free()
					_sync_ap(ap_label)
					_open_promote())
			row.add_child(b)
		vb.add_child(row)
	if not any:
		var none := Label.new()
		none.text = "クラスチェンジ可能なユニットがいません（Lv10以上の下級職）。"
		vb.add_child(none)
	var close := Button.new()
	close.text = "閉じる"
	close.pressed.connect(win.queue_free)
	vb.add_child(close)
	add_child(win)
	win.popup_centered()

func _go_map() -> void:
	camp.finish()
	GameFlow.on_base_finished()
