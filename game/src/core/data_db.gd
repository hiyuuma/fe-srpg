class_name DataDB
extends RefCounted
## Loads and provides access to balance.json / characters.json.
## All tunable numbers live in data files; logic classes read them through here.

var balance: Dictionary = {}
var characters: Dictionary = {}

const BALANCE_PATH := "res://data/balance.json"
const CHARACTERS_PATH := "res://data/characters.json"

static func load_default() -> DataDB:
	var db := DataDB.new()
	db.balance = _load_json(BALANCE_PATH)
	db.characters = _load_json(CHARACTERS_PATH)
	return db

static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	var parsed = JSON.parse_string(f.get_as_text())
	assert(parsed is Dictionary, "invalid JSON: " + path)
	return parsed

func terrain(id: String) -> Dictionary:
	return balance["terrain"].get(id, {})

func weapon(id: String) -> Dictionary:
	return balance["weapons"].get(id, {})

func skill(id: String) -> Dictionary:
	return balance.get("skills", {}).get(id, {})

func class_def(id: String) -> Dictionary:
	return balance["classes"].get(id, {})

func combat() -> Dictionary:
	return balance["combat"]

func growth() -> Dictionary:
	return balance["growth"]

func support() -> Dictionary:
	return balance["support"]

func base_camp() -> Dictionary:
	return balance["base"]

func timeskip() -> Dictionary:
	return balance["timeskip"]

func char_def(id: String) -> Dictionary:
	return characters.get(id, {})
