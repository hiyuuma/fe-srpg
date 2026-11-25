extends TestBase
## 7A: mouse/touch input on the tactical board — click select,
## hover highlight, right-click cancel, drag pan, wheel zoom, and the
## keyboard arrow path kept working.

const Board = preload("res://scenes/screens/map_board.gd")

func _press(btn: int, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = btn
	e.position = pos
	e.pressed = true
	return e

func _release(btn: int, pos: Vector2) -> InputEventMouseButton:
	var e := _press(btn, pos)
	e.pressed = false
	return e

func _motion(pos: Vector2, rel: Vector2 = Vector2.ZERO) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.relative = rel
	return e

func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e

func _board() -> Control:
	var b: Control = Board.new()
	b.db = DataDB.load_default()
	b.grid = MapGrid.new(b.db, 8, 6)
	b.size = Vector2(800, 600)
	return b

func run() -> void:
	# pixel->cell respects camera offset / zoom
	var b := _board()
	b.cam_offset = Vector2(48, 0)
	eq(b._pixel_to_cell(Vector2(96, 4)), Vector2i(1, 0), "pixel->cell with offset")
	b.cam_offset = Vector2.ZERO
	b.zoom = 2.0
	eq(b._pixel_to_cell(Vector2(96, 4)), Vector2i(1, 0), "pixel->cell with zoom")
	b.zoom = 1.0

	# left press+release within threshold emits tile_clicked
	var clicked: Array = []
	b.tile_clicked.connect(func(c): clicked.append(c))
	b._input(_press(MOUSE_BUTTON_LEFT, Vector2(5, 53)))
	b._input(_release(MOUSE_BUTTON_LEFT, Vector2(5, 53)))
	eq(clicked.size(), 1, "left click emits tile_clicked once")
	eq(clicked[0], Vector2i(0, 1), "left click reports cell under cursor")

	# click outside the grid does not emit
	b._input(_press(MOUSE_BUTTON_LEFT, Vector2(799, 599)))
	b._input(_release(MOUSE_BUTTON_LEFT, Vector2(799, 599)))
	eq(clicked.size(), 1, "out-of-bounds click ignored")

	# left drag beyond threshold pans the camera and suppresses the click
	b._input(_press(MOUSE_BUTTON_LEFT, Vector2(10, 10)))
	b._input(_motion(Vector2(70, 10), Vector2(60, 0)))
	b._input(_release(MOUSE_BUTTON_LEFT, Vector2(70, 10)))
	eq(clicked.size(), 1, "drag does not emit tile_clicked")
	ok(b.cam_offset.x > 0, "drag pans cam_offset")

	# right click requests cancel (only when not dragged)
	var cancels: Array = []
	b.cancel_requested.connect(func(): cancels.append(1))
	b._input(_press(MOUSE_BUTTON_RIGHT, Vector2(5, 5)))
	b._input(_release(MOUSE_BUTTON_RIGHT, Vector2(5, 5)))
	eq(cancels.size(), 1, "right click emits cancel_requested")
	b._input(_press(MOUSE_BUTTON_RIGHT, Vector2(5, 5)))
	b._input(_motion(Vector2(65, 5), Vector2(60, 0)))
	b._input(_release(MOUSE_BUTTON_RIGHT, Vector2(65, 5)))
	eq(cancels.size(), 1, "right drag pans instead of cancelling")

	# hover emits tile_hovered and records hover_cell for the highlight
	b.cam_offset = Vector2.ZERO
	var hov: Array = []
	b.tile_hovered.connect(func(c): hov.append(c))
	b._input(_motion(Vector2(104, 56)))
	eq(hov.size(), 1, "motion emits tile_hovered")
	eq(hov[0], Vector2i(2, 1), "hover reports cell under cursor")
	eq(b.hover_cell, Vector2i(2, 1), "hover_cell tracked for highlight")
	b._input(_motion(Vector2(799, 599)))
	eq(b.hover_cell, Vector2i(-1, -1), "hover_cell clears off-grid")

	# wheel still zooms
	var z0: float = b.zoom
	b._input(_press(MOUSE_BUTTON_WHEEL_UP, Vector2(5, 5)))
	ok(b.zoom > z0, "wheel up zooms in")
	b._input(_press(MOUSE_BUTTON_WHEEL_DOWN, Vector2(5, 5)))
	eq(b.zoom, z0, "wheel down zooms back out")

	# keyboard cursor movement unchanged (regression)
	b.cursor = Vector2i(3, 3)
	b._input(_key(KEY_RIGHT))
	eq(b.cursor, Vector2i(4, 3), "arrow keys still move the cursor")
	b._input(_key(KEY_W))
	eq(b.cursor, Vector2i(4, 2), "WASD keys still move the cursor")

	# touch support wired at the project level
	ok(bool(ProjectSettings.get_setting(
		"input_devices/pointing/emulate_mouse_from_touch", false)),
		"emulate_mouse_from_touch enabled")
	ok(bool(ProjectSettings.get_setting(
		"input_devices/pointing/emulate_touch_from_mouse", false)),
		"emulate_touch_from_mouse enabled")
