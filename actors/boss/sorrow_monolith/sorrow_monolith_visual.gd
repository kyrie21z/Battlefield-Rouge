class_name SorrowMonolithVisual
extends SorrowVisual
## The original skeleton remains the source of pooled death fragments.

const MINERAL := preload("res://actors/boss/sorrow_monolith/sorrow_monolith_mineral.gdshader")
const MEMBRANE := preload("res://actors/boss/sorrow_monolith/sorrow_monolith_membrane.gdshader")
const DIVE_DEPTH := 4.45
const DIVE_IN_TIME := 0.34
## Half-width, height, front, back of the portrait's transverse sections.
const FACE_SECTIONS := [
	Vector4(0.014, -0.290, -0.108, 0.046), Vector4(0.064, -0.265, -0.161, 0.082),
	Vector4(0.112, -0.222, -0.186, 0.129), Vector4(0.154, -0.172, -0.204, 0.163),
	Vector4(0.193, -0.098, -0.214, 0.194), Vector4(0.221, -0.021, -0.215, 0.213),
	Vector4(0.226, 0.064, -0.211, 0.223), Vector4(0.231, 0.134, -0.214, 0.231),
	Vector4(0.228, 0.214, -0.208, 0.228), Vector4(0.198, 0.287, -0.173, 0.205),
	Vector4(0.142, 0.348, -0.116, 0.154), Vector4(0.012, 0.384, 0.004, 0.030),
]
const BODY_SPINE := [
	Vector3(0, 3.51, 0.06), Vector3(0, 3.36, 0.015), Vector3(0, 3.16, 0.015),
	Vector3(-0.018, 2.94, 0.033), Vector3(-0.043, 2.67, 0.053), Vector3(-0.018, 2.37, 0.08),
	Vector3(0.035, 2.10, 0.14), Vector3(0.045, 1.83, 0.21), Vector3(0.015, 1.53, 0.28),
	Vector3(0.041, 1.22, 0.35), Vector3(0.19, 0.91, 0.44), Vector3(0.45, 0.63, 0.56),
	Vector3(0.84, 0.47, 0.65), Vector3(1.26, 0.41, 0.73), Vector3(1.67, 0.44, 0.76),
	Vector3(2.05, 0.55, 0.74), Vector3(2.32, 0.77, 0.69), Vector3(2.49, 1.03, 0.65), Vector3(2.56, 1.27, 0.60),
]
const BODY_PROFILE := [
	Vector2(0.06, 0.075), Vector2(0.25, 0.21), Vector2(0.63, 0.31),
	Vector2(0.66, 0.38), Vector2(0.53, 0.347), Vector2(0.39, 0.285),
	Vector2(0.40, 0.30), Vector2(0.54, 0.36), Vector2(0.57, 0.41),
	Vector2(0.54, 0.40), Vector2(0.49, 0.375), Vector2(0.44, 0.34),
	Vector2(0.38, 0.30), Vector2(0.32, 0.25), Vector2(0.26, 0.20),
	Vector2(0.20, 0.16), Vector2(0.145, 0.115), Vector2(0.096, 0.081), Vector2(0.045, 0.05),
]
var _form: Node3D
var _body: MeshInstance3D
var _head: Node3D
var _veil: Array[Node3D] = []
var _tail_fan: Node3D
var _arms: Array[MeshInstance3D] = []
var _forearms: Array[MeshInstance3D] = []
var _hands: Array[Node3D] = []
var _water_arcs: Array[Node3D] = []
var _minerals: Array[ShaderMaterial] = []
var _membranes: Array[ShaderMaterial] = []
var _navy: ShaderMaterial
var _blue: ShaderMaterial
var _seaglass: ShaderMaterial
var _pearl: ShaderMaterial
var _veil_material: ShaderMaterial
var _stream: ShaderMaterial
var _gem: ArrayMesh
var _arm_mesh: ArrayMesh
var _charge := 0.0
var _waterline := 0.14
var _clipped := false

func _build() -> void:
	if _built:
		return
	kind = 2
	super._build()
	model.scale = Vector3.ONE * 2.95
	model.hide()
	_outfit.hide()
	drops.hide()
	_form = _pivot(self, "MourningFigure")
	_navy = _material_variant(MINERAL, Color(0.056, 0.153, 0.335), true)
	_blue = _material_variant(MINERAL, Color(0.132, 0.296, 0.482), true)
	_seaglass = _material_variant(MINERAL, Color(0.049, 0.169, 0.347), true)
	_seaglass.set_shader_parameter("animate_tail", true)
	_pearl = _material_variant(MINERAL, Color(0.54, 0.63, 0.72), false)
	_veil_material = _material_variant(MEMBRANE, Color(0.42, 0.55, 0.74), false)
	_stream = _material_variant(MEMBRANE, Color(0.33, 0.71, 0.92), true)
	_gem = _sweep(
		[Vector3(0, 0.5, 0), Vector3(0, 0.24, 0), Vector3(0, -0.06, 0), Vector3(0, -0.5, 0)],
		[Vector2(0.015, 0.02), Vector2(0.75, 0.61), Vector2(1.0, 0.8), Vector2(0.018, 0.02)], 6)
	_arm_mesh = _sweep(
		[Vector3(0, 0.58, 0), Vector3(0, 0.42, -0.025), Vector3(0, 0.16, -0.038),
		 Vector3(0, -0.14, -0.025), Vector3(0, -0.44, 0.015), Vector3(0, -0.56, 0.028)],
		[Vector2(0.28, 0.33), Vector2(0.84, 0.81), Vector2(1.0, 0.86),
		 Vector2(0.77, 0.72), Vector2(0.49, 0.54), Vector2(0.24, 0.30)], 10)
	_build_body()
	_build_face()
	_build_limbs()
	_build_water()
	_pose_limbs(0.0, 0.0, 0.0)
	_pose_fin(0.0)

func _build_body() -> void:
	_body = _part(_form, _sweep(BODY_SPINE, BODY_PROFILE, 16), _seaglass)
	_body.name = "ContinuousCrystalBody"
	_part(_form, _arm_mesh, _navy, Vector3(0, 3.39, -0.015), Vector3(0.18, 0.43, 0.20))
	var seam := _material_variant(MINERAL, Color(0.48, 0.48, 0.65), true)
	var inlay := _part(_form, _gem, seam, Vector3(0, 2.90, -0.385), Vector3(0.078, 0.23, 0.072))
	inlay.rotation.z = -0.12
	for side in [-1.0, 1.0]:
		var collar := [
			Vector3(0, 2.89, -0.366), Vector3(0.13 * side, 3.04, -0.355),
			Vector3(0.30 * side, 3.17, -0.306), Vector3(0.46 * side, 3.25, -0.236),
			Vector3(0.56 * side, 3.26, -0.170), Vector3(0.66 * side, 3.17, -0.107),
		]
		_part(_form, _band(collar, [0.013, 0.032, 0.052, 0.075, 0.072, 0.018]), _pearl)
		_part(_form, _band([
			Vector3(0.52 * side, 3.16, 0.03), Vector3(0.53 * side, 3.06, -0.12),
			Vector3(0.58 * side, 2.97, -0.168), Vector3(0.70 * side, 2.91, -0.13),
		], [0.06, 0.14, 0.12, 0.014]), _blue)

	_tail_fan = _pivot(_form, "DividedTailFin")
	var fin_material := _material_variant(MEMBRANE, Color(0.32, 0.50, 0.72), false)
	fin_material.set_shader_parameter("membrane_density", 1.46)
	_part(_tail_fan, _membrane_mesh([
		[Vector3(-0.035, -0.15, 0.025), Vector3(0.10, -0.06, 0)],
		[Vector3(-0.28, 0.08, -0.042), Vector3(0.091, 0.30, 0.13)],
		[Vector3(-0.60, 0.44, -0.14), Vector3(0.055, 0.55, 0.23)],
		[Vector3(-0.73, 0.91, -0.12), Vector3(-0.31, 0.82, 0.18)],
		[Vector3(-0.59, 1.30, 0.12), Vector3(-0.58, 1.28, 0.13)],
	]), fin_material)
	_part(_tail_fan, _membrane_mesh([
		[Vector3(-0.03, -0.16, 0.019), Vector3(0.13, -0.10, -0.02)],
		[Vector3(0.09, 0.23, 0.11), Vector3(0.48, 0.10, -0.12)],
		[Vector3(0.26, 0.49, 0.26), Vector3(0.65, 0.06, -0.17)],
		[Vector3(0.52, 0.52, 0.29), Vector3(0.88, 0.10, -0.08)],
		[Vector3(1.06, 0.32, 0.14), Vector3(1.07, 0.31, 0.14)],
	]), fin_material)
	_part(_tail_fan, _band([Vector3(-0.015,-0.22,0), Vector3(-0.24,0.32,0.04), Vector3(-0.53,0.81,0.06), Vector3(-0.58,1.29,0.14)],
		[0.051,0.027,0.012,0.003]), _blue)
	_part(_tail_fan, _band([Vector3(0.02,-0.14,0), Vector3(0.32,0.23,0.09), Vector3(0.69,0.26,0.12), Vector3(1.065,0.32,0.14)],
		[0.051,0.025,0.012,0.003]), _blue)

func _build_face() -> void:
	_head = _pivot(_form, "DowncastFace", Vector3(0, 3.65, -0.18))
	var porcelain := _material_variant(MINERAL, Color(0.49, 0.51, 0.59), false)
	porcelain.set_shader_parameter("polished_portrait", true)
	var lash := _material_variant(MINERAL, Color(0.11, 0.12, 0.178), false)
	var brow := _material_variant(MINERAL, Color(0.31, 0.34, 0.43), false)
	var lip := _material_variant(MINERAL, Color(0.46, 0.36, 0.45), false)
	lip.set_shader_parameter("portrait_lips", true)
	var tear := _material_variant(MINERAL, Color(0.41, 0.61, 0.70), false)
	_part(_head, _portrait_mesh(), porcelain).name = "SculptedPortrait"
	for side in [-1.0, 1.0]:
		var eyelid := PackedVector2Array()
		var lash_widths := PackedFloat32Array()
		for i in 13:
			var t := float(i) / 12.0
			eyelid.append(Vector2(lerpf(0.049, 0.198, t), lerpf(0.073, 0.082, t) - 0.023 * sin(PI * t)))
			lash_widths.append(0.0005 + pow(maxf(0.0, sin(PI * t)), 0.85) * (0.0019 + 0.0022 * t))
		_part(_head, _portrait_ribbon(eyelid, lash_widths, side, 0.008), lash)
		_part(_head, _portrait_ribbon([Vector2(0.174, 0.069), Vector2(0.190, 0.077),
			Vector2(0.204, 0.092)], [0.0020, 0.0015, 0.0002], side, 0.008), lash)
		_part(_head, _portrait_ribbon([Vector2(0.056, 0.132), Vector2(0.089, 0.140),
			Vector2(0.125, 0.137), Vector2(0.160, 0.124), Vector2(0.191, 0.106)],
			[0.001, 0.006, 0.005, 0.003, 0.0005], side, 0.006), brow)
		_part(_head, _portrait_ribbon([Vector2(0.103, 0.033), Vector2(0.107, -0.005),
			Vector2(0.116, -0.049), Vector2(0.120, -0.082)],
			[0.001, 0.002, 0.0017, 0.0005], side), tear)
		_build_veil(side)
	_part(_head, _portrait_lips(), lip)
	_build_crystal_crest()

func _build_crystal_crest() -> void:
	# The crown stays behind the brows and folds into the longer side veils.
	var strands := [
		[Vector3(-0.37, -0.25, 0.21), Vector3(-0.29, 0.12, 0.062),
		 Vector3(-0.17, 0.28, -0.049), Vector3(-0.03, 0.34, -0.065),
		 Vector3(0.12, 0.38, 0.03), Vector3(0.17, 0.28, 0.19)],
		[Vector3(-0.12, 0.224, -0.177), Vector3(0.012, 0.29, -0.174),
		 Vector3(0.11, 0.35, -0.113), Vector3(0.19, 0.33, -0.055),
		 Vector3(0.24, 0.23, 0.062), Vector3(0.31, -0.12, 0.17)],
		[Vector3(0.174, 0.147, -0.140), Vector3(0.206, 0.245, -0.099),
		 Vector3(0.26, 0.257, -0.02), Vector3(0.28, 0.195, 0.075),
		 Vector3(0.30, 0.07, 0.13), Vector3(0.37, -0.23, 0.17)],
	]
	var strand_profile := [Vector2(0.006, 0.007), Vector2(0.054, 0.036), Vector2(0.072, 0.045),
		Vector2(0.065, 0.040), Vector2(0.042, 0.028), Vector2(0.006, 0.007)]
	for i in strands.size():
		var strand: Array = strands[i]
		var spine: Array[Vector3] = []
		var profile: Array[Vector2] = []
		for step in (strand.size() - 1) * 4 + 1:
			var index := mini(floori(step / 4.0), strand.size() - 2)
			var blend := step / 4.0 - index
			spine.append(_curve_point(strand, index, blend))
			profile.append(strand_profile[index].lerp(strand_profile[index + 1], blend))
		var crest := _part(_head, _sweep(spine, profile, 9, true), _blue if i == 1 else _navy)
		crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_veil(side: float) -> void:
	var panel := _pivot(_head, "MourningVeil", Vector3(0.18 * side, 0.27, 0.035))
	var reach := 1.44 if side < 0 else 1.05
	var rows := [
		[Vector3(-0.17 * side, 0.047, 0), Vector3(0.10 * side, 0.04, -0.053)],
		[Vector3(-0.08 * side, -0.14, 0.14), Vector3(0.285 * side, -0.10, -0.055)],
		[Vector3(0.01 * side, -0.32 * reach, 0.39), Vector3(0.58 * side, -0.32 * reach, 0.065)],
		[Vector3(0.10 * side, -0.60 * reach, 0.52), Vector3(0.79 * side, -0.55 * reach, 0.199)],
		[Vector3(0.04 * side, -0.94 * reach, 0.67), Vector3(0.75 * side, -0.82 * reach, 0.39)],
		[Vector3(0.17 * side, -1.24 * reach, 0.76), Vector3(0.48 * side, -1.11 * reach, 0.56)],
		[Vector3(0.38 * side, -1.58 * reach, 0.91), Vector3(0.389 * side, -1.565 * reach, 0.89)],
	]
	_part(panel, _membrane_mesh(rows), _veil_material)
	var outer_rows: Array = rows.duplicate(true)
	for row in outer_rows:
		row[0] = row[0] + Vector3(-0.065 * side, 0.04, 0.08)
		row[1] = row[1] + Vector3(0.088 * side, 0.12, 0.14)
	_part(panel, _membrane_mesh(outer_rows), _veil_material)
	_veil.append(panel)

func _build_limbs() -> void:
	for side in [-1.0, 1.0]:
		_arms.append(_part(_form, _arm_mesh, _blue))
		_forearms.append(_part(_form, _arm_mesh, _pearl))
		var hand := _pivot(_form, "Waterhand")
		_part(hand, _arm_mesh, _pearl, Vector3(0, -0.067, 0), Vector3(0.115, 0.225, 0.061))
		for i in 4:
			var finger := _part(hand, _arm_mesh, _pearl, Vector3((i - 1.5) * 0.051, -0.212, -0.015),
				Vector3(0.025, 0.182 - absf(i - 1.5) * 0.025, 0.026))
			finger.rotation = Vector3(0.27, 0, (i - 1.5) * 0.069)
		var thumb := _part(hand, _arm_mesh, _pearl, Vector3(0.107 * side, -0.113, -0.028), Vector3(0.031, 0.17, 0.035))
		thumb.rotation = Vector3(0.38, 0, side * 0.46)
		_hands.append(hand)

func _build_water() -> void:
	var ribbon := _sweep([
		Vector3(1.68, 0.012, -0.77), Vector3(1.83, 0.16, -0.91), Vector3(1.82, 0.54, -1.11),
		Vector3(1.63, 1.01, -1.29), Vector3(1.27, 1.57, -1.43), Vector3(0.825, 1.84, -1.39),
		Vector3(0.53, 1.91, -1.28), Vector3(0.29, 1.83, -1.27), Vector3(0.16, 1.80, -1.21),
	], [Vector2(0.11,0.07),Vector2(0.12,0.075),Vector2(0.095,0.055),Vector2(0.078,0.047),
		Vector2(0.067,0.037),Vector2(0.058,0.032),Vector2(0.05,0.028),Vector2(0.04,0.023),Vector2(0.012,0.01)], 8)
	for side in [-1.0, 1.0]:
		var swirls := _pivot(_form, "DrawnWater")
		_part(swirls, ribbon, _stream, Vector3.ZERO, Vector3(side, 1.0, 1.0))
		_part(swirls, ribbon, _stream, Vector3(0.10 * side, 0.055, 0.18), Vector3(side * 0.75, 0.96, 0.93))
		for arc in swirls.get_children():
			(arc as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		swirls.hide()
		_water_arcs.append(swirls)

func _process(delta: float) -> void:
	if _dead or get_tree().paused:
		return
	super._process(delta)
	var boss := get_parent() as SorrowMonolith
	var step := delta * boss.boon_time_scale if not boss.boon_stunned else 0.0
	var diving := smoothstep(0.0, DIVE_IN_TIME, SorrowMonolith.SUBMERGE_TIME - boss.submerge_left) if submerged else 0.0
	var surfacing := boss.emergence_depth()
	var swim := maxf(diving, surfacing / DIVE_DEPTH)
	var depth := diving * DIVE_DEPTH if submerged else surfacing
	_form.position.y = -depth
	model.position.y = -0.36 - depth
	var cut_off := submerged or surfacing > 0.0
	_form.visible = not submerged or diving < 0.999
	_sync_waterline(cut_off, boss.water_surface_y())
	_pose_fin(swim)
	_head.rotation = Vector3(-0.35 + sin(_time * 1.3) * 0.025 - 0.23 * swim, -0.11, -0.11)
	_veil[0].rotation = Vector3(0.049 * sin(_time * 1.2), -0.09 + 0.44 * swim, 0.055 * sin(_time * 1.7))
	_veil[1].rotation = Vector3(-0.036 * sin(_time * 1.7), 0.106 - 0.41 * swim, -0.061 * sin(_time * 1.5))
	var warning := boss.action == 1 and boss.warnings_enabled
	var release := boss.action == 2
	var pose := 1.0 if warning else clampf(boss.action_left / SorrowMonolith.ACTIVE, 0.0, 1.0) if release else 0.0
	_charge = move_toward(_charge, pose * (1.0 - swim), step * 4.8)
	var water_move := boss.move_kind in [SorrowMonolith.Move.RAIN, SorrowMonolith.Move.TIDE, SorrowMonolith.Move.VORTEX]
	var slap := _charge if boss.move_kind == SorrowMonolith.Move.SLAP else 0.0
	var lift := _charge * 0.26 if boss.move_kind == SorrowMonolith.Move.RAIN else 0.0
	_pose_limbs(_charge, lift, slap)
	for i in _water_arcs.size():
		var arc := _water_arcs[i]
		arc.visible = water_move and (warning or release) and _charge > 0.33 and swim < 0.16
		var surface := _waterline - global_position.y
		arc.position.y = surface + 0.028
		arc.scale = Vector3(0.82 + _charge * 0.18, maxf(0.11, (_hands[i].position.y - surface - 0.24) / 1.83), 0.94)
		arc.rotation.y = sin(_time * 1.86 + i * PI) * 0.09
	_seaglass.set_shader_parameter("cast_light", _charge * 0.15)

func _sync_waterline(cut_off: bool, surface: float) -> void:
	if cut_off == _clipped and is_equal_approx(_waterline, surface):
		return
	_waterline = surface
	_clipped = cut_off
	for material in _minerals + _membranes:
		material.set_shader_parameter("clip_to_surface", cut_off)
		material.set_shader_parameter("waterline_y", surface)

func _pose_fin(swim: float) -> void:
	var time := _time * (1.38 + 2.9 * swim)
	var strength := 0.095 + swim * 0.31
	var shift := Vector3(sin(time - 3.0), cos(time - 3.0) * 0.38, sin(time - 2.0) * 0.59) * strength
	_tail_fan.position = BODY_SPINE.back() + shift
	_tail_fan.rotation = Vector3(-0.11 + 0.09 * sin(time), -0.23 + 0.17 * sin(time - 2.8), -0.28 + 0.14 * swim)
	_seaglass.set_shader_parameter("tail_time", time)
	_seaglass.set_shader_parameter("tail_strength", strength)
	_veil_material.set_shader_parameter("motion_time", _time)
	_stream.set_shader_parameter("motion_time", _time)

func _pose_limbs(charge: float, lift: float, slap: float) -> void:
	for i in _hands.size():
		var side := -1.0 if i == 0 else 1.0
		var swing := 0.56 * slap if i == 1 else 0.0
		var shoulder := Vector3(0.563 * side, 3.16, -0.032)
		var elbow := Vector3(lerpf(0.65, 0.77, charge) * side, 2.53 + lift * 0.48, -0.132 - charge * 0.36)
		var wrist := Vector3(lerpf(0.63, 0.25, charge) * side, 1.92 + charge * 0.41 + lift, -0.255 - charge * 0.90 - swing)
		_place_limb(_arms[i], shoulder, elbow, 0.177, 0.171)
		_place_limb(_forearms[i], elbow, wrist, 0.104, 0.098)
		var hand := _hands[i]
		hand.position = wrist
		hand.rotation = Vector3(-0.14 + charge * 1.26, side * charge * 0.31, -side * 0.29 * charge)

func _place_limb(part: MeshInstance3D, a: Vector3, b: Vector3, width: float, lengthwise_depth: float) -> void:
	part.position = (a + b) * 0.5
	part.quaternion = Quaternion(Vector3.UP, b.direction_to(a))
	part.scale = Vector3(width, a.distance_to(b) * 0.98 + 0.075, lengthwise_depth)

func die(point := Vector3.INF, direction := Vector3.FORWARD) -> void:
	super.die(point, direction)
	_form.hide()

func _material_variant(shader: Shader, tint: Color, feature: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("tint", tint)
	if shader == MINERAL:
		material.set_shader_parameter("crystalline", feature)
		_minerals.append(material)
	else:
		material.set_shader_parameter("flowing_water", feature)
		_membranes.append(material)
	return material

func _pivot(parent: Node3D, label: String, at := Vector3.ZERO) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = label
	pivot.position = at
	parent.add_child(pivot)
	return pivot

func _part(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.scale = size
	parent.add_child(part)
	return part

func _sweep(centers: Array, profile: Array, sides: int, smooth := false) -> ArrayMesh:
	# A shared cross-section on every ring joins the entire shell without gaps.
	var rings: Array[PackedVector3Array] = []
	var surface := _surface_tool()
	if smooth:
		surface.set_smooth_group(0)
	for row in centers.size():
		var center: Vector3 = centers[row]
		var axis: Vector3 = (centers[mini(row + 1, centers.size() - 1)] - centers[maxi(row - 1, 0)]).normalized()
		var lateral := Vector3.BACK.cross(axis).normalized()
		var fore := axis.cross(lateral)
		var dimensions: Vector2 = profile[row]
		var ring := PackedVector3Array()
		var bias := 0.0 if smooth else (0.09 if row % 2 == 1 else -0.05)
		for side in sides:
			var angle := TAU * side / sides + bias
			var cut := 1.0 if smooth else 1.0 + 0.027 * sin(angle * 4.0 + row * 1.47)
			ring.append(center + (lateral * cos(angle) * dimensions.x + fore * sin(angle) * dimensions.y) * cut)
		rings.append(ring)
	var rows := float(rings.size() - 1)
	for row in rings.size() - 1:
		for side in sides:
			var next := (side + 1) % sides
			var a := rings[row][side]
			var b := rings[row + 1][side]
			var c := rings[row + 1][next]
			var d := rings[row][next]
			var uv := Vector2(float(row) / rows, float(side) / sides)
			var uv_next := Vector2(float(row + 1) / rows, float(side + 1) / sides)
			var value := 1.0 if smooth else 0.92 + 0.08 * sin(row * 3.73 + side * 2.1)
			if (row + side) % 2 == 0:
				_face_triangle(surface, a, b, c, uv, Vector2(uv_next.x, uv.y), uv_next, value)
				_face_triangle(surface, a, c, d, uv, uv_next, Vector2(uv.x, uv_next.y), 1.0 - (1.0 - value) * 0.55)
			else:
				_face_triangle(surface, a, b, d, uv, Vector2(uv_next.x, uv.y), Vector2(uv.x, uv_next.y), value)
				_face_triangle(surface, b, c, d, Vector2(uv_next.x, uv.y), uv_next, Vector2(uv.x, uv_next.y), 1.0 - (1.0 - value) * 0.55)
	surface.generate_normals()
	return surface.commit()

func _portrait_mesh() -> ArrayMesh:
	const RINGS := 48
	const SIDES := 64
	var surface := _surface_tool()
	surface.set_smooth_group(0)
	var rings: Array[PackedVector3Array] = []
	var bottom: float = FACE_SECTIONS.front().y
	var top: float = FACE_SECTIONS.back().y
	for row in RINGS + 1:
		var y := lerpf(bottom, top, float(row) / RINGS)
		var section := _portrait_section(y)
		var ring := PackedVector3Array()
		for cell in SIDES:
			var angle := TAU * cell / SIDES
			ring.append(_portrait_point(section, y, angle))
		rings.append(ring)
	for row in RINGS:
		for cell in SIDES:
			var next := (cell + 1) % SIDES
			var a := rings[row][cell]
			var b := rings[row][next]
			var c := rings[row + 1][next]
			var d := rings[row + 1][cell]
			_face_triangle(surface, a, b, c)
			_face_triangle(surface, a, c, d)
	for cell in SIDES:
		var next := (cell + 1) % SIDES
		_face_triangle(surface, Vector3(0, bottom - 0.006, -0.024), rings[0][next], rings[0][cell])
		_face_triangle(surface, Vector3(0, top + 0.005, 0.017), rings[RINGS][cell], rings[RINGS][next])
	surface.generate_normals()
	surface.index()
	return surface.commit()

func _portrait_section(y: float) -> Vector4:
	var end := FACE_SECTIONS.size() - 1
	var index := 0
	while index < end - 1 and y > FACE_SECTIONS[index + 1].y:
		index += 1
	var a: Vector4 = FACE_SECTIONS[index]
	var b: Vector4 = FACE_SECTIONS[index + 1]
	var previous: Vector4 = FACE_SECTIONS[maxi(index - 1, 0)]
	var next: Vector4 = FACE_SECTIONS[mini(index + 2, end)]
	var t := clampf(inverse_lerp(a.y, b.y, y), 0.0, 1.0)
	var span := b.y - a.y
	var slope_a := (b - previous) / (b.y - previous.y)
	var slope_b := (next - a) / (next.y - a.y)
	return a.lerp(b, t * t * (3.0 - 2.0 * t)) + (slope_a * (1.0 - t) - slope_b * t) * span * t * (1.0 - t)

func _portrait_point(section: Vector4, y: float, angle: float) -> Vector3:
	var x := section.x * sin(angle)
	var fore := cos(angle)
	var z := lerpf(section.w, section.z, (fore + 1.0) * 0.5)
	var ax := absf(x)
	# Positive relief hollows the lids. The other forms project from the oval.
	var relief := 0.019 * _portrait_blend(ax - 0.117, y - 0.077, 0.064, 0.043)
	relief -= 0.036 * _portrait_blend(x, y - 0.065, 0.037, 0.123)
	relief -= 0.067 * _portrait_blend(x, y + 0.026, 0.043, 0.041)
	relief -= 0.025 * _portrait_blend(ax - 0.031, y + 0.045, 0.022, 0.022)
	relief -= 0.024 * _portrait_blend(ax - 0.146, y + 0.030, 0.063, 0.047)
	relief -= 0.026 * _portrait_blend(x, y + 0.143, 0.070, 0.035)
	return Vector3(x, y, z + relief * smoothstep(0.10, 0.73, fore))

func _portrait_blend(x: float, y: float, width: float, height: float) -> float:
	return exp(-pow(x / width, 2.0) - pow(y / height, 2.0))

func _portrait_front(point: Vector2, offset: float) -> Vector3:
	var row := _portrait_section(point.y)
	var angle := asin(clampf(point.x / row.x, -0.998, 0.998))
	return _portrait_point(row, point.y, angle) + Vector3.FORWARD * offset

func _portrait_lips() -> ArrayMesh:
	var surface := _surface_tool()
	surface.set_smooth_group(0)
	for i in 24:
		var u := float(i) / 24.0
		var v := float(i + 1) / 24.0
		var a := _portrait_front(_lip_edge(u, false), 0.006)
		var b := _portrait_front(_lip_edge(v, false), 0.006)
		var c := _portrait_front(_lip_edge(v, true), 0.006)
		var d := _portrait_front(_lip_edge(u, true), 0.006)
		_face_triangle(surface, a, b, c, Vector2(u, 1), Vector2(v, 1), Vector2(v, 0))
		_face_triangle(surface, a, c, d, Vector2(u, 1), Vector2(v, 0), Vector2(u, 0))
	surface.generate_normals()
	return surface.commit()

func _lip_edge(t: float, upper: bool) -> Vector2:
	var width := pow(maxf(0.0, sin(PI * t)), 0.85)
	var bow := cos((t - 0.30) * TAU * 2.3)
	var center := -0.151 + width * 0.011
	var lip_height := 0.006 + 0.0035 * bow if upper else -0.017
	return Vector2(lerpf(-0.065, 0.065, t), center + lip_height * width)

func _portrait_ribbon(points, widths, side := 1.0, offset := 0.004) -> ArrayMesh:
	var surface := _surface_tool()
	surface.set_smooth_group(0)
	for i in points.size() - 1:
		for segment in 4:
			var t := segment / 4.0
			var u := (segment + 1) / 4.0
			var start: Vector2 = points[i]
			var end: Vector2 = points[i + 1]
			var a := start.lerp(end, t) * Vector2(side, 1.0)
			var b := start.lerp(end, u) * Vector2(side, 1.0)
			var spread_a := Vector2(0.0, lerpf(widths[i], widths[i + 1], t))
			var spread_b := Vector2(0.0, lerpf(widths[i], widths[i + 1], u))
			var top_a := _portrait_front(a + spread_a, offset)
			var bottom_a := _portrait_front(a - spread_a, offset)
			var top_b := _portrait_front(b + spread_b, offset)
			var bottom_b := _portrait_front(b - spread_b, offset)
			if side > 0.0:
				_face_triangle(surface, top_a, bottom_b, top_b)
				_face_triangle(surface, top_a, bottom_a, bottom_b)
			else:
				_face_triangle(surface, top_a, top_b, bottom_b)
				_face_triangle(surface, top_a, bottom_b, bottom_a)
	surface.generate_normals()
	return surface.commit()

func _membrane_mesh(rows: Array) -> ArrayMesh:
	var surface := _surface_tool()
	surface.set_smooth_group(0)
	var height_steps := (rows.size() - 1) * 4
	for row in height_steps:
		for column in 10:
			var left := float(column) / 10.0
			var right := float(column + 1) / 10.0
			var start := float(row) / height_steps
			var end := float(row + 1) / height_steps
			var a := _fold(rows, left, start)
			var b := _fold(rows, right, start)
			var c := _fold(rows, right, end)
			var d := _fold(rows, left, end)
			_face_triangle(surface, a, c, b, Vector2(left,start), Vector2(right,end), Vector2(right,start))
			_face_triangle(surface, a, d, c, Vector2(left,start), Vector2(left,end), Vector2(right,end))
	surface.generate_normals()
	surface.index()
	return surface.commit()

func _fold(rows: Array, across: float, down: float) -> Vector3:
	var last := rows.size() - 1
	var row := mini(floori(down * last), last - 1)
	var blend := down * last - row
	var a: Vector3 = rows[row][0].lerp(rows[row][1], across)
	var b: Vector3 = rows[row + 1][0].lerp(rows[row + 1][1], across)
	var before: Vector3 = rows[maxi(row - 1, 0)][0].lerp(rows[maxi(row - 1, 0)][1], across)
	var after: Vector3 = rows[mini(row + 2, last)][0].lerp(rows[mini(row + 2, last)][1], across)
	var pleat := sin(across * TAU * 1.65 + down * 2.1) * sin(across * PI)
	return a.cubic_interpolate(b, before, after, blend) + Vector3.BACK * pleat * sin(down * PI) * 0.12

func _band(points: Array, widths: Array) -> ArrayMesh:
	var surface := _surface_tool()
	var upper := PackedVector3Array()
	var lower := PackedVector3Array()
	for step in (points.size() - 1) * 4 + 1:
		var i := mini(floori(step / 4.0), points.size() - 2)
		var t := step / 4.0 - i
		var center := _curve_point(points, i, t)
		var tangent := _curve_point(points, i, t + 0.001) - _curve_point(points, i, t - 0.001)
		var offset := tangent.cross(Vector3.BACK).normalized() * lerpf(widths[i], widths[i + 1], t)
		upper.append(center + offset)
		lower.append(center - offset)
	for i in upper.size() - 1:
		_face_triangle(surface, upper[i], lower[i + 1], upper[i + 1])
		_face_triangle(surface, upper[i], lower[i], lower[i + 1])
		_face_triangle(surface, upper[i], upper[i + 1], lower[i + 1])
		_face_triangle(surface, upper[i], lower[i + 1], lower[i])
	surface.generate_normals()
	return surface.commit()

func _curve_point(points: Array, index: int, weight: float) -> Vector3:
	var a: Vector3 = points[index]
	var b: Vector3 = points[index + 1]
	var before: Vector3 = points[maxi(index - 1, 0)]
	var after: Vector3 = points[mini(index + 2, points.size() - 1)]
	return a.cubic_interpolate(b, before, after, weight)

func _surface_tool() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	return surface

func _face_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		uv_a := Vector2.ZERO, uv_b := Vector2.ZERO, uv_c := Vector2.ZERO, shade := 1.0) -> void:
	surface.set_color(Color(shade, shade, shade))
	surface.set_uv(uv_a)
	surface.add_vertex(a)
	surface.set_uv(uv_b)
	surface.add_vertex(b)
	surface.set_uv(uv_c)
	surface.add_vertex(c)
