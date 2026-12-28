class_name ShowcaseTabBoons
extends RefCounted
## Tab 2: 祝福构筑（Boons / Dual / Pride）with faction grouping, instant search,
## prerequisite-free equip/remove, Lv1-5 & Rarity editing, and 2 built-in starter presets.

const FACTION_TABS: Array[Dictionary] = [
	{"id": "all", "label": "全部", "accent": CrystalStyle.MUTED_BRONZE},
	{"id": "sloth", "label": "怠惰", "accent": Color("9a7946")},
	{"id": "fear", "label": "恐惧", "accent": Color("6e5a94")},
	{"id": "wrath", "label": "愤怒", "accent": Color("964044")},
	{"id": "sorrow", "label": "悲伤", "accent": Color("476e94")},
	{"id": "dual", "label": "双重赐福", "accent": CrystalStyle.DUAL_BRONZE_CORE},
	{"id": "pride", "label": "皇冠律令", "accent": CrystalStyle.PRIDE_CORE},
]


static func build(console: Node, parent: Control) -> Dictionary:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 10)
	parent.add_child(root)

	# Top filter & search bar
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root.add_child(top_bar)

	var refs := {
		"faction": "all",
		"search_text": "",
		"faction_btns": {},
		"equipped_only": false,
	}

	for f in FACTION_TABS:
		var fid := str(f["id"])
		var btn := Button.new()
		btn.text = str(f["label"])
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(82.0, 36.0)
		CrystalStyle.style_tab(btn, f["accent"] as Color, 15)
		btn.pressed.connect(func():
			refs["faction"] = fid
			refresh(refs, console, console.get("config") as ShowcaseConfig)
		)
		top_bar.add_child(btn)
		(refs["faction_btns"] as Dictionary)[fid] = btn

	var eq_only := CheckButton.new()
	eq_only.text = "仅看已装"
	eq_only.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	eq_only.toggled.connect(func(pressed: bool):
		refs["equipped_only"] = pressed
		refresh(refs, console, console.get("config") as ShowcaseConfig)
	)
	top_bar.add_child(eq_only)
	refs["eq_only_chk"] = eq_only

	var search := LineEdit.new()
	search.placeholder_text = "关键词搜索赐福名 / 效果 / ID…"
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.custom_minimum_size = Vector2(220.0, 36.0)
	_style_line_edit(search)
	search.text_changed.connect(func(new_text: String):
		refs["search_text"] = new_text.strip_edges().to_lower()
		refresh(refs, console, console.get("config") as ShowcaseConfig)
	)
	top_bar.add_child(search)
	refs["search_edit"] = search

	var summary_lbl := CrystalStyle.make_etched_label("", 14, CrystalStyle.MUTED_BRONZE_LIGHT, 600)
	root.add_child(summary_lbl)
	refs["summary_lbl"] = summary_lbl

	# Scrollable boon cards list
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(list_box)
	refs["list_box"] = list_box

	# Bottom quick actions & 2 built-in showcase presets
	var footer_panel := PanelContainer.new()
	footer_panel.add_theme_stylebox_override("panel", CrystalStyle.make_recessed_stylebox(CrystalStyle.MUTED_BRONZE, 12, 10, 2))
	root.add_child(footer_panel)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	footer_panel.add_child(action_row)

	var max_btn := Button.new()
	max_btn.text = "已装全部拉满（传说 Lv5）"
	CrystalStyle.style_button(max_btn, true, CrystalStyle.MUTED_BRONZE, 15)
	max_btn.pressed.connect(func(): console.call("max_out_boons"))
	action_row.add_child(max_btn)

	var clear_btn := Button.new()
	clear_btn.text = "清空全部祝福"
	CrystalStyle.style_button(clear_btn, false, CrystalStyle.WARNING_CRIMSON, 15)
	clear_btn.pressed.connect(func(): console.call("clear_boons"))
	action_row.add_child(clear_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.add_child(spacer)

	var wrath_preset_btn := Button.new()
	wrath_preset_btn.text = "★ 预设：愤怒加特林熔流"
	CrystalStyle.style_button(wrath_preset_btn, true, CrystalStyle.SIN_PALETTES[2]["core"], 15)
	wrath_preset_btn.pressed.connect(func(): console.call("apply_builtin_preset", "wrath_gatling"))
	action_row.add_child(wrath_preset_btn)

	var fear_preset_btn := Button.new()
	fear_preset_btn.text = "★ 预设：恐惧喷子裂核"
	CrystalStyle.style_button(fear_preset_btn, true, CrystalStyle.SIN_PALETTES[1]["core"], 15)
	fear_preset_btn.pressed.connect(func(): console.call("apply_builtin_preset", "fear_shotgun"))
	action_row.add_child(fear_preset_btn)

	return refs


static func refresh(refs: Dictionary, console: Node, config: ShowcaseConfig) -> void:
	if config == null:
		return
	var cur_faction := str(refs.get("faction", "all"))
	var query := str(refs.get("search_text", ""))
	var eq_only := bool(refs.get("equipped_only", false))

	var faction_btns: Dictionary = refs["faction_btns"]
	for fid in faction_btns:
		(faction_btns[fid] as Button).set_pressed_no_signal(str(fid) == cur_faction)

	var list_box := refs["list_box"] as VBoxContainer
	for child in list_box.get_children():
		child.queue_free()

	var all_cards := BoonCatalog.all()
	var shown := 0
	for card in all_cards:
		var fkey := ShowcaseConfig.faction_key(card)
		if cur_faction != "all" and fkey != cur_faction:
			continue
		var equipped := config.has_boon(card.id)
		if eq_only and not equipped:
			continue
		if not query.is_empty():
			var haystack := ("%s %s %s %s" % [card.name, card.description, card.id, ShowcaseConfig.slot_label(card)]).to_lower()
			if haystack.find(query) == -1:
				continue
		shown += 1
		list_box.add_child(_build_boon_row(console, config, card, equipped))

	(refs["summary_lbl"] as Label).text = "已装备 %d 张赐福（支持绕过前置条件自由装卸） · 当前筛选显示 %d / %d 张" % [
		config.boons.size(), shown, all_cards.size()
	]


static func _build_boon_row(console: Node, config: ShowcaseConfig, card: BoonData, equipped: bool) -> PanelContainer:
	var accent := _faction_accent(card)
	var row_panel := PanelContainer.new()
	row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := CrystalStyle.OBSIDIAN_ELEVATED.lerp(accent, 0.10) if equipped else CrystalStyle.OBSIDIAN_DEEP
	var border := accent if equipped else Color(CrystalStyle.MUTED_SLATE_LIP, 0.55)
	var style := CrystalStyle.make_flat_stylebox(bg, border, 1, 12, 7, 2)
	style.border_width_left = 4 if equipped else 2
	style.shadow_size = 0
	row_panel.add_theme_stylebox_override("panel", style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	row_panel.add_child(hbox)

	# Equip/Remove toggle button
	var toggle_btn := Button.new()
	toggle_btn.text = "已装" if equipped else "装配"
	toggle_btn.custom_minimum_size = Vector2(68.0, 32.0)
	toggle_btn.toggle_mode = true
	toggle_btn.set_pressed_no_signal(equipped)
	CrystalStyle.style_button(toggle_btn, equipped, accent, 14)
	toggle_btn.pressed.connect(func(): console.call("toggle_boon", card.id))
	hbox.add_child(toggle_btn)

	# Slot chip
	var slot_chip := PanelContainer.new()
	slot_chip.custom_minimum_size = Vector2(54.0, 0.0)
	var chip_style := CrystalStyle.make_flat_stylebox(CrystalStyle.GROOVE_FILL, accent, 1, 6, 3, 2)
	chip_style.shadow_size = 0
	slot_chip.add_theme_stylebox_override("panel", chip_style)
	var slot_lbl := CrystalStyle.make_etched_label(ShowcaseConfig.slot_label(card), 13, accent.lerp(CrystalStyle.TEXT_PRIMARY, 0.35), 700)
	slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_chip.add_child(slot_lbl)
	hbox.add_child(slot_chip)

	# Name + short description
	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	hbox.add_child(text_col)

	var title_lbl := CrystalStyle.make_etched_label(card.name, 15, CrystalStyle.TEXT_PRIMARY, 700)
	text_col.add_child(title_lbl)

	var summary := card.description.replace("\n", " ").strip_edges()
	if summary.length() > 74:
		summary = summary.substr(0, 72) + "…"
	var desc_lbl := CrystalStyle.make_etched_label(summary, 13, CrystalStyle.TEXT_SECONDARY, 400)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_col.add_child(desc_lbl)

	# Level & Rarity controls when equipped
	if equipped:
		var entry := config.get_boon_entry(card.id)
		var cur_lv := int(entry.get("level", 1))
		var cur_r := int(entry.get("rarity", int(card.rarity)))

		var lv_btn := Button.new()
		lv_btn.text = "Lv%d ▲" % cur_lv
		lv_btn.custom_minimum_size = Vector2(74.0, 32.0)
		CrystalStyle.style_button(lv_btn, false, CrystalStyle.MUTED_BRONZE, 13)
		lv_btn.pressed.connect(func():
			var next_lv := (cur_lv % 5) + 1
			console.call("set_boon_level", card.id, next_lv)
		)
		hbox.add_child(lv_btn)

		var rar_btn := Button.new()
		rar_btn.text = ShowcaseConfig.rarity_label(cur_r)
		rar_btn.custom_minimum_size = Vector2(72.0, 32.0)
		var is_dual := (card.rarity == BoonData.Rarity.DUAL)
		rar_btn.disabled = is_dual
		CrystalStyle.style_button(rar_btn, cur_r >= BoonData.Rarity.EPIC, _rarity_color(cur_r), 13)
		if not is_dual:
			rar_btn.pressed.connect(func():
				var max_r := BoonData.Rarity.EPIC if card.sin == BoonData.Sin.PRIDE else BoonData.Rarity.LEGENDARY
				var next_r := (cur_r + 1) % (max_r + 1)
				console.call("set_boon_rarity", card.id, next_r)
			)
		hbox.add_child(rar_btn)

	return row_panel


static func _faction_accent(card: BoonData) -> Color:
	if card.rarity == BoonData.Rarity.DUAL:
		return CrystalStyle.DUAL_BRONZE_CORE
	if card.sin == BoonData.Sin.PRIDE:
		return CrystalStyle.PRIDE_CORE
	if card.sin >= 0 and card.sin < CrystalStyle.SIN_PALETTES.size():
		return CrystalStyle.SIN_PALETTES[card.sin]["core"]
	return CrystalStyle.MUTED_BRONZE


static func _rarity_color(rarity: int) -> Color:
	match rarity:
		BoonData.Rarity.RARE:
			return Color("4e7ca8")
		BoonData.Rarity.EPIC:
			return Color("825ca6")
		BoonData.Rarity.LEGENDARY:
			return Color("b88b3d")
		BoonData.Rarity.DUAL:
			return CrystalStyle.DUAL_BRONZE_CORE
		_:
			return CrystalStyle.COLD_SLATE_RIM


static func _style_line_edit(edit: LineEdit) -> void:
	var norm := CrystalStyle.make_recessed_stylebox(CrystalStyle.MUTED_SLATE_LIP, 10, 6, 2)
	var foc := CrystalStyle.make_recessed_stylebox(CrystalStyle.MUTED_BRONZE, 10, 6, 2)
	edit.add_theme_stylebox_override("normal", norm)
	edit.add_theme_stylebox_override("focus", foc)
	edit.add_theme_color_override("font_color", CrystalStyle.TEXT_PRIMARY)
	edit.add_theme_color_override("font_placeholder_color", CrystalStyle.TEXT_MUTED)
	edit.add_theme_color_override("caret_color", CrystalStyle.MUTED_BRONZE_LIGHT)
	edit.add_theme_font_override("font", EditorialStyle.font_sans(500))
	edit.add_theme_font_size_override("font_size", 15)
