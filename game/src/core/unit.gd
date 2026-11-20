class_name Unit
extends RefCounted
## Runtime unit state. Pure data + small helpers; no scene dependency.

var id: String = ""
var faction: String = "player"        # player / enemy / npc
var class_id: String = ""
var weapon_id: String = ""
var pos: Vector2i = Vector2i.ZERO
var stats: Dictionary = {}            # hp str mag skl spd lck def res
var hp: int = 0
var level: int = 1
var exp: int = 0
var alive: bool = true
var flyer: bool = false
var is_boss: bool = false             # F03: bosses hold position
var flag_on_death: String = ""        # set into GameFlow.flags when this unit dies
var growth_acc: Dictionary = {}        # fixed-growth accumulators (F04)
var acted: bool = false
var retreating: bool = false           # aftermath: lost the will to fight, waits/withdraws

static func from_char_def(char_id: String, def: Dictionary, cls: Dictionary) -> Unit:
	var u := Unit.new()
	u.id = char_id
	u.class_id = def.get("academy_class", "")
	u.weapon_id = def.get("weapon", "")
	u.stats = def.get("stats", {}).duplicate()
	u.hp = u.stats.get("hp", 1)
	u.flyer = cls.get("flyer", false)
	return u

func mov(db: DataDB) -> int:
	return int(db.class_def(class_id).get("mov", 5))

func max_hp() -> int:
	return int(stats.get("hp", 1))

func is_alive() -> bool:
	return alive and hp > 0

func to_dict() -> Dictionary:
	return {
		"id": id, "faction": faction, "class_id": class_id, "weapon_id": weapon_id,
		"pos": [pos.x, pos.y], "stats": stats.duplicate(), "hp": hp,
		"level": level, "exp": exp, "alive": alive, "flyer": flyer,
		"is_boss": is_boss, "flag_on_death": flag_on_death,
		"growth_acc": growth_acc.duplicate(), "retreating": retreating,
	}

static func from_dict(d: Dictionary) -> Unit:
	var u := Unit.new()
	u.id = d.get("id", "")
	u.faction = d.get("faction", "player")
	u.class_id = d.get("class_id", "")
	u.weapon_id = d.get("weapon_id", "")
	var p: Array = d.get("pos", [0, 0])
	u.pos = Vector2i(int(p[0]), int(p[1]))
	u.stats = d.get("stats", {}).duplicate()
	u.hp = int(d.get("hp", 1))
	u.level = int(d.get("level", 1))
	u.exp = int(d.get("exp", 0))
	u.alive = d.get("alive", true)
	u.flyer = d.get("flyer", false)
	u.is_boss = d.get("is_boss", false)
	u.flag_on_death = d.get("flag_on_death", "")
	u.growth_acc = d.get("growth_acc", {}).duplicate()
	u.retreating = d.get("retreating", false)
	return u
