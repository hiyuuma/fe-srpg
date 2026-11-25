extends Control
## U05: Visual novel layer on DialoguePlayer (F06).

const PortraitDB = preload("res://src/ui/portrait_db.gd")
const DialoguePlayer = preload("res://src/core/dialogue.gd")

var player: DialoguePlayer
var auto_timer: float = 0.0
const AUTO_SEC := 2.5

var bg_tex: TextureRect
var left_bust: TextureRect
var right_bust: TextureRect
var name_lbl: Label
var text_lbl: RichTextLabel
var backlog_win: Window

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var path := GameFlow.dialogue_path(GameFlow.current_dialogue_id)
	if FileAccess.file_exists(path):
		player = DialoguePlayer.load_file(path)
	else:
		# 会話 JSON 未着でも進行だけは止めない（ダミー差し替え前提）
		player = DialoguePlayer.new()
		player.load_string('{"id":"missing","scenes":[{"speaker":"narrator","text":"（%s：会話データ未着）"}]}' % GameFlow.current_dialogue_id)
	_build_ui()
	_advance()

func _build_ui() -> void:
	bg_tex = TextureRect.new()
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg_tex)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.25)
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
	box.add_child(inner)
	name_lbl = Label.new()
	name_lbl.add_theme_font_size_override("font_size", 22)
	inner.add_child(name_lbl)
	text_lbl = RichTextLabel.new()
	text_lbl.custom_minimum_size = Vector2(0, 120)
	text_lbl.bbcode_enabled = false
	text_lbl.scroll_active = false
	text_lbl.fit_content = true
	inner.add_child(text_lbl)
	var bar := HBoxContainer.new()
	_add_btn(bar, "送り (Enter)", _advance)
	_add_btn(bar, "スキップ", func(): player.skip(); GameFlow.on_dialogue_finished())
	_add_btn(bar, "オート", func(): player.set_auto(not player.auto))
	_add_btn(bar, "ログ", _toggle_backlog)
	inner.add_child(bar)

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
	b.custom_minimum_size.y = 44   # minimum touch tap target
	b.pressed.connect(cb)
	parent.add_child(b)

func _process(delta: float) -> void:
	if player.auto and not player.is_finished():
		auto_timer += delta
		if auto_timer >= AUTO_SEC:
			auto_timer = 0.0
			_advance()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_advance()
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()

func _advance() -> void:
	if player.is_finished():
		GameFlow.on_dialogue_finished()
		return
	var scene: Dictionary = player.next()
	if scene.is_empty():
		GameFlow.on_dialogue_finished()
		return
	_show_scene(scene)

func _show_scene(scene: Dictionary) -> void:
	var sp: String = scene.get("speaker", "")
	var bg_path := PortraitDB.bg_for(scene.get("bg", "default"))
	if ResourceLoader.exists(bg_path):
		bg_tex.texture = load(bg_path)
	name_lbl.text = PortraitDB.display_name(GameFlow.db, sp)
	text_lbl.text = scene.get("text", "")
	_place_portraits(sp)

func _place_portraits(speaker: String) -> void:
	var slots := {"left": "", "right": ""}
	if speaker != "narrator" and not speaker.is_empty():
		slots["left"] = speaker
	# show a second character from recent backlog if any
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