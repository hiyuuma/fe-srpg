extends Node
## Player preferences — text speed, BGM/SE volume (persisted in user://settings.json).

const SAVE_PATH := "user://settings.json"

var text_speed: float = 1.0       # 0.5 slow .. 2.0 fast (chars per tick multiplier)
var bgm_volume: float = 0.8
var se_volume: float = 1.0
var battle_animation: bool = true # OFF falls back to instant map resolution
var danger_zone_default: bool = false # map opens with danger overlay when true
var battle_speed: int = 1           # battle scene playback speed (1 or 2)

signal settings_changed

func _ready() -> void:
	_load()

func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		text_speed = clampf(float(parsed.get("text_speed", text_speed)), 0.25, 3.0)
		bgm_volume = clampf(float(parsed.get("bgm_volume", bgm_volume)), 0.0, 1.0)
		se_volume = clampf(float(parsed.get("se_volume", se_volume)), 0.0, 1.0)
		battle_animation = bool(parsed.get("battle_animation", battle_animation))
		danger_zone_default = bool(parsed.get("danger_zone_default", danger_zone_default))
		battle_speed = clampi(int(parsed.get("battle_speed", battle_speed)), 1, 2)

func save() -> void:
	var body := {"text_speed": text_speed, "bgm_volume": bgm_volume, "se_volume": se_volume,
		"battle_animation": battle_animation, "danger_zone_default": danger_zone_default,
		"battle_speed": battle_speed}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(body))
	settings_changed.emit()

## Seconds per character for typewriter (lower = faster).
func typewriter_char_delay() -> float:
	return 0.045 / maxf(text_speed, 0.1)

## Auto-advance delay after line completes.
func auto_advance_delay() -> float:
	return 2.5 / maxf(text_speed, 0.1)