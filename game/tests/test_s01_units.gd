extends TestBase
## S01: unit data completeness — all 12 characters have class/stats/growth/
## personal skill/initial weapon; weapon & class & skill ids resolve in balance.

const MAIN_ROSTER := [
	"ren", "severina", "dirk", "nicholas", "killian", "mireille",
	"emile", "sigrid", "goran", "kaya", "lydia", "lothar",
]
const STATS := ["hp", "str", "mag", "skl", "spd", "lck", "def", "res"]

var db: DataDB

func run() -> void:
	db = DataDB.load_default()

	# 12 main characters present and complete
	for id in MAIN_ROSTER:
		var c: Dictionary = db.char_def(id)
		ok(not c.is_empty(), "char exists: " + id)
		ok(c.has("name"), id + " has name")
		ok(not db.class_def(c.get("academy_class", "")).is_empty(),
			id + " academy_class valid")
		ok(not db.class_def(c.get("war_class", "")).is_empty(),
			id + " war_class valid")
		ok(not db.weapon(c.get("weapon", "")).is_empty(),
			id + " weapon valid")
		ok(not db.skill(c.get("skill", "")).is_empty(),
			id + " personal skill valid")
		for s in STATS:
			ok(c.get("stats", {}).has(s), id + " stat " + s)
			ok(c.get("growth", {}).has(s), id + " growth " + s)

	# basic weapon set: sword/lance/axe/bow/magic/staff all represented
	for w in ["iron_sword", "iron_lance", "iron_axe", "iron_bow",
			"anima_tome", "heal_staff"]:
		ok(not db.weapon(w).is_empty(), "basic weapon exists: " + w)
	var types := {}
	for w in db.balance["weapons"]:
		types[db.weapon(w)["type"]] = true
	for t in ["sword", "lance", "axe", "bow", "staff"]:
		ok(types.has(t), "weapon type covered: " + t)
	ok(types.has("anima") or types.has("light") or types.has("dark"),
		"magic weapon type covered")

	# every named character's initial weapon resolves to a usable weapon def
	for id in db.characters:
		var w: Dictionary = db.weapon(db.char_def(id).get("weapon", ""))
		ok(w.has("might") and w.has("type"), id + " weapon def usable")
