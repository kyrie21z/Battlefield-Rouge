extends Node
## Headless unit & integration checks for painless onboarding:
##   1) OnboardingSession opt-in/skip, preference persistence, and per-run reset
##   2) Boot START/RESET OnboardingChoiceModal (tutorial vs direct vs cancel + CLI bypass)
##   3) StasisHub weapon-pickup checklist activation
##   4) Room 1 ControlsChecklistHUD check-off, fade, rebind updates, dismiss, auto-collapse
##   5) Plain-language door/orb/rift subtitles before selection
##   6) Crown once-per-run mentor hints (combat dash, melee/pulse, rewards, skip suppression)
##   7) Tab BuildInspector controls + 4-reward quick-ref footer

const BOOT := preload("res://ui/game_start.tscn")

var _checks := 0
var _failures := 0
var _finished := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(90.0, true).timeout.connect(func() -> void: get_tree().quit(2))
	await _run()
	get_tree().paused = false
	var ok := _failures == 0 and _finished
	print("%s (%d checks, %d failed%s)" % [
		"ALL PASSED" if ok else "FAIL",
		_checks,
		_failures,
		"" if _finished else ", did not finish",
	])
	get_tree().quit(0 if ok else 1)


func _check(label: String, passed: bool, detail := "") -> void:
	_checks += 1
	if passed:
		print("  [ok] %s" % label)
	else:
		_failures += 1
		push_error("FAIL: %s%s" % [label, "" if detail.is_empty() else " (" + detail + ")"])


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


func _run() -> void:
	await get_tree().process_frame
	var orig_prefs := OnboardingSession.prefs_path
	OnboardingSession.prefs_path = "user://onboarding_test_%d.cfg" % OS.get_process_id()
	OnboardingSession.reset()
	OnboardingChoiceModal.allow_in_headless = false

	await _test_session_and_catalog()
	await _test_boot_choice_modal()
	await _test_stasis_hub_checklist()
	await _test_room1_checklist_subtitles_crown_and_tab()

	OnboardingChoiceModal.allow_in_headless = false
	var abs_prefs := ProjectSettings.globalize_path(OnboardingSession.prefs_path)
	if FileAccess.file_exists(abs_prefs):
		DirAccess.remove_absolute(abs_prefs)
	OnboardingSession.prefs_path = orig_prefs
	OnboardingSession.reset()
	_finished = true


func _test_session_and_catalog() -> void:
	print("== OnboardingSession & OnboardingCatalog")
	_check("KeyHint.all_of('melee') includes keyboard + side mouse binding",
		KeyHint.all_of("melee") == "V / 侧键1",
		"got='%s'" % KeyHint.all_of("melee"))

	OnboardingSession.start_tutorial(true)
	_check("start_tutorial enables checklist & persists independent config without touching MetaProgression",
		OnboardingSession.tutorial_enabled and OnboardingSession.is_checklist_active()
		and not MetaProgression.has_profile())

	OnboardingSession.skip_tutorial(true)
	OnboardingSession._prefs_loaded = false
	OnboardingSession.tutorial_enabled = true
	OnboardingSession.load_preference()
	_check("skip_tutorial persists and reloads from isolated prefs file",
		not OnboardingSession.tutorial_enabled and not OnboardingSession.is_checklist_active())

	OnboardingSession.start_tutorial(false)
	OnboardingSession.sync_run("seed_100")
	_check("Crown hint claims once per run and blocks duplicate claim",
		OnboardingSession.try_claim_crown_hint("combat_dash")
		and not OnboardingSession.try_claim_crown_hint("combat_dash"))
	OnboardingSession.sync_run("seed_200")
	_check("sync_run with new seed resets per-run Crown hints",
		OnboardingSession.try_claim_crown_hint("combat_dash"))

	# Verify all 11 reward types have crisp non-empty plain-language subtitles
	var all_subtitles_ok := true
	for r_val in 11:
		var sub := OnboardingCatalog.reward_subtitle(r_val)
		if sub.is_empty() or sub.length() < 6:
			all_subtitles_ok = false
	_check("All 11 DoorRewardMarker rewards have plain-language subtitles", all_subtitles_ok)
	_check("Hammer, Vitality, Resonance, Rift subtitles match plain Chinese concepts",
		OnboardingCatalog.reward_subtitle(DoorRewardMarker.Reward.HAMMER).contains("改写武器")
		and OnboardingCatalog.reward_subtitle(DoorRewardMarker.Reward.VITALITY).contains("+25")
		and OnboardingCatalog.reward_subtitle(DoorRewardMarker.Reward.RESONANCE).contains("升级已有赐福")
		and OnboardingCatalog.reward_subtitle(DoorRewardMarker.Reward.RIFT).contains("代价"))


func _test_boot_choice_modal() -> void:
	print("== Boot START choice modal (tutorial / direct / cancel)")
	OnboardingSession.reset()
	RunState.clear_fixture()
	RunDirector.reset_campaign()
	OnboardingChoiceModal.allow_in_headless = true

	var boot := BOOT.instantiate()
	boot.allow_cli_bypass = false
	get_tree().root.add_child(boot)
	get_tree().current_scene = boot
	await _frames(2)

	var primary := boot.title_screen.find_child("Primary", true, false) as Button
	primary.pressed.emit()
	await _frames(3)
	_check("START opens OnboardingChoiceModal with both options",
		is_instance_valid(boot.onboarding_modal)
		and boot.onboarding_modal.tutorial_button.text == "参加新手教程"
		and boot.onboarding_modal.direct_button.text == "直接开始游戏"
		and not is_instance_valid(boot.opening))

	# Cancel returns cleanly to TitleScreen without opening
	boot.onboarding_modal.cancel_button.pressed.emit()
	await _frames(3)
	_check("Cancelling modal returns to TitleScreen cleanly",
		not is_instance_valid(boot.onboarding_modal)
		and not is_instance_valid(boot.opening)
		and is_instance_valid(boot.title_screen))

	# Re-open and pick Direct Entry ("直接开始游戏")
	primary.pressed.emit()
	await _frames(3)
	_check("Modal reopens after cancel", is_instance_valid(boot.onboarding_modal))
	boot.onboarding_modal.direct_button.pressed.emit()
	var waited := 0
	while not is_instance_valid(boot.opening) and waited < 180:
		await get_tree().process_frame
		waited += 1
	_check("Picking 直接开始游戏 disables tutorial and starts opening",
		not OnboardingSession.tutorial_enabled and is_instance_valid(boot.opening))

	# Cleanup boot & fades
	for n in get_tree().root.get_children():
		if n is SceneFade:
			n.discard()
	if is_instance_valid(boot):
		boot.queue_free()
	get_tree().current_scene = null
	await _frames(3)

	# Second boot: pick "参加新手教程"
	RunDirector.reset_campaign()
	var boot2 := BOOT.instantiate()
	boot2.allow_cli_bypass = false
	get_tree().root.add_child(boot2)
	get_tree().current_scene = boot2
	await _frames(2)
	(boot2.title_screen.find_child("Primary", true, false) as Button).pressed.emit()
	await _frames(3)
	_check("Second boot opens choice modal", is_instance_valid(boot2.onboarding_modal))
	boot2.onboarding_modal.tutorial_button.pressed.emit()
	waited = 0
	while not is_instance_valid(boot2.opening) and waited < 180:
		await get_tree().process_frame
		waited += 1
	_check("Picking 参加新手教程 enables tutorial and starts opening",
		OnboardingSession.tutorial_enabled and OnboardingSession.is_checklist_active()
		and is_instance_valid(boot2.opening))

	for n in get_tree().root.get_children():
		if n is SceneFade:
			n.discard()
	if is_instance_valid(boot2):
		boot2.queue_free()
	get_tree().current_scene = null
	OnboardingChoiceModal.allow_in_headless = false
	await _frames(3)


func _test_stasis_hub_checklist() -> void:
	print("== StasisHub weapon-pickup checklist activation")
	OnboardingSession.start_tutorial(false)
	var hub := (load("res://levels/stasis_hub/stasis_hub.tscn") as PackedScene).instantiate() as StasisHub
	get_tree().root.add_child(hub)
	get_tree().current_scene = hub
	await _frames(4)

	_check("StasisHub checklist starts hidden before weapon pickup",
		is_instance_valid(hub.hub_controls_checklist)
		and not hub.hub_controls_checklist.visible)

	hub.confirm_armory_pickup(false)
	await _frames(2)
	_check("StasisHub checklist appears after armory weapon pickup",
		hub.hub_controls_checklist.visible)

	# P1 #1 regression: opening StasisArchiveModal pauses tree, hides checklist, and keeps archive above checklist
	var archive := hub._archive as StasisArchiveModal
	_check("StasisArchiveModal sits above hub checklist in z-order",
		archive.get_index() > hub.hub_controls_checklist.get_index())
	archive.try_open()
	await _frames(2)
	_check("Checklist hides immediately while StasisArchiveModal is open (tree paused)",
		get_tree().paused and not hub.hub_controls_checklist.visible)
	archive.close(true)
	await _frames(2)
	_check("Checklist restores cleanly after closing StasisArchiveModal",
		not get_tree().paused and hub.hub_controls_checklist.visible)

	hub.queue_free()
	get_tree().current_scene = null
	await _frames(3)


func _test_room1_checklist_subtitles_crown_and_tab() -> void:
	print("== Room 1 checklist check-off, door/orb subtitles, Crown hints, and Tab quick-ref")
	OnboardingSession.start_tutorial(false)
	RunDirector.randomize_realm_order = false
	RunDirector.begin_run(7331, false)

	var stage := (load("res://maps/realms/sloth_1.tscn") as PackedScene).instantiate() as RealmStage
	stage.campaign = true
	stage.skip_entry_reward = true
	stage.depth = 0
	stage.room_index = 0
	add_child(stage)
	await _frames(6)
	get_tree().paused = false

	var hud: RealmHUD = stage.hud
	var player: Player = stage.player
	var checklist: ControlsChecklistHUD = hud.controls_checklist
	var crown: CrownHintBanner = hud.crown_hint

	_check("Room 1 mounts ControlsChecklistHUD and CrownHintBanner",
		is_instance_valid(checklist) and checklist.visible and is_instance_valid(crown))

	# Verify highlighted Shift i-frames, V melee, and verified C Mind Pulse copy
	var dash_row := checklist.row_state("dash")
	var melee_row := checklist.row_state("melee")
	var pulse_row := checklist.row_state("pulse")
	_check("Shift row explicitly documents invulnerability frames",
		str(dash_row["key_text"]) == "Shift" and str(dash_row["detail_text"]).contains("无敌帧"))
	_check("Melee row shows V / 侧键1 dynamically",
		str(melee_row["key_text"]) == "V / 侧键1" and str(melee_row["title_text"]).contains("挥刀"))
	_check("Pulse row accurately binds C (Mind Pulse), G (Shield), Q (Resonance)",
		str(pulse_row["key_text"]).contains("C") and str(pulse_row["detail_text"]).contains("C 主动脉冲")
		and str(pulse_row["detail_text"]).contains("G 护盾") and str(pulse_row["detail_text"]).contains("Q 共鸣"))

	# Rebind dash temporarily and ensure refresh_key_hints updates dynamically
	var orig_dash := InputMap.action_get_events("dash").duplicate()
	var custom_ev := InputEventKey.new()
	custom_ev.physical_keycode = KEY_K
	InputMap.action_erase_events("dash")
	InputMap.action_add_event("dash", custom_ev)
	checklist.refresh_key_hints()
	_check("Checklist keycap updates dynamically on key rebind",
		str(checklist.row_state("dash")["key_text"]) == "K")
	InputMap.action_erase_events("dash")
	for ev in orig_dash:
		InputMap.action_add_event("dash", ev)
	checklist.refresh_key_hints()

	# Trigger real signals to verify check-off + fade + auto-collapse
	player.dash.dashing.emit(Vector3.FORWARD, 10.0, 0.18)
	player.melee.swing_started.emit(0, 0)
	player.weapon.fired.emit()
	player.boons.pulse_casted.emit(null, {})
	stage.reward_selected.emit(stage, null)
	_check("Real signals check off and fade dash/melee/fire/pulse/interact rows",
		bool(checklist.row_state("dash")["done"])
		and is_equal_approx(float(checklist.row_state("dash")["alpha"]), ControlsChecklistHUD.DONE_ALPHA)
		and str(checklist.row_state("dash")["check_text"]) == "✓"
		and bool(checklist.row_state("melee")["done"])
		and bool(checklist.row_state("fire_aim")["done"])
		and bool(checklist.row_state("pulse")["done"])
		and bool(checklist.row_state("interact")["done"]))

	# Open Tab BuildInspector -> verifies quick-ref footer AND checks off "inspect"
	_check("Tab BuildInspector opens cleanly", hud.inspector.try_open())
	await _frames(2)
	var inspector_texts: PackedStringArray = []
	var stack: Array[Node] = [hud.inspector]
	while not stack.is_empty():
		var node := stack.pop_back() as Node
		if node is Label:
			inspector_texts.append((node as Label).text)
		for ch in node.get_children():
			stack.append(ch)
	var joined := "\n".join(inspector_texts)
	_check("BuildInspector footer shows controls quick-ref and all 4 core reward legends",
		joined.contains("无敌闪避") and joined.contains("挥刀弹反") and joined.contains("心智脉冲")
		and joined.contains("认知重铸锤") and joined.contains("意志扩容")
		and joined.contains("强化果实") and joined.contains("潜意识裂隙"))
	hud.inspector.close(true)
	await _frames(2)
	_check("Opening BuildInspector checks off inspect checklist item",
		bool(checklist.row_state("inspect")["done"]))

	# Complete last item ("move_jump") -> triggers auto-collapse
	checklist.mark_action_done("move_jump")
	_check("All 7 items completed marks session all_done", OnboardingSession.is_all_done())
	for _i in 10:
		checklist._process(0.05)
	_check("Completed checklist auto-collapses", not checklist.visible)

	# P1 #2 regression: dismissing with [H] prevents later signals from resurfacing checklist
	OnboardingSession.start_tutorial(false)
	checklist.set_context_active(true)
	checklist.dismiss()
	_check("Dismissing hides checklist immediately", not checklist.visible)
	for action_id in ["move_jump", "fire_aim", "dash", "melee", "pulse", "interact", "inspect"]:
		checklist.mark_action_done(action_id)
	checklist.set_chrome_allowed(true)
	checklist._process(0.016)
	_check("Background signals after [H] dismiss never resurface checklist", not checklist.visible)

	# P1 #3 regression: 0-based depth==1 (Floor 2) and rift_room must NOT show checklist
	OnboardingSession.start_tutorial(false)
	stage.depth = 1
	_check("Floor 2 (depth == 1, room 0) does not show checklist",
		not OnboardingSession.should_show_in_stage(stage))
	stage.depth = 0
	stage.rift_room = true
	_check("Rift room (depth == 0, rift_room == true) does not show checklist",
		not OnboardingSession.should_show_in_stage(stage))
	stage.rift_room = false
	_check("Floor 1 Room 1 (depth == 0, room 0) shows checklist",
		OnboardingSession.should_show_in_stage(stage))

	# P1 #4 regression: special boss door subtitles (共振升级 / 侧翼入场) preserved before choosing
	var direct_boss_sub := OnboardingCatalog.door_card_subtitle(
		{"reward_type": -1, "room_type": "boss", "title": "直闯首领 · 共振升级"}, false
	)
	var flank_boss_sub := OnboardingCatalog.door_card_subtitle(
		{"reward_type": -1, "room_type": "boss", "title": "首领侧门 · 侧翼入场"}, false
	)
	_check("Special boss doors preserve resonance-upgrade and flank-entry subtitles",
		direct_boss_sub.contains("升级赐福") and flank_boss_sub.contains("侧翼入场"),
		"direct='%s' flank='%s'" % [direct_boss_sub, flank_boss_sub])

	# Crown first-time hints
	hud._on_onboarding_combat_started(stage)
	_check("Crown combat dash hint fires once with Shift i-frame guidance",
		crown.visible and crown.current_text().contains("Shift") and crown.current_text().contains("无敌帧"))
	var duplicate_fired := crown.trigger_once("combat_dash", "duplicate")
	_check("Crown combat dash hint does not repeat in same run", not duplicate_fired)

	# Verify plain-language door & orb prompt formatting
	var hammer_orb := OnboardingCatalog.orb_prompt_text(DoorRewardMarker.Reward.HAMMER, false, true, 1.5, "F")
	var rift_door := OnboardingCatalog.door_prompt_text(
		{"reward_type": DoorRewardMarker.Reward.RIFT, "room_type": "rift", "is_miniboss": false},
		false, 4.0, true, true, true, 2, "F"
	)
	_check("Orb prompt includes plain-language subtitle before choosing",
		hammer_orb.contains("认知重铸锤") and hammer_orb.contains("改写武器弹道与技能"))
	_check("Door prompt includes plain-language subtitle + interact/reroll actions",
		rift_door.contains("潜意识裂隙") and rift_door.contains("担临时代价换强力增益")
		and rift_door.contains("[ F ] 进入") and rift_door.contains("[ R ] 改道重掷"))

	# Verify direct-entry skip suppresses checklist and Crown onboarding hints
	OnboardingSession.skip_tutorial(false)
	OnboardingSession.sync_run("seed_skip_test")
	_check("Skipping tutorial suppresses checklist and Crown hints",
		not OnboardingSession.should_show_in_stage(stage)
		and not crown.trigger_once("combat_dash", OnboardingCatalog.crown_combat_dash_line()))

	stage.queue_free()
	await _frames(3)
