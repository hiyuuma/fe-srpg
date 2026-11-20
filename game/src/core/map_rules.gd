class_name MapRules
extends RefCounted
## Victory/defeat evaluation for a running map (S02/S03).
## meta["victory"] shapes:
##   "defeat_all" (string, legacy) or
##   {"type": "defeat_all"}
##   {"type": "boss", "boss": id, "protect": [npc ids]}
## Returns "ongoing" | "victory" | "defeat".

static func evaluate(meta: Dictionary, units: Array) -> String:
	var players := 0
	for u in units:
		if u.faction == "player" and u.is_alive():
			players += 1
	if players == 0:
		return "defeat"

	var v = meta.get("victory", "defeat_all")
	var vtype: String = v if v is String else v.get("type", "defeat_all")

	# protected NPCs must survive on any victory type
	if v is Dictionary:
		for pid in v.get("protect", []):
			var u := _find(units, pid)
			if u == null or not u.is_alive():
				return "defeat"

	match vtype:
		"boss":
			var boss: Unit = _find(units, str(v.get("boss", "")))
			if boss == null or not boss.is_alive():
				return "victory"
		"survive":
			# defend for N player turns; meta["_turn"] is maintained by the caller
			if int(meta.get("_turn", 0)) >= int(v.get("turns", 1)):
				return "victory"
		_:
			var enemies := false
			for u in units:
				if u.faction == "enemy" and u.is_alive():
					enemies = true
					break
			if not enemies:
				return "victory"
	return "ongoing"

## S04: persuasion success — the persuaded boss retreats from the map and
## the victory condition degrades to routing the remaining enemies.
static func apply_persuade(meta: Dictionary, units: Array, target_id: String) -> bool:
	var u := _find(units, target_id)
	if u == null or not u.is_alive():
		return false
	u.alive = false
	u.hp = 0
	u.retreating = true   # withdrew, not slain — no aftermath relic/fall
	meta["victory"] = {"type": "defeat_all"}
	return true

## B03: "倒した相手のその後" — data-driven aftermath for slain named
## enemy commanders. meta["aftermath"] is a dict of enemy_id -> entry:
##   {"fall_dialogue": "chN_fall_x",        # last words shown on kill
##    "relic": {"name": "折れた剣..."},      # relic left on the death tile
##    "squad_retreat": true}                # remaining grunts lose the will
## For each dead enemy with an entry (once each, tracked in
## meta["_aftermath_done"]): sets flags["fell_<id>"] (persisted to the
## save via GameFlow.flags), records the relic + fall dialogue id, and
## marks surviving non-boss enemies `retreating`.
## Returns {"relics": [{pos,name}], "fall_dialogues": [ids],
##          "retreated": int, "flags": {name: true}}.
static func apply_aftermath(meta: Dictionary, units: Array, flags: Dictionary) -> Dictionary:
	var out := {"relics": [], "fall_dialogues": [], "retreated": 0, "flags": {}}
	var done: Array = meta.get("_aftermath_done", [])
	var af: Dictionary = meta.get("aftermath", {})
	for u in units:
		if u.faction != "enemy" or u.is_alive() or u.retreating or u.id in done:
			continue
		var entry: Dictionary = af.get(u.id, {})
		if entry.is_empty():
			continue
		done.append(u.id)
		var flag: String = "fell_" + u.id
		flags[flag] = true
		out["flags"][flag] = true
		if entry.has("relic"):
			out["relics"].append({
				"pos": u.pos,
				"name": String(entry["relic"].get("name", "遺留品")),
			})
		if String(entry.get("fall_dialogue", "")) != "":
			out["fall_dialogues"].append(String(entry["fall_dialogue"]))
		if entry.get("squad_retreat", false):
			for e in units:
				if e.faction == "enemy" and e.is_alive() and not e.is_boss:
					e.retreating = true
					out["retreated"] += 1
	meta["_aftermath_done"] = done
	return out

## A03: scripted map events (e.g. ch6 truth reveal -> reinforcement wave
## + victory condition change). meta["events"] is a list of:
##   {"id": "...", "when": {"turn": N, "flags": [...], "unit_dead": id,
##                          "any": [<same condition keys>]},
##    "spawns": [<enemy spawn dicts>], "set_flags": [...],
##    "victory": <new victory dict>}
## ctx: {"turn": int, "flags": Dictionary}. Fired event ids are recorded
## in meta["_fired_events"] so each event triggers exactly once.
## Returns {"spawns": Array, "flags": Array, "victory_changed": bool};
## the caller materializes spawns (needs a DataDB) and stores flags.
static func apply_events(meta: Dictionary, units: Array, ctx: Dictionary) -> Dictionary:
	var out := {"spawns": [], "flags": [], "victory_changed": false}
	var fired: Array = meta.get("_fired_events", [])
	for ev in meta.get("events", []):
		var eid := str(ev.get("id", ""))
		if eid in fired:
			continue
		if not _when_met(ev.get("when", {}), units, ctx):
			continue
		fired.append(eid)
		for sp in ev.get("spawns", []):
			out["spawns"].append(sp)
		for f in ev.get("set_flags", []):
			out["flags"].append(f)
		if ev.has("victory"):
			meta["victory"] = ev["victory"]
			out["victory_changed"] = true
	meta["_fired_events"] = fired
	return out

static func _when_met(when: Dictionary, units: Array, ctx: Dictionary) -> bool:
	if when.has("any"):
		for sub in when["any"]:
			if _when_met(sub, units, ctx):
				return true
		return false
	if when.has("turn") and int(ctx.get("turn", 0)) < int(when["turn"]):
		return false
	var flags: Dictionary = ctx.get("flags", {})
	for f in when.get("flags", []):
		if not flags.get(str(f), false):
			return false
	if when.has("unit_dead"):
		var u := _find(units, str(when["unit_dead"]))
		if u != null and u.is_alive():
			return false
	return true

static func _find(units: Array, id: String) -> Unit:
	for u in units:
		if u.id == id:
			return u
	return null
