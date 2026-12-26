extends Node
## Headless unit & integration suite for the dedicated 5-step 3D Tutorial Arena:
##   1) Entry sequence: START -> Tutorial choice -> Opening -> StasisHub (unarmed
##      gate block) -> pick weapon -> DepartureGate -> TutorialArena carrying
##      chosen weapon with zero MetaProgression pollution.
##   2) Step 1->5 state machine: move/jump/beacon, single-enemy shoot/aim/reload,
##      real Shift i-frame dodge detection (2/2) + non-lethal protection,
##      melee kill + C base pulse, 4 real-model concept pedestals + Tab inspector
##      + no-signboard Exit Arch -> seamless transition to clean Room 1.
##   3) Skip-anytime (F8 / skip_tutorial) -> clean Room 1 with zero save/stat leaks.
##   4) Direct entry & production combat room purity (no checklist / Crown subtitles).

const BOOT := preload("res://ui/game_start.tscn")
const ARENA_SCENE := preload("res://levels/tutorial/tutorial_arena.tscn")

var _failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _frames(1)
	await _run_all()
	print("TUTORIAL_ARENA_TEST %s" % ("ALL PASSED" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)


func _check(label: String, ok: bool, detail := "") -> void:
	if ok:
		print("  [ok] %s" % label)
	else:
		_failures += 1
		print("  [FAIL] %s%s" % [label, (": " + detail) if not detail.is_empty() else ""])


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


func _physics_frames(count: int) -> void:
	for _i in count:
		await get_tree().physics_frame


func _run_all() -> void:
	var orig_prefs := OnboardingSession.prefs_path
	OnboardingSession.prefs_path = "user://tutorial_arena_test_%d.cfg" % OS.get_process_id()
	OnboardingSession.reset()
	OnboardingChoiceModal.allow_in_headless = false
	RunState.clear_fixture()

	await _test_hub_weapon_pickup_then_tutorial_entry()
	await _test_steps_1_to_5_and_no_death_and_exit()
	await _test_skip_tutorial_and_zero_pollution()
	await _test_direct_entry_skips_hub_and_tutorial()

	var abs_prefs := ProjectSettings.globalize_path(OnboardingSession.prefs_path)
	if FileAccess.file_exists(abs_prefs):
		DirAccess.remove_absolute(abs_prefs)
	OnboardingSession.prefs_path = orig_prefs
	OnboardingSession.reset()
	OnboardingChoiceModal.allow_in_headless = false


func _wait_until(pred: Callable, max_frames := 180) -> bool:
	for _i in max_frames:
		if pred.call():
			return true
		await get_tree().process_frame
	return pred.call()


func _cleanup_fades() -> void:
	for n in get_tree().root.get_children():
		if n is SceneFade:
			n.discard()


func _test_hub_weapon_pickup_then_tutorial_entry() -> void:
	print("-- 1. Tutorial entry: Opening -> StasisHub (pick weapon) -> Gate -> TutorialArena --")
	OnboardingSession.reset()
	OnboardingChoiceModal.allow_in_headless = true
	RunDirector.reset_campaign()
	MetaProgression.clear_active_run()

	var boot := BOOT.instantiate()
	boot.allow_cli_bypass = false
	get_tree().root.add_child(boot)
	get_tree().current_scene = boot
	await _frames(3)

	var primary := boot.title_screen.find_child("Primary", true, false) as Button
	primary.pressed.emit()
	await _frames(3)
	_check("Choice modal opens on START", is_instance_valid(boot.onboarding_modal))

	boot.onboarding_modal.tutorial_button.pressed.emit()
	await _wait_until(func() -> bool: return is_instance_valid(boot.opening))
	_check("Choosing tutorial enters Opening sequence first", is_instance_valid(boot.opening))
	_check("Tutorial arena pending flag is armed", OnboardingSession.should_enter_tutorial_arena())

	# Simulate opening completion -> must land in StasisHub (unarmed), NOT combat or tutorial directly
	boot.opening.combat_entry_requested.emit()
	await _wait_until(func() -> bool: return get_tree().current_scene is StasisHub)
	var hub := get_tree().current_scene as StasisHub
	_check("Opening completion routes tutorial player to StasisHub first", hub != null)
	if hub == null:
		_cleanup_fades()
		OnboardingChoiceModal.allow_in_headless = false
		return

	_check("Player starts unarmed in StasisHub", not hub.has_picked_weapon() and not hub.player.is_weapon_held())
	# Attempting to cross gate unarmed keeps player inside StasisHub
	hub.player.position = Vector3(0.0, 0.05, hub._gate.position.z - 1.2)
	await _physics_frames(3)
	_check("Unarmed gate attempt keeps player in StasisHub", get_tree().current_scene == hub and not hub.has_picked_weapon())

	# Pick up weapon from Armory, then cross gate -> intercepted into TutorialArena carrying that weapon
	var chosen_weapon := WeaponCatalog.DEFAULT_WEAPON_ID
	hub.confirm_armory_pickup(false, chosen_weapon)
	await _frames(2)
	_check("Armory pickup arms the player in StasisHub", hub.has_picked_weapon() and hub.player.equipped_weapon_id == chosen_weapon)

	hub.departure_requested.emit()
	await _wait_until(func() -> bool: return get_tree().current_scene is TutorialArena)
	var arena := get_tree().current_scene as TutorialArena
	_check("Crossing StasisHub gate after pickup enters TutorialArena", arena != null)
	if arena != null:
		_check("TutorialArena carries the exact weapon picked in StasisHub",
			arena.player.equipped_weapon_id == chosen_weapon and arena.player.is_weapon_held())
		_check("Entering TutorialArena does NOT write active_run to MetaProgression",
			not MetaProgression.has_active_run() and not RunDirector.active)
		arena.queue_free()
		get_tree().current_scene = null
		await _frames(3)
	_cleanup_fades()
	OnboardingChoiceModal.allow_in_headless = false


func _test_steps_1_to_5_and_no_death_and_exit() -> void:
	print("-- 2. Steps 1->5 state machine, no-death guard, real Shift i-frame dodge, and clean Room 1 exit --")
	OnboardingSession.reset()
	OnboardingSession.request_tutorial_arena()
	RunDirector.reset_campaign()
	MetaProgression.clear_active_run()

	var baseline_meta_hp := MetaProgression.maximum_health()
	var baseline_run_count := RunDirector.run_count
	var baseline_active_run := MetaProgression.has_active_run()

	RunDirector.enter_tutorial_arena(WeaponCatalog.DEFAULT_WEAPON_ID)
	await _frames(4)
	await _physics_frames(2)
	var arena := get_tree().current_scene as TutorialArena
	_check("TutorialArena installed via RunDirector", arena != null)
	if arena == null:
		return

	# Step 1: Move + Jump + Beacon
	_check("Starts on Step 1 (Move & Jump)", arena.state.current_step == TutorialState.Step.STEP_1_MOVE_JUMP)
	arena.state.record_moved()
	arena.state.record_jumped()
	arena.state.record_beacon_reached()
	await _frames(2)
	_check("Step 1 completes and advances to Step 2", arena.state.current_step == TutorialState.Step.STEP_2_SHOOT_RELOAD)
	_check("Step 2 spawns exactly 1 target enemy", is_instance_valid(arena.step_enemy))

	# Step 2: Real Shoot + obsidian_pistol secondary/aim + real try_reload(1-arg signal) + Kill
	arena.player.weapon.fired.emit()
	var aim_ev := InputEventMouseButton.new()
	aim_ev.button_index = MOUSE_BUTTON_RIGHT
	aim_ev.pressed = true
	arena._unhandled_input(aim_ev)
	_check("Step 2 records aim/secondary input even on non-ADS obsidian_pistol",
		arena.state.is_goal_done("aimed"))
	arena.player.weapon.ammo = maxi(arena.player.weapon.ammo - 1, 0)
	arena.player.weapon.try_reload()
	_check("Step 2 real Weapon.try_reload() triggers reload_started(float) without error",
		arena.state.is_goal_done("reloaded"))
	arena.step_enemy.health.apply_damage(9999.0, Hitbox.BodyPart.BODY, arena.player)
	await _frames(3)
	_check("Step 2 completes after shoot/aim/reload/kill -> Step 3", arena.state.current_step == TutorialState.Step.STEP_3_DODGE_IFRAME)
	_check("Step 3 spawns dodge telegraph enemy", is_instance_valid(arena.step_enemy))

	# Non-lethal protection test: massive hit must never kill player
	var pre_lethal := arena.player.health.apply_damage(9999.0, Hitbox.BodyPart.BODY, arena.step_enemy)
	_check("No-death guard keeps tutorial player alive under lethal hit",
		not arena.player.health.is_dead() and arena.player.health.health > 0.0,
		"dealt=%s hp=%s" % [str(pre_lethal), str(arena.player.health.health)])

	# Step 3: Real Shift i-frame dodge detection
	arena.trigger_step3_telegraph()
	arena.release_step3_attack()
	_check("Step 3 telegraph alert becomes visible", arena.hud.is_telegraph_alert_visible())

	# Hit WITHOUT dash_invulnerable -> counts as hit taken, NOT dodge success
	arena.player.health.dash_invulnerable = false
	arena.player.health.hurt_invulnerable = false
	var dmg_no_dash := arena.simulate_dodge_wave_contact()
	_check("Wave without Shift dash deals damage and does not credit dodge",
		dmg_no_dash > 0.0 and arena.state.dodge_success_count == 0 and arena.state.dodge_hits_taken >= 1)

	# Wave 1 WITH real dash_invulnerable -> 0 damage, credits 1/2 + feedback
	arena.trigger_step3_telegraph()
	arena.release_step3_attack()
	arena.player.health.hurt_invulnerable = false
	arena.player.health.dash_invulnerable = true
	var dmg_dodge1 := arena.simulate_dodge_wave_contact()
	arena.player.health.dash_invulnerable = false
	_check("Wave during Shift dash_invulnerable deals 0 damage and credits 1/2",
		dmg_dodge1 == 0.0 and arena.state.dodge_success_count == 1
		and arena.hud.current_feedback_text().contains("闪避成功"))

	# Wave 2 WITH real dash_invulnerable -> 2/2 -> advances to Step 4
	arena.trigger_step3_telegraph()
	arena.release_step3_attack()
	arena.player.health.hurt_invulnerable = false
	arena.player.health.dash_invulnerable = true
	var dmg_dodge2 := arena.simulate_dodge_wave_contact()
	arena.player.health.dash_invulnerable = false
	await _frames(3)
	_check("Second Shift i-frame dodge advances to Step 4",
		dmg_dodge2 == 0.0 and arena.state.current_step == TutorialState.Step.STEP_4_MELEE_SKILLS)

	# Step 4: Only real starting abilities — V/side-button melee + C base mind pulse (NO G shield or Q slumber pre-unlock)
	_check("Step 4 does NOT pre-unlock deprecated G shield or Q slumber shard",
		arena.player.stats.get_value(Stats.SKILL_UNLOCKED) == 0.0
		and not arena.player.fragments.shards.has(PsycheFragments.SLOTH))
	var step4_vm := arena.state.step_view_model()
	var step4_goals: Array = step4_vm.get("goals", [])
	var step4_goal_blob := ""
	for g: Dictionary in step4_goals:
		step4_goal_blob += str(g.get("key", "")) + " " + str(g.get("label", "")) + "\n"
	_check("Step 4 goals contain only melee + C pulse (zero G shield / Q resonance)",
		step4_goals.size() == 2
		and step4_goal_blob.contains("挥刀")
		and step4_goal_blob.contains("心智脉冲")
		and not step4_goal_blob.contains("护盾")
		and not step4_goal_blob.contains("共鸣"))
	_check("TutorialHUD mini skill bar removes G shield and Q resonance",
		not arena.hud._skill_badges.has("shield")
		and not arena.hud._skill_badges.has("resonance")
		and arena.hud._skill_badges.has("dash")
		and arena.hud._skill_badges.has("melee")
		and arena.hud._skill_badges.has("pulse"))
	_check("Step 4 melee target spawned", is_instance_valid(arena.step_enemy))
	arena.step_enemy.health.apply_damage(999.0, Hitbox.BodyPart.BODY, arena.player, {"kind": &"blade", "tag": &"blade"})
	await _frames(2)
	_check("Step 4 schedules practice target respawn after melee kill while C pulse remains",
		arena.state.is_goal_done("melee_killed") and arena.state.current_step == TutorialState.Step.STEP_4_MELEE_SKILLS)
	arena.player.boons.try_cast_pulse()
	await _frames(3)
	_check("Step 4 completes cleanly after V melee kill + C mind pulse -> Step 5",
		arena.state.current_step == TutorialState.Step.STEP_5_CONCEPTS_EXIT)

	# Step 5: 4 real-model concept pedestals (3 .glb orbs + procedural RiftPortal) + no signboard over Exit Arch
	var pedestals: Array = arena.arch_refs.get("pedestals", [])
	_check("Step 5 displays all 4 core concept pedestals", pedestals.size() == 4)
	var expected_glbs := {
		"hammer": "res://assets/models/orbs/orb_hammer.glb",
		"resonance": "res://assets/models/orbs/orb_resonance_fruit.glb",
		"vitality": "res://assets/models/orbs/orb_vitality.glb",
	}
	var all_real_models_ok := pedestals.size() == 4
	var no_placeholder_cones := true
	for ped: Dictionary in pedestals:
		var ped_id := str(ped.get("id", ""))
		var ped_root := ped.get("root") as Node3D
		var relic := ped.get("relic") as Node3D
		if ped_root == null or relic == null:
			all_real_models_ok = false
			continue
		if relic.get_node_or_null("CrystalUpper") != null \
				or relic.get_node_or_null("CrystalLower") != null \
				or relic.get_node_or_null("CrystalOrbit") != null:
			no_placeholder_cones = false
		if ped_id == "rift":
			var rp := relic.get_node_or_null("TutorialRiftPortal") as RiftPortal
			var rift_title := rp.get_node_or_null("RiftTitle") as Node3D if rp != null else null
			var rift_status := rp.get_node_or_null("RiftStatus") as Node3D if rp != null else null
			if rp == null or rp.get_node_or_null("CoreCrystalMonolith") == null \
					or rp.get_node_or_null("RiftAstrolabeVeil") == null \
					or (rift_title != null and rift_title.visible) \
					or (rift_status != null and rift_status.visible):
				all_real_models_ok = false
		else:
			var model_node := relic.get_node_or_null("CrystalRelicModel") as Node3D
			var meshes := model_node.find_children("*", "MeshInstance3D", true, false) if model_node != null else []
			if model_node == null or meshes.is_empty() \
					or str(ped.get("model_path", "")) != str(expected_glbs.get(ped_id, "")):
				all_real_models_ok = false
	_check("Step 5 pedestals remove generic 6-sided placeholder cones", no_placeholder_cones)
	_check("Step 5 pedestals mount real .glb orbs (hammer/fruit/vitality) and procedural RiftPortal", all_real_models_ok)
	var exit_arch := arena.find_child("ExitArch", true, false)
	var arch_labels := exit_arch.find_children("*", "Label3D", true, false) if exit_arch != null else []
	_check("Exit Arch has zero Label3D big signboards on top", exit_arch != null and arch_labels.is_empty())

	_check("Exit portal starts locked before F + Tab", not arena.state.is_exit_unlocked())
	_check("Interacting with Vitality pedestal succeeds", arena.interact_concept("vitality"))
	_check("Vitality demo boosts local HP without polluting MetaProgression",
		arena.player.health.max_health > baseline_meta_hp
		and is_equal_approx(MetaProgression.maximum_health(), baseline_meta_hp))

	_check("Opening Tab BuildInspector succeeds in Step 5", arena.hud.inspector.try_open())
	await _physics_frames(2)
	var tab_texts: PackedStringArray = []
	var tab_stack: Array[Node] = [arena.hud.inspector]
	while not tab_stack.is_empty():
		var tn := tab_stack.pop_back() as Node
		if tn is Label:
			tab_texts.append((tn as Label).text)
		for ch in tn.get_children():
			tab_stack.append(ch)
	var tab_joined := "\n".join(tab_texts)
	_check("Tab quick-ref in Tutorial omits deprecated G shield and locked Q resonance",
		not tab_joined.contains("护盾") and not tab_joined.contains("沉睡共鸣")
		and tab_joined.contains("心智脉冲") and tab_joined.contains("挥刀弹反"))
	arena.hud.inspector.close(true)
	await _frames(2)
	_check("After F interact + Tab inspect, Exit Arch unlocks", arena.state.is_exit_unlocked())

	# Verify zero MetaProgression pollution BEFORE leaving tutorial
	_check("Zero MetaProgression pollution throughout TutorialArena",
		MetaProgression.has_active_run() == baseline_active_run
		and RunDirector.run_count == baseline_run_count
		and is_equal_approx(MetaProgression.maximum_health(), baseline_meta_hp))

	# Complete and walk through Exit Arch -> seamless Room 1 with NO combat tutorial clutter
	arena.complete_and_exit()
	await _wait_until(func() -> bool: return get_tree().current_scene is RealmStage)
	var stage := get_tree().current_scene as RealmStage
	_check("Exiting TutorialArena transitions cleanly into production Room 1", stage != null)
	if stage != null:
		var hud: RealmHUD = stage.hud
		_check("Production Room 1 disables in-combat ControlsChecklistHUD and CrownHintBanner",
			hud != null and hud.controls_checklist == null and hud.crown_hint == null)
		_check("Production Room 1 player has clean HP and zero leaked tutorial modifiers",
			is_equal_approx(stage.player.health.max_health, baseline_meta_hp)
			and stage.player.stats.get_value(Stats.SKILL_UNLOCKED) == 0.0)
		stage.queue_free()
		get_tree().current_scene = null
		await _frames(3)
	_cleanup_fades()


func _test_skip_tutorial_and_zero_pollution() -> void:
	print("-- 3. Skip tutorial anytime -> clean Room 1 with zero save pollution --")
	OnboardingSession.reset()
	OnboardingSession.request_tutorial_arena()
	RunDirector.reset_campaign()
	MetaProgression.clear_active_run()
	var baseline_meta_hp := MetaProgression.maximum_health()

	RunDirector.enter_tutorial_arena(WeaponCatalog.DEFAULT_WEAPON_ID)
	await _frames(4)
	var arena := get_tree().current_scene as TutorialArena
	_check("TutorialArena loads for skip test", arena != null)
	if arena == null:
		return

	arena.jump_to_step(TutorialState.Step.STEP_5_CONCEPTS_EXIT)
	arena.interact_concept("vitality")
	arena.skip_tutorial()
	await _wait_until(func() -> bool: return get_tree().current_scene is RealmStage)
	var stage := get_tree().current_scene as RealmStage
	_check("Skipping tutorial seamlessly enters production Room 1", stage != null)
	_check("Skipping marks tutorial disabled and clears pending flag",
		not OnboardingSession.tutorial_enabled and not OnboardingSession.should_enter_tutorial_arena())
	if stage != null:
		_check("Skipped tutorial leaks zero local HP/skill modifiers to Room 1",
			is_equal_approx(stage.player.health.max_health, baseline_meta_hp)
			and stage.player.stats.get_value(Stats.SKILL_UNLOCKED) == 0.0)
		stage.queue_free()
		get_tree().current_scene = null
		await _frames(3)
	_cleanup_fades()


func _test_direct_entry_skips_hub_and_tutorial() -> void:
	print("-- 4. Direct entry goes Opening -> StasisHub -> Room 1 (skips TutorialArena) --")
	OnboardingSession.reset()
	OnboardingChoiceModal.allow_in_headless = true
	RunDirector.reset_campaign()
	MetaProgression.clear_active_run()

	var boot := BOOT.instantiate()
	boot.allow_cli_bypass = false
	get_tree().root.add_child(boot)
	get_tree().current_scene = boot
	await _frames(3)

	var primary := boot.title_screen.find_child("Primary", true, false) as Button
	primary.pressed.emit()
	await _frames(3)
	boot.onboarding_modal.direct_button.pressed.emit()
	await _wait_until(func() -> bool: return is_instance_valid(boot.opening))
	_check("Direct choice disables tutorial arena pending flag", not OnboardingSession.should_enter_tutorial_arena())

	boot.opening.combat_entry_requested.emit()
	await _wait_until(func() -> bool: return get_tree().current_scene is StasisHub)
	var hub := get_tree().current_scene as StasisHub
	_check("Direct choice lands unarmed in StasisHub per PR #532", hub != null and not hub.has_picked_weapon())
	if hub != null:
		hub.confirm_armory_pickup(false, WeaponCatalog.DEFAULT_WEAPON_ID)
		await _frames(2)
		hub.departure_requested.emit()
		await _wait_until(func() -> bool: return get_tree().current_scene is RealmStage)
	var stage := get_tree().current_scene as RealmStage
	_check("Direct choice departs StasisHub directly into production Room 1 (bypassing TutorialArena)", stage != null)
	if stage != null:
		var hud: RealmHUD = stage.hud
		_check("Direct Room 1 has no combat checklist or Crown tutorial subtitles",
			hud != null and hud.controls_checklist == null and hud.crown_hint == null)
		stage.queue_free()
		get_tree().current_scene = null
		await _frames(3)
	_cleanup_fades()
	OnboardingChoiceModal.allow_in_headless = false
