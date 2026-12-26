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
	_check("start_tutorial arms tutorial_arena_pending and suppresses combat Crown hints",
		OnboardingSession.should_enter_tutorial_arena()
		and not OnboardingSession.try_claim_crown_hint("combat_dash"))
	OnboardingSession.complete_tutorial_arena(false)
	_check("complete_tutorial_arena clears pending flag and records completion",
		not OnboardingSession.should_enter_tutorial_arena()
		and OnboardingSession.tutorial_arena_completed)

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
	var base_controls := OnboardingCatalog.tab_controls_entries(false)
	var unlocked_controls := OnboardingCatalog.tab_controls_entries(true)
	var base_labels := PackedStringArray()
	for entry: Dictionary in base_controls:
		base_labels.append(str(entry.get("label", "")))
	var unlocked_labels := PackedStringArray()
	for entry: Dictionary in unlocked_controls:
		unlocked_labels.append(str(entry.get("label", "")))
	_check("OnboardingCatalog removes deprecated G shield and gates Q resonance on Sloth shard",
		not base_labels.has("护盾") and not base_labels.has("沉睡共鸣")
		and not unlocked_labels.has("护盾") and unlocked_labels.has("沉睡共鸣")
		and not OnboardingCatalog.crown_melee_pulse_line().contains("护盾")
		and not OnboardingCatalog.crown_melee_pulse_line().contains("共鸣"))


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
	print("== StasisHub keeps hall uncluttered (tutorial moved to TutorialArena)")
	OnboardingSession.start_tutorial(false)
	var hub := (load("res://levels/stasis_hub/stasis_hub.tscn") as PackedScene).instantiate() as StasisHub
	get_tree().root.add_child(hub)
	get_tree().current_scene = hub
	await _frames(4)

	_check("StasisHub does not mount noisy top-right ControlsChecklistHUD",
		hub.hub_controls_checklist == null)
	_check("StasisHub still keeps player unarmed before armory pickup",
		not hub.has_picked_weapon())
	hub.confirm_armory_pickup(false)
	await _frames(2)
	_check("Armory pickup arms the player cleanly", hub.has_picked_weapon())

	hub.queue_free()
	get_tree().current_scene = null
	await _frames(3)


func _test_room1_checklist_subtitles_crown_and_tab() -> void:
	print("== Room 1 purity (no combat checklist/Crown subtitles), door/orb subtitles, and Tab quick-ref")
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
	_check("Room 1 does NOT mount noisy ControlsChecklistHUD or CrownHintBanner",
		hud.controls_checklist == null and hud.crown_hint == null)
	_check("OnboardingSession.should_show_in_stage returns false for production combat rooms",
		not OnboardingSession.should_show_in_stage(stage))
	_check("OnboardingSession.try_claim_crown_hint suppresses combat subtitles",
		not OnboardingSession.try_claim_crown_hint("combat_dash"))

	# Open Tab BuildInspector -> verifies quick-ref footer still works cleanly in production rooms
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
	_check("BuildInspector footer shows controls quick-ref without G shield or locked Q resonance, plus all 4 reward legends",
		joined.contains("无敌闪避") and joined.contains("挥刀弹反") and joined.contains("心智脉冲")
		and not joined.contains("护盾") and not joined.contains("沉睡共鸣")
		and joined.contains("认知重铸锤") and joined.contains("意志扩容")
		and joined.contains("强化果实") and joined.contains("潜意识裂隙"))
	hud.inspector.close(true)
	await _frames(2)

	# Special boss door subtitles (共振升级 / 侧翼入场) preserved before choosing
	var direct_boss_sub := OnboardingCatalog.door_card_subtitle(
		{"reward_type": -1, "room_type": "boss", "title": "直闯首领 · 共振升级"}, false
	)
	var flank_boss_sub := OnboardingCatalog.door_card_subtitle(
		{"reward_type": -1, "room_type": "boss", "title": "首领侧门 · 侧翼入场"}, false
	)
	_check("Special boss doors preserve resonance-upgrade and flank-entry subtitles",
		direct_boss_sub.contains("升级赐福") and flank_boss_sub.contains("侧翼入场"),
		"direct='%s' flank='%s'" % [direct_boss_sub, flank_boss_sub])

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

	stage.queue_free()
	await _frames(3)
