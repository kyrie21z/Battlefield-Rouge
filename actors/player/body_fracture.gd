class_name BodyFracture
extends Node
## Fractures the original rig and its 56 authored shards. Derived render meshes
## only add facet-edge attributes; original GLB geometry/resources stay untouched.

const SHARDS := preload("res://assets/models/characters/red_crystal_enemy_shards.glb")
const CRYSTAL := preload("res://assets/materials/protagonist_crystal_material.tres")
const FRACTURE_SHADER := preload("res://actors/player/body_fracture.gdshader")
const SEAMS := preload("res://actors/player/crystal_seams.gd")
const GRIP_MESHES := preload("res://actors/player/protagonist_grip_meshes.gd")
const PART_BONE := {"head": "Head", "torso": "Spine", "hips": "Hips",
	"upper_arm_L": "LeftArm", "upper_arm_R": "RightArm", "forearm_L": "LeftForeArm",
	"forearm_R": "RightForeArm", "thigh_L": "LeftUpLeg", "thigh_R": "RightUpLeg",
	"shin_L": "LeftLeg", "shin_R": "RightLeg"}
const MATERIAL_PARAMETERS := ["base_color", "emission_color", "emission_strength",
	"rim_color", "rim_strength", "rim_power", "spec_color", "specular_amount",
	"roughness_value", "inner_glow"]

@export_range(0, 4) var fracture_level := 0
@export var enable_debug_keys := false
var follow_combat := true
var armed := true
var fracture_materials: Array[ShaderMaterial] = []
var fragments: Array[Dictionary] = []
var source_meshes: Dictionary = {}
var _model: Node3D
var _skeleton: Skeleton3D
var _age := 0.0
var _wrist_rest := Vector3.ZERO
var _left_hand_shard: MeshInstance3D
var _right_hand_shard: MeshInstance3D
var _hand_pose: StringName = &""
var _blade_weight := 0.0
var _last_fragment_frame := -1
var _bone_deltas: Dictionary[int, Transform3D] = {}


func _ready() -> void:
	if follow_combat:
		Events.sin_defeated.connect(set_fracture_level)


func _exit_tree() -> void:
	if is_instance_valid(_skeleton) and _skeleton.skeleton_updated.is_connected(_update_pose):
		_skeleton.skeleton_updated.disconnect(_update_pose)
	if Events.sin_defeated.is_connected(set_fracture_level):
		Events.sin_defeated.disconnect(set_fracture_level)


func setup(model: Node3D, skeleton: Skeleton3D) -> void:
	assert(_model == null, "BodyFracture.setup must be called once")
	_model = model
	_skeleton = skeleton
	_wrist_rest = skeleton.get_bone_global_rest(skeleton.find_bone("LeftHand")).origin
	for node in model.find_children("GEO_m_*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var part := String(mesh.name).trim_prefix("GEO_m_")
		if not PART_BONE.has(part):
			continue
		var material := _make_material(part)
		source_meshes[part] = {"node": mesh, "material": material,
			"bone": skeleton.find_bone(PART_BONE[part]), "visible": mesh.visible,
			"original_mesh": mesh.mesh, "seam_mesh": null,
			"seam_cache": {},
			"original_material": mesh.material_override, "original_overlay": mesh.material_overlay}
	_build_fragments()
	_skeleton.skeleton_updated.connect(_update_pose)
	set_fracture_level(fracture_level)


func _ensure_body_seam(entry: Dictionary) -> ArrayMesh:
	if entry.seam_mesh != null:
		return entry.seam_mesh as ArrayMesh
	var original := entry.original_mesh as ArrayMesh
	var cache: Dictionary = entry.seam_cache
	if not cache.has(original):
		cache[original] = SEAMS.with_seam_attributes(original)
	entry.seam_mesh = cache[original]
	return entry.seam_mesh as ArrayMesh


func _ensure_fragment_seam(fragment: Dictionary) -> void:
	var piece := fragment.node as MeshInstance3D
	if fragment.is_hand:
		var variant: Dictionary = fragment.armed_variant if armed else fragment.relaxed_variant
		if variant.seam_mesh == null:
			variant.seam_mesh = SEAMS.with_seam_attributes(variant.mesh)
		piece.mesh = variant.seam_mesh
		return
	if fragment.seam_mesh == null:
		fragment.seam_mesh = SEAMS.with_seam_attributes(fragment.original_mesh)
	piece.mesh = fragment.seam_mesh


func set_fracture_level(level: int) -> void:
	fracture_level = clampi(level, 0, 4)
	set_process(fracture_level >= 3)
	for material in fracture_materials:
		material.set_shader_parameter("fracture_level", fracture_level)
	for part: String in source_meshes:
		var entry: Dictionary = source_meshes[part]
		var mesh := entry.node as MeshInstance3D
		if not is_instance_valid(mesh) or not mesh.is_inside_tree():
			continue
		mesh.visible = entry.visible and not _uses_fragments(part)
		if fracture_level == 0:
			mesh.mesh = entry.original_mesh
			mesh.material_override = entry.original_material
			mesh.material_overlay = entry.original_overlay
		else:
			mesh.mesh = _ensure_body_seam(entry)
			mesh.material_override = entry.material
			mesh.material_overlay = null
	if fracture_level < 3:
		for fragment in fragments:
			var piece := fragment.node as MeshInstance3D
			if is_instance_valid(piece):
				piece.visible = false
	else:
		for fragment in fragments:
			if _uses_fragments(fragment.part):
				_ensure_fragment_seam(fragment)
	_apply_grip()
	_update_pose()


func set_armed(enabled: bool) -> void:
	if armed == enabled:
		return
	armed = enabled
	if not is_instance_valid(_model) or not is_instance_valid(_skeleton):
		return
	for part in ["forearm_L", "forearm_R"]:
		if not source_meshes.has(part):
			continue
		var entry: Dictionary = source_meshes[part]
		var mesh := entry.node as MeshInstance3D
		if mesh.mesh != entry.original_mesh and mesh.mesh != entry.seam_mesh:
			entry.original_mesh = mesh.mesh
			entry.seam_mesh = null
			if fracture_level > 0:
				_ensure_body_seam(entry)
	for fragment in fragments:
		if not fragment.is_hand:
			continue
		var variant: Dictionary = fragment.armed_variant if armed else fragment.relaxed_variant
		fragment.rest = variant.rest
		fragment.original_mesh = variant.mesh
		if _uses_fragments(fragment.part):
			_ensure_fragment_seam(fragment)
		else:
			(fragment.node as MeshInstance3D).mesh = variant.mesh
	if not armed:
		_blade_weight = 0.0
		_hand_pose = &""
	set_fracture_level(fracture_level)


func set_blade_grip(weight: float, pose: StringName = &"") -> void:
	if is_equal_approx(_blade_weight, weight) and pose == _hand_pose:
		return
	_blade_weight = weight
	_hand_pose = pose
	_apply_grip()


func _apply_grip() -> void:
	# Swapping seam meshes resets blend weights. Keep the rigid shards in sync
	# with the skinned arms, including when a fracture changes mid-swing.
	for part in ["forearm_L", "forearm_R"]:
		if not source_meshes.has(part):
			continue
		var blade := _blade_weight if part == "forearm_L" else 0.0
		GRIP_MESHES.set_pose(source_meshes[part].node, _hand_pose, blade)
		var shard := _left_hand_shard if part == "forearm_L" else _right_hand_shard
		if is_instance_valid(shard):
			GRIP_MESHES.set_pose(shard, _hand_pose, blade)


func _unhandled_key_input(event: InputEvent) -> void:
	if not enable_debug_keys or not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
	if code >= KEY_0 and code <= KEY_4:
		set_fracture_level(code - KEY_0)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if fracture_level < 3:
		return
	_age += delta
	# Active rigs fire `skeleton_updated` every frame (which runs `_update_pose`
	# -> `_update_fragments_pose`). Only run from `_process` when the skeleton
	# did not emit `skeleton_updated` on the previous frame (e.g., paused portrait).
	var frame := Engine.get_process_frames()
	if _last_fragment_frame >= 0 and frame - _last_fragment_frame > 1:
		_update_fragments_pose()


func _uses_fragments(part: String) -> bool:
	# Keep the rigged torso (the library has only one torso piece) and head.
	if part == "torso" or part == "head":
		return false
	return fracture_level >= (3 if "arm" in part else 4)


func _update_pose() -> void:
	# The imported model can leave the tree before this sibling component when
	# a zone is replaced. Bone callbacks must stop before reading world poses.
	if not is_inside_tree() or not is_instance_valid(_skeleton) or not _skeleton.is_inside_tree():
		return
	if not is_instance_valid(_model) or not _model.is_inside_tree():
		return
	var skeleton_from_world := Transform3D.IDENTITY
	var have_inv := false
	for part: String in source_meshes:
		var entry: Dictionary = source_meshes[part]
		var mesh_node := entry.node as MeshInstance3D
		if not is_instance_valid(mesh_node) or not mesh_node.is_inside_tree():
			continue
		var active_mat := mesh_node.material_override as ShaderMaterial
		var custom_shader: bool = active_mat != null and active_mat != entry.material and active_mat != entry.original_material
		if fracture_level == 0 and not custom_shader:
			continue
		if not mesh_node.visible and not custom_shader:
			continue
		if not have_inv:
			skeleton_from_world = _skeleton.global_transform.affine_inverse()
			have_inv = true
		var rest := _skeleton.get_bone_global_rest(entry.bone)
		var pose := _skeleton.get_bone_global_pose(entry.bone)
		var rest_from_world := rest * pose.affine_inverse() * skeleton_from_world
		if fracture_level > 0:
			(entry.material as ShaderMaterial).set_shader_parameter("rest_from_world", rest_from_world)
		if custom_shader:
			active_mat.set_shader_parameter("rest_from_world", rest_from_world)
	if fracture_level >= 3:
		_update_fragments_pose()


func _update_fragments_pose() -> void:
	if not is_inside_tree() or not is_instance_valid(_skeleton) or not _skeleton.is_inside_tree():
		return
	if not is_instance_valid(_model) or not _model.is_inside_tree():
		return
	_last_fragment_frame = Engine.get_process_frames()
	_bone_deltas.clear()
	var skel_xform := _skeleton.global_transform
	var skel_basis := skel_xform.basis
	for fragment in fragments:
		var piece := fragment.node as MeshInstance3D
		if not is_instance_valid(piece) or not piece.is_inside_tree():
			continue
		var entry: Dictionary = source_meshes[fragment.part]
		var vis := bool(entry.visible) and _uses_fragments(fragment.part)
		if piece.visible != vis:
			piece.visible = vis
		if not vis:
			continue
		var bone: int = fragment.bone
		var delta: Transform3D
		if _bone_deltas.has(bone):
			delta = _bone_deltas[bone]
		else:
			delta = _skeleton.get_bone_global_pose(bone) * _skeleton.get_bone_global_rest(bone).affine_inverse()
			_bone_deltas[bone] = delta
		var rest: Transform3D = fragment.rest
		var posed := skel_xform * delta * rest
		var index: int = fragment.index
		var loose := index % 3 == 1 if fracture_level == 3 else index % 2 == 0
		if loose and not fragment.is_hand:
			var separation := 0.0025 if fracture_level == 3 else 0.0045
			var direction: Vector3 = fragment.float_dir
			posed.origin += (skel_basis * delta.basis * direction).normalized() * separation * (1.0 + 0.10 * sin(_age * 1.7 + index))
		piece.global_transform = posed
		(piece.material_override as ShaderMaterial).set_shader_parameter("rest_from_world",
			rest * posed.affine_inverse())


func _make_material(part: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FRACTURE_SHADER
	for parameter in MATERIAL_PARAMETERS:
		material.set_shader_parameter(parameter, CRYSTAL.get_shader_parameter(parameter))
	var kind := 1 if part == "forearm_L" else (2 if part == "torso" else (3 if "arm" in part else 0))
	material.set_shader_parameter("body_part", kind)
	material.set_shader_parameter("wrist_position", _wrist_rest)
	fracture_materials.append(material)
	return material


func _build_fragments() -> void:
	var library := SHARDS.instantiate() as Node3D
	for node in library.find_children("*", "MeshInstance3D", true, false):
		var source := node as MeshInstance3D
		var key := String(source.name).trim_prefix("SHARD_m_")
		var part := key.substr(0, key.rfind("_"))
		if not source_meshes.has(part):
			continue
		var piece := MeshInstance3D.new()
		piece.name = source.name
		piece.material_override = _make_material(part)
		piece.cast_shadow = (source_meshes[part].node as MeshInstance3D).cast_shadow
		piece.visible = false
		_model.add_child(piece)
		var bone: int = source_meshes[part].bone
		var rest := source.transform
		var mesh := source.mesh as ArrayMesh
		var is_hand := false
		var armed_variant := {}
		var relaxed_variant := {}
		if part == "forearm_L" or part == "forearm_R":
			var side := "Left" if part == "forearm_L" else "Right"
			var hand := _skeleton.find_bone(side + "Hand")
			var wrist := _skeleton.get_bone_global_rest(hand).origin
			# The distal palm shard uses the Blender hand when armed, and keeps
			# the original relaxed shard on the hand bone when unarmed.
			if absf(source.position.x) > absf(wrist.x):
				is_hand = true
				bone = hand
				if side == "Left":
					_left_hand_shard = piece
				else:
					_right_hand_shard = piece
				relaxed_variant = {"rest": rest, "mesh": mesh, "seam_mesh": null}
				armed_variant = {"rest": _skeleton.get_bone_global_rest(hand),
					"mesh": GRIP_MESHES.hand_mesh(side), "seam_mesh": null}
				var active := armed_variant if armed else relaxed_variant
				rest = active.rest
				mesh = active.mesh
		piece.mesh = mesh
		var float_dir := Vector3(signf(rest.origin.x) * 0.65, 0.18, -0.74).normalized()
		fragments.append({"node": piece, "part": part, "rest": rest,
			"original_mesh": mesh, "seam_mesh": null, "is_hand": is_hand,
			"armed_variant": armed_variant, "relaxed_variant": relaxed_variant,
			"bone": bone, "float_dir": float_dir,
			"index": int(key.get_slice("_", key.get_slice_count("_") - 1))})
	library.free()
