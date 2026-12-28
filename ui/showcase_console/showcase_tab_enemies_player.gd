class_name ShowcaseTabEnemiesPlayer
extends RefCounted
## Tab 3 (敌人与强度调控) and Tab 4 (玩家状态与演示辅助) Crystal UI builders.


static func build_enemies(console: Node, parent: Control) -> Dictionary:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 14)
	scroll.add_child(root)

	# Live battlefield telemetry strip
	var tele_box := _make_section(root, "战场实时监测（调控同时作用于场上存活敌人 + 后续新刷敌人）", CrystalStyle.SIN_PALETTES[2]["core"])
	var tele_lbl := CrystalStyle.make_etched_label("当前场景：--", 15, CrystalStyle.MUTED_BRONZE_LIGHT, 600)
	tele_box.add_child(tele_lbl)

	# Multipliers section
	var tune_box := _make_section(root, "全局敌人强度实时滑条", CrystalStyle.MUTED_BRONZE)
	var hp_row := _add_slider_row(
		tune_box,
		"敌人血量倍率",
		"等比缩放当前存活敌人血量/上限，以及后续生成的新敌人",
		0.1, 5.0, 0.05, 1.0,
		func(v: float): console.call("set_enemy_hp_mult", v)
	)
	var dmg_row := _add_slider_row(
		tune_box,
		"敌人攻击伤害倍率",
		"实时缩放敌方子弹、近战、射线与首领技能对玩家造成的伤害（0.0x 可零伤试刀）",
		0.0, 3.0, 0.05, 1.0,
		func(v: float): console.call("set_enemy_damage_mult", v)
	)
	var spd_row := _add_slider_row(
		tune_box,
		"敌人移速 / 攻速倍率",
		"实时调节敌人移动、攻击前摇与射击节拍",
		0.25, 2.0, 0.05, 1.0,
		func(v: float): console.call("set_enemy_speed_mult", v)
	)

	var reset_row := HBoxContainer.new()
	reset_row.add_theme_constant_override("separation", 10)
	tune_box.add_child(reset_row)
	var reset_btn := Button.new()
	reset_btn.text = "重置三项倍率为 1.00x"
	CrystalStyle.style_button(reset_btn, false, CrystalStyle.COLD_SLATE_RIM, 14)
	reset_btn.pressed.connect(func():
		console.call("set_enemy_hp_mult", 1.0)
		console.call("set_enemy_damage_mult", 1.0)
		console.call("set_enemy_speed_mult", 1.0)
	)
	reset_row.add_child(reset_btn)

	# Battlefield quick actions
	var cmd_box := _make_section(root, "战场调控快捷指令", CrystalStyle.SIN_PALETTES[1]["core"])
	var cmd_grid := GridContainer.new()
	cmd_grid.columns = 2
	cmd_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cmd_grid.add_theme_constant_override("h_separation", 12)
	cmd_grid.add_theme_constant_override("v_separation", 10)
	cmd_box.add_child(cmd_grid)

	var freeze_btn := Button.new()
	freeze_btn.text = "冻结敌人 AI（木桩测试模式）"
	freeze_btn.custom_minimum_size = Vector2(0.0, 52.0)
	freeze_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	freeze_btn.toggle_mode = true
	CrystalStyle.style_button(freeze_btn, false, CrystalStyle.SIN_PALETTES[3]["core"], 15)
	freeze_btn.pressed.connect(func(): console.call("toggle_freeze_enemies"))
	cmd_grid.add_child(freeze_btn)

	var clear_btn := Button.new()
	clear_btn.text = "一键清空场上敌人（触发清场顿挫）"
	clear_btn.custom_minimum_size = Vector2(0.0, 52.0)
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CrystalStyle.style_button(clear_btn, true, CrystalStyle.WARNING_CRIMSON, 15)
	clear_btn.pressed.connect(func(): console.call("clear_enemies"))
	cmd_grid.add_child(clear_btn)

	var reset_room_btn := Button.new()
	reset_room_btn.text = "重置当前房间战斗（保留全套配装与祝福）"
	reset_room_btn.custom_minimum_size = Vector2(0.0, 52.0)
	reset_room_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CrystalStyle.style_button(reset_room_btn, true, CrystalStyle.MUTED_BRONZE, 15)
	reset_room_btn.pressed.connect(func(): console.call("reset_current_room"))
	cmd_grid.add_child(reset_room_btn)

	var spawn_pair := HBoxContainer.new()
	spawn_pair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spawn_pair.add_theme_constant_override("separation", 10)
	cmd_grid.add_child(spawn_pair)

	var dummy_btn := Button.new()
	dummy_btn.text = "刷出 1 名测试敌"
	dummy_btn.custom_minimum_size = Vector2(0.0, 52.0)
	dummy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CrystalStyle.style_button(dummy_btn, false, CrystalStyle.POSITIVE_SAGE, 15)
	dummy_btn.pressed.connect(func(): console.call("spawn_test_enemy"))
	spawn_pair.add_child(dummy_btn)

	var wave_btn := Button.new()
	wave_btn.text = "补刷 1 波敌人"
	wave_btn.custom_minimum_size = Vector2(0.0, 52.0)
	wave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CrystalStyle.style_button(wave_btn, true, CrystalStyle.POSITIVE_SAGE, 15)
	wave_btn.pressed.connect(func(): console.call("spawn_extra_wave"))
	spawn_pair.add_child(wave_btn)

	return {
		"tele_lbl": tele_lbl,
		"hp_slider": hp_row["slider"],
		"hp_val": hp_row["value_lbl"],
		"dmg_slider": dmg_row["slider"],
		"dmg_val": dmg_row["value_lbl"],
		"spd_slider": spd_row["slider"],
		"spd_val": spd_row["value_lbl"],
		"freeze_btn": freeze_btn,
	}


static func refresh_enemies(refs: Dictionary, config: ShowcaseConfig, telemetry: Dictionary) -> void:
	(refs["tele_lbl"] as Label).text = "存活敌人：%d   |   当前波次：%s   |   AI 状态：%s" % [
		int(telemetry.get("living_enemies", 0)),
		str(telemetry.get("wave_text", "--")),
		"已冻结（木桩模式）" if config.enemies_frozen else "正常索敌交战",
	]
	_sync_slider(refs["hp_slider"] as HSlider, refs["hp_val"] as Label, config.enemy_hp_mult)
	_sync_slider(refs["dmg_slider"] as HSlider, refs["dmg_val"] as Label, config.enemy_damage_mult)
	_sync_slider(refs["spd_slider"] as HSlider, refs["spd_val"] as Label, config.enemy_speed_mult)

	var freeze_btn := refs["freeze_btn"] as Button
	freeze_btn.set_pressed_no_signal(config.enemies_frozen)
	freeze_btn.text = "恢复敌人 AI（当前已冻结）" if config.enemies_frozen else "冻结敌人 AI（木桩测试模式）"
	CrystalStyle.style_button(
		freeze_btn,
		config.enemies_frozen,
		CrystalStyle.SIN_PALETTES[3]["core"],
		15
	)


static func build_player(console: Node, parent: Control) -> Dictionary:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 14)
	scroll.add_child(root)

	var status_box := _make_section(root, "玩家运行态监测", CrystalStyle.POSITIVE_SAGE)
	var status_lbl := CrystalStyle.make_etched_label("生命：--   |   护盾：--   |   弹药：--", 15, CrystalStyle.MUTED_BRONZE_LIGHT, 600)
	status_box.add_child(status_lbl)

	# 5 assist switches
	var toggle_box := _make_section(root, "演示辅助开关（关闭控制台后即时生效，跨关保留）", CrystalStyle.MUTED_BRONZE)
	var toggle_grid := GridContainer.new()
	toggle_grid.columns = 2
	toggle_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle_grid.add_theme_constant_override("h_separation", 12)
	toggle_grid.add_theme_constant_override("v_separation", 8)
	toggle_box.add_child(toggle_grid)

	var god_chk := _add_toggle_card(
		toggle_grid, "无敌模式（God Mode）", "免疫一切敌方攻击、真伤与环境坠落",
		func(v: bool): console.call("set_god_mode", v)
	)
	var lock1_chk := _add_toggle_card(
		toggle_grid, "锁 1 血防暴毙", "保留受击反馈、屏幕震动与血条波动，但生命永不低于 1",
		func(v: bool): console.call("set_lock_one_hp", v)
	)
	var ammo_chk := _add_toggle_card(
		toggle_grid, "无限弹药 & 零过热", "所有枪械不消耗弹药，加特林与激光永不触发过热锁定",
		func(v: bool): console.call("set_infinite_ammo_zero_heat", v)
	)
	var cd_chk := _add_toggle_card(
		toggle_grid, "技能零冷却", "无限冲刺充能 + 无限 C 键心智脉冲（含棱镜独立脉冲）",
		func(v: bool): console.call("set_zero_cooldowns", v)
	)
	var hud_chk := _add_toggle_card(
		toggle_grid, "隐藏战斗 HUD（纯享录屏模式）", "一键隐藏血条/准星/武器栏，适合无 UI 路演录制",
		func(v: bool): console.call("set_hide_hud", v)
	)

	# 2 sliders
	var slider_box := _make_section(root, "输出与演出流速调节", CrystalStyle.PRIDE_CORE)
	var pdmg_row := _add_slider_row(
		slider_box,
		"玩家伤害倍率",
		"全局缩放枪械、近战、心智脉冲与赐福特效对敌人的实际伤害",
		0.25, 10.0, 0.25, 1.0,
		func(v: float): console.call("set_player_damage_mult", v)
	)
	var ts_row := _add_slider_row(
		slider_box,
		"全局时间流速（Time Scale）",
		"慢动作观赏粒子特效与碎裂演出，或加速演示节奏（自动礼让清场顿挫）",
		0.20, 1.50, 0.05, 1.0,
		func(v: float): console.call("set_time_scale", v)
	)

	# 2 quick buttons
	var quick_box := _make_section(root, "即时补给", CrystalStyle.POSITIVE_SAGE)
	var quick_row := HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 12)
	quick_box.add_child(quick_row)

	var heal_btn := Button.new()
	heal_btn.text = "回满生命与护盾"
	heal_btn.custom_minimum_size = Vector2(0.0, 48.0)
	heal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CrystalStyle.style_button(heal_btn, true, CrystalStyle.POSITIVE_SAGE, 15)
	heal_btn.pressed.connect(func(): console.call("heal_player_full"))
	quick_row.add_child(heal_btn)

	var refill_btn := Button.new()
	refill_btn.text = "补满弹药与充能"
	refill_btn.custom_minimum_size = Vector2(0.0, 48.0)
	refill_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CrystalStyle.style_button(refill_btn, true, CrystalStyle.MUTED_BRONZE, 15)
	refill_btn.pressed.connect(func(): console.call("refill_ammo_and_charges"))
	quick_row.add_child(refill_btn)

	var reset_btn := Button.new()
	reset_btn.text = "恢复默认 1.0x 伤害与流速"
	reset_btn.custom_minimum_size = Vector2(0.0, 48.0)
	CrystalStyle.style_button(reset_btn, false, CrystalStyle.COLD_SLATE_RIM, 14)
	reset_btn.pressed.connect(func():
		console.call("set_player_damage_mult", 1.0)
		console.call("set_time_scale", 1.0)
	)
	quick_row.add_child(reset_btn)

	return {
		"status_lbl": status_lbl,
		"god_chk": god_chk,
		"lock1_chk": lock1_chk,
		"ammo_chk": ammo_chk,
		"cd_chk": cd_chk,
		"hud_chk": hud_chk,
		"pdmg_slider": pdmg_row["slider"],
		"pdmg_val": pdmg_row["value_lbl"],
		"ts_slider": ts_row["slider"],
		"ts_val": ts_row["value_lbl"],
	}


static func refresh_player(refs: Dictionary, config: ShowcaseConfig, telemetry: Dictionary) -> void:
	(refs["status_lbl"] as Label).text = "生命：%s   |   护盾：%s   |   弹药：%s" % [
		str(telemetry.get("hp_text", "--")),
		str(telemetry.get("shield_text", "--")),
		str(telemetry.get("ammo_text", "--")),
	]
	(refs["god_chk"] as CheckButton).set_pressed_no_signal(config.god_mode)
	(refs["lock1_chk"] as CheckButton).set_pressed_no_signal(config.lock_one_hp)
	(refs["ammo_chk"] as CheckButton).set_pressed_no_signal(config.infinite_ammo_zero_heat)
	(refs["cd_chk"] as CheckButton).set_pressed_no_signal(config.zero_cooldowns)
	(refs["hud_chk"] as CheckButton).set_pressed_no_signal(config.hide_hud)
	_sync_slider(refs["pdmg_slider"] as HSlider, refs["pdmg_val"] as Label, config.player_damage_mult)
	_sync_slider(refs["ts_slider"] as HSlider, refs["ts_val"] as Label, config.time_scale)


static func _make_section(parent: Control, title: String, accent: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", CrystalStyle.make_recessed_stylebox(accent, 14, 12, 2))
	parent.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	vbox.add_child(CrystalStyle.make_etched_label(title, 16, CrystalStyle.TEXT_PRIMARY, 700))
	return vbox


static func _add_slider_row(
		parent: Control,
		title: String,
		desc: String,
		min_v: float,
		max_v: float,
		step_v: float,
		default_v: float,
		on_change: Callable) -> Dictionary:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := CrystalStyle.make_flat_stylebox(CrystalStyle.OBSIDIAN_DEEP, Color(CrystalStyle.MUTED_SLATE_LIP, 0.55), 1, 12, 8, 2)
	style.shadow_size = 0
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	var title_lbl := CrystalStyle.make_etched_label(title, 15, CrystalStyle.TEXT_PRIMARY, 700)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_lbl)

	var value_lbl := CrystalStyle.make_etched_label("%.2fx" % default_v, 16, CrystalStyle.MUTED_BRONZE_LIGHT, 700, true)
	value_lbl.custom_minimum_size = Vector2(84.0, 0.0)
	value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(value_lbl)

	var desc_lbl := CrystalStyle.make_etched_label(desc, 13, CrystalStyle.TEXT_SECONDARY, 400)
	vbox.add_child(desc_lbl)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = default_v
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0.0, 26.0)
	slider.value_changed.connect(func(v: float):
		value_lbl.text = "%.2fx" % v
		on_change.call(v)
	)
	vbox.add_child(slider)

	return {"slider": slider, "value_lbl": value_lbl}


static func _add_toggle_card(parent: Control, title: String, desc: String, on_toggle: Callable) -> CheckButton:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := CrystalStyle.make_flat_stylebox(CrystalStyle.OBSIDIAN_DEEP, Color(CrystalStyle.MUTED_SLATE_LIP, 0.65), 1, 12, 8, 2)
	style.shadow_size = 0
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	card.add_child(vbox)

	var chk := CheckButton.new()
	chk.text = title
	chk.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chk.toggled.connect(on_toggle)
	vbox.add_child(chk)

	var desc_lbl := CrystalStyle.make_etched_label(desc, 13, CrystalStyle.TEXT_SECONDARY, 400)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(desc_lbl)
	return chk


static func _sync_slider(slider: HSlider, value_lbl: Label, val: float) -> void:
	slider.set_value_no_signal(val)
	value_lbl.text = "%.2fx" % val
