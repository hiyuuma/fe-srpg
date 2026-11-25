extends Control
## 8A/9A: dedicated battle scene — replays an already-resolved CombatResolve round.
## Calculation and RNG are untouched; this only animates the result log.

const PortraitDB = preload("res://src/ui/portrait_db.gd")

const BG_DIR := "res://assets/battle_bg/"
const TERRAIN_BG := {"plain": "bg_plains", "forest": "bg_forest"}
const BUST_SIZE := Vector2(600, 900)
const BUST_X := 150.0
const BUST_DOWN := 110.0
const HITSTOP_NORMAL := 0.06
const HITSTOP_CRIT := 0.11

const BUST_FADE_SHADER := """
shader_type canvas_item;
uniform float fade_start : hint_range(0.0, 1.0) = 0.62;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	c.a *= 1.0 - smoothstep(fade_start, 1.0, UV.y);
	COLOR = c;
}
"""

## Code-drawn weapon/magic effect. `t` runs 0..1 and drives _draw.
class Fx extends Node2D:
	var kind := "slash"           # slash | arrow | burst | heal
	var col := Color(0.8, 0.95, 1.0)
	var dir := 1.0
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var t := 0.0:
		set(v):
			t = v
			queue_redraw()
	var _seeds := PackedVector2Array()

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in range(16):
			_seeds.append(Vector2(rng.randf(), rng.randf()))

	func _draw() -> void:
		match kind:
			"slash":
				var span: float = lerp(0.3, 2.4, t)
				var a0 := (-1.5 + 0.4 * t) * dir
				var c := Color(col, (1.0 - t) * 0.9)
				draw_arc(to, 130.0, a0, a0 + span * dir, 20, c, 18.0, true)
				draw_arc(to, 150.0, a0, a0 + span * dir, 20, Color(col, (1.0 - t) * 0.35), 6.0, true)
			"arrow":
				var tip := from.lerp(to, minf(t * 1.6, 1.0))
				var tail := from.lerp(to, maxf(t * 1.6 - 0.55, 0.0))
				draw_line(tail, tip, Color(col, 1.0 - t * 0.4), 4.0, true)
				draw_line(tail.lerp(tip, 0.4), tip, Color(col, (1.0 - t) * 0.4), 9.0, true)
				var fwd := (to - from).normalized()
				if fwd.length() > 0.0:
					var perp := fwd.rotated(PI * 0.5)
					draw_colored_polygon(PackedVector2Array([
						tip + fwd * 12.0, tip - fwd * 8.0 + perp * 7.0, tip - fwd * 8.0 - perp * 7.0]),
						Color(col, 1.0 - t * 0.4))
			"burst":
				var alpha := 1.0 - t
				draw_arc(to, lerp(20.0, 170.0, t), 0.0, TAU, 40, Color(col, alpha * 0.8), 7.0, true)
				draw_arc(to, lerp(10.0, 100.0, minf(t * 1.5, 1.0)), 0.0, TAU, 32,
					Color(col, alpha * 0.5), 4.0, true)
				draw_circle(to, lerp(70.0, 8.0, t), Color(1.0, 1.0, 1.0, alpha * 0.75))
				for s in _seeds:
					var a := s.x * TAU
					var d := (30.0 + s.y * 130.0) * t
					draw_circle(to + Vector2(cos(a), sin(a)) * d, 4.0 + s.y * 3.0,
						Color(col, alpha))
			"heal":
				for s in _seeds:
					var rise := fmod(s.y + t * 1.4, 1.0)
					var x := to.x + (s.x - 0.5) * 110.0 + sin((rise + s.x) * 6.0) * 8.0
					var y := to.y + 60.0 - rise * 190.0
					var c := Color(0.55, 1.0, 0.6).lerp(Color(1.0, 0.9, 0.5), s.x)
					draw_circle(Vector2(x, y), 3.0 + s.y * 3.0, Color(c, (1.0 - rise) * 0.85))
				draw_circle(to, lerp(10.0, 90.0, t), Color(0.8, 1.0, 0.7, (1.0 - t) * 0.25))

var db: DataDB
var att: Unit
var dfd: Unit
var result: Dictionary = {}
var before_hp: Dictionary = {}
var exp_plan: Array = []

var world: Control        # shaken layer: bg, busts, flashes, fx/pop numbers
var shade: ColorRect
var left_bust: TextureRect
var right_bust: TextureRect
var left_flash: ColorRect
var right_flash: ColorRect
var left_bar: ProgressBar
var right_bar: ProgressBar
var pop_layer: Control
var exp_panel: PanelContainer
var speed_btn: CheckButton

var skipped := false
var _tweens: Array[Tween] = []
var _timers: Array[SceneTreeTimer] = []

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
	world = Control.new()
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(world)
	var bg_name: String = TERRAIN_BG.get(terrain_id, "bg_field")
	var bg_path := BG_DIR + bg_name + ".png"
	if ResourceLoader.exists(bg_path):
		var bg := TextureRect.new()
		bg.texture = load(bg_path)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		world.add_child(bg)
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
		world.add_child(grad)
	left_bust = _make_bust(att, true)
	right_bust = _make_bust(dfd, false)
	left_flash = _make_flash(left_bust)
	right_flash = _make_flash(right_bust)
	pop_layer = Control.new()
	pop_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pop_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.add_child(pop_layer)
	_build_info_bar()
	exp_panel = _make_exp_panel()
	exp_panel.visible = false
	add_child(exp_panel)
	_build_top_buttons()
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
	var sh := Shader.new()
	sh.code = BUST_FADE_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	t.material = sm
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
		t.position = Vector2(BUST_X, -BUST_SIZE.y * 0.5 + BUST_DOWN)
	else:
		t.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		t.size = BUST_SIZE
		t.position = Vector2(-BUST_SIZE.x - BUST_X, -BUST_SIZE.y * 0.5 + BUST_DOWN)
	world.add_child(t)
	return t

func _make_flash(bust: TextureRect) -> ColorRect:
	var f := ColorRect.new()
	f.color = Color(1, 1, 1, 0)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT if bust == left_bust else Control.PRESET_CENTER_RIGHT)
	f.size = bust.size
	f.position = bust.position
	world.add_child(f)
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

func _build_top_buttons() -> void:
	var box := HBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	box.offset_left = -300
	box.offset_top = 12
	box.offset_right = -12
	box.offset_bottom = 56
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	speed_btn = CheckButton.new()
	speed_btn.text = "≫ 2倍速"
	speed_btn.button_pressed = GameSettings.battle_speed == 2
	speed_btn.toggled.connect(_on_speed_toggled)
	box.add_child(speed_btn)
	var sk := Button.new()
	sk.text = "スキップ"
	sk.pressed.connect(_request_skip)
	box.add_child(sk)

func _on_speed_toggled(on: bool) -> void:
	GameSettings.battle_speed = 2 if on else 1
	GameSettings.save()
	if Engine.time_scale > 0.01:
		Engine.time_scale = float(GameSettings.battle_speed)

func _gui_input(event: InputEvent) -> void:
	if skipped:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_request_skip()
	elif event is InputEventScreenTouch and event.pressed:
		_request_skip()

func _request_skip() -> void:
	if skipped:
		return
	skipped = true
	Engine.time_scale = 1.0
	for tm in _timers:
		if is_instance_valid(tm):
			tm.time_left = 0.001
	for tw in _tweens:
		if tw.is_valid():
			tw.set_speed_scale(60.0)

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

func _t() -> Tween:
	var tw := create_tween()
	_tweens.append(tw)
	return tw

func _wait(sec: float) -> void:
	if skipped:
		return
	var tm := get_tree().create_timer(sec)
	_timers.append(tm)
	await tm.timeout

## Real-time freeze: unaffected by battle speed; restores playback scale after.
func _hitstop(sec: float) -> void:
	Engine.time_scale = 0.0
	var tm := get_tree().create_timer(sec, true, false, true)
	_timers.append(tm)
	await tm.timeout
	if not skipped:
		Engine.time_scale = float(GameSettings.battle_speed)

func _shake(power: float) -> void:
	var tw := _t()
	var steps := 7
	for i in range(steps):
		var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * power * (1.0 - float(i) / steps)
		tw.tween_property(world, "position", off, 0.18 / steps)
	tw.tween_property(world, "position", Vector2.ZERO, 0.02)

func _bust_center(b: TextureRect) -> Vector2:
	return b.position + b.size * 0.5

func _spawn_fx(striker: Unit, striker_left: bool) -> void:
	var w: Dictionary = db.weapon(striker.weapon_id)
	var wtype := String(w.get("type", ""))
	var striker_bust: TextureRect = left_bust if striker_left else right_bust
	var target_bust: TextureRect = right_bust if striker_left else left_bust
	var fx := Fx.new()
	fx.to = _bust_center(target_bust)
	fx.dir = 1.0 if striker_left else -1.0
	var dur := 0.28
	match wtype:
		"bow":
			fx.kind = "arrow"
			fx.col = Color(0.9, 0.95, 1.0)
			fx.from = _bust_center(striker_bust) + Vector2(140.0 * fx.dir, -40.0)
			dur = 0.22
		"anima", "light", "dark":
			fx.kind = "burst"
			fx.col = {"anima": Color(0.55, 0.45, 1.0),
				"light": Color(1.0, 0.85, 0.45),
				"dark": Color(0.5, 0.22, 0.65)}[wtype]
			dur = 0.32
		"staff":
			fx.kind = "heal"
			dur = 0.6
		_:
			fx.kind = "slash"
			dur = 0.15
	pop_layer.add_child(fx)
	var tw := _t()
	tw.tween_property(fx, "t", 1.0, dur)
	tw.chain().tween_callback(fx.queue_free)

func _run() -> void:
	Engine.time_scale = float(GameSettings.battle_speed)
	var tw := _t()
	tw.tween_property(shade, "color:a", 0.0, 0.35)
	await tw.finished
	for e in result.get("log", []):
		if skipped:
			break
		await _play_strike(e)
	await _wait(0.35)
	for plan in exp_plan:
		if skipped:
			break
		await _play_exp(plan)
	_apply_final_state()
	var out := _t()
	out.tween_interval(0.25)
	out.tween_property(shade, "color:a", 1.0, 0.35)
	await out.finished
	Engine.time_scale = 1.0

## Settle UI state instantly (skip path) or harmlessly re-assert it (normal path).
func _apply_final_state() -> void:
	left_bar.value = maxi(att.hp, 0)
	right_bar.value = maxi(dfd.hp, 0)
	for pair in [{ "u": att, "b": left_bust }, { "u": dfd, "b": right_bust }]:
		var u: Unit = pair["u"]
		var b: TextureRect = pair["b"]
		if not u.is_alive() or u.hp <= 0:
			b.pivot_offset = b.size * 0.5
			b.scale = Vector2(0.9, 0.9)
			b.modulate.a = 0.0
	exp_panel.visible = false
	world.position = Vector2.ZERO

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
		if skipped:
			return
	var lunge := _t()
	lunge.tween_property(bust, "position:x", bust.position.x + 80.0 * dir, 0.12)
	if e.get("miss", false):
		lunge.tween_property(bust, "position:x", bust.position.x, 0.16)
		await lunge.finished
		if skipped:
			return
		_pop_text(target_bust, "MISS", Color(0.85, 0.85, 0.9), 40)
		await _wait(0.45)
		return
	await lunge.finished
	if skipped:
		return
	_spawn_fx(striker, striker_left)
	await _hitstop(HITSTOP_CRIT if e.get("crit", false) else HITSTOP_NORMAL)
	if skipped:
		return
	_shake(8.0 if e.get("crit", false) else 3.0)
	var magic := bool(db.weapon(striker.weapon_id).get("magic", false))
	flash.color = Color(0.65, 0.45, 1.0, 0) if magic else Color(1, 1, 1, 0)
	var ft := _t()
	ft.tween_property(flash, "color:a", 0.85, 0.05)
	ft.tween_property(flash, "color:a", 0.0, 0.22)
	AudioManager.play_se("hit")
	var back := _t()
	back.tween_property(bust, "position:x", bust.position.x - 80.0 * dir, 0.16)
	var kb := _t()
	kb.tween_property(target_bust, "position:x", target_bust.position.x - 24.0 * dir, 0.06)
	kb.tween_property(target_bust, "position:x", target_bust.position.x, 0.14)
	var dmg := int(e.get("dmg", 0))
	var hp_after := int(e.get("hp_after", 0))
	var col := Color(1.0, 0.85, 0.3) if e.get("crit", false) else Color(1, 1, 1)
	_pop_text(target_bust, str(dmg), col, 56)
	var ht := _t()
	ht.tween_interval(0.12)
	ht.tween_property(bar, "value", hp_after, 0.3)
	await ht.finished
	if hp_after <= 0:
		AudioManager.play_se("defeat")
		target_bust.pivot_offset = target_bust.size * 0.5
		var dt := _t()
		dt.set_parallel(true)
		dt.tween_property(target_bust, "modulate:a", 0.0, 0.4)
		dt.tween_property(target_bust, "scale", Vector2(0.9, 0.9), 0.4)
		await dt.finished
	else:
		await _wait(0.3)

func _cut_in(bust: TextureRect) -> void:
	bust.pivot_offset = bust.size * 0.5
	var tw := _t()
	tw.set_parallel(true)
	tw.tween_property(bust, "scale", Vector2(1.14, 1.14), 0.16)
	tw.tween_property(bust, "modulate", Color(2.2, 2.2, 2.2), 0.16)
	await tw.finished
	if skipped:
		bust.scale = Vector2.ONE
		bust.modulate = Color.WHITE
		return
	await _wait(0.22)
	var back := _t()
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
	var tw := _t()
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
	var fin := _t()
	fin.tween_property(exp_panel, "modulate:a", 1.0, 0.2)
	await fin.finished
	if skipped:
		return
	var ups: Array = plan.get("ups", [])
	var gained := int(plan.get("gained", 0))
	var final := mini(100, int(plan.get("before", 0)) + gained)
	for i in range(ups.size()):
		var t1 := _t()
		t1.tween_property(bar, "value", 100, 0.35)
		await t1.finished
		if skipped:
			return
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
		await _wait(0.9)
		if skipped:
			return
		final = u.exp
	if ups.is_empty() or final > 0:
		var t2 := _t()
		t2.tween_property(bar, "value", final, 0.3)
		await t2.finished
		if skipped:
			return
	await _wait(0.4)
	if skipped:
		return
	var out := _t()
	out.tween_property(exp_panel, "modulate:a", 0.0, 0.2)
	await out.finished
	exp_panel.visible = false

func _exit_tree() -> void:
	Engine.time_scale = 1.0
