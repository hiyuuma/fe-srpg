extends TestBase
## F01: terrain costs, dijkstra range, path reconstruction, flying.

func _grid() -> MapGrid:
	var db := DataDB.load_default()
	var g := MapGrid.new(db, 6, 5)
	# row layout (y=1): forest at x=2, wall at x=3, river x=4, bridge x=4? keep simple
	g.set_terrain(Vector2i(2, 1), "forest")
	g.set_terrain(Vector2i(3, 1), "forest")
	g.set_terrain(Vector2i(4, 1), "wall")
	g.set_terrain(Vector2i(4, 2), "river")
	g.set_terrain(Vector2i(4, 3), "bridge")
	return g

func run() -> void:
	var g := _grid()

	# terrain lookup
	eq(g.terrain_def(Vector2i(2, 1)), 1, "forest def")
	eq(g.terrain_avo(Vector2i(2, 1)), 20, "forest avo")
	eq(g.move_cost(Vector2i(2, 1), false), 2, "forest move cost")
	eq(g.move_cost(Vector2i(4, 1), false), 99, "wall impassable ground")

	# movement range: mov 3 from (0,0) on open plain
	var g2 := MapGrid.new(DataDB.load_default(), 6, 5)
	var r: Dictionary = g2.reachable_range(Vector2i(0, 0), 3, false)
	eq(r.size(), 10, "diamond range size mov3")
	ok(r.has(Vector2i(3, 0)) and r.has(Vector2i(0, 3)), "range corners")
	ok(not r.has(Vector2i(4, 0)), "out of range excluded")

	# forest costs 2: mov 2 from (1,1) can reach (2,1) but not (3,1)
	var r2: Dictionary = g.reachable_range(Vector2i(1, 1), 2, false)
	ok(r2.has(Vector2i(2, 1)), "enter forest with mov2")
	ok(not r2.has(Vector2i(3, 1)), "second forest too far")

	# wall blocks ground, flyer ignores
	ok(not g.reachable_range(Vector2i(3, 1), 3, false).has(Vector2i(5, 1)), "wall stops ground")
	ok(g.reachable_range(Vector2i(3, 1), 5, true).has(Vector2i(5, 1)), "flyer crosses wall")

	# river blocks ground, bridge passable
	ok(not g.reachable_range(Vector2i(4, 4), 2, false).has(Vector2i(4, 2)), "river blocks ground")
	var r3: Dictionary = g.reachable_range(Vector2i(4, 4), 2, false)
	ok(r3.has(Vector2i(4, 3)), "bridge passable")

	# blocked cells (enemies)
	var rb: Dictionary = g2.reachable_range(Vector2i(0, 0), 3, false, {Vector2i(1, 0): true})
	ok(not rb.has(Vector2i(2, 0)), "cannot pass through blocked cell")

	# path reconstruction
	var rm: Dictionary = g2.reachable_range(Vector2i(0, 0), 4, false)
	var path: Array[Vector2i] = g2.find_path(Vector2i(0, 0), Vector2i(2, 2), rm, false)
	eq(path.size(), 5, "path length start..goal")
	eq(path[0], Vector2i(0, 0), "path start")
	eq(path[4], Vector2i(2, 2), "path goal")
	ok(g2.find_path(Vector2i(0, 0), Vector2i(5, 4), rm, false).is_empty(), "unreachable path empty")
