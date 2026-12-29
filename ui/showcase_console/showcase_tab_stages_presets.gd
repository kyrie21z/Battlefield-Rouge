class_name ShowcaseTabStagesPresets
extends RefCounted
## Tab 5 (关卡与 Boss 瞬移) and Tab 6 (方案保存与复现) Crystal UI builders.


static func build_stages(console: Node, parent: Control) -> Dictionary:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 14)
	scroll.add_child(root)

	# Pinned Top Zone: 2-Stage Roadshow Demo Mode (Restrained Matte Obsidian Crystal)
	var roadshow_refs := _build_roadshow_pinned_zone(console, root)

	# Guarantee banner
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", CrystalStyle.make_recessed_stylebox(CrystalStyle.POSITIVE_SAGE, 14, 10, 2))
	root.add_child(banner)
	var banner_lbl := CrystalStyle.make_etched_label(
		"跨关完整保留保障：任意瞬移后均自动保留当前武器、形态、强化等级、重铸锤、全套祝福、敌人倍率与玩家辅助开关，绝不洗白，且不污染正式存档。",
		14, CrystalStyle.TEXT_PRIMARY, 600
	)
	banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner.add_child(banner_lbl)

	var stage_btns: Array[Dictionary] = []

	# Featured roadshow stages (top highlighted)
	var feat_box := _make_section(root, "路演主力推荐关卡（一键直达）", CrystalStyle.MUTED_BRONZE)
	var feat_row := HBoxContainer.new()
	feat_row.add_theme_constant_override("separation", 12)
	feat_box.add_child(feat_row)
	for entry in ShowcaseConfig.STAGE_ENTRIES:
		if str(entry.get("group", "")) != "featured":
			continue
		var btn := _make_stage_button(console, entry, true)
		btn.custom_minimum_size = Vector2(0.0, 74.0)
		feat_row.add_child(btn)
		stage_btns.append({"btn": btn, "entry": entry})

	# Hub & Tutorial
	var hub_box := _make_section(root, "核心大厅与教学靶场", CrystalStyle.PRIDE_CORE)
	var hub_row := HBoxContainer.new()
	hub_row.add_theme_constant_override("separation", 10)
	hub_box.add_child(hub_row)
	for entry in ShowcaseConfig.STAGE_ENTRIES:
		if str(entry.get("group", "")) != "hub":
			continue
		var btn := _make_stage_button(console, entry, false)
		hub_row.add_child(btn)
		stage_btns.append({"btn": btn, "entry": entry})

	# Four Realms Normal Stages
	var realm_box := _make_section(root, "四境常规战斗关卡（怠惰 / 恐惧 / 愤怒 / 悲伤 1·2）", CrystalStyle.COLD_SLATE_RIM)
	var realm_grid := GridContainer.new()
	realm_grid.columns = 4
	realm_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	realm_grid.add_theme_constant_override("h_separation", 10)
	realm_grid.add_theme_constant_override("v_separation", 8)
	realm_box.add_child(realm_grid)
	for entry in ShowcaseConfig.STAGE_ENTRIES:
		if str(entry.get("group", "")) != "realms":
			continue
		var btn := _make_stage_button(console, entry, false)
		realm_grid.add_child(btn)
		stage_btns.append({"btn": btn, "entry": entry})

	# Bosses (4 Sin Bosses + Final Pride Boss)
	var boss_box := _make_section(root, "四心魔首领战与终局傲慢 Boss", CrystalStyle.SIN_PALETTES[2]["core"])
	var boss_grid := GridContainer.new()
	boss_grid.columns = 3
	boss_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_grid.add_theme_constant_override("h_separation", 10)
	boss_grid.add_theme_constant_override("v_separation", 8)
	boss_box.add_child(boss_grid)
	for entry in ShowcaseConfig.STAGE_ENTRIES:
		if str(entry.get("group", "")) != "bosses":
			continue
		var btn := _make_stage_button(console, entry, true)
		boss_grid.add_child(btn)
		stage_btns.append({"btn": btn, "entry": entry})

	return {
		"stage_btns": stage_btns,
		"roadshow_status_lbl": roadshow_refs["status_lbl"],
		"roadshow_start_btn": roadshow_refs["start_btn"],
		"roadshow_stage1_btn": roadshow_refs["stage1_btn"],
		"roadshow_stage2_btn": roadshow_refs["stage2_btn"],
		"roadshow_exit_btn": roadshow_refs["exit_btn"],
	}


static func _build_roadshow_pinned_zone(console: Node, parent: Control) -> Dictionary:
	var panel := PanelContainer.new()
	panel.name = "RoadshowDemoPinnedZone"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := CrystalStyle.make_flat_stylebox(
		Color(0.036, 0.042, 0.056, 0.96), CrystalStyle.MUTED_BRONZE, 1, 16, 14, 2
	)
	box.border_width_left = 3
	box.shadow_size = 0
	panel.add_theme_stylebox_override("panel", box)
	parent.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	vbox.add_child(hdr_row)

	var title_lbl := CrystalStyle.make_etched_label("路演演示（2关连打）", 17, CrystalStyle.TEXT_PRIMARY, 800)
	hdr_row.add_child(title_lbl)

	var status_lbl := CrystalStyle.make_etched_label(
		"热键：F9 一键关 1 连打 · Ctrl+F9 直达关 2 Boss",
		13, CrystalStyle.MUTED_BRONZE_LIGHT, 600
	)
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hdr_row.add_child(status_lbl)

	var exit_btn := Button.new()
	exit_btn.name = "RoadshowExitBtn"
	exit_btn.text = "退出路演模式"
	exit_btn.custom_minimum_size = Vector2(124.0, 32.0)
	exit_btn.visible = false
	CrystalStyle.style_button(exit_btn, false, CrystalStyle.MUTED_SLATE_LIP, 13)
	exit_btn.pressed.connect(func(): console.call("exit_roadshow_mode", false))
	hdr_row.add_child(exit_btn)

	var desc_lbl := CrystalStyle.make_etched_label(
		"内置固化两套配装（不依赖本机 JSON · 零污染正式存档）：清完关 1 跳过选卡直开悬晶传送门，穿门自动满血切装进入关 2 恐惧首领；阵亡按 R 原地重开当前演示关。",
		13, CrystalStyle.TEXT_SECONDARY, 500
	)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(desc_lbl)

	var start_btn := Button.new()
	start_btn.name = "RoadshowStartChainBtn"
	start_btn.text = "▶ 启动路演演示（愤怒喷子 → 恐惧Boss手枪）"
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_btn.custom_minimum_size = Vector2(0.0, 50.0)
	CrystalStyle.style_button(start_btn, true, CrystalStyle.MUTED_BRONZE, 16)
	start_btn.pressed.connect(func(): console.call("start_roadshow_demo"))
	vbox.add_child(start_btn)

	var quick_row := HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 10)
	vbox.add_child(quick_row)

	var stage1_btn := Button.new()
	stage1_btn.name = "RoadshowStage1Btn"
	stage1_btn.text = "关 1 · 愤怒喷子\nwrath_1 · 8 赐福 · 敌血 1.4x"
	stage1_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage1_btn.custom_minimum_size = Vector2(0.0, 58.0)
	stage1_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	CrystalStyle.style_button(stage1_btn, false, CrystalStyle.SIN_PALETTES[2]["core"], 14)
	stage1_btn.pressed.connect(func(): console.call("start_roadshow_stage", 1))
	quick_row.add_child(stage1_btn)

	var stage2_btn := Button.new()
	stage2_btn.name = "RoadshowStage2Btn"
	stage2_btn.text = "关 2 · 恐惧Boss手枪\nfear_boss · 9 赐福 · 敌血 1.0x"
	stage2_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage2_btn.custom_minimum_size = Vector2(0.0, 58.0)
	stage2_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	CrystalStyle.style_button(stage2_btn, false, CrystalStyle.SIN_PALETTES[1]["core"], 14)
	stage2_btn.pressed.connect(func(): console.call("start_roadshow_stage", 2))
	quick_row.add_child(stage2_btn)

	return {
		"status_lbl": status_lbl,
		"start_btn": start_btn,
		"stage1_btn": stage1_btn,
		"stage2_btn": stage2_btn,
		"exit_btn": exit_btn,
	}


static func refresh_stages(refs: Dictionary, current_path: String, telemetry: Dictionary = {}) -> void:
	var roadshow_active := bool(telemetry.get("roadshow_active", false))
	var roadshow_stage := int(telemetry.get("roadshow_stage", 0))
	var status_lbl := refs.get("roadshow_status_lbl") as Label
	if is_instance_valid(status_lbl):
		status_lbl.text = str(telemetry.get("roadshow_status", "热键：F9 一键关 1 连打 · Ctrl+F9 直达关 2 Boss"))
	var exit_btn := refs.get("roadshow_exit_btn") as Button
	if is_instance_valid(exit_btn):
		exit_btn.visible = roadshow_active
	var stage1_btn := refs.get("roadshow_stage1_btn") as Button
	if is_instance_valid(stage1_btn):
		var s1_cur := roadshow_active and roadshow_stage == 1
		stage1_btn.text = "关 1 · 愤怒喷子%s\nwrath_1 · 8 赐福 · 敌血 1.4x" % ("  [进行中]" if s1_cur else "")
		CrystalStyle.style_button(stage1_btn, s1_cur, CrystalStyle.SIN_PALETTES[2]["core"], 14)
	var stage2_btn := refs.get("roadshow_stage2_btn") as Button
	if is_instance_valid(stage2_btn):
		var s2_cur := roadshow_active and roadshow_stage == 2
		stage2_btn.text = "关 2 · 恐惧Boss手枪%s\nfear_boss · 9 赐福 · 敌血 1.0x" % ("  [进行中]" if s2_cur else "")
		CrystalStyle.style_button(stage2_btn, s2_cur, CrystalStyle.SIN_PALETTES[1]["core"], 14)

	var list: Array = refs.get("stage_btns", [])
	for item in list:
		var btn := item["btn"] as Button
		var entry: Dictionary = item["entry"]
		var is_cur := (str(entry.get("path", "")) == current_path)
		var featured := str(entry.get("group", "")) == "featured"
		var accent := _stage_accent(entry)
		btn.text = "%s%s\n%s" % [
			str(entry.get("title", "")),
			"  [当前]" if is_cur else "",
			str(entry.get("subtitle", "")),
		]
		CrystalStyle.style_button(btn, is_cur or featured, accent, 15 if featured else 14)


static func build_presets(console: Node, parent: Control) -> Dictionary:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)
	parent.add_child(root)

	# Built-in roadshow demo quick launcher strip (also accessible from Tab 5 & F9/Ctrl+F9)
	var builtin_box := _make_section(root, "路演演示内置固化方案（随包内置 · F9 连打 / Ctrl+F9 关2）", CrystalStyle.MUTED_BRONZE)
	var builtin_row := HBoxContainer.new()
	builtin_row.add_theme_constant_override("separation", 10)
	builtin_box.add_child(builtin_row)

	var chain_btn := Button.new()
	chain_btn.text = "▶ 启动路演演示（愤怒喷子 → 恐惧Boss手枪）"
	chain_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chain_btn.custom_minimum_size = Vector2(0.0, 42.0)
	CrystalStyle.style_button(chain_btn, true, CrystalStyle.MUTED_BRONZE, 15)
	chain_btn.pressed.connect(func(): console.call("start_roadshow_demo"))
	builtin_row.add_child(chain_btn)

	var rs1_btn := Button.new()
	rs1_btn.text = "关 1 · 愤怒喷子"
	rs1_btn.custom_minimum_size = Vector2(152.0, 42.0)
	CrystalStyle.style_button(rs1_btn, false, CrystalStyle.SIN_PALETTES[2]["core"], 14)
	rs1_btn.pressed.connect(func(): console.call("start_roadshow_stage", 1))
	builtin_row.add_child(rs1_btn)

	var rs2_btn := Button.new()
	rs2_btn.text = "关 2 · 恐惧Boss手枪"
	rs2_btn.custom_minimum_size = Vector2(174.0, 42.0)
	CrystalStyle.style_button(rs2_btn, false, CrystalStyle.SIN_PALETTES[1]["core"], 14)
	rs2_btn.pressed.connect(func(): console.call("start_roadshow_stage", 2))
	builtin_row.add_child(rs2_btn)

	# Save current configuration bar
	var save_box := _make_section(root, "保存当前完整搭配到独立方案文件（user://showcase_presets.json · 与正式存档物理隔离）", CrystalStyle.MUTED_BRONZE)
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 10)
	save_box.add_child(save_row)

	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "输入路演方案名称（如：加特林熔流-愤怒1关）…"
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.custom_minimum_size = Vector2(280.0, 40.0)
	ShowcaseTabBoons._style_line_edit(name_edit)
	save_row.add_child(name_edit)

	var save_btn := Button.new()
	save_btn.text = "保存当前方案"
	save_btn.custom_minimum_size = Vector2(148.0, 40.0)
	CrystalStyle.style_button(save_btn, true, CrystalStyle.MUTED_BRONZE, 15)
	save_btn.pressed.connect(func():
		var pname := name_edit.text.strip_edges()
		if pname.is_empty():
			pname = "路演方案-%s" % str(Time.get_datetime_string_from_system()).substr(11, 8).replace(":", "")
		console.call("save_named_preset", pname)
		name_edit.text = ""
	)
	save_row.add_child(save_btn)

	# Clipboard import/export row
	var clip_box := _make_section(root, "剪贴板方案分享（队友间互发 JSON 一键复现）", CrystalStyle.PRIDE_CORE)
	var clip_row := HBoxContainer.new()
	clip_row.add_theme_constant_override("separation", 10)
	clip_box.add_child(clip_row)

	var copy_btn := Button.new()
	copy_btn.text = "复制当前方案 JSON 到剪贴板"
	copy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy_btn.custom_minimum_size = Vector2(0.0, 42.0)
	CrystalStyle.style_button(copy_btn, true, CrystalStyle.PRIDE_CORE, 15)
	copy_btn.pressed.connect(func(): console.call("copy_config_to_clipboard"))
	clip_row.add_child(copy_btn)

	var paste_apply_btn := Button.new()
	paste_apply_btn.text = "从剪贴板导入（仅套用配装）"
	paste_apply_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paste_apply_btn.custom_minimum_size = Vector2(0.0, 42.0)
	CrystalStyle.style_button(paste_apply_btn, false, CrystalStyle.POSITIVE_SAGE, 15)
	paste_apply_btn.pressed.connect(func(): console.call("import_config_from_clipboard", false))
	clip_row.add_child(paste_apply_btn)

	var paste_jump_btn := Button.new()
	paste_jump_btn.text = "从剪贴板导入并直进关卡"
	paste_jump_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paste_jump_btn.custom_minimum_size = Vector2(0.0, 42.0)
	CrystalStyle.style_button(paste_jump_btn, true, CrystalStyle.POSITIVE_SAGE, 15)
	paste_jump_btn.pressed.connect(func(): console.call("import_config_from_clipboard", true))
	clip_row.add_child(paste_jump_btn)

	# Saved presets list
	var list_section := _make_section(root, "已保存方案列表", CrystalStyle.COLD_SLATE_RIM)
	list_section.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL

	var empty_lbl := CrystalStyle.make_etched_label("暂无已保存方案。调好搭配后在上方命名保存即可随时一键复现。", 14, CrystalStyle.TEXT_SECONDARY, 500)
	list_section.add_child(empty_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_section.add_child(scroll)

	var preset_list := VBoxContainer.new()
	preset_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_list.add_theme_constant_override("separation", 8)
	scroll.add_child(preset_list)

	return {
		"name_edit": name_edit,
		"empty_lbl": empty_lbl,
		"preset_list": preset_list,
	}


static func refresh_presets(refs: Dictionary, console: Node, presets: Array[Dictionary]) -> void:
	var list_box := refs["preset_list"] as VBoxContainer
	for child in list_box.get_children():
		child.queue_free()
	var empty_lbl := refs["empty_lbl"] as Label
	empty_lbl.visible = presets.is_empty()

	for row in presets:
		var pname := str(row.get("name", ""))
		var cfg := ShowcaseConfig.from_dict(row.get("config", {}))
		var wspec := WeaponCatalog.get_spec(cfg.weapon_id)
		var aspec := WeaponAspectCatalog.get_spec(cfg.aspect_id)
		var st_entry := ShowcaseConfig.stage_entry_for_path(cfg.stage_path)
		var st_title := str(st_entry.get("title", cfg.stage_path.get_file()))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := CrystalStyle.make_flat_stylebox(CrystalStyle.OBSIDIAN_DEEP, CrystalStyle.MUTED_SLATE_LIP, 1, 14, 10, 2)
		style.border_width_left = 3
		style.border_color = CrystalStyle.MUTED_BRONZE
		style.shadow_size = 0
		card.add_theme_stylebox_override("panel", style)
		list_box.add_child(card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		hbox.add_child(info)

		info.add_child(CrystalStyle.make_etched_label(pname, 16, CrystalStyle.TEXT_PRIMARY, 700))
		var detail := "关卡：%s  |  武器：%s Lv%d (%s)  |  锤：%d  |  祝福：%d  |  敌血 %.1fx" % [
			st_title,
			wspec.display_name if wspec != null else cfg.weapon_id,
			cfg.weapon_level,
			aspec.display_name if aspec != null else cfg.aspect_id,
			cfg.hammers.size(),
			cfg.boons.size(),
			cfg.enemy_hp_mult,
		]
		info.add_child(CrystalStyle.make_etched_label(detail, 13, CrystalStyle.TEXT_SECONDARY, 500))

		var apply_btn := Button.new()
		apply_btn.text = "仅套用配装"
		apply_btn.custom_minimum_size = Vector2(108.0, 36.0)
		CrystalStyle.style_button(apply_btn, false, CrystalStyle.MUTED_BRONZE, 14)
		apply_btn.pressed.connect(func(): console.call("load_named_preset", pname, false))
		hbox.add_child(apply_btn)

		var jump_btn := Button.new()
		jump_btn.text = "载入并进关"
		jump_btn.custom_minimum_size = Vector2(114.0, 36.0)
		CrystalStyle.style_button(jump_btn, true, CrystalStyle.POSITIVE_SAGE, 14)
		jump_btn.pressed.connect(func(): console.call("load_named_preset", pname, true))
		hbox.add_child(jump_btn)

		var del_btn := Button.new()
		del_btn.text = "删除"
		del_btn.custom_minimum_size = Vector2(68.0, 36.0)
		CrystalStyle.style_button(del_btn, false, CrystalStyle.WARNING_CRIMSON, 14)
		del_btn.pressed.connect(func(): console.call("delete_named_preset", pname))
		hbox.add_child(del_btn)


static func _make_stage_button(console: Node, entry: Dictionary, primary: bool) -> Button:
	var btn := Button.new()
	btn.text = "%s\n%s" % [str(entry.get("title", "")), str(entry.get("subtitle", ""))]
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0.0, 62.0)
	CrystalStyle.style_button(btn, primary, _stage_accent(entry), 14)
	var target_path := str(entry.get("path", ""))
	var pride_boss := bool(entry.get("is_pride_boss", false))
	btn.pressed.connect(func(): console.call("teleport_to_stage", target_path, pride_boss))
	return btn


static func _stage_accent(entry: Dictionary) -> Color:
	var sin_idx := int(entry.get("sin", 4))
	if sin_idx >= 0 and sin_idx < CrystalStyle.SIN_PALETTES.size():
		return CrystalStyle.SIN_PALETTES[sin_idx]["core"]
	return CrystalStyle.PRIDE_CORE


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
