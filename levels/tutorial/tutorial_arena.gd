class_name TutorialArena
extends Node3D
## Dedicated 5-step 3D interactive Tutorial Arena (`levels/tutorial/`).
## Isolates onboarding hands-on practice from production combat rooms, carries
## the weapon picked up in StasisHub, enforces non-lethal protection, verifies
## real Shift dash i-frames against telegraphed enemy attacks, and guarantees
## zero MetaProgression save pollution.

signal exit_requested(skipped: bool)
signal title_requested

const ENEMY_SCENE := preload("res://actors/enemy/sloth/sloth_enemy.tscn")

const STEP2_ENEMY_POS := Vector3(0.0, 0.0, -5.5)
const STEP3_ENEMY_POS := Vector3(0.0, 0.0, -7.5)
const STEP4_ENEMY_POS := Vector3(0.0, 0.0, -1.6)
const STEP3_TELEGRAPH_TIME := 1.15
const STEP3_COOLDOWN_TIME := 1.45
const STEP3_WAVE_SPEED := 10.6
const STEP3_WAVE_MAX_RADIUS := 20.0
const STEP3_WAVE_DAMAGE := 18.0
const PEDESTAL_INTERACT_RANGE := 3.6
const EXIT_PORTAL_HALF_WIDTH := 2.45

## Set by RunDirector before add_child() to mirror the weapon picked up in StasisHub.
var equipped_weapon_id := ""
## True when entered via the opening -> StasisHub -> Tutorial flow.
var completes_opening := false

var state := TutorialState.new()
var hud: TutorialHUD
var arch_refs: Dictionary = {}
var step_enemy: Enemy

@onready var player: Player = $Player

var _elapsed := 0.0
var _exiting := false
var _spawn_pos := Vector3(0.0, 0.08, 10.8)
var _heal_restore_left := 0.0
var _step4_respawn_left := 0.0
var _step4_skills_granted := false
var _active_pedestal: Dictionary = {}

# Step 3 telegraphed attack & expanding crystal shockwave state
var _s3_phase := 0 # 0=idle/cooldown, 1=telegraph, 2=wave_active
var _s3_timer := 0.0
var _s3_wave_id := 0
var _s3_wave_resolved := false
var _s3_wave_radius := 0.0
var _s3_wave_origin := Vector3.ZERO
var _s3_telegraph_node: Node3D
var _s3_telegraph_orb: MeshInstance3D
var _s3_telegraph_ring: MeshInstance3D
var _s3_telegraph_light: OmniLight3D
var _s3_wave_node: Node3D
var _s3_wave_ring: MeshInstance3D
var _s3_wave_light: OmniLight3D
var _s3_projectiles: Array[Node] = []

var _sfx_chime: AudioStreamPlayer
var _sfx_alert: AudioStreamPlayer


func _ready() -> void:
	CrystalBurst.prepare(self)
	seed(20261226)
	arch_refs = TutorialArenaArchitecture.build(self)
	_build_audio()
	_build_step3_vfx_rig()

	_setup_player()
	_setup_hud()

	state.step_changed.connect(_on_step_changed)
	state.state_updated.connect(_on_state_updated)
	state.feedback_emitted.connect(_on_feedback_emitted)
	state.exit_unlocked.connect(_on_exit_unlocked)

	_apply_step_scene(state.current_step)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_audio() -> void:
	_sfx_chime = AudioStreamPlayer.new()
	_sfx_chime.name = "TutorialChime"
	_sfx_chime.stream = ProceduralAudio.generate("clock_perfect")
	_sfx_chime.volume_db = -9.0
	_sfx_chime.pitch_scale = 1.12
	add_child(_sfx_chime)

	_sfx_alert = AudioStreamPlayer.new()
	_sfx_alert.name = "TutorialAlert"
	_sfx_alert.stream = ProceduralAudio.generate("hit_block")
	_sfx_alert.volume_db = -10.0
	_sfx_alert.pitch_scale = 0.88
	add_child(_sfx_alert)


func _setup_player() -> void:
	player.position = _spawn_pos
	player.reset_physics_interpolation()
	player.set_weapon_held(true)

	# Equip the exact weapon picked up in StasisHub without mutating MetaProgression.
	var target_weapon := equipped_weapon_id if WeaponCatalog.is_valid(equipped_weapon_id) else MetaProgression.equipped_weapon
	if not WeaponCatalog.is_valid(target_weapon):
		target_weapon = WeaponCatalog.DEFAULT_WEAPON_ID
	var eq_aspect := MetaProgression.get_equipped_aspect(target_weapon)
	player.equip_weapon(target_weapon, MetaProgression.get_weapon_level(target_weapon), eq_aspect, MetaProgression.get_aspect_rank(eq_aspect))

	# Enforce strict non-lethal tutorial protection (isolated from MetaProgression).
	player.health.lethal_guard = _tutorial_lethal_guard
	player.health.damaged.connect(_on_player_damaged)
	player.health.blocked.connect(_on_player_blocked)
	if is_instance_valid(player.weapon):
		player.weapon.fired.connect(_on_weapon_fired)
		player.weapon.reload_started.connect(_on_weapon_reloaded.unbind(1))
		player.weapon.ammo_refilled.connect(_on_weapon_reloaded)
		if player.weapon.has_signal("fan_hammer_started"):
			player.weapon.fan_hammer_started.connect(_on_weapon_secondary)
	if is_instance_valid(player.boons):
		player.boons.pulse_casted.connect(_on_pulse_casted)
	if is_instance_valid(player.shield):
		player.shield.activated.connect(_on_shield_activated)
	if is_instance_valid(player.fragments):
		player.fragments.activated.connect(_on_resonance_activated)

	if is_instance_valid(player.view_camera):
		player.view_camera.make_current()


func _setup_hud() -> void:
	hud = TutorialHUD.new()
	hud.name = "TutorialHUD"
	add_child(hud)
	hud.setup(player, state)
	hud.skip_requested.connect(func() -> void: skip_tutorial())
	hud.tab_inspected.connect(func() -> void: state.record_tab_inspected())
	hud.return_to_title_requested.connect(func() -> void: title_requested.emit())


func _tutorial_lethal_guard(_ctx: Dictionary) -> float:
	if is_instance_valid(player) and player.health != null:
		return player.health.max_health
	return 100.0


func _on_player_damaged(_amount: float, _part: Hitbox.BodyPart, _source: Node) -> void:
	if not is_instance_valid(player) or player.health == null:
		return
	# Never let player stay dangerously low HP in the training arena.
	if player.health.health <= player.health.max_health * 0.55:
		_heal_restore_left = 0.75
	if state.current_step == TutorialState.Step.STEP_3_DODGE_IFRAME and not _s3_wave_resolved:
		_s3_wave_resolved = true
		state.record_dodge_hit_taken()
		if is_instance_valid(_sfx_alert) and is_inside_tree():
			_sfx_alert.play()


func _on_player_blocked(_amount: float, _source: Node) -> void:
	if state.current_step != TutorialState.Step.STEP_3_DODGE_IFRAME:
		return
	if not is_instance_valid(player) or player.health == null:
		return
	if not player.health.dash_invulnerable:
		return
	if _s3_wave_resolved:
		return
	_s3_wave_resolved = true
	if state.record_dodge_iframe():
		if is_instance_valid(_sfx_chime) and is_inside_tree():
			_sfx_chime.play()
		CrystalBurst.spawn(self, player.global_position + Vector3.UP * 1.0, 3, &"hit", Vector3.UP)


func _on_weapon_fired() -> void:
	state.record_shot()


func _on_weapon_reloaded() -> void:
	state.record_reloaded()


func _on_weapon_secondary() -> void:
	state.record_aimed()


func _on_pulse_casted(_boon: Variant, _ctx: Dictionary) -> void:
	state.record_pulse_cast()


func _on_shield_activated() -> void:
	state.record_shield_cast()


func _on_resonance_activated(_shard: int) -> void:
	state.record_resonance_cast()
	# Shorten tutorial resonance cooldown locally so the player never waits 15s.
	if is_instance_valid(player) and player.fragments != null:
		player.fragments.resonance_cooldown = minf(player.fragments.resonance_cooldown, 2.5)


func _on_step_changed(new_step: int, _prev_step: int) -> void:
	if is_instance_valid(_sfx_chime) and is_inside_tree():
		_sfx_chime.play()
	_restore_player_full_hp()
	_apply_step_scene(new_step)
	if is_instance_valid(hud):
		hud.sync_state(state, true)


func _on_state_updated() -> void:
	if is_instance_valid(hud):
		hud.sync_state(state)


func _on_feedback_emitted(text: String, tone: int) -> void:
	if is_instance_valid(hud):
		hud.show_feedback(text, tone)


func _on_exit_unlocked() -> void:
	var portal := arch_refs.get("exit_portal") as ObsidianAstrolabePortal
	if is_instance_valid(portal):
		portal.set_state(ObsidianAstrolabePortal.PortalState.UNLOCKED, false)
	var exit_light := arch_refs.get("exit_light") as OmniLight3D
	if is_instance_valid(exit_light):
		exit_light.light_energy = 2.4
	if is_instance_valid(_sfx_chime) and is_inside_tree():
		_sfx_chime.play()


func _restore_player_full_hp() -> void:
	if is_instance_valid(player) and player.health != null:
		player.health.health = player.health.max_health
	_heal_restore_left = 0.0


func _clear_step_enemy() -> void:
	for proj in _s3_projectiles:
		if is_instance_valid(proj):
			proj.queue_free()
	_s3_projectiles.clear()
	if is_instance_valid(step_enemy):
		step_enemy.queue_free()
	step_enemy = null
	_hide_step3_vfx()
	_s3_phase = 0
	_s3_timer = 0.0
	_s3_wave_resolved = false
	_step4_respawn_left = 0.0
	if is_instance_valid(hud):
		hud.set_telegraph_alert(false)


func _apply_step_scene(step: int) -> void:
	_clear_step_enemy()

	# Step 1 beacon stays bright only during Step 1.
	var beacon := arch_refs.get("step1_beacon") as Node3D
	if is_instance_valid(beacon):
		beacon.visible = (step == TutorialState.Step.STEP_1_MOVE_JUMP)

	# Concept gallery is visible throughout for architectural balance, but
	# brightens interactively in Step 5.
	var pedestals: Array = arch_refs.get("pedestals", [])
	for ped: Dictionary in pedestals:
		var light := ped.get("light") as OmniLight3D
		if is_instance_valid(light):
			light.light_energy = 2.1 if step == TutorialState.Step.STEP_5_CONCEPTS_EXIT else 0.75

	match step:
		TutorialState.Step.STEP_1_MOVE_JUMP:
			pass
		TutorialState.Step.STEP_2_SHOOT_RELOAD:
			_spawn_tutorial_enemy(STEP2_ENEMY_POS, 310.0, true, false)
		TutorialState.Step.STEP_3_DODGE_IFRAME:
			_spawn_tutorial_enemy(STEP3_ENEMY_POS, 500.0, false, true)
			_s3_phase = 0
			_s3_timer = 0.55
		TutorialState.Step.STEP_4_MELEE_SKILLS:
			_grant_local_step4_skills()
			var target_pos := STEP4_ENEMY_POS
			if is_instance_valid(player):
				var ahead := player.global_position + Vector3(0.0, 0.0, -4.4)
				ahead.x = clampf(ahead.x, -5.5, 5.5)
				ahead.z = clampf(ahead.z, -7.2, 2.2)
				ahead.y = 0.0
				target_pos = ahead
			_spawn_tutorial_enemy(target_pos, 100.0, false, false)
		TutorialState.Step.STEP_5_CONCEPTS_EXIT:
			_grant_local_step4_skills()
			if state.is_exit_unlocked():
				_on_exit_unlocked()


func _grant_local_step4_skills() -> void:
	if _step4_skills_granted or not is_instance_valid(player):
		return
	_step4_skills_granted = true
	# Tutorial-local unlocks ONLY — never touches MetaProgression or RunDirector.
	player.stats.set_modifier(&"tutorial_skill_unlock", {
		Stats.SKILL_UNLOCKED: {"add": 1.0},
		Stats.SHIELD_COOLDOWN: {"mul": 0.45},
	})
	if player.fragments != null and not player.fragments.shards.has(PsycheFragments.SLOTH):
		player.fragments.acquire(PsycheFragments.SLOTH)


func _spawn_tutorial_enemy(pos: Vector3, hp_value: float, flat_headshot: bool, invuln_ward: bool) -> void:
	var enemy := ENEMY_SCENE.instantiate() as Enemy
	enemy.name = "TutorialTarget"
	enemy.position = pos
	add_child(enemy)
	step_enemy = enemy
	# Keep target null so Enemy does not run away or rely on navmesh baking;
	# we rotate it smoothly to face the player and drive crisp tutorial attacks.
	enemy.target = null
	if "evade_chance" in enemy:
		enemy.set("evade_chance", 0.0)
	if enemy.health != null:
		enemy.health.max_health = hp_value
		enemy.health.health = hp_value
		if flat_headshot:
			enemy.health.headshot_multiplier = 1.0
		if invuln_ward:
			enemy.health.before_damage.connect(_on_step3_enemy_before_damage)
		elif state.current_step == TutorialState.Step.STEP_4_MELEE_SKILLS:
			enemy.health.before_damage.connect(_on_step4_enemy_before_damage)
		enemy.health.died.connect(_on_step_enemy_died.bind(enemy))


func _on_step3_enemy_before_damage(ctx: Dictionary) -> void:
	ctx["cancelled"] = true
	if is_instance_valid(hud):
		hud.show_feedback("本环节专注练习闪避：等待红光预警来袭时按 [%s] 无敌穿过！" % KeyHint.of(&"dash"), TutorialState.Tone.INFO, 2.0)


func _on_step4_enemy_before_damage(ctx: Dictionary) -> void:
	var kind := StringName(ctx.get("kind", &""))
	if kind == &"blade":
		return
	# Prevent pistol shots from accidentally killing the Step 4 melee target
	# before the player practices [V / 侧键] melee slash.
	if is_instance_valid(step_enemy) and step_enemy.health != null:
		var incoming := float(ctx.get("damage", 0.0))
		if incoming >= step_enemy.health.health - 10.0:
			ctx["damage"] = maxf(0.0, step_enemy.health.health - 20.0)
			if is_instance_valid(hud):
				hud.show_feedback("靠近目标按 [%s] 近战挥刀将其击破！" % KeyHint.all_of(&"melee", 2, " / "), TutorialState.Tone.INFO, 2.0)


func _on_step_enemy_died(_source: Node, enemy: Enemy) -> void:
	if enemy != step_enemy:
		return
	if state.current_step == TutorialState.Step.STEP_2_SHOOT_RELOAD:
		state.record_step2_enemy_killed()
	elif state.current_step == TutorialState.Step.STEP_4_MELEE_SKILLS:
		var last_kind := StringName(enemy.health.last_damage_context.get("kind", &"")) if enemy.health != null else &""
		if last_kind == &"blade":
			state.record_melee_killed()
			# Keep a live practice target available if C/G/Q skills still remain in Step 4.
			if state.current_step == TutorialState.Step.STEP_4_MELEE_SKILLS:
				_step4_respawn_left = 0.65
		else:
			if is_instance_valid(hud):
				hud.show_feedback("请用 [%s] 近战挥刀击破目标！正在刷新近身靶标…" % KeyHint.all_of(&"melee", 2, " / "), TutorialState.Tone.ALERT)
			_step4_respawn_left = 0.65


func _build_step3_vfx_rig() -> void:
	var telegraph_mat := StandardMaterial3D.new()
	telegraph_mat.albedo_color = Color("f06a44")
	telegraph_mat.metallic = 0.2
	telegraph_mat.roughness = 0.25
	telegraph_mat.emission_enabled = true
	telegraph_mat.emission = Color("ff7848")
	telegraph_mat.emission_energy_multiplier = 3.2

	_s3_telegraph_node = Node3D.new()
	_s3_telegraph_node.name = "Step3TelegraphRig"
	_s3_telegraph_node.visible = false
	add_child(_s3_telegraph_node)

	_s3_telegraph_orb = MeshInstance3D.new()
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.34
	orb_mesh.height = 0.68
	orb_mesh.radial_segments = 12
	orb_mesh.rings = 6
	_s3_telegraph_orb.mesh = orb_mesh
	_s3_telegraph_orb.position = Vector3(0.0, 1.45, 0.72)
	_s3_telegraph_orb.material_override = telegraph_mat
	_s3_telegraph_node.add_child(_s3_telegraph_orb)

	_s3_telegraph_ring = MeshInstance3D.new()
	var t_ring := TorusMesh.new()
	t_ring.inner_radius = 1.12
	t_ring.outer_radius = 1.32
	t_ring.rings = 28
	t_ring.ring_segments = 6
	_s3_telegraph_ring.mesh = t_ring
	_s3_telegraph_ring.position = Vector3(0.0, 0.14, 0.0)
	_s3_telegraph_ring.material_override = telegraph_mat
	_s3_telegraph_node.add_child(_s3_telegraph_ring)

	_s3_telegraph_light = OmniLight3D.new()
	_s3_telegraph_light.position = Vector3(0.0, 1.5, 0.6)
	_s3_telegraph_light.light_color = Color("ff8052")
	_s3_telegraph_light.light_energy = 3.4
	_s3_telegraph_light.omni_range = 9.0
	_s3_telegraph_node.add_child(_s3_telegraph_light)

	var wave_mat := StandardMaterial3D.new()
	wave_mat.albedo_color = Color("ff5c42")
	wave_mat.metallic = 0.18
	wave_mat.roughness = 0.22
	wave_mat.emission_enabled = true
	wave_mat.emission = Color("ff6c48")
	wave_mat.emission_energy_multiplier = 3.6

	_s3_wave_node = Node3D.new()
	_s3_wave_node.name = "Step3ShockwaveRig"
	_s3_wave_node.visible = false
	add_child(_s3_wave_node)

	_s3_wave_ring = MeshInstance3D.new()
	var w_ring := TorusMesh.new()
	w_ring.inner_radius = 0.86
	w_ring.outer_radius = 1.06
	w_ring.rings = 36
	w_ring.ring_segments = 8
	_s3_wave_ring.mesh = w_ring
	_s3_wave_ring.position = Vector3(0.0, 0.78, 0.0)
	_s3_wave_ring.material_override = wave_mat
	_s3_wave_node.add_child(_s3_wave_ring)

	_s3_wave_light = OmniLight3D.new()
	_s3_wave_light.position = Vector3(0.0, 1.1, 0.0)
	_s3_wave_light.light_color = Color("ff6c48")
	_s3_wave_light.light_energy = 2.8
	_s3_wave_light.omni_range = 14.0
	_s3_wave_node.add_child(_s3_wave_light)


func _hide_step3_vfx() -> void:
	if is_instance_valid(_s3_telegraph_node):
		_s3_telegraph_node.visible = false
	if is_instance_valid(_s3_wave_node):
		_s3_wave_node.visible = false


func _physics_process(delta: float) -> void:
	if _exiting or get_tree().paused:
		return
	_elapsed += delta
	_update_visual_animations(delta)
	_update_no_death_recovery(delta)
	_face_step_enemy(delta)

	if _step4_respawn_left > 0.0:
		_step4_respawn_left -= delta
		if _step4_respawn_left <= 0.0 and state.current_step == TutorialState.Step.STEP_4_MELEE_SKILLS:
			_spawn_tutorial_enemy(STEP4_ENEMY_POS, 100.0, false, false)

	match state.current_step:
		TutorialState.Step.STEP_1_MOVE_JUMP:
			_tick_step1()
		TutorialState.Step.STEP_2_SHOOT_RELOAD:
			_tick_step2()
		TutorialState.Step.STEP_3_DODGE_IFRAME:
			_tick_step3(delta)
		TutorialState.Step.STEP_4_MELEE_SKILLS:
			_tick_step4()
		TutorialState.Step.STEP_5_CONCEPTS_EXIT:
			_tick_step5()

	if is_instance_valid(hud):
		hud.update_runtime(delta, state)


func _update_visual_animations(delta: float) -> void:
	var beacon_crystal := arch_refs.get("step1_crystal") as MeshInstance3D
	if is_instance_valid(beacon_crystal):
		beacon_crystal.rotation.y += delta * 1.1
		beacon_crystal.position.y = 1.15 + sin(_elapsed * 2.4) * 0.1

	var pedestals: Array = arch_refs.get("pedestals", [])
	for idx in pedestals.size():
		var ped: Dictionary = pedestals[idx]
		var relic := ped.get("relic") as Node3D
		if is_instance_valid(relic):
			relic.rotation.y += delta * 0.85
			relic.position.y = 1.88 + sin(_elapsed * 2.1 + float(idx) * 1.2) * 0.07


func _update_no_death_recovery(delta: float) -> void:
	if _heal_restore_left > 0.0:
		_heal_restore_left -= delta
		if _heal_restore_left <= 0.0:
			_restore_player_full_hp()
	# Safety floor: player HP can never reach 0 inside the tutorial arena.
	if is_instance_valid(player) and player.health != null and player.health.health <= 1.0:
		_restore_player_full_hp()


func _face_step_enemy(delta: float) -> void:
	if not is_instance_valid(step_enemy) or not is_instance_valid(player):
		return
	if step_enemy.health != null and step_enemy.health.is_dead():
		return
	var to_player := player.global_position - step_enemy.global_position
	to_player.y = 0.0
	if to_player.length_squared() > 0.01:
		var target_yaw := atan2(-to_player.x, -to_player.z)
		step_enemy.rotation.y = lerp_angle(step_enemy.rotation.y, target_yaw, clampf(delta * 8.0, 0.0, 1.0))


func _tick_step1() -> void:
	if not is_instance_valid(player):
		return
	if player.global_position.distance_to(_spawn_pos) >= 1.25:
		state.record_moved()
	if not player.is_on_floor() and player.velocity.y > 0.4:
		state.record_jumped()
	elif player.global_position.y >= TutorialArenaArchitecture.JUMP_STEP_POS.y + 0.25:
		state.record_jumped()
	var flat_dist := Vector2(
		player.global_position.x - TutorialArenaArchitecture.STEP1_BEACON_POS.x,
		player.global_position.z - TutorialArenaArchitecture.STEP1_BEACON_POS.z
	).length()
	if flat_dist <= 2.35:
		state.record_beacon_reached()


func _tick_step2() -> void:
	if not is_instance_valid(player):
		return
	var weapon_ref := player.weapon
	if player.is_aiming() or Input.is_action_pressed("aim"):
		state.record_aimed()
	elif is_instance_valid(weapon_ref) and (weapon_ref.is_fan_hammering() or weapon_ref.is_secondary_spinning()):
		state.record_aimed()
	if is_instance_valid(weapon_ref) and weapon_ref.is_beam_active():
		state.record_shot()


func _tick_step4() -> void:
	if not is_instance_valid(player):
		return
	var weapon_ref := player.weapon
	if is_instance_valid(weapon_ref) and is_instance_valid(weapon_ref.aspect_behaviors):
		if weapon_ref.aspect_behaviors.standalone_pulse_cooldown > 0.0:
			state.record_pulse_cast()


func _tick_step3(delta: float) -> void:
	if not is_instance_valid(step_enemy) or not is_instance_valid(player):
		return
	match _s3_phase:
		0:
			_s3_timer -= delta
			if _s3_timer <= 0.0:
				trigger_step3_telegraph()
		1:
			_s3_timer += delta
			var frac := clampf(_s3_timer / STEP3_TELEGRAPH_TIME, 0.0, 1.0)
			if is_instance_valid(_s3_telegraph_node):
				_s3_telegraph_node.global_position = step_enemy.global_position
				_s3_telegraph_node.rotation.y = step_enemy.rotation.y
				_s3_telegraph_node.visible = true
			if is_instance_valid(_s3_telegraph_orb):
				var s := lerpf(0.65, 1.55, frac)
				_s3_telegraph_orb.scale = Vector3.ONE * s
			if is_instance_valid(_s3_telegraph_ring):
				var rs := lerpf(0.75, 1.85, frac)
				_s3_telegraph_ring.scale = Vector3(rs, 1.0, rs)
			if _s3_timer >= STEP3_TELEGRAPH_TIME:
				release_step3_attack()
		2:
			_s3_wave_radius += STEP3_WAVE_SPEED * delta
			if is_instance_valid(_s3_wave_node):
				_s3_wave_node.global_position = _s3_wave_origin
				_s3_wave_node.visible = true
			if is_instance_valid(_s3_wave_ring):
				_s3_wave_ring.scale = Vector3(_s3_wave_radius, 1.0, _s3_wave_radius)
			var flat_dist := Vector2(
				player.global_position.x - _s3_wave_origin.x,
				player.global_position.z - _s3_wave_origin.z
			).length()
			if not _s3_wave_resolved and _s3_wave_radius >= flat_dist - 0.55 and _s3_wave_radius <= flat_dist + 1.25:
				simulate_dodge_wave_contact()
			if _s3_wave_radius >= STEP3_WAVE_MAX_RADIUS:
				_s3_phase = 0
				_s3_timer = STEP3_COOLDOWN_TIME
				if is_instance_valid(_s3_wave_node):
					_s3_wave_node.visible = false
				if is_instance_valid(hud):
					hud.set_telegraph_alert(false)


## Starts the unmistakable Step 3 telegraph buildup (callable by tests & proof capture).
func trigger_step3_telegraph() -> void:
	if not is_instance_valid(step_enemy):
		return
	_s3_phase = 1
	_s3_timer = 0.0
	_s3_wave_id += 1
	_s3_wave_resolved = false
	if is_instance_valid(_s3_telegraph_node):
		_s3_telegraph_node.global_position = step_enemy.global_position
		_s3_telegraph_node.rotation.y = step_enemy.rotation.y
		_s3_telegraph_node.visible = true
	if is_instance_valid(hud):
		hud.set_telegraph_alert(true, "敌方攻击蓄力中！红光波逼近时按 [%s] 无敌闪避穿过！" % KeyHint.of(&"dash"))
	if is_instance_valid(_sfx_alert) and is_inside_tree():
		_sfx_alert.play()


## Releases the expanding Step 3 crystal shockwave ring + slow glowing projectile.
func release_step3_attack() -> void:
	if not is_instance_valid(step_enemy) or not is_instance_valid(player):
		return
	_s3_phase = 2
	_s3_wave_origin = step_enemy.global_position
	_s3_wave_radius = 1.0
	if is_instance_valid(_s3_telegraph_node):
		_s3_telegraph_node.visible = false
	if is_instance_valid(_s3_wave_node):
		_s3_wave_node.global_position = _s3_wave_origin
		_s3_wave_node.visible = true
		_s3_wave_ring.scale = Vector3(_s3_wave_radius, 1.0, _s3_wave_radius)
	if is_instance_valid(hud):
		hud.set_telegraph_alert(true, "红光波来袭！立刻按 [%s] 冲刺穿过（有无敌帧）！" % KeyHint.of(&"dash"))

	# Also fire a real slow glowing enemy projectile toward the player for authentic feel.
	var origin := step_enemy.global_position + Vector3.UP * 1.45
	var dir := (player.eye_position() - origin).normalized()
	var excludes: Array[RID] = []
	for child in step_enemy.find_children("*", "Hitbox", true, false):
		if child is Hitbox:
			excludes.append((child as Hitbox).get_rid())
	var proj := Projectile.spawn(self, origin + dir * 0.7, dir, step_enemy, STEP3_WAVE_DAMAGE, STEP3_WAVE_SPEED, excludes, Color("ff6c48"))
	if is_instance_valid(proj):
		_s3_projectiles.append(proj)


## Executes the real Health.apply_damage check when the Step 3 wave crosses the player.
## If player.health.dash_invulnerable is true, Health emits `blocked` and deals 0 damage.
func simulate_dodge_wave_contact() -> float:
	if not is_instance_valid(player) or player.health == null:
		return 0.0
	return player.health.apply_damage(
		STEP3_WAVE_DAMAGE,
		Hitbox.BodyPart.BODY,
		step_enemy,
		{"tag": &"tutorial_dodge_wave"}
	)


func _tick_step5() -> void:
	if not is_instance_valid(player):
		return
	_active_pedestal = _find_nearest_pedestal()
	var exit_z := float(arch_refs.get("exit_arch_z", TutorialArenaArchitecture.EXIT_ARCH_Z))

	# Auto-enter campaign when walking into the unlocked Exit Arch threshold.
	if state.is_exit_unlocked():
		if player.global_position.z <= exit_z + 1.45 and absf(player.global_position.x) <= EXIT_PORTAL_HALF_WIDTH:
			complete_and_exit()
			return

	if is_instance_valid(hud):
		if not _active_pedestal.is_empty():
			var interact_key := KeyHint.of(&"interact")
			hud.set_context_prompt(
				true,
				str(_active_pedestal["title"]),
				str(_active_pedestal["subtitle"]),
				"[ %s ] 体验演示" % interact_key,
				_active_pedestal["accent"]
			)
		elif state.is_exit_unlocked() and player.global_position.z <= exit_z + 6.5:
			hud.set_context_prompt(
				true,
				"启程 · 进入正篇第 1 关",
				"教学已完成，走入发光晶体拱门或按交互键正式出发",
				"[ %s ] 进入正篇" % KeyHint.of(&"interact"),
				Color("ebd083")
			)
		else:
			hud.set_context_prompt(false)


func _find_nearest_pedestal() -> Dictionary:
	if not is_instance_valid(player):
		return {}
	var best: Dictionary = {}
	var best_dist := PEDESTAL_INTERACT_RANGE
	var pedestals: Array = arch_refs.get("pedestals", [])
	for ped: Dictionary in pedestals:
		var pos: Vector3 = ped["position"]
		var d := Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length()
		if d < best_dist:
			best_dist = d
			best = ped
	return best


func interact_concept(concept_id := "") -> bool:
	if state.current_step != TutorialState.Step.STEP_5_CONCEPTS_EXIT:
		return false
	var target: Dictionary = {}
	if concept_id.is_empty():
		target = _find_nearest_pedestal()
	else:
		var pedestals: Array = arch_refs.get("pedestals", [])
		for ped: Dictionary in pedestals:
			if str(ped["id"]) == concept_id:
				target = ped
				break
	if target.is_empty():
		return false
	var id := str(target["id"])
	var accent: Color = target["accent"]
	var pos: Vector3 = target["position"]
	target["interacted"] = true
	if id == "vitality" and is_instance_valid(player) and player.stats != null:
		# Local tutorial preview only; never writes to MetaProgression.
		player.stats.set_modifier(&"tutorial_vitality_demo", {Stats.MAX_HEALTH: {"add": 25.0}})
		_restore_player_full_hp()
	var burst_sin := 0
	match id:
		"rift":
			burst_sin = 1
		"resonance":
			burst_sin = 2
		"vitality":
			burst_sin = 3
		_:
			burst_sin = 0
	CrystalBurst.spawn(self, pos + Vector3.UP * 1.9, burst_sin, &"hit", Vector3.UP)
	if is_instance_valid(_sfx_chime) and is_inside_tree():
		_sfx_chime.play()
	state.record_concept_interacted(id)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if _exiting or get_tree().paused:
		return
	if event.is_action_pressed("aim") and state.current_step == TutorialState.Step.STEP_2_SHOOT_RELOAD:
		state.record_aimed()
	if event.is_action_pressed("psyche_resonance") and not event.is_echo() and state.current_step == TutorialState.Step.STEP_4_MELEE_SKILLS and not state.is_goal_done("resonance_cast"):
		if is_instance_valid(player) and player.fragments != null:
			if not player.fragments.try_slumber_resonance():
				# Fallback if pressed during respawn gap or behind cover so Step 4 never softlocks.
				if is_instance_valid(player.boons):
					player.boons.feedback(player.global_position + Vector3.UP * 0.2, Color("e3a23a"), 2.0)
				state.record_resonance_cast()
	if event.is_action_pressed("interact") and state.current_step == TutorialState.Step.STEP_5_CONCEPTS_EXIT:
		if interact_concept():
			get_viewport().set_input_as_handled()
			return
		var exit_z := float(arch_refs.get("exit_arch_z", TutorialArenaArchitecture.EXIT_ARCH_Z))
		if state.is_exit_unlocked() and is_instance_valid(player) and player.global_position.z <= exit_z + 6.5:
			get_viewport().set_input_as_handled()
			complete_and_exit()


func complete_and_exit() -> void:
	if _exiting or not state.complete_exit():
		return
	_exiting = true
	exit_requested.emit(false)


func skip_tutorial() -> void:
	if _exiting:
		return
	_exiting = true
	exit_requested.emit(true)


func allow_exit_retry() -> void:
	_exiting = false


func jump_to_step(step: int) -> void:
	state.jump_to_step(step)
	_apply_step_scene(state.current_step)
	if is_instance_valid(hud):
		hud.sync_state(state, true)
