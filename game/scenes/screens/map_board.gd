extends Control
## Tile + unit drawing; emits tile_clicked / tile_hovered.

signal tile_clicked(cell: Vector2i)
signal tile_hovered(cell: Vector2i)
signal cancel_requested()
signal cursor_moved(cell: Vector2i)

const TerrainPalette = preload("res://src/ui/terrain_palette.gd")
const UnitMapIcon = preload("res://src/ui/unit_map_icon.gd")

var grid: MapGrid
var db: DataDB                    # injected by map_screen (avoids autoload dependency)
var units: Array = []
var cursor: Vector2i = Vector2i.ZERO
var move_range: Dictionary = {}
var hover_range: Dictionary = {}     # preview-only range shown while hovering a unit
var path_cells: Array = []
var relics: Array = []              # B03 aftermath relic markers {pos,name}
var tile_px: float = 48.0
var cam_offset: Vector2 = Vector2.ZERO
var zoom: float = 1.0
var hover_cell: Vector2i = Vector2i(-1, -1)
var danger_cells: Dictionary = {}      # cells within enemy attack range (8B)
var selected_pos: Vector2i = Vector2i(-1, -1)
var input_locked: bool = false
var unit_anim_pos: Dictionary = {}     # unit id -> fractional cell position while moving
var anim_time: float = 0.0

# Drag state: a press within this radius still counts as a click on release;
# beyond it the gesture becomes a camera pan (mouse drag / touch drag).
const DRAG_THRESHOLD := 10.0
var _press_button: int = 0
var _press_pos: Vector2 = Vector2.ZERO
var _dragging: bool = false

# Pinch zoom (two-finger); reset when fewer than two touches remain.
var _active_touches: Dictionary = {}
var _pinch_base_dist: float = -1.0
var _pinch_base_zoom: float = 1.0

const FACTION_COL := {"player": Color(0.25, 0.45, 0.85), "enemy": Color(0.85, 0.3, 0.25)}
const TYPE_COL := {
	"sword": Color(0.35, 0.5, 0.9),
	"lance": Color(0.9, 0.35, 0.35),
	"axe": Color(0.9, 0.55, 0.2),
	"bow": Color(0.35, 0.75, 0.4),
	"anima": Color(0.55, 0.4, 0.9),
	"staff": Color(0.85, 0.85, 0.45),
}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process_input(true)
	set_process(true)

func _process(delta: float) -> void:
	anim_time += delta
	queue_redraw()

func set_unit_anim(uid: String, cell_pos: Vector2) -> void:
	unit_anim_pos[uid] = cell_pos

func clear_unit_anim(uid: String) -> void:
	unit_anim_pos.erase(uid)

func _input(event: InputEvent) -> void:
	if input_locked:
		return
	if event is InputEventMagnifyGesture:
		zoom = clampf(zoom * event.factor, 0.5, 2.5)
		_clamp_cam()
		queue_redraw()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_active_touches[event.index] = event.position
		else:
			_active_touches.erase(event.index)
			if _active_touches.size() < 2:
				_pinch_base_dist = -1.0
		if _active_touches.size() == 2:
			_apply_pinch()
		return
	if event is InputEventScreenDrag:
		if _active_touches.has(event.index):
			_active_touches[event.index] = event.position
		if _active_touches.size() == 2:
			_apply_pinch()
		return
	if event is InputEventMouseButton:
		if event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom = clampf(zoom * 1.1, 0.5, 2.5)
				_clamp_cam()
				queue_redraw()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom = clampf(zoom / 1.1, 0.5, 2.5)
				_clamp_cam()
				queue_redraw()
			elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
				_press_button = event.button_index
				_press_pos = event.position
				_dragging = false
		else:
			var was_drag := _dragging
			_dragging = false
			var btn := _press_button
			_press_button = 0
			if was_drag:
				return
			var cell := _pixel_to_cell(event.position)
			match btn:
				MOUSE_BUTTON_LEFT:
					if grid and grid.in_bounds(cell):
						tile_clicked.emit(cell)
				MOUSE_BUTTON_RIGHT:
					cancel_requested.emit()
	if event is InputEventMouseMotion:
		if _press_button != 0:
			if not _dragging and event.position.distance_to(_press_pos) > DRAG_THRESHOLD:
				_dragging = true
			if _dragging:
				cam_offset += event.relative
				_clamp_cam()
				queue_redraw()
				return
		var cell := _pixel_to_cell(event.position)
		if grid and grid.in_bounds(cell):
			if cell != hover_cell:
				hover_cell = cell
				queue_redraw()
			tile_hovered.emit(cell)
		elif hover_cell != Vector2i(-1, -1):
			hover_cell = Vector2i(-1, -1)
			queue_redraw()
	if event is InputEventKey and event.pressed:
		var d := Vector2i.ZERO
		match event.keycode:
			KEY_LEFT, KEY_A: d = Vector2i(-1, 0)
			KEY_RIGHT, KEY_D: d = Vector2i(1, 0)
			KEY_UP, KEY_W: d = Vector2i(0, -1)
			KEY_DOWN, KEY_S: d = Vector2i(0, 1)
		if d != Vector2i.ZERO:
			cursor = (cursor + d).clamp(Vector2i.ZERO, Vector2i(grid.width - 1, grid.height - 1))
			cursor_moved.emit(cursor)
			queue_redraw()

func _apply_pinch() -> void:
	var keys: Array = _active_touches.keys()
	if keys.size() != 2:
		_pinch_base_dist = -1.0
		return
	var p0: Vector2 = _active_touches[keys[0]]
	var p1: Vector2 = _active_touches[keys[1]]
	var dist := p0.distance_to(p1)
	if _pinch_base_dist < 0.0:
		_pinch_base_dist = dist
		_pinch_base_zoom = zoom
		return
	if _pinch_base_dist > 4.0:
		zoom = clampf(_pinch_base_zoom * (dist / _pinch_base_dist), 0.5, 2.5)
		_clamp_cam()

func _clamp_cam() -> void:
	if grid == null:
		return
	var map_px := Vector2(grid.width, grid.height) * tile_px * zoom
	var lo := Vector2(minf(0.0, size.x - map_px.x), minf(0.0, size.y - map_px.y))
	cam_offset = cam_offset.clamp(lo - Vector2.ONE * tile_px * zoom, Vector2.ONE * tile_px * zoom * 2.0)

func _pixel_to_cell(p: Vector2) -> Vector2i:
	var local := (p - cam_offset) / (tile_px * zoom)
	return Vector2i(int(floor(local.x)), int(floor(local.y)))

func _draw() -> void:
	if grid == null:
		return
	for y in grid.height:
		for x in grid.width:
			var rect := Rect2(Vector2(x, y) * tile_px * zoom + cam_offset, Vector2.ONE * tile_px * zoom)
			TerrainPalette.draw_tile(self, rect, grid.terrain_at(Vector2i(x, y)))
			if move_range.has(Vector2i(x, y)):
				draw_rect(rect, Color(0.2, 0.6, 1.0, 0.35))
			elif hover_range.has(Vector2i(x, y)):
				draw_rect(rect, Color(0.2, 0.6, 1.0, 0.18))
	for c in danger_cells:
		var dr := Rect2(Vector2(c) * tile_px * zoom + cam_offset, Vector2.ONE * tile_px * zoom)
		draw_rect(dr, Color(0.92, 0.18, 0.22, 0.28))
	if grid.in_bounds(hover_cell):
		var pulse := 0.12 + 0.1 * (sin(anim_time * 4.5) * 0.5 + 0.5)
		var hr := Rect2(Vector2(hover_cell) * tile_px * zoom + cam_offset, Vector2.ONE * tile_px * zoom)
		draw_rect(hr, Color(1, 1, 1, pulse))
		draw_rect(hr, Color(1, 1, 1, 0.35 + pulse), false, 1.5)
	for c in path_cells:
		var rect := Rect2(Vector2(c.x, c.y) * tile_px * zoom + cam_offset, Vector2.ONE * tile_px * zoom)
		draw_rect(rect, Color(1, 1, 0.35, 0.45))
	var cur_rect := Rect2(Vector2(cursor) * tile_px * zoom + cam_offset, Vector2.ONE * tile_px * zoom)
	draw_rect(cur_rect, Color(1, 1, 1, 0.9), false, 2.0)
	for r in relics:
		var rr := Rect2(Vector2(r["pos"]) * tile_px * zoom + cam_offset, Vector2.ONE * tile_px * zoom)
		draw_rect(rr, Color(0.2, 0.15, 0.25, 0.55))
		draw_string(ThemeDB.fallback_font, rr.position + Vector2(rr.size.x * 0.35, rr.size.y * 0.7),
			"†", HORIZONTAL_ALIGNMENT_LEFT, -1, int(22 * zoom), Color(0.9, 0.85, 0.7))
	for u in units:
		if not u.is_alive():
			continue
		_draw_unit(u)

func _draw_unit(u: Unit) -> void:
	var cell := Vector2(u.pos)
	if unit_anim_pos.has(u.id):
		cell = unit_anim_pos[u.id]
	var bounce := 0.0
	if u.pos == selected_pos and not unit_anim_pos.has(u.id):
		bounce = -5.0 * zoom * sin(anim_time * 5.0)
	var p := cell * tile_px * zoom + cam_offset + Vector2(0, bounce)
	var r := Rect2(p + Vector2(4, 4), Vector2(tile_px * zoom - 8, tile_px * zoom - 8))
	var w: Dictionary = db.weapon(u.weapon_id) if db else {}
	var col: Color = TYPE_COL.get(w.get("type", ""), FACTION_COL.get(u.faction, Color.GRAY))
	var face := UnitMapIcon.texture_for(u.id)
	if face:
		var pad := r.size.x * 0.06
		var inner := Rect2(r.position + Vector2.ONE * pad, r.size - Vector2.ONE * pad * 2)
		var center := inner.get_center()
		var radius := minf(inner.size.x, inner.size.y) * 0.48
		draw_circle(center, radius + 2.0 * zoom, FACTION_COL.get(u.faction, Color.GRAY))
		draw_circle(center, radius + 1.0 * zoom, Color.BLACK)
		var icon_r := Rect2(center - Vector2(radius, radius), Vector2.ONE * radius * 2.0)
		draw_texture_rect(face, icon_r, false)
	else:
		draw_rect(r, col)
		draw_rect(r, Color.BLACK, false, 1.0)
		var initial := u.id.substr(0, 1).to_upper()
		draw_string(ThemeDB.fallback_font, r.position + Vector2(8, r.size.y - 10), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * zoom))
	var mx := maxi(u.max_hp(), 1)
	var ratio := clampf(float(u.hp) / float(mx), 0.0, 1.0)
	var bar_h := 6.0 * zoom
	var bar_bg := Rect2(r.position + Vector2(0, r.size.y - bar_h - 2), Vector2(r.size.x, bar_h))
	draw_rect(bar_bg, Color(0.04, 0.05, 0.08, 0.92))
	var fill_col := Color(0.28, 0.88, 0.42) if ratio > 0.35 else Color(0.95, 0.52, 0.22)
	draw_rect(Rect2(bar_bg.position, Vector2(bar_bg.size.x * ratio, bar_bg.size.y)), fill_col)
	draw_rect(bar_bg, Color(0.82, 0.86, 0.95, 0.45), false, maxf(1.0, zoom * 0.5))