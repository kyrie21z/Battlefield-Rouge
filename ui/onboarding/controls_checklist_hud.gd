class_name ControlsChecklistHUD
extends PanelContainer
## Lightweight top-right Ultra-1 Crystal "check-off & fade" controls checklist.
## Shows in StasisHub after arming and in Room 1 until every tracked action is
## completed or the player dismisses it with [H]. Never blocks input or crosshair.

const PANEL_WIDTH := 336.0
const DONE_ALPHA := 0.36
const COMPLETE_HOLD_SEC := 1.4

var reduced_motion := false
var chrome_allowed := true
var active_context := false

var _player: Player
var _stage: RealmStage
var _inspector: BuildInspector
var _moved_seen := false
var _jumped_seen := false
var _finish_timer := 0.0
var _finishing := false
var _was_inspector_open := false

var _progress_label: Label
var _status_label: Label
var _rows: Dictionary = {}


func _ready() -> void:
	name = "ControlsChecklistHUD"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_right = -24.0
	offset_left = -24.0 - PANEL_WIDTH
	offset_top = 22.0
	offset_bottom = 22.0
	custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	CrystalStyle.apply_theme(self)
	CrystalStyle.attach_crystal_slab(self, {
		"cuts": Vector4(10.0, 4.0, 10.0, 4.0),
		"bevel_width": 4.2,
		"shadow_pad": 12.0,
		"accent": CrystalStyle.MUTED_BRONZE,
		"use_card_depth": true,
		"accent_inlay_width": 2.5,
		"inner_groove_alpha": 0.28,
		"pad_left": 14.0,
		"pad_right": 14.0,
		"pad_top": 11.0,
		"pad_bottom": 10.0,
	})
	_build_rows()
	refresh_key_hints()
	_sync_all_rows(false)
	visible = false


func setup(player: Player, stage: RealmStage = null, inspector: BuildInspector = null) -> void:
	_disconnect_signals()
	_player = player
	_stage = stage
	_inspector = inspector
	_moved_seen = false
	_jumped_seen = false
	_was_inspector_open = false

	if is_instance_valid(_player):
		if is_instance_valid(_player.dash) and not _player.dash.dashing.is_connected(_on_dash):
			_player.dash.dashing.connect(_on_dash)
		if is_instance_valid(_player.melee) and not _player.melee.swing_started.is_connected(_on_melee):
			_player.melee.swing_started.connect(_on_melee)
		if is_instance_valid(_player.weapon):
			if not _player.weapon.fired.is_connected(_on_fire_or_reload):
				_player.weapon.fired.connect(_on_fire_or_reload)
			if not _player.weapon.reload_started.is_connected(_on_reload_started):
				_player.weapon.reload_started.connect(_on_reload_started)
		if is_instance_valid(_player.boons) and _player.boons.has_signal("pulse_casted"):
			if not _player.boons.pulse_casted.is_connected(_on_pulse_casted):
				_player.boons.pulse_casted.connect(_on_pulse_casted)
		if is_instance_valid(_player.shield) and not _player.shield.activated.is_connected(_on_skill_activated):
			_player.shield.activated.connect(_on_skill_activated)
		if is_instance_valid(_player.fragments) and not _player.fragments.activated.is_connected(_on_fragment_activated):
			_player.fragments.activated.connect(_on_fragment_activated)

	if is_instance_valid(_stage):
		if not _stage.reward_selected.is_connected(_on_stage_reward_selected):
			_stage.reward_selected.connect(_on_stage_reward_selected)
		if not _stage.room_reward_granted.is_connected(_on_stage_room_reward):
			_stage.room_reward_granted.connect(_on_stage_room_reward)

	if is_instance_valid(_inspector):
		if not _inspector.visibility_changed.is_connected(_on_inspector_visibility_changed):
			_inspector.visibility_changed.connect(_on_inspector_visibility_changed)

	refresh_key_hints()
	_sync_all_rows(false)
	sync_visibility()


func set_context_active(enabled: bool) -> void:
	active_context = enabled
	sync_visibility()


func set_chrome_allowed(allowed: bool) -> void:
	chrome_allowed = allowed
	sync_visibility()


func sync_visibility() -> void:
	var paused := get_tree() != null and get_tree().paused
	if paused or not chrome_allowed or not active_context:
		visible = false
		return
	if not OnboardingSession.tutorial_enabled or OnboardingSession.is_dismissed():
		_finishing = false
		visible = false
		return
	if _finishing:
		visible = true
		return
	visible = OnboardingSession.is_checklist_active()


func mark_action_done(action_id: String) -> bool:
	if not OnboardingSession.tutorial_enabled or OnboardingSession.is_dismissed():
		return false
	var changed := OnboardingSession.mark_action(action_id)
	if not changed:
		return false
	_apply_row_state(action_id, true, true)
	_update_header_progress()
	if OnboardingSession.is_all_done() and not _finishing:
		_begin_completion_fade()
	return true


func dismiss() -> void:
	OnboardingSession.dismiss_checklist()
	_finishing = false
	visible = false


func refresh_key_hints() -> void:
	for item in OnboardingCatalog.CHECKLIST_ITEMS:
		var id := str(item["id"])
		if not _rows.has(id):
			continue
		var entry: Dictionary = _rows[id]
		var key_lbl := entry["key_label"] as Label
		key_lbl.text = OnboardingCatalog.format_checklist_key(item)
		var detail_lbl := entry.get("detail_label") as Label
		if detail_lbl != null:
			var detail_text := OnboardingCatalog.format_checklist_detail(item)
			detail_lbl.text = detail_text
			detail_lbl.visible = not detail_text.is_empty()


func row_state(action_id: String) -> Dictionary:
	if not _rows.has(action_id):
		return {}
	var entry: Dictionary = _rows[action_id]
	var container := entry["container"] as Control
	var check_lbl := entry["check_label"] as Label
	var key_lbl := entry["key_label"] as Label
	var title_lbl := entry["title_label"] as Label
	var detail_lbl := entry.get("detail_label") as Label
	return {
		"done": OnboardingSession.is_action_done(action_id),
		"alpha": container.modulate.a,
		"check_text": check_lbl.text,
		"key_text": key_lbl.text,
		"title_text": title_lbl.text,
		"detail_text": detail_lbl.text if detail_lbl != null else "",
	}


func _build_rows() -> void:
	var root_col := VBoxContainer.new()
	root_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_col.add_theme_constant_override("separation", 6)
	add_child(root_col)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 8)
	root_col.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 1)
	header.add_child(title_box)

	var eyebrow := CrystalStyle.make_eyebrow("OPERATIONS   //   QUICK GUIDE", CrystalStyle.MUTED_BRONZE, 9)
	title_box.add_child(eyebrow)

	_status_label = CrystalStyle.make_etched_label("全操作微清单 · 做完自动收起", 14, CrystalStyle.TEXT_PRIMARY, 800, false, 1)
	title_box.add_child(_status_label)

	_progress_label = CrystalStyle.make_etched_label("0/7", 13, CrystalStyle.MUTED_BRONZE_LIGHT, 800, true, 1)
	_progress_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_progress_label)

	root_col.add_child(CrystalStyle.make_divider(CrystalStyle.DIVIDER_SLATE, 1))

	for item in OnboardingCatalog.CHECKLIST_ITEMS:
		_add_item_row(root_col, item)

	root_col.add_child(CrystalStyle.make_divider(Color(CrystalStyle.DIVIDER_SLATE, 0.55), 1))

	var footer := CrystalStyle.make_etched_label(
		"[ H ] 隐藏微清单  ·  随时按 [ Tab ] 速查",
		11, CrystalStyle.TEXT_MUTED, 600, false, 1
	)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root_col.add_child(footer)


func _add_item_row(parent: VBoxContainer, item: Dictionary) -> void:
	var id := str(item["id"])
	var hl := int(item.get("highlight", OnboardingCatalog.Highlight.NONE))
	var accent := _accent_for(hl)

	var row_panel := PanelContainer.new()
	row_panel.name = "ChecklistRow_" + id
	row_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := Color(0.058, 0.064, 0.080, 0.72) if hl != OnboardingCatalog.Highlight.NONE else Color(0.028, 0.033, 0.043, 0.48)
	var border := accent if hl != OnboardingCatalog.Highlight.NONE else Color(CrystalStyle.MUTED_SLATE_LIP, 0.55)
	var box := CrystalStyle.make_flat_stylebox(bg, border, 1, 8, 5, 2)
	if hl != OnboardingCatalog.Highlight.NONE:
		box.border_width_left = 3
	box.shadow_size = 0
	row_panel.add_theme_stylebox_override("panel", box)
	parent.add_child(row_panel)

	var row_vbox := VBoxContainer.new()
	row_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_vbox.add_theme_constant_override("separation", 2)
	row_panel.add_child(row_vbox)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 7)
	row_vbox.add_child(top)

	var check_lbl := CrystalStyle.make_etched_label("○", 13, accent if hl != OnboardingCatalog.Highlight.NONE else CrystalStyle.TEXT_MUTED, 800, true, 0)
	check_lbl.custom_minimum_size = Vector2(16, 0)
	check_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	check_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(check_lbl)

	var key_pill := PanelContainer.new()
	key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_box := CrystalStyle.make_flat_stylebox(
		CrystalStyle.OBSIDIAN_ELEVATED,
		accent if hl != OnboardingCatalog.Highlight.NONE else CrystalStyle.COLD_SLATE_RIM,
		1, 6, 2, 2
	)
	pill_box.shadow_size = 0
	key_pill.add_theme_stylebox_override("panel", pill_box)
	top.add_child(key_pill)

	var key_lbl := CrystalStyle.make_etched_label("", 12, CrystalStyle.TEXT_PRIMARY, 800, true, 0)
	key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key_pill.add_child(key_lbl)

	var title_color := CrystalStyle.MUTED_BRONZE_LIGHT if hl == OnboardingCatalog.Highlight.SURVIVAL else CrystalStyle.TEXT_PRIMARY
	var title_lbl := CrystalStyle.make_etched_label(str(item["label"]), 13, title_color, 700, false, 0)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(title_lbl)

	var detail_text := OnboardingCatalog.format_checklist_detail(item)
	var detail_lbl: Label = null
	if not detail_text.is_empty():
		var detail_color := Color("f0d7a3") if hl == OnboardingCatalog.Highlight.SURVIVAL else CrystalStyle.TEXT_SECONDARY
		detail_lbl = CrystalStyle.make_etched_label(detail_text, 11, detail_color, 600, false, 0)
		detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row_vbox.add_child(detail_lbl)

	_rows[id] = {
		"container": row_panel,
		"check_label": check_lbl,
		"key_label": key_lbl,
		"title_label": title_lbl,
		"detail_label": detail_lbl,
		"highlight": hl,
	}


func _accent_for(highlight: int) -> Color:
	match highlight:
		OnboardingCatalog.Highlight.SURVIVAL:
			return CrystalStyle.MUTED_BRONZE_LIGHT
		OnboardingCatalog.Highlight.COMBAT:
			return Color("d49a6a")
		OnboardingCatalog.Highlight.SKILL:
			return CrystalStyle.sin_rim(CrystalStyle.SinKind.SORROW)
		_:
			return CrystalStyle.COLD_SLATE_RIM


func _sync_all_rows(animate: bool) -> void:
	for item in OnboardingCatalog.CHECKLIST_ITEMS:
		var id := str(item["id"])
		_apply_row_state(id, OnboardingSession.is_action_done(id), animate)
	_update_header_progress()


func _apply_row_state(action_id: String, done: bool, animate: bool) -> void:
	if not _rows.has(action_id):
		return
	var entry: Dictionary = _rows[action_id]
	var container := entry["container"] as Control
	var check_lbl := entry["check_label"] as Label
	var hl := int(entry["highlight"])
	if done:
		check_lbl.text = "✓"
		check_lbl.add_theme_color_override("font_color", CrystalStyle.POSITIVE_SAGE)
		if animate and not reduced_motion and is_inside_tree() and DisplayServer.get_name() != "headless":
			var tw := create_tween()
			tw.tween_property(container, "modulate:a", DONE_ALPHA, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			container.modulate.a = DONE_ALPHA
	else:
		check_lbl.text = "○"
		check_lbl.add_theme_color_override("font_color", _accent_for(hl) if hl != OnboardingCatalog.Highlight.NONE else CrystalStyle.TEXT_MUTED)
		container.modulate.a = 1.0


func _update_header_progress() -> void:
	if _progress_label == null:
		return
	_progress_label.text = "%d/%d" % [OnboardingSession.completed_count(), OnboardingSession.total_count()]
	if OnboardingSession.is_all_done():
		_status_label.text = "基础操作已完成 ✓"
		_status_label.add_theme_color_override("font_color", CrystalStyle.POSITIVE_SAGE)
	else:
		_status_label.text = "全操作微清单 · 做完自动收起"
		_status_label.add_theme_color_override("font_color", CrystalStyle.TEXT_PRIMARY)


func _begin_completion_fade() -> void:
	_finishing = true
	_finish_timer = COMPLETE_HOLD_SEC
	if reduced_motion or DisplayServer.get_name() == "headless":
		_finish_timer = 0.05


func _unhandled_input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev := event as InputEventKey
		if key_ev.physical_keycode == KEY_H or key_ev.keycode == KEY_H:
			dismiss()


func _process(delta: float) -> void:
	if is_instance_valid(_inspector):
		if _inspector.opened and not _was_inspector_open:
			mark_action_done("inspect")
		_was_inspector_open = _inspector.opened

	if get_tree() != null and get_tree().paused:
		if visible:
			visible = false
		return
	sync_visibility()

	if _finishing:
		_finish_timer -= delta
		if _finish_timer <= 0.0:
			_finishing = false
			visible = false
			modulate.a = 1.0
		elif not reduced_motion and _finish_timer < 0.4:
			modulate.a = clampf(_finish_timer / 0.4, 0.0, 1.0)
		return

	if not active_context or not OnboardingSession.is_checklist_active():
		return
	if not is_instance_valid(_player):
		return

	if not OnboardingSession.is_action_done("move_jump"):
		if _player.velocity.x * _player.velocity.x + _player.velocity.z * _player.velocity.z > 0.35:
			_moved_seen = true
		if Input.is_action_just_pressed("jump") or (not _player.is_on_floor() and _player.velocity.y > 1.2):
			_jumped_seen = true
		if _moved_seen and _jumped_seen:
			mark_action_done("move_jump")

	if not OnboardingSession.is_action_done("fire_aim"):
		if Input.is_action_just_pressed("aim") or Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("reload"):
			mark_action_done("fire_aim")

	if not OnboardingSession.is_action_done("pulse"):
		if Input.is_action_just_pressed("throw_magazine") and _player.equipped_aspect_id == "laser_refractor":
			mark_action_done("pulse")

	if not OnboardingSession.is_action_done("interact"):
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("reconcile"):
			mark_action_done("interact")


func _on_dash(_dir: Vector3, _speed: float, _duration: float) -> void:
	mark_action_done("dash")


func _on_melee(_index: int, _step: int) -> void:
	mark_action_done("melee")


func _on_fire_or_reload() -> void:
	mark_action_done("fire_aim")


func _on_reload_started(_duration: float) -> void:
	mark_action_done("fire_aim")


func _on_pulse_casted(_card: BoonData, _ctx: Dictionary) -> void:
	mark_action_done("pulse")


func _on_skill_activated() -> void:
	mark_action_done("pulse")


func _on_fragment_activated(_realm: int) -> void:
	mark_action_done("pulse")


func _on_stage_reward_selected(_s: RealmStage, _card: BoonData) -> void:
	mark_action_done("interact")


func _on_stage_room_reward(_s: RealmStage, _reward_type: int, _payload: Dictionary) -> void:
	mark_action_done("interact")


func _on_inspector_visibility_changed() -> void:
	if is_instance_valid(_inspector) and _inspector.opened:
		mark_action_done("inspect")


func _disconnect_signals() -> void:
	if is_instance_valid(_player):
		if is_instance_valid(_player.dash) and _player.dash.dashing.is_connected(_on_dash):
			_player.dash.dashing.disconnect(_on_dash)
		if is_instance_valid(_player.melee) and _player.melee.swing_started.is_connected(_on_melee):
			_player.melee.swing_started.disconnect(_on_melee)
		if is_instance_valid(_player.weapon):
			if _player.weapon.fired.is_connected(_on_fire_or_reload):
				_player.weapon.fired.disconnect(_on_fire_or_reload)
			if _player.weapon.reload_started.is_connected(_on_reload_started):
				_player.weapon.reload_started.disconnect(_on_reload_started)
		if is_instance_valid(_player.boons) and _player.boons.has_signal("pulse_casted") and _player.boons.pulse_casted.is_connected(_on_pulse_casted):
			_player.boons.pulse_casted.disconnect(_on_pulse_casted)
		if is_instance_valid(_player.shield) and _player.shield.activated.is_connected(_on_skill_activated):
			_player.shield.activated.disconnect(_on_skill_activated)
		if is_instance_valid(_player.fragments) and _player.fragments.activated.is_connected(_on_fragment_activated):
			_player.fragments.activated.disconnect(_on_fragment_activated)
	if is_instance_valid(_stage):
		if _stage.reward_selected.is_connected(_on_stage_reward_selected):
			_stage.reward_selected.disconnect(_on_stage_reward_selected)
		if _stage.room_reward_granted.is_connected(_on_stage_room_reward):
			_stage.room_reward_granted.disconnect(_on_stage_room_reward)
	if is_instance_valid(_inspector):
		if _inspector.visibility_changed.is_connected(_on_inspector_visibility_changed):
			_inspector.visibility_changed.disconnect(_on_inspector_visibility_changed)


func _exit_tree() -> void:
	_disconnect_signals()
