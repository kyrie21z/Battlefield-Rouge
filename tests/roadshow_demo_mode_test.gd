extends Node
## Headless integration test for Roadshow Demo Mode (Scheme A: 2-stage chained showcase):
## 1. Exact built-in preset verification (Stage 1 Wrath Shotgun 8 boons HPx1.4, Stage 2 Fear Boss Pistol 9 boons HPx1.0)
## 2. Pinned Console UI zone & F9 / Ctrl+F9 hotkey wiring
## 3. One-click / F9 launch into wrath_1 with full loadout, no opening picker block, HPx1.4 scaling
## 4. Stage 1 death -> R retry keeps Stage 1 & chain state without returning to StasisHub
## 5. Stage 1 full clear -> skips end-of-room boon/door picker -> spawns single Fear Boss portal -> seamless switch to fear_boss Pistol 9 boons HPx1.0
## 6. Stage 2 death -> R retry keeps fear_boss Pistol preset
## 7. Stage 2 boss defeat -> restrained completion banner, no campaign epilogue, Esc exits cleanly to title
## 8. Byte-for-byte MetaSaveSlots formal 3-slot save isolation

var _checks := 0
var _failures := 0
var _orig_meta_root := ""
var _test_meta_root := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	tree.current_scene = null
	tree.create_timer(120.0).timeout.connect(func():
		print("[FAIL] roadshow_demo_mode_test timed out")
		tree.quit(2)
	)

	_orig_meta_root = MetaProgression.slot_root_dir
	_test_meta_root = "user://roadshow_meta_guard_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_test_meta_root))
	MetaProgression.slot_root_dir = _test_meta_root
	MetaProgression.active_slot = MetaSaveSlots.SLOT_FRESH
	MetaProgression.load_save()
	MetaProgression.save()
	var meta_before := _snapshot_meta_state()

	_test_builtin_presets_exact()
	_test_pinned_ui_and_reserved_hotkeys()
	await _test_stage1_launch_and_retry()
	await _test_stage1_clear_portal_to_stage2()
	await _test_stage2_retry_and_boss_clear()
	await _test_ctrl_f9_and_exit_cleanup()
	_test_formal_save_slots_untouched(meta_before)

	ShowcaseConsole.close(true)
	ShowcaseConsole.reset_all_overrides()
	MetaProgression.showcase_no_persist = false
	MetaProgression.slot_root_dir = _orig_meta_root
	_remove_dir_recursive(ProjectSettings.globalize_path(_test_meta_root))

	var ok := _failures == 0
	print("ROADSHOW_DEMO_MODE_TEST %s (%d checks, %d failed)" % [
		"ALL PASSED" if ok else "FAIL", _checks, _failures
	])
	tree.quit(0 if ok else 1)


func _check(label: String, passed: bool, detail := "") -> void:
	_checks += 1
	if not passed:
		_failures += 1
		var suffix := (" -- " + detail) if not detail.is_empty() else ""
		print("[FAIL] %s%s" % [label, suffix])
	else:
		print("[ok] %s" % label)


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


func _key_event(code: Key, ctrl := false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.ctrl_pressed = ctrl
	ev.pressed = true
	return ev


func _wait_until_stage_path(expected_path: String, max_frames := 180) -> bool:
	var tree := get_tree()
	for _i in max_frames:
		await tree.process_frame
		if not ShowcaseConsole._teleporting and ShowcaseRuntime.current_stage_path(tree) == expected_path:
			return true
	return false


func _test_builtin_presets_exact() -> void:
	var s1 := ShowcaseConfig.preset_roadshow_wrath_shotgun()
	_check("Stage1 stage_path == wrath_1.tscn", s1.stage_path == "res://maps/realms/wrath_1.tscn", s1.stage_path)
	_check("Stage1 weapon == shotgun Lv1", s1.weapon_id == "shotgun" and s1.weapon_level == 1)
	_check("Stage1 aspect == shotgun_original R1", s1.aspect_id == "shotgun_original" and s1.aspect_rank == 1)
	_check("Stage1 melee == mind_blade", s1.melee_id == "mind_blade")
	_check("Stage1 hammers == [shotgun_wide_fan]", s1.hammers == ["shotgun_wide_fan"], str(s1.hammers))
	_check("Stage1 keepsake == pride_emblem R3", s1.keepsake_id == "pride_emblem" and s1.keepsake_rank == 3)
	_check("Stage1 enemy_hp_mult == 1.4", is_equal_approx(s1.enemy_hp_mult, 1.4), str(s1.enemy_hp_mult))
	_check("Stage1 combat multipliers & assists default",
		is_equal_approx(s1.enemy_damage_mult, 1.0)
		and is_equal_approx(s1.enemy_speed_mult, 1.0)
		and is_equal_approx(s1.player_damage_mult, 1.0)
		and is_equal_approx(s1.time_scale, 1.0)
		and not s1.god_mode
		and not s1.infinite_ammo_zero_heat
		and not s1.zero_cooldowns
		and not s1.lock_one_hp)
	var expected_s1_boons := [
		{"id": "sorrow_gun_needles", "level": 1, "rarity": 0},
		{"id": "wrath_blade_sweep", "level": 1, "rarity": 0},
		{"id": "sloth_dash_ripple", "level": 1, "rarity": 0},
		{"id": "wrath_pulse_shrapnel", "level": 1, "rarity": 1},
		{"id": "sorrow_flood", "level": 1, "rarity": 2},
		{"id": "sorrow_echo", "level": 1, "rarity": 0},
		{"id": "sorrow_buffer", "level": 1, "rarity": 0},
		{"id": "wrath_desperation", "level": 1, "rarity": 1},
	]
	_check("Stage1 boon count == 8", s1.boons.size() == 8, str(s1.boons.size()))
	_check("Stage1 boons exact id/level/rarity", _boons_match(s1.boons, expected_s1_boons), str(s1.boons))

	var s2 := ShowcaseConfig.preset_roadshow_fear_boss_pistol()
	_check("Stage2 stage_path == fear_boss.tscn", s2.stage_path == "res://maps/realms/fear_boss.tscn", s2.stage_path)
	_check("Stage2 weapon == obsidian_pistol Lv1", s2.weapon_id == "obsidian_pistol" and s2.weapon_level == 1)
	_check("Stage2 aspect == pistol_split_eye R1", s2.aspect_id == "pistol_split_eye" and s2.aspect_rank == 1)
	_check("Stage2 melee == mind_blade", s2.melee_id == "mind_blade")
	_check("Stage2 hammers == [pistol_exec_refund]", s2.hammers == ["pistol_exec_refund"], str(s2.hammers))
	_check("Stage2 keepsake == pride_emblem R3", s2.keepsake_id == "pride_emblem" and s2.keepsake_rank == 3)
	_check("Stage2 enemy_hp_mult == 1.0", is_equal_approx(s2.enemy_hp_mult, 1.0), str(s2.enemy_hp_mult))
	_check("Stage2 combat multipliers & assists default",
		is_equal_approx(s2.enemy_damage_mult, 1.0)
		and is_equal_approx(s2.enemy_speed_mult, 1.0)
		and is_equal_approx(s2.player_damage_mult, 1.0)
		and is_equal_approx(s2.time_scale, 1.0)
		and not s2.god_mode
		and not s2.infinite_ammo_zero_heat
		and not s2.zero_cooldowns
		and not s2.lock_one_hp)
	var expected_s2_boons := [
		{"id": "sloth_dash_ripple", "level": 1, "rarity": 0},
		{"id": "wrath_pulse_shrapnel", "level": 1, "rarity": 1},
		{"id": "sorrow_flood", "level": 1, "rarity": 2},
		{"id": "sorrow_echo", "level": 1, "rarity": 0},
		{"id": "wrath_desperation", "level": 1, "rarity": 1},
		{"id": "sorrow_buffer", "level": 1, "rarity": 0},
		{"id": "sorrow_blade_tide", "level": 1, "rarity": 0},
		{"id": "fear_gaze_pierce", "level": 1, "rarity": 0},
		{"id": "pride_gun_blade", "level": 1, "rarity": 0},
	]
	_check("Stage2 boon count == 9", s2.boons.size() == 9, str(s2.boons.size()))
	_check("Stage2 boons exact id/level/rarity", _boons_match(s2.boons, expected_s2_boons), str(s2.boons))


func _test_pinned_ui_and_reserved_hotkeys() -> void:
	_check("KEY_F9 is protected in KeyBindings.RESERVED_KEYS", KeyBindings.RESERVED_KEYS.has(KEY_F9))
	_check("ShowcaseConsole CanvasLayer sits above PlayerDeathShatter layer 95",
		ShowcaseConsole._layer != null and ShowcaseConsole._layer.layer > 95,
		str(ShowcaseConsole._layer.layer) if ShowcaseConsole._layer != null else "null")
	var ui := ShowcaseConsole.get_ui()
	_check("ShowcaseConsoleUI exists", ui != null)
	if ui != null:
		var pinned := ui.find_child("RoadshowDemoPinnedZone", true, false)
		var btn_chain := ui.find_child("RoadshowStartChainBtn", true, false) as Button
		var btn_s1 := ui.find_child("RoadshowStage1Btn", true, false) as Button
		var btn_s2 := ui.find_child("RoadshowStage2Btn", true, false) as Button
		_check("Pinned RoadshowDemoPinnedZone built in stages tab", pinned != null)
		_check("Primary chain start button exists", btn_chain != null and btn_chain.text.contains("启动路演演示"))
		_check("Stage 1 & Stage 2 quick buttons exist", btn_s1 != null and btn_s2 != null)


func _test_stage1_launch_and_retry() -> void:
	var tree := get_tree()
	# Launch Stage 1 via global F9 hotkey
	ShowcaseConsole._input(_key_event(KEY_F9, false))
	var loaded := await _wait_until_stage_path("res://maps/realms/wrath_1.tscn")
	_check("F9 hotkey launches wrath_1.tscn", loaded, ShowcaseRuntime.current_stage_path(tree))
	await _frames(3)

	var stage := ShowcaseRuntime.find_realm_stage(tree)
	var player := ShowcaseRuntime.find_player(tree)
	_check("Stage 1 roadshow_state == STAGE_1_ACTIVE",
		ShowcaseConsole.roadshow_state == ShowcaseConsole.RoadshowState.STAGE_1_ACTIVE)
	_check("Stage 1 has no opening boon/tutorial block",
		stage != null and not stage.awaiting_entry_boon and not is_instance_valid(stage.talent_orb) and not tree.paused)
	_check("Stage 1 roadshow overlay stays hidden during combat",
		ShowcaseConsole.get_roadshow_overlay() != null and not ShowcaseConsole.get_roadshow_overlay().visible)
	_check("Stage 1 player loadout == shotgun Lv1 + shotgun_original + shotgun_wide_fan",
		player != null
		and player.equipped_weapon_id == "shotgun"
		and player.equipped_weapon_level == 1
		and player.equipped_aspect_id == "shotgun_original"
		and player.get_active_hammers() == ["shotgun_wide_fan"])
	_check("Stage 1 player full HP at start",
		player != null and is_instance_valid(player.health)
		and is_equal_approx(player.health.health, player.health.max_health))
	_check("Stage 1 player has exact 8 boons",
		player != null and player.boons != null and _live_boons_match(player.boons, ShowcaseConfig.preset_roadshow_wrath_shotgun().boons),
		str(player.boons.all_equipped().size()) if player != null and player.boons != null else "null")
	_check("Stage 1 config enemy_hp_mult == 1.4", is_equal_approx(ShowcaseConsole.config.enemy_hp_mult, 1.4))
	var enemies := ShowcaseRuntime.find_enemies(tree)
	_check("Stage 1 enemies spawned & scaled to HPx1.4",
		not enemies.is_empty() and is_equal_approx(enemies[0].showcase_hp_scale, 1.4),
		str(enemies[0].showcase_hp_scale) if not enemies.is_empty() else "no enemies")

	# Simulate player death in Stage 1 -> must NOT return to StasisHub even after death shatter finishes
	player.health.apply_true_damage(99999.0, null, &"test_fatal")
	await _frames(4)
	if stage != null and stage.has_method("_on_death_shatter_completed"):
		stage._on_death_shatter_completed()
	await _frames(2)
	_check("Stage 1 death sets STAGE_1_FALLEN",
		ShowcaseConsole.roadshow_state == ShowcaseConsole.RoadshowState.STAGE_1_FALLEN)
	_check("Stage 1 death shows FALLEN retry overlay above fade layer",
		ShowcaseConsole.get_roadshow_overlay().current_mode() == RoadshowDemoOverlay.Mode.FALLEN
		and ShowcaseConsole._layer.layer > 95)
	_check("Stage 1 death does not bounce to StasisHub after shatter completes",
		ShowcaseRuntime.current_stage_path(tree) == "res://maps/realms/wrath_1.tscn")

	ShowcaseConsole._input(_key_event(KEY_R, false))
	var retried := await _wait_until_stage_path("res://maps/realms/wrath_1.tscn")
	await _frames(3)
	var player_after_retry := ShowcaseRuntime.find_player(tree)
	_check("Pressing R in Stage 1 death retries wrath_1 in STAGE_1_ACTIVE",
		retried and ShowcaseConsole.roadshow_state == ShowcaseConsole.RoadshowState.STAGE_1_ACTIVE)
	_check("Stage 1 retry restores full HP & shotgun 8 boons",
		player_after_retry != null
		and is_equal_approx(player_after_retry.health.health, player_after_retry.health.max_health)
		and player_after_retry.equipped_weapon_id == "shotgun"
		and player_after_retry.boons.all_equipped().size() == 8)


func _test_stage1_clear_portal_to_stage2() -> void:
	var tree := get_tree()
	var stage := ShowcaseRuntime.find_realm_stage(tree)
	_check("Stage 1 active before clear", stage != null and stage.roadshow_demo_stage == 1)

	# Clear all remaining waves cleanly
	stage._waves_spawned = stage.total_waves()
	for enemy in ShowcaseRuntime.find_enemies(tree):
		if is_instance_valid(enemy) and is_instance_valid(enemy.health) and not enemy.health.is_dead():
			enemy.health.apply_true_damage(99999.0, null, &"test_clear")
	await _frames(5)

	_check("Stage 1 clear skips talent orb & boon picker",
		not is_instance_valid(stage.talent_orb) and not is_instance_valid(stage.selection))
	_check("Stage 1 clear immediately unlocks single Fear Boss exit portal",
		stage.exit_ready and stage.exit_door_entries.size() == 1)
	_check("Stage 1 clear moves state to STAGE_1_PORTAL_READY",
		ShowcaseConsole.roadshow_state == ShowcaseConsole.RoadshowState.STAGE_1_PORTAL_READY)
	_check("Stage 1 clear shows portal hint strip",
		ShowcaseConsole.get_roadshow_overlay().current_mode() == RoadshowDemoOverlay.Mode.PORTAL_HINT)
	var gate_label := stage.exit_door_entries[0].get("label") as Label3D if not stage.exit_door_entries.is_empty() else null
	_check("Single portal displays Fear Boss handoff prompt",
		gate_label != null and gate_label.text.contains("恐惧首领"),
		gate_label.text if gate_label != null else "null")

	# Walk through the single Stage 1 portal (after 0.35s walk guard) -> seamless jump to Stage 2 fear_boss
	var door_node := stage.exit_door_entries[0].get("node") as Node3D if not stage.exit_door_entries.is_empty() else null
	_check("Stage 1 single portal node exists", door_node != null)
	if door_node != null and is_instance_valid(stage.player):
		stage._roadshow_portal_walk_guard = 0.0
		stage.player.global_position = door_node.global_position + Vector3(0.0, 0.2, 0.5)
	var entered_s2 := await _wait_until_stage_path("res://maps/realms/fear_boss.tscn")
	await _frames(4)
	_check("Walking through Stage 1 portal seamlessly loads fear_boss.tscn",
		entered_s2, ShowcaseRuntime.current_stage_path(tree))

	var stage2 := ShowcaseRuntime.find_realm_stage(tree)
	var player2 := ShowcaseRuntime.find_player(tree)
	_check("Stage 2 state == STAGE_2_ACTIVE",
		ShowcaseConsole.roadshow_state == ShowcaseConsole.RoadshowState.STAGE_2_ACTIVE)
	_check("Stage 2 overlay hidden during boss fight",
		not ShowcaseConsole.get_roadshow_overlay().visible)
	_check("Stage 2 auto-equips obsidian_pistol Lv1 + pistol_split_eye + pistol_exec_refund",
		player2 != null
		and player2.equipped_weapon_id == "obsidian_pistol"
		and player2.equipped_weapon_level == 1
		and player2.equipped_aspect_id == "pistol_split_eye"
		and player2.get_active_hammers() == ["pistol_exec_refund"])
	_check("Stage 2 auto-equips exact 9 boons",
		player2 != null and player2.boons != null and _live_boons_match(player2.boons, ShowcaseConfig.preset_roadshow_fear_boss_pistol().boons),
		str(player2.boons.all_equipped().size()) if player2 != null and player2.boons != null else "null")
	_check("Stage 2 player full HP & enemy_hp_mult == 1.0",
		player2 != null
		and is_equal_approx(player2.health.health, player2.health.max_health)
		and is_equal_approx(ShowcaseConsole.config.enemy_hp_mult, 1.0)
		and stage2 != null and stage2.roadshow_demo_stage == 2)


func _test_stage2_retry_and_boss_clear() -> void:
	var tree := get_tree()
	var player2 := ShowcaseRuntime.find_player(tree)
	player2.health.apply_true_damage(99999.0, null, &"test_fatal")
	await _frames(4)
	_check("Stage 2 death sets STAGE_2_FALLEN",
		ShowcaseConsole.roadshow_state == ShowcaseConsole.RoadshowState.STAGE_2_FALLEN)

	ShowcaseConsole._input(_key_event(KEY_R, false))
	var retried_s2 := await _wait_until_stage_path("res://maps/realms/fear_boss.tscn")
	await _frames(4)
	var player2_retry := ShowcaseRuntime.find_player(tree)
	_check("Stage 2 death R retries fear_boss directly with pistol preset",
		retried_s2
		and ShowcaseConsole.roadshow_state == ShowcaseConsole.RoadshowState.STAGE_2_ACTIVE
		and player2_retry != null
		and player2_retry.equipped_weapon_id == "obsidian_pistol"
		and player2_retry.boons.all_equipped().size() == 9)

	# Defeat Fear Boss in Stage 2
	var stage2 := ShowcaseRuntime.find_realm_stage(tree)
	for enemy in ShowcaseRuntime.find_enemies(tree):
		if is_instance_valid(enemy) and is_instance_valid(enemy.health) and not enemy.health.is_dead():
			enemy.health.apply_true_damage(999999.0, null, &"test_boss_clear")
	await _frames(6)

	_check("Stage 2 boss defeat skips boss shard & keepsake box",
		not is_instance_valid(stage2.shard) and not is_instance_valid(stage2.keepsake_box))
	_check("Stage 2 boss defeat transitions to COMPLETED",
		ShowcaseConsole.roadshow_state == ShowcaseConsole.RoadshowState.COMPLETED)
	_check("Stage 2 boss defeat pauses tree so player cannot fall into abyss",
		tree.paused)
	_check("Stage 2 boss defeat displays restrained completion banner",
		ShowcaseConsole.get_roadshow_overlay().current_mode() == RoadshowDemoOverlay.Mode.COMPLETED
		and ShowcaseConsole.get_roadshow_overlay().visible)
	# Verify COMPLETED state cannot be overwritten by a late death callback & Tab does not open BuildInspector
	ShowcaseConsole._on_roadshow_player_fallen(stage2, &"void")
	_check("COMPLETED state ignores late player_fallen callbacks",
		ShowcaseConsole.roadshow_state == ShowcaseConsole.RoadshowState.COMPLETED)
	ShowcaseConsole._input(_key_event(KEY_TAB, false))
	await _frames(2)
	_check("BuildInspector stays closed while COMPLETED banner is visible",
		stage2.hud == null or stage2.hud.inspector == null or not stage2.hud.inspector.visible)


func _test_ctrl_f9_and_exit_cleanup() -> void:
	var tree := get_tree()
	# Ctrl+F9 jumps directly into Stage 2
	ShowcaseConsole._input(_key_event(KEY_F9, true))
	var loaded_s2 := await _wait_until_stage_path("res://maps/realms/fear_boss.tscn")
	await _frames(3)
	_check("Ctrl+F9 jumps directly into Stage 2 fear_boss",
		loaded_s2 and ShowcaseConsole.roadshow_state == ShowcaseConsole.RoadshowState.STAGE_2_ACTIVE)

	# Manual regular stage teleport via ShowcaseConsole cleanly exits roadshow chain state
	var ok_manual := await ShowcaseConsole.teleport_to_stage_and_wait("res://maps/realms/sloth_1.tscn")
	_check("Manual console teleport exits roadshow state cleanly",
		ok_manual and not ShowcaseConsole.is_roadshow_active()
		and not ShowcaseConsole.get_roadshow_overlay().visible)

	# Re-enter Stage 2, apply non-roadshow preset -> must exit roadshow mode cleanly
	var reentered := await ShowcaseConsole.start_roadshow_stage_and_wait(2)
	_check("start_roadshow_stage_and_wait(2) succeeds", reentered and ShowcaseConsole.is_roadshow_active())
	ShowcaseConsole.apply_builtin_preset("wrath_gatling")
	_check("Applying non-roadshow preset exits roadshow state cleanly", not ShowcaseConsole.is_roadshow_active())

	# Re-enter Stage 2 and exit cleanly to title screen (with allow_cli_bypass == false)
	var reentered2 := await ShowcaseConsole.start_roadshow_stage_and_wait(2)
	_check("Re-entering Stage 2 succeeds", reentered2 and ShowcaseConsole.is_roadshow_active())
	var back_title := await ShowcaseConsole.exit_roadshow_to_title_and_wait()
	var title_scene := tree.current_scene
	_check("Exit roadshow to title loads game_start.tscn with allow_cli_bypass == false & releases sandbox",
		back_title
		and title_scene != null
		and title_scene.get("allow_cli_bypass") == false
		and not ShowcaseConsole.is_roadshow_active()
		and not ShowcaseConsole.config.active
		and not MetaProgression.showcase_no_persist)


func _boons_match(actual: Array[Dictionary], expected: Array) -> bool:
	if actual.size() != expected.size():
		return false
	for i in expected.size():
		var a := actual[i]
		var e: Dictionary = expected[i]
		if str(a.get("id", "")) != str(e["id"]) \
				or int(a.get("level", -1)) != int(e["level"]) \
				or int(a.get("rarity", -1)) != int(e["rarity"]):
			return false
	return true


func _live_boons_match(inv: Node, expected: Array[Dictionary]) -> bool:
	if inv == null:
		return false
	var equipped: Array = inv.all_equipped()
	if equipped.size() != expected.size():
		return false
	var owned := {}
	for card in equipped:
		if card is BoonData:
			owned[(card as BoonData).id] = true
	for e in expected:
		var bid := str(e["id"])
		if not owned.has(bid):
			return false
		if int(inv.get_boon_level(bid)) != int(e["level"]):
			return false
		if int(inv.boon_rarities.get(bid, -1)) != int(e["rarity"]):
			return false
	return true


func _snapshot_meta_state() -> Dictionary:
	var files := {}
	for slot_id in [MetaSaveSlots.SLOT_FRESH, MetaSaveSlots.SLOT_MID, MetaSaveSlots.SLOT_FULL]:
		var p := MetaSaveSlots.slot_path(slot_id, "", _test_meta_root)
		files[p] = FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else PackedByteArray()
	var idx_path := MetaSaveSlots.index_path("", _test_meta_root)
	files[idx_path] = FileAccess.get_file_as_bytes(idx_path) if FileAccess.file_exists(idx_path) else PackedByteArray()
	return files


func _test_formal_save_slots_untouched(before: Dictionary) -> void:
	var after := _snapshot_meta_state()
	var intact := true
	for key in before.keys():
		if before[key] != after.get(key, PackedByteArray()):
			intact = false
	_check("Formal MetaSaveSlots untouched byte-for-byte after full roadshow demo flow", intact)


func _remove_dir_recursive(abs_dir: String) -> void:
	var d := DirAccess.open(abs_dir)
	if d == null:
		return
	d.list_dir_begin()
	var fname := d.get_next()
	while not fname.is_empty():
		if fname != "." and fname != "..":
			var full := abs_dir.path_join(fname)
			if d.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		fname = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(abs_dir)
