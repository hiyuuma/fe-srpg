extends SceneTree
## Q01: AI-vs-AI campaign playthrough simulator for balance measurement.
##
## Run:  godot --headless --path game -s tools/sim_balance.gd
## Emits one machine-readable line per map x seed:
##   SIM\t<map>\t<seed>\t<result>\t<turns>\t<losses>\t<hp_ratio>
## result: victory | defeat | timeout
##
## Design notes / assumptions (documented in docs/BALANCE_REPORT.md):
## - Player side uses a simple policy AI (advance / attack in range /
##   heal-first for staff users); enemy side reuses core EnemyAI.
## - Casual-style measurement: units that fall stay out for that map but
##   return to the roster for the next chapter, so every chapter is
##   measured on a comparable squad.
## - The map UI never awards EXP; the sim grants Growth.exp_for_combat /
##   exp_for_staff (the game's own rules) and rolls level-ups, otherwise
##   the war arc would be measured against permanently Lv1-stat squads.
## - Timeskip applies SaveSystem.timeskip (level +5, war class swap) and
##   rolls Growth for those bonus levels.
## - Base camps spend AP on persuade-relevant support talks first, then
##   training the lowest-level roster unit (train_exp each).
## - Staff healing amount = weapon "heal" + user's mag (data-driven).
## - Roster HP is restored between chapters (standard SRPG behavior).

const MapLoader = preload("res://src/ui/map_loader.gd")
const MapRules = preload("res://src/core/map_rules.gd")
const CombatResolve = preload("res://src/ui/combat_resolve.gd")
const Combat = preload("res://src/core/combat.gd")
const EnemyAI = preload("res://src/core/enemy_ai.gd")
const Growth = preload("res://src/core/growth.gd")
const SupportSystem = preload("res://src/core/support.gd")
const SaveSystem = preload("res://src/core/save_system.gd")

const MAP_DIR := "res://data/maps/"
const CAMPAIGN := [
	"prologue_training",
	"ch1", "ch2", "ch3", "ch4", "ch5", "ch6",
	# timeskip boundary
	"ch7", "ch8", "ch9", "ch10", "ch11", "ch12", "ch13", "ch14", "ch15",
]
const TIMESKIP_BEFORE := "ch7"
# base step after these academy chapters: {map_index: ap_kind}
const BASE_AFTER := {"prologue_training": "first", "ch1": "academy", "ch2": "academy",
	"ch3": "academy", "ch4": "academy", "ch5": "academy",
	"ch8": "field_camp", "ch9": "field_camp", "ch10": "field_camp",
	"ch11": "field_camp", "ch12": "field_camp", "ch13": "field_camp",
	"ch14": "field_camp"}
const MAX_TURNS := 40
const HEAL_THRESHOLD := 0.85    # heal allies below this HP fraction
const SEEDS := [11, 23, 47]

var db: DataDB
var cbt: Combat
var eai: EnemyAI
var rng: RandomNumberGenerator
var growth: Growth
var support: SupportSystem

var map_data: Dictionary
var grid: MapGrid
var units: Array
var flags: Dictionary
var turn_count: int
var losses: int
var pending_recruits: Array = []   # persuaded bosses joining the roster

func _init() -> void:
	db = DataDB.load_default()
	cbt = Combat.new(db)
	eai = EnemyAI.new(db)
	var args := OS.get_cmdline_user_args()
	var seeds := SEEDS
	if args.size() >= 2 and args[0] == "--seeds":
		seeds = []
		for s in args[1].split(","):
			seeds.append(int(s))
	print("SIM map/seed results begin")
	for seed in seeds:
		run_campaign(seed)
	print("SIM done")
	quit()

## ----- campaign driver -----

func run_campaign(seed: int) -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = seed
	growth = Growth.new(db, seed)
	support = SupportSystem.new(db)
	flags = {}
	var roster: Dictionary = {}   # id -> Unit (persistent)
	for map_id in CAMPAIGN:
		if map_id == TIMESKIP_BEFORE:
			_apply_timeskip(roster)
		var res := run_map(map_id, roster, seed)
		print("SIM\t%s\t%d\t%s\t%d\t%d\t%.2f" % [
			map_id, seed, res["result"], res["turns"], res["losses"], res["hp_ratio"]])
		# capture roster (casual measurement: everyone returns, full HP)
		for u in units:
			if u.faction == "player":
				u.hp = u.max_hp()
				u.alive = true
				u.retreating = false
				roster[u.id] = u
		for r in pending_recruits:
			roster[r.id] = r
		pending_recruits.clear()
		if BASE_AFTER.has(map_id):
			_run_base(BASE_AFTER[map_id], roster)

func _apply_timeskip(roster: Dictionary) -> void:
	var us := []
	for id in roster:
		us.append(roster[id])
	var save := SaveSystem.new(db)
	var war: Dictionary = save.timeskip(
		save.make_state(us, support.to_dict(), "", "academy", flags))
	for ud in war.get("units", []):
		var u := Unit.from_dict(ud)
		roster[u.id] = u
		# roll growth for the bonus war levels (level was bumped by timeskip)
		var lvl := u.level
		var pre := maxi(1, lvl - int(db.timeskip()["war_level_bonus"]))
		for i in range(pre, lvl):
			growth.level_up(u, u.id)

func _run_base(kind: String, roster: Dictionary) -> void:
	var b: Dictionary = db.base_camp()
	var ap := int(b.get("ap_first_chapter" if kind == "first"
		else ("ap_field_camp" if kind == "field_camp" else "ap_academy")))
	# spend AP on persuade-relevant support pairs first
	var pairs := _upcoming_persuade_pairs()
	for pr in pairs:
		if ap <= 0:
			break
		if support.rank(pr[0], pr[1], true) == "B" or support.rank(pr[0], pr[1], true) == "A":
			continue
		if roster.has(pr[0]) or roster.has(pr[1]):
			support.on_base_talk(pr[0], pr[1])
			ap -= 1
	# rest goes to training the lowest-level roster units
	while ap > 0 and not roster.is_empty():
		var lowest: Unit = null
		for id in roster:
			var u: Unit = roster[id]
			if lowest == null or u.level < lowest.level:
				lowest = u
		growth.gain_exp(lowest, lowest.id, int(b["train_exp"]))
		ap -= 1

func _upcoming_persuade_pairs() -> Array:
	var out := []
	for map_id in CAMPAIGN:
		var f := FileAccess.open(MAP_DIR + map_id + ".json", FileAccess.READ)
		var d: Dictionary = JSON.parse_string(f.get_as_text())
		var p: Dictionary = d.get("persuade", {})
		if p.get("join", false):
			for pr in p.get("cond", {}).get("pairs", []):
				out.append(pr)
	return out

## ----- single map -----

func run_map(map_id: String, roster: Dictionary, _seed: int) -> Dictionary:
	var loaded := MapLoader.load_map(db, MAP_DIR + map_id + ".json")
	map_data = loaded["meta"]
	grid = loaded["grid"]
	units = MapLoader.spawn_units(db, map_data)
	_apply_roster(roster)
	_spawn_recruited(roster)
	for k in map_data.get("init_supports", {}):
		support.points[k] = int(map_data["init_supports"][k])
	turn_count = 0
	losses = 0
	var result := "timeout"
	for t in range(MAX_TURNS):
		_begin_turn()
		var r := _player_phase()
		if r != "ongoing":
			result = r
			break
		r = _enemy_phase()
		if r != "ongoing":
			result = r
			break
	if OS.get_cmdline_user_args().has("--verbose") and result != "victory":
		var v = map_data.get("victory", "defeat_all")
		var np := 0
		for u in units:
			if u.faction == "player" and u.is_alive():
				np += 1
		print("DBG %s result=%s turn=%d players_alive=%d victory=%s" % [
			map_data.get("id", "?"), result, turn_count, np, JSON.stringify(v)])
		var dead := []
		for u in units:
			if not u.is_alive():
				dead.append("%s(%s)" % [u.id, u.faction])
		print("DBG dead: " + ", ".join(dead))
		var alive_e := []
		for u in units:
			if u.is_alive() and u.faction != "player":
				alive_e.append("%s(%s)@(%d,%d)hp%d" % [u.id, u.faction, u.pos.x, u.pos.y, u.hp])
		print("DBG alive-foes: " + ", ".join(alive_e))
		var alive_p := []
		for u in units:
			if u.is_alive() and u.faction == "player":
				alive_p.append("%s@(%d,%d)hp%d" % [u.id, u.pos.x, u.pos.y, u.hp])
		print("DBG alive-players: " + ", ".join(alive_p))
	var hp_ratio := 0.0
	var tot := 0.0
	for u in units:
		if u.faction == "player":
			tot += u.max_hp()
			hp_ratio += maxi(u.hp, 0)
	if tot > 0:
		hp_ratio /= tot
	return {"result": result, "turns": turn_count, "losses": losses,
		"hp_ratio": hp_ratio}

func _apply_roster(roster: Dictionary) -> void:
	for u in units:
		if u.faction != "player" or not roster.has(u.id):
			continue
		var r: Unit = roster[u.id]
		u.stats = r.stats.duplicate()
		u.hp = u.max_hp()
		u.level = r.level
		u.exp = r.exp
		u.class_id = r.class_id
		u.weapon_id = r.weapon_id
		u.flyer = r.flyer

func _spawn_recruited(roster: Dictionary) -> void:
	for sp in map_data.get("deploy_if_roster", []):
		var id := String(sp["id"])
		if not roster.has(id):
			continue
		var taken := false
		for u in units:
			if u.id == id:
				taken = true
		if taken:
			continue
		var u: Unit = MapLoader._spawn_one(db, sp, "player")
		var r: Unit = roster[id]
		u.stats = r.stats.duplicate()
		u.hp = u.max_hp()
		u.level = r.level
		u.exp = r.exp
		u.class_id = r.class_id
		u.weapon_id = r.weapon_id
		u.flyer = r.flyer
		units.append(u)

func _begin_turn() -> void:
	turn_count += 1
	for u in units:
		if u.faction == "player" and u.is_alive():
			u.acted = false
			# terrain regen (fort/throne heal, per terrain data)
			var h := grid.terrain_heal(u.pos)
			if h > 0:
				u.hp = mini(u.max_hp(), u.hp + h)
	for wave in map_data.get("reinforcements", []):
		if int(wave.get("turn", -1)) == turn_count:
			for sp in wave.get("spawns", []):
				var u: Unit = MapLoader._spawn_one(db, sp, "enemy")
				u.is_boss = sp.get("boss", false)
				if _cell_free(u.pos):
					units.append(u)
	map_data["_turn"] = turn_count
	var fx: Dictionary = MapRules.apply_events(
		map_data, units, {"turn": turn_count, "flags": flags})
	for sp in fx["spawns"]:
		var u: Unit = MapLoader._spawn_one(db, sp, "enemy")
		u.is_boss = sp.get("boss", false)
		if _cell_free(u.pos):
			units.append(u)
	for f in fx["flags"]:
		flags[f] = true

func _cell_free(p: Vector2i) -> bool:
	for u in units:
		if u.is_alive() and u.pos == p:
			return false
	return true

func _check_deaths() -> void:
	for u in units:
		if u.hp <= 0 and u.alive:
			if OS.get_cmdline_user_args().has("--verbose"):
				print("DBG t%d %s(%s) died" % [turn_count, u.id, u.faction])
			u.alive = false
			u.hp = 0
		if not u.is_alive() and u.flag_on_death != "":
			flags[u.flag_on_death] = true
	MapRules.apply_aftermath(map_data, units, flags)

func _victory() -> String:
	return MapRules.evaluate(map_data, units)

func _alive(faction: String) -> Array:
	var out := []
	for u in units:
		if u.faction == faction and u.is_alive():
			out.append(u)
	return out

func _blocked(except: Unit) -> Dictionary:
	var b := {}
	for o in units:
		if o.is_alive() and o != except:
			b[o.pos] = true
	return b

static func _dist(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

## ----- player phase: simple policy AI -----

func _player_phase() -> String:
	# fighters first, staff last (they heal damage taken this phase)
	var order := _alive("player")
	order.sort_custom(func(a, b):
		var as_ = db.weapon(a.weapon_id).get("type", "") == "staff"
		var bs_ = db.weapon(b.weapon_id).get("type", "") == "staff"
		return int(as_) < int(bs_))
	for u in order:
		if not u.is_alive():
			continue
		if db.weapon(u.weapon_id).get("type", "") == "staff":
			_staff_act(u)
		else:
			_fighter_act(u)
		_check_deaths()
		var v := _victory()
		if v != "ongoing":
			return v
	# support: adjacent pairs gain bond at end of player phase
	var pl := _alive("player")
	for i in pl.size():
		for j in range(i + 1, pl.size()):
			if _dist(pl[i].pos, pl[j].pos) == 1:
				support.on_adjacent_turn(pl[i].id, pl[j].id)
	return _victory()

func _staff_act(u: Unit) -> void:
	var w: Dictionary = db.weapon(u.weapon_id)
	var reach := grid.reachable_range(u.pos, u.mov(db), u.flyer, _blocked(u))
	var target: Unit = null
	var worst := HEAL_THRESHOLD
	for a in units:
		if not a.is_alive() or a.faction != "player" or a == u:
			continue
		var frac := float(a.hp) / float(a.max_hp())
		if frac < worst:
			# reachable within staff range?
			for c in reach:
				var d := _dist(c, a.pos)
				if d >= int(w.get("rng_min", 1)) and d <= int(w.get("rng_max", 1)):
					target = a
					worst = frac
					break
	if target != null:
		# move to the closest reachable cell in range of target
		var best: Vector2i = u.pos
		var bd := 1 << 30
		for c in reach:
			var d := _dist(c, target.pos)
			if d >= int(w.get("rng_min", 1)) and d <= int(w.get("rng_max", 1)):
				if _dist(u.pos, c) < bd or bd == 1 << 30:
					var cost: int = reach[c]
					if cost < bd:
						bd = cost
						best = c
		u.pos = best
		target.hp = mini(target.max_hp(),
			target.hp + int(w.get("heal", 0)) + int(u.stats.get("mag", 0)))
		growth.gain_exp(u, u.id, growth.exp_for_staff())
		u.acted = true
		return
	# nobody hurt: drift toward the front line (nearest enemy)
	_advance(u, reach)
	u.acted = true

func _advance(u: Unit, reach: Dictionary) -> void:
	var foes := _alive("enemy")
	if foes.is_empty():
		return
	var nearest: Unit = foes[0]
	for t in foes:
		if _dist(u.pos, t.pos) < _dist(u.pos, nearest.pos):
			nearest = t
	# true path cost from the foe (same movement rules, generous budget) —
	# Manhattan distance stalls against river/wall pockets
	var foe_cost := grid.reachable_range(nearest.pos, 99, u.flyer, {})
	var dest: Vector2i = u.pos
	var best_d := _dist(u.pos, nearest.pos)
	var best_path := int(foe_cost.get(u.pos, 1 << 20))
	for c in reach:
		var pc := int(foe_cost.get(c, 1 << 20))
		if pc < best_path or (pc == best_path
				and grid.terrain_avo(c) > grid.terrain_avo(dest)):
			best_path = pc
			dest = c
	# fall back to Manhattan if the foe is totally unreachable
	if dest == u.pos and best_path >= 1 << 20:
		for c in reach:
			var d := _dist(c, nearest.pos)
			if d < best_d:
				best_d = d
				dest = c
	u.pos = dest

func _fighter_act(u: Unit) -> void:
	var w: Dictionary = db.weapon(u.weapon_id)
	var rmin := int(w.get("rng_min", 1))
	var rmax := int(w.get("rng_max", 1))
	var reach := grid.reachable_range(u.pos, u.mov(db), u.flyer, _blocked(u))
	var foes := _alive("enemy")

	# persuade first: a listed talker adjacent to the target recruits/kills-free
	if _try_persuade(u, reach):
		u.acted = true
		return

	var best := {}
	for t in foes:
		for c in reach:
			var d := _dist(c, t.pos)
			if d < rmin or d > rmax:
				continue
			var s := _score_attack(u, t, c)
			if s.get("score", -1e18) > best.get("score", -1e18):
				best = s
	if not best.is_empty():
		if OS.get_cmdline_user_args().has("--verbose") and turn_count > 30:
			print("DBG t%d %s atk %s@(%d,%d)->(%d,%d)" % [turn_count, u.id,
				best["target"].id, best["cell"].x, best["cell"].y,
				best["target"].pos.x, best["target"].pos.y])
		u.pos = best["cell"]
		var t: Unit = best["target"]
		var hp_before := t.hp
		CombatResolve.resolve_round(cbt, u, t, grid, rng)
		if u.is_alive() and t.hp < hp_before:
			growth.gain_exp(u, u.id,
				growth.exp_for_combat(u.level, t.level, not t.is_alive()))
		if not t.is_alive():
			for a in units:
				if a.is_alive() and a.faction == "player" and a != u \
						and _dist(a.pos, u.pos) == 1:
					support.on_combat_together(a.id, u.id)
		u.acted = true
		return
	if OS.get_cmdline_user_args().has("--verbose") and turn_count > 30:
		var t0: Unit = foes[0]
		var close := []
		for c in reach:
			if _dist(c, t0.pos) <= 2:
				close.append(c)
		print("DBG t%d %s@(%d,%d) w=%s rng=%d-%d advance foes=%d reach=%d foe=%s@(%d,%d) close=%s" % [
			turn_count, u.id, u.pos.x, u.pos.y, u.weapon_id, rmin, rmax,
			foes.size(), reach.size(), t0.id, t0.pos.x, t0.pos.y, str(close)])
	_advance(u, reach)
	u.acted = true

## Expected-value attack score: damage*hit - retaliation risk + kill bonus.
func _score_attack(u: Unit, t: Unit, cell: Vector2i) -> Dictionary:
	var fc := {
		"dmg": cbt.damage(u, t),
		"hit": cbt.hit_rate(u, t, grid.terrain_avo(t.pos)),
		"attacks": 2 if cbt.can_followup(u, t) else 1,
	}
	var score: float = fc["dmg"] * fc["hit"] * fc["attacks"] / 100.0
	if fc["dmg"] * fc["attacks"] >= t.hp:
		score += 1000.0 * fc["hit"] / 100.0
	# retaliation estimate (measured from the candidate cell)
	var tw: Dictionary = db.weapon(t.weapon_id)
	var tdist := _dist(cell, t.pos)
	if tdist >= int(tw.get("rng_min", 1)) and tdist <= int(tw.get("rng_max", 1)) \
			and tw.get("might", 0) > 0:
		var rd := cbt.damage(t, u)
		var rh := cbt.hit_rate(t, u, grid.terrain_avo(cell))
		var ra := 2 if cbt.can_followup(t, u) else 1
		score -= 0.7 * rd * rh * ra / 100.0
		if rd * ra >= u.hp:
			score -= 500.0   # likely suicide
	score += grid.terrain_avo(cell) * 0.2 + grid.terrain_def(cell)
	return {"score": score, "cell": cell, "target": t}

func _try_persuade(u: Unit, reach: Dictionary) -> bool:
	var p: Dictionary = map_data.get("persuade", {})
	if p.is_empty() or not (u.id in p.get("talkers", [])):
		return false
	var target: Unit = null
	for t in units:
		if t.id == String(p.get("target", "")) and t.is_alive():
			target = t
	if target == null:
		return false
	# need adjacency to target after move
	var adj := false
	var dest := u.pos
	for c in reach:
		if _dist(c, target.pos) == 1:
			adj = true
			dest = c
			break
	if not adj:
		return false
	var alive := {}
	for x in units:
		if x.faction == "player":
			alive[x.id] = x.is_alive()
	var ok := support.can_persuade(p.get("cond", {}), {
		"war_phase": bool(map_data.get("war", false)),
		"flags": flags, "alive": alive})
	if not ok:
		return false
	u.pos = dest
	if MapRules.apply_persuade(map_data, units, target.id):
		flags["saved_" + target.id] = true
		if p.get("join", false):
			var r := Unit.new()
			r.id = target.id
			r.faction = "player"
			r.class_id = target.class_id
			r.weapon_id = target.weapon_id
			r.stats = target.stats.duplicate()
			r.hp = r.max_hp()
			r.level = target.level
			r.flyer = target.flyer
			pending_recruits.append(r)
		return true
	return false

## ----- enemy phase: reuse the shipped enemy AI -----

func _enemy_phase() -> String:
	for u in units:
		if u.faction != "enemy" or not u.is_alive():
			continue
		var act: Dictionary = eai.decide(u, grid, units)
		if act["action"] == "attack" and act["dest"] != u.pos and _cell_free(act["dest"]):
			u.pos = act["dest"]
		if act["action"] == "move":
			if _cell_free(act["dest"]):
				u.pos = act["dest"]
		elif act["action"] == "attack" and act["target"]:
			if OS.get_cmdline_user_args().has("--verbose") and turn_count > 30:
				print("DBG t%d ENEMY %s atk %s" % [turn_count, u.id, act["target"].id])
			var t: Unit = act["target"]
			var hp_before := t.hp
			var was_player := t.faction == "player"
			CombatResolve.resolve_round(cbt, u, t, grid, rng)
			if u.is_alive() and t.hp < hp_before and u.faction == "enemy":
				pass  # enemies do not level
			if was_player and not t.is_alive():
				losses += 1
			_check_deaths()
			var v := _victory()
			if v != "ongoing":
				return v
	_check_deaths()
	return _victory()
