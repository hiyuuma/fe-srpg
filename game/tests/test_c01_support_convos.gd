extends TestBase
## C01: support-talk discovery by filename convention, war-phase gate
## for rank A, and read-set persistence through the save shape.

const SupportConversations = preload("res://src/core/support_conversations.gd")
const SupportSystem = preload("res://src/core/support.gd")
const SaveSystem = preload("res://src/core/save_system.gd")

const FIXTURE_DIR := "user://c01_fixture/"

var db: DataDB
var sup: SupportSystem
var convos: SupportConversations

func _write(fname: String, body: String) -> void:
	var f := FileAccess.open(FIXTURE_DIR + fname, FileAccess.WRITE)
	f.store_string(body)
	f.close()

func _fixture() -> void:
	DirAccess.make_dir_recursive_absolute(FIXTURE_DIR)
	var dlg := '{"id":"x","scenes":[{"speaker":"a","text":"hi"}]}'
	_write("support_dirk_nicholas_c.json", dlg)
	_write("support_dirk_nicholas_b.json", dlg)
	_write("support_dirk_nicholas_a.json", dlg)
	# non-matching names must be ignored
	_write("support_nicholas_dirk_c.json", dlg)   # id order reversed
	_write("support_dirk_nicholas_d.json", dlg)   # bad rank
	_write("support_dirk_nicholas.json", dlg)     # missing rank
	_write("support_.json", dlg)                  # empty ids
	_write("ch1_intro.json", dlg)                 # not a support file
	_write("notes.txt", dlg)                      # not json

func _cleanup() -> void:
	var d := DirAccess.open(FIXTURE_DIR)
	if d:
		for fname in d.get_files():
			d.remove(fname)
	DirAccess.remove_absolute(FIXTURE_DIR)

func run() -> void:
	db = DataDB.load_default()
	sup = SupportSystem.new(db)
	convos = SupportConversations.new()
	_fixture()

	# --- filename convention detection ---
	var entries: Array = SupportConversations.scan(FIXTURE_DIR)
	eq(entries.size(), 3, "scan finds only valid support_*_<rank>.json")
	var ids := []
	for e in entries:
		ids.append(e["id"])
	ok("dirk_nicholas_a" in ids and "dirk_nicholas_b" in ids
		and "dirk_nicholas_c" in ids, "detected ids")
	var c_entry: Dictionary = entries[0]
	eq(c_entry["a"], "dirk", "id1 parsed")
	eq(c_entry["b"], "nicholas", "id2 parsed")
	eq(c_entry["rank"], "A" if c_entry["id"].ends_with("_a") else "C", "rank parsed")
	ok(String(c_entry["path"]).ends_with(".json"), "path recorded")

	# --- unlock gating by rank ---
	for i in 3: sup.on_base_talk("dirk", "nicholas")   # 24 -> C
	var unl: Array = convos.unlocked(sup, false, FIXTURE_DIR)
	eq(unl.size(), 1, "rank C unlocks only the C talk")
	for i in 5: sup.on_base_talk("dirk", "nicholas")   # +40 -> 64 -> B
	unl = convos.unlocked(sup, false, FIXTURE_DIR)
	eq(unl.size(), 2, "rank B unlocks C and B talks")
	for i in 7: sup.on_base_talk("dirk", "nicholas")   # +56 -> 120 -> A
	unl = convos.unlocked(sup, false, FIXTURE_DIR)
	eq(unl.size(), 2, "A talk stays locked in academy phase")
	unl = convos.unlocked(sup, true, FIXTURE_DIR)
	eq(unl.size(), 3, "A talk unlocks in war phase")

	# --- undelivered files are skipped (no crash, just absent) ---
	DirAccess.remove_absolute(FIXTURE_DIR + "support_dirk_nicholas_a.json")
	unl = convos.unlocked(sup, true, FIXTURE_DIR)
	eq(unl.size(), 2, "undelivered A file is silently absent")

	# --- read tracking + save/restore ---
	convos.mark_read("dirk_nicholas_b")
	ok(convos.is_read("dirk_nicholas_b"), "mark_read")
	ok(not convos.is_read("dirk_nicholas_c"), "unread by default")
	var ss := SaveSystem.new(db)
	var state := ss.make_state([], sup.to_dict(), "ch8", "war", {})
	state["read_supports"] = convos.to_dict()
	var save_path := "user://c01_save_test.json"
	ok(ss.save(save_path, state), "save writes")
	var loaded: Dictionary = ss.load_state(save_path)
	var convos2 := SupportConversations.new()
	convos2.from_dict(loaded.get("read_supports", {}))
	ok(convos2.is_read("dirk_nicholas_b"), "read flag survives save/load")
	DirAccess.remove_absolute(save_path)

	_cleanup()
