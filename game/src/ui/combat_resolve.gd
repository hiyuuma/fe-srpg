extends RefCounted
## UI-side battle resolution using Combat forecasts (does not modify Combat).
## The log entries describe every attempted strike in order (hit or miss) so a
## battle scene can replay the round without touching the RNG.

const Combat = preload("res://src/core/combat.gd")

static func resolve_round(cbt: Combat, att: Unit, def: Unit, grid: MapGrid, rng: RandomNumberGenerator) -> Dictionary:
	var fc: Dictionary = cbt.forecast(att, def, grid)
	var log: Array = []
	var dmg_def := 0
	var dmg_att := 0
	if rng.randi_range(1, 100) <= fc["attacker"]["hit"]:
		var crit: bool = rng.randi_range(1, 100) <= fc["attacker"]["crit"]
		var d: int = cbt.damage(att, def, crit)
		dmg_def += d
		def.hp = maxi(0, def.hp - d)
		log.append({"who": att.id, "target": def.id, "dmg": d, "crit": crit, "hp_after": def.hp})
		if fc["attacker"]["attacks"] > 1 and def.is_alive():
			if rng.randi_range(1, 100) <= fc["attacker"]["hit"]:
				var d2: int = cbt.damage(att, def, false)
				dmg_def += d2
				def.hp = maxi(0, def.hp - d2)
				log.append({"who": att.id, "target": def.id, "dmg": d2, "crit": false, "followup": true, "hp_after": def.hp})
			else:
				log.append({"who": att.id, "target": def.id, "miss": true, "followup": true})
	else:
		log.append({"who": att.id, "target": def.id, "miss": true})
	if def.is_alive() and fc.get("defender") != null:
		if rng.randi_range(1, 100) <= fc["defender"]["hit"]:
			var crit2: bool = rng.randi_range(1, 100) <= fc["defender"]["crit"]
			var da: int = cbt.damage(def, att, crit2)
			dmg_att += da
			att.hp = maxi(0, att.hp - da)
			log.append({"who": def.id, "target": att.id, "dmg": da, "crit": crit2, "counter": true, "hp_after": att.hp})
		else:
			log.append({"who": def.id, "target": att.id, "miss": true, "counter": true})
	if not def.is_alive():
		def.alive = false
	if not att.is_alive():
		att.alive = false
	return {"forecast": fc, "log": log, "dmg_to_defender": dmg_def, "dmg_to_attacker": dmg_att}
