extends RefCounted

const MapGrid = preload("res://src/core/map_grid.gd")

static func load_map(db: DataDB, path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open map " + path)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	var w: int = int(data["width"])
	var h: int = int(data["height"])
	var grid := MapGrid.new(db, w, h)
	var tiles: Array = data["tiles"]
	for y in h:
		for x in w:
			grid.set_terrain(Vector2i(x, y), str(tiles[y * w + x]))
	return {"meta": data, "grid": grid}

static func spawn_units(db: DataDB, data: Dictionary) -> Array:
	var units: Array = []
	for sp in data.get("player_spawns", []):
		units.append(_spawn_one(db, sp, "player"))
	for sp in data.get("enemy_spawns", []):
		var u = _spawn_one(db, sp, "enemy")
		u.is_boss = sp.get("boss", false)
		units.append(u)
	for sp in data.get("npc_spawns", []):
		units.append(_spawn_one(db, sp, "npc"))
	return units

static func _spawn_one(db: DataDB, sp: Dictionary, faction: String) -> Unit:
	var id: String = sp["id"]
	var def: Dictionary = db.char_def(id)
	var class_id: String = sp.get("class_id", def["academy_class"])
	var cls: Dictionary = db.class_def(class_id)
	var u := Unit.from_char_def(id, def, cls)
	u.class_id = class_id
	u.weapon_id = sp.get("weapon", u.weapon_id)
	if sp.has("stats"):
		u.stats.merge(sp["stats"], true)
		u.hp = u.stats.get("hp", 1)
	u.level = int(sp.get("level", u.level))
	u.flag_on_death = sp.get("flag_on_death", "")
	u.faction = faction
	u.pos = Vector2i(int(sp["x"]), int(sp["y"]))
	return u