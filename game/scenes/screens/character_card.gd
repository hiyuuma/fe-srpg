extends PanelContainer
## Roster list entry: face icon, name, class, level, HP.

const PortraitDB = preload("res://src/ui/portrait_db.gd")
const UnitMapIcon = preload("res://src/ui/unit_map_icon.gd")
const UiMotion = preload("res://src/ui/ui_motion.gd")

signal card_pressed(unit)

var unit: Unit

func set_unit(u: Unit) -> void:
	unit = u

func _ready() -> void:
	if unit == null:
		return
	custom_minimum_size = Vector2(360, 88)
	pivot_offset = custom_minimum_size * 0.5
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.12, 0.18, 0.94)
	style.border_color = Color(0.42, 0.52, 0.72, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	add_theme_stylebox_override("panel", style)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	add_child(hb)
	var face := TextureRect.new()
	face.custom_minimum_size = Vector2(64, 64)
	face.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex := UnitMapIcon.texture_for(unit.id)
	if tex:
		face.texture = tex
	else:
		face.modulate = Color(0.4, 0.42, 0.48)
	hb.add_child(face)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var db := GameFlow.db
	var name_l := Label.new()
	name_l.text = PortraitDB.display_name(db, unit.id)
	name_l.add_theme_font_size_override("font_size", 20)
	vb.add_child(name_l)
	var sub := Label.new()
	sub.text = "%s　Lv %d　HP %d / %d" % [
		String(db.class_def(unit.class_id).get("name", unit.class_id)),
		unit.level,
		unit.hp,
		unit.max_hp(),
	]
	sub.add_theme_color_override("font_color", Color(0.78, 0.82, 0.9))
	vb.add_child(sub)
	if not unit.is_alive():
		modulate = Color(0.55, 0.55, 0.58)
		return
	var hit := Button.new()
	hit.flat = true
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit.pressed.connect(func():
		AudioManager.play_se("cursor")
		card_pressed.emit(unit))
	add_child(hit)
	UiMotion.wire_button(hit)
	mouse_entered.connect(_hover_in)
	mouse_exited.connect(_hover_out)

func _hover_in() -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.02, 1.02), 0.1)

func _hover_out() -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.1)