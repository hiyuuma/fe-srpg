extends RefCounted
## Terrain colors / simple patterns for map rendering (9 types from balance.json).
## P01: use tile art from assets/tiles/ when linked; otherwise solid-color fallback.

const TILE_FILES := {
	"plain": "TILE_PLAIN.png",
	"forest": "TILE_FOREST.png",
	"mountain": "TILE_MOUNTAIN.png",
	"fort": "TILE_FORT.png",
	"village": "TILE_VILLAGE.png",
	"water": "TILE_WATER.png",
	"river": "TILE_WATER.png",
	"canal": "TILE_WATER.png",
	"bridge": "TILE_BRIDGE.png",
	"throne": "TILE_THRONE.png",
}

const COLORS := {
	"plain": Color(0.45, 0.62, 0.38),
	"forest": Color(0.22, 0.48, 0.28),
	"fort": Color(0.55, 0.52, 0.42),
	"mountain": Color(0.5, 0.48, 0.52),
	"river": Color(0.25, 0.45, 0.75),
	"bridge": Color(0.6, 0.5, 0.35),
	"wall": Color(0.35, 0.35, 0.38),
	"floor": Color(0.72, 0.68, 0.62),
	"cliff": Color(0.42, 0.4, 0.45),
	"sand": Color(0.78, 0.7, 0.45),
	"rubble": Color(0.42, 0.4, 0.38),
	"canal": Color(0.2, 0.4, 0.65),
	"gate": Color(0.5, 0.42, 0.3),
	"throne": Color(0.75, 0.6, 0.35),
}

static var _tile_textures: Dictionary = {}

static func color_for(id: String) -> Color:
	return COLORS.get(id, Color.GRAY)

static func _tile_texture(id: String) -> Texture2D:
	if _tile_textures.has(id):
		return _tile_textures[id]
	var file: String = TILE_FILES.get(id, "")
	if file.is_empty():
		_tile_textures[id] = null
		return null
	var path := "res://assets/tiles/" + file
	if not ResourceLoader.exists(path):
		_tile_textures[id] = null
		return null
	_tile_textures[id] = load(path) as Texture2D
	return _tile_textures[id]

static func draw_tile(canvas: CanvasItem, rect: Rect2, id: String) -> void:
	var tex := _tile_texture(id)
	if tex:
		canvas.draw_texture_rect(tex, rect, false)
		canvas.draw_rect(rect, Color(0, 0, 0, 0.12), false, 1.0)
		return
	var col := color_for(id)
	canvas.draw_rect(rect, col)
	canvas.draw_rect(rect, Color(0, 0, 0, 0.15), false, 1.0)
	match id:
		"forest":
			canvas.draw_circle(rect.position + rect.size * 0.35, rect.size.x * 0.12, col.lightened(0.15))
			canvas.draw_circle(rect.position + rect.size * 0.65, rect.size.x * 0.1, col.darkened(0.1))
		"river", "bridge":
			canvas.draw_line(rect.position, rect.end, col.lightened(0.2), 2.0)
		"mountain":
			var c := rect.get_center()
			canvas.draw_colored_polygon(
				PackedVector2Array([c + Vector2(0, -rect.size.y * 0.3), c + Vector2(-rect.size.x * 0.25, rect.size.y * 0.2), c + Vector2(rect.size.x * 0.25, rect.size.y * 0.2)]),
				col.lightened(0.12)
			)
		"fort":
			canvas.draw_rect(rect.grow(-rect.size.x * 0.25), col.darkened(0.15))
		_:
			pass