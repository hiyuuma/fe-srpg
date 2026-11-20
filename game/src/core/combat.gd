class_name Combat
extends RefCounted
## Battle calculation + forecast (F02). Pure functions; no scene/state.

var db: DataDB

func _init(db_: DataDB) -> void:
	db = db_

## Returns {"hit": int, "dmg": int} triangle adjustment. Positive when
## attacker's weapon type beats defender's; negative when it loses.
func triangle(atk_type: String, def_type: String) -> Dictionary:
	var c: Dictionary = db.combat()
	for tri_key in ["phys_triangle", "magic_triangle"]:
		var tri: Dictionary = c[tri_key]
		if tri.has(atk_type) and tri.has(def_type):
			if tri[atk_type] == def_type:
				return {"hit": int(c["triangle_hit"]), "dmg": int(c["triangle_dmg"])}
			if tri[def_type] == atk_type:
				return {"hit": -int(c["triangle_hit"]), "dmg": -int(c["triangle_dmg"])}
	return {"hit": 0, "dmg": 0}

func attack_power(u: Unit) -> int:
	var w: Dictionary = db.weapon(u.weapon_id)
	var stat: String = "mag" if w.get("magic", false) else "str"
	return int(u.stats.get(stat, 0)) + int(w.get("might", 0))

func hit_rate(att: Unit, def: Unit, def_terrain_avo: int = 0) -> int:
	var c: Dictionary = db.combat()
	var w: Dictionary = db.weapon(att.weapon_id)
	var dw: Dictionary = db.weapon(def.weapon_id)
	var tri: Dictionary = triangle(w.get("type", ""), dw.get("type", ""))
	var hit: int = int(w.get("hit", 0)) + int(att.stats.get("skl", 0)) * int(c["hit_skl_mult"]) \
		+ int(att.stats.get("lck", 0)) / int(c["hit_lck_div"]) + tri["hit"]
	var avo: int = int(def.stats.get("spd", 0)) * int(c["avo_spd_mult"]) \
		+ int(def.stats.get("lck", 0)) * int(c["avo_lck_mult"]) + def_terrain_avo
	return clampi(hit - avo, 0, 100)

func crit_rate(att: Unit, def: Unit) -> int:
	var c: Dictionary = db.combat()
	var w: Dictionary = db.weapon(att.weapon_id)
	var crit: int = int(w.get("crit", 0)) + int(att.stats.get("skl", 0)) / int(c["crit_skl_div"])
	return clampi(crit - int(def.stats.get("lck", 0)), 0, 100)

func damage(att: Unit, def: Unit, crit := false) -> int:
	var c: Dictionary = db.combat()
	var w: Dictionary = db.weapon(att.weapon_id)
	var dw: Dictionary = db.weapon(def.weapon_id)
	var tri: Dictionary = triangle(w.get("type", ""), dw.get("type", ""))
	var def_stat: String = "res" if w.get("magic", false) else "def"
	var dmg: int = attack_power(att) - int(def.stats.get(def_stat, 0)) + tri["dmg"]
	if crit:
		dmg *= int(c["crit_multiplier"])
	return maxi(dmg, int(c["min_damage"]))

func can_followup(att: Unit, def: Unit) -> bool:
	return int(att.stats.get("spd", 0)) - int(def.stats.get("spd", 0)) >= int(db.combat()["followup_speed_diff"])

func in_range(att: Unit, def: Unit) -> bool:
	var w: Dictionary = db.weapon(att.weapon_id)
	var dist: int = absi(att.pos.x - def.pos.x) + absi(att.pos.y - def.pos.y)
	return dist >= int(w.get("rng_min", 1)) and dist <= int(w.get("rng_max", 1))

## Full forecast for one engagement att -> def at def's position.
## Returns per-side {dmg, hit, crit, attacks} and whether each side strikes.
func forecast(att: Unit, def: Unit, grid: MapGrid = null) -> Dictionary:
	var avo_d := 0
	var avo_a := 0
	if grid != null:
		avo_d = grid.terrain_avo(def.pos)
		avo_a = grid.terrain_avo(att.pos)
	var res := {
		"attacker": {"dmg": damage(att, def), "hit": hit_rate(att, def, avo_d),
			"crit": crit_rate(att, def), "attacks": 2 if can_followup(att, def) else 1},
		"defender": null,
	}
	if in_range(def, att) and db.weapon(def.weapon_id).get("might", 0) > 0:
		res["defender"] = {"dmg": damage(def, att), "hit": hit_rate(def, att, avo_a),
			"crit": crit_rate(def, att), "attacks": 2 if can_followup(def, att) else 1}
	return res
