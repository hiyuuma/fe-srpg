extends TestBase
## A03: ch3-ch6 enemy/NPC data spawning + MapRules scripted events
## (ch6 truth reveal -> reinforcements + victory condition change).

const MapLoader = preload("res://src/ui/map_loader.gd")
const MapRules = preload("res://src/core/map_rules.gd")

var db: DataDB

func load_units(map_id: String) -> Array:
	var loaded: Dictionary = MapLoader.load_map(db, "res://data/maps/%s.json" % map_id)
	return [loaded["meta"], loaded["grid"],
		MapLoader.spawn_units(db, loaded["meta"])]

func by_id(units: Array, id: String) -> Unit:
	for u in units:
		if u.id == id:
			return u
	return null

func count_faction(units: Array, f: String) -> int:
	var n := 0
	for u in units:
		if u.faction == f: n += 1
	return n

func run() -> void:
	db = DataDB.load_default()

	# --- enemy data: every spawn id resolves into a live unit ---
	for map_id in ["ch3", "ch4", "ch5", "ch6"]:
		var r: Array = load_units(map_id)
		var u: Array = r[2]
		ok(count_faction(u, "player") == 10, "%s spawns 10 players" % map_id)
		ok(count_faction(u, "enemy") >= 10, "%s spawns enemy force" % map_id)
		for x in u:
			ok(x.hp > 0 and x.is_alive(), "%s unit %s alive" % [map_id, x.id])
			ok(x.weapon_id != "", "%s unit %s armed" % [map_id, x.id])

	# stat escalation: bosses get tougher chapter over chapter
	var gotz: Unit = by_id(load_units("ch3")[2], "gotz")
	var volk: Unit = by_id(load_units("ch4")[2], "volk")
	var broker: Unit = by_id(load_units("ch5")[2], "broker")
	var mask: Unit = by_id(load_units("ch6")[2], "mask_officer")
	for b in [gotz, volk, broker, mask]:
		ok(b.is_boss, "boss flag on %s" % b.id)
	ok(int(volk.stats["hp"]) > int(gotz.stats["hp"]), "volk tougher than gotz")
	ok(int(mask.stats["hp"]) > int(broker.stats["hp"]), "mask toughest boss")
	eq(broker.class_id, "spy_master", "broker class")

	# npcs
	eq(by_id(load_units("ch4")[2], "inspector").faction, "npc", "ch4 inspector npc")
	eq(by_id(load_units("ch6")[2], "delegates").faction, "npc", "ch6 delegates npc")

	# --- ch6 survive victory before reveal ---
	var r6: Array = load_units("ch6")
	var m6: Dictionary = r6[0]
	var u6: Array = r6[2]
	m6["_turn"] = 3
	eq(MapRules.evaluate(m6, u6), "ongoing", "ch6 ongoing mid-defense")
	m6["_turn"] = 6
	eq(MapRules.evaluate(m6, u6), "victory", "ch6 victory after 6 turns")
	m6["_turn"] = 3
	by_id(u6, "delegates").alive = false
	eq(MapRules.evaluate(m6, u6), "defeat", "ch6 defeat if delegates fall")
	by_id(u6, "delegates").alive = true

	# --- truth reveal event: flag trigger (seal_bearer death) ---
	var ctx := {"turn": 2, "flags": {}}
	var fx: Dictionary = MapRules.apply_events(m6, u6, ctx)
	eq(fx["spawns"].size(), 0, "no event before conditions")
	eq(fx["victory_changed"], false, "victory unchanged early")

	ctx["flags"]["truth_signal"] = true
	fx = MapRules.apply_events(m6, u6, ctx)
	eq(fx["spawns"].size(), 5, "reveal spawns second wave")
	ok(fx["flags"].has("truth_revealed"), "reveal sets truth_revealed flag")
	ok(fx["victory_changed"], "reveal flips victory")
	eq(m6["victory"]["type"], "defeat_all", "victory now rout")
	eq(m6["victory"].get("protect", []), ["delegates"], "protect kept after flip")

	# once-only
	fx = MapRules.apply_events(m6, u6, {"turn": 9, "flags": {}})
	eq(fx["spawns"].size(), 0, "event fires exactly once")
	eq(m6.get("_fired_events", []), ["truth_reveal"], "fired id recorded")

	# --- fresh map: turn trigger fires without flag ---
	var r6b: Array = load_units("ch6")
	var m6b: Dictionary = r6b[0]
	var u6b: Array = r6b[2]
	var fx2: Dictionary = MapRules.apply_events(m6b, u6b, {"turn": 4, "flags": {}})
	eq(fx2["spawns"].size(), 5, "turn>=4 also triggers reveal")

	# unit_dead condition path (same truth via killing the courier)
	var mtest := {"events": [{"id": "e", "when": {"unit_dead": "seal_bearer"},
		"set_flags": ["x"]}]}
	var fx3: Dictionary = MapRules.apply_events(mtest, u6b, {"turn": 1, "flags": {}})
	eq(fx3["flags"].size(), 0, "unit_dead not met while alive")
	by_id(u6b, "seal_bearer").alive = false
	fx3 = MapRules.apply_events(mtest, u6b, {"turn": 1, "flags": {}})
	eq(fx3["flags"], ["x"], "unit_dead condition fires")

	# spawned event units materialize correctly
	var spawn_def: Dictionary = r6[0]["events"][0]["spawns"][0]
	var su: Unit = MapLoader._spawn_one(db, spawn_def, "enemy")
	ok(su.id == "ff_sword" and su.faction == "enemy" and su.hp > 0,
		"event spawn materializes")
	eq(by_id(u6, "seal_bearer").flag_on_death, "truth_signal",
		"seal_bearer carries reveal flag")
