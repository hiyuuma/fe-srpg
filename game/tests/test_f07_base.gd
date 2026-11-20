extends TestBase

const BaseCamp = preload("res://src/core/base_camp.gd")

var db: DataDB

func run() -> void:
	db = DataDB.load_default()

	# AP tables
	eq(BaseCamp.ap_for(db, "first"), 2, "first chapter AP2")
	eq(BaseCamp.ap_for(db, "academy"), 3, "academy AP3")
	eq(BaseCamp.ap_for(db, "field_camp"), 1, "field camp AP1")

	# spend and deplete
	var bc := BaseCamp.new(db)
	bc.begin("first")
	var ren := Unit.new(); ren.level = 1; ren.stats = {"hp": 20, "str": 6}
	ok(bc.talk("ren", "dirk"), "talk ok")
	eq(bc.ap, 1, "ap decremented")
	eq(bc.support.get_points("ren", "dirk"), 8, "talk support points")
	ok(bc.train(ren, "ren"), "train ok")
	eq(ren.exp, 10, "train exp")
	ok(not bc.maintain(), "no AP left")
	eq(bc.ap, 0, "ap exhausted")
	ok(not bc.talk("ren", "dirk"), "actions blocked at 0 AP")

	# field camp: only 1 action
	var bc2 := BaseCamp.new(db)
	bc2.begin("field_camp")
	ok(bc2.maintain(), "maintain spends 1")
	ok(not bc2.talk("a", "b"), "second action blocked")

	# skip: remaining AP burned, phase closed
	var bc3 := BaseCamp.new(db)
	bc3.begin("academy")
	bc3.skip()
	eq(bc3.ap, 0, "skip zeroes AP")
	ok(bc3.done, "skip marks done")
	ok(not bc3.train(ren, "ren"), "no actions after skip")
	eq(bc3.log.back()["action"], "skip", "skip logged")

	# finish without skip keeps unused AP recorded
	var bc4 := BaseCamp.new(db)
	bc4.begin("academy")
	bc4.talk("a", "b")
	bc4.finish()
	eq(bc4.ap, 2, "unused AP remains recorded")
	ok(bc4.done, "finished")
