extends TestBase

const EnemyAI = preload("res://src/core/enemy_ai.gd")
const MapGrid = preload("res://src/core/map_grid.gd")

var db: DataDB
var ai: EnemyAI

func mk(char_id: String, faction: String, pos: Vector2i, weapon := "") -> Unit:
	var def: Dictionary = db.char_def(char_id)
	var u := Unit.from_char_def(char_id, def, db.class_def(def["academy_class"]))
	u.faction = faction
	u.pos = pos
	if weapon != "":
		u.weapon_id = weapon
	return u

func run() -> void:
	db = DataDB.load_default()
	ai = EnemyAI.new(db)
	var g := MapGrid.new(db, 10, 10)

	# attack in range: enemy goran adjacent to weak ren -> attack, no move
	var e := mk("goran", "enemy", Vector2i(2, 2))
	var ren := mk("ren", "player", Vector2i(3, 2))
	var act: Dictionary = ai.decide(e, g, [e, ren])
	eq(act["action"], "attack", "adjacent attack")
	eq(act["dest"], Vector2i(2, 2), "attacks without moving")
	eq(act["target"], ren, "target is ren")

	# move + attack: enemy 3 cells away can step in and hit
	e.pos = Vector2i(2, 2); ren.pos = Vector2i(5, 2)
	act = ai.decide(e, g, [e, ren])
	eq(act["action"], "attack", "move then attack")
	eq(act["dest"], Vector2i(4, 2), "steps adjacent")
	eq(act["target"], ren)

	# out of reach: approach nearest foe
	e.pos = Vector2i(0, 0); ren.pos = Vector2i(9, 9)
	var dirk := mk("dirk", "player", Vector2i(8, 0))
	act = ai.decide(e, g, [e, ren, dirk])
	eq(act["action"], "move", "advances when out of range")
	eq(act["target"], dirk, "targets nearest")
	ok(EnemyAI._dist(act["dest"], dirk.pos) < EnemyAI._dist(e.pos, dirk.pos), "dest closer to target")

	# best target: prefers kill / higher expected damage
	var tank := mk("severina", "player", Vector2i(3, 2))
	var frail := mk("mireille", "player", Vector2i(2, 3))
	frail.hp = 5
	e.pos = Vector2i(2, 2)
	act = ai.decide(e, g, [e, tank, frail])
	eq(act["action"], "attack")
	eq(act["target"], frail, "prefers killable frail target")

	# boss holds position even with foe out of range
	var boss := mk("lothar", "enemy", Vector2i(8, 8))
	boss.is_boss = true
	act = ai.decide(boss, g, [boss, ren])
	eq(act["action"], "wait", "boss does not chase")
	# ...but attacks when foe is in range
	ren.pos = Vector2i(8, 7); ren.hp = 99
	act = ai.decide(boss, g, [boss, ren])
	eq(act["action"], "attack", "boss attacks in range")
	eq(act["dest"], Vector2i(8, 8), "boss attacks in place")

	# impassable wall: enemy cannot path through, still approaches around
	var g2 := MapGrid.new(db, 10, 10)
	for y in range(0, 8):
		g2.set_terrain(Vector2i(5, y), "wall")
	e.pos = Vector2i(4, 4); e.hp = 30
	ren.pos = Vector2i(8, 4)
	act = ai.decide(e, g2, [e, ren])
	ok(act["action"] in ["move", "wait"], "no path through wall")
