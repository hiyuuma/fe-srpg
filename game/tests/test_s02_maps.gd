extends TestBase
## S02: slice maps ch1 / ch2 / ch8_model load correctly and carry the
## metadata the flow needs (victory, protect, reinforcements, overrides).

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

func run() -> void:
	db = DataDB.load_default()

	# --- ch1: 16x12, 10 players, lothar boss, victory=boss ---
	var r1: Array = load_units("ch1")
	var m1: Dictionary = r1[0]
	var g1: MapGrid = r1[1]
	var u1: Array = r1[2]
	eq(m1["width"], 16, "ch1 width")
	eq(m1["height"], 12, "ch1 height")
	eq(g1.tiles.size(), 12, "ch1 grid rows")
	eq(g1.tiles[0].size(), 16, "ch1 grid cols")
	var p1 := 0
	for u in u1:
		if u.faction == "player": p1 += 1
	eq(p1, 10, "ch1 deploys all 10")
	ok(by_id(u1, "lothar").is_boss, "ch1 lothar is boss")
	eq(m1["victory"]["type"], "boss", "ch1 victory boss type")
	eq(MapRules.evaluate(m1, u1), "ongoing", "ch1 ongoing at start")
	for u in u1:
		if u.id == "lothar": u.alive = false
	eq(MapRules.evaluate(m1, u1), "victory", "ch1 victory on boss kill")

	# --- ch2: 18x12, npc carriage, reinforcements, protect defeat ---
	var r2: Array = load_units("ch2")
	var m2: Dictionary = r2[0]
	var u2: Array = r2[2]
	eq(int(m2["width"]) * int(m2["height"]), m2["tiles"].size(), "ch2 tile count")
	var cart: Unit = by_id(u2, "carriage")
	ok(cart != null and cart.faction == "npc", "ch2 carriage is npc")
	eq(m2["reinforcements"].size(), 2, "ch2 reinforcement waves")
	eq(MapRules.evaluate(m2, u2), "ongoing", "ch2 ongoing at start")
	cart.alive = false
	eq(MapRules.evaluate(m2, u2), "defeat", "ch2 defeat when carriage lost")
	cart.alive = true; cart.hp = 10
	by_id(u2, "varg").alive = false
	eq(MapRules.evaluate(m2, u2), "victory", "ch2 victory on varg kill")
	for u in u2:
		if u.faction == "player": u.alive = false
	eq(MapRules.evaluate(m2, u2), "defeat", "ch2 defeat when party wiped")

	# --- ch8: war flags, nicholas override, watcher flag, init_supports ---
	var r8: Array = load_units("ch8_model")
	var m8: Dictionary = r8[0]
	var u8: Array = r8[2]
	ok(m8.get("war", false), "ch8 marked war phase")
	var nk: Unit = by_id(u8, "nicholas")
	eq(nk.class_id, "tactician_knight", "nicholas war class override")
	eq(nk.weapon_id, "steel_sword", "nicholas weapon override")
	eq(nk.level, 12, "nicholas level override")
	eq(int(nk.stats["hp"]), 32, "nicholas stats override")
	ok(nk.is_boss, "nicholas is boss")
	eq(by_id(u8, "watcher").flag_on_death, "watcher_down", "watcher flag")
	eq(int(m8["init_supports"]["dirk|nicholas"]), 60, "ch8 init support B")
	ok(m8.has("persuade"), "ch8 persuade block present")
	var wp := 0
	for u in u8:
		if u.faction == "player": wp += 1
	ok(wp >= 4 and wp <= 5, "ch8 player roster 4-5")

	# legacy string victory still works (prologue)
	var rp: Array = load_units("prologue_training")
	var mp: Dictionary = rp[0]
	var up: Array = rp[2]
	eq(MapRules.evaluate(mp, up), "ongoing", "prologue ongoing")
	for u in up:
		if u.faction == "enemy": u.alive = false
	eq(MapRules.evaluate(mp, up), "victory", "prologue defeat_all victory")
