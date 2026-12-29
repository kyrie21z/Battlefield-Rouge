class_name RoadshowDemoOverlay
extends Control
## Restrained Matte Obsidian Crystal HUD/modal overlay for the 2-stage roadshow demo.
## Remains completely hidden during live combat (Hades-minimal HUD compliance) and only
## surfaces for: Stage 1 clear portal prompt, death-retry card, and Stage 2 completion banner.

enum Mode {
	HIDDEN,
	PORTAL_HINT,
	FALLEN,
	COMPLETED,
}

var _console: Node
var _mode: int = Mode.HIDDEN

var _portal_strip: PanelContainer
var _portal_title_lbl: Label
var _portal_sub_lbl: Label

var _modal_scrim: ColorRect
var _modal_center: CenterContainer
var _modal_panel: PanelContainer
var _modal_kicker: Label
var _modal_title: Label
var _modal_subtitle: Label
var _modal_actions: HBoxContainer
var _btn_primary: Button
var _btn_secondary: Button
var _btn_title: Button


func setup(console: Node) -> void:
	_console = console


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	CrystalStyle.apply_theme(self)
	_build()
	set_mode(Mode.HIDDEN)


func _build() -> void:
	# 1. Stage 1 clear top-center restrained obsidian crystal prompt strip (non-blocking)
	var top_wrap := CenterContainer.new()
	top_wrap.name = "RoadshowPortalPromptWrap"
	top_wrap.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_wrap.offset_top = 86.0
	top_wrap.offset_bottom = 164.0
	top_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_wrap)

	_portal_strip = PanelContainer.new()
	_portal_strip.name = "RoadshowPortalStrip"
	_portal_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var strip_box := CrystalStyle.make_flat_stylebox(
		Color(0.036, 0.042, 0.058, 0.90), CrystalStyle.MUTED_BRONZE, 1, 24, 10, 2
	)
	strip_box.border_width_left = 3
	strip_box.border_width_right = 3
	strip_box.shadow_size = 6
	_portal_strip.add_theme_stylebox_override("panel", strip_box)
	top_wrap.add_child(_portal_strip)

	var strip_vbox := VBoxContainer.new()
	strip_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	strip_vbox.add_theme_constant_override("separation", 2)
	strip_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portal_strip.add_child(strip_vbox)

	_portal_title_lbl = CrystalStyle.make_etched_label(
		"关 1 已清空 · 穿门进入关 2：恐惧首领（残响手枪）",
		18, CrystalStyle.TEXT_PRIMARY, 700
	)
	_portal_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portal_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_vbox.add_child(_portal_title_lbl)

	_portal_sub_lbl = CrystalStyle.make_etched_label(
		"穿过正前方悬晶传送门（或近门按 F）自动满血切装开战",
		13, CrystalStyle.MUTED_BRONZE_LIGHT, 500
	)
	_portal_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portal_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_vbox.add_child(_portal_sub_lbl)

	# 2. Centered restrained obsidian crystal card for Fallen retry / Stage 2 completion
	_modal_scrim = ColorRect.new()
	_modal_scrim.name = "RoadshowModalScrim"
	_modal_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_scrim.color = Color(0.012, 0.016, 0.024, 0.62)
	_modal_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_modal_scrim)

	_modal_center = CenterContainer.new()
	_modal_center.name = "RoadshowModalCenter"
	_modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_modal_center)

	_modal_panel = PanelContainer.new()
	_modal_panel.name = "RoadshowModalCard"
	_modal_panel.custom_minimum_size = Vector2(640.0, 232.0)
	CrystalStyle.attach_crystal_slab(_modal_panel, {
		"cuts": Vector4(14.0, 5.0, 14.0, 5.0),
		"bevel_width": 4.2,
		"shadow_pad": 16.0,
		"accent": CrystalStyle.MUTED_BRONZE,
		"use_card_depth": false,
		"accent_inlay_width": 0.0,
		"inner_groove_alpha": 0.34,
		"pad_x": 32.0,
		"pad_y": 26.0,
	})
	_modal_center.add_child(_modal_panel)
	CrystalModalOrnaments.attach_frame(_modal_panel, {"corner_scale": 0.78})

	var card_vbox := VBoxContainer.new()
	card_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card_vbox.add_theme_constant_override("separation", 12)
	_modal_panel.add_child(card_vbox)

	_modal_kicker = CrystalStyle.make_etched_label("ROADSHOW DEMO · 路演演示模式", 13, CrystalStyle.MUTED_BRONZE_LIGHT, 700)
	_modal_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_vbox.add_child(_modal_kicker)

	_modal_title = CrystalStyle.make_etched_label("路演演示完成", 30, CrystalStyle.TEXT_PRIMARY, 800, false, 1)
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_vbox.add_child(_modal_title)

	_modal_subtitle = CrystalStyle.make_etched_label("", 15, CrystalStyle.TEXT_SECONDARY, 500)
	_modal_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_vbox.add_child(_modal_subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 6.0)
	card_vbox.add_child(spacer)

	_modal_actions = HBoxContainer.new()
	_modal_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_modal_actions.add_theme_constant_override("separation", 12)
	card_vbox.add_child(_modal_actions)

	_btn_primary = Button.new()
	_btn_primary.custom_minimum_size = Vector2(196.0, 44.0)
	CrystalStyle.style_button(_btn_primary, true, CrystalStyle.MUTED_BRONZE, 15)
	_btn_primary.pressed.connect(_on_primary_pressed)
	_modal_actions.add_child(_btn_primary)

	_btn_secondary = Button.new()
	_btn_secondary.custom_minimum_size = Vector2(180.0, 44.0)
	CrystalStyle.style_button(_btn_secondary, false, CrystalStyle.COLD_SLATE_RIM, 15)
	_btn_secondary.pressed.connect(_on_secondary_pressed)
	_modal_actions.add_child(_btn_secondary)

	_btn_title = Button.new()
	_btn_title.text = "返回标题（Esc）"
	_btn_title.custom_minimum_size = Vector2(156.0, 44.0)
	CrystalStyle.style_button(_btn_title, false, CrystalStyle.MUTED_SLATE_LIP, 15)
	_btn_title.pressed.connect(_on_title_pressed)
	_modal_actions.add_child(_btn_title)


func current_mode() -> int:
	return _mode


func is_modal_visible() -> bool:
	return visible and (_mode == Mode.FALLEN or _mode == Mode.COMPLETED)


func set_mode(mode: int, stage_number: int = 1, portal_label := "") -> void:
	_mode = mode
	match mode:
		Mode.HIDDEN:
			visible = false
			_portal_strip.visible = false
			_modal_scrim.visible = false
			_modal_center.visible = false
		Mode.PORTAL_HINT:
			visible = true
			_portal_strip.visible = true
			_modal_scrim.visible = false
			_modal_center.visible = false
			var text := portal_label if not portal_label.is_empty() else ShowcaseConfig.ROADSHOW_STAGE1_PORTAL_LABEL
			_portal_title_lbl.text = "关 1 已清空 · %s" % text
			_portal_sub_lbl.text = "直接穿门或靠近按 %s，自动切入关 2 恐惧首领（残响手枪 · 9 赐福 · HP×1.0）" % KeyHint.of("interact")
		Mode.FALLEN:
			visible = true
			_portal_strip.visible = false
			_modal_scrim.visible = true
			_modal_center.visible = true
			var stage_tag := "关 1 · 愤怒喷子（HP×1.4）" if stage_number == 1 else "关 2 · 恐惧首领手枪（HP×1.0）"
			_modal_kicker.text = "路演演示 · 阵亡容错（不回静滞圣殿 · 不写存档）"
			_modal_title.text = "当前演示关阵亡"
			_modal_subtitle.text = "正在进行：%s\n按 R 原地重开本关并保留路演连打状态，或按 Esc 返回标题页" % stage_tag
			_btn_primary.text = "原地重开本关（R）"
			_btn_primary.visible = true
			CrystalStyle.style_button(_btn_primary, true, CrystalStyle.SIN_PALETTES[2]["core"], 15)
			_btn_secondary.text = "重开关 1 连打（F9）"
			_btn_secondary.visible = (stage_number == 2)
			CrystalStyle.style_button(_btn_secondary, false, CrystalStyle.MUTED_BRONZE, 15)
		Mode.COMPLETED:
			visible = true
			_portal_strip.visible = false
			_modal_scrim.visible = true
			_modal_center.visible = true
			_modal_kicker.text = "路演演示 · 全流程完成（未写入正式存档）"
			_modal_title.text = "路演演示完成"
			_modal_subtitle.text = "已击败恐惧首领「审判之瞳」 · 按 F9 再打一轮 / Ctrl+F9 重打关 2 / Esc 返回标题"
			_btn_primary.text = "再打一轮（F9）"
			_btn_primary.visible = true
			CrystalStyle.style_button(_btn_primary, true, CrystalStyle.MUTED_BRONZE, 15)
			_btn_secondary.text = "单打关 2（Ctrl+F9）"
			_btn_secondary.visible = true
			CrystalStyle.style_button(_btn_secondary, false, Color("6e5a94"), 15)


func _on_primary_pressed() -> void:
	if not is_instance_valid(_console):
		return
	if _mode == Mode.FALLEN:
		_console.call("retry_current_roadshow_stage")
	elif _mode == Mode.COMPLETED:
		_console.call("start_roadshow_demo")


func _on_secondary_pressed() -> void:
	if not is_instance_valid(_console):
		return
	if _mode == Mode.FALLEN:
		_console.call("start_roadshow_demo")
	elif _mode == Mode.COMPLETED:
		_console.call("start_roadshow_stage", 2)


func _on_title_pressed() -> void:
	if is_instance_valid(_console):
		_console.call("exit_roadshow_to_title")
