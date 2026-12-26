class_name SaveSlotsModal
extends Control
## Matte Obsidian Carved Crystal save-slot selector for TitleScreen.
## Displays the 3 independent preset slots with live summaries, one-click switch,
## and secondary-confirmed reset-to-preset.

signal opened
signal closed
signal slot_switched(slot_index: int)
signal slot_reset(slot_index: int)


class SlotDiamondCrest extends Control:
	var roman: String = "I"
	var accent: Color = CrystalStyle.COLD_SLATE_RIM
	var active: bool = false

	func configure(p_roman: String, p_accent: Color, p_active: bool) -> void:
		roman = p_roman
		accent = p_accent
		active = p_active
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.45
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in 8:
			var ang := PI / 8.0 + float(i) * TAU / 8.0
			var dir := Vector2(cos(ang), sin(ang))
			outer.append(c + dir * r)
			inner.append(c + dir * (r * 0.80))
		draw_colored_polygon(outer, Color(0.032, 0.038, 0.050, 0.98))
		draw_colored_polygon(inner, Color(0.065, 0.075, 0.096, 0.96) if active else Color(0.044, 0.050, 0.064, 0.94))
		var rim := accent if active else Color(accent.r, accent.g, accent.b, 0.52)
		for i in outer.size():
			var nxt := (i + 1) % outer.size()
			draw_line(outer[i], outer[nxt], rim, 1.8 if active else 1.2, true)
			draw_line(inner[i], inner[nxt], Color(rim.r, rim.g, rim.b, 0.35), 1.0, true)

		var diamond := PackedVector2Array([
			c + Vector2(0.0, -r * 0.62),
			c + Vector2(r * 0.54, 0.0),
			c + Vector2(0.0, r * 0.62),
			c + Vector2(-r * 0.54, 0.0),
		])
		draw_colored_polygon(diamond, Color(accent.r, accent.g, accent.b, 0.20 if active else 0.09))
		for i in diamond.size():
			var nxt := (i + 1) % diamond.size()
			draw_line(diamond[i], diamond[nxt], Color(rim.r, rim.g, rim.b, 0.72 if active else 0.40), 1.2, true)

		var font := CrystalStyle.font_serif(700)
		var fsize := 17
		var text_sz := font.get_string_size(roman, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var baseline := Vector2(c.x - text_sz.x * 0.5, c.y + text_sz.y * 0.30)
		draw_string(font, baseline + Vector2(0.0, 1.0), roman, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.01, 0.012, 0.018, 0.92))
		draw_string(font, baseline, roman, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, CrystalStyle.TEXT_PRIMARY if active else CrystalStyle.TEXT_SECONDARY)


var _store: MetaProgressionStore
var _open := false
var _closing := false
var _motion: CrystalModalMotion
var _panel: PanelContainer
var _cards_row: HBoxContainer
var _cards: Dictionary = {}
var _status_label: Label
var _close_button: Button
var _confirm_reset: ConfirmationDialog
var _pending_reset_slot := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	CrystalStyle.apply_theme(self)
	visible = false
	_build()
	resized.connect(_sync_panel_rect)
	_sync_panel_rect()


func is_open() -> bool:
	return _open


func open(store: MetaProgressionStore = null) -> bool:
	if _open or _closing:
		return false
	_store = store if store != null else MetaProgression
	_open = true
	visible = true
	_status_label.text = "切换档案后即刻生效，主菜单与静滞之门同步刷新"
	_status_label.add_theme_color_override("font_color", CrystalStyle.TEXT_SECONDARY)
	_sync_panel_rect()
	refresh()
	opened.emit()
	var stagger: Array[Control] = []
	for slot_id in MetaSaveSlots.SLOT_IDS:
		if _cards.has(slot_id):
			stagger.append((_cards[slot_id] as Dictionary)["panel"] as Control)
	_motion.play_open(stagger)
	_focus_initial_button.call_deferred()
	return true


func close() -> void:
	if not _open or _closing:
		return
	if is_instance_valid(_confirm_reset) and _confirm_reset.visible:
		_confirm_reset.hide()
	_closing = true
	_motion.play_close(Callable(self, "_finish_close"))


func _finish_close() -> void:
	_closing = false
	_open = false
	visible = false
	closed.emit()


func refresh() -> void:
	var store := _store if _store != null else MetaProgression
	var summaries := store.all_slot_summaries()
	for summary in summaries:
		var slot_id := int(summary.get("slot", MetaSaveSlots.DEFAULT_SLOT))
		if _cards.has(slot_id):
			_update_card(_cards[slot_id] as Dictionary, summary)


func _unhandled_input(event: InputEvent) -> void:
	if not _open or _closing:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _build() -> void:
	var dim := ColorRect.new()
	dim.name = "Scrim"
	dim.color = CrystalStyle.MODAL_SCRIM
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	CrystalStyle.ensure_back_buffer_copy(self, 1)

	_panel = PanelContainer.new()
	_panel.name = "SaveSlotsPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_bottom = 0.5
	add_child(_panel)
	CrystalStyle.attach_crystal_slab(_panel, {
		"cuts": Vector4(16.0, 5.0, 16.0, 5.0),
		"bevel_width": 5.2,
		"shadow_pad": 18.0,
		"accent": CrystalStyle.MUTED_BRONZE,
		"use_card_depth": true,
		"accent_inlay_width": 3.0,
		"inner_groove_alpha": 0.36,
		"pad_x": 0.0,
		"pad_y": 0.0,
	})
	CrystalModalOrnaments.attach_frame(_panel, {
		"corner_scale": 1.04,
		"show_finials": true,
	})
	_motion = CrystalModalMotion.create(self, dim, _panel)

	var shell := VBoxContainer.new()
	shell.name = "Shell"
	shell.add_theme_constant_override("separation", 0)
	_panel.add_child(shell)

	var header_bar := PanelContainer.new()
	header_bar.name = "HeaderBar"
	var header_style := CrystalStyle.make_recessed_stylebox(Color.TRANSPARENT, 28, 16, 2)
	header_style.bg_color = Color(0.022, 0.026, 0.036, 0.96)
	header_style.border_width_left = 0
	header_style.border_width_right = 0
	header_style.border_width_top = 0
	header_style.border_width_bottom = 1
	header_style.border_color = Color(CrystalStyle.MUTED_BRONZE, 0.55)
	header_bar.add_theme_stylebox_override("panel", header_style)
	shell.add_child(header_bar)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 12)
	header_bar.add_child(head_row)
	var title_lbl := CrystalStyle.make_etched_label("存档槽位  //  SAVE PROFILES", 24, CrystalStyle.TEXT_PRIMARY, 800, false, 2)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(title_lbl)
	head_row.add_child(CrystalStyle.make_keycap("ESC  返回", CrystalStyle.MUTED_BRONZE, 13))

	var body_margin := MarginContainer.new()
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		body_margin.add_theme_constant_override("margin_" + side, 26)
	body_margin.add_theme_constant_override("margin_top", 16)
	body_margin.add_theme_constant_override("margin_bottom", 18)
	shell.add_child(body_margin)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body_margin.add_child(body)

	var subtitle := CrystalStyle.make_etched_label(
		"三个独立存档槽互不覆盖；首次启用时按对应预设初始化，可随时恢复至初始预设。",
		14, CrystalStyle.TEXT_SECONDARY, 500, false, 0
	)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(subtitle)

	_cards_row = HBoxContainer.new()
	_cards_row.name = "SlotCards"
	_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_row.add_theme_constant_override("separation", 16)
	body.add_child(_cards_row)

	for slot_id in MetaSaveSlots.SLOT_IDS:
		var card_entry := _build_slot_card(slot_id)
		_cards[slot_id] = card_entry
		_cards_row.add_child(card_entry["panel"] as Control)

	body.add_child(CrystalStyle.make_divider(CrystalStyle.DIVIDER_SLATE, 1))

	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", 16)
	body.add_child(footer)

	_status_label = CrystalStyle.make_etched_label("", 14, CrystalStyle.TEXT_SECONDARY, 500, false, 0)
	_status_label.name = "StatusLabel"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_status_label)

	_close_button = Button.new()
	_close_button.name = "CloseButton"
	_close_button.text = "返回标题"
	_close_button.custom_minimum_size = Vector2(148.0, 40.0)
	CrystalStyle.style_button(_close_button, false, CrystalStyle.COLD_SLATE_RIM, 16)
	_close_button.pressed.connect(close)
	footer.add_child(_close_button)

	_confirm_reset = ConfirmationDialog.new()
	_confirm_reset.name = "ResetSlotConfirm"
	_confirm_reset.exclusive = true
	_confirm_reset.cancel_button_text = "取消"
	_confirm_reset.ok_button_text = "确认重置"
	_confirm_reset.confirmed.connect(_on_confirm_reset_slot)
	_confirm_reset.canceled.connect(func():
		_pending_reset_slot = -1
		_focus_initial_button())
	add_child(_confirm_reset)
	_confirm_reset.theme = theme
	var dialog_panel := CrystalStyle.make_flat_stylebox(CrystalStyle.OBSIDIAN_CARD, CrystalStyle.COLD_SLATE_RIM, 1, 24, 20, 0)
	_confirm_reset.add_theme_stylebox_override("panel", dialog_panel)
	_confirm_reset.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	CrystalStyle.style_label(_confirm_reset.get_label(), 19, CrystalStyle.TEXT_PRIMARY, 500)
	CrystalStyle.style_button(_confirm_reset.get_cancel_button(), false, CrystalStyle.COLD_SLATE_RIM, 17)
	CrystalStyle.style_button(_confirm_reset.get_ok_button(), true, CrystalStyle.WARNING_CRIMSON, 17)


func _build_slot_card(slot_id: int) -> Dictionary:
	var meta := MetaSaveSlots.spec(slot_id)
	var accent := Color(str(meta["accent_hex"]))

	var card := PanelContainer.new()
	card.name = "SlotCard_%d" % slot_id
	card.custom_minimum_size = Vector2(310.0, 0.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var slab := CrystalStyle.attach_crystal_slab(card, {
		"cuts": Vector4(12.0, 4.0, 12.0, 4.0),
		"bevel_width": 4.2,
		"shadow_pad": 12.0,
		"accent": accent,
		"use_card_depth": true,
		"accent_inlay_width": 1.6,
		"inner_groove_alpha": 0.24,
		"pad_x": 18.0,
		"pad_y": 16.0,
	})

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vbox.add_child(top_row)

	var crest := SlotDiamondCrest.new()
	crest.custom_minimum_size = Vector2(44.0, 44.0)
	crest.configure(str(meta["roman"]), accent, false)
	top_row.add_child(crest)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	top_row.add_child(title_col)

	var eyebrow := CrystalStyle.make_etched_label(str(meta["en_tag"]), 11, Color(accent.r, accent.g, accent.b, 0.92), 600, false, 2)
	title_col.add_child(eyebrow)

	var title_lbl := CrystalStyle.make_etched_label(
		"档案 %s · %s" % [str(meta["roman"]), str(meta["title"])],
		19, CrystalStyle.TEXT_PRIMARY, 700, false, 1
	)
	title_col.add_child(title_lbl)

	var badge := CrystalStyle.make_keycap("", accent, 12)
	badge.name = "StateBadge"
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(badge)

	var tagline := CrystalStyle.make_etched_label(str(meta["tagline"]), 13, CrystalStyle.TEXT_SECONDARY, 400, false, 0)
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.custom_minimum_size = Vector2(0.0, 26.0)
	vbox.add_child(tagline)

	var stats_box := PanelContainer.new()
	stats_box.add_theme_stylebox_override("panel",
		CrystalStyle.make_recessed_stylebox(Color(accent.r, accent.g, accent.b, 0.35), 14, 12, 2))
	vbox.add_child(stats_box)

	var stats_col := VBoxContainer.new()
	stats_col.add_theme_constant_override("separation", 7)
	stats_box.add_child(stats_col)

	var currency_lbl := _make_stat_row(stats_col, "局外货币", accent)
	var weapons_lbl := _make_stat_row(stats_col, "主武器库", CrystalStyle.TEXT_PRIMARY)
	var loadout_lbl := _make_stat_row(stats_col, "形态 / 信物", CrystalStyle.TEXT_PRIMARY)
	var mirror_lbl := _make_stat_row(stats_col, "镜面强化", CrystalStyle.TEXT_PRIMARY)
	stats_col.add_child(CrystalStyle.make_divider(Color(CrystalStyle.DIVIDER_SLATE, 0.65), 1))
	var progress_lbl := _make_stat_row(stats_col, "当前进度", CrystalStyle.TEXT_SECONDARY)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(spacer)

	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	vbox.add_child(actions)

	var select_btn := Button.new()
	select_btn.name = "SelectSlot_%d" % slot_id
	select_btn.custom_minimum_size = Vector2(0.0, 42.0)
	select_btn.pressed.connect(_on_select_slot.bind(slot_id))
	actions.add_child(select_btn)

	var reset_btn := Button.new()
	reset_btn.name = "ResetSlot_%d" % slot_id
	reset_btn.text = "重置为预设"
	reset_btn.custom_minimum_size = Vector2(0.0, 34.0)
	CrystalStyle.style_button(reset_btn, false, CrystalStyle.WARNING_CRIMSON, 14)
	reset_btn.pressed.connect(_request_reset_slot.bind(slot_id))
	actions.add_child(reset_btn)

	return {
		"slot": slot_id,
		"accent": accent,
		"panel": card,
		"slab": slab,
		"crest": crest,
		"badge": badge,
		"currency": currency_lbl,
		"weapons": weapons_lbl,
		"loadout": loadout_lbl,
		"mirror": mirror_lbl,
		"progress": progress_lbl,
		"select_btn": select_btn,
		"reset_btn": reset_btn,
	}


func _make_stat_row(parent: VBoxContainer, key_text: String, val_color: Color) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var key_lbl := CrystalStyle.make_etched_label(key_text, 13, CrystalStyle.TEXT_MUTED, 500, false, 0)
	key_lbl.custom_minimum_size = Vector2(66.0, 0.0)
	row.add_child(key_lbl)
	var val_lbl := CrystalStyle.make_etched_label("", 13, val_color, 700, true, 0)
	val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(val_lbl)
	return val_lbl


func _update_card(entry: Dictionary, summary: Dictionary) -> void:
	var accent: Color = entry["accent"]
	var active := bool(summary.get("is_active", false))
	var exists := bool(summary.get("exists_on_disk", false))
	var corrupt := bool(summary.get("is_corrupt", false))

	var slab: ColorRect = entry["slab"]
	CrystalStyle.update_slab_state(
		slab,
		0.14 if active else 0.0,
		3.2 if active else 1.4,
		CrystalStyle.WARNING_CRIMSON if corrupt else accent
	)
	var crest: SlotDiamondCrest = entry["crest"]
	crest.configure(str(summary.get("roman", "I")), CrystalStyle.WARNING_CRIMSON if corrupt else accent, active)

	var badge: Label = entry["badge"]
	if corrupt:
		badge.text = "校验异常"
		badge.add_theme_color_override("font_color", CrystalStyle.WARNING_CRIMSON)
	elif active:
		badge.text = "当前生效"
		badge.add_theme_color_override("font_color", CrystalStyle.POSITIVE_SAGE.lightened(0.25))
	elif exists:
		badge.text = "已保存"
		badge.add_theme_color_override("font_color", CrystalStyle.TEXT_SECONDARY)
	else:
		badge.text = "预设就绪"
		badge.add_theme_color_override("font_color", accent.lightened(0.18))

	var currency_lbl: Label = entry["currency"]
	var weapons_lbl: Label = entry["weapons"]
	var loadout_lbl: Label = entry["loadout"]
	var mirror_lbl: Label = entry["mirror"]
	var progress_lbl: Label = entry["progress"]

	if corrupt:
		currency_lbl.text = "— / —"
		weapons_lbl.text = "读取失败"
		loadout_lbl.text = "原文件未覆盖"
		mirror_lbl.text = "—"
		progress_lbl.text = "可点击下方“重置为预设”修复"
		progress_lbl.add_theme_color_override("font_color", CrystalStyle.WARNING_CRIMSON)
	else:
		var will := int(summary.get("will_shards", 0))
		var anchors := int(summary.get("reality_anchors", 0))
		currency_lbl.text = "%s 碎屑 · %d 锚点" % [_format_int(will), anchors]

		var w_unlocked := int(summary.get("unlocked_weapons_count", 1))
		var w_total := int(summary.get("total_weapons_count", 5))
		var w_maxed := int(summary.get("maxed_weapons_count", 0))
		weapons_lbl.text = "%d / %d%s" % [w_unlocked, w_total, "（全 Lv5）" if w_maxed >= w_total else ""]

		var a_unlocked := int(summary.get("unlocked_aspects_count", 0))
		var a_total := int(summary.get("total_aspects_count", 15))
		var k_unlocked := int(summary.get("unlocked_keepsakes_count", 1))
		var k_total := int(summary.get("total_keepsakes_count", 8))
		loadout_lbl.text = "%d/%d 形态 · %d/%d 信物" % [a_unlocked, a_total, k_unlocked, k_total]

		var m_sum := int(summary.get("mirror_ranks_sum", 0))
		var m_max := int(summary.get("mirror_ranks_max", 48))
		var reconciled := bool(summary.get("reconciled", false))
		mirror_lbl.text = "%d / %d 级%s" % [m_sum, m_max, " · 戒律开放" if reconciled else ""]

		var has_run := bool(summary.get("has_active_run", false))
		var run_count := int(summary.get("run_count", 0))
		var defeated := int(summary.get("defeated_realms_count", 0))
		var opening_done := bool(summary.get("opening_completed", false))
		if has_run:
			progress_lbl.text = "进行中 · %s" % str(summary.get("active_run_summary", ""))
			progress_lbl.add_theme_color_override("font_color", Color("e4c47d"))
		elif opening_done or run_count > 0 or defeated > 0:
			progress_lbl.text = "静滞之门 · 第 %d 次 · %d/4 心魔" % [run_count, defeated]
			progress_lbl.add_theme_color_override("font_color", CrystalStyle.TEXT_PRIMARY)
		else:
			progress_lbl.text = "初始空白 · 首次开场"
			progress_lbl.add_theme_color_override("font_color", CrystalStyle.TEXT_SECONDARY)

	var select_btn: Button = entry["select_btn"]
	if active:
		select_btn.text = "当前使用中"
		select_btn.disabled = true
		CrystalStyle.style_button(select_btn, false, CrystalStyle.POSITIVE_SAGE, 16)
	elif corrupt:
		select_btn.text = "存档异常（请先重置）"
		select_btn.disabled = true
		CrystalStyle.style_button(select_btn, false, CrystalStyle.WARNING_CRIMSON, 15)
	else:
		select_btn.text = "切换至此档案"
		select_btn.disabled = false
		CrystalStyle.style_button(select_btn, true, accent, 16)


func _on_select_slot(slot_id: int) -> void:
	var store := _store if _store != null else MetaProgression
	if not store.select_slot(slot_id):
		_status_label.text = store.last_error if not store.last_error.is_empty() else "切换存档失败"
		_status_label.add_theme_color_override("font_color", CrystalStyle.WARNING_CRIMSON)
		refresh()
		return
	var meta := MetaSaveSlots.spec(slot_id)
	_status_label.text = "已切换至 %s" % str(meta["short_label"])
	_status_label.add_theme_color_override("font_color", CrystalStyle.POSITIVE_SAGE.lightened(0.25))
	refresh()
	slot_switched.emit(slot_id)
	_focus_initial_button.call_deferred()


func _request_reset_slot(slot_id: int) -> void:
	_pending_reset_slot = slot_id
	var meta := MetaSaveSlots.spec(slot_id)
	_confirm_reset.title = "重置 %s？" % str(meta["short_label"])
	_confirm_reset.dialog_text = "将把 %s 恢复为初始预设（%s）。\n如该槽已有有效进度，将先备份为 .bak 文件。" % [
		str(meta["short_label"]),
		str(meta["tagline"]),
	]
	_confirm_reset.popup_centered(Vector2i(660, 230))
	CrystalModalMotion.animate_window_open(_confirm_reset)
	_confirm_reset.get_cancel_button().grab_focus.call_deferred()


func _on_confirm_reset_slot() -> void:
	var slot_id := _pending_reset_slot
	_pending_reset_slot = -1
	if not MetaSaveSlots.is_valid_slot(slot_id):
		return
	var store := _store if _store != null else MetaProgression
	if not store.reset_slot_to_preset(slot_id):
		_status_label.text = store.last_error if not store.last_error.is_empty() else "重置存档失败"
		_status_label.add_theme_color_override("font_color", CrystalStyle.WARNING_CRIMSON)
		refresh()
		return
	var meta := MetaSaveSlots.spec(slot_id)
	_status_label.text = "已将 %s 恢复为初始预设" % str(meta["short_label"])
	_status_label.add_theme_color_override("font_color", CrystalStyle.POSITIVE_SAGE.lightened(0.25))
	refresh()
	slot_reset.emit(slot_id)
	_focus_initial_button()


func _focus_initial_button() -> void:
	var store := _store if _store != null else MetaProgression
	for slot_id in MetaSaveSlots.SLOT_IDS:
		if slot_id != store.active_slot and _cards.has(slot_id):
			var btn: Button = (_cards[slot_id] as Dictionary)["select_btn"]
			if is_instance_valid(btn) and not btn.disabled:
				btn.grab_focus()
				return
	if is_instance_valid(_close_button):
		_close_button.grab_focus()


func _sync_panel_rect() -> void:
	if not is_instance_valid(_panel):
		return
	var vp := size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1600.0, 900.0)
	var w := clampf(vp.x - 100.0, 980.0, 1200.0)
	var h := clampf(vp.y - 100.0, 560.0, 640.0)
	_panel.offset_left = -w * 0.5
	_panel.offset_right = w * 0.5
	_panel.offset_top = -h * 0.5
	_panel.offset_bottom = h * 0.5


static func _format_int(value: int) -> String:
	var s := str(maxi(0, value))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return out
