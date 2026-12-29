extends Node
## Real-window GPU screenshot verification for Roadshow Demo Mode on Windows Godot 4.7.2.
## Captures 1920x1080 live frames into --out=<dir> (e.g. /tmp/roadshow_demo_verify/).

var _out_dir := "/tmp/roadshow_demo_verify"
var _failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.trim_prefix("--out=")
	if _out_dir.begins_with("res://") or _out_dir.begins_with("user://"):
		_out_dir = ProjectSettings.globalize_path(_out_dir)
	if DisplayServer.get_name() == "headless":
		push_error("roadshow_demo_proof requires a real GPU display")
		get_tree().quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(_out_dir) != OK:
		push_error("Cannot create output directory: " + _out_dir)
		get_tree().quit(1)
		return
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	tree.current_scene = null
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	get_viewport().size = Vector2i(1920, 1080)
	await _frames(3)

	# 1. Start Stage 1 via one-click roadshow API and capture Console Tab 5 pinned zone
	var ok_s1 := await ShowcaseConsole.start_roadshow_demo_and_wait()
	_check("loaded Stage 1 wrath_1.tscn", ok_s1)
	await _frames(8)

	ShowcaseConsole.open()
	ShowcaseConsole.select_tab(4)
	await _save_shot("01_console_roadshow_pinned_zone.png")
	ShowcaseConsole.close()
	await _frames(5)
	await _save_shot("02_stage1_wrath_shotgun_live.png")

	# 2. Clear Stage 1 -> single Fear Boss astrolabe portal + top restrained prompt strip
	var stage1 := ShowcaseRuntime.find_realm_stage(tree)
	if stage1 != null:
		stage1._waves_spawned = stage1.total_waves()
		for enemy in ShowcaseRuntime.find_enemies(tree):
			if is_instance_valid(enemy) and is_instance_valid(enemy.health) and not enemy.health.is_dead():
				enemy.health.apply_true_damage(99999.0, null, &"proof_clear")
	await _frames(10)
	# Wait out any brief clear hitstop so the portal is unlocked and visible
	var wait_guard := 0
	while stage1 != null and not stage1.exit_ready and wait_guard < 120:
		await tree.process_frame
		wait_guard += 1
	if stage1 != null and is_instance_valid(stage1.player) and not stage1.exit_door_entries.is_empty():
		var door_node := stage1.exit_door_entries[0].get("node") as Node3D
		if is_instance_valid(door_node):
			# Position player facing the unlocked astrolabe portal cleanly
			var view_pos := door_node.global_position + Vector3(0.0, 0.2, 8.5)
			stage1.player.global_position = view_pos
			stage1.player.look_at(door_node.global_position + Vector3(0.0, 2.4, 0.0), Vector3.UP)
	await _frames(6)
	await _save_shot("03_stage1_clear_portal_prompt.png")

	# 3. Cross portal seamlessly into Stage 2 fear_boss (auto-swap to Split-Eye Pistol)
	if stage1 != null:
		stage1._commit_door_choice(0)
	var ok_s2 := await _wait_until_path("res://maps/realms/fear_boss.tscn")
	_check("crossed portal into Stage 2 fear_boss.tscn", ok_s2)
	await _frames(8)
	await _save_shot("04_stage2_fear_boss_pistol_live.png")

	# 4. Defeat Fear Boss -> capture restrained obsidian crystal completion banner
	var stage2 := ShowcaseRuntime.find_realm_stage(tree)
	for enemy in ShowcaseRuntime.find_enemies(tree):
		if is_instance_valid(enemy) and is_instance_valid(enemy.health) and not enemy.health.is_dead():
			enemy.health.apply_true_damage(999999.0, null, &"proof_boss_clear")
	var done_guard := 0
	while ShowcaseConsole.roadshow_state != ShowcaseConsole.RoadshowState.COMPLETED and done_guard < 180:
		await tree.process_frame
		done_guard += 1
	_check("reached COMPLETED roadshow state", ShowcaseConsole.roadshow_state == ShowcaseConsole.RoadshowState.COMPLETED)
	await _frames(6)
	await _save_shot("05_stage2_roadshow_complete_banner.png")

	ShowcaseConsole.close(true)
	ShowcaseConsole.reset_all_overrides()
	print("ROADSHOW_DEMO_PROOF %s" % ("ALL PASSED" if _failures == 0 else "FAIL (%d)" % _failures))
	tree.quit(0 if _failures == 0 else 1)


func _wait_until_path(expected_path: String) -> bool:
	var tree := get_tree()
	for _i in 180:
		await tree.process_frame
		if not ShowcaseConsole._teleporting and ShowcaseRuntime.current_stage_path(tree) == expected_path:
			return true
	return false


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
