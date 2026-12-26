extends Node
## Live-rendered Vulkan GPU screenshot verification for the painless onboarding UI:
##   01_onboarding_choice_modal.png        (TitleScreen + Crystal 参加新手教程 / 直接开始游戏 modal)
##   02_room1_controls_checklist_crown.png (Room 1 live HUD + top-right checklist + Crown dash hint)
##   03_door_orb_plain_subtitles.png       (Cleared room reward doors + plain-language subtitle card + Crown reward hint)
##   04_tab_build_inspector_quick_ref.png  (Tab BuildInspector with Crystal controls & 4-reward quick-ref footer)

const BOOT := preload("res://ui/game_start.tscn")

var _out_dir := "/tmp/onboarding_verify"
var _failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.trim_prefix("--out=")
	if _out_dir.begins_with("res://") or _out_dir.begins_with("user://"):
		_out_dir = ProjectSettings.globalize_path(_out_dir)
	if DisplayServer.get_name() == "headless":
		push_error("onboarding_verify_proof requires a real GPU display")
		get_tree().quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(_out_dir) != OK:
		push_error("Cannot create output directory: " + _out_dir)
		get_tree().quit(1)
		return

	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	get_viewport().size = Vector2i(1920, 1080)
	await _frames(2)

	var orig_prefs := OnboardingSession.prefs_path
	OnboardingSession.prefs_path = "user://onboarding_proof_%d.cfg" % OS.get_process_id()
	OnboardingSession.reset()

	await _capture_01_choice_modal()
	await _capture_02_03_04_room_views()

	var abs_prefs := ProjectSettings.globalize_path(OnboardingSession.prefs_path)
	if FileAccess.file_exists(abs_prefs):
		DirAccess.remove_absolute(abs_prefs)
	OnboardingSession.prefs_path = orig_prefs
	OnboardingSession.reset()

	print("ONBOARDING_VERIFY_PROOF %s" % ("ALL PASSED" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)


func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [ok] %s" % label)
	else:
		_failures += 1
		print("  [FAIL] %s" % label)


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


func _save_shot(filename: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(filename)
	var err := img.save_png(path) if img != null else ERR_CANT_CREATE
	_check("Saved %s" % path, err == OK)


func _freeze_stage(stage: RealmStage) -> void:
	stage.player.set_process(false)
	stage.player.set_physics_process(false)
	for enemy: Enemy in stage.enemies:
		if is_instance_valid(enemy):
			enemy.set_process(false)
			enemy.set_physics_process(false)


func _capture_01_choice_modal() -> void:
	RunState.clear_fixture()
	RunDirector.reset_campaign()
	var boot := BOOT.instantiate()
	boot.allow_cli_bypass = false
	get_tree().root.add_child(boot)
	get_tree().current_scene = boot
	await _frames(3)

	var primary := boot.title_screen.find_child("Primary", true, false) as Button
	primary.pressed.emit()
	await _frames(4)
	_check("Choice modal visible over TitleScreen", is_instance_valid(boot.onboarding_modal))
	await _save_shot("01_onboarding_choice_modal.png")

	boot.queue_free()
	get_tree().current_scene = null
	await _frames(2)


func _capture_02_03_04_room_views() -> void:
	OnboardingSession.start_tutorial(false)
	RunDirector.randomize_realm_order = false
	RunDirector.begin_run(2048, false)
	RunDirector.add_mind_dust(180)
	RunDirector.door_rerolls = 2

	var stage := (load("res://maps/realms/sloth_1.tscn") as PackedScene).instantiate() as RealmStage
	stage.campaign = true
	stage.skip_entry_reward = true
	stage.depth = 0
	stage.room_index = 0
	add_child(stage)
	await _frames(3)
	get_tree().paused = false
	_freeze_stage(stage)

	var hud: RealmHUD = stage.hud
	var player: Player = stage.player
	var checklist: ControlsChecklistHUD = hud.controls_checklist
	var crown: CrownHintBanner = hud.crown_hint

	# 02: Room 1 controls checklist (2 done/faded, key combat actions highlighted) + Crown dash hint
	checklist.mark_action_done("move_jump")
	checklist.mark_action_done("fire_aim")
	crown.trigger_once("combat_dash", OnboardingCatalog.crown_combat_dash_line(), 12.0)
	hud._process(0.016)
	await _frames(2)
	await _save_shot("02_room1_controls_checklist_crown.png")

	# 03: Cleared room with real Hammer + Resonance + Rift doors & plain-language subtitle card
	checklist.dismiss()
	crown.clear_hint()
	stage.cleared = true
	stage.exit_ready = true
	stage.configure_exit_doors([
		{"room_type": "combat", "reward_type": int(DoorRewardMarker.Reward.HAMMER), "is_miniboss": false},
		{"room_type": "combat", "reward_type": int(DoorRewardMarker.Reward.RESONANCE), "is_miniboss": false},
		{"room_type": "rift", "reward_type": int(DoorRewardMarker.Reward.RIFT), "is_miniboss": false},
	])
	await _frames(2)
	# Position player cleanly in front of the unlocked Hammer door within interact range
	var door_pos: Vector3 = stage.get_exit_door_position(0)
	player.global_position = door_pos + Vector3(0.0, 0.1, 3.6)
	player.look_at(door_pos + Vector3(0.0, 2.2, 0.0), Vector3.UP)
	crown.trigger_once("reward_hammer_proof", OnboardingCatalog.crown_reward_line(DoorRewardMarker.Reward.HAMMER, false), 12.0)
	hud._process(0.016)
	await _frames(2)
	await _save_shot("03_door_orb_plain_subtitles.png")

	# 04: Tab BuildInspector with equipped boons + hammer + Crystal controls & 4-reward quick-ref footer
	for card: BoonData in BoonCatalog.all():
		if card.slot == BoonData.Slot.GUN and card.sin == PsycheFragments.SLOTH:
			player.boons.equip(card)
			break
	for card: BoonData in BoonCatalog.all():
		if card.slot == BoonData.Slot.BLADE and card.sin == PsycheFragments.WRATH:
			player.boons.equip(card)
			break
	for card: BoonData in BoonCatalog.all():
		if card.slot == BoonData.Slot.PULSE and card.sin == PsycheFragments.FEAR:
			player.boons.equip(card)
			break
	player.set_active_hammers(["pistol_wild_fan"])
	player.fragments.acquire(PsycheFragments.SLOTH)
	player.set_physics_process(true)
	_check("BuildInspector opens for screenshot", hud.inspector.try_open())
	await _frames(5)
	await _save_shot("04_tab_build_inspector_quick_ref.png")

	hud.inspector.close(true)
	stage.queue_free()
	await _frames(2)
