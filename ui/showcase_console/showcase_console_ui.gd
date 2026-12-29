class_name ShowcaseConsoleUI
extends Control
## Centered 82%x82% V3 Honed Matte Obsidian Carved Crystal overlay for ShowcaseConsole.
## Hosts 6 clear navigation tabs, status telemetry header, and CrystalModalOrnaments frame.

const TAB_DEFS: Array[Dictionary] = [
	{"id": "loadout", "label": "1 · 武器装备", "accent": CrystalStyle.MUTED_BRONZE},
	{"id": "boons", "label": "2 · 祝福构筑", "accent": Color("964044")},
	{"id": "enemies", "label": "3 · 敌人调控", "accent": Color("6e5a94")},
	{"id": "player", "label": "4 · 玩家演示", "accent": CrystalStyle.POSITIVE_SAGE},
	{"id": "stages", "label": "5 · 关卡瞬移", "accent": Color("476e94")},
	{"id": "presets", "label": "6 · 方案存取", "accent": CrystalStyle.PRIDE_CORE},
]

var _console: Node
var _backdrop: ColorRect
var _panel: PanelContainer
var _status_pill: Label
var _tab_buttons: Array[Button] = []
var _pages: Array[Control] = []
var _active_tab: int = 0
var _footer_label: Label

var _loadout_refs: Dictionary = {}
var _boons_refs: Dictionary = {}
var _enemies_refs: Dictionary = {}
var _player_refs: Dictionary = {}
var _stages_refs: Dictionary = {}
var _presets_refs: Dictionary = {}


func setup(console: Node) -> void:
	_console = console


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	CrystalStyle.apply_theme(self)
	visible = false
	_build()


func _build() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "BackdropScrim"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = CrystalStyle.MODAL_SCRIM
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	if not CrystalStyle.is_headless():
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://ui/codex/inspection_blur.gdshader")
		_backdrop.material = mat
	add_child(_backdrop)
	if not CrystalStyle.is_headless():
		CrystalStyle.ensure_back_buffer_copy(self, 1)

	# Centered 82% x 82% dark obsidian chamfered crystal panel
	_panel = PanelContainer.new()
	_panel.name = "ShowcaseCrystalPanel"
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.anchor_left = 0.09
	_panel.anchor_right = 0.91
	_panel.anchor_top = 0.09
	_panel.anchor_bottom = 0.91
	_panel.offset_left = 0.0
	_panel.offset_right = 0.0
	_panel.offset_top = 0.0
	_panel.offset_bottom = 0.0
	CrystalStyle.attach_crystal_slab(_panel, {
		"cuts": Vector4(16.0, 6.0, 16.0, 6.0),
		"bevel_width": 5.2,
		"shadow_pad": 18.0,
		"accent": CrystalStyle.MUTED_BRONZE,
		"use_card_depth": false,
		"accent_inlay_width": 0.0,
		"inner_groove_alpha": 0.36,
		"pad_x": 0.0,
		"pad_y": 0.0,
	})
	add_child(_panel)
	CrystalModalOrnaments.attach_frame(_panel, {"corner_scale": 0.92})

	var shell := VBoxContainer.new()
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_theme_constant_override("separation", 0)
	_panel.add_child(shell)

	# Carved obsidian header band
	var header := PanelContainer.new()
	var header_box := CrystalStyle.make_flat_stylebox(
		Color(0.024, 0.028, 0.038, 0.95), CrystalStyle.MUTED_SLATE_LIP, 0, 24, 14, 0
	)
	header_box.border_width_bottom = 1
	header_box.shadow_size = 0
	header.add_theme_stylebox_override("panel", header_box)
	shell.add_child(header)

	var header_vbox := VBoxContainer.new()
	header_vbox.add_theme_constant_override("separation", 10)
	header.add_child(header_vbox)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	header_vbox.add_child(title_row)

	var title_lbl := CrystalStyle.make_etched_label("路演与调参控制台", 24, CrystalStyle.TEXT_PRIMARY, 800, false, 1)
	title_row.add_child(title_lbl)

	var sandbox_badge := PanelContainer.new()
	var badge_box := CrystalStyle.make_flat_stylebox(
		Color(0.05, 0.09, 0.07, 0.92), CrystalStyle.POSITIVE_SAGE, 1, 10, 4, 2
	)
	badge_box.shadow_size = 0
	sandbox_badge.add_theme_stylebox_override("panel", badge_box)
	sandbox_badge.add_child(CrystalStyle.make_etched_label("内存运行态 · 隔离正式 3 档存档", 13, Color("a9d6bc"), 600))
	title_row.add_child(sandbox_badge)

	_status_pill = CrystalStyle.make_etched_label("", 14, CrystalStyle.MUTED_BRONZE_LIGHT, 600)
	_status_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title_row.add_child(_status_pill)

	var close_btn := Button.new()
	close_btn.text = "恢复战斗（` / F10 / Esc）"
	close_btn.custom_minimum_size = Vector2(188.0, 36.0)
	CrystalStyle.style_button(close_btn, true, CrystalStyle.MUTED_BRONZE, 14)
	close_btn.pressed.connect(func():
		if is_instance_valid(_console):
			_console.call("close")
	)
	title_row.add_child(close_btn)

	# 6-Tab navigation strip
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	header_vbox.add_child(tab_row)
	for i in TAB_DEFS.size():
		var def := TAB_DEFS[i]
		var btn := Button.new()
		btn.text = str(def["label"])
		btn.toggle_mode = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 38.0)
		CrystalStyle.style_tab(btn, def["accent"] as Color, 15)
		var idx := i
		btn.pressed.connect(func(): select_tab(idx))
		tab_row.add_child(btn)
		_tab_buttons.append(btn)

	# Body container
	var body_margin := MarginContainer.new()
	body_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_left", 22)
	body_margin.add_theme_constant_override("margin_right", 22)
	body_margin.add_theme_constant_override("margin_top", 14)
	body_margin.add_theme_constant_override("margin_bottom", 12)
	shell.add_child(body_margin)

	var page_stack := VBoxContainer.new()
	page_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_child(page_stack)

	for i in TAB_DEFS.size():
		var page := VBoxContainer.new()
		page.name = "TabPage_" + str(TAB_DEFS[i]["id"])
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page.visible = (i == 0)
		page_stack.add_child(page)
		_pages.append(page)

	_loadout_refs = ShowcaseTabLoadout.build(_console, _pages[0])
	_boons_refs = ShowcaseTabBoons.build(_console, _pages[1])
	_enemies_refs = ShowcaseTabEnemiesPlayer.build_enemies(_console, _pages[2])
	_player_refs = ShowcaseTabEnemiesPlayer.build_player(_console, _pages[3])
	_stages_refs = ShowcaseTabStagesPresets.build_stages(_console, _pages[4])
	_presets_refs = ShowcaseTabStagesPresets.build_presets(_console, _pages[5])

	# Footer hint & live toast bar
	var footer_info := CrystalModalOrnaments.create_footer_hint_bar(
		"热键：` / F10 控制台  ·  F9 一键路演连打（关1→关2）  ·  Ctrl+F9 直达关2恐惧Boss  ·  零污染正式存档"
	)
	var footer_bar := footer_info["bar"] as Control
	_footer_label = footer_info["label"] as Label
	shell.add_child(footer_bar)

	select_tab(0)


func select_tab(index: int) -> void:
	_active_tab = clampi(index, 0, _pages.size() - 1)
	for i in _pages.size():
		_pages[i].visible = (i == _active_tab)
		_tab_buttons[i].set_pressed_no_signal(i == _active_tab)


func active_tab_index() -> int:
	return _active_tab


func set_status_message(msg: String) -> void:
	if is_instance_valid(_footer_label) and not msg.is_empty():
		_footer_label.text = msg


func has_text_input_focus() -> bool:
	var owner := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	return owner is LineEdit or owner is TextEdit


func refresh_all(config: ShowcaseConfig, telemetry: Dictionary, presets: Array[Dictionary]) -> void:
	if config == null or _pages.is_empty():
		return
	var wspec := WeaponCatalog.get_spec(config.weapon_id)
	var stage_name := str(telemetry.get("stage_title", "--"))
	var roadshow_prefix := ""
	if bool(telemetry.get("roadshow_active", false)):
		roadshow_prefix = "[路演 关%d]  " % int(telemetry.get("roadshow_stage", 1))
	_status_pill.text = "%s%s  ·  %s Lv%d  ·  锤 %d  ·  祝福 %d" % [
		roadshow_prefix,
		stage_name,
		wspec.display_name if wspec != null else config.weapon_id,
		config.weapon_level,
		config.hammers.size(),
		config.boons.size(),
	]
	ShowcaseTabLoadout.refresh(_loadout_refs, _console, config)
	ShowcaseTabBoons.refresh(_boons_refs, _console, config)
	ShowcaseTabEnemiesPlayer.refresh_enemies(_enemies_refs, config, telemetry)
	ShowcaseTabEnemiesPlayer.refresh_player(_player_refs, config, telemetry)
	ShowcaseTabStagesPresets.refresh_stages(_stages_refs, str(telemetry.get("stage_path", "")), telemetry)
	ShowcaseTabStagesPresets.refresh_presets(_presets_refs, _console, presets)
