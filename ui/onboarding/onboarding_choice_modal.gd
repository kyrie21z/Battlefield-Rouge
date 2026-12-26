class_name OnboardingChoiceModal
extends CanvasLayer
## Minimal Ultra-1 Crystal two-choice entry overlay shown on START / RESET:
## lets the player opt into the non-blocking onboarding tutorial or jump
## straight into the game with zero interruption.

signal choice_selected(enable_tutorial: bool)
signal cancelled

## Mirrors PauseMenu.allow_headless: keeps legacy headless boot tests from
## blocking on interactive prompts unless explicitly opted in.
static var allow_in_headless := false

var reduced_motion := false
var tutorial_button: Button
var direct_button: Button
var cancel_button: Button

var _root: Control
var _scrim: ColorRect
var _panel: PanelContainer
var _motion: CrystalModalMotion
var _resolved := false


static func should_prompt() -> bool:
	return DisplayServer.get_name() != "headless" or allow_in_headless


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	CrystalStyle.ensure_back_buffer_copy(self, 0)

	_root = Control.new()
	_root.name = "OnboardingChoiceRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	CrystalStyle.apply_theme(_root)
	add_child(_root)

	_scrim = ColorRect.new()
	_scrim.name = "Scrim"
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = CrystalStyle.MODAL_SCRIM
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "ChoiceSlab"
	_panel.custom_minimum_size = Vector2(760, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	CrystalStyle.attach_crystal_slab(_panel, {
		"cuts": Vector4(16.0, 6.0, 16.0, 6.0),
		"bevel_width": 5.5,
		"shadow_pad": 20.0,
		"accent": CrystalStyle.MUTED_BRONZE,
		"use_card_depth": false,
		"accent_inlay_width": 0.0,
		"inner_groove_alpha": 0.34,
		"pad_left": 32.0,
		"pad_right": 32.0,
		"pad_top": 26.0,
		"pad_bottom": 24.0,
	})
	center.add_child(_panel)
	CrystalModalOrnaments.attach_frame(_panel, {"corner_scale": 0.85})

	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 18)
	_panel.add_child(shell)

	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 5)
	shell.add_child(header)

	var eyebrow := CrystalStyle.make_eyebrow("MIND FREAK   //   ENTRY PROTOCOL", CrystalStyle.MUTED_BRONZE, 11)
	eyebrow.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header.add_child(eyebrow)

	var title := CrystalStyle.make_etched_label("选择启程方式", 28, CrystalStyle.TEXT_PRIMARY, 800, false, 3)
	header.add_child(title)

	var subtitle := CrystalStyle.make_etched_label(
		"新手教程已独立为 5 步专属 3D 演练场：在静滞大厅拿起武器穿门即练，正篇战斗全程无干扰字幕。",
		14, CrystalStyle.TEXT_SECONDARY, 500, false, 1
	)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(subtitle)

	shell.add_child(CrystalStyle.make_divider(CrystalStyle.DIVIDER_SLATE, 1))

	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 18)
	shell.add_child(cards)

	tutorial_button = _build_option_card(
		cards,
		"TutorialOption",
		"RECOMMENDED · 专属 3D 演练场",
		"参加新手教程",
		"开场后先到静滞大厅拿起武器，穿门进入 5 步专属演练场（单怪射击 / Shift 无敌闪避 / 挥刀与技能 / 四大核心演示），不死保护且随时可按 F8 跳过。",
		CrystalStyle.MUTED_BRONZE,
		true
	)
	tutorial_button.pressed.connect(_choose.bind(true))

	direct_button = _build_option_card(
		cards,
		"DirectOption",
		"DIRECT ENTRY · 纯粹战斗开局",
		"直接开始游戏",
		"跳过教学演练场，直接投入正篇纯粹战斗；门前/球前简洁大白话副标与 Tab 构筑按键速查仍随时可用。",
		CrystalStyle.COLD_SLATE_RIM,
		false
	)
	direct_button.pressed.connect(_choose.bind(false))

	shell.add_child(CrystalStyle.make_divider(CrystalStyle.DIVIDER_SLATE, 1))

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 12)
	shell.add_child(footer)

	var foot_note := CrystalStyle.make_etched_label(
		"按 Enter 确认聚焦项  ·  ESC 返回标题页",
		12, CrystalStyle.TEXT_MUTED, 600, false, 1
	)
	foot_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(foot_note)

	cancel_button = Button.new()
	cancel_button.name = "CancelButton"
	cancel_button.text = "返回标题  ·  ESC"
	cancel_button.custom_minimum_size = Vector2(168, 38)
	CrystalStyle.style_button(cancel_button, false, CrystalStyle.COLD_SLATE_RIM, 14)
	cancel_button.pressed.connect(_cancel)
	footer.add_child(cancel_button)

	_motion = CrystalModalMotion.create(_root, _scrim, _panel, {
		"animate_in_headless": false,
		"reduced_motion": reduced_motion,
	})
	if _motion != null and not reduced_motion:
		_motion.play_open()
	tutorial_button.grab_focus()


func _build_option_card(
	parent: Control,
	card_name: String,
	eyebrow_text: String,
	cta_text: String,
	desc_text: String,
	accent: Color,
	primary: bool
) -> Button:
	var frame := PanelContainer.new()
	frame.name = card_name + "Card"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CrystalStyle.attach_crystal_card(frame, accent, {
		"cuts": Vector4(10.0, 4.0, 10.0, 4.0),
		"bevel_width": 4.5,
		"shadow_pad": 10.0,
		"accent_inlay_width": 3.0 if primary else 1.5,
		"pad_left": 18.0,
		"pad_right": 18.0,
		"pad_top": 16.0,
		"pad_bottom": 16.0,
	})
	parent.add_child(frame)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	frame.add_child(col)

	var badge := CrystalStyle.make_eyebrow(eyebrow_text, accent if primary else CrystalStyle.TEXT_SECONDARY, 10)
	col.add_child(badge)

	var heading := CrystalStyle.make_etched_label(cta_text, 22, CrystalStyle.TEXT_PRIMARY, 800, false, 2)
	col.add_child(heading)

	var desc := CrystalStyle.make_etched_label(desc_text, 13, CrystalStyle.TEXT_SECONDARY, 500, false, 1)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.custom_minimum_size = Vector2(280, 62)
	col.add_child(desc)

	var btn := Button.new()
	btn.name = card_name
	btn.text = cta_text
	btn.custom_minimum_size = Vector2(0, 44)
	CrystalStyle.style_button(btn, primary, accent, 16)
	col.add_child(btn)
	return btn


func _input(event: InputEvent) -> void:
	if _resolved:
		return
	if event.is_action_pressed("pause") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		_cancel()


func _choose(enable_tutorial: bool) -> void:
	if _resolved:
		return
	_resolved = true
	choice_selected.emit(enable_tutorial)
	queue_free()


func _cancel() -> void:
	if _resolved:
		return
	_resolved = true
	cancelled.emit()
	queue_free()
