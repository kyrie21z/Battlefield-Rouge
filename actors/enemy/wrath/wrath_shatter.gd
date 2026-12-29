class_name WrathShatter
extends SlothShatter
## Reuses all 56 source shards; primary shards use budgeted Jolt rigid bodies while
## secondary shards use lightweight shadowless ballistic meshes to avoid multi-kill spikes.
const WRATH_RESERVE_KEY := &"wrath_prepared_shatter"
const MAX_RIGID_PER_BURST := 10
const MAX_GLOBAL_RIGID := 32
static var _hulls: Dictionary = {}
static var _cached_flame_mat: ShaderMaterial
static var _active_rigid := 0
static var _active_bursts := 0

var _base_scales: Array[Vector3] = []
var _shatter_mat: ShaderMaterial
var _ember_plumes: Array[MeshInstance3D] = []
var _ember_base_pos: Array[Vector3] = []
var _frozen_for_fade := false
var _retiring := false
var _retire_queue: Array[Node3D] = []
var _fade_start := 1.6
var _retire_at := 1.88
var _rigid_count := 0
var _kin_vel: Array[Vector3] = []
var _kin_ang: Array[Vector3] = []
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


static func prepare_shapes() -> void:
	SlothShatter.prepare_templates()
	if _hulls.size() == SlothShatter._templates.size():
		return
	for i in SlothShatter._templates.size():
		if not _hulls.has(i):
			_hulls[i] = (SlothShatter._templates[i].mesh as Mesh).create_convex_shape(false, false)


static func prepare_for(_visual: Node3D, _source: ShaderMaterial) -> WrathShatter:
	# Cook shared hulls once; defer node allocation to death to avoid 169 orphans/enemy.
	prepare_shapes()
	return null


static func take(visual: Node3D, source: ShaderMaterial) -> WrathShatter:
	if is_instance_valid(visual) and visual.has_meta(WRATH_RESERVE_KEY):
		var existing := visual.get_meta(WRATH_RESERVE_KEY) as WrathShatter
		visual.remove_meta(WRATH_RESERVE_KEY)
		if is_instance_valid(existing):
			return existing
	var burst := WrathShatter.new()
	burst.prepare(source)
	return burst


func prepare(_source: ShaderMaterial) -> void:
	if not fragments.is_empty():
		return
	prepare_shapes()
	_shatter_mat = EnemyVfxStyle.make_shatter_material(
		2,
		Color(0.38, 0.028, 0.025),
		Color(1.0, 0.22, 0.025),
		Color(1.0, 0.86, 0.42),
		0.13
	)
	_material = _shatter_mat
	_rigid_count = clampi(MAX_GLOBAL_RIGID - _active_rigid, 1, MAX_RIGID_PER_BURST)
	for i in _templates.size():
		var template: Dictionary = _templates[i]
		if i < _rigid_count:
			var piece := RigidBody3D.new()
			piece.collision_layer = CollisionLayers.NONE
			piece.collision_mask = CollisionLayers.NONE
			piece.freeze = true
			piece.mass = 0.06
			piece.linear_damp = 0.6
			piece.angular_damp = 1.2
			var mesh := MeshInstance3D.new()
			mesh.mesh = template.mesh
			mesh.material_override = _shatter_mat
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.add_child(mesh)
			var shape := CollisionShape3D.new()
			shape.shape = _hulls[i]
			piece.add_child(shape)
			add_child(piece)
			fragments.append({"node": piece, "part": template.part, "released": true})
		else:
			var mesh := MeshInstance3D.new()
			mesh.mesh = template.mesh
			mesh.material_override = _shatter_mat
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mesh)
			fragments.append({"node": mesh, "part": template.part, "released": true})
		_base_scales.append(Vector3.ONE)
	hide()
	set_physics_process(false)


func build(visual: SlothVisual, point: Vector3, direction: Vector3) -> void:
	prepare(visual.crystal_material())
	var surge := EnemyVfxStyle.preset_surge()
	_fade_start = 1.6 * EnemyVfxStyle.debris_scale()
	_retire_at = _fade_start + 0.30
	_shatter_mat.set_shader_parameter("preset_surge", surge)
	_shatter_mat.set_shader_parameter("fracture_age", 0.0)
	impact_point = point
	impact_direction = direction.normalized() if direction.length_squared() > 0.001 else Vector3.FORWARD
	_floor_y = visual.global_position.y + 0.04
	if not _slots_claimed:
		_slots_claimed = true
		_active_rigid += _rigid_count
		_active_bursts += 1
	_kin_vel.clear()
	_kin_ang.clear()
	var poses := {}
	var centroid := Vector3.ZERO
	for i in _templates.size():
		var template: Dictionary = _templates[i]
		var bone := visual.skeleton.find_bone(PART_BONE.get(template.part, "Spine"))
		if not poses.has(bone):
			poses[bone] = visual.skeleton.get_bone_global_pose(bone) * visual.skeleton.get_bone_global_rest(bone).affine_inverse() if bone >= 0 else Transform3D.IDENTITY
		var xf: Transform3D = visual.model.global_transform * poses[bone] * (template.transform as Transform3D)
		centroid += xf.origin
		var sc := xf.basis.get_scale()
		_base_scales[i] = sc
		var vel := (xf.origin - point).normalized() * (3.1 + 0.85 * surge) + impact_direction * 2.4 + Vector3(sin(i * 2.4) * 1.5, 2.9, cos(i * 2.4) * 1.5)
		var ang := Vector3(sin(i), cos(i * 1.7), 0.7) * 5.8
		if i < _rigid_count:
			var piece := fragments[i].node as RigidBody3D
			var mesh := piece.get_child(0) as MeshInstance3D
			var shape := piece.get_child(1) as CollisionShape3D
			mesh.scale = sc
			shape.scale = sc
			piece.global_transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
			piece.collision_mask = CollisionLayers.WORLD
			piece.freeze = false
			piece.sleeping = false
			piece.linear_velocity = vel
			piece.angular_velocity = ang
		else:
			var mesh := fragments[i].node as MeshInstance3D
			mesh.global_transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
			mesh.scale = sc
			_kin_vel.append(vel)
			_kin_ang.append(ang)

	centroid /= maxf(float(_templates.size()), 1.0)
	_spawn_ember_surge(centroid, surge)
	var flash := EnemyVfxStyle.attach_death_flash_light(self, Color(1.0, 0.34, 0.08), to_local(centroid), 6.2, 5.8, 0.13)
	if flash != null:
		flash.light_volumetric_fog_energy = 0.0
	started = true
	show()
	set_physics_process(true)


func _spawn_ember_surge(origin: Vector3, surge: float) -> void:
	var count := 3 if _active_bursts > 3 else (6 if surge < 0.5 else 10)
	if _cached_flame_mat == null:
		_cached_flame_mat = EnemyVfxStyle.make_trail_material(
			2, Color(0.98, 0.16, 0.015), Color(1.0, 0.76, 0.24), 0.29
		)
	var trail_mesh := EnemyVfxStyle.crossed_trail_mesh(0.22 if surge < 0.5 else 0.36, 0.65 if surge < 0.5 else 1.05)
	for i in count:
		var a := float(i) * TAU / float(count)
		var r := 0.22 + 0.35 * fposmod(float(i) * 0.618, 1.0)
		var pos := origin + Vector3(cos(a) * r, -0.20 + float(i % 3) * 0.24, sin(a) * r)
		var tongue := MeshInstance3D.new()
		tongue.mesh = trail_mesh
		tongue.material_override = _cached_flame_mat
		# Radial outward blast tongues rather than vertical sticks
		tongue.rotation = Vector3(-0.55 - float(i % 3) * 0.18, a, 0.0)
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tongue)
		tongue.global_position = pos
		_ember_plumes.append(tongue)
		_ember_base_pos.append(pos)


func _physics_process(delta: float) -> void:
	elapsed += delta
	var age := clampf(elapsed / maxf(_retire_at, 0.01), 0.0, 1.0)
	_shatter_mat.set_shader_parameter("fracture_age", age)
	if not _frozen_for_fade and not _retiring and delta > 0.0:
		var damp := exp(-0.6 * delta)
		var grav := 9.8 * delta
		for k in _kin_vel.size():
			var idx := _rigid_count + k
			if idx >= fragments.size():
				break
			var mesh := fragments[idx].node as MeshInstance3D
			var vel := _kin_vel[k]
			vel.y -= grav
			var pos := mesh.global_position + vel * delta
			if pos.y < _floor_y:
				pos.y = _floor_y
				vel.y = absf(vel.y) * 0.25
				vel.x *= 0.68
				vel.z *= 0.68
			mesh.global_position = pos
			var ang := _kin_ang[k]
			mesh.rotate_x(ang.x * delta)
			mesh.rotate_y(ang.y * delta)
			_kin_vel[k] = vel * damp
	for idx in _ember_plumes.size():
		var plume := _ember_plumes[idx]
		if not is_instance_valid(plume):
			continue
		plume.global_position = _ember_base_pos[idx] + Vector3(0.0, elapsed * (1.2 + float(idx % 3) * 0.4), 0.0)
		var s := clampf(sin(minf(elapsed / 0.85, 1.0) * PI), 0.01, 1.0)
		plume.scale = Vector3.ONE * s
		plume.visible = elapsed < 0.9
	if elapsed > _fade_start and elapsed < _retire_at:
		if not _frozen_for_fade:
			_frozen_for_fade = true
			_release_slots()
			for i in mini(_rigid_count, fragments.size()):
				var piece := fragments[i].node as RigidBody3D
				if is_instance_valid(piece):
					piece.freeze = true
					piece.collision_mask = CollisionLayers.NONE
		var shrink := maxf(0.01, 1.0 - (elapsed - _fade_start) / maxf(_retire_at - _fade_start, 0.05))
		for i in fragments.size():
			var node := fragments[i].node as Node3D
			if not is_instance_valid(node):
				continue
			if i < _rigid_count:
				(node.get_child(0) as MeshInstance3D).scale = _base_scales[i] * shrink
			else:
				node.scale = _base_scales[i] * shrink
	if elapsed >= _retire_at:
		if not _retiring:
			_retiring = true
			_release_slots()
			hide()
			for i in fragments.size():
				var node := fragments[i].node as Node3D
				if is_instance_valid(node):
					if node is RigidBody3D:
						var piece := node as RigidBody3D
						piece.freeze = true
						piece.collision_mask = CollisionLayers.NONE
					_retire_queue.append(node)
		for _i in mini(8, _retire_queue.size()):
			var node := _retire_queue.pop_back() as Node3D
			if is_instance_valid(node):
				node.queue_free()
		if _retire_queue.is_empty():
			queue_free()
