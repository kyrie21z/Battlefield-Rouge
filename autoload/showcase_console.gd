extends Node
## Global Autoload: In-game Showcase & Tuning Console (`ShowcaseConsole`).
## Hotkeys: ` (KEY_QUOTELEFT) or F10. Available in every scene via CanvasLayer (layer=75).
## Never mutates or writes formal 3-slot MetaSaveSlots; user presets live in user://showcase_presets.json.

signal opened
signal closed
signal config_changed
signal roadshow_state_changed(state: int)

enum RoadshowState {
	INACTIVE,
	STAGE_1_ACTIVE,
	STAGE_1_PORTAL_READY,
	STAGE_1_FALLEN,
	STAGE_2_ACTIVE,
	STAGE_2_FALLEN,
	COMPLETED,
}

const LAYER_INDEX := 98
const TITLE_SCENE_PATH := "res://ui/game_start.tscn"

var config: ShowcaseConfig = ShowcaseConfig.new()
var preset_store: ShowcasePresetStore = ShowcasePresetStore.new()
var capture_requests: int = 0
var roadshow_state: int = RoadshowState.INACTIVE

var _layer: CanvasLayer
var _roadshow_overlay: RoadshowDemoOverlay
var _ui: ShowcaseConsoleUI
var _open: bool = false
var _was_paused: bool = false
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _teleporting: bool = false
var _teleport_token: int = 0
var _applying_config: bool = false
var _last_scene_id: int = 0
var _bound_player: Player
var _bound_roadshow_stage: RealmStage


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.name = "ShowcaseConsoleLayer"
	_layer.layer = LAYER_INDEX
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)

	_roadshow_overlay = RoadshowDemoOverlay.new()
	_roadshow_overlay.name = "RoadshowDemoOverlay"
	_roadshow_overlay.setup(self)
	_layer.add_child(_roadshow_overlay)

	_ui = ShowcaseConsoleUI.new()
	_ui.name = "ShowcaseConsoleUI"
	_ui.setup(self)
	_layer.add_child(_ui)

	var tree := get_tree()
	if tree != null:
		tree.node_added.connect(_on_tree_node_added)
	_ensure_top_input_order.call_deferred()


func _exit_tree() -> void:
	_unbind_roadshow_stage()
	_unbind_live_player()
	var tree := get_tree()
	if tree != null and tree.node_added.is_connected(_on_tree_node_added):
		tree.node_added.disconnect(_on_tree_node_added)
	if _open:
		_open = false
		if tree != null:
			tree.paused = _was_paused
		Input.mouse_mode = _prev_mouse_mode
	Engine.time_scale = 1.0
	MetaProgression.set_showcase_sandbox(false)


func _ensure_top_input_order() -> void:
	var tree := get_tree()
	if tree == null or not is_instance_valid(tree.root):
		return
	var root := tree.root
	if get_parent() == root and get_index() != root.get_child_count() - 1:
		root.move_child(self, root.get_child_count() - 1)


func _bind_live_player(player: Player) -> void:
	if _bound_player == player:
		return
	_unbind_live_player()
	if not is_instance_valid(player):
		return
	_bound_player = player
	if player.boons != null and not player.boons.changed.is_connected(_on_live_player_build_changed):
		player.boons.changed.connect(_on_live_player_build_changed)
	if not player.weapon_equipped.is_connected(_on_live_player_weapon_equipped):
		player.weapon_equipped.connect(_on_live_player_weapon_equipped)
	if is_instance_valid(player.weapon) and not player.weapon.hammers_changed.is_connected(_on_live_player_hammers_changed):
		player.weapon.hammers_changed.connect(_on_live_player_hammers_changed)


func _unbind_live_player() -> void:
	if is_instance_valid(_bound_player):
		if _bound_player.boons != null and _bound_player.boons.changed.is_connected(_on_live_player_build_changed):
			_bound_player.boons.changed.disconnect(_on_live_player_build_changed)
		if _bound_player.weapon_equipped.is_connected(_on_live_player_weapon_equipped):
			_bound_player.weapon_equipped.disconnect(_on_live_player_weapon_equipped)
		if is_instance_valid(_bound_player.weapon) and _bound_player.weapon.hammers_changed.is_connected(_on_live_player_hammers_changed):
			_bound_player.weapon.hammers_changed.disconnect(_on_live_player_hammers_changed)
	_bound_player = null


func _on_live_player_weapon_equipped(_wid: String, _lv: int, _aid: String, _arank: int) -> void:
	_on_live_player_build_changed()


func _on_live_player_hammers_changed(_hammers: Array) -> void:
	_on_live_player_build_changed()


func _on_live_player_build_changed() -> void:
	if _applying_config or _teleporting or not config.active:
		return
	var tree := get_tree()
	if tree != null:
		ShowcaseRuntime.sync_from_live(tree, config)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if code == KEY_F9:
		if _open and _ui != null and _ui.has_text_input_focus():
			return
		if key.ctrl_pressed:
			start_roadshow_stage(2)
		else:
			start_roadshow_demo()
		get_viewport().set_input_as_handled()
		return
	if code == KEY_F10:
		toggle()
		get_viewport().set_input_as_handled()
		return
	if code == KEY_QUOTELEFT:
		if _open and _ui != null and _ui.has_text_input_focus():
			return
		toggle()
		get_viewport().set_input_as_handled()
		return
	if _open:
		if code == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
			return
		# Block underlying modal hotkeys (Tab/F3/F8/Pause) while ShowcaseConsole is open.
		if not (_ui != null and _ui.has_text_input_focus()):
			if event.is_action_pressed("inspect_build") \
					or event.is_action_pressed("pause") \
					or event.is_action_pressed("toggle_debug") \
					or code == KEY_F8:
				get_viewport().set_input_as_handled()
		return
	if roadshow_state == RoadshowState.STAGE_1_FALLEN or roadshow_state == RoadshowState.STAGE_2_FALLEN:
		if code == KEY_R:
			retry_current_roadshow_stage()
			get_viewport().set_input_as_handled()
			return
		if code == KEY_ESCAPE:
			exit_roadshow_to_title()
			get_viewport().set_input_as_handled()
			return
	elif roadshow_state == RoadshowState.COMPLETED:
		if code == KEY_ESCAPE:
			exit_roadshow_to_title()
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(_roadshow_overlay) and _roadshow_overlay.is_modal_visible():
		if event.is_action_pressed("inspect_build") \
				or event.is_action_pressed("pause") \
				or event.is_action_pressed("toggle_debug") \
				or code == KEY_F8:
			get_viewport().set_input_as_handled()
			return


func _process(_delta: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var cur := tree.current_scene
	if is_instance_valid(cur):
		var cur_id := cur.get_instance_id()
		if cur_id != _last_scene_id:
			_last_scene_id = cur_id
			_ensure_top_input_order()
			if not _teleporting:
				if cur.scene_file_path == TITLE_SCENE_PATH and is_roadshow_active():
					exit_roadshow_mode(true)
				elif config.active:
					_reapply_after_scene_entry.call_deferred(cur_id)
	if not config.active:
		return
	var live_player := ShowcaseRuntime.find_player(tree)
	if live_player != null and live_player != _bound_player:
		_bind_live_player(live_player)
	if not tree.paused and not _open:
		ShowcaseRuntime.apply_zero_cooldowns_tick(tree, config)
		if not HitStop.is_active() and not is_equal_approx(Engine.time_scale, config.time_scale):
			ShowcaseRuntime.apply_time_scale(config)


func _on_tree_node_added(node: Node) -> void:
	if not config.active:
		return
	if node is Enemy:
		var enemy := node as Enemy
		_apply_enemy_deferred.call_deferred(enemy)


func _apply_enemy_deferred(enemy: Enemy) -> void:
	if not config.active or not is_instance_valid(enemy):
		return
	ShowcaseRuntime.apply_enemy_node(enemy, config)


func _reapply_after_scene_entry(expected_scene_id: int) -> void:
	var tree := get_tree()
	if tree == null or not config.active:
		return
	await tree.process_frame
	if not config.active or not is_instance_valid(tree.current_scene):
		return
	if tree.current_scene.get_instance_id() != expected_scene_id:
		return
	_ensure_top_input_order()
	_applying_config = true
	ShowcaseRuntime.apply_all(tree, config)
	_applying_config = false
	_bind_live_player(ShowcaseRuntime.find_player(tree))


func is_open() -> bool:
	return _open


func toggle() -> void:
	if _open:
		close()
	else:
		open()


func open() -> void:
	if _open:
		return
	var tree := get_tree()
	if tree == null:
		return
	_ensure_top_input_order()
	var live_player := ShowcaseRuntime.find_player(tree)
	if live_player != null:
		ShowcaseRuntime.sync_from_live(tree, config)
		_bind_live_player(live_player)
	elif not config.active:
		ShowcaseRuntime.sync_from_live(tree, config)
	_was_paused = tree.paused
	_prev_mouse_mode = Input.mouse_mode
	HitStop.restore()
	_open = true
	tree.paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(_ui):
		_ui.visible = true
		_refresh_ui()
	opened.emit()


func close(leaving_scene := false) -> void:
	if not _open:
		return
	var tree := get_tree()
	_open = false
	if is_instance_valid(_ui):
		_ui.visible = false
	if tree != null:
		tree.paused = false if leaving_scene else _was_paused
	if leaving_scene:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		var live_player := ShowcaseRuntime.find_player(tree)
		if not _was_paused and (_prev_mouse_mode == Input.MOUSE_MODE_CAPTURED
				or (DisplayServer.get_name() == "headless" and live_player != null)):
			capture_requests += 1
		Input.mouse_mode = _prev_mouse_mode
		if config.active and not tree.paused:
			ShowcaseRuntime.apply_time_scale(config)
	closed.emit()


func select_tab(index: int) -> void:
	if is_instance_valid(_ui):
		_ui.select_tab(index)


func get_ui() -> ShowcaseConsoleUI:
	return _ui


func get_roadshow_overlay() -> RoadshowDemoOverlay:
	return _roadshow_overlay


func is_roadshow_active() -> bool:
	return roadshow_state != RoadshowState.INACTIVE


func roadshow_stage_number() -> int:
	match roadshow_state:
		RoadshowState.STAGE_1_ACTIVE, RoadshowState.STAGE_1_PORTAL_READY, RoadshowState.STAGE_1_FALLEN:
			return 1
		RoadshowState.STAGE_2_ACTIVE, RoadshowState.STAGE_2_FALLEN, RoadshowState.COMPLETED:
			return 2
		_:
			return 0


func roadshow_status_text() -> String:
	match roadshow_state:
		RoadshowState.STAGE_1_ACTIVE:
			return "路演进行中 · 关 1 愤怒喷子（HP×1.4）"
		RoadshowState.STAGE_1_PORTAL_READY:
			return "路演关 1 已清空 · 等待穿门进关 2"
		RoadshowState.STAGE_1_FALLEN:
			return "路演关 1 阵亡 · 按 R 原地重开"
		RoadshowState.STAGE_2_ACTIVE:
			return "路演进行中 · 关 2 恐惧首领手枪（HP×1.0）"
		RoadshowState.STAGE_2_FALLEN:
			return "路演关 2 阵亡 · 按 R 原地重开"
		RoadshowState.COMPLETED:
			return "路演演示完成 · 按 F9 再打一轮"
		_:
			return "热键：F9 一键关 1 连打 · Ctrl+F9 直达关 2 Boss"


func _set_roadshow_state(next_state: int) -> void:
	if roadshow_state == next_state:
		return
	roadshow_state = next_state
	roadshow_state_changed.emit(roadshow_state)


func _bind_roadshow_stage(stage: RealmStage) -> void:
	_unbind_roadshow_stage()
	if not is_instance_valid(stage):
		return
	_bound_roadshow_stage = stage
	if not stage.exit_doors_unlocked.is_connected(_on_roadshow_exit_doors_unlocked):
		stage.exit_doors_unlocked.connect(_on_roadshow_exit_doors_unlocked)
	if not stage.exit_requested.is_connected(_on_roadshow_exit_requested):
		stage.exit_requested.connect(_on_roadshow_exit_requested)
	if not stage.stage_cleared.is_connected(_on_roadshow_stage_cleared):
		stage.stage_cleared.connect(_on_roadshow_stage_cleared)
	if not stage.player_fallen.is_connected(_on_roadshow_player_fallen):
		stage.player_fallen.connect(_on_roadshow_player_fallen)
	if not stage.title_requested.is_connected(_on_roadshow_title_requested):
		stage.title_requested.connect(_on_roadshow_title_requested)


func _unbind_roadshow_stage() -> void:
	if is_instance_valid(_bound_roadshow_stage):
		if _bound_roadshow_stage.exit_doors_unlocked.is_connected(_on_roadshow_exit_doors_unlocked):
			_bound_roadshow_stage.exit_doors_unlocked.disconnect(_on_roadshow_exit_doors_unlocked)
		if _bound_roadshow_stage.exit_requested.is_connected(_on_roadshow_exit_requested):
			_bound_roadshow_stage.exit_requested.disconnect(_on_roadshow_exit_requested)
		if _bound_roadshow_stage.stage_cleared.is_connected(_on_roadshow_stage_cleared):
			_bound_roadshow_stage.stage_cleared.disconnect(_on_roadshow_stage_cleared)
		if _bound_roadshow_stage.player_fallen.is_connected(_on_roadshow_player_fallen):
			_bound_roadshow_stage.player_fallen.disconnect(_on_roadshow_player_fallen)
		if _bound_roadshow_stage.title_requested.is_connected(_on_roadshow_title_requested):
			_bound_roadshow_stage.title_requested.disconnect(_on_roadshow_title_requested)
	_bound_roadshow_stage = null


func _reset_run_director_for_showcase() -> void:
	RunDirector.active = false
	RunDirector._dead = false
	RunDirector._transitioning = false
	RunDirector.current_stage = null
	RunDirector._epoch += 1


func start_roadshow_demo() -> void:
	start_roadshow_stage(1)


func start_roadshow_stage(stage_number: int) -> void:
	if _teleporting:
		return
	var target_stage := 2 if stage_number == 2 else 1
	var preset := ShowcaseConfig.roadshow_preset_for_stage(target_stage)
	if not ResourceLoader.exists(preset.stage_path):
		_refresh_ui("路演关卡不存在：" + preset.stage_path)
		return
	_unbind_roadshow_stage()
	config = preset
	config.active = true
	MetaProgression.set_showcase_sandbox(true)
	if is_instance_valid(_roadshow_overlay):
		_roadshow_overlay.set_mode(RoadshowDemoOverlay.Mode.HIDDEN)
	_set_roadshow_state(RoadshowState.STAGE_2_ACTIVE if target_stage == 2 else RoadshowState.STAGE_1_ACTIVE)
	_teleporting = true
	_teleport_token += 1
	var token := _teleport_token
	if _open:
		close(true)
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	_do_teleport.call_deferred(preset.stage_path, false, target_stage, token)


func start_roadshow_demo_and_wait() -> bool:
	return await start_roadshow_stage_and_wait(1)


func start_roadshow_stage_and_wait(stage_number: int) -> bool:
	var target_stage := 2 if stage_number == 2 else 1
	var expected_path := ShowcaseConfig.roadshow_preset_for_stage(target_stage).stage_path
	if expected_path.is_empty() or not ResourceLoader.exists(expected_path):
		return false
	start_roadshow_stage(target_stage)
	return await _wait_for_teleport(expected_path)


func retry_current_roadshow_stage() -> void:
	var stage_num := roadshow_stage_number()
	if stage_num <= 0:
		return
	start_roadshow_stage(stage_num)


func retry_current_roadshow_stage_and_wait() -> bool:
	var stage_num := roadshow_stage_number()
	if stage_num <= 0:
		return false
	return await start_roadshow_stage_and_wait(stage_num)


func exit_roadshow_mode(release_sandbox := false) -> void:
	var tree := get_tree()
	var stage := ShowcaseRuntime.find_realm_stage(tree) if tree != null else null
	var was_fallen := stage != null and stage.fallen
	var need_unlock_boss_exit := stage != null and stage.boss_room and stage.boss_defeated and not stage.exit_ready and not stage.fallen
	var was_completed := roadshow_state == RoadshowState.COMPLETED
	_unbind_roadshow_stage()
	if is_instance_valid(_roadshow_overlay):
		_roadshow_overlay.set_mode(RoadshowDemoOverlay.Mode.HIDDEN)
	if stage != null:
		stage.configure_roadshow_mode(0)
	_set_roadshow_state(RoadshowState.INACTIVE)
	if was_completed or need_unlock_boss_exit:
		_was_paused = false
		if tree != null and not _open:
			tree.paused = false
	if need_unlock_boss_exit and stage != null:
		stage._unlock_gate()
	if release_sandbox:
		_unbind_live_player()
		config = ShowcaseConfig.new()
		config.active = false
		Engine.time_scale = 1.0
		MetaProgression.set_showcase_sandbox(false)
	if was_fallen:
		exit_roadshow_to_title()
		return
	_refresh_ui("已退出路演演示模式")
	config_changed.emit()


func exit_roadshow_to_title() -> void:
	if _teleporting:
		return
	_unbind_roadshow_stage()
	if is_instance_valid(_roadshow_overlay):
		_roadshow_overlay.set_mode(RoadshowDemoOverlay.Mode.HIDDEN)
	_set_roadshow_state(RoadshowState.INACTIVE)
	_unbind_live_player()
	config = ShowcaseConfig.new()
	config.active = false
	HitStop.restore()
	Engine.time_scale = 1.0
	MetaProgression.set_showcase_sandbox(false)
	_was_paused = false
	_teleporting = true
	_teleport_token += 1
	var token := _teleport_token
	if _open:
		close(true)
	_do_exit_to_title.call_deferred(token)


func exit_roadshow_to_title_and_wait() -> bool:
	exit_roadshow_to_title()
	return await _wait_for_teleport(TITLE_SCENE_PATH)


func _do_exit_to_title(token: int = -1) -> void:
	var tree := get_tree()
	if tree == null or (token >= 0 and token != _teleport_token):
		_teleporting = false
		return
	HitStop.restore()
	RunState.clear_fixture()
	_reset_run_director_for_showcase()
	tree.paused = false
	var packed := load(TITLE_SCENE_PATH) as PackedScene
	if packed == null:
		_teleporting = false
		return
	var title := packed.instantiate()
	title.set("allow_cli_bypass", false)
	var previous := tree.current_scene
	tree.root.add_child(title)
	tree.current_scene = title
	if is_instance_valid(previous):
		previous.queue_free()
	await tree.process_frame
	await tree.process_frame
	if token >= 0 and token != _teleport_token:
		return
	_ensure_top_input_order()
	var cur := tree.current_scene
	if is_instance_valid(cur):
		_last_scene_id = cur.get_instance_id()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_teleporting = false
	_refresh_ui("已退出路演模式并返回标题页")
	config_changed.emit()


func _wait_for_teleport(expected_path: String) -> bool:
	var tree := get_tree()
	var guard := 0
	while _teleporting and guard < 180:
		await tree.process_frame
		guard += 1
	return not _teleporting and ShowcaseRuntime.current_stage_path(tree) == expected_path


func _on_roadshow_exit_doors_unlocked(stage: RealmStage, _doors: Array) -> void:
	if stage != _bound_roadshow_stage or roadshow_state != RoadshowState.STAGE_1_ACTIVE:
		return
	_set_roadshow_state(RoadshowState.STAGE_1_PORTAL_READY)
	if is_instance_valid(_roadshow_overlay):
		_roadshow_overlay.set_mode(
			RoadshowDemoOverlay.Mode.PORTAL_HINT,
			1,
			ShowcaseConfig.ROADSHOW_STAGE1_PORTAL_LABEL
		)
	_refresh_ui("关 1 已清空 · 穿门进入关 2（恐惧首领 · 残响手枪）")


func _on_roadshow_exit_requested(stage: RealmStage, _door: Dictionary) -> void:
	if stage != _bound_roadshow_stage or _teleporting:
		return
	if roadshow_state == RoadshowState.STAGE_1_PORTAL_READY or roadshow_state == RoadshowState.STAGE_1_ACTIVE:
		start_roadshow_stage(2)


func _on_roadshow_stage_cleared(stage: RealmStage) -> void:
	if stage != _bound_roadshow_stage or roadshow_state != RoadshowState.STAGE_2_ACTIVE:
		return
	_set_roadshow_state(RoadshowState.COMPLETED)
	var tree := get_tree()
	if tree != null:
		tree.paused = true
	if is_instance_valid(_roadshow_overlay):
		_roadshow_overlay.set_mode(RoadshowDemoOverlay.Mode.COMPLETED, 2)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_ui("路演演示完成 · 按 F9 再打一轮 / Esc 返回标题")


func _on_roadshow_player_fallen(stage: RealmStage, _cause: StringName) -> void:
	if stage != _bound_roadshow_stage:
		return
	if roadshow_state != RoadshowState.STAGE_1_ACTIVE \
			and roadshow_state != RoadshowState.STAGE_1_PORTAL_READY \
			and roadshow_state != RoadshowState.STAGE_2_ACTIVE:
		return
	var stage_num := roadshow_stage_number()
	if stage_num <= 0:
		return
	_set_roadshow_state(RoadshowState.STAGE_2_FALLEN if stage_num == 2 else RoadshowState.STAGE_1_FALLEN)
	if is_instance_valid(_roadshow_overlay):
		_roadshow_overlay.set_mode(RoadshowDemoOverlay.Mode.FALLEN, stage_num)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_ui("路演演示关 %d 阵亡 · 按 R 原地重开本关" % stage_num)


func _on_roadshow_title_requested(stage: RealmStage) -> void:
	if stage != _bound_roadshow_stage:
		return
	exit_roadshow_to_title()


func _activate_and_apply(apply_fn: Callable, toast := "") -> void:
	config.active = true
	MetaProgression.set_showcase_sandbox(true)
	var tree := get_tree()
	if is_instance_valid(tree.current_scene):
		_last_scene_id = tree.current_scene.get_instance_id()
	config.sanitize()
	_applying_config = true
	apply_fn.call()
	_applying_config = false
	_bind_live_player(ShowcaseRuntime.find_player(tree))
	_refresh_ui(toast)
	config_changed.emit()


func _refresh_ui(toast := "") -> void:
	if not is_instance_valid(_ui):
		return
	var telemetry := _collect_telemetry()
	_ui.refresh_all(config, telemetry, preset_store.load_all())
	if not toast.is_empty():
		_ui.set_status_message(toast)


func _collect_telemetry() -> Dictionary:
	var tree := get_tree()
	var path := ShowcaseRuntime.current_stage_path(tree)
	var st_entry := ShowcaseConfig.stage_entry_for_path(path)
	var st_title := str(st_entry.get("title", path.get_file() if not path.is_empty() else "未知场景"))
	var stage := ShowcaseRuntime.find_realm_stage(tree)
	var wave_text := "--"
	if stage != null:
		wave_text = "Boss 战" if stage.boss_room else ("%d / %d" % [stage.current_wave(), stage.total_waves()])
	var player := ShowcaseRuntime.find_player(tree)
	var hp_text := "--"
	var shield_text := "--"
	var ammo_text := "--"
	if player != null:
		if is_instance_valid(player.health):
			hp_text = "%d / %d" % [ceili(player.health.health), ceili(player.health.max_health)]
			shield_text = "%d / %d" % [ceili(player.health.shield_points), ceili(player.health.max_shield)]
		if is_instance_valid(player.weapon) and player.weapon.data != null:
			ammo_text = "%d / %d" % [player.weapon.ammo, player.weapon.magazine_capacity()]
	return {
		"stage_path": path,
		"stage_title": st_title,
		"living_enemies": ShowcaseRuntime.living_enemy_count(tree),
		"wave_text": wave_text,
		"hp_text": hp_text,
		"shield_text": shield_text,
		"ammo_text": ammo_text,
		"roadshow_active": is_roadshow_active(),
		"roadshow_state": roadshow_state,
		"roadshow_stage": roadshow_stage_number(),
		"roadshow_status": roadshow_status_text(),
	}


# ---------------------------------------------------------------------------
# Tab 1: Weapon / Aspect / Level / Hammer / Melee / Keepsake
# ---------------------------------------------------------------------------
func set_weapon(weapon_id: String) -> void:
	var normalized := ShowcaseConfig.normalize_weapon_id(weapon_id)
	config.weapon_id = normalized
	if not WeaponAspectCatalog.belongs_to_weapon(normalized, config.aspect_id):
		config.aspect_id = WeaponAspectCatalog.default_aspect_for_weapon(normalized)
		config.aspect_rank = 1
	config.hammers = []
	var spec := WeaponCatalog.get_spec(normalized)
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_loadout(get_tree(), config),
		"已热切换主武器：%s" % (spec.display_name if spec != null else normalized)
	)


func set_weapon_level(level: int) -> void:
	config.weapon_level = clampi(level, WeaponCatalog.MIN_LEVEL, WeaponCatalog.MAX_LEVEL)
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_loadout(get_tree(), config),
		"主武器强化等级已设为 Lv%d" % config.weapon_level
	)


func set_aspect(aspect_id: String) -> void:
	if not WeaponAspectCatalog.belongs_to_weapon(config.weapon_id, aspect_id):
		return
	config.aspect_id = aspect_id
	if WeaponAspectCatalog.is_original(aspect_id):
		config.aspect_rank = 1
	elif config.aspect_rank < WeaponAspectCatalog.MIN_RANK:
		config.aspect_rank = WeaponAspectCatalog.MAX_RANK
	var spec := WeaponAspectCatalog.get_spec(aspect_id)
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_loadout(get_tree(), config),
		"已切换武器形态：%s" % (spec.display_name if spec != null else aspect_id)
	)


func set_aspect_rank(rank: int) -> void:
	config.aspect_rank = 1 if WeaponAspectCatalog.is_original(config.aspect_id) \
		else clampi(rank, WeaponAspectCatalog.MIN_RANK, WeaponAspectCatalog.MAX_RANK)
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_loadout(get_tree(), config),
		"武器形态阶级已设为 阶 %d" % config.aspect_rank
	)


func set_unrestricted_hammers(enabled: bool) -> void:
	config.unrestricted_hammers = enabled
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_loadout(get_tree(), config),
		"已解除重铸锤上限与互斥（自由实验）" if enabled else "已恢复重铸锤 2 把上限与互斥规则"
	)


func toggle_hammer(hammer_id: String) -> void:
	if not WeaponHammerCatalog.is_valid(hammer_id) or WeaponHammerCatalog.weapon_of(hammer_id) != config.weapon_id:
		return
	if config.hammers.has(hammer_id):
		config.hammers.erase(hammer_id)
	else:
		if not config.unrestricted_hammers:
			if not WeaponHammerCatalog.can_equip(config.weapon_id, config.hammers, hammer_id):
				_refresh_ui("受 2 把上限或互斥限制，可先开启「解除重铸锤上限/互斥」")
				return
		config.hammers.append(hammer_id)
	var hspec := WeaponHammerCatalog.get_spec(hammer_id)
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_loadout(get_tree(), config),
		"重铸锤已更新：%s（当前 %d 把）" % [hspec.display_name if hspec != null else hammer_id, config.hammers.size()]
	)


func set_melee(melee_id: String) -> void:
	config.melee_id = melee_id
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_loadout(get_tree(), config),
		"近战武器：意志短刃"
	)


func set_keepsake(keepsake_id: String) -> void:
	if not KeepsakeCatalog.is_valid(keepsake_id):
		return
	config.keepsake_id = keepsake_id
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_loadout(get_tree(), config),
		"已切换心锚信物：%s %s" % [KeepsakeCatalog.display_name(keepsake_id), KeepsakeCatalog.stars_text(config.keepsake_rank)]
	)


func set_keepsake_rank(rank: int) -> void:
	config.keepsake_rank = clampi(rank, KeepsakeCatalog.MIN_RANK, KeepsakeCatalog.MAX_RANK)
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_loadout(get_tree(), config),
		"信物星级已设为 %s" % KeepsakeCatalog.stars_text(config.keepsake_rank)
	)


# ---------------------------------------------------------------------------
# Tab 2: Boons / Dual / Pride + Built-in Presets
# ---------------------------------------------------------------------------
func toggle_boon(boon_id: String) -> void:
	var card := ShowcaseConfig.boon_by_id(boon_id)
	if card == null:
		return
	var added := false
	if config.has_boon(boon_id):
		config.remove_boon(boon_id)
	else:
		config.set_boon(boon_id, 1, ShowcaseConfig.clamped_rarity_for_card(card, int(card.rarity)))
		added = true
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_boons(get_tree(), config),
		"%s赐福：%s" % ["已装配" if added else "已卸下", card.name]
	)


func set_boon_level(boon_id: String, level: int) -> void:
	var entry := config.get_boon_entry(boon_id)
	if entry.is_empty():
		return
	config.set_boon(boon_id, clampi(level, 1, 5), int(entry.get("rarity", 0)))
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_boons(get_tree(), config),
		"已将 %s 等级调至 Lv%d" % [boon_id, clampi(level, 1, 5)]
	)


func set_boon_rarity(boon_id: String, rarity: int) -> void:
	var entry := config.get_boon_entry(boon_id)
	if entry.is_empty():
		return
	var card := ShowcaseConfig.boon_by_id(boon_id)
	var clamped := ShowcaseConfig.clamped_rarity_for_card(card, rarity)
	config.set_boon(boon_id, int(entry.get("level", 1)), clamped)
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_boons(get_tree(), config),
		"已将 %s 稀有度设为 %s" % [card.name if card != null else boon_id, ShowcaseConfig.rarity_label(clamped)]
	)


func max_out_boons() -> void:
	config.max_out_equipped_boons()
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_boons(get_tree(), config),
		"已将全部 %d 张已装祝福拉满至最高稀有度 Lv5" % config.boons.size()
	)


func clear_boons() -> void:
	config.clear_boons()
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_boons(get_tree(), config),
		"已清空全部祝福"
	)


func apply_builtin_preset(preset_key: String) -> void:
	if preset_key == ShowcaseConfig.ROADSHOW_STAGE1_PRESET_KEY:
		start_roadshow_stage(1)
		return
	if preset_key == ShowcaseConfig.ROADSHOW_STAGE2_PRESET_KEY:
		start_roadshow_stage(2)
		return
	var preset: ShowcaseConfig
	var title := ""
	if preset_key == "wrath_gatling":
		preset = ShowcaseConfig.preset_wrath_gatling()
		title = "预设：愤怒加特林熔流"
	elif preset_key == "fear_shotgun":
		preset = ShowcaseConfig.preset_fear_shotgun()
		title = "预设：恐惧喷子裂核"
	else:
		return
	if is_roadshow_active():
		exit_roadshow_mode(false)
	# Preserve user's current enemy/player tuning multipliers when loading starter build preset.
	preset.enemy_hp_mult = config.enemy_hp_mult
	preset.enemy_damage_mult = config.enemy_damage_mult
	preset.enemy_speed_mult = config.enemy_speed_mult
	preset.enemies_frozen = config.enemies_frozen
	preset.god_mode = config.god_mode
	preset.lock_one_hp = config.lock_one_hp
	preset.infinite_ammo_zero_heat = config.infinite_ammo_zero_heat
	preset.zero_cooldowns = config.zero_cooldowns
	preset.hide_hud = config.hide_hud
	preset.player_damage_mult = config.player_damage_mult
	preset.time_scale = config.time_scale
	config = preset
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_all(get_tree(), config),
		"已套用「%s」（武器、形态、双锤与 %d 张传说 Lv5 祝福实时生效）" % [title, config.boons.size()]
	)


# ---------------------------------------------------------------------------
# Tab 3: Enemies & Battlefield Tuning
# ---------------------------------------------------------------------------
func set_enemy_hp_mult(mult: float) -> void:
	config.enemy_hp_mult = clampf(mult, 0.1, 5.0)
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_enemies(get_tree(), config),
		"敌人血量倍率已设为 %.2fx" % config.enemy_hp_mult
	)


func set_enemy_damage_mult(mult: float) -> void:
	config.enemy_damage_mult = clampf(mult, 0.0, 3.0)
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_enemies(get_tree(), config),
		"敌人攻击伤害倍率已设为 %.2fx" % config.enemy_damage_mult
	)


func set_enemy_speed_mult(mult: float) -> void:
	config.enemy_speed_mult = clampf(mult, 0.25, 2.0)
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_enemies(get_tree(), config),
		"敌人移速 / 攻速倍率已设为 %.2fx" % config.enemy_speed_mult
	)


func toggle_freeze_enemies() -> void:
	set_enemies_frozen(not config.enemies_frozen)


func set_enemies_frozen(frozen: bool) -> void:
	config.enemies_frozen = frozen
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_enemies(get_tree(), config),
		"已冻结敌人 AI（木桩测试模式）" if frozen else "已恢复敌人 AI 交战"
	)


func clear_enemies() -> int:
	config.active = true
	MetaProgression.set_showcase_sandbox(true)
	var killed := ShowcaseRuntime.clear_living_enemies(get_tree())
	_refresh_ui("已清空场上 %d 名存活敌人" % killed)
	return killed


func spawn_test_enemy() -> bool:
	config.active = true
	MetaProgression.set_showcase_sandbox(true)
	var ok := ShowcaseRuntime.spawn_test_enemy(get_tree(), config)
	_refresh_ui("已刷出 1 名测试敌" if ok else "当前场景不支持刷怪")
	return ok


func spawn_extra_wave() -> int:
	config.active = true
	MetaProgression.set_showcase_sandbox(true)
	var n := ShowcaseRuntime.spawn_extra_wave(get_tree(), config)
	_refresh_ui("已补刷 1 波（共 %d 名敌人）" % n if n > 0 else "当前场景不支持补刷波次")
	return n


func reset_current_room() -> void:
	var path := ShowcaseRuntime.current_stage_path(get_tree())
	if path.is_empty():
		path = config.stage_path
	var entry := ShowcaseConfig.stage_entry_for_path(path)
	teleport_to_stage(path, bool(entry.get("is_pride_boss", false)))


# ---------------------------------------------------------------------------
# Tab 4: Player Assists & Showcase Mode
# ---------------------------------------------------------------------------
func set_god_mode(enabled: bool) -> void:
	config.god_mode = enabled
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_player_assists(get_tree(), config),
		"无敌模式已%s" % ("开启" if enabled else "关闭")
	)


func set_lock_one_hp(enabled: bool) -> void:
	config.lock_one_hp = enabled
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_player_assists(get_tree(), config),
		"锁 1 血防暴毙已%s" % ("开启" if enabled else "关闭")
	)


func set_infinite_ammo_zero_heat(enabled: bool) -> void:
	config.infinite_ammo_zero_heat = enabled
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_player_assists(get_tree(), config),
		"无限弹药 & 零过热已%s" % ("开启" if enabled else "关闭")
	)


func set_zero_cooldowns(enabled: bool) -> void:
	config.zero_cooldowns = enabled
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_player_assists(get_tree(), config),
		"技能零冷却（无限冲刺 + 无限 C 脉冲）已%s" % ("开启" if enabled else "关闭")
	)


func set_hide_hud(enabled: bool) -> void:
	config.hide_hud = enabled
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_hud_visibility(get_tree(), config),
		"战斗 HUD 已%s" % ("隐藏（纯享录屏模式）" if enabled else "恢复显示")
	)


func set_player_damage_mult(mult: float) -> void:
	config.player_damage_mult = clampf(mult, 0.25, 10.0)
	_activate_and_apply(
		func(): ShowcaseRuntime.apply_enemies(get_tree(), config),
		"玩家伤害倍率已设为 %.2fx" % config.player_damage_mult
	)


func set_time_scale(scale: float) -> void:
	config.time_scale = clampf(scale, 0.2, 1.5)
	_activate_and_apply(
		func():
			if not _open and not get_tree().paused:
				ShowcaseRuntime.apply_time_scale(config),
		"全局时间流速已设为 %.2fx（关闭控制台后生效）" % config.time_scale
	)


func heal_player_full() -> bool:
	var ok := ShowcaseRuntime.heal_player_full(get_tree())
	_refresh_ui("已回满生命与护盾" if ok else "当前场景无存活玩家")
	return ok


func refill_ammo_and_charges() -> bool:
	var ok := ShowcaseRuntime.refill_ammo_and_charges(get_tree())
	_refresh_ui("已补满弹药、冲刺与心智脉冲充能" if ok else "当前场景无存活玩家")
	return ok


# ---------------------------------------------------------------------------
# Tab 5: Cross-Stage Teleport (Full Loadout & Tuning Preservation)
# ---------------------------------------------------------------------------
func teleport_to_stage(scene_path: String, is_pride_boss := false) -> void:
	if _teleporting:
		return
	if not ShowcaseConfig.is_known_stage_path(scene_path) or not ResourceLoader.exists(scene_path):
		_refresh_ui("目标关卡不在白名单或不存在：" + scene_path)
		return
	if is_roadshow_active():
		_unbind_roadshow_stage()
		if is_instance_valid(_roadshow_overlay):
			_roadshow_overlay.set_mode(RoadshowDemoOverlay.Mode.HIDDEN)
		_set_roadshow_state(RoadshowState.INACTIVE)
	config.active = true
	config.stage_path = scene_path
	MetaProgression.set_showcase_sandbox(true)
	_was_paused = false
	_teleporting = true
	_teleport_token += 1
	var token := _teleport_token
	if _open:
		close(true)
	_do_teleport.call_deferred(scene_path, is_pride_boss, 0, token)


func _do_teleport(scene_path: String, is_pride_boss: bool, roadshow_stage: int = 0, token: int = -1) -> void:
	var tree := get_tree()
	if tree == null or (token >= 0 and token != _teleport_token):
		_teleporting = false
		return
	HitStop.restore()
	RunState.clear_fixture()
	_reset_run_director_for_showcase()
	tree.paused = false
	var err := tree.change_scene_to_file(scene_path)
	if err != OK:
		_teleporting = false
		return
	# Wait for the new scene's _ready() and initial spawns to settle.
	await tree.process_frame
	await tree.process_frame
	if token >= 0 and token != _teleport_token:
		return
	_ensure_top_input_order()
	var cur := tree.current_scene
	if is_instance_valid(cur):
		_last_scene_id = cur.get_instance_id()
		if is_pride_boss and cur.has_method("start_showcase_duel"):
			cur.call("start_showcase_duel")
			await tree.process_frame
			if token >= 0 and token != _teleport_token:
				return
	_applying_config = true
	ShowcaseRuntime.apply_all(tree, config)
	if roadshow_stage > 0:
		ShowcaseRuntime.heal_player_full(tree)
		ShowcaseRuntime.refill_ammo_and_charges(tree)
	_applying_config = false
	_bind_live_player(ShowcaseRuntime.find_player(tree))
	if roadshow_stage > 0:
		var stage := ShowcaseRuntime.find_realm_stage(tree)
		if stage != null:
			stage.configure_roadshow_mode(roadshow_stage, ShowcaseConfig.ROADSHOW_STAGE1_PORTAL_LABEL)
			_bind_roadshow_stage(stage)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_teleporting = false
	_refresh_ui()
	config_changed.emit()


## Async helper for headless integration tests to await a teleport cleanly.
func teleport_to_stage_and_wait(scene_path: String, is_pride_boss := false) -> bool:
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return false
	teleport_to_stage(scene_path, is_pride_boss)
	return await _wait_for_teleport(scene_path)


# ---------------------------------------------------------------------------
# Tab 6: Presets Persistence & Clipboard JSON Import/Export
# ---------------------------------------------------------------------------
func save_named_preset(preset_name: String) -> Dictionary:
	var cur_path := ShowcaseRuntime.current_stage_path(get_tree())
	if not cur_path.is_empty() and ShowcaseConfig.is_known_stage_path(cur_path):
		config.stage_path = cur_path
	var res := preset_store.save_preset(preset_name, config)
	if bool(res.get("ok", false)):
		_refresh_ui("已保存方案「%s」至 %s" % [str(res.get("name", preset_name)), preset_store.store_path])
	else:
		_refresh_ui(str(res.get("error", "保存失败")))
	return res


func load_named_preset(preset_name: String, enter_stage := false) -> bool:
	var loaded := preset_store.get_preset(preset_name)
	if loaded == null:
		_refresh_ui("未找到方案：" + preset_name)
		return false
	config = loaded
	config.active = true
	MetaProgression.set_showcase_sandbox(true)
	if enter_stage and not config.stage_path.is_empty():
		var entry := ShowcaseConfig.stage_entry_for_path(config.stage_path)
		teleport_to_stage(config.stage_path, bool(entry.get("is_pride_boss", false)))
		return true
	if is_roadshow_active():
		exit_roadshow_mode(false)
	_applying_config = true
	ShowcaseRuntime.apply_all(get_tree(), config)
	_applying_config = false
	_bind_live_player(ShowcaseRuntime.find_player(get_tree()))
	_refresh_ui("已套用方案「%s」全部配装与调参" % preset_name)
	config_changed.emit()
	return true


func delete_named_preset(preset_name: String) -> bool:
	var ok := preset_store.delete_preset(preset_name)
	_refresh_ui("已删除方案「%s」" % preset_name if ok else "删除方案失败")
	return ok


func export_config_json() -> String:
	var cur_path := ShowcaseRuntime.current_stage_path(get_tree())
	if not cur_path.is_empty() and ShowcaseConfig.is_known_stage_path(cur_path):
		config.stage_path = cur_path
	return config.to_json()


func import_config_json(json_text: String, enter_stage := false) -> Dictionary:
	var res := ShowcaseConfig.from_json(json_text)
	if not bool(res.get("ok", false)):
		_refresh_ui(str(res.get("error", "导入失败")))
		return res
	config = res["config"] as ShowcaseConfig
	config.active = true
	MetaProgression.set_showcase_sandbox(true)
	if enter_stage and not config.stage_path.is_empty():
		var entry := ShowcaseConfig.stage_entry_for_path(config.stage_path)
		teleport_to_stage(config.stage_path, bool(entry.get("is_pride_boss", false)))
	else:
		if is_roadshow_active():
			exit_roadshow_mode(false)
		_applying_config = true
		ShowcaseRuntime.apply_all(get_tree(), config)
		_applying_config = false
		_bind_live_player(ShowcaseRuntime.find_player(get_tree()))
		_refresh_ui("已导入 JSON 方案并实时套用")
	config_changed.emit()
	return res


func copy_config_to_clipboard() -> String:
	var text := export_config_json()
	DisplayServer.clipboard_set(text)
	_refresh_ui("已复制完整方案 JSON 到剪贴板（共 %d 字符），可直接发给队友导入" % text.length())
	return text


func import_config_from_clipboard(enter_stage := false) -> Dictionary:
	var text := DisplayServer.clipboard_get()
	return import_config_json(text, enter_stage)


func reset_all_overrides() -> void:
	var tree := get_tree()
	var stage := ShowcaseRuntime.find_realm_stage(tree) if tree != null else null
	var was_fallen := stage != null and stage.fallen and is_roadshow_active()
	var need_unlock_boss_exit := stage != null and is_roadshow_active() and stage.boss_room and stage.boss_defeated and not stage.exit_ready and not stage.fallen
	var was_completed := roadshow_state == RoadshowState.COMPLETED
	_unbind_roadshow_stage()
	if is_instance_valid(_roadshow_overlay):
		_roadshow_overlay.set_mode(RoadshowDemoOverlay.Mode.HIDDEN)
	_set_roadshow_state(RoadshowState.INACTIVE)
	_unbind_live_player()
	config = ShowcaseConfig.new()
	config.active = false
	Engine.time_scale = 1.0
	MetaProgression.set_showcase_sandbox(false)
	if was_completed or need_unlock_boss_exit:
		_was_paused = false
		if tree != null and not _open:
			tree.paused = false
	if tree != null:
		if stage != null:
			stage.configure_roadshow_mode(0)
			if need_unlock_boss_exit:
				stage._unlock_gate()
		ShowcaseRuntime.apply_enemies(tree, config)
		ShowcaseRuntime.apply_player_assists(tree, config)
		ShowcaseRuntime.apply_hud_visibility(tree, config)
		var player := ShowcaseRuntime.find_player(tree)
		if player != null and player.boons != null:
			player.boons.bypass_dual_prereqs = false
	if was_fallen:
		exit_roadshow_to_title()
		return
	_refresh_ui("已重置所有路演覆写参数")
