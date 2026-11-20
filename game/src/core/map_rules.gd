class_name MapRules
extends RefCounted
## Victory/defeat evaluation for a running map (S02/S03).
## meta["victory"] shapes:
##   "defeat_all" (string, legacy) or
##   {"type": "defeat_all"}
##   {"type": "boss", "boss": id, "protect": [npc ids]}
## Returns "ongoing" | "victory" | "defeat".

static func evaluate(meta: Dictionary, units: Array) -> String:
	var players := 0
	for u in units:
		if u.faction == "player" and u.is_alive():
			players += 1
	if players == 0:
		return "defeat"

	var v = meta.get("victory", "defeat_all")
	var vtype: String = v if v is String else v.get("type", "defeat_all")

	# protected NPCs must survive on any victory type
	if v is Dictionary:
		for pid in v.get("protect", []):
			var u := _find(units, pid)
			if u == null or not u.is_alive():
				return "defeat"

	match vtype:
		"boss":
			var boss: Unit = _find(units, str(v.get("boss", "")))
			if boss == null or not boss.is_alive():
				return "victory"
		_:
			var enemies := false
			for u in units:
				if u.faction == "enemy" and u.is_alive():
					enemies = true
					break
			if not enemies:
				return "victory"
	return "ongoing"

## S04: persuasion success — the persuaded boss retreats from the map and
## the victory condition degrades to routing the remaining enemies.
static func apply_persuade(meta: Dictionary, units: Array, target_id: String) -> bool:
	var u := _find(units, target_id)
	if u == null or not u.is_alive():
		return false
	u.alive = false
	u.hp = 0
	meta["victory"] = {"type": "defeat_all"}
	return true

static func _find(units: Array, id: String) -> Unit:
	for u in units:
		if u.id == id:
			return u
	return null
