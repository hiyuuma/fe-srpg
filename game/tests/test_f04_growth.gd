extends TestBase

const Growth = preload("res://src/core/growth.gd")

var db: DataDB

func mk(char_id: String) -> Unit:
	var def: Dictionary = db.char_def(char_id)
	return Unit.from_char_def(char_id, def, db.class_def(def["academy_class"]))

func run() -> void:
	db = DataDB.load_default()

	# exp formula: base30 + diff*3, +20 kill, min 1
	var g := Growth.new(db, 42)
	eq(g.exp_for_combat(5, 5, false), 30, "even level chip exp")
	eq(g.exp_for_combat(5, 8, true), 59, "underdog kill: 30+9+20")
	eq(g.exp_for_combat(10, 1, false), 3, "min exp floor")
	eq(g.exp_for_staff(), 15, "staff exp")

	# level up at 100 exp, carry remainder
	var ren := mk("ren")
	var ups: Array = g.gain_exp(ren, "ren", 100)
	eq(ren.level, 2, "level up at 100")
	eq(ren.exp, 0, "exp consumed")
	eq(ups.size(), 1, "one level-up result")
	ups = g.gain_exp(ren, "ren", 250)
	eq(ren.level, 4, "multi level")
	eq(ren.exp, 50, "remainder kept")

	# seeded random growth is reproducible
	var a := mk("ren"); var b := mk("ren")
	var g1 := Growth.new(db, 7); var g2 := Growth.new(db, 7)
	g1.gain_exp(a, "ren", 500); g2.gain_exp(b, "ren", 500)
	eq(a.stats, b.stats, "same seed same growth")
	ok(a.stats["hp"] >= 20, "hp never shrinks")

	# fixed growth: deterministic from growth rates
	var gf := Growth.new(db, 0, "fixed")
	var c := mk("goran")   # str growth 60 -> +1 every ~2 levels (0.6/level)
	for i in 5:
		gf.gain_exp(c, "goran", 100)
	eq(c.level, 6, "fixed 5 levels")
	eq(c.stats["str"], 8 + 3, "str +3 from 60%*5")
	eq(c.stats["lck"], 2 + 1, "lck +1 from 20%*5")

	# cap: no exp at level 20
	var cap := mk("lydia"); cap.level = 20
	eq(g.gain_exp(cap, "lydia", 999).size(), 0, "cap yields nothing")
	eq(cap.level, 20, "stays capped")

	# class data: promotes_to branches exist, advanced classes resolve
	var d := mk("dirk")
	eq(g.promote_options(d), ["heavy_lancer", "tactician_knight"], "branch options")
	ok(not g.can_promote(d), "level 1 cannot promote")
	d.level = 10
	ok(g.can_promote(d), "level 10 can promote")
	ok(g.promote(d, "tactician_knight"), "promote succeeds")
	eq(d.class_id, "tactician_knight")
	eq(d.level, 1, "promotion resets level")
	ok(not g.promote(d, "sniper"), "invalid promote rejected")
	var sig := mk("sigrid")
	sig.level = 10
	g.promote(sig, "white_wing")
	ok(sig.flyer, "flyer flag carried by new class")
