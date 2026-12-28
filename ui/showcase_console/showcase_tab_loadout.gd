class_name ShowcaseTabLoadout
extends RefCounted
## Tab 1: 武器与装备（Weapon / Aspect / Lv1-5 / Hammers / Melee / Keepsake）.
## Pure Crystal obsidian UI builder delegating state mutations back to ShowcaseConsole.


static func build(console: Node, parent: Control) -> Dictionary:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 14)
	scroll.add_child(root)

	# Row 1: Primary weapon + level selector
	var weapon_section := _make_section(root, "主武器实时热切换（即刻刷新第一视角模型、弹药与 HUD）", CrystalStyle.MUTED_BRONZE)
	var weapon_grid := HBoxContainer.new()
	weapon_grid.add_theme_constant_override("separation", 10)
	weapon_section.add_child(weapon_grid)

	var weapon_btns := {}
	for wid in WeaponCatalog.IDS:
		var spec := WeaponCatalog.get_spec(wid)
		var btn := Button.new()
		var short_sum := spec.summary.replace("\n", " ").strip_edges()
		if short_sum.length() > 24:
			short_sum = short_sum.substr(0, 22) + "…"
		btn.text = "%s\n%s" % [spec.display_name, short_sum]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 68.0)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.toggle_mode = true
		CrystalStyle.style_button(btn, false, CrystalStyle.MUTED_BRONZE, 14)
		btn.pressed.connect(func(): console.call("set_weapon", wid))
		weapon_grid.add_child(btn)
		weapon_btns[wid] = btn

	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 8)
	weapon_section.add_child(level_row)
	var lv_lbl := CrystalStyle.make_etched_label("武器强化等级：", 15, CrystalStyle.TEXT_SECONDARY, 600)
	level_row.add_child(lv_lbl)
	var level_btns: Array[Button] = []
	for lv in range(WeaponCatalog.MIN_LEVEL, WeaponCatalog.MAX_LEVEL + 1):
		var btn := Button.new()
		btn.text = "Lv%d" % lv
		btn.custom_minimum_size = Vector2(72.0, 36.0)
		btn.toggle_mode = true
		CrystalStyle.style_button(btn, false, CrystalStyle.MUTED_BRONZE, 15)
		btn.pressed.connect(func(): console.call("set_weapon_level", lv))
		level_row.add_child(btn)
		level_btns.append(btn)
	var level_summary := CrystalStyle.make_etched_label("", 14, CrystalStyle.MUTED_BRONZE_LIGHT, 500)
	level_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level_row.add_child(level_summary)

	# Row 2: Weapon Aspect (3 forms) + Aspect Rank
	var aspect_section := _make_section(root, "武器形态（WeaponAspectCatalog · 3 种形态）", CrystalStyle.PRIDE_CORE)
	var aspect_box := HBoxContainer.new()
	aspect_box.add_theme_constant_override("separation", 10)
	aspect_section.add_child(aspect_box)

	var aspect_rank_row := HBoxContainer.new()
	aspect_rank_row.add_theme_constant_override("separation", 8)
	aspect_section.add_child(aspect_rank_row)
	aspect_rank_row.add_child(CrystalStyle.make_etched_label("形态阶级：", 15, CrystalStyle.TEXT_SECONDARY, 600))
	var aspect_rank_btns: Array[Button] = []
	for rank in range(WeaponAspectCatalog.MIN_RANK, WeaponAspectCatalog.MAX_RANK + 1):
		var btn := Button.new()
		btn.text = "阶 %d" % rank
		btn.custom_minimum_size = Vector2(76.0, 34.0)
		btn.toggle_mode = true
		CrystalStyle.style_button(btn, false, CrystalStyle.PRIDE_CORE, 15)
		btn.pressed.connect(func(): console.call("set_aspect_rank", rank))
		aspect_rank_row.add_child(btn)
		aspect_rank_btns.append(btn)
	var aspect_desc := CrystalStyle.make_etched_label("", 14, CrystalStyle.TEXT_SECONDARY, 500)
	aspect_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aspect_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aspect_rank_row.add_child(aspect_desc)

	# Row 3: Cognitive Reforge Hammers
	var hammer_section := _make_section(root, "认知重铸锤（WeaponHammerCatalog · 默认最多 2 把且遵守互斥）", CrystalStyle.SIN_PALETTES[2]["core"])
	var hammer_hdr := HBoxContainer.new()
	hammer_hdr.add_theme_constant_override("separation", 12)
	hammer_section.add_child(hammer_hdr)
	var unrestricted_chk := CheckButton.new()
	unrestricted_chk.text = "解除重铸锤上限 / 互斥（自由实验）"
	unrestricted_chk.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	unrestricted_chk.toggled.connect(func(pressed: bool): console.call("set_unrestricted_hammers", pressed))
	hammer_hdr.add_child(unrestricted_chk)
	var hammer_count_lbl := CrystalStyle.make_etched_label("已装备：0 / 2", 14, CrystalStyle.MUTED_BRONZE_LIGHT, 600)
	hammer_count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hammer_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hammer_hdr.add_child(hammer_count_lbl)

	var hammer_grid := GridContainer.new()
	hammer_grid.columns = 2
	hammer_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hammer_grid.add_theme_constant_override("h_separation", 10)
	hammer_grid.add_theme_constant_override("v_separation", 8)
	hammer_section.add_child(hammer_grid)

	# Row 4: Melee & Keepsake
	var lower_row := HBoxContainer.new()
	lower_row.add_theme_constant_override("separation", 12)
	root.add_child(lower_row)

	var melee_section := _make_section(lower_row, "近战武器", CrystalStyle.COLD_SLATE_RIM)
	melee_section.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	melee_section.get_parent().size_flags_stretch_ratio = 0.34
	var melee_btns := {}
	for m in ShowcaseConfig.MELEE_OPTIONS:
		var mid := str(m["id"])
		var btn := Button.new()
		btn.text = "%s — %s" % [str(m["name"]), str(m["summary"])]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0.0, 56.0)
		btn.toggle_mode = true
		CrystalStyle.style_button(btn, true, CrystalStyle.COLD_SLATE_RIM, 14)
		btn.pressed.connect(func(): console.call("set_melee", mid))
		melee_section.add_child(btn)
		melee_btns[mid] = btn

	var ks_section := _make_section(lower_row, "心锚信物（KeepsakeCatalog）", CrystalStyle.DUAL_BRONZE_CORE)
	ks_section.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ks_section.get_parent().size_flags_stretch_ratio = 0.66
	var ks_rank_row := HBoxContainer.new()
	ks_rank_row.add_theme_constant_override("separation", 8)
	ks_section.add_child(ks_rank_row)
	ks_rank_row.add_child(CrystalStyle.make_etched_label("信物星级：", 14, CrystalStyle.TEXT_SECONDARY, 600))
	var ks_rank_btns: Array[Button] = []
	for rank in range(KeepsakeCatalog.MIN_RANK, KeepsakeCatalog.MAX_RANK + 1):
		var btn := Button.new()
		btn.text = KeepsakeCatalog.stars_text(rank)
		btn.custom_minimum_size = Vector2(68.0, 32.0)
		btn.toggle_mode = true
		CrystalStyle.style_button(btn, false, CrystalStyle.DUAL_BRONZE_CORE, 14)
		btn.pressed.connect(func(): console.call("set_keepsake_rank", rank))
		ks_rank_row.add_child(btn)
		ks_rank_btns.append(btn)
	var ks_desc := CrystalStyle.make_etched_label("", 13, CrystalStyle.TEXT_SECONDARY, 500)
	ks_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ks_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ks_rank_row.add_child(ks_desc)

	var ks_grid := GridContainer.new()
	ks_grid.columns = 4
	ks_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ks_grid.add_theme_constant_override("h_separation", 8)
	ks_grid.add_theme_constant_override("v_separation", 8)
	ks_section.add_child(ks_grid)

	var ks_btns := {}
	for kid in KeepsakeCatalog.all_ids():
		var btn := Button.new()
		btn.text = "%s\n%s" % [KeepsakeCatalog.display_name(kid), KeepsakeCatalog.category_label(kid)]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 52.0)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.toggle_mode = true
		CrystalStyle.style_button(btn, false, KeepsakeCatalog.accent_color(kid), 13)
		btn.pressed.connect(func(): console.call("set_keepsake", kid))
		ks_grid.add_child(btn)
		ks_btns[kid] = btn

	return {
		"weapon_btns": weapon_btns,
		"level_btns": level_btns,
		"level_summary": level_summary,
		"aspect_box": aspect_box,
		"aspect_rank_btns": aspect_rank_btns,
		"aspect_desc": aspect_desc,
		"unrestricted_chk": unrestricted_chk,
		"hammer_count_lbl": hammer_count_lbl,
		"hammer_grid": hammer_grid,
		"melee_btns": melee_btns,
		"ks_btns": ks_btns,
		"ks_rank_btns": ks_rank_btns,
		"ks_desc": ks_desc,
		"last_weapon_for_dynamic": "",
	}


static func refresh(refs: Dictionary, console: Node, config: ShowcaseConfig) -> void:
	var weapon_btns: Dictionary = refs["weapon_btns"]
	for wid in weapon_btns:
		var btn := weapon_btns[wid] as Button
		var selected := (str(wid) == config.weapon_id)
		btn.set_pressed_no_signal(selected)
		CrystalStyle.style_button(btn, selected, CrystalStyle.MUTED_BRONZE, 14)

	var level_btns: Array[Button] = refs["level_btns"]
	for i in level_btns.size():
		var lv := WeaponCatalog.MIN_LEVEL + i
		var selected := (lv == config.weapon_level)
		level_btns[i].set_pressed_no_signal(selected)
		CrystalStyle.style_button(level_btns[i], selected, CrystalStyle.MUTED_BRONZE, 15)
	var mults := WeaponCatalog.level_multipliers(config.weapon_id, config.weapon_level)
	(refs["level_summary"] as Label).text = "伤害 ×%.2f · 射速 ×%.2f · 弹匣 ×%.2f" % [
		float(mults.get("damage_mul", 1.0)),
		float(mults.get("fire_rate_mul", 1.0)),
		float(mults.get("magazine_mul", mults.get("mag_mul", 1.0))),
	]

	# Rebuild aspect buttons cleanly whenever weapon changes or on refresh
	var aspect_box := refs["aspect_box"] as HBoxContainer
	for child in aspect_box.get_children():
		child.queue_free()
	var specs := WeaponAspectCatalog.aspects_for_weapon(config.weapon_id)
	for spec in specs:
		var aid := spec.id
		var selected := (aid == config.aspect_id)
		var btn := Button.new()
		var sub := spec.tagline if not spec.tagline.is_empty() else spec.badge
		btn.text = "%s\n%s" % [spec.display_name, sub]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 62.0)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.toggle_mode = true
		btn.set_pressed_no_signal(selected)
		CrystalStyle.style_button(btn, selected, CrystalStyle.PRIDE_CORE if selected else CrystalStyle.COLD_SLATE_RIM, 14)
		btn.pressed.connect(func(): console.call("set_aspect", aid))
		aspect_box.add_child(btn)

	var is_orig := WeaponAspectCatalog.is_original(config.aspect_id)
	var aspect_rank_btns: Array[Button] = refs["aspect_rank_btns"]
	for i in aspect_rank_btns.size():
		var r := WeaponAspectCatalog.MIN_RANK + i
		var selected := (r == config.aspect_rank)
		aspect_rank_btns[i].disabled = is_orig and r > 1
		aspect_rank_btns[i].set_pressed_no_signal(selected)
		CrystalStyle.style_button(aspect_rank_btns[i], selected, CrystalStyle.PRIDE_CORE, 14)
	(refs["aspect_desc"] as Label).text = WeaponAspectCatalog.format_rank_summary(config.aspect_id, config.aspect_rank)

	# Hammers
	var unrestricted_chk := refs["unrestricted_chk"] as CheckButton
	unrestricted_chk.set_pressed_no_signal(config.unrestricted_hammers)
	(refs["hammer_count_lbl"] as Label).text = "已装备：%d / %s" % [
		config.hammers.size(),
		"无上限" if config.unrestricted_hammers else str(WeaponHammerCatalog.MAX_HAMMERS_PER_RUN),
	]

	var hammer_grid := refs["hammer_grid"] as GridContainer
	for child in hammer_grid.get_children():
		child.queue_free()
	for hspec in WeaponHammerCatalog.for_weapon(config.weapon_id):
		var hid := hspec.id
		var equipped := config.hammers.has(hid)
		var partner := WeaponHammerCatalog.exclusive_partner(hid)
		var blocked_by_partner := (not equipped) and (not config.unrestricted_hammers) and (not partner.is_empty()) and config.hammers.has(partner)
		var blocked_by_cap := (not equipped) and (not config.unrestricted_hammers) and config.hammers.size() >= WeaponHammerCatalog.MAX_HAMMERS_PER_RUN
		var tag := ""
		if equipped:
			tag = " [已装]"
		elif blocked_by_partner:
			var pspec := WeaponHammerCatalog.get_spec(partner)
			tag = " [与「%s」互斥]" % (pspec.display_name if pspec != null else partner)
		elif blocked_by_cap:
			tag = " [已达 2 把上限]"

		var btn := Button.new()
		var desc := hspec.description.replace("\n", " ").strip_edges()
		if desc.length() > 42:
			desc = desc.substr(0, 40) + "…"
		btn.text = "%s%s\n%s" % [hspec.display_name, tag, desc]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 62.0)
		btn.toggle_mode = true
		btn.set_pressed_no_signal(equipped)
		btn.disabled = (blocked_by_partner or blocked_by_cap)
		var accent: Color = CrystalStyle.SIN_PALETTES[2]["core"] if equipped else CrystalStyle.MUTED_SLATE_LIP
		CrystalStyle.style_button(btn, equipped, accent, 14)
		btn.pressed.connect(func(): console.call("toggle_hammer", hid))
		hammer_grid.add_child(btn)

	# Melee
	var melee_btns: Dictionary = refs["melee_btns"]
	for mid in melee_btns:
		var btn := melee_btns[mid] as Button
		var selected := (str(mid) == config.melee_id)
		btn.set_pressed_no_signal(selected)
		CrystalStyle.style_button(btn, selected, CrystalStyle.COLD_SLATE_RIM, 14)

	# Keepsakes
	var ks_rank_btns: Array[Button] = refs["ks_rank_btns"]
	for i in ks_rank_btns.size():
		var r := KeepsakeCatalog.MIN_RANK + i
		var selected := (r == config.keepsake_rank)
		ks_rank_btns[i].set_pressed_no_signal(selected)
		CrystalStyle.style_button(ks_rank_btns[i], selected, CrystalStyle.DUAL_BRONZE_CORE, 14)
	(refs["ks_desc"] as Label).text = KeepsakeCatalog.describe_effect(config.keepsake_id, config.keepsake_rank)
	var ks_btns: Dictionary = refs["ks_btns"]
	for kid in ks_btns:
		var btn := ks_btns[kid] as Button
		var selected := (str(kid) == config.keepsake_id)
		btn.set_pressed_no_signal(selected)
		CrystalStyle.style_button(btn, selected, KeepsakeCatalog.accent_color(str(kid)), 13)


static func _make_section(parent: Control, title: String, accent: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := CrystalStyle.make_recessed_stylebox(accent, 14, 12, 2)
	panel.add_theme_stylebox_override("panel", box)
	parent.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var header := CrystalStyle.make_etched_label(title, 16, CrystalStyle.TEXT_PRIMARY, 700)
	vbox.add_child(header)
	return vbox
