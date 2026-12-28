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

	return {"stage_btns": stage_btns}


static func refresh_stages(refs: Dictionary, current_path: String) -> void:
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
