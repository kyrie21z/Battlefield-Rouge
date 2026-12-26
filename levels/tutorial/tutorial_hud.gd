class_name TutorialHUD
extends CanvasLayer
## Ultra-1 Crystal step-by-step guided HUD for the dedicated 3D Tutorial Arena.
## Uses CrystalStyle throughout (dark matte obsidian slabs, warm bronze trim,
## dynamic KeyHint keycaps). Never obscures the center crosshair.

signal skip_requested
signal tab_inspected
signal return_to_title_requested

const BUILD_INSPECTOR_SCENE := preload("res://ui/codex/build_inspector.tscn")

var reduced_motion := false
var inspector: BuildInspector
var pause_menu: PauseMenu
var crosshair: Crosshair

var _root: Control
var _step_panel: PanelContainer
var _step_slab_bg: ColorRect
var _step_eyebrow: Label
var _step_title: Label
var _step_summary: Label
var _step_pips: Array[ColorRect] = []
var _goals_box: VBoxContainer
var _telegraph_strip: PanelContainer
var _telegraph_label: Label

var _skip_pill: PanelContainer
var _skip_label: Label

var _feedback_slab: PanelContainer
var _feedback_slab_bg: ColorRect
var _feedback_label: Label
var _feedback_left := 0.0
var _feedback_duration := 2.4

var _prompt_slab: PanelContainer
var _prompt_slab_bg: ColorRect
var _prompt_title: Label
var _prompt_sub: Label
var _prompt_action: Label

var _vitals_slab: PanelContainer
var _hp_label: Label
var _hp_bar_fill: ColorRect
var _ammo_label: Label
var _skills_row: HBoxContainer
var _skill_badges: Dictionary = {}

var _player: Player
var _settings := GameSettings.new()
var _base_sensitivity := 1.0
var _inspector_was_open := false
var _last_state_sig := ""


func _ready() -> void:
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS

	_root = Control.new()
	_root.name = "TutorialHUDRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CrystalStyle.apply_theme(_root)
	add_child(_root)

	_build_crosshair()
	_build_step_card()
	_build_skip_pill()
	_build_feedback_banner()
	_build_context_prompt()
	_build_vitals_strip()
	_build_overlays()


func setup(p_player: Player, state: TutorialState) -> void:
	_player = p_player
	if is_instance_valid(_player):
		_base_sensitivity = _player.mouse_sensitivity
	if DisplayServer.get_name() != "headless":
		_settings.load_from(GameSettings.settings_path)
	if not _settings.changed.is_connected(_apply_settings):
		_settings.changed.connect(_apply_settings)
	_apply_settings()
	if is_instance_valid(inspector):
		inspector.player = _player
		inspector.can_open = func() -> bool:
			return not (is_instance_valid(pause_menu) and pause_menu.is_open())
	if is_instance_valid(pause_menu):
		pause_menu.setup(_settings, _player)
		pause_menu.configure_exit_button(true, "返回标题页不会写入或影响正篇存档")
	sync_state(state, true)


func _build_crosshair() -> void:
	crosshair = Crosshair.new()
	crosshair.name = "Crosshair"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(crosshair)


func _build_step_card() -> void:
	_step_panel = PanelContainer.new()
	_step_panel.name = "StepGuidanceCard"
	_step_panel.anchor_left = 0.0
	_step_panel.anchor_top = 0.0
	_step_panel.anchor_right = 0.0
	_step_panel.anchor_bottom = 0.0
	_step_panel.offset_left = 28.0
	_step_panel.offset_top = 24.0
	_step_panel.offset_right = 436.0
	_step_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_slab_bg = CrystalStyle.attach_crystal_slab(_step_panel, {
		"cuts": Vector4(12.0, 5.0, 12.0, 5.0),
		"bevel_width": 4.2,
		"shadow_pad": 12.0,
		"accent": CrystalStyle.MUTED_BRONZE,
		"accent_inlay_width": 3.0,
		"inner_groove_alpha": 0.28,
		"pad_left": 18.0,
		"pad_right": 18.0,
		"pad_top": 14.0,
		"pad_bottom": 14.0,
	})
	_root.add_child(_step_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_panel.add_child(col)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(header_row)

	_step_eyebrow = CrystalStyle.make_eyebrow("STEP 1 / 5", CrystalStyle.MUTED_BRONZE, 11)
	_step_eyebrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(_step_eyebrow)

	var pip_row := HBoxContainer.new()
	pip_row.add_theme_constant_override("separation", 5)
	pip_row.alignment = BoxContainer.ALIGNMENT_END
	pip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(pip_row)
	_step_pips.clear()
	for i in TutorialState.TOTAL_STEPS:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(14, 5)
		pip.color = Color("3a4254")
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip_row.add_child(pip)
		_step_pips.append(pip)

	_step_title = CrystalStyle.make_etched_label("移动与跳跃", 22, CrystalStyle.TEXT_PRIMARY, 800, false, 2)
	col.add_child(_step_title)

	_step_summary = CrystalStyle.make_etched_label("", 13, CrystalStyle.TEXT_SECONDARY, 500, false, 1)
	_step_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_step_summary.custom_minimum_size = Vector2(350, 0)
	col.add_child(_step_summary)

	col.add_child(CrystalStyle.make_divider(CrystalStyle.DIVIDER_SLATE, 1))

	_goals_box = VBoxContainer.new()
	_goals_box.name = "GoalsBox"
	_goals_box.add_theme_constant_override("separation", 6)
	_goals_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_goals_box)

	# Step 3 urgent attack telegraph strip (only visible while enemy is winding up)
	_telegraph_strip = PanelContainer.new()
	_telegraph_strip.name = "DodgeTelegraphStrip"
	_telegraph_strip.visible = false
	_telegraph_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CrystalStyle.attach_crystal_card(_telegraph_strip, Color("f07c4e"), {
		"cuts": Vector4(6.0, 2.0, 6.0, 2.0),
		"bevel_width": 2.4,
		"shadow_pad": 4.0,
		"accent_inlay_width": 3.0,
		"pad_left": 10.0,
		"pad_right": 10.0,
		"pad_top": 6.0,
		"pad_bottom": 6.0,
	})
	col.add_child(_telegraph_strip)

	_telegraph_label = CrystalStyle.make_etched_label(
		"敌方攻击蓄力中！红光来袭瞬间按 [Shift] 无敌闪避！",
		13, Color("ffdfb8"), 800, false, 2
	)
	_telegraph_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_telegraph_strip.add_child(_telegraph_label)


func _build_skip_pill() -> void:
	_skip_pill = PanelContainer.new()
	_skip_pill.name = "SkipPill"
	_skip_pill.anchor_left = 1.0
	_skip_pill.anchor_top = 0.0
	_skip_pill.anchor_right = 1.0
	_skip_pill.anchor_bottom = 0.0
	_skip_pill.offset_left = -336.0
	_skip_pill.offset_top = 24.0
	_skip_pill.offset_right = -28.0
	_skip_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CrystalStyle.attach_crystal_slab(_skip_pill, {
		"cuts": Vector4(8.0, 4.0, 8.0, 4.0),
		"bevel_width": 3.0,
		"shadow_pad": 8.0,
		"accent": CrystalStyle.COLD_SLATE_RIM,
		"accent_inlay_width": 0.0,
		"inner_groove_alpha": 0.22,
		"pad_left": 14.0,
		"pad_right": 14.0,
		"pad_top": 9.0,
		"pad_bottom": 9.0,
	})
	_root.add_child(_skip_pill)

	_skip_label = CrystalStyle.make_etched_label(
		"[F8] 跳过教学 · 直进正篇    |    [Tab] 速查",
		12, CrystalStyle.TEXT_SECONDARY, 600, false, 1
	)
	_skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_pill.add_child(_skip_label)


func _build_feedback_banner() -> void:
	_feedback_slab = PanelContainer.new()
	_feedback_slab.name = "FeedbackBanner"
	_feedback_slab.anchor_left = 0.5
	_feedback_slab.anchor_top = 0.0
	_feedback_slab.anchor_right = 0.5
	_feedback_slab.anchor_bottom = 0.0
	_feedback_slab.offset_left = -270.0
	_feedback_slab.offset_top = 24.0
	_feedback_slab.offset_right = 270.0
	_feedback_slab.visible = false
	_feedback_slab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_slab_bg = CrystalStyle.attach_crystal_slab(_feedback_slab, {
		"cuts": Vector4(10.0, 4.0, 10.0, 4.0),
		"bevel_width": 3.8,
		"shadow_pad": 10.0,
		"accent": Color("7be0b4"),
		"accent_inlay_width": 3.0,
		"inner_groove_alpha": 0.28,
		"pad_left": 20.0,
		"pad_right": 20.0,
		"pad_top": 11.0,
		"pad_bottom": 11.0,
	})
	_root.add_child(_feedback_slab)

	_feedback_label = CrystalStyle.make_etched_label("", 16, CrystalStyle.TEXT_PRIMARY, 800, false, 2)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_slab.add_child(_feedback_label)


func _build_context_prompt() -> void:
	_prompt_slab = PanelContainer.new()
	_prompt_slab.name = "ContextPrompt"
	_prompt_slab.anchor_left = 0.5
	_prompt_slab.anchor_top = 1.0
	_prompt_slab.anchor_right = 0.5
	_prompt_slab.anchor_bottom = 1.0
	_prompt_slab.offset_left = -260.0
	_prompt_slab.offset_top = -142.0
	_prompt_slab.offset_right = 260.0
	_prompt_slab.offset_bottom = -52.0
	_prompt_slab.visible = false
	_prompt_slab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_slab_bg = CrystalStyle.attach_crystal_slab(_prompt_slab, {
		"cuts": Vector4(10.0, 4.0, 10.0, 4.0),
		"bevel_width": 3.8,
		"shadow_pad": 10.0,
		"accent": CrystalStyle.MUTED_BRONZE,
		"accent_inlay_width": 3.2,
		"inner_groove_alpha": 0.28,
		"pad_left": 20.0,
		"pad_right": 20.0,
		"pad_top": 12.0,
		"pad_bottom": 12.0,
	})
	_root.add_child(_prompt_slab)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_slab.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)

	_prompt_title = CrystalStyle.make_etched_label("", 18, CrystalStyle.TEXT_PRIMARY, 800, false, 2)
	_prompt_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_prompt_title)

	_prompt_action = CrystalStyle.make_keycap("[ F ] 体验", CrystalStyle.MUTED_BRONZE, 13)
	top.add_child(_prompt_action)

	_prompt_sub = CrystalStyle.make_etched_label("", 13, CrystalStyle.TEXT_SECONDARY, 500, false, 1)
	col.add_child(_prompt_sub)


func _build_vitals_strip() -> void:
	_vitals_slab = PanelContainer.new()
	_vitals_slab.name = "VitalsStrip"
	_vitals_slab.anchor_left = 0.0
	_vitals_slab.anchor_top = 1.0
	_vitals_slab.anchor_right = 0.0
	_vitals_slab.anchor_bottom = 1.0
	_vitals_slab.offset_left = 28.0
	_vitals_slab.offset_top = -126.0
	_vitals_slab.offset_right = 416.0
	_vitals_slab.offset_bottom = -26.0
	_vitals_slab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CrystalStyle.attach_crystal_slab(_vitals_slab, {
		"cuts": Vector4(10.0, 4.0, 10.0, 4.0),
		"bevel_width": 3.5,
		"shadow_pad": 10.0,
		"accent": CrystalStyle.COLD_SLATE_RIM,
		"accent_inlay_width": 2.4,
		"inner_groove_alpha": 0.24,
		"pad_left": 16.0,
		"pad_right": 16.0,
		"pad_top": 12.0,
		"pad_bottom": 12.0,
	})
	_root.add_child(_vitals_slab)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vitals_slab.add_child(col)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top_row)

	_hp_label = CrystalStyle.make_etched_label("生命 100 / 100 · 演练不死保护", 13, CrystalStyle.TEXT_PRIMARY, 700, false, 1)
	_hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_hp_label)

	_ammo_label = CrystalStyle.make_etched_label("8 / 8", 14, Color("e6cb8e"), 800, false, 1)
	top_row.add_child(_ammo_label)

	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(340, 7)
	bar_bg.color = Color("1b2230")
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar_bg)

	_hp_bar_fill = ColorRect.new()
	_hp_bar_fill.anchor_left = 0.0
	_hp_bar_fill.anchor_top = 0.0
	_hp_bar_fill.anchor_bottom = 1.0
	_hp_bar_fill.anchor_right = 1.0
	_hp_bar_fill.color = Color("76d4b2")
	_hp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(_hp_bar_fill)

	_skills_row = HBoxContainer.new()
	_skills_row.add_theme_constant_override("separation", 8)
	_skills_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_skills_row)

	for spec in [
		{"id": "dash", "action": &"dash", "label": "闪避"},
		{"id": "melee", "action": &"melee", "label": "挥刀"},
		{"id": "pulse", "action": &"throw_magazine", "label": "脉冲"},
		{"id": "shield", "action": &"shield", "label": "护盾"},
		{"id": "resonance", "action": &"psyche_resonance", "label": "共鸣"},
	]:
		var badge := CrystalStyle.make_keycap("", CrystalStyle.COLD_SLATE_RIM, 11)
		_skills_row.add_child(badge)
		_skill_badges[spec["id"]] = {"label": badge, "action": spec["action"], "name": spec["label"]}


func _build_overlays() -> void:
	inspector = BUILD_INSPECTOR_SCENE.instantiate() as BuildInspector
	inspector.name = "BuildInspector"
	_root.add_child(inspector)

	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.return_to_title_requested.connect(func() -> void: return_to_title_requested.emit())
	_root.add_child(pause_menu)


func sync_state(state: TutorialState, force := false) -> void:
	if state == null:
		return
	var vm := state.step_view_model()
	var sig := str(vm)
	if not force and sig == _last_state_sig:
		return
	_last_state_sig = sig

	var accent: Color = vm["accent"]
	_step_eyebrow.text = str(vm["eyebrow"])
	_step_eyebrow.add_theme_color_override("font_color", accent)
	_step_title.text = str(vm["title"])
	_step_summary.text = str(vm["summary"])
	if is_instance_valid(_step_slab_bg):
		CrystalStyle.update_slab_state(_step_slab_bg, -1.0, -1.0, accent)

	var step_idx := int(vm["step_index"])
	for i in _step_pips.size():
		var pip := _step_pips[i]
		if i + 1 < step_idx:
			pip.color = Color("76d4b2")
		elif i + 1 == step_idx:
			pip.color = accent
		else:
			pip.color = Color("343d50")

	for child in _goals_box.get_children():
		child.queue_free()

	for goal: Dictionary in vm["goals"]:
		var done := bool(goal["done"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.modulate = Color(1.0, 1.0, 1.0, 0.56 if done else 1.0)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_goals_box.add_child(row)

		var status_mark := CrystalStyle.make_etched_label("✓" if done else "◇", 14, Color("76d4b2") if done else accent, 800, false, 1)
		status_mark.custom_minimum_size = Vector2(18, 0)
		row.add_child(status_mark)

		var keycap := CrystalStyle.make_keycap(str(goal["key"]), Color("76d4b2") if done else accent, 12)
		keycap.custom_minimum_size = Vector2(68, 0)
		keycap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(keycap)

		var text_lbl := CrystalStyle.make_etched_label(str(goal["label"]), 13, CrystalStyle.TEXT_PRIMARY if not done else CrystalStyle.TEXT_SECONDARY, 600, false, 1)
		text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text_lbl)

		var badge_text := str(goal.get("badge", ""))
		if not badge_text.is_empty():
			var badge := CrystalStyle.make_etched_label(badge_text, 12, Color("76d4b2") if done else accent, 800, false, 1)
			row.add_child(badge)

	_skip_label.text = "[F8] 跳过教学 · 直进正篇    |    [%s] 速查" % KeyHint.of(&"inspect_build")


func show_feedback(text: String, tone: int, duration := 2.6) -> void:
	if text.is_empty():
		return
	var accent := Color("7be0b4")
	match tone:
		TutorialState.Tone.INFO:
			accent = Color("7bc8e2")
		TutorialState.Tone.ALERT:
			accent = Color("f08a58")
		TutorialState.Tone.STEP_CLEAR:
			accent = Color("ebd083")
		_:
			accent = Color("7be0b4")
	_feedback_label.text = text
	if is_instance_valid(_feedback_slab_bg):
		CrystalStyle.update_slab_state(_feedback_slab_bg, -1.0, -1.0, accent)
	_feedback_slab.visible = true
	_feedback_slab.modulate = Color.WHITE
	_feedback_duration = maxf(duration, 0.8)
	_feedback_left = _feedback_duration


func set_telegraph_alert(active: bool, text := "") -> void:
	if not is_instance_valid(_telegraph_strip):
		return
	_telegraph_strip.visible = active
	if active:
		_telegraph_label.text = text if not text.is_empty() else (
			"敌方攻击蓄力中！红光来袭瞬间按 [%s] 无敌闪避！" % KeyHint.of(&"dash")
		)


func set_context_prompt(visible_flag: bool, title := "", subtitle := "", action_text := "", accent := CrystalStyle.MUTED_BRONZE) -> void:
	if not is_instance_valid(_prompt_slab):
		return
	_prompt_slab.visible = visible_flag
	if visible_flag:
		_prompt_title.text = title
		_prompt_sub.text = subtitle
		_prompt_action.text = action_text
		if is_instance_valid(_prompt_slab_bg):
			CrystalStyle.update_slab_state(_prompt_slab_bg, -1.0, -1.0, accent)


func _process(_delta: float) -> void:
	# Poll overlays even while the tree is paused by Tab BuildInspector or PauseMenu.
	if is_instance_valid(inspector):
		if inspector.opened and not _inspector_was_open:
			tab_inspected.emit()
		_inspector_was_open = inspector.opened
	var overlay_open := (is_instance_valid(pause_menu) and pause_menu.is_open()) or (is_instance_valid(inspector) and inspector.opened)
	if is_instance_valid(_step_panel):
		_step_panel.visible = not overlay_open
	if is_instance_valid(_skip_pill):
		_skip_pill.visible = not overlay_open
	if is_instance_valid(_vitals_slab):
		_vitals_slab.visible = not overlay_open
	if is_instance_valid(_prompt_slab) and overlay_open:
		_prompt_slab.visible = false
	if is_instance_valid(_feedback_slab) and overlay_open:
		_feedback_slab.visible = false
	if is_instance_valid(crosshair) and overlay_open:
		crosshair.visible = false


func update_runtime(delta: float, state: TutorialState) -> void:
	var overlay_open := (is_instance_valid(pause_menu) and pause_menu.is_open()) or (is_instance_valid(inspector) and inspector.opened)

	_step_panel.visible = not overlay_open
	_skip_pill.visible = not overlay_open
	_vitals_slab.visible = not overlay_open
	if is_instance_valid(crosshair):
		crosshair.visible = not overlay_open and is_instance_valid(_player)
		if is_instance_valid(_player) and is_instance_valid(_player.weapon):
			crosshair.show_lines = not _player.is_aiming()
			crosshair.focused = _player.is_aiming()
			crosshair.sync_weapon_thermal(_player.weapon)
			crosshair.queue_redraw()

	if _feedback_left > 0.0:
		_feedback_left = maxf(0.0, _feedback_left - delta)
		if _feedback_left <= 0.0:
			_feedback_slab.visible = false
		else:
			var fade := clampf(_feedback_left / 0.45, 0.0, 1.0)
			_feedback_slab.visible = not overlay_open
			_feedback_slab.modulate = Color(1.0, 1.0, 1.0, fade)

	if is_instance_valid(_player):
		var hp := int(round(_player.health.health))
		var max_hp := int(round(_player.health.max_health))
		_hp_label.text = "生命 %d / %d · 演练不死保护" % [hp, max_hp]
		_hp_bar_fill.anchor_right = clampf(_player.health.health / maxf(_player.health.max_health, 1.0), 0.0, 1.0)
		if is_instance_valid(_player.weapon):
			var spec := WeaponCatalog.get_spec(_player.equipped_weapon_id)
			var wname := spec.display_name if spec != null and not spec.display_name.is_empty() else "黑晶手枪"
			var reload_tag := " · 重组中" if _player.weapon.is_reloading() else ""
			_ammo_label.text = "%d / %d  %s%s" % [_player.weapon.ammo, _player.weapon.magazine_capacity(), wname, reload_tag]
		_refresh_skill_badges(state)


func _refresh_skill_badges(state: TutorialState) -> void:
	for id: String in _skill_badges:
		var entry: Dictionary = _skill_badges[id]
		var lbl := entry["label"] as Label
		var action_name: StringName = entry["action"]
		var short_name := str(entry["name"])
		var key_str := KeyHint.of(action_name)
		lbl.text = "%s %s" % [key_str, short_name]
		var active_step := state != null and (
			(id == "dash" and state.current_step == TutorialState.Step.STEP_3_DODGE_IFRAME)
			or ((id == "melee" or id == "pulse" or id == "shield" or id == "resonance") and state.current_step == TutorialState.Step.STEP_4_MELEE_SKILLS)
		)
		lbl.modulate = Color(1.0, 0.96, 0.84, 1.0) if active_step else Color(0.76, 0.80, 0.88, 0.82)


func _apply_settings() -> void:
	if is_instance_valid(_player):
		_player.set_look_sensitivity(_base_sensitivity * _settings.mouse_sensitivity, _settings.ads_sensitivity)
	reduced_motion = _settings.reduced_motion
	KeyBindings.apply(_settings.bindings)
	_last_state_sig = ""


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.physical_keycode == KEY_F8:
			get_viewport().set_input_as_handled()
			skip_requested.emit()


func current_feedback_text() -> String:
	return _feedback_label.text if is_instance_valid(_feedback_label) else ""


func current_step_title() -> String:
	return _step_title.text if is_instance_valid(_step_title) else ""


func is_telegraph_alert_visible() -> bool:
	return is_instance_valid(_telegraph_strip) and _telegraph_strip.visible
