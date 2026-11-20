class_name Growth
extends RefCounted
## EXP / level-up / class data (F04). Random or fixed growth, switchable
## via balance.json growth.mode or constructor arg.

var db: DataDB
var rng: RandomNumberGenerator
var mode: String

func _init(db_: DataDB, seed: int = 0, mode_override := "") -> void:
	db = db_
	rng = RandomNumberGenerator.new()
	rng.seed = seed
	mode = mode_override if mode_override != "" else str(db.growth().get("mode", "random"))

## EXP for defeating/damaging an enemy. `defeated` adds kill bonus.
func exp_for_combat(att_level: int, def_level: int, defeated: bool) -> int:
	var g: Dictionary = db.growth()
	var e: int = int(g["exp_base"]) + (def_level - att_level) * int(g["exp_level_diff_mult"])
	if defeated:
		e += int(g["exp_kill_bonus"])
	return maxi(e, 1)

func exp_for_staff() -> int:
	return int(db.growth()["exp_staff"])

## Add EXP; returns array of per-level-up gained-stat dicts (may be empty).
func gain_exp(u: Unit, char_id: String, amount: int) -> Array:
	var cap: int = int(db.growth()["level_cap"])
	var results: Array = []
	if u.level >= cap:
		u.exp = 0
		return results
	u.exp += amount
	while u.exp >= 100 and u.level < cap:
		u.exp -= 100
		u.level += 1
		results.append(level_up(u, char_id))
	if u.level >= cap:
		u.exp = 0
	return results

## One level-up. Returns {stat: gained} for stats that grew.
func level_up(u: Unit, char_id: String) -> Dictionary:
	var growth: Dictionary = db.char_def(char_id).get("growth", {})
	var gained := {}
	for stat in growth:
		var rate: int = int(growth[stat])
		if mode == "fixed":
			var acc: int = int(u.growth_acc.get(stat, 0)) + rate
			var n: int = acc / 100
			u.growth_acc[stat] = acc - n * 100
			if n > 0:
				u.stats[stat] = int(u.stats.get(stat, 0)) + n
				gained[stat] = n
		else:
			if rng.randi_range(0, 99) < rate:
				u.stats[stat] = int(u.stats.get(stat, 0)) + 1
				gained[stat] = 1
	return gained

## Class-change data lookups (branch options; selection UI is Phase 3).
func promote_options(u: Unit) -> Array:
	return db.class_def(u.class_id).get("promotes_to", [])

func can_promote(u: Unit, min_level: int = 10) -> bool:
	return u.level >= min_level and not promote_options(u).is_empty()

## Apply a class change: swap class id, keep level/stats (bonuses are a
## later balancing concern; structure is what matters for F04).
func promote(u: Unit, new_class: String) -> bool:
	if not promote_options(u).has(new_class):
		return false
	u.class_id = new_class
	u.flyer = db.class_def(new_class).get("flyer", u.flyer)
	u.level = 1
	return true
