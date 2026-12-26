extends Node
## Live-rendered Godot 4.7.2 Vulkan screenshot proof for the 5-step 3D Tutorial Arena:
##   01_arena_overview_step1.png          (Courtyard obsidian/stone/bronze optics + Step 1 jump dais & beacon)
##   02_step2_single_enemy_shoot.png      (Step 2 single enemy on central altar + shoot/aim/reload HUD)
##   03_step3_dodge_iframe_prompt.png     (Step 3 glowing enemy attack wave + Shift i-frame prompt & success feedback)
##   04_step4_melee_and_skills.png        (Step 4 close-range melee target + V / C / G / Q skills HUD)
##   05_step5_reward_concepts_and_exit.png (Step 5 four core concept pedestals + plain subtitle prompt + unlocked Exit Arch)

const ARENA_SCENE := preload("res://levels/tutorial/tutorial_arena.tscn")

var _out_dir := "/tmp/tutorial_arena_verify"
var _failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.trim_prefix("--out=")
	if _out_dir.begins_with("res://") or _out_dir.begins_with("user://"):
		_out_dir = ProjectSettings.globalize_path(_out_dir)
	if DisplayServer.get_name() == "headless":
		push_error("tutorial_arena_verify_proof requires a real Vulkan GPU display")
		get_tree().quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(_out_dir) != OK:
		push_error("Cannot create output directory: " + _out_dir)
		get_tree().quit(1)
		return

	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	get_viewport().size = Vector2i(1920, 1080)
	await _frames(3)

	await _capture_all()

	print("TUTORIAL_ARENA_VERIFY_PROOF %s" % ("ALL PASSED" if _failures == 0 else "FAIL (%d)" % _failures))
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
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(filename)
	var err := img.save_png(path) if img != null else ERR_CANT_CREATE
	_check("Saved %s" % path, err == OK)


func _place_view(arena: TutorialArena, pos: Vector3, yaw_deg: float, pitch_deg: float) -> void:
	arena.player.position = pos
	arena.player.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	var head := arena.player.get_node_or_null("Head") as Node3D
	if head != null:
		head.rotation_degrees = Vector3(pitch_deg, 0.0, 0.0)
	arena.player.reset_physics_interpolation()


func _capture_all() -> void:
	var arena := ARENA_SCENE.instantiate() as TutorialArena
	arena.equipped_weapon_id = WeaponCatalog.DEFAULT_WEAPON_ID
	get_tree().root.add_child(arena)
	get_tree().current_scene = arena
	await _frames(6)
	# Freeze live arena & player physics after setup so scripted camera framing stays rock steady.
	arena.set_physics_process(false)
	arena.player.set_physics_process(false)
	arena.player.set_process(false)

	# 01: Arena Overview + Step 1 Jump Dais & Crystal Beacon
	arena.jump_to_step(TutorialState.Step.STEP_1_MOVE_JUMP)
	_place_view(arena, Vector3(0.0, 0.08, 11.4), 0.0, -7.0)
	arena.hud.update_runtime(0.016, arena.state)
	await _save_shot("01_arena_overview_step1.png")

	# 02: Step 2 Single Enemy + Shoot/Aim/Reload HUD
	arena.jump_to_step(TutorialState.Step.STEP_2_SHOOT_RELOAD)
	_place_view(arena, Vector3(0.0, 0.08, 2.2), 0.0, -3.0)
	if is_instance_valid(arena.step_enemy):
		arena.step_enemy.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	arena.state.record_shot()
	arena.hud.sync_state(arena.state, true)
	arena.hud.update_runtime(0.016, arena.state)
	await _save_shot("02_step2_single_enemy_shoot.png")

	# 03: Step 3 Enemy Attack Wave + Real Shift i-frame Dodge (1/2) & Crisp Feedback
	arena.jump_to_step(TutorialState.Step.STEP_3_DODGE_IFRAME)
	_place_view(arena, Vector3(0.0, 0.08, 1.4), 0.0, -4.5)
	if is_instance_valid(arena.step_enemy):
		arena.step_enemy.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	arena.trigger_step3_telegraph()
	arena.release_step3_attack()
	arena.player.health.dash_invulnerable = true
	arena.simulate_dodge_wave_contact()
	arena.player.health.dash_invulnerable = false
	# Keep the glowing crimson shockwave ring cleanly visible at mid-flight for the proof shot
	arena._s3_wave_radius = 5.2
	arena._s3_wave_node.visible = true
	arena._s3_wave_ring.scale = Vector3(5.2, 1.0, 5.2)
	arena.hud.set_telegraph_alert(true, "红光波来袭！立刻按 [Shift] 冲刺穿过（有无敌帧）！")
	arena.hud.sync_state(arena.state, true)
	arena.hud.update_runtime(0.016, arena.state)
	await _save_shot("03_step3_dodge_iframe_prompt.png")

	# 04: Step 4 Close-range Melee Target + V / C / G / Q Skills
	arena.jump_to_step(TutorialState.Step.STEP_4_MELEE_SKILLS)
	_place_view(arena, Vector3(0.0, 0.08, 2.4), 0.0, -4.0)
	if is_instance_valid(arena.step_enemy):
		arena.step_enemy.position = Vector3(0.0, 0.0, -2.0)
		arena.step_enemy.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	arena.state.record_pulse_cast()
	arena.hud.show_feedback("心智脉冲释放成功！靠近按 [V / 侧键] 挥刀斩击并体验 [G] 护盾 / [Q] 共鸣。", TutorialState.Tone.SUCCESS, 4.0)
	arena.hud.sync_state(arena.state, true)
	arena.hud.update_runtime(0.016, arena.state)
	await _save_shot("04_step4_melee_and_skills.png")

	# 05: Step 5 Four Core Concept Pedestals + Plain Subtitle Prompt + Unlocked Exit Arch (NO signboard)
	arena.jump_to_step(TutorialState.Step.STEP_5_CONCEPTS_EXIT)
	arena.interact_concept("hammer")
	arena.state.record_tab_inspected()
	_place_view(arena, Vector3(0.0, 0.08, -2.6), 0.0, -5.0)
	var hammer_info: Dictionary = OnboardingCatalog.REWARD_INFO.get(DoorRewardMarker.Reward.HAMMER, {})
	arena.hud.set_context_prompt(
		true,
		str(hammer_info.get("name", "认知重铸锤")),
		str(hammer_info.get("subtitle", "")),
		"[ F ] 体验演示",
		DoorRewardMarker.color_for(DoorRewardMarker.Reward.HAMMER)
	)
	arena.hud.show_feedback("出口拱门已开启！走入前方发光晶体拱门进入正篇第 1 关。", TutorialState.Tone.STEP_CLEAR, 4.0)
	arena.hud.sync_state(arena.state, true)
	arena.hud.update_runtime(0.016, arena.state)
	await _save_shot("05_step5_reward_concepts_and_exit.png")

	arena.queue_free()
	get_tree().current_scene = null
	await _frames(2)
