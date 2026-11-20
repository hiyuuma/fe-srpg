class_name EnemyAI
extends RefCounted
## Minimal enemy AI (F03): attack the best target in range, else advance
## toward the nearest foe. Bosses hold position.

const Combat = preload("res://src/core/combat.gd")
const MapGrid = preload("res://src/core/map_grid.gd")

var db: DataDB
var cbt: Combat

func _init(db_: DataDB) -> void:
	db = db_
	cbt = Combat.new(db)

static func _dist(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

## Collect all cells from which `u` can attack `target`: any cell within
## weapon range of target.pos. `cells`: candidate standing cells.
func _attack_cells(u: Unit, target: Unit, cells: Dictionary) -> Array[Vector2i]:
	var w: Dictionary = db.weapon(u.weapon_id)
	var rmin: int = int(w.get("rng_min", 1))
	var rmax: int = int(w.get("rng_max", 1))
	var out: Array[Vector2i] = []
	for c in cells:
		var d: int = _dist(c, target.pos)
		if d >= rmin and d <= rmax:
			out.append(c)
	return out

## Decide one enemy action.
## units: all units on the map (used for occupancy + target list).
## Returns {"action": "attack"|"move"|"wait", "dest": Vector2i, "target": Unit|null}
func decide(u: Unit, grid: MapGrid, units: Array) -> Dictionary:
	# aftermath: units whose commander fell break off the attack
	if u.retreating:
		return {"action": "wait", "dest": u.pos, "target": null}
	var foes: Array = []
	var blocked := {}
	for o in units:
		if not o.is_alive() or o == u:
			continue
		if o.faction != u.faction:
			foes.append(o)
			blocked[o.pos] = true
		else:
			blocked[o.pos] = true   # cannot stand on allies; simplify: block too
	# foes' cells are blocked for movement but attackable
	var reach: Dictionary = grid.reachable_range(u.pos, u.mov(db), u.flyer, blocked)

	# 1) attack in current position first (bosses only do this)
	var best := {}
	for t in foes:
		if cbt.in_range(u, t):
			best = _score_target(u, t, u.pos, grid)
	if not best.is_empty():
		return {"action": "attack", "dest": u.pos, "target": best["target"]}
	if u.is_boss:
		return {"action": "wait", "dest": u.pos, "target": null}

	# 2) move + attack: best target/damage across reachable cells
	for t in foes:
		for cell in _attack_cells(u, t, reach):
			var s: Dictionary = _score_target(u, t, cell, grid)
			if s.get("score", -1) > best.get("score", -1):
				best = s
	if not best.is_empty():
		return {"action": "attack", "dest": best["cell"], "target": best["target"]}

	# 3) advance toward nearest foe
	if foes.is_empty():
		return {"action": "wait", "dest": u.pos, "target": null}
	var nearest: Unit = foes[0]
	for t in foes:
		if _dist(u.pos, t.pos) < _dist(u.pos, nearest.pos):
			nearest = t
	var dest: Vector2i = u.pos
	var best_d := _dist(u.pos, nearest.pos)
	for cell in reach:
		var d: int = _dist(cell, nearest.pos)
		if d < best_d:
			best_d = d
			dest = cell
	if dest == u.pos:
		return {"action": "wait", "dest": u.pos, "target": null}
	return {"action": "move", "dest": dest, "target": nearest}

## Score = expected damage proxy (dmg * hit%), tiebreak on raw damage.
func _score_target(u: Unit, t: Unit, from: Vector2i, grid: MapGrid) -> Dictionary:
	var w: Dictionary = db.weapon(u.weapon_id)
	var rmin: int = int(w.get("rng_min", 1))
	var rmax: int = int(w.get("rng_max", 1))
	var d: int = _dist(from, t.pos)
	if d < rmin or d > rmax:
		return {}
	var dmg: int = cbt.damage(u, t)
	var hit: int = cbt.hit_rate(u, t, grid.terrain_avo(t.pos))
	var can_kill := dmg >= t.hp
	var score: int = dmg * hit + (100000 if can_kill else 0)
	return {"score": score, "target": t, "cell": from}
