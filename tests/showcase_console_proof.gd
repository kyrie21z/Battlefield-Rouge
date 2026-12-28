extends Node
## Real-window GPU screenshot verification for ShowcaseConsole on Windows Godot 4.7.2.
## Captures 1920x1080 live-rendered frames in wrath_1.tscn and fear_boss.tscn into --out=<dir>.
## Never commits screenshots into git; meant for /tmp/showcase_console_verify/.

var _out_dir := "/tmp/showcase_console_verify"
var _failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.trim_prefix("--out=")
	if _out_dir.begins_with("res://") or _out_dir.begins_with("user://"):
		_out_dir = ProjectSettings.globalize_path(_out_dir)
	if DisplayServer.get_name() == "headless":
		push_error("showcase_console_proof requires a real GPU display")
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

	# 1. Load wrath_1.tscn with Wrath Gatling Meltflow preset & open ShowcaseConsole
	ShowcaseConsole.apply_builtin_preset("wrath_gatling")
	ShowcaseConsole.set_infinite_ammo_zero_heat(true)
	ShowcaseConsole.set_lock_one_hp(true)
	var ok_wrath := await ShowcaseConsole.teleport_to_stage_and_wait("res://maps/realms/wrath_1.tscn")
	_check("loaded wrath_1.tscn", ok_wrath)
	await _frames(6)

	ShowcaseConsole.open()
	ShowcaseConsole.select_tab(0)
	await _save_shot("01_wrath1_console_loadout.png")

	ShowcaseConsole.select_tab(1)
	await _save_shot("02_wrath1_console_boons.png")

	# Close console and capture live Wrath Gatling combat frame
	ShowcaseConsole.close()
	await _frames(6)
	var p1 := ShowcaseRuntime.find_player(tree)
	if p1 != null and is_instance_valid(p1.weapon):
		p1.weapon._cooldown = 0.0
		p1.weapon.try_fire()
	await _save_shot("03_wrath1_gatling_live_combat.png")

	# 2. Switch to Fear Shotgun Core-Crack preset & jump straight to fear_boss.tscn
	ShowcaseConsole.apply_builtin_preset("fear_shotgun")
	ShowcaseConsole.set_enemy_hp_mult(1.5)
	ShowcaseConsole.set_enemy_speed_mult(1.15)
	var ok_boss := await ShowcaseConsole.teleport_to_stage_and_wait("res://maps/realms/fear_boss.tscn")
	_check("loaded fear_boss.tscn", ok_boss)
	await _frames(8)

	ShowcaseConsole.open()
	ShowcaseConsole.select_tab(2)
	await _save_shot("04_fear_boss_console_enemies.png")

	ShowcaseConsole.select_tab(4)
	await _save_shot("05_fear_boss_console_stages.png")

	# Close console and capture live Fear Boss shotgun combat frame
	ShowcaseConsole.close()
	await _frames(6)
	await _save_shot("06_fear_boss_shotgun_live_combat.png")

	ShowcaseConsole.close(true)
	ShowcaseConsole.reset_all_overrides()
	print("SHOWCASE_CONSOLE_PROOF %s" % ("ALL PASSED" if _failures == 0 else "FAIL (%d)" % _failures))
	tree.quit(0 if _failures == 0 else 1)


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
