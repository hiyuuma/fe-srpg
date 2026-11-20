class_name BaseCamp
extends RefCounted
## Simple base/camp phase (F07): AP budget, talk/train/maintain actions,
## full skip. Numbers live in balance.json "base".

var db: DataDB
var ap: int = 0
var ap_given: int = 0
var done: bool = false
var log: Array = []              # action history for review/debug

var support: SupportSystem
var growth: Growth

const SupportSystem = preload("res://src/core/support.gd")
const Growth = preload("res://src/core/growth.gd")

func _init(db_: DataDB) -> void:
	db = db_
	support = SupportSystem.new(db)
	growth = Growth.new(db)

## AP per chapter context: first chapter 2, academy 3, field camp 1.
static func ap_for(db_: DataDB, kind: String) -> int:
	var b: Dictionary = db_.base_camp()
	match kind:
		"first": return int(b["ap_first_chapter"])
		"field_camp": return int(b["ap_field_camp"])
		_: return int(b["ap_academy"])

func begin(kind: String) -> void:
	ap = ap_for(db, kind)
	ap_given = ap
	done = false
	log = []

func _spend(n: int) -> bool:
	if done or n > ap:
		return false
	ap -= n
	return true

## Talk with a partner: +support points between two characters.
func talk(a: String, b: String) -> bool:
	if not _spend(1):
		return false
	support.on_base_talk(a, b)
	log.append({"action": "talk", "a": a, "b": b})
	return true

## Training: small fixed EXP to one unit.
func train(u: Unit, char_id: String) -> bool:
	if not _spend(1):
		return false
	var ups: Array = growth.gain_exp(u, char_id, int(db.base_camp()["train_exp"]))
	log.append({"action": "train", "id": char_id, "level_ups": ups.size()})
	return true

## Maintenance/supply check: spends AP, records a flag the chapter can read.
func maintain() -> bool:
	if not _spend(1):
		return false
	log.append({"action": "maintain"})
	return true

## One-button skip: burn remaining AP and close the phase.
func skip() -> void:
	ap = 0
	done = true
	log.append({"action": "skip"})

func finish() -> void:
	done = true
