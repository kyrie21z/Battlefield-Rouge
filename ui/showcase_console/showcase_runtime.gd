class_name ShowcaseRuntime
extends RefCounted
## Live scene-tree runtime applicator for ShowcaseConsole.
## Pushes ShowcaseConfig onto active Player, Weapon, BoonManager, Enemies, HUD,
## and Stage controllers without modifying formal MetaSaveSlots persistence.


static func find_player(tree: SceneTree) -> Player:
	if tree == null:
		return null
	var scene := tree.current_scene
	if is_instance_valid(scene):
		var direct := _find_by_type_player(scene)
		if direct != null:
			return direct
	return null


static func _find_by_type_player(node: Node) -> Player:
	if node is Player:
		return node as Player
	for child in node.get_children():
		var found := _find_by_type_player(child)
		if found != null:
			return found
	return null


static func find_realm_stage(tree: SceneTree) -> RealmStage:
	if tree == null or not is_instance_valid(tree.current_scene):
		return null
	if tree.current_scene is RealmStage:
		return tree.current_scene as RealmStage
	return _find_realm_stage_recursive(tree.current_scene)


static func _find_realm_stage_recursive(node: Node) -> RealmStage:
	if node is RealmStage:
		return node as RealmStage
	for child in node.get_children():
		var found := _find_realm_stage_recursive(child)
		if found != null:
			return found
	return null


static func find_zone_director(tree: SceneTree) -> ZoneDirector:
	if tree == null or not is_instance_valid(tree.current_scene):
		return null
	return _find_zone_director_recursive(tree.current_scene)


static func _find_zone_director_recursive(node: Node) -> ZoneDirector:
	if node is ZoneDirector:
		return node as ZoneDirector
	for child in node.get_children():
		var found := _find_zone_director_recursive(child)
		if found != null:
			return found
	return null


static func find_enemies(tree: SceneTree) -> Array[Enemy]:
	var out: Array[Enemy] = []
	if tree == null or not is_instance_valid(tree.current_scene):
		return out
	_collect_enemies(tree.current_scene, out)
	return out


static func _collect_enemies(node: Node, out: Array[Enemy]) -> void:
	if node is Enemy:
		out.append(node as Enemy)
	for child in node.get_children():
		_collect_enemies(child, out)


static func living_enemy_count(tree: SceneTree) -> int:
	var count := 0
	for enemy in find_enemies(tree):
		if is_instance_valid(enemy) and is_instance_valid(enemy.health) and not enemy.health.is_dead():
			count += 1
	return count


static func current_stage_path(tree: SceneTree) -> String:
	if tree == null or not is_instance_valid(tree.current_scene):
		return ""
	return tree.current_scene.scene_file_path


static func sync_from_live(tree: SceneTree, config: ShowcaseConfig) -> void:
	var path := current_stage_path(tree)
	if not path.is_empty() and ShowcaseConfig.is_known_stage_path(path):
		config.stage_path = path
	var player := find_player(tree)
	if player == null:
		config.sanitize()
		return
	config.weapon_id = ShowcaseConfig.normalize_weapon_id(player.equipped_weapon_id)
	config.weapon_level = player.equipped_weapon_level
	config.aspect_id = player.equipped_aspect_id
	config.aspect_rank = player.equipped_aspect_rank
	config.unrestricted_hammers = player.unrestricted_hammers
	var live_hammers: Array[String] = []
	for hid in player.get_active_hammers():
		live_hammers.append(str(hid))
	config.hammers = live_hammers
	if not RunDirector.run_keepsake_id.is_empty() and KeepsakeCatalog.is_valid(RunDirector.run_keepsake_id):
		config.keepsake_id = RunDirector.run_keepsake_id
	elif KeepsakeCatalog.is_valid(MetaProgression.equipped_keepsake):
		config.keepsake_id = MetaProgression.equipped_keepsake
	if player.boons != null:
		var live_boons: Array[Dictionary] = []
		for card in player.boons.all_equipped():
			if card is BoonData:
				var b := card as BoonData
				live_boons.append({
					"id": b.id,
					"level": clampi(player.boons.get_boon_level(b.id), 1, 5),
					"rarity": int(player.boons.boon_rarities.get(b.id, int(b.rarity))),
				})
		config.boons = live_boons
	config.sanitize()


static func apply_all(tree: SceneTree, config: ShowcaseConfig) -> void:
	if tree == null or config == null:
		return
	config.sanitize()
	if config.active:
		MetaProgression.set_showcase_sandbox(true)
	apply_loadout(tree, config)
	apply_boons(tree, config)
	apply_enemies(tree, config)
	apply_player_assists(tree, config)
	apply_hud_visibility(tree, config)
	if config.active and not tree.paused:
		apply_time_scale(config)


static func apply_loadout(tree: SceneTree, config: ShowcaseConfig) -> void:
	var player := find_player(tree)
	if player == null:
		return
	config.sanitize()
	player.unrestricted_hammers = config.unrestricted_hammers
	player.equip_weapon(config.weapon_id, config.weapon_level, config.aspect_id, config.aspect_rank)
	player.set_active_hammers(config.hammers, config.unrestricted_hammers)
	# Sync in-memory RunDirector fields only; never persist to formal MetaSaveSlots.
	RunDirector.run_weapon_id = config.weapon_id
	RunDirector.active_hammers.assign(player.get_active_hammers())
	RunDirector.run_keepsake_id = config.keepsake_id
	if player.boons != null:
		var bonuses := {}
		if config.keepsake_id == "flawless_pebble":
			var stacks := maxi(RunDirector.flawless_pebble_stacks, 0)
			if stacks > 0:
				bonuses = {
					"stacks": stacks,
					"flawless_damage_bonus": KeepsakeCatalog.flawless_damage_per_clear(config.keepsake_id, config.keepsake_rank) * float(stacks),
					"flawless_speed_bonus": KeepsakeCatalog.flawless_speed_per_clear(config.keepsake_id, config.keepsake_rank) * float(stacks),
				}
		player.boons.set_keepsake_bonuses(bonuses)
	var stage := find_realm_stage(tree)
	if stage != null:
		stage.active_keepsake_id = config.keepsake_id
		stage.keepsake_free_rift = KeepsakeCatalog.grants_free_rift_entry(config.keepsake_id)
		stage.keepsake_rift_rarity_bonus = KeepsakeCatalog.rift_rarity_bonus(config.keepsake_id, config.keepsake_rank)
		var sin_bonus: Dictionary = {}
		if KeepsakeCatalog.is_sin_guarantee_keepsake(config.keepsake_id):
			var g_sin := KeepsakeCatalog.guaranteed_sin(config.keepsake_id)
			if g_sin >= 0:
				sin_bonus[g_sin] = KeepsakeCatalog.rare_epic_bonus(config.keepsake_id, config.keepsake_rank)
		stage.keepsake_sin_rare_bonus = sin_bonus
		if stage.has_method("refresh_keepsake_runtime"):
			stage.call("refresh_keepsake_runtime")
	if is_instance_valid(player.weapon):
		player.weapon.infinite_ammo = config.infinite_ammo_zero_heat
		player.weapon.zero_overheat = config.infinite_ammo_zero_heat


static func apply_boons(tree: SceneTree, config: ShowcaseConfig) -> void:
	var player := find_player(tree)
	if player == null or player.boons == null:
		return
	config.sanitize()
	player.boons.bypass_dual_prereqs = config.active
	var cards: Array[BoonData] = []
	var levels: Dictionary = {}
	var rarities: Dictionary = {}
	for entry in config.boons:
		var bid := str(entry.get("id", ""))
		var card := ShowcaseConfig.boon_by_id(bid)
		if card == null:
			continue
		cards.append(card)
		levels[bid] = clampi(int(entry.get("level", 1)), 1, 5)
		rarities[bid] = ShowcaseConfig.clamped_rarity_for_card(card, int(entry.get("rarity", int(card.rarity))))
	player.boons.restore(cards, levels, rarities)
	if player.has_method("_sync_weapon_boon_accent"):
		player.call("_sync_weapon_boon_accent")
	# Keep RunDirector in-memory boon list aligned for HUD / BuildInspector.
	if RunDirector.active:
		RunDirector.boons.assign(player.boons.all_equipped())
		RunDirector.boon_levels = player.boons.boon_levels.duplicate()
		RunDirector.boon_rarities = player.boons.boon_rarities.duplicate()


static func apply_enemy_node(enemy: Enemy, config: ShowcaseConfig) -> void:
	if not is_instance_valid(enemy) or config == null:
		return
	enemy.apply_showcase_scaling(config.enemy_hp_mult, config.enemy_speed_mult)
	enemy.set_showcase_ai_frozen(config.enemies_frozen)
	if is_instance_valid(enemy.health):
		enemy.health.incoming_damage_multiplier = config.player_damage_mult


static func apply_enemies(tree: SceneTree, config: ShowcaseConfig) -> void:
	for enemy in find_enemies(tree):
		apply_enemy_node(enemy, config)
	var player := find_player(tree)
	if player != null and is_instance_valid(player.health):
		player.health.incoming_damage_multiplier = config.enemy_damage_mult


static func apply_player_assists(tree: SceneTree, config: ShowcaseConfig) -> void:
	var player := find_player(tree)
	if player == null:
		return
	if is_instance_valid(player.health):
		player.health.god_mode = config.god_mode
		player.health.min_health_floor = 1.0 if config.lock_one_hp else 0.0
		player.health.incoming_damage_multiplier = config.enemy_damage_mult
		if config.lock_one_hp and not player.health.is_dead() and player.health.health < 1.0:
			player.health.health = 1.0
	if is_instance_valid(player.weapon):
		player.weapon.infinite_ammo = config.infinite_ammo_zero_heat
		player.weapon.zero_overheat = config.infinite_ammo_zero_heat
		if config.infinite_ammo_zero_heat:
			player.weapon.overheat_heat = 0.0
			player.weapon.beam_overheat_pressure = 0.0
			player.weapon._overheat_left = 0.0
			if player.weapon.is_overheated():
				player.weapon._state = Weapon.ActionState.IDLE
			var cap := player.weapon.magazine_capacity()
			if cap > 0 and player.weapon.ammo < cap:
				player.weapon.ammo = cap
				player.weapon.ammo_changed.emit(player.weapon.ammo, player.weapon.reserve)
	if config.zero_cooldowns:
		apply_zero_cooldowns_tick(tree, config)


static func apply_zero_cooldowns_tick(tree: SceneTree, config: ShowcaseConfig) -> void:
	if not config.zero_cooldowns:
		return
	var player := find_player(tree)
	if player == null:
		return
	if is_instance_valid(player.dash):
		var max_c := player.dash.max_charges
		if player.dash._charges < max_c or player.dash._recharge_left > 0.0:
			player.dash._charges = max_c
			player.dash._recharge_left = 0.0
			player.dash.charge_changed.emit(max_c)
	if player.boons != null:
		player.boons.pulse_cooldown_remaining = 0.0
		player.boons.pulse_cooldown_duration = 0.0
	if is_instance_valid(player.weapon) and is_instance_valid(player.weapon.aspect_behaviors):
		var ab: Object = player.weapon.aspect_behaviors
		if "standalone_pulse_cooldown" in ab:
			ab.set("standalone_pulse_cooldown", 0.0)


static func apply_hud_visibility(tree: SceneTree, config: ShowcaseConfig) -> void:
	if tree == null or not is_instance_valid(tree.current_scene):
		return
	var stage := find_realm_stage(tree)
	if stage != null and is_instance_valid(stage.hud) and stage.hud.has_method("set_cinematic_hidden"):
		stage.hud.call("set_cinematic_hidden", config.hide_hud)
		return
	# Fallback for ClimaxCombatHUD / TutorialHUD / legacy HUD
	var scene := tree.current_scene
	for node in _collect_hud_layers(scene):
		if node is CanvasLayer:
			(node as CanvasLayer).visible = not config.hide_hud


static func _collect_hud_layers(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	if node is CanvasLayer:
		var scr: Script = node.get_script() as Script
		var path := scr.resource_path if scr != null else ""
		if path.ends_with("/climax_combat_hud.gd") \
				or path.ends_with("/tutorial_hud.gd") \
				or path.ends_with("/hud.gd"):
			out.append(node)
	for child in node.get_children():
		out.append_array(_collect_hud_layers(child))
	return out


static func apply_time_scale(config: ShowcaseConfig) -> void:
	Engine.time_scale = clampf(config.time_scale, 0.2, 1.5)


static func heal_player_full(tree: SceneTree) -> bool:
	var player := find_player(tree)
	if player == null or not is_instance_valid(player.health) or player.health.is_dead():
		return false
	player.health.health = player.health.max_health
	if player.health.max_shield > 0.0:
		player.health.shield_points = player.health.max_shield
		player.health.shield_changed.emit(player.health.shield_points)
	return true


static func refill_ammo_and_charges(tree: SceneTree) -> bool:
	var player := find_player(tree)
	if player == null:
		return false
	if is_instance_valid(player.weapon) and player.weapon.data != null:
		var w := player.weapon
		w.overheat_heat = 0.0
		w.beam_overheat_pressure = 0.0
		w._overheat_left = 0.0
		if w.is_overheated():
			w._state = Weapon.ActionState.IDLE
		w.ammo = w.magazine_capacity()
		w.reserve = w.data.reserve_ammo
		w.ammo_changed.emit(w.ammo, w.reserve)
	if is_instance_valid(player.dash):
		player.dash._charges = player.dash.max_charges
		player.dash._recharge_left = 0.0
		player.dash.charge_changed.emit(player.dash._charges)
	if player.boons != null:
		player.boons.pulse_cooldown_remaining = 0.0
		player.boons.pulse_cooldown_duration = 0.0
	if is_instance_valid(player.weapon) and is_instance_valid(player.weapon.aspect_behaviors):
		var ab: Object = player.weapon.aspect_behaviors
		if "standalone_pulse_cooldown" in ab:
			ab.set("standalone_pulse_cooldown", 0.0)
	return true


static func clear_living_enemies(tree: SceneTree) -> int:
	var player := find_player(tree)
	var killed := 0
	var enemies := find_enemies(tree)
	for enemy in enemies:
		if not is_instance_valid(enemy) or not is_instance_valid(enemy.health):
			continue
		if enemy.health.is_dead():
			continue
		if enemy.showcase_ai_frozen:
			enemy.set_showcase_ai_frozen(false)
		var lethal := enemy.health.max_health + enemy.health.max_shield + 10000.0
		enemy.health.apply_damage(lethal, Hitbox.BodyPart.BODY, player, {
			"true_damage": true,
			"bypass_god_mode": true,
			"bypass_min_health_floor": true,
			"bypass_incoming_multiplier": true,
		})
		if enemy.health.is_dead():
			killed += 1
	return killed


static func spawn_test_enemy(tree: SceneTree, config: ShowcaseConfig) -> bool:
	var stage := find_realm_stage(tree)
	if stage != null and stage.has_method("spawn_showcase_dummy"):
		var actor: Variant = stage.call("spawn_showcase_dummy")
		if actor is Enemy:
			apply_enemy_node(actor as Enemy, config)
			return true
		return false
	var zd := find_zone_director(tree)
	if zd != null and zd.has_method("_spawn_one"):
		zd.call("_spawn_one")
		apply_enemies(tree, config)
		return true
	return false


static func spawn_extra_wave(tree: SceneTree, config: ShowcaseConfig) -> int:
	var stage := find_realm_stage(tree)
	if stage != null and stage.has_method("spawn_showcase_wave"):
		var n := int(stage.call("spawn_showcase_wave"))
		apply_enemies(tree, config)
		return n
	var zd := find_zone_director(tree)
	if zd != null and zd.has_method("_spawn_wave"):
		var before := living_enemy_count(tree)
		zd.call("_spawn_wave")
		apply_enemies(tree, config)
		return maxi(living_enemy_count(tree) - before, 0)
	return 0
