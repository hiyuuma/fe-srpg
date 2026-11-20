extends RefCounted
## Circular face icons for map tokens (named units with bust art).

const PortraitDB = preload("res://src/ui/portrait_db.gd")

const ICON_PX := 64
## Normalized crop on 1086×1448 busts: square centered on the face (eyes ~22% from top).
const FACE_CENTER := Vector2(0.5, 0.22)
const FACE_SIDE := 0.38

static var _cache: Dictionary = {}

static func texture_for(unit_id: String) -> Texture2D:
	if unit_id.is_empty():
		return null
	if _cache.has(unit_id):
		return _cache[unit_id]
	var path := PortraitDB.bust_for(unit_id)
	if path.is_empty() or not ResourceLoader.exists(path):
		_cache[unit_id] = null
		return null
	var src: Texture2D = load(path)
	var img := src.get_image()
	if img.is_empty():
		_cache[unit_id] = null
		return null
	var w := img.get_width()
	var h := img.get_height()
	var side := int(minf(float(w), float(h)) * FACE_SIDE)
	var cx := int(float(w) * FACE_CENTER.x)
	var cy := int(float(h) * FACE_CENTER.y)
	var x0 := clampi(cx - side / 2, 0, w - side)
	var y0 := clampi(cy - side / 2, 0, h - side)
	var crop := img.get_region(Rect2i(x0, y0, side, side))
	crop.resize(ICON_PX, ICON_PX, Image.INTERPOLATE_LANCZOS)
	_apply_circle_mask(crop)
	var tex := ImageTexture.create_from_image(crop)
	_cache[unit_id] = tex
	return tex

static func _apply_circle_mask(img: Image) -> void:
	var r := ICON_PX * 0.5
	var center := Vector2(r, r)
	for y in ICON_PX:
		for x in ICON_PX:
			if Vector2(x + 0.5, y + 0.5).distance_to(center) > r - 0.5:
				img.set_pixel(x, y, Color(0, 0, 0, 0))

static func has_icon(unit_id: String) -> bool:
	return texture_for(unit_id) != null