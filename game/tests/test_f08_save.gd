extends TestBase

const SaveSystem = preload("res://src/core/save_system.gd")
const SupportSystem = preload("res://src/core/support.gd")

var db: DataDB
const PATH := "user://test_save.json"

func mk(char_id: String, faction := "player") -> Unit:
	var def: Dictionary = db.char_def(char_id)
	var u := Unit.from_char_def(char_id, def, db.class_def(def["academy_class"]))
	u.faction = faction
	return u

func run() -> void:
	db = DataDB.load_default()
	var ss := SaveSystem.new(db)

	# build a state
	var ren := mk("ren"); ren.level = 7; ren.exp = 40; ren.pos = Vector2i(3, 4)
	var goran := mk("goran"); goran.alive = false; goran.hp = 0
	var sup := SupportSystem.new(db)
	sup.add_points("ren", "dirk", 61)
	var state: Dictionary = ss.make_state([ren, goran], sup.to_dict(), "ch2", "academy", {"saw_flag": true})

	# round trip
	ok(ss.save(PATH, state), "save writes file")
	var back: Dictionary = ss.load_state(PATH)
	eq(back["chapter"], "ch2", "chapter round trip")
	eq(back["phase"], "academy", "phase round trip")
	eq(back["units"].size(), 2, "unit count round trip")
	var units: Array = SaveSystem.units_from_state(back)
	eq(units.size(), 2, "units restored")
	eq(units[0].id, "ren")
	eq(units[0].level, 7, "level preserved")
	eq(units[0].pos, Vector2i(3, 4), "pos preserved")
	ok(not units[1].alive, "death preserved")
	eq(back["supports"]["dirk|ren"], 61, "supports preserved")
	eq(back["flags"]["saw_flag"], true, "flags preserved")

	# bad file -> empty
	ok(ss.load_state("user://nonexistent.json").is_empty(), "missing file -> {}")

	# timeskip conversion
	var war: Dictionary = ss.timeskip(state)
	eq(war["phase"], "war", "phase becomes war")
	var wu: Array = SaveSystem.units_from_state(war)
	eq(wu[0].class_id, "officer_sword", "academy class -> war class")
	eq(wu[0].level, 12, "level +5 war bonus")
	ok(not wu[1].alive, "dead unit stays dead")
	var dead_u: Dictionary = war["units"][1]
	eq(dead_u["class_id"], "mercenary", "dead unit class untouched")
	eq(war["supports"], state["supports"], "supports carried over")

	# level cap in timeskip
	var hi := mk("lydia"); hi.level = 19
	var st2: Dictionary = ss.make_state([hi], {}, "ch2", "academy")
	var w2: Dictionary = ss.timeskip(st2)
	eq(SaveSystem.units_from_state(w2)[0].level, 20, "war level cap")

	# flyer conversion: sigrid pegasus -> white_wing stays flyer
	var sig := mk("sigrid")
	var w3: Dictionary = ss.timeskip(ss.make_state([sig], {}, "c", "academy"))
	ok(SaveSystem.units_from_state(w3)[0].flyer, "flyer kept via war class")
	eq(SaveSystem.units_from_state(w3)[0].class_id, "white_wing")
