class_name FearShatter
extends Node3D
## All 56 authored shard meshes, frozen to the live 24-bone pose.
## Primary shards use budgeted Jolt rigid bodies (no CCD); secondary shards use
## shadowless ballistic motion, and remaining shards materialize lazily on take().
const RESERVE_KEY := &"fear_prepared_shatter"
const MAX_RIGID_PER_BURST := 10
const MAX_GLOBAL_RIGID := 32

static var _collision_shapes: Array[Shape3D] = []
static var _shared_physics: PhysicsMaterial
static var _cached_rift_mat: ShaderMaterial
static var _active_rigid := 0
static var _active_bursts := 0

var pieces: Array[Node3D] = []
var elapsed := 0.0
var started := false
var _material: ShaderMaterial
var _rift_plumes: Array[MeshInstance3D] = []
var _rift_base_pos: Array[Vector3] = []
var _retiring := false
var _lifetime := 2.4
var _materialized := false
var _rigid_count := 1
var _kin_vel: Array[Vector3] = []
var _kin_ang: Array[Vector3] = []
var _floor_y := 0.04
var _slots_claimed := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_release_slots()


func _exit_tree() -> void:
	_release_slots()


func _release_slots() -> void:
	if _slots_claimed:
		_slots_claimed = false
		_active_rigid = maxi(_active_rigid - _rigid_count, 0)
		_active_bursts = maxi(_active_bursts - 1, 0)


static func prepare_for(visual: Node3D, source: ShaderMaterial) -> FearShatter:
	var existing := visual.get_meta(RESERVE_KEY) as FearShatter if visual.has_meta(RESERVE_KEY) else null
	if is_instance_valid(existing):
		return existing
	var burst := FearShatter.new()
	burst.prepare(source)
	# Boss visual (non-SlothVisual, e.g. FearOculusVisual) iterates prepared.pieces directly.
	if not (visual is SlothVisual):
		burst._materialize_remaining(true)
	visual.set_meta(RESERVE_KEY, burst)
	visual.tree_exiting.connect(burst._discard_unused, CONNECT_ONE_SHOT)
	return burst


static func take(visual: Node3D, source: ShaderMaterial) -> FearShatter:
	var burst := prepare_for(visual, source)
	visual.remove_meta(RESERVE_KEY)
	burst._materialize_remaining()
	return burst


func _discard_unused() -> void:
	if not started:
		queue_free()


static func prepare_templates() -> void:
	if not _collision_shapes.is_empty():
		return
	SlothShatter.prepare_templates()
	for entry in SlothShatter._templates:
		_collision_shapes.append((entry.mesh as Mesh).create_convex_shape(false, false))


static func _physics_material() -> PhysicsMaterial:
	if _shared_physics == null:
		_shared_physics = PhysicsMaterial.new()
		_shared_physics.bounce = 0.25
	return _shared_physics


func _make_piece(index: int, with_shape: bool) -> RigidBody3D:
	var entry: Dictionary = SlothShatter._templates[index]
	var piece := RigidBody3D.new()
	piece.collision_layer = CollisionLayers.NONE
	piece.collision_mask = CollisionLayers.NONE
	piece.freeze = true
	piece.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	piece.mass = 0.07
	piece.continuous_cd = false
	piece.physics_material_override = _physics_material()
	var mesh := MeshInstance3D.new()
	mesh.mesh = entry.mesh
	mesh.material_override = _material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.add_child(mesh)
	if with_shape:
		var collision := CollisionShape3D.new()
		collision.shape = _collision_shapes[index]
		piece.add_child(collision)
	add_child(piece)
	return piece


func prepare(_source: ShaderMaterial) -> void:
	if not pieces.is_empty():
		return
	prepare_templates()
	_material = EnemyVfxStyle.make_shatter_material(
		1,
		Color(0.03, 0.012, 0.06),
		Color(0.62, 0.24, 0.96),
		Color(0.88, 0.72, 1.0),
		0.41
	)
	# Pre-allocate only the lead shard while alive (4 orphans instead of 169);
	# materialize the remaining 55 shards on take() at death.
	var total := SlothShatter._templates.size()
	pieces.resize(total)
	if total > 0:
		pieces[0] = _make_piece(0, true)
	hide()
	set_physics_process(false)


func _make_kinematic_piece(index: int) -> MeshInstance3D:
	var entry: Dictionary = SlothShatter._templates[index]
	var mesh := MeshInstance3D.new()
	mesh.mesh = entry.mesh
	mesh.material_override = _material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh


func _materialize_remaining(force_all_rigid: bool = false) -> void:
	if _materialized:
		return
	_materialized = true
	prepare(null)
	_rigid_count = clampi(MAX_GLOBAL_RIGID - _active_rigid, 1, MAX_RIGID_PER_BURST)
	for index in range(1, SlothShatter._templates.size()):
		if pieces[index] == null:
			if force_all_rigid or index < _rigid_count:
				pieces[index] = _make_piece(index, index < _rigid_count)
			else:
				pieces[index] = _make_kinematic_piece(index)


func release(_source: ShaderMaterial, _flash := true) -> void:
	_materialize_remaining()
	var surge := EnemyVfxStyle.preset_surge()
	_lifetime = 2.1 * EnemyVfxStyle.debris_scale()
	_material.set_shader_parameter("preset_surge", surge)
	_material.set_shader_parameter("fracture_age", 0.0)
	if not _slots_claimed:
		_slots_claimed = true
		_active_rigid += _rigid_count
		_active_bursts += 1
	if _kin_vel.is_empty():
		# Caller (e.g. OculusVisual) populated piece velocities directly before release().
		_floor_y = minf(0.04, global_position.y)
		for index in range(_rigid_count, pieces.size()):
			var piece := pieces[index]
			if piece is RigidBody3D:
				var rb := piece as RigidBody3D
				_kin_vel.append(rb.linear_velocity)
				_kin_ang.append(rb.angular_velocity)
				rb.linear_velocity = Vector3.ZERO
				rb.angular_velocity = Vector3.ZERO
			elif piece != null:
				_kin_vel.append(Vector3.ZERO)
				_kin_ang.append(Vector3.ZERO)
	started = true
	show()
	set_physics_process(true)
	for index in mini(_rigid_count, pieces.size()):
		var rb := pieces[index] as RigidBody3D
		if rb != null:
			rb.collision_mask = CollisionLayers.WORLD
			rb.freeze = false
			rb.sleeping = false


func build(visual: SlothVisual, point: Vector3, direction: Vector3) -> void:
	prepare(visual.crystal_material())
	_materialize_remaining()
	var surge := EnemyVfxStyle.preset_surge()
	_floor_y = visual.global_position.y + 0.04
	_kin_vel.clear()
	_kin_ang.clear()
	var poses := {}
	var centroid := Vector3.ZERO
	var dir := direction.normalized() if direction.length_squared() > 0.001 else Vector3.FORWARD
	for index in SlothShatter._templates.size():
		var entry: Dictionary = SlothShatter._templates[index]
		var bone := visual.skeleton.find_bone(SlothShatter.PART_BONE.get(entry.part, "Spine"))
		if not poses.has(bone):
			poses[bone] = visual.skeleton.get_bone_global_pose(bone) * visual.skeleton.get_bone_global_rest(bone).affine_inverse() if bone >= 0 else Transform3D.IDENTITY
		var xf: Transform3D = visual.model.global_transform * poses[bone] * (entry.transform as Transform3D)
		centroid += xf.origin
		var piece := pieces[index]
		piece.global_transform = xf
		var scatter := Vector3(sin(index * 2.4) * 1.4, 1.1 + cos(index) * 0.4, cos(index * 2.4) * 1.4)
		var vel := (xf.origin - point).normalized() * (3.2 + 0.85 * surge) + dir * 2.0 + scatter
		var ang := Vector3(cos(index), sin(index * 2.2), 0.7) * 5.2
		if index < _rigid_count and piece is RigidBody3D:
			var rb := piece as RigidBody3D
			rb.collision_mask = CollisionLayers.WORLD
			rb.freeze = false
			rb.sleeping = false
			rb.linear_velocity = vel
			rb.angular_velocity = ang
		else:
			if piece is RigidBody3D:
				var rb := piece as RigidBody3D
				rb.collision_mask = CollisionLayers.NONE
				rb.freeze = true
			_kin_vel.append(vel)
			_kin_ang.append(ang)
	centroid /= maxf(float(SlothShatter._templates.size()), 1.0)
	_spawn_void_rifts(centroid, surge)
	var flash := EnemyVfxStyle.attach_death_flash_light(self, Color(0.66, 0.32, 1.0), to_local(centroid), 5.6, 5.4, 0.12)
	if flash != null:
		flash.light_volumetric_fog_energy = 0.0
	release(visual.crystal_material())


func _spawn_void_rifts(origin: Vector3, surge: float) -> void:
	var count := 3 if _active_bursts >= 3 else (5 if surge < 0.5 else 9)
	if _cached_rift_mat == null:
		_cached_rift_mat = EnemyVfxStyle.make_trail_material(
			0, Color(0.52, 0.14, 0.92), Color(0.88, 0.72, 1.0), 0.67
		)
	var trail_mesh := EnemyVfxStyle.crossed_trail_mesh(0.24 if surge < 0.5 else 0.38, 0.68 if surge < 0.5 else 1.05)
	for i in count:
		var a := float(i) * TAU / float(count)
		var r := 0.24 + 0.34 * fposmod(float(i) * 0.618, 1.0)
		var pos := origin + Vector3(cos(a) * r, -0.18 + float(i % 3) * 0.25, sin(a) * r)
		var wisp := MeshInstance3D.new()
		wisp.mesh = trail_mesh
		wisp.material_override = _cached_rift_mat
		# Jagged outward mirror-rift streaks radiating away from impact
		wisp.rotation = Vector3(-0.48 - float(i % 3) * 0.20, a, 0.0)
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wisp)
		wisp.global_position = pos
		_rift_plumes.append(wisp)
		_rift_base_pos.append(pos)


func _physics_process(delta: float) -> void:
	elapsed += delta
	var age := clampf(elapsed / maxf(_lifetime, 0.01), 0.0, 1.0)
	_material.set_shader_parameter("fracture_age", age)
	if not _retiring and delta > 0.0:
		var grav := 9.8 * delta
		for k in _kin_vel.size():
			var idx := _rigid_count + k
			if idx >= pieces.size():
				break
			var piece := pieces[idx]
			if not is_instance_valid(piece):
				continue
			var vel := _kin_vel[k]
			vel.y -= grav
			var pos := piece.global_position + vel * delta
			if pos.y < _floor_y:
				pos.y = _floor_y
				vel.y = absf(vel.y) * 0.25
				vel.x *= 0.72
				vel.z *= 0.72
			piece.global_position = pos
			var ang := _kin_ang[k]
			piece.rotate_x(ang.x * delta)
			piece.rotate_y(ang.y * delta)
			_kin_vel[k] = vel
	for idx in _rift_plumes.size():
		var wisp := _rift_plumes[idx]
		if not is_instance_valid(wisp):
			continue
		wisp.global_position = _rift_base_pos[idx] + Vector3(0.0, elapsed * (0.7 + float(idx % 3) * 0.25), 0.0)
		var s := clampf(sin(minf(elapsed / 1.05, 1.0) * PI), 0.01, 1.0)
		wisp.scale = Vector3.ONE * s
		wisp.visible = elapsed < 1.1
	if elapsed < _lifetime:
		return
	if not _retiring:
		_retiring = true
		_release_slots()
		hide()
		for piece in pieces:
			if is_instance_valid(piece) and piece is RigidBody3D:
				var rb := piece as RigidBody3D
				rb.freeze = true
				rb.collision_mask = CollisionLayers.NONE
	# Spread destruction too: several simultaneous kills must not free 280
	# shard nodes in a single combat frame.
	for index in mini(8, pieces.size()):
		var piece := pieces.pop_back() as Node3D
		if is_instance_valid(piece):
			piece.queue_free()
	if pieces.is_empty():
		queue_free()
