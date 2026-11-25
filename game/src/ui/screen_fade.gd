extends CanvasLayer
## Full-screen black fade for phase transitions.

var rect: ColorRect
var tweening: bool = false
signal transition_finished

const FADE_OUT_SEC := 0.35
const FADE_IN_SEC := 0.4

func _ready() -> void:
	layer = 100
	rect = ColorRect.new()
	rect.color = Color(0, 0, 0, 0)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)

func is_busy() -> bool:
	return tweening

func fade_out_and_in(mid: Callable) -> void:
	if tweening:
		mid.call()
		return
	tweening = true
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 1.0, FADE_OUT_SEC)
	tw.tween_callback(mid)
	tw.tween_property(rect, "color:a", 0.0, FADE_IN_SEC)
	tw.tween_callback(_on_fade_done)

func _on_fade_done() -> void:
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tweening = false
	transition_finished.emit()