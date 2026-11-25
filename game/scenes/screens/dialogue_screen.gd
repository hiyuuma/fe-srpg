extends Control
## U05: Visual novel layer — typewriter, backlog, auto, read-skip, chapter card.

const PortraitDB = preload("res://src/ui/portrait_db.gd")
const DialoguePlayer = preload("res://src/core/dialogue.gd")
const UiMotion = preload("res://src/ui/ui_motion.gd")

var player: DialoguePlayer
var auto_timer: float = 0.0
var dialogue_id: String

var bg_tex: TextureRect
var left_bust: TextureRect
var right_bust: TextureRect
var name_lbl: Label
var name_plate: PanelContainer
var text_lbl: RichTextLabel
var backlog_win: Window

var _typing: bool = false
var _type_buf: String = ""
var _type_idx: int = 0
var _type_accum: float = 0.0
var _line_index: int = -1
var _text_done: bool = true
var _chapter_layer: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialogue_id = GameFlow.current_dialogue_id
	var path := GameFlow.dialogue_path(dialogue_id)
	if FileAccess.file_exists(path):
		player = DialoguePlayer.load_file(path)
	else:
		player = DialoguePlayer.new()
		player.load_string(
			'{"id":"%s","title":"%s","scenes":[{"speaker":"narrator","text":"（%s：会話データ未着）"}]}' % [
				dialogue_id, dialogue_id, dialogue_id])
	_build_ui()
	if _needs_chapter_card():
		await _show_chapter_card()
	_run_next_line()

func _build_ui() -> void:
	bg_tex = TextureRect.new()
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg_tex)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.32)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	left_bust = _make_bust(true)
	right_bust = _make_bust(false)
	add_child(left_bust)
	add_child(right_bust)
	var box := PanelContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_top = -220
	add_child(box)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	box.add_child(inner)
	name_plate = PanelContainer.new()
	var plate_style := StyleBoxFlat.new()
	plate_style.bg_color = Color(0.1, 0.12, 0.22, 0.92)
	plate_style.border_color = Color(0.55, 0.65, 0.85, 0.7)
	plate_style.set_border_width_all(1)
	plate_style.set_corner_radius_all(4)
	plate_style.content_margin_left = 14
	plate_style.content_margin_right = 14
	plate_style.content_margin_top = 6
	plate_style.content_margin_bottom = 6
	name_plate.add_theme_stylebox_override("panel", plate_style)
	inner.add_child(name_plate)
	name_lbl = Label.new()
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
	name_plate.add_child(name_lbl)
	text_lbl = RichTextLabel.new()
	text_lbl.custom_minimum_size = Vector2(0, 120)
	text_lbl.bbcode_enabled = false
	text_lbl.scroll_active = false
	text_lbl.fit_content = true
	inner.add_child(text_lbl)
	var bar := HBoxContainer.new()
	_add_btn(bar, "送り (Enter)", _on_advance_pressed)
	_add_btn(bar, "スキップ", func():
		AudioManager.play_se("cancel")
		player.skip()
		GameFlow.on_dialogue_finished())
	_add_btn(bar, "オート", func():
		AudioManager.play_se("cursor")
		player.set_auto(not player.auto))
	_add_btn(bar, "ログ", _toggle_backlog)
	inner.add_child(bar)
	UiMotion.play_panel_enter(box)

func _make_bust(left: bool) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(480, 720)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if left:
		t.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		t.offset_bottom = -200
	else:
		t.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		t.offset_bottom = -200
	t.visible = false
	return t

func _add_btn(parent: Node, label: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size.y = 44
	b.pressed.connect(func():
		AudioManager.play_se("decide")
		cb.call())
	parent.add_child(b)

func _needs_chapter_card() -> bool:
	return dialogue_id == "prologue" or dialogue_id.ends_with("_intro")

func _show_chapter_card() -> void:
	var raw: String = String(player.data.get("title", dialogue_id))
	_chapter_layer = Control.new()
	_chapter_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.85)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chapter_layer.add_child(shade)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.offset_left = -400
	vb.offset_top = -120
	vb.offset_right = 400
	vb.offset_bottom = 120
	vb.add_theme_constant_override("separation", 16)
	_chapter_layer.add_child(vb)
	var num := Label.new()
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.add_theme_font_size_override("font_size", 36)
	num.add_theme_color_override("font_color", Color(0.7, 0.78, 0.95))
	num.text = _chapter_number_line(raw)
	vb.add_child(num)
	var tit := Label.new()
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tit.add_theme_font_size_override("font_size", 32)
	tit.text = _chapter_title_line(raw)
	vb.add_child(tit)
	shade.modulate.a = 0.0
	add_child(_chapter_layer)
	var tw := create_tween()
	tw.tween_property(shade, "modulate:a", 1.0, 0.55)
	tw.tween_interval(1.6)
	tw.tween_property(shade, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		if _chapter_layer:
			_chapter_layer.queue_free()
			_chapter_layer = null)

func _chapter_number_line(raw: String) -> String:
	if raw.contains("第") and raw.contains("章"):
		var i := raw.find("第")
		var j := raw.find("章", i)
		if j > i:
			return raw.substr(i, j - i + 1)
	if dialogue_id == "prologue":
		return "プロローグ"
	return ""

func _chapter_title_line(raw: String) -> String:
	if raw.contains("『") and raw.contains("』"):
		var i := raw.find("『")
		var j := raw.find("』", i)
		if j > i:
			return raw.substr(i, j - i + 1)
	return raw if not raw.is_empty() else dialogue_id

func _process(delta: float) -> void:
	if _typing:
		_type_accum += delta
		var delay := GameSettings.typewriter_char_delay()
		while _typing and _type_accum >= delay and _type_idx < _type_buf.length():
			_type_accum -= delay
			_type_idx += 1
			text_lbl.text = _type_buf.substr(0, _type_idx)
			if _type_idx >= _type_buf.length():
				_finish_typing()
	elif player.auto and _text_done and not player.is_finished():
		auto_timer += delta
		if auto_timer >= GameSettings.auto_advance_delay():
			auto_timer = 0.0
			_run_next_line()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_on_advance_pressed()
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		_on_advance_pressed()

func _on_advance_pressed() -> void:
	if _typing:
		_type_idx = _type_buf.length()
		text_lbl.text = _type_buf
		_finish_typing()
		return
	if not _text_done:
		return
	_run_next_line()

func _run_next_line() -> void:
	if player.is_finished():
		GameFlow.on_dialogue_finished()
		return
	var scene: Dictionary = player.next()
	if scene.is_empty():
		GameFlow.on_dialogue_finished()
		return
	_line_index = player.index
	_show_scene(scene)

func _show_scene(scene: Dictionary) -> void:
	auto_timer = 0.0
	var sp: String = scene.get("speaker", "")
	var bg_path := PortraitDB.bg_for(scene.get("bg", "default"))
	if ResourceLoader.exists(bg_path):
		bg_tex.texture = load(bg_path)
	var dn := PortraitDB.display_name(GameFlow.db, sp)
	name_lbl.text = dn if dn else "ナレーション"
	name_plate.visible = not sp.is_empty() and sp != "narrator"
	_type_buf = scene.get("text", "")
	_type_idx = 0
	_type_accum = 0.0
	_text_done = false
	if DialogueReadState.is_seen(dialogue_id, _line_index):
		text_lbl.text = _type_buf
		_typing = false
		_text_done = true
	else:
		text_lbl.text = ""
		_typing = true
	_place_portraits(sp)

func _finish_typing() -> void:
	_typing = false
	_text_done = true
	if _line_index >= 0:
		DialogueReadState.mark_seen(dialogue_id, _line_index)

func _place_portraits(speaker: String) -> void:
	var slots := {"left": "", "right": ""}
	if speaker != "narrator" and not speaker.is_empty():
		slots["left"] = speaker
	for i in range(player.backlog.size() - 2, -1, -1):
		var other: String = player.backlog[i].get("speaker", "")
		if other != "narrator" and other != speaker and not other.is_empty():
			slots["right"] = other
			break
	_apply_bust(left_bust, slots["left"], speaker == slots["left"])
	_apply_bust(right_bust, slots["right"], speaker == slots["right"])

func _apply_bust(node: TextureRect, id: String, active: bool) -> void:
	if id.is_empty():
		node.visible = false
		return
	var path := PortraitDB.bust_for(id)
	node.visible = ResourceLoader.exists(path)
	if node.visible:
		node.texture = load(path)
		node.modulate = Color.WHITE if active else Color(0.55, 0.55, 0.55, 1)

func _toggle_backlog() -> void:
	AudioManager.play_se("cursor")
	if backlog_win and is_instance_valid(backlog_win):
		backlog_win.queue_free()
		backlog_win = null
		return
	backlog_win = Window.new()
	backlog_win.title = "バックログ"
	backlog_win.size = Vector2i(720, 480)
	var rt := RichTextLabel.new()
	rt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rt.offset_left = 8
	rt.offset_top = 8
	rt.offset_right = -8
	rt.offset_bottom = -8
	rt.scroll_following = true
	for s in player.backlog:
		var n := PortraitDB.display_name(GameFlow.db, s.get("speaker", ""))
		rt.text += (n if n else "ナレーション") + ": " + s.get("text", "") + "\n\n"
	backlog_win.add_child(rt)
	add_child(backlog_win)