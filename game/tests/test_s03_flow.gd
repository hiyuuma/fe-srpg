extends TestBase
## S03: GameFlow slice script — real chapter progression, timeskip,
## chapter-boundary save / continue.

const GameFlowScript = preload("res://src/ui/game_flow.gd")

var gf: Node
var phases: Array = []

func mkflow() -> Node:
	var f: Node = GameFlowScript.new()
	f.phase_changed.connect(func(p): phases.append(p))
	f._ready()
	phases.clear()  # drop the initial TITLE emit
	return f

func drive_to_end(limit: int = 64, units_per_map: Array = []) -> void:
	var guard := 0
	while guard < limit:
		guard += 1
		var p: int = phases.back() if not phases.is_empty() else -1
		match p:
			GameFlowScript.Phase.DIALOGUE: gf.on_dialogue_finished()
			GameFlowScript.Phase.PREP: gf.on_prep_finished()
			GameFlowScript.Phase.MAP: gf.on_map_victory(units_per_map)
			GameFlowScript.Phase.BASE: gf.on_base_finished()
			GameFlowScript.Phase.END: return
			_: return

func run() -> void:
	var Ph := GameFlowScript.Phase

	# --- full campaign walk (B02: prologue..ch15 -> ending -> complete) ---
	gf = mkflow()
	phases = []
	gf.begin_new_game()
	drive_to_end(256)
	var want := [
		Ph.DIALOGUE,                                               # prologue story
		Ph.DIALOGUE, Ph.PREP, Ph.MAP, Ph.DIALOGUE, Ph.BASE,      # prologue + first base
		Ph.DIALOGUE, Ph.PREP, Ph.MAP, Ph.DIALOGUE, Ph.BASE,      # ch1 + academy base
		Ph.DIALOGUE, Ph.PREP, Ph.MAP, Ph.DIALOGUE, Ph.BASE,      # ch2 + academy base
		Ph.DIALOGUE, Ph.PREP, Ph.MAP, Ph.DIALOGUE, Ph.BASE,      # ch3 + academy base
		Ph.DIALOGUE, Ph.PREP, Ph.MAP, Ph.DIALOGUE, Ph.BASE,      # ch4 + academy base
		Ph.DIALOGUE, Ph.PREP, Ph.MAP, Ph.DIALOGUE, Ph.BASE,      # ch5 + academy base
		Ph.DIALOGUE, Ph.PREP, Ph.MAP, Ph.DIALOGUE,               # ch6 (no base: school dissolves)
		Ph.DIALOGUE,                                           # interlude_intro
		Ph.DIALOGUE, Ph.PREP, Ph.MAP, Ph.DIALOGUE,               # ch7 (no camp: escape first)
	]
	for i in range(8):  # ch8..ch15: intro + field camp + map + outro
		want.append_array([Ph.DIALOGUE, Ph.BASE, Ph.PREP, Ph.MAP, Ph.DIALOGUE])
	want.append(Ph.DIALOGUE)   # ending
	want.append(Ph.END)
	eq(phases.size(), want.size(), "phase count through slice")
	for i in mini(phases.size(), want.size()):
		eq(phases[i], want[i], "phase[%d]" % i)
	eq(gf.game_phase, "war", "war phase after timeskip")
	eq(gf.step_index, GameFlowScript.SLICE_SCRIPT.size(), "script consumed")

	# dialogue / map ids track the script
	gf = mkflow()
	phases = []
	gf.begin_new_game()
	eq(gf.current_dialogue_id, "prologue", "first dialogue id (prologue.json)")
	gf.on_dialogue_finished()
	eq(gf.current_dialogue_id, "prologue_intro", "序章 intro after prologue")
	gf.on_dialogue_finished()
	eq(gf.current_map_id, "prologue_training", "first map id")
	gf.on_prep_finished()
	gf.on_map_victory([])
	eq(gf.current_dialogue_id, "prologue_outro", "outro dialogue id")
	gf.on_dialogue_finished()
	eq(gf.current_base_kind, "first", "first base AP kind")

	# --- roster persists & timeskip converts academy -> war ---
	gf = mkflow()
	phases = []
	var ren := Unit.new()
	ren.id = "ren"; ren.faction = "player"; ren.class_id = "cadet"
	ren.level = 5; ren.weapon_id = "iron_sword"; ren.stats = {"hp": 20}
	gf.begin_new_game()
	# capture ren at the prologue victory, then walk the rest with no captures
	gf.on_dialogue_finished()
	gf.on_dialogue_finished()
	gf.on_prep_finished()
	gf.on_map_victory([ren])
	drive_to_end(256, [])
	var wr: Unit = gf.roster.get("ren")
	ok(wr != null, "ren survives in roster")
	eq(wr.class_id, "officer_sword", "timeskip swaps class")
	eq(wr.level, 10, "timeskip level +5")

	# --- chapter-boundary save + continue ---
	gf = mkflow()
	phases = []
	gf.begin_new_game()           # -> DIALOGUE prologue_intro (boundary save)
	ok(gf.has_continue(), "boundary save written")
	var saved_step: int = gf.step_index
	var gf2 := mkflow()
	ok(gf2.continue_game(), "continue_game loads save")
	eq(gf2.step_index, saved_step, "continue resumes same step")
	eq(phases.back(), Ph.DIALOGUE, "continue lands on dialogue phase")
	eq(gf2.current_dialogue_id, "prologue", "continue same dialogue")

	# missing save -> false
	DirAccess.remove_absolute(GameFlowScript.SAVE_PATH)
	var gf3 := mkflow()
	ok(not gf3.continue_game(), "no save -> continue false")
