extends TestBase
## B01: war-arc maps ch7-ch15 structural validation — terrain ids,
## bounds, walkable spawns, victory blocks, war-arc scale (reinforcements
## or events on most maps), persuade/aftermath wiring on boss chapters.

const MapLoader = preload("res://src/ui/map_loader.gd")

var db: DataDB

const IMPASSABLE := ["wall", "cliff"]
const WAR_MAPS := ["ch7", "ch8", "ch9", "ch10", "ch11", "ch12", "ch13", "ch14", "ch15"]

func load_meta(map_id: String) -> Dictionary:
	var loaded: Dictionary = MapLoader.load_map(db, "res://data/maps/%s.json" % map_id)
	return loaded["meta"]

func terrain_at(m: Dictionary, x: int, y: int) -> String:
	return str(m["tiles"][y * int(m["width"]) + x])

func check_spawns(m: Dictionary, key: String) -> int:
	var n := 0
	for sp in m.get(key, []):
		n += 1
		var x := int(sp["x"]); var y := int(sp["y"])
		ok(x >= 0 and x < int(m["width"]), "%s %s x in bounds" % [m["id"], key])
		ok(y >= 0 and y < int(m["height"]), "%s %s y in bounds" % [m["id"], key])
		ok(not terrain_at(m, x, y) in IMPASSABLE,
			"%s %s (%d,%d) on walkable tile" % [m["id"], key, x, y])
		ok(db.char_def(str(sp["id"])) != {}, "%s %s id '%s' known" % [m["id"], key, sp["id"]])
	return n

func run() -> void:
	db = DataDB.load_default()
	var valid: Array = db.balance["terrain"].keys()

	for map_id in WAR_MAPS:
		var m := load_meta(map_id)
		eq(m["chapter"], map_id, "%s chapter id" % map_id)
		ok(m.get("war", false), "%s flagged war phase" % map_id)
		eq(int(m["width"]) * int(m["height"]), m["tiles"].size(), "%s tile count" % map_id)
		for t in m["tiles"]:
			ok(str(t) in valid, "%s terrain '%s' known" % [map_id, t])
		check_spawns(m, "player_spawns")
		var enemies := check_spawns(m, "enemy_spawns")
		check_spawns(m, "npc_spawns")
		check_spawns(m, "deploy_if_roster")
		# war-arc scale: bigger armies than academy maps (10-14)
		ok(enemies >= 12, "%s war-scale enemy force (%d)" % [map_id, enemies])
		for wave in m.get("reinforcements", []):
			for sp in wave.get("spawns", []):
				var x := int(sp["x"]); var y := int(sp["y"])
				ok(x >= 0 and x < int(m["width"]) and y >= 0 and y < int(m["height"]),
					"%s reinforcement in bounds" % map_id)
				ok(not terrain_at(m, x, y) in IMPASSABLE,
					"%s reinforcement walkable" % map_id)
		ok(m.has("victory"), "%s victory block" % map_id)

	# persuade chapters wire F05 blocks; lothar explicitly never
	for map_id in ["ch8", "ch10", "ch11", "ch15"]:
		var m := load_meta(map_id)
		ok(m.has("persuade"), "%s persuade block" % map_id)
		var p: Dictionary = m["persuade"]
		ok(p.get("talkers", []).size() >= 1, "%s persuade talkers" % map_id)
		ok(String(p.get("dialogue", "")).begins_with(map_id + "_boss"),
			"%s boss dialogue id" % map_id)
		ok(m.has("aftermath"), "%s aftermath block" % map_id)
		var target := String(p["target"])
		ok(m["aftermath"].has(target), "%s aftermath for %s" % [map_id, target])
		eq(String(m["aftermath"][target].get("fall_dialogue", "")),
			"%s_fall_%s" % [map_id, target], "%s fall dialogue id" % map_id)

	var m13 := load_meta("ch13")
	eq(bool(m13["persuade"]["cond"].get("never", false)), true,
		"lothar persuade explicitly never")

	# chapter-specific conditions per scenario draft
	var m7 := load_meta("ch7")
	eq(m7["victory"]["type"], "survive", "ch7 escape/defend map")
	var m9 := load_meta("ch9")
	eq(m9["victory"].get("protect", []), ["mireille", "sigrid"], "ch9 rescue protect")
	var m10 := load_meta("ch10")
	eq(m10["persuade"]["cond"].get("flags", []), ["overseer_down"], "ch10 tactic flag")
	var m11 := load_meta("ch11")
	eq(m11["persuade"]["cond"].get("flags", []), ["hostage_saved"], "ch11 tactic flag")
	var m12 := load_meta("ch12")
	eq(m12["victory"].get("protect", []), ["lydia"], "ch12 protects lydia")
	var m15 := load_meta("ch15")
	eq(m15["persuade"]["cond"].get("flags", []),
		["evidence_secured", "truth_exposed"], "ch15 ending flags")
