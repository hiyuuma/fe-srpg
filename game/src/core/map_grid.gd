class_name MapGrid
extends RefCounted
## Tile grid + terrain effects + Dijkstra movement range / pathfinding (F01).
## Terrain data (move cost, def, avo, heal) comes from balance.json via DataDB.

var width: int = 0
var height: int = 0
var tiles: Array = []          # tiles[y][x] = terrain id String
var db: DataDB

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const IMPASSABLE := 99

func _init(db_: DataDB, width_: int, height_: int, fill := "plain") -> void:
	db = db_
	width = width_
	height = height_
	for y in height:
		var row := []
		for x in width:
			row.append(fill)
		tiles.append(row)

func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height

func set_terrain(p: Vector2i, id: String) -> void:
	tiles[p.y][p.x] = id

func terrain_at(p: Vector2i) -> String:
	return tiles[p.y][p.x]

func terrain_def(p: Vector2i) -> int:
	return int(db.terrain(terrain_at(p)).get("def", 0))

func terrain_avo(p: Vector2i) -> int:
	return int(db.terrain(terrain_at(p)).get("avo", 0))

func terrain_heal(p: Vector2i) -> int:
	return int(db.terrain(terrain_at(p)).get("heal", 0))

func move_cost(p: Vector2i, flyer: bool) -> int:
	var t: Dictionary = db.terrain(terrain_at(p))
	return int(t.get("fly_move" if flyer else "move", 1))

## Dijkstra over move costs. blocked: cells a unit cannot end on / pass through
## (enemy-occupied); friendly occupied cells should be passable, so callers pass
## enemy positions only. Returns {Vector2i: cost}.
func reachable_range(start: Vector2i, mov: int, flyer: bool, blocked: Dictionary = {}) -> Dictionary:
	var cost := {start: 0}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var best_i := 0
		for i in range(1, frontier.size()):
			if cost[frontier[i]] < cost[frontier[best_i]]:
				best_i = i
		var cur: Vector2i = frontier[best_i]
		frontier.remove_at(best_i)
		for d in DIRS:
			var n: Vector2i = cur + d
			if not in_bounds(n) or blocked.has(n):
				continue
			var c: int = move_cost(n, flyer)
			if c >= IMPASSABLE:
				continue
			var nc: int = cost[cur] + c
			if nc <= mov and (not cost.has(n) or nc < cost[n]):
				cost[n] = nc
				if not frontier.has(n):
					frontier.append(n)
	return cost

## Reconstruct a shortest path start->goal using the cost map from
## reachable_range. Returns Array[Vector2i] including start and goal, or [].
func find_path(start: Vector2i, goal: Vector2i, cost_map: Dictionary, flyer: bool, blocked: Dictionary = {}) -> Array[Vector2i]:
	if not cost_map.has(goal):
		return []
	var path: Array[Vector2i] = [goal]
	var cur: Vector2i = goal
	while cur != start:
		var next := Vector2i(-1, -1)
		var best: int = cost_map[cur]
		for d in DIRS:
			var n: Vector2i = cur + d
			if cost_map.has(n) and cost_map[n] < best:
				best = cost_map[n]
				next = n
		if next.x < 0:
			return []
		path.push_front(next)
		cur = next
	return path
