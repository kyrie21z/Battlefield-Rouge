class_name SlothShieldPylon
extends StaticBody3D
## Shootable crystal pylon summoned by SlothColossus at 70% and 35% HP.
## While alive, channels damage mitigation to the Colossus via a visible shader
## tether and periodically emits a jumpable outward amber shockwave pulse.
## Built strictly on PR #396 anti-plastic presets (EnemyVfxStyle + BoonVfxStyle).

signal destroyed(pylon: SlothShieldPylon)

const BASE_HEALTH := 240.0
const PULSE_INTERVAL := 4.2
const PULSE_SPEED := 12.5
const PULSE_MAX_RADIUS := 15.0
const PULSE_DAMAGE := 12.0
const BAR_HEIGHT_OFFSET := 3.72
const BAR_WIDTH := 1.56
const BAR_HEIGHT := 0.145
const BAR_RIM_PAD := 0.024
const BAR_BEVEL := 0.052
const BAR_FILL_COLOR := Color(0.89, 0.24, 0.22, 0.98)
const BAR_FLASH_COLOR := Color(1.0, 0.95, 0.80, 1.0)
const BAR_TRAIL_COLOR := Color(0.92, 0.86, 0.76, 0.88)
const BAR_GROOVE_COLOR := Color(0.04, 0.05, 0.08, 0.90)
const BAR_RIM_COLOR := Color(0.52, 0.46, 0.38, 0.94)
const BAR_LABEL_TEXT := "护盾塔"

var owner_boss: SlothColossus
var target: CharacterBody3D
var damage_scale := 1.0
var hp_scale := 1.0
var tempo_scale := 1.0
var warnings_enabled := true
var pulse_timer := 2.4
var pulses_emitted := 0
var is_destroyed := false

var health: Health
var hitbox: Hitbox

var _spire: MeshInstance3D
var _core: MeshInstance3D
var _halo: MeshInstance3D
var _tether: MeshInstance3D
var _light: OmniLight3D
var _health_bar_root: Node3D
var _health_bar_rim_mat: ShaderMaterial
var _health_bar_fill: MeshInstance3D
var _health_bar_fill_mat: ShaderMaterial
var _health_bar_trail: MeshInstance3D
var _health_bar_label: Label3D
static var _bar_shader: Shader
var _health_ratio := 1.0
var _trail_ratio := 1.0
var _trail_hold := 0.0
var _hit_flash := 0.0
var _active_pulses: Array[Dictionary] = []
var _spin := 0.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# Use ENEMIES layer (not WORLD) so player melee/blast WORLD LOS rays never self-occlude on the pylon body.
	collision_layer = CollisionLayers.ENEMIES
	collision_mask = CollisionLayers.NONE


func _ready() -> void:
	var parent := get_parent()
	if parent != null:
		global_position.y = BoonVfxStyle.surface_y(parent, global_position, 0.0)

	# Solid low base collision so players don't walk through the monolith.
	var body_shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.62
	cyl.height = 2.6
	body_shape.shape = cyl
	body_shape.position = Vector3(0.0, 1.3, 0.0)
	add_child(body_shape)

	# Shootable enemy-team Health + Hitbox so all player weapons & blade work directly.
	health = Health.new()
	health.name = "Health"
	health.team = 1
	health.max_health = roundf(BASE_HEALTH * maxf(0.5, hp_scale))
	health.health = health.max_health
	health.headshot_multiplier = 1.0
	add_child(health)
	health.died.connect(_on_died)
	health.damaged.connect(_on_damaged)
	health.after_damage.connect(_on_after_damage)

	hitbox = Hitbox.new()
	hitbox.name = "Hitbox"
	hitbox.body_part = Hitbox.BodyPart.BODY
	hitbox.health_path = NodePath("../Health")
	var hit_shape := CollisionShape3D.new()
	var hit_cyl := CylinderShape3D.new()
	hit_cyl.radius = 0.92
	hit_cyl.height = 3.0
	hit_shape.shape = hit_cyl
	hit_shape.position = Vector3(0.0, 1.5, 0.0)
	hitbox.add_child(hit_shape)
	add_child(hitbox)

	_build_visuals()
	_build_health_bar()
	_sync_health_bar(true)
	_update_tether()


func _build_visuals() -> void:
	var surge := EnemyVfxStyle.preset_surge()

	# Faceted dark obsidian-amber outer crystal spire (shader-driven shatter material).
	_spire = MeshInstance3D.new()
	_spire.name = "PylonCrystalSpire"
	_spire.mesh = EnemyVfxStyle.crystal_spire_mesh(0.54, 2.85, 6)
	_spire.material_override = EnemyVfxStyle.make_shatter_material(
		1,
		Color(0.11, 0.08, 0.05),
		Color(0.98, 0.64, 0.16),
		Color(1.0, 0.92, 0.56),
		0.17
	)
	_spire.position = Vector3(0.0, 0.02, 0.0)
	add_child(_spire)

	# Floating luminous amber prism hovering above the spire apex.
	_core = MeshInstance3D.new()
	_core.name = "PylonEnergyCore"
	_core.mesh = BoonVfxStyle.faceted_crystal_mesh(0.28, 1.15, 6, true, 0.38)
	_core.material_override = EnemyVfxStyle.make_projectile_material(
		1,
		Color(1.0, 0.68, 0.16),
		Color(1.0, 0.95, 0.64),
		0.41
	)
	_core.position = Vector3(0.0, 2.55, 0.0)
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)

	# Orbiting carved brass/amber stator halo.
	_halo = MeshInstance3D.new()
	_halo.name = "PylonOrbitHalo"
	_halo.mesh = EnemyVfxStyle.carved_halo_mesh(0.72, 0.92, 0.085, 20)
	_halo.material_override = EnemyVfxStyle.make_status_material(
		1,
		Color(1.0, 0.66, 0.16),
		Color(1.0, 0.92, 0.56),
		1.3 + 0.3 * surge
	)
	_halo.position = Vector3(0.0, 1.85, 0.0)
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)

	# Shader-driven braided obsidian-gold energy tether linking pylon apex to Colossus hub.
	_tether = MeshInstance3D.new()
	_tether.name = "BossShieldTether"
	_tether.mesh = EnemyVfxStyle.crossed_trail_mesh(0.38, 1.0)
	_tether.material_override = EnemyVfxStyle.make_trail_material(
		4,
		Color(1.0, 0.66, 0.16),
		Color(1.0, 0.96, 0.68),
		0.23
	)
	_tether.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tether.top_level = true
	add_child(_tether)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.68, 0.22)
	_light.light_energy = 1.8
	_light.omni_range = 7.5
	_light.position = Vector3(0.0, 2.4, 0.0)
	add_child(_light)


func _build_health_bar() -> void:
	_health_bar_root = Node3D.new()
	_health_bar_root.name = "PylonHealthBar"
	_health_bar_root.position = Vector3(0.0, BAR_HEIGHT_OFFSET, 0.0)
	add_child(_health_bar_root)

	_health_bar_rim_mat = _make_bar_material(BAR_RIM_COLOR, 1)
	var rim := MeshInstance3D.new()
	rim.name = "CrystalRim"
	rim.mesh = _chamfered_bar_mesh(BAR_WIDTH + BAR_RIM_PAD * 2.0, BAR_HEIGHT + BAR_RIM_PAD * 2.0, BAR_BEVEL + 0.014, false)
	rim.material_override = _health_bar_rim_mat
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_health_bar_root.add_child(rim)

	var groove := MeshInstance3D.new()
	groove.name = "ObsidianGroove"
	groove.mesh = _chamfered_bar_mesh(BAR_WIDTH, BAR_HEIGHT, BAR_BEVEL, false)
	groove.material_override = _make_bar_material(BAR_GROOVE_COLOR, 2)
	groove.position = Vector3(0.0, 0.0, 0.004)
	groove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_health_bar_root.add_child(groove)

	_health_bar_trail = MeshInstance3D.new()
	_health_bar_trail.name = "DamageTrail"
	_health_bar_trail.mesh = _chamfered_bar_mesh(BAR_WIDTH - 0.02, BAR_HEIGHT - 0.024, BAR_BEVEL * 0.65, true)
	_health_bar_trail.material_override = _make_bar_material(BAR_TRAIL_COLOR, 3)
	_health_bar_trail.position = Vector3(-(BAR_WIDTH - 0.02) * 0.5, 0.0, 0.008)
	_health_bar_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_health_bar_root.add_child(_health_bar_trail)

	_health_bar_fill_mat = _make_bar_material(BAR_FILL_COLOR, 4)
	_health_bar_fill = MeshInstance3D.new()
	_health_bar_fill.name = "HealthFill"
	_health_bar_fill.mesh = _chamfered_bar_mesh(BAR_WIDTH - 0.02, BAR_HEIGHT - 0.024, BAR_BEVEL * 0.65, true)
	_health_bar_fill.material_override = _health_bar_fill_mat
	_health_bar_fill.position = Vector3(-(BAR_WIDTH - 0.02) * 0.5, 0.0, 0.012)
	_health_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_health_bar_root.add_child(_health_bar_fill)

	var pip_mesh := _diamond_pip_mesh(0.052)
	var pip_mat := _make_bar_material(Color(0.66, 0.58, 0.46, 0.94), 5)
	for side: float in [-1.0, 1.0]:
		var pip := MeshInstance3D.new()
		pip.name = "CrystalPipL" if side < 0.0 else "CrystalPipR"
		pip.mesh = pip_mesh
		pip.material_override = pip_mat
		pip.position = Vector3(side * (BAR_WIDTH * 0.5 + BAR_RIM_PAD + 0.09), 0.0, 0.006)
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_health_bar_root.add_child(pip)

	_health_bar_label = Label3D.new()
	_health_bar_label.name = "DestroyableLabel"
	_health_bar_label.text = BAR_LABEL_TEXT
	_health_bar_label.font_size = 38
	_health_bar_label.pixel_size = 0.0044
	_health_bar_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_health_bar_label.double_sided = true
	_health_bar_label.modulate = Color(0.97, 0.93, 0.86, 0.98)
	_health_bar_label.outline_size = 13
	_health_bar_label.outline_modulate = Color(0.02, 0.03, 0.05, 0.98)
	_health_bar_label.position = Vector3(0.0, BAR_HEIGHT * 0.5 + 0.17, 0.014)
	_health_bar_root.add_child(_health_bar_label)


func _make_bar_material(color: Color, priority: int) -> ShaderMaterial:
	if _bar_shader == null:
		_bar_shader = Shader.new()
		_bar_shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 base_color : source_color = vec4(1.0);
void fragment() {
	float sheen = mix(0.88, 1.08, clamp(1.0 - UV.y, 0.0, 1.0));
	ALBEDO = base_color.rgb * sheen;
	ALPHA = base_color.a;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _bar_shader
	mat.set_shader_parameter("base_color", color)
	mat.render_priority = priority
	return mat


func _chamfered_bar_mesh(width: float, height: float, bevel: float, left_anchored: bool) -> ArrayMesh:
	var hw := width * 0.5
	var hh := height * 0.5
	var b := minf(bevel, minf(hw * 0.45, hh))
	var ox := hw if left_anchored else 0.0
	var pts := PackedVector3Array([
		Vector3(ox - hw + b, hh, 0.0),
		Vector3(ox + hw - b, hh, 0.0),
		Vector3(ox + hw, 0.0, 0.0),
		Vector3(ox + hw - b, -hh, 0.0),
		Vector3(ox - hw + b, -hh, 0.0),
		Vector3(ox - hw, 0.0, 0.0),
	])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(ox, 0.0, 0.0)
	for i in pts.size():
		var a := pts[i]
		var c := pts[(i + 1) % pts.size()]
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(center)
		st.set_uv(Vector2(0.5, 0.5 - a.y / maxf(height, 0.001)))
		st.add_vertex(a)
		st.set_uv(Vector2(0.5, 0.5 - c.y / maxf(height, 0.001)))
		st.add_vertex(c)
	return st.commit()


func _diamond_pip_mesh(radius: float) -> ArrayMesh:
	var pts := PackedVector3Array([
		Vector3(0.0, radius, 0.0),
		Vector3(radius * 0.78, 0.0, 0.0),
		Vector3(0.0, -radius, 0.0),
		Vector3(-radius * 0.78, 0.0, 0.0),
	])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size():
		var a := pts[i]
		var c := pts[(i + 1) % pts.size()]
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(Vector3.ZERO)
		st.set_uv(Vector2(0.5, 0.5 - a.y / maxf(radius * 2.0, 0.001)))
		st.add_vertex(a)
		st.set_uv(Vector2(0.5, 0.5 - c.y / maxf(radius * 2.0, 0.001)))
		st.add_vertex(c)
	return st.commit()


func has_visible_health_bar() -> bool:
	return not is_destroyed and is_instance_valid(_health_bar_root) and _health_bar_root.visible \
		and is_instance_valid(_health_bar_fill) and _health_bar_fill.visible \
		and is_instance_valid(_health_bar_label) and _health_bar_label.visible


func health_bar_ratio() -> float:
	return _health_ratio


func _on_damaged(_amount: float, _body_part: Hitbox.BodyPart, _source: Node) -> void:
	_hit_flash = 1.0
	_trail_hold = 0.14
	_sync_health_bar(false)


func _on_after_damage(_context: Dictionary) -> void:
	_sync_health_bar(false)


func _process(delta: float) -> void:
	if is_destroyed:
		return
	_step_health_bar(delta)


func _sync_health_bar(snap_trail: bool) -> void:
	if health == null or health.max_health <= 0.0:
		_health_ratio = 0.0
	else:
		_health_ratio = clampf(health.health / health.max_health, 0.0, 1.0)
	if snap_trail or _trail_ratio < _health_ratio:
		_trail_ratio = _health_ratio
	if is_instance_valid(_health_bar_fill):
		_health_bar_fill.visible = _health_ratio > 0.001
		_health_bar_fill.scale = Vector3(maxf(_health_ratio, 0.0001), 1.0, 1.0)
	if is_instance_valid(_health_bar_trail):
		_health_bar_trail.visible = _trail_ratio > 0.001
		_health_bar_trail.scale = Vector3(maxf(_trail_ratio, 0.0001), 1.0, 1.0)


func _step_health_bar(delta: float) -> void:
	if not is_instance_valid(_health_bar_root):
		return
	_sync_health_bar(false)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta / 0.18)
	if _trail_hold > 0.0:
		_trail_hold = maxf(0.0, _trail_hold - delta)
	elif _trail_ratio > _health_ratio:
		_trail_ratio = move_toward(_trail_ratio, _health_ratio, delta * 0.95)
		if is_instance_valid(_health_bar_trail):
			_health_bar_trail.visible = _trail_ratio > 0.001
			_health_bar_trail.scale = Vector3(maxf(_trail_ratio, 0.0001), 1.0, 1.0)
	if is_instance_valid(_health_bar_fill_mat):
		_health_bar_fill_mat.set_shader_parameter("base_color", BAR_FILL_COLOR.lerp(BAR_FLASH_COLOR, _hit_flash * 0.85))
	if is_instance_valid(_health_bar_rim_mat):
		_health_bar_rim_mat.set_shader_parameter("base_color", BAR_RIM_COLOR.lerp(BAR_FLASH_COLOR, _hit_flash * 0.70))
	if is_instance_valid(_light):
		_light.light_energy = 1.8 + 2.4 * _hit_flash
	var pulse_scale := 1.0 + 0.07 * _hit_flash
	_health_bar_root.scale = Vector3(pulse_scale, pulse_scale, 1.0)
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if is_instance_valid(cam):
		_health_bar_root.global_basis = cam.global_basis
	elif is_instance_valid(target):
		var to_target := target.global_position - _health_bar_root.global_position
		to_target.y = 0.0
		if to_target.length_squared() > 0.001:
			_health_bar_root.look_at(_health_bar_root.global_position - to_target, Vector3.UP)


func _physics_process(delta: float) -> void:
	if is_destroyed:
		return
	if is_instance_valid(owner_boss):
		if owner_boss.state == Enemy.State.DEAD:
			destroy_quietly()
			return
		if owner_boss.boon_time_scale <= 0.0 or owner_boss.boon_stunned:
			return
		delta *= owner_boss.boon_time_scale * maxf(0.5, tempo_scale)

	_spin += delta
	if is_instance_valid(_core):
		_core.rotation.y = _spin * 1.9
		_core.position.y = 2.55 + sin(_spin * 3.1) * 0.12
	if is_instance_valid(_halo):
		_halo.rotation.y = -_spin * 1.4
		_halo.rotation.x = sin(_spin * 1.6) * 0.22
	_update_tether()

	pulse_timer -= delta
	if pulse_timer <= 0.0:
		pulse_timer = PULSE_INTERVAL
		_emit_pulse()
	_update_pulses(delta)


func _update_tether() -> void:
	if not is_instance_valid(_tether):
		return
	if not is_instance_valid(owner_boss) or owner_boss.state == Enemy.State.DEAD:
		_tether.visible = false
		return
	var start := global_position + Vector3(0.0, 2.55, 0.0)
	var finish := owner_boss.clock_ray_origin()
	var span := finish - start
	var dist := span.length()
	if dist < 0.25:
		_tether.visible = false
		return
	_tether.visible = true
	var dir := span / dist
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	# crossed_trail_mesh spans z = 0..+length; look_at(start - dir) aligns +Z from start to finish.
	_tether.global_position = start
	_tether.look_at(start - dir, up)
	_tether.scale = Vector3(1.0, 1.0, dist)


func _emit_pulse() -> void:
	pulses_emitted += 1
	var ring := MeshInstance3D.new()
	ring.name = "PylonPulseWave"
	ring.mesh = EnemyVfxStyle.radial_wave_band_mesh(0.76, PI, 48, 4)
	var mat := EnemyVfxStyle.make_shockwave_material(
		0,
		Color(1.0, 0.64, 0.14),
		Color(1.0, 0.94, 0.60),
		Color(0.06, 0.035, 0.012),
		0.11 * float(pulses_emitted)
	)
	mat.set_shader_parameter("wave_radius", 0.2)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var base_y := BoonVfxStyle.surface_y(self, global_position, 0.06) - global_position.y
	ring.position = Vector3(0.0, base_y, 0.0)
	ring.scale = Vector3(0.4, 1.0, 0.4)
	ring.visible = warnings_enabled and (not is_instance_valid(owner_boss) or owner_boss.warnings_enabled)
	add_child(ring)
	_active_pulses.append({
		"radius": 0.4,
		"hit": false,
		"ring": ring,
		"mat": mat,
	})


func _update_pulses(delta: float) -> void:
	var show_tell := warnings_enabled and (not is_instance_valid(owner_boss) or owner_boss.warnings_enabled)
	for i in range(_active_pulses.size() - 1, -1, -1):
		var pulse: Dictionary = _active_pulses[i]
		var prev_r := float(pulse["radius"])
		var next_r := prev_r + PULSE_SPEED * delta
		pulse["radius"] = next_r
		var ring := pulse["ring"] as MeshInstance3D
		var mat := pulse["mat"] as ShaderMaterial
		if is_instance_valid(ring):
			ring.visible = show_tell
			ring.scale = Vector3(next_r, 1.0, next_r)
		if is_instance_valid(mat):
			mat.set_shader_parameter("wave_radius", clampf(next_r / PULSE_MAX_RADIUS, 0.0, 1.0))
		_test_pulse_hit(pulse, prev_r, next_r)
		if next_r >= PULSE_MAX_RADIUS:
			if is_instance_valid(ring):
				ring.queue_free()
			_active_pulses.remove_at(i)


func _test_pulse_hit(pulse: Dictionary, prev_r: float, next_r: float) -> void:
	if bool(pulse["hit"]) or not is_instance_valid(target):
		return
	var hp := target.get_node_or_null("Health") as Health
	if hp == null or hp.is_dead():
		return
	var offset := target.global_position - global_position
	var dist := Vector2(offset.x, offset.z).length()
	if dist < prev_r - 0.55 or dist > next_r + 0.55 or dist > PULSE_MAX_RADIUS:
		return
	# Low-altitude ring: jumping cleanly clears it.
	if offset.y > 0.40 or offset.y < -0.6:
		return
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.6,
		target.global_position + Vector3.UP * 0.6,
		CollisionLayers.WORLD,
		[get_rid()]
	)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	pulse["hit"] = true
	var src: Node = owner_boss if is_instance_valid(owner_boss) else self
	hp.apply_damage(PULSE_DAMAGE * damage_scale, Hitbox.BodyPart.BODY, src, {"tag": &"sloth_pylon_pulse"})


func _on_died(_source: Node) -> void:
	if is_destroyed:
		return
	is_destroyed = true
	if is_instance_valid(_health_bar_root):
		_health_bar_root.visible = false
	_clear_pulses()
	var parent := get_parent()
	if parent != null:
		EnemyVfxStyle.spawn_ground_ripple(
			parent, global_position, 3.2, 4,
			Color(1.0, 0.66, 0.16), Color(1.0, 0.94, 0.64), Color(0.05, 0.03, 0.01), 0.45
		)
		BoonVfxStyle.spawn_volumetric_burst(
			parent, global_position + Vector3.UP * 1.6,
			Color(1.0, 0.72, 0.24), 1.35, 0.42
		)
	destroyed.emit(self)
	queue_free()


func destroy_quietly() -> void:
	if is_destroyed:
		return
	is_destroyed = true
	if is_instance_valid(_health_bar_root):
		_health_bar_root.visible = false
	_clear_pulses()
	queue_free()


func _clear_pulses() -> void:
	for pulse in _active_pulses:
		var ring := pulse.get("ring") as MeshInstance3D
		if is_instance_valid(ring):
			ring.queue_free()
	_active_pulses.clear()


func _exit_tree() -> void:
	_clear_pulses()
