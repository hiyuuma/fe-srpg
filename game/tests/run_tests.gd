extends SceneTree
## Test runner: godot --headless --path game -s tests/run_tests.gd
## Runs every TestXxx in TESTS and exits non-zero on any failure.

const TESTS := [
	"res://tests/test_f01_grid.gd",
	"res://tests/test_f02_combat.gd",
	"res://tests/test_f03_ai.gd",
	"res://tests/test_f04_growth.gd",
	"res://tests/test_f05_support.gd",
	"res://tests/test_f06_dialogue.gd",
	"res://tests/test_f07_base.gd",
	"res://tests/test_f08_save.gd",
	"res://tests/test_s01_units.gd",
	"res://tests/test_s02_maps.gd",
	"res://tests/test_s03_flow.gd",
	"res://tests/test_s04_persuade.gd",
	"res://tests/test_a01_maps.gd",
	"res://tests/test_a03_events.gd",
	"res://tests/test_b01_war_maps.gd",
	"res://tests/test_b03_aftermath.gd",
	"res://tests/test_b04_war.gd",
	"res://tests/test_c01_support_convos.gd",
	"res://tests/test_p7a_input.gd",
]

func _init() -> void:
	var total_pass := 0
	var total_fail := 0
	var ran := 0
	for path in TESTS:
		if not ResourceLoader.exists(path):
			continue
		var script: GDScript = load(path)
		var test: TestBase = script.new()
		ran += 1
		test.run()
		test.report(path.get_file().get_basename())
		total_pass += test.passed
		total_fail += test.failed
	print("==== %d suites, %d assertions: %d passed, %d failed ====" % [ran, total_pass + total_fail, total_pass, total_fail])
	quit(1 if total_fail > 0 else 0)
