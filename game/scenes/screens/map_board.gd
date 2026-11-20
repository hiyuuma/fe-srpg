extends Control
## Tile + unit drawing; emits tile_clicked / tile_hovered.

signal tile_clicked(cell: Vector2i)
signal tile_hovered(cell: Vector2i)

const TerrainPalette = preload("res://src/ui/terrain_palette.gd")
const UnitMapIcon = preload("res://src/ui/unit_map_icon.gd")

var grid: MapGrid
var units: Array = []
var cursor: Vector2i = Vector2i.ZERO
var move_range: Dictionary = {}
var path_cells: Array = []
var relics: Array = []              # B03 aftermath relic markers {pos,name}
var tile_px: float = 48.0
var cam_offset: Vector2 = Vector2.ZERO
var zoom: float = 1.0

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

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom * 1.1, 0.5, 2.5)
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom / 1.1, 0.5, 2.5)
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var cell := _pixel_to_cell(event.position)
			if grid and grid.in_bounds(cell):
				tile_clicked.emit(cell)
	if event is InputEventMouseMotion:
		var cell := _pixel_to_cell(event.position)
		if grid and grid.in_bounds(cell):
			tile_hovered.emit(cell)
	if event is InputEventKey and event.pressed:
		var d := Vector2i.ZERO
		match event.keycode:
			KEY_LEFT, KEY_A: d = Vector2i(-1, 0)
			KEY_RIGHT, KEY_D: d = Vector2i(1, 0)
			KEY_UP, KEY_W: d = Vector2i(0, -1)
			KEY_DOWN, KEY_S: d = Vector2i(0, 1)
		if d != Vector2i.ZERO:
			cursor = (cursor + d).clamp(Vector2i.ZERO, Vector2i(grid.width - 1, grid.height - 1))
			queue_redraw()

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
	var p := Vector2(u.pos) * tile_px * zoom + cam_offset
	var r := Rect2(p + Vector2(4, 4), Vector2(tile_px * zoom - 8, tile_px * zoom - 8))
	var w: Dictionary = GameFlow.db.weapon(u.weapon_id)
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
	var hp_r := Rect2(r.position, Vector2(r.size.x * float(u.hp) / float(u.max_hp()), 4))
	draw_rect(hp_r, Color(0.2, 0.85, 0.35))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(0.1, 0.1, 0.1, 0.8))