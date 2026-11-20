extends Window
## U04: Unit detail with bust portrait and supports.

const PortraitDB = preload("res://src/ui/portrait_db.gd")
const SupportSystem = preload("res://src/core/support.gd")

var unit: Unit

func _init(u: Unit) -> void:
	unit = u

func _ready() -> void:
	title = "ユニット詳細 — " + PortraitDB.display_name(GameFlow.db, unit.id)
	size = Vector2i(880, 640)
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 12
	hb.offset_top = 12
	hb.offset_right = -12
	hb.offset_bottom = -12
	add_child(hb)
	var bust := TextureRect.new()
	bust.custom_minimum_size = Vector2(320, 480)
	bust.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	bust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var path := PortraitDB.bust_for(unit.id)
	if ResourceLoader.exists(path):
		bust.texture = load(path)
	hb.add_child(bust)
	var vb := VBoxContainer.new()
	hb.add_child(vb)
	var db := GameFlow.db
	var cdef: Dictionary = db.char_def(unit.id)
	var cls: Dictionary = db.class_def(unit.class_id)
	var wdef: Dictionary = db.weapon(unit.weapon_id)
	vb.add_child(_row("名前", cdef.get("name", unit.id)))
	vb.add_child(_row("兵種", cls.get("name", unit.class_id)))
	vb.add_child(_row("武器", wdef.get("name", unit.weapon_id)))
	vb.add_child(_row("個人スキル", "（スライス未設定）"))
	vb.add_child(_row("Lv", str(unit.level)))
	vb.add_child(_row("HP", "%d / %d" % [unit.hp, unit.max_hp()]))
	for st in ["str", "mag", "skl", "spd", "lck", "def", "res"]:
		vb.add_child(_row(st.to_upper(), str(unit.stats.get(st, 0))))
	var sup_lbl := Label.new()
	sup_lbl.text = "支援一覧（レンとのランク）"
	vb.add_child(sup_lbl)
	var partners := ["severina", "dirk", "goran", "killian", "mireille"]
	for pid in partners:
		if pid == unit.id:
			continue
		var rk := GameFlow.support.rank(unit.id, pid, false)
		var pts := GameFlow.support.get_points(unit.id, pid)
		var nm := PortraitDB.display_name(db, pid)
		vb.add_child(_row(nm, "%s (%dpt)" % [rk if rk else "-", pts]))
	var close := Button.new()
	close.text = "閉じる"
	close.pressed.connect(queue_free)
	vb.add_child(close)

func _row(k: String, v: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var lk := Label.new()
	lk.text = k + ": "
	lk.custom_minimum_size.x = 100
	var lv := Label.new()
	lv.text = v
	h.add_child(lk)
	h.add_child(lv)
	return h