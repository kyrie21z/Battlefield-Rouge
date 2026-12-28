extends Node
## Headless integration test for ShowcaseConsole:
## 1. Hotkey open/close, pause & mouse-mode restoration, KeyBindings protection, and MetaSaveSlots isolation
## 2. Live hot-swap of all 5 primary weapons, Lv1-5, aspects, hammers (capped & unrestricted), and keepsakes
## 3. Prerequisite-free boons, Lv1-5 & rarity edits, max/clear, and both built-in starter presets
## 4. Enemy HP/damage/speed scaling (existing + newly spawned), AI freeze, clear/spawn, and player assists
## 5. Cross-stage teleport (wrath_1 -> fear_boss) preserving full loadout, boons, and tuning
## 6. Preset store save/load/delete and JSON import/export roundtrip consistency

var _checks := 0
var _failures := 0
var _orig_preset_path := ""
var _test_preset_path := ""
var _orig_meta_root := ""
var _test_meta_root := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	# Keep this test runner alive across ShowcaseConsole.teleport_to_stage() scene swaps.
	tree.current_scene = null
	tree.create_timer(90.0).timeout.connect(func():
		print("[FAIL] showcase_console_test timed out")
		tree.quit(2)
	)

	_orig_preset_path = ShowcaseConsole.preset_store.store_path
	_test_preset_path = "user://showcase_presets_test_%d.json" % OS.get_process_id()
	ShowcaseConsole.preset_store.store_path = _test_preset_path
	_remove_file(_test_preset_path)

	# Snapshot formal MetaSaveSlots in an isolated test slot root so we can prove byte-for-byte zero mutation.
	_orig_meta_root = MetaProgression.slot_root_dir
	_test_meta_root = "user://showcase_meta_guard_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_test_meta_root))
	MetaProgression.slot_root_dir = _test_meta_root
	MetaProgression.active_slot = MetaSaveSlots.SLOT_FRESH
	MetaProgression.load_save()
	MetaProgression.save()
	var meta_before := _snapshot_meta_state()

	_test_keybindings_and_ui_layout()
	await _test_open_close_pause_and_mouse()
	await _test_modal_stack_input_and_no_softlock()
	await _test_weapons_aspects_hammers_keepsakes()
	await _test_boons_and_builtin_presets()
	await _test_live_inrun_boon_not_wiped_by_assist()
	await _test_enemy_scaling_and_player_assists()
	await _test_cross_stage_teleport_preservation()
	_test_preset_persistence_and_json_roundtrip()
	_test_formal_save_slots_untouched(meta_before)

	# Cleanup and restore global state cleanly.
	ShowcaseConsole.close(true)
	ShowcaseConsole.reset_all_overrides()
	ShowcaseConsole.preset_store.store_path = _orig_preset_path
	_remove_file(_test_preset_path)
	MetaProgression.showcase_no_persist = false
	MetaProgression.slot_root_dir = _orig_meta_root
	_remove_dir_recursive(ProjectSettings.globalize_path(_test_meta_root))

	var ok := _failures == 0
	print("SHOWCASE_CONSOLE_TEST %s (%d checks, %d failed)" % [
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


func _key_event(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	return ev


func _snapshot_meta_state() -> Dictionary:
	var files := {}
	for slot_id in [MetaSaveSlots.SLOT_FRESH, MetaSaveSlots.SLOT_MID, MetaSaveSlots.SLOT_FULL]:
		var p := MetaSaveSlots.slot_path(slot_id, "", _test_meta_root)
		files[p] = FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else "__MISSING__"
	var idx_path := MetaSaveSlots.index_path("", _test_meta_root)
	files[idx_path] = FileAccess.get_file_as_string(idx_path) if FileAccess.file_exists(idx_path) else "__MISSING__"
	return {
		"files": files,
		"equipped_weapon": MetaProgression.equipped_weapon,
		"weapon_levels": MetaProgression.weapon_levels.duplicate(true),
		"equipped_aspects": MetaProgression.equipped_aspects.duplicate(true),
		"equipped_keepsake": MetaProgression.equipped_keepsake,
		"discovered_count": MetaProgression.discovered_boons.size(),
	}


func _test_keybindings_and_ui_layout() -> void:
	print("== 1. KeyBindings protection & Crystal UI structure")
	_check("backtick (`) is reserved in KeyBindings", not KeyBindings.can_bind(_key_event(KEY_QUOTELEFT)))
	_check("F10 is reserved in KeyBindings", not KeyBindings.can_bind(_key_event(KEY_F10)))
	_check("toggle_showcase_console action registered", InputMap.has_action("toggle_showcase_console"))
	var ui := ShowcaseConsole.get_ui()
	_check("ShowcaseConsoleUI instantiated on high CanvasLayer", ui != null and ui.get_parent() is CanvasLayer and (ui.get_parent() as CanvasLayer).layer >= 60)
	_check("ShowcaseConsoleUI has 6 tabs", ShowcaseConsoleUI.TAB_DEFS.size() == 6)
	for i in 6:
		ShowcaseConsole.select_tab(i)
	_check("all 6 tabs switch cleanly", ui.active_tab_index() == 5)
	ShowcaseConsole.select_tab(0)


func _test_open_close_pause_and_mouse() -> void:
	print("== 2. Open/close hotkeys, pause tree, and mouse capture restore")
	var ok_jump := await ShowcaseConsole.teleport_to_stage_and_wait("res://maps/realms/wrath_1.tscn")
	_check("loaded wrath_1.tscn cleanly", ok_jump)
	await _frames(2)

	var before_captures := ShowcaseConsole.capture_requests
	get_tree().paused = false
	ShowcaseConsole._input(_key_event(KEY_QUOTELEFT))
	_check("backtick opens ShowcaseConsole", ShowcaseConsole.is_open())
	_check("opening pauses SceneTree", get_tree().paused)
	_check("opening releases mouse (VISIBLE)", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)

	# Pressing Esc closes ShowcaseConsole without leaving tree paused.
	ShowcaseConsole._input(_key_event(KEY_ESCAPE))
	_check("Esc closes ShowcaseConsole", not ShowcaseConsole.is_open())
	_check("closing unpauses SceneTree", not get_tree().paused)
	_check("closing requests combat mouse capture", ShowcaseConsole.capture_requests == before_captures + 1)

	# F10 also toggles open/close cleanly.
	ShowcaseConsole._input(_key_event(KEY_F10))
	_check("F10 opens ShowcaseConsole", ShowcaseConsole.is_open())
	ShowcaseConsole._input(_key_event(KEY_F10))
	_check("F10 closes ShowcaseConsole", not ShowcaseConsole.is_open())

	# Respect pre-existing paused state (e.g. opened over PauseMenu or BoonPicker).
	get_tree().paused = true
	ShowcaseConsole.open()
	_check("opens cleanly while already paused", ShowcaseConsole.is_open() and get_tree().paused)
	ShowcaseConsole.close()
	_check("closing preserves pre-existing paused state", not ShowcaseConsole.is_open() and get_tree().paused)
	get_tree().paused = false


func _test_modal_stack_input_and_no_softlock() -> void:
	print("== 2b. Real Viewport.push_input over PauseMenu & BuildInspector (P1-1 regression)")
	var stage := ShowcaseRuntime.find_realm_stage(get_tree())
	_check("RealmStage HUD available for modal stack test", stage != null and is_instance_valid(stage.hud))
	if stage == null or not is_instance_valid(stage.hud):
		return

	# Path A: PauseMenu open -> F10 opens ShowcaseConsole, ESC closes ShowcaseConsole only.
	var pause_menu: PauseMenu = stage.hud.get("pause_menu") as PauseMenu
	if pause_menu != null:
		PauseMenu.allow_headless = true
		var opened_pause := pause_menu.try_open()
		await _frames(1)
		_check("PauseMenu opened for overlap check", opened_pause and pause_menu.is_open())
		get_tree().root.push_input(_key_event(KEY_F10))
		await _frames(1)
		_check("F10 opens ShowcaseConsole while PauseMenu is open", ShowcaseConsole.is_open())
		get_tree().root.push_input(_key_event(KEY_ESCAPE))
		await _frames(1)
		_check("ESC closes ShowcaseConsole without closing PauseMenu",
			not ShowcaseConsole.is_open() and pause_menu.is_open() and get_tree().paused)
		pause_menu.close(true)
		await _frames(1)
		PauseMenu.allow_headless = false
		_check("closing PauseMenu unpauses cleanly", not get_tree().paused)

	# Path B: BuildInspector open -> F10 opens ShowcaseConsole, ESC closes ShowcaseConsole only (no soft-lock).
	var inspector: BuildInspector = stage.hud.get("inspector") as BuildInspector
	if inspector != null:
		inspector.try_open()
		await _frames(1)
		_check("BuildInspector opened for overlap check", inspector.opened and get_tree().paused)
		get_tree().root.push_input(_key_event(KEY_F10))
		await _frames(1)
		_check("F10 opens ShowcaseConsole over BuildInspector", ShowcaseConsole.is_open())
		get_tree().root.push_input(_key_event(KEY_ESCAPE))
		await _frames(1)
		_check("ESC closes ShowcaseConsole without closing underlying BuildInspector",
			not ShowcaseConsole.is_open() and inspector.opened and get_tree().paused)
		inspector.close(true)
		await _frames(1)
		_check("closing BuildInspector leaves tree unpaused (no soft-lock)",
			not inspector.opened and not get_tree().paused)


func _test_weapons_aspects_hammers_keepsakes() -> void:
	print("== 3. Live hot-swap: 5 weapons, Lv1-5, aspects, hammers & keepsakes")
	var player := ShowcaseRuntime.find_player(get_tree())
	_check("live Player found in wrath_1", player != null)
	if player == null:
		return

	for wid in ["obsidian_pistol", "rifle", "shotgun", "gatling", "laser"]:
		ShowcaseConsole.set_weapon(wid)
		_check("hot-swapped weapon to %s" % wid,
			player.equipped_weapon_id == wid
			and player.weapon != null
			and player.weapon.data != null
			and player.weapon.data.weapon_id == wid
			and is_instance_valid(player.weapon._view),
			"got=%s" % player.equipped_weapon_id)

	ShowcaseConsole.set_weapon("gatling")
	ShowcaseConsole.set_weapon_level(5)
	_check("weapon level updated live to Lv5", player.equipped_weapon_level == 5)
	ShowcaseConsole.set_aspect("gatling_surge")
	ShowcaseConsole.set_aspect_rank(3)
	_check("weapon aspect updated live to gatling_surge rank 3",
		player.equipped_aspect_id == "gatling_surge" and player.equipped_aspect_rank == 3)

	# Hammer 2-cap & mutual exclusion enforcement by default
	ShowcaseConsole.set_unrestricted_hammers(false)
	ShowcaseConsole.toggle_hammer("gatling_maglev_spin")
	ShowcaseConsole.toggle_hammer("gatling_critical_melt")
	_check("equipped 2 valid hammers", player.get_active_hammers().size() == 2)
	ShowcaseConsole.toggle_hammer("gatling_vent_blast")
	_check("mutually exclusive / 3rd hammer blocked by default",
		not player.has_hammer("gatling_vent_blast") and player.get_active_hammers().size() == 2)

	# Unrestricted experiment mode unlocks cap & mutual exclusion
	ShowcaseConsole.set_unrestricted_hammers(true)
	ShowcaseConsole.toggle_hammer("gatling_vent_blast")
	ShowcaseConsole.toggle_hammer("gatling_twin_ap")
	_check("unrestricted mode equips exclusive + >2 hammers simultaneously",
		player.has_hammer("gatling_critical_melt")
		and player.has_hammer("gatling_vent_blast")
		and player.has_hammer("gatling_twin_ap")
		and player.get_active_hammers().size() == 4)
	ShowcaseConsole.set_unrestricted_hammers(false)

	# Keepsake live swap (memory only) + rank & flawless_pebble bonus keys (P1-3 regression)
	var stage := ShowcaseRuntime.find_realm_stage(get_tree())
	ShowcaseConsole.set_keepsake("fear_monocle")
	ShowcaseConsole.set_keepsake_rank(3)
	_check("keepsake switched in memory to fear_monocle", RunDirector.run_keepsake_id == "fear_monocle")
	_check("fear_monocle 3★ updates stage.keepsake_sin_rare_bonus[FEAR] to 0.20",
		stage != null and is_equal_approx(float(stage.keepsake_sin_rare_bonus.get(BoonData.Sin.FEAR, 0.0)),
			KeepsakeCatalog.rare_epic_bonus("fear_monocle", 3)))
	var prev_stacks := RunDirector.flawless_pebble_stacks
	RunDirector.flawless_pebble_stacks = 2
	ShowcaseConsole.set_keepsake("flawless_pebble")
	ShowcaseConsole.set_keepsake_rank(3)
	var kb := player.boons.keepsake_bonuses()
	_check("flawless_pebble sets BoonManager flawless_damage_bonus & flawless_speed_bonus keys",
		float(kb.get("flawless_damage_bonus", 0.0)) > 0.0 and float(kb.get("flawless_speed_bonus", 0.0)) > 0.0)
	RunDirector.flawless_pebble_stacks = prev_stacks


func _test_boons_and_builtin_presets() -> void:
	print("== 4. Prerequisite-free boons, level/rarity, max/clear & starter presets")
	var player := ShowcaseRuntime.find_player(get_tree())
	if player == null:
		return

	ShowcaseConsole.clear_boons()
	_check("clear_boons removes all boons", player.boons.all_equipped().is_empty())

	# Prerequisite-free Dual boon equip
	ShowcaseConsole.toggle_boon("dual_spiteful_deluge")
	_check("Dual boon equips without core prerequisites",
		player.boons.has("dual_spiteful_deluge") and player.boons.bypass_dual_prereqs)

	# Level & rarity adjustment on regular boon
	ShowcaseConsole.toggle_boon("wrath_gun_cannon")
	ShowcaseConsole.set_boon_level("wrath_gun_cannon", 4)
	ShowcaseConsole.set_boon_rarity("wrath_gun_cannon", BoonData.Rarity.EPIC)
	_check("boon level & rarity updated live",
		player.boons.get_boon_level("wrath_gun_cannon") == 4
		and int(player.boons.boon_rarities.get("wrath_gun_cannon", -1)) == BoonData.Rarity.EPIC)

	ShowcaseConsole.max_out_boons()
	_check("max_out_boons sets equipped boons to Legendary Lv5",
		player.boons.get_boon_level("wrath_gun_cannon") == 5
		and int(player.boons.boon_rarities.get("wrath_gun_cannon", -1)) == BoonData.Rarity.LEGENDARY)

	# Built-in preset 1: Wrath Gatling Meltflow
	ShowcaseConsole.apply_builtin_preset("wrath_gatling")
	_check("wrath_gatling preset equips gatling_surge + twin hammers + core/dual/pride boons",
		player.equipped_weapon_id == "gatling"
		and player.equipped_aspect_id == "gatling_surge"
		and player.has_hammer("gatling_maglev_spin")
		and player.has_hammer("gatling_critical_melt")
		and player.boons.has("wrath_gun_cannon")
		and player.boons.has("dual_spiteful_deluge")
		and player.boons.has("pride_gun_pulse")
		and player.boons.has("pride_gun_dash"))

	# Built-in preset 2: Fear Shotgun Core-Crack
	ShowcaseConsole.apply_builtin_preset("fear_shotgun")
	_check("fear_shotgun preset equips shotgun_judgment + twin hammers + core/dual/pride boons",
		player.equipped_weapon_id == "shotgun"
		and player.equipped_aspect_id == "shotgun_judgment"
		and player.has_hammer("shotgun_double_barrel")
		and player.has_hammer("shotgun_delayed_detonate")
		and player.boons.has("fear_gaze_pierce")
		and player.boons.has("sorrow_blade_tide")
		and player.boons.has("dual_frozen_paranoia")
		and player.boons.has("pride_gun_pulse")
		and player.boons.has("pride_gun_blade"))


func _test_live_inrun_boon_not_wiped_by_assist() -> void:
	print("== 4b. Single assist toggle preserves in-run acquired boons (P1-2 regression)")
	var player := ShowcaseRuntime.find_player(get_tree())
	if player == null:
		return
	ShowcaseConsole.clear_boons()
	ShowcaseConsole.set_god_mode(true)
	# Simulate player picking up a boon from a normal room pedestal after enabling God Mode.
	var wrath_card := ShowcaseConfig.boon_by_id("wrath_gun_cannon")
	player.boons.equip(wrath_card)
	await _frames(1)
	ShowcaseConsole.open()
	ShowcaseConsole.toggle_boon("sorrow_blade_tide")
	ShowcaseConsole.close()
	_check("in-run acquired boon survives reopening console & toggling another boon",
		player.boons.has("wrath_gun_cannon") and player.boons.has("sorrow_blade_tide"))
	ShowcaseConsole.set_god_mode(false)


func _test_enemy_scaling_and_player_assists() -> void:
	print("== 5. Enemy scaling, AI freeze, spawn/clear & player assists")
	var player := ShowcaseRuntime.find_player(get_tree())
	var enemies := ShowcaseRuntime.find_enemies(get_tree())
	_check("wrath_1 has living enemies", not enemies.is_empty())
	if player == null or enemies.is_empty():
		return

	var target := enemies[0]
	var base_max_hp := target.health.max_health
	var base_speed := target.run_speed

	ShowcaseConsole.set_enemy_hp_mult(2.5)
	ShowcaseConsole.set_enemy_speed_mult(1.5)
	_check("existing enemy HP scaled 2.5x", is_equal_approx(target.health.max_health, base_max_hp * 2.5),
		"before=%.1f after=%.1f" % [base_max_hp, target.health.max_health])
	_check("existing enemy speed scaled 1.5x", is_equal_approx(target.run_speed, base_speed * 1.5),
		"before=%.2f after=%.2f" % [base_speed, target.run_speed])

	# Newly spawned enemy inherits multipliers
	var count_before := ShowcaseRuntime.living_enemy_count(get_tree())
	var spawned_ok := ShowcaseConsole.spawn_test_enemy()
	await _frames(2)
	var after_enemies := ShowcaseRuntime.find_enemies(get_tree())
	var newest := after_enemies[after_enemies.size() - 1]
	_check("spawn_test_enemy adds enemy inheriting 2.5x HP & 1.5x speed",
		spawned_ok
		and ShowcaseRuntime.living_enemy_count(get_tree()) == count_before + 1
		and is_equal_approx(newest.showcase_hp_scale, 2.5)
		and is_equal_approx(newest.showcase_tempo_scale, 1.5))

	# AI freeze / unfreeze
	ShowcaseConsole.set_enemies_frozen(true)
	_check("freeze enemies disables enemy physics_process", not target.is_physics_processing() and target.showcase_ai_frozen)
	ShowcaseConsole.set_enemies_frozen(false)
	_check("unfreeze enemies restores enemy physics_process", target.is_physics_processing() and not target.showcase_ai_frozen)

	# Enemy damage multiplier (0.0x vs 2.0x)
	ShowcaseConsole.set_god_mode(false)
	ShowcaseConsole.set_lock_one_hp(false)
	player.health.clear_hurt_grace()
	player.health.health = player.health.max_health
	ShowcaseConsole.set_enemy_damage_mult(0.0)
	var zero_dealt := player.health.apply_damage(20.0, Hitbox.BodyPart.BODY, target, {"true_damage": true})
	_check("enemy_damage_mult=0.0 deals 0 damage", is_equal_approx(zero_dealt, 0.0))

	ShowcaseConsole.set_enemy_damage_mult(2.0)
	player.health.clear_hurt_grace()
	var doubled := player.health.apply_damage(10.0, Hitbox.BodyPart.BODY, target, {"true_damage": true})
	_check("enemy_damage_mult=2.0 doubles enemy damage", is_equal_approx(doubled, 20.0), "dealt=%.2f" % doubled)
	ShowcaseConsole.set_enemy_damage_mult(1.0)

	# Player damage multiplier (4.0x)
	ShowcaseConsole.set_player_damage_mult(4.0)
	var hp_before_hit := target.health.health
	var p_dealt := target.health.apply_damage(10.0, Hitbox.BodyPart.BODY, player, {"true_damage": true})
	_check("player_damage_mult=4.0 scales player damage to enemy 4x",
		is_equal_approx(p_dealt, 40.0) and is_equal_approx(hp_before_hit - target.health.health, 40.0),
		"dealt=%.2f" % p_dealt)

	# Lock 1 HP preserves hurt feedback without dying
	var damaged_events := [0]
	var dmg_cb := func(_amt: float, _part: int, _src: Node): damaged_events[0] += 1
	player.health.damaged.connect(dmg_cb)
	ShowcaseConsole.set_lock_one_hp(true)
	player.health.clear_hurt_grace()
	player.health.apply_damage(99999.0, Hitbox.BodyPart.BODY, target, {"true_damage": true})
	_check("lock_one_hp clamps player HP at 1 and emits damaged feedback without dying",
		is_equal_approx(player.health.health, 1.0) and not player.health.is_dead() and damaged_events[0] > 0,
		"hp=%.2f events=%d" % [player.health.health, damaged_events[0]])
	player.health.damaged.disconnect(dmg_cb)

	# God mode blocks all damage
	ShowcaseConsole.heal_player_full()
	_check("heal_player_full restores max HP", is_equal_approx(player.health.health, player.health.max_health))
	ShowcaseConsole.set_god_mode(true)
	var god_dealt := player.health.apply_damage(99999.0, Hitbox.BodyPart.BODY, target, {"true_damage": true})
	_check("god_mode blocks all incoming damage", is_equal_approx(god_dealt, 0.0) and is_equal_approx(player.health.health, player.health.max_health))
	ShowcaseConsole.set_god_mode(false)

	# Infinite ammo & zero overheat on Gatling
	ShowcaseConsole.set_weapon("gatling")
	ShowcaseConsole.set_infinite_ammo_zero_heat(true)
	var ammo_before := player.weapon.ammo
	player.weapon._cooldown = 0.0
	player.weapon.try_fire()
	player.weapon._cooldown = 0.0
	player.weapon.try_fire()
	_check("infinite_ammo_zero_heat keeps ammo full and overheat at 0",
		player.weapon.ammo == ammo_before and is_equal_approx(player.weapon.overheat_heat, 0.0) and not player.weapon.is_overheated())

	# Zero cooldowns refills dash + C pulse
	ShowcaseConsole.set_zero_cooldowns(true)
	player.dash._charges = 0
	player.dash._recharge_left = 2.0
	player.boons.pulse_cooldown_remaining = 6.0
	await _frames(2)
	_check("zero_cooldowns refills dash charges and resets C pulse cooldown",
		player.dash._charges == player.dash.max_charges and is_equal_approx(player.boons.pulse_cooldown_remaining, 0.0))

	# Hide HUD toggle
	var stage := ShowcaseRuntime.find_realm_stage(get_tree())
	ShowcaseConsole.set_hide_hud(true)
	_check("hide_hud hides RealmHUD cleanly", stage != null and stage.hud != null and stage.hud.cinematic_hidden)
	ShowcaseConsole.set_hide_hud(false)
	_check("hide_hud=false restores RealmHUD", stage != null and stage.hud != null and not stage.hud.cinematic_hidden)

	# Time scale
	ShowcaseConsole.set_time_scale(0.5)
	await _frames(1)
	_check("time_scale applies 0.5x cleanly when unpaused", is_equal_approx(Engine.time_scale, 0.5))
	ShowcaseConsole.set_time_scale(1.0)

	# Clear living enemies
	var killed := ShowcaseConsole.clear_enemies()
	_check("clear_enemies kills all living enemies",
		killed > 0 and ShowcaseRuntime.living_enemy_count(get_tree()) == 0,
		"killed=%d remaining=%d" % [killed, ShowcaseRuntime.living_enemy_count(get_tree())])


func _test_cross_stage_teleport_preservation() -> void:
	print("== 6. Cross-stage teleport (wrath_1 -> fear_boss) preserves full loadout & tuning")
	ShowcaseConsole.apply_builtin_preset("fear_shotgun")
	ShowcaseConsole.set_enemy_hp_mult(1.8)
	ShowcaseConsole.set_enemy_speed_mult(1.25)
	ShowcaseConsole.set_lock_one_hp(true)
	ShowcaseConsole.set_infinite_ammo_zero_heat(true)
	ShowcaseConsole.set_player_damage_mult(2.5)

	var ok_wrath := await ShowcaseConsole.teleport_to_stage_and_wait("res://maps/realms/wrath_1.tscn")
	_check("teleported to wrath_1.tscn", ok_wrath)
	var p1 := ShowcaseRuntime.find_player(get_tree())
	_check("wrath_1 preserved shotgun_judgment + hammers + boons + assists",
		p1 != null
		and p1.equipped_weapon_id == "shotgun"
		and p1.equipped_weapon_level == 5
		and p1.equipped_aspect_id == "shotgun_judgment"
		and p1.has_hammer("shotgun_double_barrel")
		and p1.has_hammer("shotgun_delayed_detonate")
		and p1.boons.has("fear_gaze_pierce")
		and p1.boons.has("dual_frozen_paranoia")
		and p1.boons.has("pride_gun_blade")
		and p1.weapon.infinite_ammo
		and is_equal_approx(p1.health.min_health_floor, 1.0))

	var ok_boss := await ShowcaseConsole.teleport_to_stage_and_wait("res://maps/realms/fear_boss.tscn")
	_check("teleported to fear_boss.tscn", ok_boss)
	var p2 := ShowcaseRuntime.find_player(get_tree())
	var boss_stage := ShowcaseRuntime.find_realm_stage(get_tree())
	_check("fear_boss preserved full loadout, boons & player assists",
		p2 != null
		and p2.equipped_weapon_id == "shotgun"
		and p2.equipped_weapon_level == 5
		and p2.equipped_aspect_id == "shotgun_judgment"
		and p2.has_hammer("shotgun_double_barrel")
		and p2.has_hammer("shotgun_delayed_detonate")
		and p2.boons.has("fear_gaze_pierce")
		and p2.boons.has("sorrow_blade_tide")
		and p2.boons.has("dual_frozen_paranoia")
		and p2.boons.has("pride_gun_pulse")
		and p2.boons.has("pride_gun_blade")
		and p2.weapon.infinite_ammo
		and p2.weapon.zero_overheat
		and is_equal_approx(p2.health.min_health_floor, 1.0))
	_check("fear_boss enemy/boss inherited 1.8x HP, 1.25x speed & 2.5x player damage mult",
		boss_stage != null
		and is_instance_valid(boss_stage.boss)
		and is_equal_approx(boss_stage.boss.showcase_hp_scale, 1.8)
		and is_equal_approx(boss_stage.boss.showcase_tempo_scale, 1.25)
		and is_equal_approx(boss_stage.boss.health.incoming_damage_multiplier, 2.5))


func _test_preset_persistence_and_json_roundtrip() -> void:
	print("== 7. Preset store persistence & JSON export/import roundtrip")
	var expected_dict := ShowcaseConsole.config.to_dict()
	var save_res := ShowcaseConsole.save_named_preset("恐惧喷子路演方案")
	_check("saved named preset to isolated user:// JSON", bool(save_res.get("ok", false)) and FileAccess.file_exists(_test_preset_path))

	var all_saved := ShowcaseConsole.preset_store.load_all()
	_check("preset list returns saved entry", all_saved.size() == 1 and str(all_saved[0].get("name", "")) == "恐惧喷子路演方案")

	# Export JSON, mutate current config, then import JSON and assert exact equality
	var exported := ShowcaseConsole.export_config_json()
	ShowcaseConsole.apply_builtin_preset("wrath_gatling")
	_check("config changed to wrath_gatling before roundtrip restore", ShowcaseConsole.config.weapon_id == "gatling")

	var import_res := ShowcaseConsole.import_config_json(exported, false)
	_check("import_config_json succeeded", bool(import_res.get("ok", false)))
	var restored_dict := ShowcaseConsole.config.to_dict()
	_check("JSON roundtrip matches original config exactly", JSON.stringify(restored_dict) == JSON.stringify(expected_dict))

	# Alias normalization ("pistol" -> "obsidian_pistol") and bad JSON rejection
	var alias_res := ShowcaseConfig.from_json('{"weapon_id":"pistol","weapon_level":3,"boons":[]}')
	_check("JSON alias 'pistol' normalizes to 'obsidian_pistol'",
		bool(alias_res.get("ok", false)) and (alias_res["config"] as ShowcaseConfig).weapon_id == "obsidian_pistol")
	var bad_res := ShowcaseConfig.from_json("{not valid json")
	_check("invalid JSON rejected gracefully", not bool(bad_res.get("ok", true)))

	# Null / non-scalar JSON fields & arbitrary stage_path boundary safety (P0-2 regression)
	var null_res := ShowcaseConfig.from_json('{"weapon_id":"rifle","weapon_level":null,"enemy_hp_mult":{},"boons":[{"id":"wrath_gun_cannon","level":null,"rarity":[]}]}')
	_check("null/non-scalar JSON fields deserialize safely without crash",
		bool(null_res.get("ok", false))
		and null_res["config"] is ShowcaseConfig
		and (null_res["config"] as ShowcaseConfig).weapon_id == "rifle"
		and (null_res["config"] as ShowcaseConfig).weapon_level == 1
		and is_equal_approx((null_res["config"] as ShowcaseConfig).enemy_hp_mult, 1.0))
	_check("non-stage test scene rejected by stage allowlist",
		not ShowcaseConfig.is_known_stage_path("res://tests/showcase_console_test.tscn"))
	_check("non-scene .tres resource rejected by stage allowlist",
		not ShowcaseConfig.is_known_stage_path("res://weapons/obsidian_pistol/obsidian_pistol.tres"))
	var bad_stage_res := ShowcaseConfig.from_json('{"weapon_id":"rifle","stage_path":"res://tests/showcase_console_test.tscn"}')
	_check("disallowed stage_path falls back to default safe stage",
		bool(bad_stage_res.get("ok", false))
		and (bad_stage_res["config"] as ShowcaseConfig).stage_path == "res://maps/realms/wrath_1.tscn")

	# Load named preset back from disk and delete it
	ShowcaseConsole.apply_builtin_preset("wrath_gatling")
	var loaded_ok := ShowcaseConsole.load_named_preset("恐惧喷子路演方案", false)
	_check("load_named_preset restores saved config",
		loaded_ok and ShowcaseConsole.config.weapon_id == "shotgun" and ShowcaseConsole.config.aspect_id == "shotgun_judgment")
	_check("delete_named_preset removes entry",
		ShowcaseConsole.delete_named_preset("恐惧喷子路演方案") and ShowcaseConsole.preset_store.load_all().is_empty())


func _test_formal_save_slots_untouched(before: Dictionary) -> void:
	print("== 8. Formal 3-slot MetaSaveSlots isolation & rollback verification (P0-1 regression)")
	# Attempt direct slot switch, reset, and memory mutation while sandbox is active,
	# then exit sandbox and call save() — formal slots must remain untouched.
	var before_shards := MetaProgression.will_shards
	ShowcaseConsole.set_god_mode(true)
	MetaProgression.select_slot(MetaSaveSlots.SLOT_MID)
	MetaProgression.reset_slot_to_preset(MetaSaveSlots.SLOT_FRESH)
	MetaProgression.will_shards += 99999
	MetaProgression.equip_weapon("laser")
	var mid_files: Dictionary = _snapshot_meta_state()["files"] as Dictionary
	_check("select_slot & reset_slot_to_preset write zero disk files during showcase sandbox",
		JSON.stringify(mid_files) == JSON.stringify(before["files"]))

	ShowcaseConsole.reset_all_overrides()
	_check("MetaProgression will_shards rolled back cleanly", MetaProgression.will_shards == before_shards)
	MetaProgression.save()
	var after := _snapshot_meta_state()
	_check("MetaProgression formal slot files unchanged byte-for-byte after rollback",
		JSON.stringify(after["files"]) == JSON.stringify(before["files"]))
	_check("MetaProgression active_slot rolled back cleanly", MetaProgression.active_slot == MetaSaveSlots.SLOT_FRESH)
	_check("MetaProgression equipped_weapon rolled back cleanly", after["equipped_weapon"] == before["equipped_weapon"])
	_check("MetaProgression weapon_levels unchanged", JSON.stringify(after["weapon_levels"]) == JSON.stringify(before["weapon_levels"]))
	_check("MetaProgression equipped_aspects unchanged", JSON.stringify(after["equipped_aspects"]) == JSON.stringify(before["equipped_aspects"]))
	_check("MetaProgression equipped_keepsake unchanged", after["equipped_keepsake"] == before["equipped_keepsake"])
	_check("MetaProgression discovered_boons count unchanged", after["discovered_count"] == before["discovered_count"])


func _remove_file(path: String) -> void:
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		DirAccess.remove_absolute(abs_p)


func _remove_dir_recursive(abs_dir: String) -> void:
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	var dir := DirAccess.open(abs_dir)
	if dir == null:
		return
	dir.list_dir_begin()
	var name_entry := dir.get_next()
	while not name_entry.is_empty():
		if name_entry != "." and name_entry != "..":
			var child := abs_dir.path_join(name_entry)
			if dir.current_is_dir():
				_remove_dir_recursive(child)
			else:
				DirAccess.remove_absolute(child)
		name_entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_dir)
