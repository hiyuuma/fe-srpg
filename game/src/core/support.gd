class_name SupportSystem
extends RefCounted
## Support/bond points, C/B/A ranks, persuade conditions (F05).
## Rank A only unlocks during the war phase (per design).

var db: DataDB
var points: Dictionary = {}          # "idA|idB" (sorted) -> int
const RANK_ORDER := {"": 0, "C": 1, "B": 2, "A": 3}

func _init(db_: DataDB) -> void:
	db = db_

static func pair_key(a: String, b: String) -> String:
	return "|".join([a, b] if a < b else [b, a])

func get_points(a: String, b: String) -> int:
	return int(points.get(pair_key(a, b), 0))

func add_points(a: String, b: String, n: int) -> void:
	var k := pair_key(a, b)
	points[k] = int(points.get(k, 0)) + n

func on_adjacent_turn(a: String, b: String) -> void:
	add_points(a, b, int(db.support()["points_per_adjacent_turn"]))

func on_combat_together(a: String, b: String) -> void:
	add_points(a, b, int(db.support()["points_per_combat_together"]))

func on_base_talk(a: String, b: String) -> void:
	add_points(a, b, int(db.support()["points_per_base_talk"]))

## Highest attainable rank given accumulated points and phase.
func rank(a: String, b: String, war_phase := false) -> String:
	var p: int = get_points(a, b)
	var th: Dictionary = db.support()["thresholds"]
	if p >= int(th["A"]) and war_phase:
		return "A"
	if p >= int(th["B"]):
		return "B"
	if p >= int(th["C"]):
		return "C"
	return ""

## Persuade condition evaluation (F05/F08 説得).
## cond fields (all optional, all must hold):
##   "rank": minimum support rank e.g. "B"
##   "pairs": [[a,b],...] the rank check applies to ANY of these pairs
##   "flags": [name,...] ctx.flags must mark all true (e.g. watcher defeated)
##   "allies_alive": [id,...] all must be alive in ctx.alive
##   "never": true marks a boss who can never be persuaded (e.g. Lothar);
##     the talk command still appears for the boss dialogue, but the
##     persuade resolution always fails.
## ctx: {"war_phase": bool, "flags": Dictionary, "alive": Dictionary}
func can_persuade(cond: Dictionary, ctx: Dictionary) -> bool:
	if cond.get("never", false):
		return false
	var war: bool = ctx.get("war_phase", false)
	var need_rank: String = cond.get("rank", "B")
	var pairs: Array = cond.get("pairs", [])
	var rank_ok := pairs.is_empty()
	for pr in pairs:
		if RANK_ORDER[rank(pr[0], pr[1], war)] >= RANK_ORDER[need_rank]:
			rank_ok = true
			break
	if not rank_ok:
		return false
	var flags: Dictionary = ctx.get("flags", {})
	for f in cond.get("flags", []):
		if not flags.get(f, false):
			return false
	var alive: Dictionary = ctx.get("alive", {})
	for id in cond.get("allies_alive", []):
		if not alive.get(id, false):
			return false
	return true

func to_dict() -> Dictionary:
	return points.duplicate()

func from_dict(d: Dictionary) -> void:
	points = d.duplicate()
