extends Node
## BGM loop + one-shot SE; volumes follow GameSettings.

const BGM_DIR := "res://assets/audio/bgm/"
const SE_DIR := "res://assets/audio/se/"

enum BgmKind { TITLE, BATTLE, BOSS, CALM, CAMP, NONE }

const BGM_FILES := {
	BgmKind.TITLE: "bgm_title.mp3",
	BgmKind.BATTLE: "bgm_battle.mp3",
	BgmKind.BOSS: "bgm_boss.mp3",
	BgmKind.CALM: "bgm_calm.mp3",
	BgmKind.CAMP: "bgm_camp.mp3",
}

const SE := {
	"decide": "se_decide.wav",
	"cancel": "se_cancel.wav",
	"cursor": "se_cursor.wav",
	"hit": "se_hit.wav",
	"defeat": "se_defeat.wav",
	"levelup": "se_levelup.wav",
}

var _bgm: AudioStreamPlayer
var _se: AudioStreamPlayer
var _current: BgmKind = BgmKind.NONE

func _ready() -> void:
	_bgm = AudioStreamPlayer.new()
	_bgm.bus = "Master"
	add_child(_bgm)
	_se = AudioStreamPlayer.new()
	add_child(_se)
	GameSettings.settings_changed.connect(_apply_volumes)
	_apply_volumes()

func _apply_volumes() -> void:
	_bgm.volume_db = linear_to_db(GameSettings.bgm_volume)
	_se.volume_db = linear_to_db(GameSettings.se_volume)

func play_bgm(kind: BgmKind) -> void:
	if kind == _current and _bgm.playing:
		return
	_current = kind
	if kind == BgmKind.NONE:
		_bgm.stop()
		return
	var path: String = BGM_DIR + String(BGM_FILES.get(kind, ""))
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream is AudioStreamMP3:
		stream.loop = true
	elif stream is AudioStreamOggVorbis:
		stream.loop = true
	_bgm.stream = stream
	_bgm.play()

func play_se(id: String) -> void:
	var file: String = SE.get(id, "")
	if file.is_empty():
		return
	var path: String = SE_DIR + file
	if not ResourceLoader.exists(path):
		return
	_se.stream = load(path)
	_se.play()

func bgm_for_map_phase(prep: bool, map_data: Dictionary) -> BgmKind:
	if prep:
		return BgmKind.BATTLE
	var persuade: Dictionary = map_data.get("persuade", {})
	if persuade.get("type", "") == "boss":
		return BgmKind.BOSS
	return BgmKind.BATTLE