extends TestBase

const Combat = preload("res://src/core/combat.gd")
const MapGrid2 = preload("res://src/core/map_grid.gd")
## F02: weapon triangle, hit/avo/crit, damage, follow-up, forecast.

var db: DataDB
var cbt: Combat

func mk(char_id: String, weapon := "", pos := Vector2i.ZERO) -> Unit:
	var def: Dictionary = db.char_def(char_id)
	var u := Unit.from_char_def(char_id, def, db.class_def(def["academy_class"]))
	if weapon != "":
		u.weapon_id = weapon
	u.pos = pos
	return u

func run() -> void:
	db = DataDB.load_default()
	cbt = Combat.new(db)

	# triangle: sword > axe > lance > sword
	eq(cbt.triangle("sword", "axe")["hit"], 15, "sword beats axe +hit")
	eq(cbt.triangle("axe", "sword")["hit"], -15, "axe vs sword -hit")
	eq(cbt.triangle("sword", "lance")["hit"], -15, "sword loses lance")
	eq(cbt.triangle("anima", "light")["hit"], 15, "anima beats light")
	eq(cbt.triangle("dark", "anima")["hit"], 15, "dark beats anima")
	eq(cbt.triangle("bow", "sword")["hit"], 0, "bow neutral vs phys")

	# damage: ren(str6) iron_sword(mt5) vs goran(def5) = 6+5-5 + tri(sword vs axe)+1 = 7
	var ren := mk("ren", "iron_sword", Vector2i(0, 0))
	var goran := mk("goran", "iron_axe", Vector2i(1, 0))
	eq(cbt.damage(ren, goran), 7, "dmg incl +1 tri")
	eq(cbt.damage(goran, ren), 10, "axe into sword: 8+7-4-1")
	eq(cbt.damage(ren, goran, true), 21, "crit x3")
	# min damage 0
	var weak := mk("mireille", "anima_tome")
	weak.stats["mag"] = 0
	var wall_u := mk("severina"); wall_u.stats["res"] = 99
	eq(cbt.damage(weak, wall_u), 0, "damage floored at 0")

	# magic uses res
	var mir := mk("mireille", "anima_tome")
	eq(cbt.damage(mir, goran), 11, "magic vs res: 7+5-1")

	# hit: ren skl6 lck5 sword90 vs goran spd5 lck2, triangle +15
	# hit = 90 + 12 + 2 + 15 = 119; avo = 10+2 = 12 -> 100
	eq(cbt.hit_rate(ren, goran), 100, "hit capped at 100")
	# goran axe70 skl4 lck2 vs ren spd7 lck5, -15 tri
	# hit = 70 + 8 + 1 - 15 = 64; avo = 14+5 = 19 -> 45
	eq(cbt.hit_rate(goran, ren), 45, "hit with triangle penalty")

	# terrain avo lowers hit
	var g := MapGrid2.new(db, 3, 3)
	g.set_terrain(Vector2i(1, 0), "forest")
	eq(cbt.hit_rate(ren, goran, 20), 87, "terrain avo applied")

	# crit: ren skl6 -> 6/2=3 minus goran lck2 = 1
	eq(cbt.crit_rate(ren, goran), 1, "crit rate")
	eq(cbt.crit_rate(goran, ren), 0, "crit floored at 0")

	# follow-up: sigrid spd8 vs goran spd5 -> diff 3 < 4 no; sigrid vs sev spd5? 3 no.
	# ren spd7 vs goran spd5 diff2 no; make fast unit
	var fast := mk("kaya"); fast.stats["spd"] = 12
	ok(cbt.can_followup(fast, goran), "spd diff >=4 doubles")
	ok(not cbt.can_followup(ren, goran), "no followup below diff")

	# range checks
	var bow := mk("killian", "iron_bow", Vector2i(0, 0))
	ok(not cbt.in_range(bow, goran), "bow cannot hit adjacent")
	goran.pos = Vector2i(2, 0)
	ok(cbt.in_range(bow, goran), "bow hits at 2")

	# forecast
	goran.pos = Vector2i(1, 0)
	var f: Dictionary = cbt.forecast(ren, goran, g)
	eq(f["attacker"]["dmg"], 7, "forecast dmg")
	eq(f["attacker"]["attacks"], 1, "forecast attacks")
	ok(f["defender"] != null, "counter available in range")
	fast.weapon_id = "iron_dagger"; fast.pos = Vector2i(0,0); goran.pos = Vector2i(1,0)
	var f2: Dictionary = cbt.forecast(fast, goran)
	eq(f2["attacker"]["attacks"], 2, "forecast followup x2")
	# bow user cannot counter adjacent
	fast.pos = Vector2i(1, 0); bow.pos = Vector2i(0, 0)
	var f3: Dictionary = cbt.forecast(fast, bow)
	ok(f3["defender"] == null, "no counter from bow at range1")
