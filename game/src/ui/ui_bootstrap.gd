extends Node
## Applies global UI theme (Noto Sans JP) on startup.

const UiMotion = preload("res://src/ui/ui_motion.gd")

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	var font_path := "res://assets/fonts/NotoSansJP-Regular.ttf"
	if not ResourceLoader.exists(font_path):
		return
	var font: Font = load(font_path)
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 18
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(0.12, 0.14, 0.2, 0.92)
	btn.set_corner_radius_all(6)
	btn.content_margin_left = 16
	btn.content_margin_right = 16
	btn.content_margin_top = 8
	btn.content_margin_bottom = 8
	theme.set_stylebox("normal", "Button", btn)
	var btn_h := btn.duplicate()
	btn_h.bg_color = Color(0.18, 0.22, 0.32, 0.95)
	theme.set_stylebox("hover", "Button", btn_h)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.06, 0.07, 0.1, 0.88)
	panel.border_color = Color(0.45, 0.5, 0.62, 0.5)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(4)
	panel.content_margin_left = 12
	panel.content_margin_right = 12
	panel.content_margin_top = 10
	panel.content_margin_bottom = 10
	theme.set_stylebox("panel", "PanelContainer", panel)
	get_tree().root.theme = theme

func _on_node_added(node: Node) -> void:
	if node is Button:
		UiMotion.wire_button(node)