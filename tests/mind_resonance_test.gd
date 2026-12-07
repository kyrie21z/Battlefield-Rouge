extends Node
## Headless acceptance test suite for M1-2: Mind Resonance (Pom single-card upgrade).
## Covers:
## 1) pom_multiplier diminishing curve (Lv1..Lv8), Resource immutability, safe scaling whitelist
## 2) Live Stats & BoonEffect refresh across GUN/BLADE/DASH/PULSE + traits, remove/replace cleanup
## 3) Cross-room snapshot save/restore + MetaProgression validation + death/reset_run cleanup
## 4) 0/1/2/5 upgradeable card offers, 0-card Mind Dust fallback, DoorRewardMarker.RESONANCE end-to-end

const ZONE_SCENE := preload("res://maps/zone_1.tscn")
const REALM_STAGE_SCENE := preload("res://maps/realms/sloth_1.tscn")

const SLOTH_GUN := preload("res://buffs/resources/sloth/sloth_gun_pulse.tres")
const FEAR_BLADE := preload("res://buffs/resources/fear/flash_backstab.tres")
const SORROW_DASH := preload("res://buffs/resources/sorrow/sorrow_dash_ribbon.tres")
const WRATH_PULSE := preload("res://buffs/resources/wrath/wrath_pulse.tres")
const SLOTH_PULSE := preload("res://buffs/resources/sloth/sloth_pulse.tres")
const FEAR_PULSE := preload("res://buffs/resources/fear/fear_pulse.tres")
const SORROW_PULSE := preload("res://buffs/resources/sorrow/sorrow_pulse.tres")
const WRATH_GUN := preload("res://buffs/resources/wrath/wrath_gun_cannon.tres")
const WRATH_BLADE := preload("res://buffs/resources/wrath/wrath_blade_sweep.tres")
const WRATH_DASH := preload("res://buffs/resources/wrath/wrath_dash_ram.tres")
const WRATH_DESPERATION := preload("res://buffs/resources/wrath/wrath_desperation.tres")
const FEAR_DISTANT := preload("res://buffs/resources/fear/distant_terror.tres")
const SLOTH_DROWSY := preload("res://buffs/resources/sloth/sloth_drowsy.tres")
const SLOTH_ETERNAL := preload("res://buffs/resources/sloth/sloth_eternal.tres")

var _fails := 0
var _checks := 0


func _check(label: String, ok: bool, detail := "") -> void:
	_checks += 1
	if ok:
		print("[PASS] %s" % label)
	else:
		_fails += 1
		push_error("[FAIL] %s%s" % [label, " — " + detail if not detail.is_empty() else ""])


func _dismiss_pickers(node: Node) -> void:
	for child in node.get_children():
		if child is BoonPicker:
			(child as BoonPicker).dismiss_for_transition()
		elif child is ResonancePicker:
			(child as ResonancePicker).dismiss_for_transition()
		else:
			_dismiss_pickers(child)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(45.0, true).timeout.connect(func():
		push_error("mind_resonance_test timed out")
		get_tree().quit(2)
	)
	await _test_curve_immutability_and_whitelist()
	await _test_live_refresh_combat_and_cleanup()
	await _test_snapshot_persistence_and_reset()
	await _test_offer_counts_fallback_and_realm_stage()
	if _fails == 0:
		print("MIND RESONANCE TEST: ALL PASSED (%d checks)" % _checks)
		get_tree().quit(0)
	else:
		print("MIND RESONANCE TEST: FAIL (%d/%d failed)" % [_fails, _checks])
		get_tree().quit(1)


func _test_curve_immutability_and_whitelist() -> void:
	var zone := ZONE_SCENE.instantiate()
	add_child(zone)
	await get_tree().process_frame
	await get_tree().process_frame
	_dismiss_pickers(get_tree().root)
	get_tree().paused = false
	var player := zone.get_node("Player") as Player
	var bm := player.boons
	bm.clear()

	# 1a. Diminishing curve Lv1..Lv8
	var expected := [1.00, 1.40, 1.65, 1.80, 1.90, 1.98, 2.06, 2.14]
	var vals: Array[float] = []
	for lv in range(1, 9):
		vals.append(bm.pom_multiplier(lv))
	var exact_ok := true
	for i in expected.size():
		if not is_equal_approx(vals[i], expected[i]):
			exact_ok = false
	_check("pom_multiplier matches expected Lv1..Lv8 curve", exact_ok, str(vals))

	var mono_ok := true
	var d1s: Array[float] = []
	for i in range(vals.size() - 1):
		var d1 := vals[i + 1] - vals[i]
		d1s.append(d1)
		if d1 <= 0.0:
			mono_ok = false
	_check("pom_multiplier Lv1..Lv8 is strictly monotonically increasing", mono_ok, str(d1s))

	var concave_ok := true
	for i in range(d1s.size() - 1):
		if d1s[i + 1] > d1s[i] + 0.0001:
			concave_ok = false
	_check("pom_multiplier Lv1..Lv8 has non-increasing second differences", concave_ok, str(d1s))

	# 1b. BoonData Resource immutability
	var orig_stats := FEAR_BLADE.stat_modifiers.duplicate(true)
	var orig_params := FEAR_BLADE.parameters.duplicate(true)
	var orig_pulse_params := SLOTH_PULSE.parameters.duplicate(true)
	bm.equip(FEAR_BLADE)
	bm.equip(SLOTH_PULSE)
	bm.upgrade_boon(FEAR_BLADE.id, 4) # Lv5
	bm.upgrade_boon(SLOTH_PULSE.id, 3) # Lv4
	var _prev := bm.preview_upgrade(FEAR_BLADE.id)
	_check("BoonData stat_modifiers Resource is never mutated after upgrade",
		FEAR_BLADE.stat_modifiers == orig_stats)
	_check("BoonData parameters Resource is never mutated after upgrade",
		FEAR_BLADE.parameters == orig_params and SLOTH_PULSE.parameters == orig_pulse_params)

	# 1c. Safe scaling whitelist & defense-in-depth blacklist
	_check("Sloth PULSE cooldown never scales at Lv4",
		is_equal_approx(bm.scaled_parameter(SLOTH_PULSE.id, "cooldown", 9.0), 9.0))
	_check("Sloth PULSE Boss time_scale / move_scale never scales below BOSS_MIN_TIME_SCALE",
		is_equal_approx(bm.scaled_parameter(SLOTH_PULSE.id, "time_scale", 0.45), 0.45)
		and is_equal_approx(bm.scaled_parameter(SLOTH_PULSE.id, "move_scale", 0.45), 0.45)
		and bm.scaled_parameter(SLOTH_PULSE.id, "time_scale", 0.45) >= BoonManager.BOSS_MIN_TIME_SCALE)
	_check("Sloth PULSE positive burst_damage scales cleanly at Lv4 (60 * 1.80 = 108)",
		is_equal_approx(bm.scaled_parameter(SLOTH_PULSE.id, "burst_damage", 60.0), 108.0))
	_check("Fear BLADE clock_theme stat is never scaled",
		is_equal_approx(player.stats.get_value(Stats.CLOCK_THEME), 2.0))

	# Custom card testing explicit pom_keys vs forbidden blacklist
	var custom := BoonData.new()
	custom.id = "test_pom_custom"
	custom.name = "测试共振卡"
	custom.core = false
	custom.sin = BoonData.Sin.SLOTH
	custom.slot = BoonData.Slot.OTHER
	custom.stat_modifiers = {
		Stats.DAMAGE_TAKEN: {"mul": 0.8},
		Stats.SHIELD_COOLDOWN: {"add": -1.0},
		Stats.DAMAGE: {"mul": 1.2},
	}
	custom.parameters = {
		"custom_power": 50.0,
		"cooldown": 6.0,
		"invuln_duration": 0.5,
		"damage_taken": 0.7,
	}
	custom.pom_keys = ["custom_power", "cooldown", "invuln_duration", "damage_taken"]
	bm.equip(custom)
	bm.upgrade_boon(custom.id, 1) # Lv2 (1.40x)
	_check("Custom pom_keys scales positive custom_power (50 -> 70)",
		is_equal_approx(bm.scaled_parameter(custom.id, "custom_power", 50.0), 70.0))
	_check("Forbidden cooldown/invuln/damage_taken blocked even if listed in pom_keys",
		is_equal_approx(bm.scaled_parameter(custom.id, "cooldown", 6.0), 6.0)
		and is_equal_approx(bm.scaled_parameter(custom.id, "invuln_duration", 0.5), 0.5)
		and is_equal_approx(bm.scaled_parameter(custom.id, "damage_taken", 0.7), 0.7))
	_check("Forbidden stat_modifiers (DAMAGE_TAKEN / SHIELD_COOLDOWN) blocked while DAMAGE scales",
		is_equal_approx(player.stats.get_value(Stats.DAMAGE_TAKEN), 0.8)
		and is_equal_approx(player.stats.get_value(Stats.SHIELD_COOLDOWN), 7.0)
		and is_equal_approx(player.stats.get_value(Stats.DAMAGE), 1.28))

	zone.queue_free()
	await get_tree().process_frame


func _test_live_refresh_combat_and_cleanup() -> void:
	var zone := ZONE_SCENE.instantiate()
	add_child(zone)
	await get_tree().process_frame
	await get_tree().process_frame
	_dismiss_pickers(get_tree().root)
	get_tree().paused = false
	var player := zone.get_node("Player") as Player
	var bm := player.boons
	bm.clear()

	# Equip all 4 core slots + scalable trait + non-scalable CC traits
	bm.equip(SLOTH_GUN)
	bm.equip(FEAR_BLADE)
	bm.equip(SORROW_DASH)
	bm.equip(WRATH_PULSE)
	bm.equip(WRATH_DESPERATION)
	bm.equip(FEAR_DISTANT)
	bm.equip(SLOTH_DROWSY)
	bm.equip(SLOTH_ETERNAL)

	var upg := bm.upgradeable_boons()
	var upg_ids: Array[String] = []
	for c in upg:
		upg_ids.append(c.id)
	_check("upgradeable_boons covers all 4 core slots (GUN/BLADE/DASH/PULSE) + scalable traits",
		upg_ids.has(SLOTH_GUN.id) and upg_ids.has(FEAR_BLADE.id)
		and upg_ids.has(SORROW_DASH.id) and upg_ids.has(WRATH_PULSE.id)
		and upg_ids.has(WRATH_DESPERATION.id) and upg_ids.has(FEAR_DISTANT.id))
	_check("upgradeable_boons excludes non-scalable pure CC/slow cards",
		not upg_ids.has(SLOTH_DROWSY.id) and not upg_ids.has(SLOTH_ETERNAL.id))

	# Verify preview_upgrade matches actual upgrade on FEAR_BLADE (stat_modifiers + parameters)
	var pre_blade := bm.preview_upgrade(FEAR_BLADE.id)
	_check("preview_upgrade returns from_lv=1, to_lv=2, non-empty diffs",
		int(pre_blade.get("from_lv", 0)) == 1 and int(pre_blade.get("to_lv", 0)) == 2
		and not (pre_blade.get("diffs", []) as Array).is_empty())
	var base_melee_spd := player.stats.get_value(Stats.MELEE_SPEED)
	_check("FEAR_BLADE Lv1 MELEE_SPEED is 1.30", is_equal_approx(base_melee_spd, 1.30))
	var new_lv := bm.upgrade_boon(FEAR_BLADE.id, 1)
	_check("FEAR_BLADE upgraded to Lv2 immediately refreshes MELEE_SPEED to 1.42",
		new_lv == 2 and is_equal_approx(player.stats.get_value(Stats.MELEE_SPEED), 1.42))
	var fear_fx := bm.effect_for(FEAR_BLADE.script_hook)
	_check("FearEffect reads live scaled detonation_damage (35 -> 49)",
		fear_fx != null and is_equal_approx(float(fear_fx.call("_parameter", FEAR_BLADE.id, "detonation_damage", 35.0)), 49.0))

	# Verify GUN (Sloth), DASH (Sorrow), PULSE (Wrath) live BoonEffect reads
	bm.upgrade_boon(SLOTH_GUN.id, 1)
	var sloth_fx := bm.effect_for(SLOTH_GUN.script_hook)
	_check("SlothEffect GUN burst_damage immediately scales 60 -> 84 while latency stays 1.5",
		sloth_fx != null
		and is_equal_approx(float(sloth_fx.call("parameter", SLOTH_GUN.id, "burst_damage", 60.0)), 84.0)
		and is_equal_approx(float(sloth_fx.call("parameter", SLOTH_GUN.id, "latency_duration", 1.5)), 1.5))

	bm.upgrade_boon(SORROW_DASH.id, 1)
	var sorrow_fx := bm.effect_for(SORROW_DASH.script_hook)
	_check("SorrowEffect DASH splash_ratio immediately scales 0.30 -> 0.42",
		sorrow_fx != null
		and is_equal_approx(float(sorrow_fx.call("parameter", SORROW_DASH.id, "splash_ratio", 0.3)), 0.42))

	# Live dynamic trait modifier refresh (WRATH_DESPERATION at 30% HP)
	player.health.health = player.health.max_health * 0.30
	bm.dispatch(&"damage_after", {"resolved_damage": 1.0})
	var dmg_lv1 := player.stats.get_value(Stats.DAMAGE)
	bm.upgrade_boon(WRATH_DESPERATION.id, 1)
	var dmg_lv2 := player.stats.get_value(Stats.DAMAGE)
	_check("Dynamic trait WRATH_DESPERATION immediately refreshes Stats.DAMAGE on upgrade (1.60 -> 1.84)",
		is_equal_approx(dmg_lv1, 1.60) and is_equal_approx(dmg_lv2, 1.84),
		"lv1=%.3f lv2=%.3f" % [dmg_lv1, dmg_lv2])

	# Real BoonEffect combat damage test: SORROW_PULSE wave damage Lv1 vs Lv2 on fresh enemies
	# (Sorrow surge applies erosion stacks before dealing damage: Lv1=40*(1+0.2)=48, Lv2=56*(1+0.3)=72.8)
	player.health.health = player.health.max_health
	bm.clear()
	bm.equip(SORROW_PULSE)
	var dummy1 := CharacterBody3D.new()
	dummy1.name = "ResonanceDummyLv1"
	var dummy1_hp := Health.new()
	dummy1_hp.name = "Health"
	dummy1_hp.max_health = 500.0
	dummy1.add_child(dummy1_hp)
	zone.add_child(dummy1)
	dummy1.global_position = player.global_position + Vector3(0.0, 0.0, -3.0)
	bm.register_enemy(dummy1)
	var hp_before_lv1 := dummy1_hp.health
	var cast_lv1 := bm.try_cast_pulse(player.global_position + Vector3(0.0, 1.2, 0.0), Vector3.FORWARD)
	var dealt_lv1 := hp_before_lv1 - dummy1_hp.health
	dummy1.queue_free()
	await get_tree().process_frame

	bm.pulse_cooldown_remaining = 0.0
	bm.upgrade_boon(SORROW_PULSE.id, 1) # Lv2 -> damage 40*1.4=56, erosion 2->3
	var dummy2 := CharacterBody3D.new()
	dummy2.name = "ResonanceDummyLv2"
	var dummy2_hp := Health.new()
	dummy2_hp.name = "Health"
	dummy2_hp.max_health = 500.0
	dummy2.add_child(dummy2_hp)
	zone.add_child(dummy2)
	dummy2.global_position = player.global_position + Vector3(0.0, 0.0, -3.0)
	bm.register_enemy(dummy2)
	var hp_before_lv2 := dummy2_hp.health
	var cast_lv2 := bm.try_cast_pulse(player.global_position + Vector3(0.0, 1.2, 0.0), Vector3.FORWARD)
	var dealt_lv2 := hp_before_lv2 - dummy2_hp.health
	dummy2.queue_free()
	_check("Real BoonEffect combat damage (SORROW_PULSE) scales cleanly from Lv1 (48) to Lv2 (72.8)",
		cast_lv1 and cast_lv2 and is_equal_approx(dealt_lv1, 48.0) and is_equal_approx(dealt_lv2, 72.8),
		"lv1=%.2f lv2=%.2f" % [dealt_lv1, dealt_lv2])
	_check("SORROW_PULSE cooldown remains unchanged at 7.5s after upgrade",
		is_equal_approx(bm.pulse_cooldown_max(), 7.5))

	# Remove & Replace cleanup
	bm.clear()
	bm.equip(FEAR_BLADE)
	bm.upgrade_boon(FEAR_BLADE.id, 3) # Lv4
	_check("FEAR_BLADE reaches Lv4 before removal", bm.get_boon_level(FEAR_BLADE.id) == 4)
	bm.remove(FEAR_BLADE.id)
	_check("remove() clears boon_levels entry and restores Stats.MELEE_SPEED to 1.0",
		not bm.boon_levels.has(FEAR_BLADE.id) and bm.get_boon_level(FEAR_BLADE.id) == 0
		and is_equal_approx(player.stats.get_value(Stats.MELEE_SPEED), 1.0))

	bm.equip(FEAR_BLADE)
	_check("Re-equipping removed card starts fresh at Lv1", bm.get_boon_level(FEAR_BLADE.id) == 1)
	bm.upgrade_boon(FEAR_BLADE.id, 2) # Lv3
	bm.equip(WRATH_BLADE) # Replaces FEAR_BLADE in BLADE slot
	_check("Replacing core card erases old card level and starts replacement at Lv1",
		not bm.boon_levels.has(FEAR_BLADE.id)
		and bm.get_boon_level(FEAR_BLADE.id) == 0
		and bm.get_boon_level(WRATH_BLADE.id) == 1
		and is_equal_approx(player.stats.get_value(Stats.MELEE_ARC), 1.5))

	# Verify all 4 Wrath core cards are upgradeable
	bm.clear()
	bm.equip(WRATH_GUN)
	bm.equip(WRATH_BLADE)
	bm.equip(WRATH_DASH)
	bm.equip(WRATH_PULSE)
	_check("All 4 Wrath core cards (GUN/BLADE/DASH/PULSE) are upgradeable",
		bm.upgradeable_boons().size() == 4)

	zone.queue_free()
	await get_tree().process_frame


func _test_snapshot_persistence_and_reset() -> void:
	var zone := ZONE_SCENE.instantiate()
	add_child(zone)
	await get_tree().process_frame
	await get_tree().process_frame
	_dismiss_pickers(get_tree().root)
	get_tree().paused = false
	var player := zone.get_node("Player") as Player
	var bm := player.boons

	RunDirector.reset_run()
	RunDirector.begin_run(424242, false)
	bm.clear()
	bm.equip(FEAR_BLADE)
	bm.equip(WRATH_PULSE)
	bm.equip(FEAR_DISTANT)
	bm.upgrade_boon(FEAR_BLADE.id, 2) # Lv3 -> MELEE_SPEED = 1 + 0.3*1.65 = 1.495
	bm.upgrade_boon(WRATH_PULSE.id, 1) # Lv2 -> damage = 70*1.40 = 98
	bm.upgrade_boon(FEAR_DISTANT.id, 3) # Lv4 -> PROJECTILE_SPEED = 1 + 0.5*1.80 = 1.90

	var expected_melee_spd := player.stats.get_value(Stats.MELEE_SPEED)
	var expected_proj_spd := player.stats.get_value(Stats.PROJECTILE_SPEED)
	var expected_pulse_dmg := bm.scaled_parameter(WRATH_PULSE.id, "damage", 70.0)

	RunDirector.capture_player(player)
	var snap := RunDirector.snapshot()
	var snap_levels: Dictionary = snap.get("boon_levels", {})
	_check("RunDirector.snapshot() includes exact boon_levels",
		int(snap_levels.get(FEAR_BLADE.id, 0)) == 3
		and int(snap_levels.get(WRATH_PULSE.id, 0)) == 2
		and int(snap_levels.get(FEAR_DISTANT.id, 0)) == 4)

	# Simulate JSON round-trip (floats for ints) + MetaProgression schema check
	var json_roundtrip: Dictionary = JSON.parse_string(JSON.stringify(snap))
	_check("MetaProgression validator accepts snapshot with boon_levels",
		MetaProgression._valid_active_run(json_roundtrip, {}, false))
	RunDirector.reset_run()
	bm.clear()
	_check("reset_run() clears RunDirector.boon_levels and player levels",
		RunDirector.boon_levels.is_empty() and bm.boon_levels.is_empty())

	var restored := RunDirector.restore_snapshot(json_roundtrip)
	RunDirector.restore_player(player)
	_check("restore_snapshot() + restore_player() restores exact boon_levels",
		restored
		and bm.get_boon_level(FEAR_BLADE.id) == 3
		and bm.get_boon_level(WRATH_PULSE.id) == 2
		and bm.get_boon_level(FEAR_DISTANT.id) == 4)
	_check("Restored player Stats & scaled parameters match pre-snapshot values exactly",
		is_equal_approx(player.stats.get_value(Stats.MELEE_SPEED), expected_melee_spd)
		and is_equal_approx(player.stats.get_value(Stats.PROJECTILE_SPEED), expected_proj_spd)
		and is_equal_approx(bm.scaled_parameter(WRATH_PULSE.id, "damage", 70.0), expected_pulse_dmg))

	# Invalid snapshot rejection
	var bad_snap := snap.duplicate(true)
	bad_snap["boon_levels"] = {"nonexistent_boon": 2}
	_check("restore_snapshot() rejects unknown boon_id in boon_levels",
		not RunDirector.restore_snapshot(bad_snap))
	var bad_snap_lv := snap.duplicate(true)
	bad_snap_lv["boon_levels"] = {FEAR_BLADE.id: 0}
	_check("restore_snapshot() rejects invalid level < 1 in boon_levels",
		not RunDirector.restore_snapshot(bad_snap_lv))

	# Death clears boon_levels
	RunDirector.restore_snapshot(snap)
	RunDirector.record_death(&"combat")
	_check("record_death() clears RunDirector.boon_levels", RunDirector.boon_levels.is_empty())
	RunDirector.reset_run()

	zone.queue_free()
	await get_tree().process_frame


func _test_offer_counts_fallback_and_realm_stage() -> void:
	# 4a. Test 0 / 1 / 2 / 5 upgradeable cards draw
	var stage := REALM_STAGE_SCENE.instantiate() as RealmStage
	stage.room_reward = DoorRewardMarker.Reward.RESONANCE
	stage.run_seed = 777123
	add_child(stage)
	await get_tree().process_frame
	await get_tree().process_frame

	var bm := stage.player.boons
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001

	# 0 cards
	bm.clear()
	var pick0 := BoonOffers.pick_resonance(bm, rng, 3)
	_check("0 upgradeable cards -> pick_resonance returns empty without crash", pick0.is_empty())

	# 0-card fallback end-to-end in RealmStage
	RunDirector.reset_run()
	RunDirector.begin_run(777123, false)
	var dust_before := RunDirector.mind_dust
	var fallback_events: Array = []
	stage.resonance_fallback_granted.connect(func(_s, kind, amount, msg):
		fallback_events.append({"kind": kind, "amount": amount, "msg": msg})
	)
	# Clear all encounter waves to trigger RESONANCE orb arrival end-to-end
	for _wave_pass in 10:
		if stage.cleared:
			break
		for actor in stage.enemies.duplicate():
			if is_instance_valid(actor) and not actor.health.is_dead():
				actor.health.apply_damage(99999.0, Hitbox.BodyPart.BODY, stage.player)
		await get_tree().process_frame
		await get_tree().process_frame
	_check("Clearing RESONANCE room spawns orb with DoorRewardMarker.Reward.RESONANCE",
		stage.orb_pending() and is_instance_valid(stage.reward_marker)
		and stage.reward_marker.reward == DoorRewardMarker.Reward.RESONANCE)

	stage.claim_talent()
	await get_tree().process_frame
	_check("0-card RESONANCE fallback skips empty picker, stays unpaused, grants +60 Mind Dust, unlocks gate",
		not is_instance_valid(stage.resonance_selection)
		and not get_tree().paused
		and RunDirector.mind_dust == dust_before + RealmStage.RESONANCE_FALLBACK_DUST
		and fallback_events.size() == 1
		and stage.exit_ready,
		"dust=%d events=%d exit=%s" % [RunDirector.mind_dust, fallback_events.size(), str(stage.exit_ready)])

	# 1 card
	bm.clear()
	bm.equip(SLOTH_GUN)
	var pick1 := BoonOffers.pick_resonance(bm, rng, 3)
	_check("1 upgradeable card -> pick_resonance returns exact 1 card",
		pick1.size() == 1 and pick1[0].id == SLOTH_GUN.id)

	# 2 cards
	bm.equip(FEAR_BLADE)
	var pick2 := BoonOffers.pick_resonance(bm, rng, 3)
	_check("2 upgradeable cards -> pick_resonance returns both without duplicates",
		pick2.size() == 2 and pick2[0].id != pick2[1].id)

	# 5 cards (test multiple draws for uniqueness & size 3)
	bm.equip(SORROW_DASH)
	bm.equip(WRATH_PULSE)
	bm.equip(WRATH_DESPERATION)
	_check("5 upgradeable cards equipped", bm.upgradeable_boons().size() == 5)
	var unique_ok := true
	for _trial in 12:
		var pick5 := BoonOffers.pick_resonance(bm, rng, 3)
		if pick5.size() != 3:
			unique_ok = false
		var seen := {}
		for c in pick5:
			if seen.has(c.id):
				unique_ok = false
			seen[c.id] = true
	_check("5 upgradeable cards -> pick_resonance always draws 3 distinct cards", unique_ok)

	# End-to-end ResonancePicker interaction in RealmStage
	stage.exit_ready = false
	var upgraded_events: Array = []
	stage.resonance_upgraded.connect(func(_s, card, from_lv, to_lv):
		upgraded_events.append({"id": card.id, "from": from_lv, "to": to_lv})
	)
	stage.trigger_resonance_reward()
	await get_tree().process_frame
	_check("trigger_resonance_reward opens ResonancePicker with 3 cards and pauses game",
		is_instance_valid(stage.resonance_selection)
		and stage.resonance_selection._offered.size() == 3
		and get_tree().paused)
	var chosen_card := stage.resonance_selection._offered[0]
	var lv_before := bm.get_boon_level(chosen_card.id)
	stage.resonance_selection._choose(chosen_card)
	await get_tree().process_frame
	_check("Selecting card in ResonancePicker upgrades level, unpauses, emits signal, unlocks gate",
		bm.get_boon_level(chosen_card.id) == lv_before + 1
		and not get_tree().paused
		and upgraded_events.size() == 1
		and upgraded_events[0].id == chosen_card.id
		and stage.exit_ready)

	# BuildInspector snapshot exposes levels
	if is_instance_valid(stage.hud) and is_instance_valid(stage.hud.inspector):
		var insp_snap := stage.hud.inspector.snapshot()
		var levels_dict: Dictionary = insp_snap.get("levels", {})
		_check("BuildInspector snapshot includes updated boon levels",
			int(levels_dict.get(chosen_card.id, 0)) == lv_before + 1)

	RunDirector.reset_run()
	stage.queue_free()
	await get_tree().process_frame
