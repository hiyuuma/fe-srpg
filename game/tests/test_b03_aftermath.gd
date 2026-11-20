extends TestBase
## B03: aftermath engine — relic on death tile, squad morale break,
## fell_/saved_ flags, never-persuade (Lothar), recruit-join flag.

const MapLoader = preload("res://src/ui/map_loader.gd")
const MapRules = preload("res://src/core/map_rules.gd")
const SupportSystem = preload("res://src/core/support.gd")

var db: DataDB

func load_units(map_id: String) -> Array:
	var loaded: Dictionary = MapLoader.load_map(db, "res://data/maps/%s.json" % map_id)
	return [loaded["meta"], MapLoader.spawn_units(db, loaded["meta"])]

func by_id(units: Array, id: String) -> Unit:
	for u in units:
		if u.id == id:
			return u
	return null

func run() -> void:
	db = DataDB.load_default()

	# --- ch8 kill route: relic + fall dialogue + squad retreat + flag ---
	var r: Array = load_units("ch8")
	var m: Dictionary = r[0]
	var units: Array = r[1]
	var flags := {}
	var nk: Unit = by_id(units, "nicholas")
	nk.alive = false
	nk.hp = 0
	var fx: Dictionary = MapRules.apply_aftermath(m, units, flags)
	eq(fx["relics"].size(), 1, "one relic")
	eq(fx["relics"][0]["pos"], Vector2i(13, 5), "relic at nicholas tile")
	eq(fx["fall_dialogues"], ["ch8_fall_nicholas"], "fall dialogue queued")
	eq(flags.get("fell_nicholas"), true, "fell flag saved")
	eq(int(fx["retreated"]) > 0, true, "squad breaks")
	for u in units:
		if u.faction == "enemy" and u.is_alive() and not u.is_boss:
			ok(u.retreating, "grunt %s retreating" % u.id)
	# once-only
	fx = MapRules.apply_aftermath(m, units, flags)
	eq(fx["relics"].size(), 0, "aftermath fires once")

	# --- persuade route produces NO aftermath (withdrawal, not a kill) ---
	r = load_units("ch8")
	m = r[0]
	units = r[1]
	flags = {}
	ok(MapRules.apply_persuade(m, units, "nicholas"), "persuade applied")
	fx = MapRules.apply_aftermath(m, units, flags)
	eq(fx["relics"].size(), 0, "no relic for persuaded boss")
	eq(flags.has("fell_nicholas"), false, "no fell flag on rescue branch")

	# --- retreating AI: broken units no longer advance/attack ---
	var EnemyAI = preload("res://src/core/enemy_ai.gd")
	var grid_load: Dictionary = MapLoader.load_map(db, "res://data/maps/ch8.json")
	var ai = EnemyAI.new(db)
	var grunt := by_id(units, "imp_sword")
	ok(grunt != null, "grunt present")
	grunt.retreating = true
	var act: Dictionary = ai.decide(grunt, grid_load["grid"], units)
	eq(String(act["action"]), "wait", "retreating unit waits")

	# --- lothar: never-persuade regardless of rank/flags ---
	var sup := SupportSystem.new(db)
	sup.add_points("ren", "lothar", 200)
	var ctx := {"war_phase": true, "flags": {}, "alive": {"ren": true}}
	ok(not sup.can_persuade({"never": true}, ctx), "lothar never-persuade")
	ok(not sup.can_persuade(
		{"never": true, "rank": "B", "pairs": [["ren", "lothar"]]}, ctx),
		"never overrides rank")

	# --- ch15 gate: evidence + exposure flags required ---
	var m15: Dictionary = load_units("ch15")[0]
	var cond: Dictionary = m15["persuade"]["cond"]
	sup.add_points("ren", "severina", 60)
	var ctx_ok := {"war_phase": true,
		"flags": {"evidence_secured": true, "truth_exposed": true},
		"alive": {"ren": true}}
	ok(sup.can_persuade(cond, ctx_ok), "severina persuadable with both proofs")
	var ctx_no := {"war_phase": true,
		"flags": {"evidence_secured": true}, "alive": {"ren": true}}
	ok(not sup.can_persuade(cond, ctx_no), "missing exposure -> tragedy route")

	# --- ch10 / ch11 tactic flags gate persuasion ---
	var m10: Dictionary = load_units("ch10")[0]
	var c10: Dictionary = m10["persuade"]["cond"]
	sup.add_points("ren", "killian", 60)
	var ctx10 := {"war_phase": true, "flags": {}, "alive": {"ren": true}}
	ok(not sup.can_persuade(c10, ctx10), "killian: overseer alive blocks")
	ctx10["flags"]["overseer_down"] = true
	ok(sup.can_persuade(c10, ctx10), "killian: overseer down + B rank")

	var m11: Dictionary = load_units("ch11")[0]
	var c11: Dictionary = m11["persuade"]["cond"]
	sup.add_points("goran", "kaya", 60)
	var ctx11 := {"war_phase": true, "flags": {"hostage_saved": true},
		"alive": {"ren": true, "goran": true}}
	ok(sup.can_persuade(c11, ctx11), "kaya: hostage saved + goran B rank")

	# --- unit retreating flag round-trips through save dict ---
	grunt.retreating = true
	var back := Unit.from_dict(grunt.to_dict())
	eq(back.retreating, true, "retreating persists in unit dict")
