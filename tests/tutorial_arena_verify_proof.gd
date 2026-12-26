extends Node
## Live-rendered Godot 4.7.2 Vulkan screenshot proof for Tutorial Polish v2:
##   01_step4_melee_and_pulse_only.png  (Step 4 close-range melee + C mind pulse only; no G shield / Q resonance)
##   02_step5_real_models_wide.png      (Step 5 four real-model concept pedestals: hammer/fruit/vitality GLBs + RiftPortal)
##   03_step5_real_models_closeup.png   (Close-up of Hammer orb and Resonance Fruit orb + legible plaques)
##   04_tab_quickref_no_g_shield.png    (Tab BuildInspector quick-ref footer with no G shield and no locked Q resonance)

const ARENA_SCENE := preload("res://levels/tutorial/tutorial_arena.tscn")

var _out_dir := "/tmp/tutorial_polish_v2_verify"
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
	# Freeze live arena & player physics/mouse input after setup so scripted camera framing stays rock steady.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	arena.set_physics_process(false)
	arena.player.set_physics_process(false)
	arena.player.set_process(false)
	arena.player.set_process_input(false)
	arena.player.set_process_unhandled_input(false)

	# 01: Step 4 Close-range Melee + C Mind Pulse ONLY (no G shield / no Q resonance)
	arena.jump_to_step(TutorialState.Step.STEP_4_MELEE_SKILLS)
	_place_view(arena, Vector3(0.0, 0.08, 2.4), 0.0, -4.0)
	if is_instance_valid(arena.step_enemy):
		arena.step_enemy.position = Vector3(0.0, 0.0, -2.0)
		arena.step_enemy.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	arena.state.record_pulse_cast()
	arena.hud.show_feedback("心智脉冲释放成功！靠近按 [V / 侧键] 挥刀击破近身靶标即可过关。", TutorialState.Tone.SUCCESS, 4.0)
	arena.hud.sync_state(arena.state, true)
	arena.hud.update_runtime(0.016, arena.state)
	await _save_shot("01_step4_melee_and_pulse_only.png")

	# 02: Step 5 Four Real-Model Concept Pedestals Wide Overview
	arena.jump_to_step(TutorialState.Step.STEP_5_CONCEPTS_EXIT)
	arena.interact_concept("hammer")
	arena.state.record_tab_inspected()
	# Angle the 3 GLB orbs to a clear 3/4 silhouette for wide inspection.
	var pedestals: Array = arena.arch_refs.get("pedestals", [])
	for idx in pedestals.size():
		var ped: Dictionary = pedestals[idx]
		var relic := ped.get("relic") as Node3D
		if is_instance_valid(relic) and str(ped.get("model_type", "")) == "glb":
			relic.rotation_degrees = Vector3(0.0, -28.0 + float(idx) * 14.0, 0.0)
	_place_view(arena, Vector3(0.0, 0.08, -3.2), 0.0, -5.0)
	arena.hud.set_context_prompt(false)
	arena.hud.show_feedback("出口拱门已开启！四座核心奖励演示台均已点亮。", TutorialState.Tone.STEP_CLEAR, 4.0)
	arena.hud.sync_state(arena.state, true)
	arena.hud.update_runtime(0.016, arena.state)
	await _frames(4)
	await _save_shot("02_step5_real_models_wide.png")

	# 03: Step 5 Close-up of Hammer Orb & Resonance Fruit Orb + Plaques
	_place_view(arena, Vector3(-3.05, 0.08, -6.3), 2.5, -5.5)
	arena.hud.set_context_prompt(false)
	arena.hud.update_runtime(5.0, arena.state)
	arena.hud.sync_state(arena.state, true)
	await _frames(4)
	await _save_shot("03_step5_real_models_closeup.png")

	# 04: Tab BuildInspector Quick-Ref Footer (no G shield, no locked Q resonance)
	_place_view(arena, Vector3(0.0, 0.08, -3.5), 0.0, -5.0)
	arena.player.set_physics_process(true)
	_check("Tab BuildInspector opens cleanly for proof shot", arena.hud.inspector.try_open())
	await _frames(18)
	await _save_shot("04_tab_quickref_no_g_shield.png")
	arena.hud.inspector.close(true)
	arena.player.set_physics_process(false)
	await _frames(4)

	arena.queue_free()
	get_tree().current_scene = null
	await _frames(2)
