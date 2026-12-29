class_name SlothShatter
extends Node3D
## Reuses all 56 authored crystal shards at the CURRENT skeleton pose.
## The impact point orders the fracture; visual physics never consumes gameplay RNG.
const SHARDS := preload("res://assets/models/characters/red_crystal_enemy_shards.glb")
const RESERVE_KEY := &"sloth_prepared_shatter"
static var _templates: Array[Dictionary] = []
const PART_BONE := {"head":"Head", "torso":"Spine", "hips":"Hips",
	"upper_arm_L":"LeftArm", "upper_arm_R":"RightArm", "forearm_L":"LeftForeArm",
	"forearm_R":"RightForeArm", "thigh_L":"LeftUpLeg", "thigh_R":"RightUpLeg",
	"shin_L":"LeftLeg", "shin_R":"RightLeg"}
var impact_point := Vector3.ZERO
var impact_direction := Vector3.FORWARD
var first_part := ""
var fragments: Array[Dictionary] = []
var elapsed := 0.0
var started := false
var _material: ShaderMaterial
var _ray_query: PhysicsRayQueryParameters3D
var _floor_y := 0.015
var _step := 0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


static func prepare_for(_visual: Node3D, _source: ShaderMaterial) -> SlothShatter:
	# Warm shard templates once; instantiate shard nodes on death to avoid 57 orphans/enemy.
	prepare_templates()
	return null


static func take(visual: Node3D, source: ShaderMaterial) -> SlothShatter:
	if is_instance_valid(visual) and visual.has_meta(RESERVE_KEY):
		var existing := visual.get_meta(RESERVE_KEY) as SlothShatter
		visual.remove_meta(RESERVE_KEY)
		if is_instance_valid(existing):
			return existing
	var burst := SlothShatter.new()
	burst.prepare(source)
	return burst


func _discard_unused() -> void:
	if not started:
		queue_free()


static func prepare_templates() -> void:
	if not _templates.is_empty():
		return
	var library := SHARDS.instantiate()
	for child in library.find_children("*","MeshInstance3D",true,false):
		var source := child as MeshInstance3D
		var key := String(source.name).trim_prefix("SHARD_m_")
		_templates.append({"mesh":source.mesh,"transform":source.transform,
			"part":key.substr(0,key.rfind("_"))})
	library.free()


func prepare(_source: ShaderMaterial) -> void:
	if not fragments.is_empty():
		return
	prepare_templates()
	_material = EnemyVfxStyle.make_shatter_material(
		0,
		Color(0.24, 0.11, 0.02),
		Color(0.96, 0.56, 0.10),
		Color(1.0, 0.88, 0.48),
		0.23
	)
	for template in _templates:
		var piece := MeshInstance3D.new()
		piece.mesh = template.mesh
		piece.material_override = _material
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.visible = false
		add_child(piece)
		fragments.append({"node":piece, "part":template.part, "distance":0.0,
			"delay":0.0, "released":false, "velocity":Vector3.ZERO, "spin":Vector3.ZERO, "bounced":false})
	hide()
	set_physics_process(false)


func build(visual: SlothVisual, point: Vector3, direction: Vector3) -> void:
	impact_point = point
	impact_direction = direction.normalized() if direction.length_squared() > 0.001 else Vector3.FORWARD
	prepare(visual.crystal_material())
	_material.set_shader_parameter("preset_surge", EnemyVfxStyle.preset_surge())
	_material.set_shader_parameter("fracture_age", 0.0)
	_floor_y = visual.global_position.y + 0.015
	_ray_query = PhysicsRayQueryParameters3D.new()
	_ray_query.collision_mask = CollisionLayers.WORLD
	var poses := {}
	var nearest := INF
	for index in _templates.size():
		var template: Dictionary = _templates[index]
		var part: String = template.part
		var bone := visual.skeleton.find_bone(PART_BONE.get(part, "Spine"))
		if not poses.has(bone):
			poses[bone] = visual.skeleton.get_bone_global_pose(bone) * visual.skeleton.get_bone_global_rest(bone).affine_inverse() if bone >= 0 else Transform3D.IDENTITY
		var xf: Transform3D = visual.model.global_transform * poses[bone] * (template.transform as Transform3D)
		var fragment := fragments[index]
		var piece := fragment["node"] as MeshInstance3D
		piece.global_transform = xf
		piece.visible = true
		var distance := xf.origin.distance_to(point)
		if distance < nearest:
			nearest = distance
			first_part = part
		var scatter := Vector3(sin(index * 2.4), 0.6 + cos(index * 1.3) * 0.2, cos(index * 2.4))
		var away := (xf.origin - point).normalized()
		fragment["part"] = part
		fragment["distance"] = distance
		fragment["delay"] = 0.0
		fragment["released"] = false
		fragment["bounced"] = false
		fragment["velocity"] = away * 1.3 + impact_direction * 1.6 + scatter * 0.6
		fragment["spin"] = Vector3(cos(index), sin(index * 2.2), 0.7) * 2.0
	for fragment in fragments:
		fragment["delay"] = minf(0.12, maxf(0.0, fragment["distance"] - nearest) * 0.065)
	# Contact shards begin immediately; the rest follow within 120 ms.
	for fragment in fragments:
		if fragment["delay"] < 0.001:
			fragment["released"] = true
	var flash := EnemyVfxStyle.attach_death_flash_light(self, Color(1.0, 0.76, 0.28), to_local(impact_point), 5.6, 5.2, 0.12)
	if flash != null:
		flash.light_volumetric_fog_energy = 0.0
	started = true
	show()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	elapsed += delta
	_step += 1
	if _material != null:
		_material.set_shader_parameter("fracture_age", clampf(elapsed / 1.8, 0.0, 1.0))
	var shrink := 1.0 - smoothstep(1.25, 1.8, elapsed)
	var damp := exp(-0.7 * delta)
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	for index in fragments.size():
		var fragment := fragments[index]
		if elapsed < fragment["delay"]:
			continue
		fragment["released"] = true
		var piece := fragment["node"] as MeshInstance3D
		var velocity: Vector3 = fragment["velocity"]
		velocity.y -= 6.5 * delta
		var from := piece.global_position
		var to := from + velocity * delta
		if space != null and (index & 3) == 0 and not fragment["bounced"] and ((index >> 2) + _step) % 2 == 0:
			_ray_query.from = from
			_ray_query.to = to
			var hit := space.intersect_ray(_ray_query)
			if not hit.is_empty():
				to = hit.position + hit.normal * 0.015
				if hit.normal.y > 0.5:
					_floor_y = hit.position.y + 0.015
				velocity = velocity.bounce(hit.normal) * 0.22
				fragment["bounced"] = true
		elif to.y < _floor_y:
			to.y = _floor_y
			velocity.y = absf(velocity.y) * 0.22
			velocity.x *= 0.22
			velocity.z *= 0.22
			fragment["bounced"] = true
		piece.global_position = to
		piece.rotate_x(fragment["spin"].x * delta)
		piece.rotate_y(fragment["spin"].y * delta)
		fragment["velocity"] = velocity * damp
		if shrink < 0.999:
			piece.scale = Vector3.ONE * shrink
	if elapsed >= 1.8:
		queue_free()
