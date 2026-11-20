extends TestBase
## B04: war-arc enemy data — boss gear, staged advanced classes,
## new weapons/classes — and branch class-change data + promote flow.

const MapLoader = preload("res://src/ui/map_loader.gd")
const Growth = preload("res://src/core/growth.gd")

var db: DataDB

func load_units(map_id: String) -> Array:
	var loaded: Dictionary = MapLoader.load_map(db, "res://data/maps/%s.json" % map_id)
	return MapLoader.spawn_units(db, loaded["meta"])

func by_id(units: Array, id: String) -> Unit:
	for u in units:
		if u.id == id:
			return u
	return null

func run() -> void:
	db = DataDB.load_default()

	# --- every class referenced anywhere exists ---
	for cid in db.balance["classes"]:
		var c: Dictionary = db.class_def(cid)
		for p in c.get("promotes_to", []):
			ok(db.class_def(String(p)) != {},
				"promotes_to target %s defined" % p)

	# --- new war weapons exist and are sane ---
	for wid in ["silver_sword", "silver_lance", "silver_axe", "silver_bow",
		"long_bow", "ballista", "black_iron_axe", "regalia_lance",
		"wind_cutter", "shadow_dagger", "command_blade"]:
		var w: Dictionary = db.weapon(wid)
		ok(not w.is_empty(), "weapon %s defined" % wid)
		ok(int(w.get("might", 0)) > 0, "weapon %s has might" % wid)
	eq(int(db.weapon("ballista")["rng_max"]), 6, "ballista long range")
	eq(int(db.weapon("long_bow")["rng_max"]), 3, "long bow range 3")

	# --- war generics resolve to advanced classes ---
	for id in ["emp_guard", "emp_dragoon", "emp_sniper", "rep_merc",
		"purge_sword", "purge_mage", "pvt_sword", "rg_sword"]:
		var def: Dictionary = db.char_def(id)
		ok(def != {}, "war enemy %s defined" % id)
		eq(String(db.class_def(def["war_class"]).get("tier", "")),
			"advanced", "%s is advanced class" % id)
	# base-tier war generics stage weaker (opening chapters)
	for id in ["emp_sword", "emp_lance", "emp_bow"]:
		eq(String(db.class_def(db.char_def(id)["war_class"]).get("tier", "")),
			"base", "%s stays base tier" % id)

	# --- boss unique gear on war maps ---
	var u10: Array = load_units("ch10")
	eq(by_id(u10, "killian").weapon_id, "wind_cutter", "killian unique bow")
	var u13: Array = load_units("ch13")
	eq(by_id(u13, "lothar").weapon_id, "black_iron_axe", "lothar unique axe")
	var u15: Array = load_units("ch15")
	eq(by_id(u15, "severina").weapon_id, "regalia_lance", "severina regalia")
	var u11: Array = load_units("ch11")
	eq(by_id(u11, "kaya").weapon_id, "shadow_dagger", "kaya unique dagger")

	# --- staged escalation: later bosses are tougher ---
	var ch8_boss := by_id(load_units("ch8"), "nicholas")
	var ch13_boss := by_id(load_units("ch13"), "lothar")
	var ch15_boss := by_id(load_units("ch15"), "severina")
	ok(int(ch13_boss.stats["hp"]) > int(ch8_boss.stats["hp"]),
		"lothar tougher than nicholas")
	ok(int(ch15_boss.stats["hp"]) >= int(ch13_boss.stats["hp"]),
		"severina peak boss")

	# --- class-change branches: every academy class has 2 options (§3) ---
	var growth := Growth.new(db)
	for id in ["ren", "dirk", "nicholas", "killian", "mireille",
		"emile", "sigrid", "goran", "kaya"]:
		var base_cls := String(db.char_def(id).get("academy_class", ""))
		var opts: Array = db.class_def(base_cls).get("promotes_to", [])
		eq(opts.size(), 2, "%s has 2 promotion branches" % id)

	# promote flow: level gate, valid target, class swap + flyer update
	var cadet := Unit.new()
	cadet.id = "ren"
	cadet.class_id = "pegasus"
	cadet.level = 9
	ok(not growth.can_promote(cadet), "below Lv10 cannot promote")
	cadet.level = 12
	ok(growth.can_promote(cadet), "Lv10+ with options can promote")
	eq(growth.promote_options(cadet), ["white_wing", "falcon"],
		"pegasus branch options")
	ok(growth.promote(cadet, "falcon"), "promote to falcon")
	eq(cadet.class_id, "falcon", "class swapped")
	eq(cadet.flyer, true, "flyer kept")
	eq(cadet.level, 1, "level reset on promote")
	ok(not growth.promote(cadet, "white_wing"), "no second promote")

	# invalid target rejected
	cadet.class_id = "pegasus"; cadet.level = 12
	ok(not growth.promote(cadet, "sage"), "cross-branch promote rejected")

	# --- deploy_if_roster entries are playable-class spawns ---
	var m10: Dictionary = MapLoader.load_map(db, "res://data/maps/ch10.json")["meta"]
	eq(m10["deploy_if_roster"][0]["id"], "nicholas", "ch10 deploys saved nicholas")
