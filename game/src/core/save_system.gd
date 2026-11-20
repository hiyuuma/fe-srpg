class_name SaveSystem
extends RefCounted
## Save/load (JSON) + timeskip conversion academy -> war (F08).
## Save shape: {"version", "chapter", "phase", "flags": {}, "units": [...],
##              "supports": {"a|b": pts}}

var db: DataDB
const VERSION := 1

func _init(db_: DataDB) -> void:
	db = db_

func make_state(units: Array, supports: Dictionary, chapter: String, phase: String, flags := {}) -> Dictionary:
	var us := []
	for u in units:
		us.append(u.to_dict())
	return {"version": VERSION, "chapter": chapter, "phase": phase,
		"flags": flags, "units": us, "supports": supports.duplicate()}

func save(path: String, state: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(state, "  "))
	return true

func load_state(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary) or int(parsed.get("version", -1)) != VERSION:
		return {}
	return parsed

static func units_from_state(state: Dictionary) -> Array:
	var out := []
	for d in state.get("units", []):
		out.append(Unit.from_dict(d))
	return out

## Academy save -> war-phase initial state.
## Carries over: level (+bonus, capped), supports, life/death, flags.
## Swaps each unit's class to its war_class and grants a stat bump so
## academy graduates arrive as advanced-class units.
func timeskip(state: Dictionary) -> Dictionary:
	var ts: Dictionary = db.timeskip()
	var bonus: int = int(ts["war_level_bonus"])
	var cap: int = int(ts["war_level_cap"])
	var out: Dictionary = state.duplicate(true)
	out["phase"] = "war"
	var new_units := []
	for ud in state.get("units", []):
		if not ud.get("alive", true):
			new_units.append(ud)   # dead stay dead, untouched
			continue
		var nu: Dictionary = ud.duplicate(true)
		var cdef: Dictionary = db.char_def(nu.get("id", ""))
		var war_class: String = cdef.get("war_class", nu.get("class_id", ""))
		nu["class_id"] = war_class
		nu["flyer"] = db.class_def(war_class).get("flyer", nu.get("flyer", false))
		nu["level"] = mini(cap, int(nu.get("level", 1)) + bonus)
		new_units.append(nu)
	out["units"] = new_units
	return out
