extends TestBase

const DialoguePlayer = preload("res://src/core/dialogue.gd")

const PATH := "res://data/dialogue/prologue_intro.json"

func run() -> void:
	var d := DialoguePlayer.load_file(PATH)
	eq(d.data.get("id"), "prologue_intro", "script id loaded")
	ok(d.scenes.size() >= 6, "scene count")
	ok(not d.is_finished(), "not finished at start")
	eq(d.current(), {}, "current empty before start")

	# sequential advance preserves order
	var s1: Dictionary = d.next()
	eq(s1["speaker"], "narrator", "first scene narrator")
	var s2: Dictionary = d.next()
	eq(s2["speaker"], "severina", "second scene severina")
	ok(s2["text"].contains("特待生"), "text body present")
	eq(s2["bg"], "academy_courtyard", "bg field")
	eq(d.backlog.size(), 2, "backlog grows")

	# finish all
	while not d.is_finished():
		d.next()
	eq(d.backlog.size(), d.scenes.size(), "full backlog")
	eq(d.next(), {}, "next at end returns empty")

	# skip stops immediately
	var d2 := DialoguePlayer.load_file(PATH)
	d2.next(); d2.next()
	d2.skip()
	ok(d2.is_finished(), "skip finishes")
	eq(d2.next(), {}, "no scenes after skip")
	eq(d2.backlog.size(), 2, "skipped scenes not in backlog")

	# auto flag + required fields on every scene
	d2.set_auto(true)
	ok(d2.auto, "auto flag")
	for s in d2.scenes:
		ok(s.has("speaker") and s.has("text"), "required keys on scene")

	# malformed data rejected cleanly? (assert-based loader)
	var d3 := DialoguePlayer.new()
	d3.load_string('{"id":"x","scenes":[]}')
	ok(d3.is_finished(), "empty script finishes immediately")
