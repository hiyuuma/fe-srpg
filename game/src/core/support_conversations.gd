class_name SupportConversations
extends RefCounted
## C01: discovery, unlock gating and read tracking for support talks.
## Conversation files live in res://data/dialogue/ named
## support_<id1>_<id2>_<rank>.json where id1 < id2 (lexicographic)
## and rank is c / b / a. Files that have not been delivered yet are
## simply absent from the scan; nothing here fabricates them.
## Unlock rule (G1a): C/B unlock in academy base AND war field camp;
## A only unlocks after the timeskip (war phase), enforced via
## SupportSystem.rank()'s war-phase gate.

const DIALOGUE_DIR := "res://data/dialogue/"
const VALID_RANKS := ["c", "b", "a"]

const SupportSystem = preload("res://src/core/support.gd")

var read: Dictionary = {}   # convo id -> true

## Parse one filename into an entry dict, or {} if it does not match
## the support_<id1>_<id2>_<rank>.json convention.
static func parse_filename(fname: String) -> Dictionary:
	if not fname.begins_with("support_") or not fname.ends_with(".json"):
		return {}
	var body := fname.trim_prefix("support_").trim_suffix(".json")
	var parts := body.split("_")
	if parts.size() != 3:
		return {}
	var a := String(parts[0])
	var b := String(parts[1])
	var r := String(parts[2])
	if a.is_empty() or b.is_empty() or a >= b or r not in VALID_RANKS:
		return {}
	return {"id": body, "a": a, "b": b, "rank": r.to_upper()}

## Scan the dialogue dir for support files. Returns entries sorted by
## id: {"id", "a", "b", "rank": "C"/"B"/"A", "path"}.
static func scan(dir_path := DIALOGUE_DIR) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return out
	for fname in d.get_files():
		var e := parse_filename(String(fname))
		if not e.is_empty():
			e["path"] = dir_path.path_join(String(fname))
			out.append(e)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["id"] < y["id"])
	return out

## All delivered conversations whose required rank the pair has
## reached. war_phase gates rank A per F05/G1a.
func unlocked(support: SupportSystem, war_phase: bool, dir_path := DIALOGUE_DIR) -> Array:
	var out: Array = []
	for e in scan(dir_path):
		var have: String = support.rank(e["a"], e["b"], war_phase)
		if SupportSystem.RANK_ORDER[have] >= SupportSystem.RANK_ORDER[e["rank"]]:
			out.append(e)
	return out

func is_read(id: String) -> bool:
	return bool(read.get(id, false))

func mark_read(id: String) -> void:
	read[id] = true

func to_dict() -> Dictionary:
	return read.duplicate()

func from_dict(d: Dictionary) -> void:
	read = d.duplicate()
