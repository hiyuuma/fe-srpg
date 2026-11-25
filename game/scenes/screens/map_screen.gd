extends Control
## U02–U04, U07: tactical map + battle flow UI.

const MapLoader = preload("res://src/ui/map_loader.gd")
const MapRules = preload("res://src/core/map_rules.gd")
const CombatResolve = preload("res://src/ui/combat_resolve.gd")
const Combat = preload("res://src/core/combat.gd")
const EnemyAI = preload("res://src/core/enemy_ai.gd")
const SaveSystem = preload("res://src/core/save_system.gd")
const DialoguePlayer = preload("res://src/core/dialogue.gd")
const PortraitDB = preload("res://src/ui/portrait_db.gd")
const BattleScene = preload("res://scenes/screens/battle_scene.gd")
const Growth = preload("res://src/core/growth.gd")
const UiMotion = preload("res://src/ui/ui_motion.gd")

enum ActionMode { SELECT, MOVE, ATTACK, FORECAST }

var map_data: Dictionary
var grid: MapGrid
var units: Array = []
var cbt: Combat
var ai: EnemyAI
var rng := RandomNumberGenerator.new()
var turn_side: String = "player"
var selected: Unit
var mode: ActionMode = ActionMode.SELECT
var move_cost_map: Dictionary = {}
var path_preview: Array = []
var forecast_data: Dictionary = {}
var attack_target: Unit

var board: Control
var hud: Label
var forecast_panel: PanelContainer
var result_panel: PanelContainer
var persuade_panel: PanelContainer
var talk_win: Window
var talk_player: DialoguePlayer
var talk_on_close: Callable
var turn_count: int = 0
var battle_over: bool = false
var relics: Array = []              # B03 aftermath relic markers {pos,name}
var pending_fall: Array = []        # B03 queued chN_fall_* dialogue ids
var pending_victory: bool = false   # deferred until fall dialogue closed
var growth: Growth                  # F04 EXP awards (own RNG, combat RNG untouched)
var battle_animating: bool = false  # input lock while the battle scene plays
var move_animating: bool = false    # input lock while a unit slides along its path
var danger_visible: bool = false
var _phase_banner_root: Control
var _danger_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rng.randomize()
	var resume: Dictionary = GameFlow.map_resume_state
	var loaded := MapLoader.load_map(GameFlow.db, GameFlow.map_path(GameFlow.current_map_id))
	map_data = loaded["meta"]
	grid = loaded["grid"]
	if resume.is_empty():
		units = MapLoader.spawn_units(GameFlow.db, map_data)
		_apply_roster()
		_spawn_recruited()
	else:
		GameFlow.map_resume_state = {}
		units = SaveSystem.units_from_state(resume)
		turn_count = int(resume.get("turn", 0))
		turn_side = String(resume.get("turn_side", "player"))
		GameFlow.support.from_dict(resume.get("supports", {}))
	_apply_init_supports()
	cbt = Combat.new(GameFlow.db)
	ai = EnemyAI.new(GameFlow.db)
	growth = Growth.new(GameFlow.db, randi())
	danger_visible = GameSettings.danger_zone_default
	_build_ui()
	AudioManager.play_bgm(AudioManager.bgm_for_map_phase(false, map_data))
	if resume.is_empty():
		_begin_player_turn()
	else:
		_restore_mid_map_turn()

## Keep levels/exp/stats gained in earlier chapters (roster survives via GameFlow).
func _apply_roster() -> void:
	for u in units:
		if u.faction != "player" or not GameFlow.roster.has(u.id):
			continue
		var r: Unit = GameFlow.roster[u.id]
		u.stats = r.stats.duplicate()
		u.hp = mini(u.stats.get("hp", 1), maxi(r.hp, 1))
		u.level = r.level
		u.exp = r.exp
		u.class_id = r.class_id
		u.weapon_id = r.weapon_id
		u.flyer = r.flyer

## B02/B04: classmates saved by persuasion join the roster; maps list
## them under "deploy_if_roster" so they sortie only if recruited.
func _spawn_recruited() -> void:
	for sp in map_data.get("deploy_if_roster", []):
		var id := String(sp["id"])
		if not GameFlow.roster.has(id):
			continue
		var taken := false
		for u in units:
			if u.id == id:
				taken = true
		if taken:
			continue
		var u: Unit = MapLoader._spawn_one(GameFlow.db, sp, "player")
		units.append(u)
		# recruit carries the roster stats, not the spawn defaults
		var r: Unit = GameFlow.roster[id]
		u.stats = r.stats.duplicate()
		u.hp = u.stats.get("hp", 1)
		u.level = r.level
		u.exp = r.exp
		u.class_id = r.class_id
		u.weapon_id = r.weapon_id
		u.flyer = r.flyer

## Slice hook (S04): ch8 seeds the persuade-pair support at B equivalent.
func _apply_init_supports() -> void:
	for k in map_data.get("init_supports", {}):
		GameFlow.support.points[k] = int(map_data["init_supports"][k])

func _build_ui() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 48
	add_child(top)
	hud = Label.new()
	hud.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hud)
	_add_top_btn(top, "ステータス (U)", _open_status)
	_add_top_btn(top, "巻き戻し", _rewind)
	_danger_btn = _add_top_btn(top, "危険範囲", _toggle_danger)
	_danger_btn.toggle_mode = true
	_danger_btn.button_pressed = danger_visible
	_add_top_btn(top, "セーブ", _open_save)
	_add_top_btn(top, "ロード", _open_load)
	_add_top_btn(top, "設定", func():
		add_child(preload("res://scenes/screens/settings_panel.gd").new()))
	board = preload("res://scenes/screens/map_board.gd").new()
	board.grid = grid
	board.db = GameFlow.db
	board.units = units
	board.cursor = Vector2i(3, 6)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.offset_top = 48
	board.tile_clicked.connect(_on_tile)
	board.tile_hovered.connect(_on_hover)
	board.cancel_requested.connect(_cancel_step)
	board.cursor_moved.connect(func(_c): AudioManager.play_se("cursor"))
	add_child(board)
	forecast_panel = _make_side_panel()
	forecast_panel.visible = false
	add_child(forecast_panel)
	result_panel = _make_result_panel()
	result_panel.visible = false
	add_child(result_panel)
	persuade_panel = _make_persuade_panel()
	persuade_panel.visible = false
	add_child(persuade_panel)
	_update_hud()

func _add_top_btn(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 44   # minimum touch tap target
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _make_side_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	p.offset_left = -340
	p.offset_top = -240
	p.offset_right = -16
	p.offset_bottom = 240
	var inner_style := StyleBoxFlat.new()
	inner_style.bg_color = Color(0.05, 0.06, 0.1, 0.94)
	inner_style.border_color = Color(0.45, 0.55, 0.72, 0.65)
	inner_style.set_border_width_all(2)
	inner_style.set_corner_radius_all(6)
	inner_style.content_margin_left = 14
	inner_style.content_margin_right = 14
	inner_style.content_margin_top = 12
	inner_style.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", inner_style)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)
	var head := Label.new()
	head.text = "戦闘予測"
	head.add_theme_font_size_override("font_size", 22)
	vb.add_child(head)
	vb.set_meta("body", Label.new())
	vb.get_meta("body").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(vb.get_meta("body"))
	var att_row := _forecast_hp_row("攻撃側")
	vb.add_child(att_row)
	vb.set_meta("att_bar", att_row.get_meta("bar"))
	var def_row := _forecast_hp_row("防御側")
	vb.add_child(def_row)
	vb.set_meta("def_bar", def_row.get_meta("bar"))
	var ok := Button.new()
	ok.text = "攻撃実行"
	ok.custom_minimum_size.y = 44
	ok.pressed.connect(_confirm_attack)
	vb.add_child(ok)
	var cancel := Button.new()
	cancel.text = "やめる"
	cancel.custom_minimum_size.y = 44
	cancel.pressed.connect(_cancel_attack)
	vb.add_child(cancel)
	return p

func _forecast_hp_row(caption: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	var cap := Label.new()
	cap.text = caption
	cap.add_theme_font_size_override("font_size", 14)
	cap.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))
	v.add_child(cap)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 16)
	bar.max_value = 100
	bar.show_percentage = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.12)
	sb.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", sb)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.3, 0.82, 0.45)
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	v.add_child(bar)
	v.set_meta("bar", bar)
	return v

func _make_result_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.offset_left = -200
	p.offset_top = -80
	p.offset_right = 200
	p.offset_bottom = 80
	var vb := VBoxContainer.new()
	p.add_child(vb)
	vb.set_meta("body", Label.new())
	vb.add_child(vb.get_meta("body"))
	var ok := Button.new()
	ok.text = "OK"
	ok.custom_minimum_size.y = 44
	ok.pressed.connect(func(): result_panel.visible = false)
	vb.add_child(ok)
	return p

func _input_locked() -> bool:
	return battle_animating or move_animating

func _begin_player_turn() -> void:
	turn_side = "player"
	turn_count += 1
	_show_phase_banner("自軍フェイズ", Color(0.35, 0.55, 0.95))
	for u in units:
		if u.faction == "player" and u.is_alive():
			u.acted = false
	_spawn_reinforcements()
	map_data["_turn"] = turn_count
	_apply_events()
	GameFlow.store_turn_snapshot(units, {"turn_side": turn_side, "turn": turn_count})
	mode = ActionMode.SELECT
	selected = null
	move_cost_map = {}
	path_preview = []
	_refresh_board()
	_update_hud()

func _spawn_reinforcements() -> void:
	for wave in map_data.get("reinforcements", []):
		if int(wave.get("turn", -1)) != turn_count:
			continue
		for sp in wave.get("spawns", []):
			var u: Unit = MapLoader._spawn_one(GameFlow.db, sp, "enemy")
			u.is_boss = sp.get("boss", false)
			units.append(u)
		hud.text = "敵増援出現！"

## A03: scripted map events (truth reveal etc.) — spawns / flags / victory swap.
func _apply_events() -> void:
	var fx: Dictionary = MapRules.apply_events(
		map_data, units, {"turn": turn_count, "flags": GameFlow.flags})
	for sp in fx["spawns"]:
		var u: Unit = MapLoader._spawn_one(GameFlow.db, sp, "enemy")
		u.is_boss = sp.get("boss", false)
		units.append(u)
	for f in fx["flags"]:
		GameFlow.flags[f] = true
	if not fx["spawns"].is_empty() or fx["victory_changed"]:
		hud.text = "状況変化 — 新たな敵影と勝利条件更新"

func _update_hud() -> void:
	hud.text = "%s | フェーズ: %s | 巻き戻し残: %d" % [
		map_data.get("title", "マップ"),
		"味方" if turn_side == "player" else "敵",
		GameFlow.rewinds_left,
	]

func _refresh_board() -> void:
	board.units = units
	board.move_range = move_cost_map
	board.path_cells = path_preview
	board.selected_pos = selected.pos if selected else Vector2i(-1, -1)
	board.input_locked = _input_locked()
	board.danger_cells = _danger_zone_cells() if danger_visible else {}
	board.queue_redraw()

func _toggle_danger() -> void:
	danger_visible = not danger_visible
	_danger_btn.button_pressed = danger_visible
	_refresh_board()

func _danger_zone_cells() -> Dictionary:
	var cells := {}
	for u in units:
		if u.faction != "enemy" or not u.is_alive():
			continue
		var w: Dictionary = GameFlow.db.weapon(u.weapon_id)
		if int(w.get("might", 0)) <= 0:
			continue
		var rmin: int = int(w.get("rng_min", 1))
		var rmax: int = int(w.get("rng_max", 1))
		for y in grid.height:
			for x in grid.width:
				var d: int = absi(u.pos.x - x) + absi(u.pos.y - y)
				if d >= rmin and d <= rmax:
					cells[Vector2i(x, y)] = true
	return cells

func _show_phase_banner(label: String, accent: Color) -> void:
	if _phase_banner_root == null or not is_instance_valid(_phase_banner_root):
		_phase_banner_root = Control.new()
		_phase_banner_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_phase_banner_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_phase_banner_root)
	var band := PanelContainer.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r, accent.g, accent.b, 0.88)
	style.border_color = Color(1, 1, 1, 0.35)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	band.add_theme_stylebox_override("panel", style)
	var lbl := Label.new()
	lbl.text = label
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	margin.add_child(lbl)
	band.add_child(margin)
	_phase_banner_root.add_child(band)
	band.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	band.offset_top = 120
	band.offset_left = -220
	band.offset_right = 220
	band.offset_bottom = 188
	band.modulate.a = 0.0
	band.scale = Vector2(0.92, 1.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(band, "modulate:a", 1.0, 0.18)
	tw.tween_property(band, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.set_parallel(false)
	tw.tween_interval(0.55)
	tw.tween_property(band, "modulate:a", 0.0, 0.22)
	tw.tween_callback(band.queue_free)

func _on_tile(cell: Vector2i) -> void:
	if _input_locked():
		return
	board.cursor = cell
	if turn_side != "player":
		return
	match mode:
		ActionMode.SELECT:
			var u := _unit_at(cell)
			if u and u.faction == "player" and not u.acted:
				_select_unit(u)
		ActionMode.MOVE:
			if move_cost_map.has(cell) and selected:
				path_preview = grid.find_path(selected.pos, cell, move_cost_map, selected.flyer, _enemy_block())
				if not path_preview.is_empty():
					_execute_move(path_preview)
		ActionMode.ATTACK:
			var tgt := _unit_at(cell)
			if tgt == selected:
				_wait_unit()
			elif tgt and tgt.faction == "enemy" and selected and cbt.in_range(selected, tgt):
				attack_target = tgt
				if _can_talk_to(tgt):
					_show_persuade_choice(tgt)
				else:
					_show_forecast(selected, tgt)
		ActionMode.FORECAST:
			pass
	_refresh_board()

## Mouse hover: highlight the tile, preview a unit's move range in SELECT,
## and live-preview the path in MOVE mode.
func _on_hover(cell: Vector2i) -> void:
	if turn_side != "player":
		return
	match mode:
		ActionMode.SELECT:
			var u := _unit_at(cell)
			if u and u.faction == "player" and not u.acted:
				if not _hover_preview_for(u):
					board.hover_range = grid.reachable_range(u.pos, u.mov(GameFlow.db), u.flyer, _enemy_block())
					_hover_src = u
					board.queue_redraw()
			elif board.hover_range or _hover_src:
				_clear_hover_preview()
		ActionMode.MOVE:
			if selected and move_cost_map.has(cell):
				var p: Array = grid.find_path(selected.pos, cell, move_cost_map, selected.flyer, _enemy_block())
				if p != path_preview:
					path_preview = p
					_refresh_board()
		_:
			if board.hover_range or _hover_src:
				_clear_hover_preview()

var _hover_src: Unit = null

func _hover_preview_for(u: Unit) -> bool:
	return _hover_src == u and not board.hover_range.is_empty()

func _clear_hover_preview() -> void:
	_hover_src = null
	board.hover_range = {}
	board.queue_redraw()

## Unit waits in place (post-move confirm when no attack is wanted).
func _wait_unit() -> void:
	if selected == null:
		return
	selected.acted = true
	mode = ActionMode.SELECT
	selected = null
	attack_target = null
	_refresh_board()
	if _all_player_acted():
		_enemy_phase()

func _select_unit(u: Unit) -> void:
	selected = u
	mode = ActionMode.MOVE
	_clear_hover_preview()
	move_cost_map = grid.reachable_range(u.pos, u.mov(GameFlow.db), u.flyer, _enemy_block())
	path_preview = []
	_refresh_board()

func _enemy_block() -> Dictionary:
	var b := {}
	for o in units:
		if not o.is_alive():
			continue
		if o.faction == "enemy":
			b[o.pos] = true
	return b

func _unit_at(p: Vector2i) -> Unit:
	for u in units:
		if u.is_alive() and u.pos == p:
			return u
	return null

func _path_lerp(path: Array, t: float) -> Vector2:
	if path.is_empty():
		return Vector2.ZERO
	if path.size() == 1:
		return Vector2(path[0])
	var segs: int = path.size() - 1
	var f: float = t * float(segs)
	var i: int = int(floor(f))
	if i >= segs:
		return Vector2(path[-1])
	var local: float = f - float(i)
	return Vector2(path[i]).lerp(Vector2(path[i + 1]), local)

func _move_anim_duration(path: Array) -> float:
	var segs: int = maxi(path.size() - 1, 0)
	if segs <= 1:
		return 0.14
	return 1.0

func _run_move_anim(u: Unit, path: Array, on_done: Callable) -> void:
	if path.is_empty() or u == null:
		on_done.call()
		return
	move_animating = true
	board.input_locked = true
	board.set_unit_anim(u.id, Vector2(path[0]))
	var duration := _move_anim_duration(path)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		board.set_unit_anim(u.id, _path_lerp(path, t))
		board.queue_redraw()
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_LINEAR)
	await tw.finished
	u.pos = path[-1]
	board.clear_unit_anim(u.id)
	move_animating = false
	board.input_locked = _input_locked()
	on_done.call()

func _execute_move(path: Array) -> void:
	if path.is_empty() or selected == null:
		return
	path_preview = path
	_refresh_board()
	var u: Unit = selected
	_run_move_anim(u, path, _finish_move_after_path)

func _finish_move_after_path() -> void:
	mode = ActionMode.ATTACK
	move_cost_map = {}
	path_preview = []
	_refresh_board()

func _show_forecast(att: Unit, def: Unit) -> void:
	mode = ActionMode.FORECAST
	forecast_data = cbt.forecast(att, def, grid)
	forecast_panel.visible = true
	AudioManager.play_se("decide")
	var vb: VBoxContainer = forecast_panel.get_child(0)
	var body: Label = vb.get_meta("body")
	var fa: Dictionary = forecast_data["attacker"]
	var att_nm := PortraitDB.display_name(GameFlow.db, att.id)
	var def_nm := PortraitDB.display_name(GameFlow.db, def.id)
	var lines := "%s → %s\n与ダメ: %d  命中: %d%%  必殺: %d%%" % [att_nm, def_nm, fa["dmg"], fa["hit"], fa["crit"]]
	if fa["attacks"] > 1:
		lines += "\n追撃あり"
	if forecast_data.get("defender"):
		var fd: Dictionary = forecast_data["defender"]
		lines += "\n反撃 与ダメ: %d  命中: %d%%" % [fd["dmg"], fd["hit"]]
	else:
		lines += "\n反撃なし"
	body.text = lines
	var att_bar: ProgressBar = vb.get_meta("att_bar")
	var def_bar: ProgressBar = vb.get_meta("def_bar")
	_set_forecast_hp_bar(att_bar, att, fa["dmg"])
	var def_dmg := 0
	if forecast_data.get("defender"):
		def_dmg = forecast_data["defender"]["dmg"]
	_set_forecast_hp_bar(def_bar, def, def_dmg)

func _set_forecast_hp_bar(bar: ProgressBar, u: Unit, pending: int) -> void:
	var mx := maxi(u.max_hp(), 1)
	var after := clampi(u.hp - pending, 0, mx)
	bar.max_value = mx
	bar.value = after

func _confirm_attack() -> void:
	if selected == null or attack_target == null:
		return
	AudioManager.play_se("decide")
	forecast_panel.visible = false
	var att := selected
	var def := attack_target
	att.acted = true
	mode = ActionMode.SELECT
	selected = null
	attack_target = null
	var out: Dictionary = await _run_combat(att, def)
	_check_deaths()
	if not GameSettings.battle_animation:
		var body: Label = result_panel.get_child(0).get_meta("body")
		body.text = "戦闘結果\nHP %d→%d / %d→%d%s" % [
			out["before_hp"]["att"], att.hp, out["before_hp"]["def"], def.hp,
			_exp_summary(out["exp_plan"])]
		result_panel.visible = true
	_refresh_board()
	if _check_victory():
		return
	if _all_player_acted():
		_enemy_phase()

## Resolve one engagement and present it: battle scene when the
## `battle_animation` setting is on, otherwise the classic instant result.
## Combat maths/RNG order are untouched — the scene only replays the log.
func _run_combat(att: Unit, def: Unit) -> Dictionary:
	var before_hp := {"att": att.hp, "def": def.hp}
	var res: Dictionary = CombatResolve.resolve_round(cbt, att, def, grid, rng)
	var exp_plan := _award_combat_exp(att, def)
	if GameSettings.battle_animation:
		battle_animating = true
		await BattleScene.play(self, GameFlow.db, att, def,
			grid.terrain_at(def.pos), res, before_hp, exp_plan)
		battle_animating = false
	else:
		AudioManager.play_se("hit")
	return {"res": res, "before_hp": before_hp, "exp_plan": exp_plan}

## F04 EXP for surviving player-side participants (kill bonus included).
## Returned as an animation plan so the battle scene can show gauges.
func _award_combat_exp(att: Unit, def: Unit) -> Array:
	var plan := []
	for pair in [{"u": att, "foe": def}, {"u": def, "foe": att}]:
		var u: Unit = pair["u"]
		var foe: Unit = pair["foe"]
		if u.faction != "player" or not u.is_alive():
			continue
		var gained := growth.exp_for_combat(u.level, foe.level, not foe.is_alive())
		var before := u.exp
		var ups := growth.gain_exp(u, u.id, gained)
		plan.append({"unit": u, "before": before, "gained": gained, "ups": ups})
	return plan

func _exp_summary(plan: Array) -> String:
	var lines := ""
	for p in plan:
		var u: Unit = p["unit"]
		lines += "\n%s EXP +%d" % [PortraitDB.display_name(GameFlow.db, u.id), int(p["gained"])]
		for up in p["ups"]:
			if up is Dictionary and not up.is_empty():
				lines += " LvUP!"
	return lines

## ----- S04: persuade / boss-talk demo -----

func _persuade_block() -> Dictionary:
	return map_data.get("persuade", {})

## "会話" command available when a listed talker stands next to the target.
func _can_talk_to(tgt: Unit) -> bool:
	var p := _persuade_block()
	if p.is_empty() or tgt.id != String(p.get("target", "")):
		return false
	if not (selected and selected.id in p.get("talkers", [])):
		return false
	var d: int = absi(selected.pos.x - tgt.pos.x) + absi(selected.pos.y - tgt.pos.y)
	return d == 1

func _make_persuade_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	p.offset_left = -320
	p.offset_top = -120
	p.offset_right = -16
	p.offset_bottom = 120
	var vb := VBoxContainer.new()
	p.add_child(vb)
	vb.set_meta("body", Label.new())
	vb.add_child(vb.get_meta("body"))
	var talk := Button.new()
	talk.text = "会話"
	talk.custom_minimum_size.y = 44
	talk.pressed.connect(_do_boss_talk)
	vb.add_child(talk)
	var atk := Button.new()
	atk.text = "攻撃"
	atk.custom_minimum_size.y = 44
	atk.pressed.connect(func():
		persuade_panel.visible = false
		_show_forecast(selected, attack_target))
	vb.add_child(atk)
	var cancel := Button.new()
	cancel.text = "やめる"
	cancel.custom_minimum_size.y = 44
	cancel.pressed.connect(func():
		persuade_panel.visible = false
		mode = ActionMode.ATTACK)
	vb.add_child(cancel)
	return p

func _show_persuade_choice(tgt: Unit) -> void:
	mode = ActionMode.FORECAST
	var body: Label = persuade_panel.get_child(0).get_meta("body")
	body.text = "%s に隣接した。どうする？" % tgt.id
	persuade_panel.visible = true

func _do_boss_talk() -> void:
	persuade_panel.visible = false
	var dlg_id: String = _persuade_block().get("dialogue", "")
	_show_talk_window(dlg_id, _resolve_persuade)

## Simple in-map dialogue window (DialoguePlayer + advance button).
func _show_talk_window(dlg_id: String, on_close: Callable) -> void:
	talk_on_close = on_close
	talk_win = Window.new()
	talk_win.title = "会話"
	talk_win.size = Vector2i(720, 300)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	talk_win.add_child(vb)
	var lbl := RichTextLabel.new()
	lbl.fit_content = true
	lbl.scroll_active = false
	lbl.custom_minimum_size = Vector2(0, 200)
	vb.add_child(lbl)
	var nxt := Button.new()
	nxt.text = "次へ"
	vb.add_child(nxt)
	talk_win.set_meta("lbl", lbl)
	talk_win.close_requested.connect(_close_talk_window)
	var path := GameFlow.dialogue_path(dlg_id)
	talk_player = DialoguePlayer.new()
	if FileAccess.file_exists(path):
		talk_player = DialoguePlayer.load_file(path)
	else:
		talk_player.load_string('{"id":"x","scenes":[{"speaker":"narrator","text":"（%s：会話データ未着）"}]}' % dlg_id)
	nxt.pressed.connect(_advance_talk)
	add_child(talk_win)
	_advance_talk()

func _advance_talk() -> void:
	var s: Dictionary = talk_player.next()
	if s.is_empty():
		_close_talk_window()
		return
	var lbl: RichTextLabel = talk_win.get_meta("lbl")
	var n := PortraitDB.display_name(GameFlow.db, s.get("speaker", ""))
	lbl.text += (n if n else "") + ": " + s.get("text", "") + "\n\n"

func _close_talk_window() -> void:
	if talk_win and is_instance_valid(talk_win):
		talk_win.queue_free()
	talk_win = null
	if talk_on_close.is_valid():
		talk_on_close.call()
	talk_on_close = Callable()

## After the boss talk: evaluate the F05 persuade conditions.
func _resolve_persuade() -> void:
	var p := _persuade_block()
	var alive := {}
	for u in units:
		if u.faction == "player":
			alive[u.id] = u.is_alive()
	var ctx := {
		"war_phase": bool(map_data.get("war", false)),
		"flags": GameFlow.flags,
		"alive": alive,
	}
	var ok := GameFlow.support.can_persuade(p.get("cond", {}), ctx)
	var target_id := String(p["target"])
	if ok and MapRules.apply_persuade(map_data, units, target_id):
		selected.acted = true
		# B03: rescue branch — flag the save and optionally recruit the unit
		GameFlow.flags["saved_" + target_id] = true
		if p.get("join", false):
			_recruit_target(target_id)
		hud.text = "説得成功！ %s が撤退した。残敵を掃討せよ！" % target_id
	else:
		hud.text = "説得は届かなかった……"
	mode = ActionMode.SELECT
	selected = null
	attack_target = null
	_refresh_board()
	if _check_victory():
		return
	if _all_player_acted():
		_enemy_phase()

## Persuaded commander joins the persistent roster as a player unit.
func _recruit_target(target_id: String) -> void:
	for u in units:
		if u.id != target_id:
			continue
		var r := Unit.new()
		r.id = u.id
		r.faction = "player"
		r.class_id = u.class_id
		r.weapon_id = u.weapon_id
		r.stats = u.stats.duplicate()
		r.hp = r.stats.get("hp", 1)
		r.level = u.level
		r.exp = u.exp
		r.alive = true
		r.flyer = u.flyer
		GameFlow.roster[r.id] = r
		return

func _cancel_attack() -> void:
	AudioManager.play_se("cancel")
	forecast_panel.visible = false
	mode = ActionMode.ATTACK
	attack_target = null

func _all_player_acted() -> bool:
	for u in units:
		if u.faction == "player" and u.is_alive() and not u.acted:
			return false
	return true

func _enemy_phase() -> void:
	turn_side = "enemy"
	_update_hud()
	_show_phase_banner("敵軍フェイズ", Color(0.9, 0.35, 0.3))
	if danger_visible:
		_refresh_board()
	await get_tree().create_timer(0.35).timeout
	for u in units:
		if u.faction != "enemy" or not u.is_alive():
			continue
		var act: Dictionary = ai.decide(u, grid, units)
		if act["action"] == "move" and act["dest"] != u.pos:
			var blocked := {}
			for o in units:
				if o.is_alive():
					blocked[o.pos] = true
			var reach: Dictionary = grid.reachable_range(u.pos, u.mov(GameFlow.db), u.flyer, blocked)
			var path: Array = grid.find_path(u.pos, act["dest"], reach, u.flyer, blocked)
			if path.is_empty():
				u.pos = act["dest"]
				board.queue_redraw()
			else:
				await _run_move_anim(u, path, Callable())
		elif act["action"] == "attack" and act["target"]:
			await _run_combat(u, act["target"])
			board.queue_redraw()
			_check_deaths()
			if _check_victory():
				return
			await get_tree().create_timer(0.2).timeout
	_begin_player_turn()

func _check_deaths() -> void:
	for u in units:
		if u.hp <= 0:
			if u.is_alive():
				AudioManager.play_se("defeat")
			u.alive = false
			u.hp = 0
		if not u.is_alive() and u.flag_on_death != "":
			GameFlow.flags[u.flag_on_death] = true
		if not u.is_alive() and u.faction == "player":
			var sig := GameFlow.handle_unit_death(u)
			if sig == "lost":
				hud.text = "ロスト（クラシック）— タイトルで再開してください"
			elif sig == "retreat":
				hud.text = "撤退（カジュアル）"
	_apply_aftermath()

## B03: data-driven aftermath — relic on the death tile, squad morale
## break (retreat diff), fell_<id> flag into the save, fall dialogue queue.
func _apply_aftermath() -> void:
	var fx: Dictionary = MapRules.apply_aftermath(map_data, units, GameFlow.flags)
	for r in fx["relics"]:
		relics.append(r)
		board.relics = relics
		board.queue_redraw()
	for d in fx["fall_dialogues"]:
		pending_fall.append(d)
	if int(fx["retreated"]) > 0:
		hud.text = "敵将を討った！ 残兵は戦意を失い撤退を始めた"

func _check_victory() -> bool:
	if battle_over:
		return true
	match MapRules.evaluate(map_data, units):
		"victory":
			battle_over = true
			hud.text = "クリア！ 拠点へ"
			GameFlow.store_turn_snapshot(units)
			# B03: play queued fall dialogues before leaving the map
			if not pending_fall.is_empty():
				pending_victory = true
				_show_talk_window(String(pending_fall[0]), _on_fall_dialogue_closed)
			else:
				get_tree().create_timer(0.8).timeout.connect(func(): GameFlow.on_map_victory(units))
			return true
		"defeat":
			battle_over = true
			hud.text = "敗北……"
			var body: Label = result_panel.get_child(0).get_meta("body")
			body.text = "敗北。タイトルへ戻ります。"
			result_panel.visible = true
			get_tree().create_timer(1.5).timeout.connect(func(): GameFlow._change(GameFlow.Phase.TITLE))
			return true
	return false

## Chain remaining fall dialogues, then release the deferred victory.
func _on_fall_dialogue_closed() -> void:
	if not pending_fall.is_empty():
		pending_fall.pop_front()
	if not pending_fall.is_empty():
		_show_talk_window(String(pending_fall[0]), _on_fall_dialogue_closed)
		return
	if pending_victory:
		pending_victory = false
		get_tree().create_timer(0.8).timeout.connect(func(): GameFlow.on_map_victory(units))

func _open_status() -> void:
	var u := selected if selected else _first_player_alive()
	if u:
		var panel := preload("res://scenes/screens/status_panel.gd").new(u)
		add_child(panel)
		panel.popup_centered()

func _first_player_alive() -> Unit:
	for u in units:
		if u.faction == "player" and u.is_alive():
			return u
	return null

func _restore_mid_map_turn() -> void:
	map_data["_turn"] = turn_count
	mode = ActionMode.SELECT
	selected = null
	move_cost_map = {}
	path_preview = []
	_refresh_board()
	_update_hud()

func _map_save_extra() -> Dictionary:
	return {"units": units, "turn": turn_count, "turn_side": turn_side}

func _open_save() -> void:
	if _input_locked():
		return
	var dlg := preload("res://scenes/screens/save_load_panel.gd").new()
	dlg.is_save = true
	dlg.map_extra = _map_save_extra()
	add_child(dlg)

func _open_load() -> void:
	if _input_locked():
		return
	var dlg := preload("res://scenes/screens/save_load_panel.gd").new()
	dlg.is_save = false
	dlg.slot_picked.connect(func(i: int):
		if not GameFlow.load_from_slot(i):
			hud.text = "ロードできません")
	add_child(dlg)

func _rewind() -> void:
	var snap: Dictionary = GameFlow.rewind_turn()
	if snap.is_empty():
		hud.text = "巻き戻せません"
		return
	units = SaveSystem.units_from_state(snap)
	GameFlow.support.from_dict(snap.get("supports", {}))
	_begin_player_turn()

## Right-click / Esc: step one level back — close an open panel, or
## drop the current selection. Mirrors the keyboard cancel behaviour.
func _cancel_step() -> void:
	if _input_locked():
		return
	if persuade_panel.visible:
		persuade_panel.visible = false
		mode = ActionMode.ATTACK
		return
	if forecast_panel.visible:
		forecast_panel.visible = false
		mode = ActionMode.ATTACK
		attack_target = null
		return
	mode = ActionMode.SELECT
	selected = null
	attack_target = null
	move_cost_map = {}
	path_preview = []
	forecast_panel.visible = false
	_refresh_board()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_U:
		_open_status()
	if event is InputEventKey and event.pressed and event.keycode == KEY_G:
		_toggle_danger()
	if _input_locked():
		return
	if event.is_action_pressed("ui_accept"):
		_on_tile(board.cursor)
	if event.is_action_pressed("ui_cancel"):
		_cancel_step()