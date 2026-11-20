extends TestBase
## S04: ch8 persuade demo — F05 condition evaluation against the map data,
## retreat on success, victory condition flips to rout.

const MapLoader = preload("res://src/ui/map_loader.gd")
const MapRules = preload("res://src/core/map_rules.gd")
const SupportSystem = preload("res://src/core/support.gd")

var db: DataDB

func run() -> void:
	db = DataDB.load_default()
	var loaded: Dictionary = MapLoader.load_map(db, "res://data/maps/ch8_model.json")
	var meta: Dictionary = loaded["meta"]
	var units: Array = MapLoader.spawn_units(db, meta)
	var p: Dictionary = meta["persuade"]

	eq(String(p["target"]), "nicholas", "persuade target")
	ok("ren" in p["talkers"] and "dirk" in p["talkers"], "talkers ren+dirk")
	eq(String(p["dialogue"]), "ch8_boss_nicholas", "boss dialogue id")

	var sup := SupportSystem.new(db)
	# slice init: both pairs seeded at B
	for k in meta["init_supports"]:
		sup.points[k] = int(meta["init_supports"][k])

	var alive := {"ren": true, "dirk": true}
	var ctx := {"war_phase": true, "flags": {"watcher_down": true}, "alive": alive}
	var cond: Dictionary = p["cond"]
	ok(sup.can_persuade(cond, ctx), "B rank + watcher down -> can persuade")

	# watcher still alive -> condition fails
	var ctx2 := {"war_phase": true, "flags": {}, "alive": alive}
	ok(not sup.can_persuade(cond, ctx2), "watcher alive -> cannot persuade")

	# support below B -> fails even with watcher down
	var sup2 := SupportSystem.new(db)
	sup2.add_points("dirk", "nicholas", 59)
	var ctx3 := {"war_phase": true, "flags": {"watcher_down": true}, "alive": alive}
	ok(not sup2.can_persuade(cond, ctx3), "below B -> cannot persuade")

	# academy phase (war_phase=false): B still counts (B is below A gate)
	ok(sup.can_persuade(cond, {"war_phase": false,
		"flags": {"watcher_down": true}, "alive": alive}),
		"non-war ctx still evaluates B")

	# apply: nicholas retreats, victory becomes defeat_all
	ok(MapRules.apply_persuade(meta, units, "nicholas"), "apply_persuade ok")
	var nk: Unit
	for u in units:
		if u.id == "nicholas": nk = u
	ok(not nk.is_alive(), "nicholas retreated")
	eq(meta["victory"]["type"], "defeat_all", "victory -> rout")
	eq(MapRules.evaluate(meta, units), "ongoing", "ongoing while enemies remain")
	for u in units:
		if u.faction == "enemy": u.alive = false
	eq(MapRules.evaluate(meta, units), "victory", "victory after rout")
	ok(not MapRules.apply_persuade(meta, units, "nicholas"),
		"cannot persuade a gone target")
