extends RefCounted
## Hover / press polish and in-screen panel enter (does not drive ScreenFade).

const HOVER_SCALE := 1.04
const PRESS_SCALE := 0.97
const HOVER_GLOW := Color(1.08, 1.1, 1.18)
const ENTER_SLIDE_PX := 28.0
const ENTER_FADE_SEC := 0.32
const ENTER_SLIDE_SEC := 0.38

static var _wired: Dictionary = {}

static func wire_button(btn: Button) -> void:
	if btn == null or _wired.has(btn.get_instance_id()):
		return
	_wired[btn.get_instance_id()] = true
	btn.pivot_offset = btn.size * 0.5
	btn.resized.connect(func():
		btn.pivot_offset = btn.size * 0.5)
	btn.mouse_entered.connect(func():
		if btn.disabled:
			return
		_tween_scale_mod(btn, HOVER_SCALE, HOVER_GLOW, 0.12))
	btn.mouse_exited.connect(func():
		_tween_scale_mod(btn, 1.0, Color.WHITE, 0.14))
	btn.button_down.connect(func():
		if btn.disabled:
			return
		_tween_scale_mod(btn, PRESS_SCALE, btn.modulate, 0.06))
	btn.button_up.connect(func():
		var target := HOVER_SCALE if btn.is_hovered() and not btn.disabled else 1.0
		var col := HOVER_GLOW if btn.is_hovered() and not btn.disabled else Color.WHITE
		_tween_scale_mod(btn, target, col, 0.1))

static func _tween_scale_mod(n: Control, scale: float, mod: Color, sec: float) -> void:
	if not is_instance_valid(n):
		return
	var tw := n.create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(n, "scale", Vector2(scale, scale), sec)
	tw.parallel().tween_property(n, "modulate", mod, sec)

static func wire_buttons_in(root: Node) -> void:
	if root == null:
		return
	if root is Button:
		wire_button(root)
	for c in root.get_children():
		wire_buttons_in(c)

static func play_screen_enter(screen: Control) -> void:
	if screen == null or not is_instance_valid(screen):
		return
	if ScreenFade.is_busy():
		var tree := screen.get_tree()
		if tree == null:
			return
		await tree.process_frame
		while ScreenFade.is_busy():
			await tree.process_frame
	screen.modulate.a = 0.0
	var start_ofs := screen.position
	screen.position = start_ofs + Vector2(0, ENTER_SLIDE_PX)
	var tw := screen.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_parallel(true)
	tw.tween_property(screen, "modulate:a", 1.0, ENTER_FADE_SEC)
	tw.tween_property(screen, "position", start_ofs, ENTER_SLIDE_SEC)

static func play_panel_enter(panel: Control, from_right: bool = false) -> void:
	if panel == null:
		return
	panel.modulate.a = 0.0
	var dx := 24.0 if from_right else -18.0
	var start := panel.position
	panel.position = start + Vector2(dx, 0)
	var tw := panel.create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.28)
	tw.tween_property(panel, "position", start, 0.34)