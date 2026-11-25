extends Control
## 8A: dedicated battle scene — replays an already-resolved CombatResolve round.
## Calculation and RNG are untouched; this only animates the result log.

const PortraitDB = preload("res://src/ui/portrait_db.gd")

const BG_DIR := "res://assets/battle_bg/"
const TERRAIN_BG := {"plain": "bg_plains", "forest": "bg_forest"}
const BUST_SIZE := Vector2(440, 660)

var db: DataDB
var att: Unit
var dfd: Unit
var result: Dictionary = {}
var before_hp: Dictionary = {}
var exp_plan: Array = []

var shade: ColorRect
var left_bust: TextureRect
var right_bust: TextureRect
var left_flash: ColorRect
var right_flash: ColorRect
var left_bar: ProgressBar
var right_bar: ProgressBar
var pop_layer: Control
var exp_panel: PanelContainer

## Entry point: build, play, free. Await this call.
static func play(parent: Node, db_: DataDB, att_: Unit, dfd_: Unit, terrain_id: String,
		result_: Dictionary, before_hp_: Dictionary, exp_plan_: Array) -> void:
	var s: Control = (load("res://scenes/screens/battle_scene.gd") as GDScript).new()
	s.db = db_
	s.att = att_
	s.dfd = dfd_
	s.result = result_
	s.before_hp = before_hp_
	s.exp_plan = exp_plan_
	parent.add_child(s)
	s._build(terrain_id)
	await s._run()
	s.queue_free()

func _build(terrain_id: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg_name: String = TERRAIN_BG.get(terrain_id, "bg_field")
	var bg_path := BG_DIR + bg_name + ".png"
	if ResourceLoader.exists(bg_path):
		var bg := TextureRect.new()
		bg.texture = load(bg_path)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	else:
		var grad := TextureRect.new()
		var g := Gradient.new()
		g.set_color(0, Color(0.16, 0.2, 0.28))
		g.set_color(1, Color(0.05, 0.06, 0.1))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		grad.texture = gt
		grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		grad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(grad)
	left_bust = _make_bust(att, true)
	right_bust = _make_bust(dfd, false)
	left_flash = _make_flash(left_bust)
	right_flash = _make_flash(right_bust)
	pop_layer = Control.new()
	pop_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pop_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pop_layer)
	_build_info_bar()
	exp_panel = _make_exp_panel()
	exp_panel.visible = false
	add_child(exp_panel)
	shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 1)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

func _make_bust(u: Unit, is_left: bool) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := PortraitDB.bust_for(u.id)
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		if not is_left:
			var img: Image = tex.get_image()
			img.flip_x()
			tex = ImageTexture.create_from_image(img)
		t.texture = tex
	else:
		var ph := GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(0.35, 0.38, 0.5))
		g.set_color(1, Color(0.12, 0.13, 0.2))
		ph.gradient = g
		ph.fill_from = Vector2(0, 0)
		ph.fill_to = Vector2(0, 1)
		ph.width = int(BUST_SIZE.x)
		ph.height = int(BUST_SIZE.y)
		t.texture = ph
	if is_left:
		t.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		t.size = BUST_SIZE
		t.position = Vector2(120, -BUST_SIZE.y * 0.5 - 40)
	else:
		t.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		t.size = BUST_SIZE
		t.position = Vector2(-BUST_SIZE.x - 120, -BUST_SIZE.y * 0.5 - 40)
	add_child(t)
	return t

func _make_flash(bust: TextureRect) -> ColorRect:
	var f := ColorRect.new()
	f.color = Color(1, 1, 1, 0)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT if bust == left_bust else Control.PRESET_CENTER_RIGHT)
	f.size = bust.size
	f.position = bust.position
	add_child(f)
	return f

func _build_info_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -150
	add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	bar.add_child(h)
	var lv := _side_info(att)
	left_bar = lv.get_meta("bar")
	h.add_child(lv)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)
	var rv := _side_info(dfd)
	right_bar = rv.get_meta("bar")
	h.add_child(rv)

func _side_info(u: Unit) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(340, 0)
	var nm := Label.new()
	nm.text = "%s  Lv%d" % [PortraitDB.display_name(db, u.id), u.level]
	nm.add_theme_font_size_override("font_size", 20)
	v.add_child(nm)
	var bar := ProgressBar.new()
	bar.max_value = maxi(u.max_hp(), 1)
	bar.value = before_hp.get("att" if u == att else "def", u.hp)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.12)
	sb.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", sb)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.3, 0.82, 0.45)
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	v.add_child(bar)
	var wp := Label.new()
	wp.text = String(db.weapon(u.weapon_id).get("name", "—"))
	wp.add_theme_font_size_override("font_size", 14)
	wp.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	v.add_child(wp)
	v.set_meta("bar", bar)
	return v

func _make_exp_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.offset_left = -260
	p.offset_top = -110
	p.offset_right = 260
	p.offset_bottom = 110
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)
	vb.set_meta("title", Label.new())
	vb.get_meta("title").add_theme_font_size_override("font_size", 24)
	vb.add_child(vb.get_meta("title"))
	var bar := ProgressBar.new()
	bar.max_value = 100
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 16)
	vb.add_child(bar)
	vb.set_meta("bar", bar)
	vb.set_meta("body", Label.new())
	vb.get_meta("body").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(vb.get_meta("body"))
	return p

func _side_of(e: Dictionary) -> bool:
	## true = striker is the left (attacker) side
	return String(e.get("who", "")) == att.id

func _run() -> void:
	var tw := create_tween()
	tw.tween_property(shade, "color:a", 0.0, 0.35)
	await tw.finished
	for e in result.get("log", []):
		await _play_strike(e)
	await get_tree().create_timer(0.35).timeout
	for plan in exp_plan:
		await _play_exp(plan)
	var out := create_tween()
	out.tween_interval(0.25)
	out.tween_property(shade, "color:a", 1.0, 0.35)
	await out.finished

func _play_strike(e: Dictionary) -> void:
	var striker_left := _side_of(e)
	var striker: Unit = att if striker_left else dfd
	var bust: TextureRect = left_bust if striker_left else right_bust
	var target_bust: TextureRect = right_bust if striker_left else left_bust
	var flash: ColorRect = right_flash if striker_left else left_flash
	var bar: ProgressBar = right_bar if striker_left else left_bar
	var dir := 1.0 if striker_left else -1.0
	if e.get("crit", false):
		await _cut_in(bust)
	var lunge := create_tween()
	lunge.tween_property(bust, "position:x", bust.position.x + 80.0 * dir, 0.12)
	lunge.tween_property(bust, "position:x", bust.position.x, 0.16)
	if e.get("miss", false):
		await lunge.finished
		_pop_text(target_bust, "MISS", Color(0.85, 0.85, 0.9), 40)
		await get_tree().create_timer(0.45).timeout
		return
	var magic := bool(db.weapon(striker.weapon_id).get("magic", false))
	flash.color = Color(0.65, 0.45, 1.0, 0) if magic else Color(1, 1, 1, 0)
	var ft := create_tween()
	ft.tween_interval(0.1)
	ft.tween_property(flash, "color:a", 0.85, 0.05)
	ft.tween_property(flash, "color:a", 0.0, 0.22)
	AudioManager.play_se("hit")
	var dmg := int(e.get("dmg", 0))
	var hp_after := int(e.get("hp_after", 0))
	var col := Color(1.0, 0.85, 0.3) if e.get("crit", false) else Color(1, 1, 1)
	_pop_text(target_bust, str(dmg), col, 56)
	var ht := create_tween()
	ht.tween_interval(0.12)
	ht.tween_property(bar, "value", hp_after, 0.3)
	await ht.finished
	if hp_after <= 0:
		AudioManager.play_se("defeat")
		var dt := create_tween()
		dt.tween_property(target_bust, "modulate:a", 0.0, 0.4)
		await dt.finished
	else:
		await get_tree().create_timer(0.3).timeout

func _cut_in(bust: TextureRect) -> void:
	bust.pivot_offset = bust.size * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(bust, "scale", Vector2(1.14, 1.14), 0.16)
	var white := create_tween()
	white.tween_property(bust, "modulate", Color(2.2, 2.2, 2.2), 0.16)
	await tw.finished
	await get_tree().create_timer(0.22).timeout
	var back := create_tween()
	back.set_parallel(true)
	back.tween_property(bust, "scale", Vector2.ONE, 0.14)
	back.tween_property(bust, "modulate", Color.WHITE, 0.14)
	await back.finished

func _pop_text(bust: TextureRect, text: String, color: Color, size: int) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 8)
	var c := bust.get_global_rect().get_center() - pop_layer.get_global_rect().position
	l.position = c + Vector2(-30, -120)
	pop_layer.add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 70, 0.55)
	tw.tween_property(l, "modulate:a", 0.0, 0.55).set_delay(0.15)
	tw.chain().tween_callback(l.queue_free)

func _play_exp(plan: Dictionary) -> void:
	var u: Unit = plan["unit"]
	var vb: VBoxContainer = exp_panel.get_child(0)
	var title: Label = vb.get_meta("title")
	var bar: ProgressBar = vb.get_meta("bar")
	var body: Label = vb.get_meta("body")
	title.text = "%s  EXP" % PortraitDB.display_name(db, u.id)
	body.text = ""
	bar.value = int(plan.get("before", 0))
	exp_panel.visible = true
	exp_panel.modulate.a = 0.0
	var fin := create_tween()
	fin.tween_property(exp_panel, "modulate:a", 1.0, 0.2)
	await fin.finished
	var ups: Array = plan.get("ups", [])
	var gained := int(plan.get("gained", 0))
	var final := mini(100, int(plan.get("before", 0)) + gained)
	for i in range(ups.size()):
		var t1 := create_tween()
		t1.tween_property(bar, "value", 100, 0.35)
		await t1.finished
		bar.value = 0
		AudioManager.play_se("levelup")
		var merged := {}
		for up in ups:
			for k in up:
				merged[k] = int(merged.get(k, 0)) + int(up[k])
		var lines := "LEVEL UP!  Lv%d" % u.level
		for k in merged:
			lines += "\n%s +%d" % [String(k).to_upper(), int(merged[k])]
		if merged.is_empty():
			lines += "\n（上昇なし）"
		body.text = lines
		await get_tree().create_timer(0.9).timeout
		final = u.exp
	if ups.is_empty() or final > 0:
		var t2 := create_tween()
		t2.tween_property(bar, "value", final, 0.3)
		await t2.finished
	await get_tree().create_timer(0.4).timeout
	var out := create_tween()
	out.tween_property(exp_panel, "modulate:a", 0.0, 0.2)
	await out.finished
	exp_panel.visible = false
