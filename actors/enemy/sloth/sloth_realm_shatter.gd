class_name SlothRealmShatter
extends Node3D
## 56 authored crystal pieces at the current pose: primary shards use WORLD-colliding
## Jolt rigid bodies (globally budgeted), secondary shards use lightweight ballistic motion.
## Upgraded with translucent amber cleavage fracture & floating golden dust motes.
const RESERVE_KEY := &"sloth_realm_prepared_shatter"
const MAX_RIGID_PER_BURST := 10
const MAX_GLOBAL_RIGID := 32
static var _shapes: Dictionary = {}
static var _cached_dust_mat: ShaderMaterial
static var _active_rigid := 0
static var _active_bursts := 0

var pieces: Array[RigidBody3D] = []
var elapsed := 0.0
var started := false
var _material: ShaderMaterial
var _dust_plumes: Array[MeshInstance3D] = []
var _dust_base_pos: Array[Vector3] = []
var _retiring := false
var _retire_queue: Array[RigidBody3D] = []
var _lifetime := 2.4
var _rigid_count := 0
var _kin_vel: Array[Vector3] = []
var _kin_ang: Array[Vector3] = []
var _floor_y := 0.04
var _slots_claimed := false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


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


static func prepare_shapes() -> void:
	SlothShatter.prepare_templates()
	if _shapes.size() == SlothShatter._templates.size():
		return
	for i in SlothShatter._templates.size():
		if not _shapes.has(i):
			_shapes[i] = (SlothShatter._templates[i].mesh as Mesh).create_convex_shape(false, false)


static func prepare_for(_visual: Node3D, _source: ShaderMaterial) -> SlothRealmShatter:
	# Cook/cache shared convex shapes once; spawn pieces on death to eliminate 169 orphans/enemy.
	prepare_shapes()
	return null


static func take(visual: Node3D, source: ShaderMaterial) -> SlothRealmShatter:
	if is_instance_valid(visual) and visual.has_meta(RESERVE_KEY):
		var existing := visual.get_meta(RESERVE_KEY) as SlothRealmShatter
		visual.remove_meta(RESERVE_KEY)
		if is_instance_valid(existing):
			return existing
	var burst := SlothRealmShatter.new()
	burst.prepare(source)
	return burst


func _discard_unused() -> void:
	if not started:
		queue_free()


func prepare(_source: ShaderMaterial) -> void:
	if not pieces.is_empty():
		return
	prepare_shapes()
	_material = EnemyVfxStyle.make_shatter_material(
		0,
		Color(0.24, 0.11, 0.02),
		Color(0.96, 0.56, 0.10),
		Color(1.0, 0.88, 0.48),
		0.09
	)
	_rigid_count = clampi(MAX_GLOBAL_RIGID - _active_rigid, 1, MAX_RIGID_PER_BURST)
	for i in SlothShatter._templates.size():
		var template: Dictionary = SlothShatter._templates[i]
		var body := RigidBody3D.new()
		body.mass = 0.06
		body.collision_layer = CollisionLayers.NONE
		body.collision_mask = CollisionLayers.NONE
		body.freeze = true
		body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		body.gravity_scale = 0.7
		body.linear_damp = 0.7
		body.angular_damp = 1.0
		var mesh := MeshInstance3D.new()
		mesh.mesh = template.mesh
		mesh.material_override = _material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mesh)
		if i < _rigid_count:
			var shape := CollisionShape3D.new()
			shape.shape = _shapes[i]
			body.add_child(shape)
		add_child(body)
		pieces.append(body)
	hide()
	set_physics_process(false)


func build(visual: SlothVisual, point: Vector3, direction: Vector3) -> void:
	prepare(visual.crystal_material())
	var surge := EnemyVfxStyle.preset_surge()
	_lifetime = 2.2 * EnemyVfxStyle.debris_scale()
	_material.set_shader_parameter("preset_surge", surge)
	_material.set_shader_parameter("fracture_age", 0.0)
	_floor_y = visual.global_position.y + 0.04
	if not _slots_claimed:
		_slots_claimed = true
		_active_rigid += _rigid_count
		_active_bursts += 1
	_kin_vel.clear()
	_kin_ang.clear()
	var poses := {}
	var centroid := Vector3.ZERO
	var dir := direction.normalized() if direction.length_squared() > 0.001 else Vector3.FORWARD
	for i in SlothShatter._templates.size():
		var template: Dictionary = SlothShatter._templates[i]
		var bone := visual.skeleton.find_bone(SlothShatter.PART_BONE.get(template.part,"Spine"))
		if not poses.has(bone):
			poses[bone] = visual.skeleton.get_bone_global_pose(bone) * visual.skeleton.get_bone_global_rest(bone).affine_inverse() if bone >= 0 else Transform3D.IDENTITY
		var xf: Transform3D = visual.model.global_transform * poses[bone] * (template.transform as Transform3D)
		centroid += xf.origin
		var body := pieces[i]
		var mesh := body.get_child(0) as MeshInstance3D
		var sc := xf.basis.get_scale()
		mesh.scale = sc
		body.global_transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
		body.collision_mask = CollisionLayers.WORLD
		var scatter := Vector3(sin(i*2.4)*1.1, 0.95, cos(i*2.4)*1.1)
		var vel := (xf.origin-point).normalized()*(2.35 + 0.65 * surge) + dir*1.75 + scatter
		var ang := Vector3(cos(i),sin(i*2.2),0.7)*3.0
		if i < _rigid_count:
			if body.get_child_count() > 1:
				(body.get_child(1) as CollisionShape3D).scale = sc
			body.freeze = false
			body.sleeping = false
			body.linear_velocity = vel
			body.angular_velocity = ang
		else:
			body.freeze = true
			_kin_vel.append(vel)
			_kin_ang.append(ang)

	centroid /= maxf(float(SlothShatter._templates.size()), 1.0)
	_spawn_amber_dust(centroid, surge)
	var flash := EnemyVfxStyle.attach_death_flash_light(self, Color(1.0, 0.72, 0.24), to_local(centroid), 5.8, 5.4, 0.13)
	if flash != null:
		flash.light_volumetric_fog_energy = 0.0
	started = true
	show()
	set_physics_process(true)


func _spawn_amber_dust(origin: Vector3, surge: float) -> void:
	var count := 3 if _active_bursts > 3 else (5 if surge < 0.5 else 9)
	if _cached_dust_mat == null:
		_cached_dust_mat = EnemyVfxStyle.make_trail_material(
			1, Color(0.92, 0.52, 0.08), Color(1.0, 0.86, 0.42), 0.15
		)
	var trail_mesh := EnemyVfxStyle.crossed_trail_mesh(0.22 if surge < 0.5 else 0.34, 0.55 if surge < 0.5 else 0.88)
	for i in count:
		var a := float(i) * TAU / float(count)
		var r := 0.22 + 0.34 * fposmod(float(i) * 0.618, 1.0)
		var pos := origin + Vector3(cos(a) * r, -0.15 + float(i % 3) * 0.22, sin(a) * r)
		var mote := MeshInstance3D.new()
		mote.mesh = trail_mesh
		mote.material_override = _cached_dust_mat
		mote.rotation = Vector3(-0.45 - float(i % 3) * 0.15, a, 0.0)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mote)
		mote.global_position = pos
		_dust_plumes.append(mote)
		_dust_base_pos.append(pos)


func _physics_process(delta: float) -> void:
	elapsed += delta
	var age := clampf(elapsed / maxf(_lifetime, 0.01), 0.0, 1.0)
	_material.set_shader_parameter("fracture_age", age)
	if not _retiring and delta > 0.0:
		var damp := exp(-0.7 * delta)
		var grav := 6.86 * delta
		for k in _kin_vel.size():
			var idx := _rigid_count + k
			if idx >= pieces.size():
				break
			var body := pieces[idx]
			var vel := _kin_vel[k]
			vel.y -= grav
			var pos := body.global_position + vel * delta
			if pos.y < _floor_y:
				pos.y = _floor_y
				vel.y = absf(vel.y) * 0.22
				vel.x *= 0.65
				vel.z *= 0.65
			body.global_position = pos
			var ang := _kin_ang[k]
			body.rotate_x(ang.x * delta)
			body.rotate_y(ang.y * delta)
			_kin_vel[k] = vel * damp
	for idx in _dust_plumes.size():
		var mote := _dust_plumes[idx]
		if not is_instance_valid(mote):
			continue
		mote.global_position = _dust_base_pos[idx] + Vector3(0.0, elapsed * (0.42 + float(idx % 3) * 0.16), 0.0)
		var s := clampf(sin(minf(elapsed / 1.35, 1.0) * PI), 0.01, 1.0)
		mote.scale = Vector3.ONE * s
		mote.visible = elapsed < 1.4
	if elapsed < _lifetime:
		return
	if not _retiring:
		_retiring = true
		_release_slots()
		hide()
		for piece in pieces:
			if is_instance_valid(piece):
				piece.freeze = true
				piece.collision_mask = CollisionLayers.NONE
				_retire_queue.append(piece)
	for _i in mini(8, _retire_queue.size()):
		var piece := _retire_queue.pop_back() as RigidBody3D
		if is_instance_valid(piece):
			piece.queue_free()
	if _retire_queue.is_empty():
		queue_free()
