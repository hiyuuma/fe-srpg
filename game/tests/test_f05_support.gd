extends TestBase

const SupportSystem = preload("res://src/core/support.gd")

var db: DataDB
var sup: SupportSystem

func run() -> void:
	db = DataDB.load_default()
	sup = SupportSystem.new(db)

	# accumulation sources
	sup.on_adjacent_turn("ren", "dirk")            # +3
	sup.on_combat_together("ren", "dirk")          # +2
	sup.on_base_talk("ren", "dirk")                # +8
	eq(sup.get_points("ren", "dirk"), 13, "points accumulate")
	eq(sup.get_points("dirk", "ren"), 13, "pair symmetric")

	# thresholds C20 B60 A120
	for i in 2: sup.on_base_talk("ren", "dirk")    # +16 -> 29
	eq(sup.rank("ren", "dirk"), "C", "rank C at >=20")
	for i in 4: sup.on_base_talk("ren", "dirk")    # +32 -> 61
	eq(sup.rank("ren", "dirk"), "B", "rank B at >=60")
	for i in 8: sup.on_base_talk("ren", "dirk")    # +64 -> 125
	eq(sup.rank("ren", "dirk", false), "B", "A locked in academy")
	eq(sup.rank("ren", "dirk", true), "A", "A unlocked in war")

	# persuade: nicholas via ren-or-dirk rank B + watcher flag
	var cond := {
		"rank": "B",
		"pairs": [["ren", "nicholas"], ["dirk", "nicholas"]],
		"flags": ["watcher_down"],
	}
	var ctx := {"war_phase": true, "flags": {}, "alive": {}}
	ok(not sup.can_persuade(cond, ctx), "no rank -> no persuade")
	for i in 8: sup.on_base_talk("ren", "nicholas")   # 64 -> B
	ok(not sup.can_persuade(cond, ctx), "rank B but flag missing")
	ctx["flags"]["watcher_down"] = true
	ok(sup.can_persuade(cond, ctx), "rank B + flag -> persuade")

	# rank achieved only via pair not in list
	var cond2 := {"rank": "B", "pairs": [["emile", "nicholas"]]}
	ok(not sup.can_persuade(cond2, ctx), "wrong pair fails")

	# allies_alive condition
	var cond3 := {"pairs": [], "allies_alive": ["severina", "lydia"]}
	ctx["alive"] = {"severina": true, "lydia": false}
	ok(not sup.can_persuade(cond3, ctx), "dead required ally blocks")
	ctx["alive"]["lydia"] = true
	ok(sup.can_persuade(cond3, ctx), "all required allies alive")

	# serialization round trip
	var d: Dictionary = sup.to_dict()
	var sup2 := SupportSystem.new(db)
	sup2.from_dict(d)
	eq(sup2.get_points("ren", "dirk"), 125, "serialize round trip")
