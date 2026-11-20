extends TestBase
## A01: ch3-ch6 map JSON structural validation (terrain ids, bounds,
## spawn tiles walkable, victory/event metadata). Unit spawning is
## covered by test_a03 once enemy data lands.

const MapLoader = preload("res://src/ui/map_loader.gd")

var db: DataDB

const IMPASSABLE := ["wall", "cliff"]

func load_meta(map_id: String) -> Dictionary:
	var loaded: Dictionary = MapLoader.load_map(db, "res://data/maps/%s.json" % map_id)
	return loaded["meta"]

func terrain_at(m: Dictionary, x: int, y: int) -> String:
	return str(m["tiles"][y * int(m["width"]) + x])

func check_spawns(m: Dictionary, key: String, ids_known := false) -> int:
	var n := 0
	for sp in m.get(key, []):
		n += 1
		var x := int(sp["x"]); var y := int(sp["y"])
		ok(x >= 0 and x < int(m["width"]), "%s %s x in bounds" % [m["id"], key])
		ok(y >= 0 and y < int(m["height"]), "%s %s y in bounds" % [m["id"], key])
		ok(not terrain_at(m, x, y) in IMPASSABLE,
			"%s %s (%d,%d) on walkable tile" % [m["id"], key, x, y])
		if ids_known:
			ok(db.char_def(str(sp["id"])) != {}, "%s %s id '%s' known" % [m["id"], key, sp["id"]])
	return n

func run() -> void:
	db = DataDB.load_default()
	var valid: Array = db.balance["terrain"].keys()

	for map_id in ["ch3", "ch4", "ch5", "ch6"]:
		var m := load_meta(map_id)
		eq(m["chapter"], map_id, "%s chapter id" % map_id)
		eq(int(m["width"]) * int(m["height"]), m["tiles"].size(), "%s tile count" % map_id)
		for t in m["tiles"]:
			ok(str(t) in valid, "%s terrain '%s' known" % [map_id, t])
		eq(check_spawns(m, "player_spawns", true), 10, "%s deploys 10" % map_id)
		var bosses := 0
		for sp in m["enemy_spawns"]:
			if sp.get("boss", false): bosses += 1
		eq(bosses, 1, "%s exactly one boss" % map_id)
		check_spawns(m, "enemy_spawns")
		check_spawns(m, "npc_spawns")
		for wave in m.get("reinforcements", []):
			for sp in wave.get("spawns", []):
				var x := int(sp["x"]); var y := int(sp["y"])
				ok(x >= 0 and x < int(m["width"]) and y >= 0 and y < int(m["height"]),
					"%s reinforcement in bounds" % map_id)
		ok(m.has("victory"), "%s victory block" % map_id)

	# chapter-specific checks
	var m4 := load_meta("ch4")
	eq(m4["victory"].get("protect", []), ["inspector"], "ch4 protects inspector")
	var m6 := load_meta("ch6")
	eq(m6["victory"]["type"], "survive", "ch6 starts as defend map")
	eq(int(m6["victory"]["turns"]), 6, "ch6 defend turns")
	ok(m6.has("events"), "ch6 has event triggers")
	eq(m6["events"].size(), 1, "ch6 one reveal event")
	eq(m6["events"][0]["victory"]["type"], "defeat_all",
		"ch6 victory flips to rout after reveal")
