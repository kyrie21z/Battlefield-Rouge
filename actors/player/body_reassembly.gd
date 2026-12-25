class_name BodyReassembly
extends Node3D
## Physically releases the same authored 56 shards, then reunites their poses.
signal phase_changed(value: int)
signal line_started(index: int, text: String)
signal completed
enum Phase { IDLE, SHATTER, CRIES, REBUILD, STAND, COMPLETE }
const KINTSUGI := preload("res://actors/player/shaders/kintsugi_gold.gdshader")
const COLORS := [Color("e6a23a"),Color("a45cde"),Color("dc4141"),Color("3cc6d9")]
const LINES := [
	"我真的要撑不住了……我真的要撑不住了。",
	"我真的好害怕……努力之后，还是没有结果。",
	"我明明已经做得够多了！凭什么还要我再扛？",
	"为什么没有人能理解我呢？……真的一个人都没有。",
	"算了……不用再向谁证明了。就这样也没关系。",
]
const CLIPS := ["slumber","fear","spite","sorrow","acceptance"]
const LINE_HOLDS := [1.55, 1.45, 1.35, 1.55, 1.75]
const CHAR_LEAD_IN := 0.12
const CHAR_STEP_BASE := 0.085
const CHAR_STEP_COMMA := 0.18
const CHAR_STEP_ELLIPSIS := 0.16
const CHAR_STEP_TERMINAL := 0.28
var player: Player
var phase := Phase.IDLE
var elapsed := 0.0
var visual_time := 0.0
var pieces: Array[RigidBody3D] = []
var piece_meshes: Array[MeshInstance3D] = []
var piece_rests: Array[Transform3D] = []
var targets: Array[Transform3D] = []
var rebuild_origins: Array[Transform3D] = []
var spoken: Array[int] = []
var seam_materials: Array[ShaderMaterial] = []
var soundscape: ClimaxAudio
var _subtitle_panel: PanelContainer
var _subtitle: Label
var _camera_start: Transform3D
var _camera_low: Transform3D
var _old_mode: ProcessMode
var _line_index := -1
var _line_left := 0.0
var _line_elapsed := 0.0
var _line_reveal_times := PackedFloat32Array()
var _lights: Array[OmniLight3D] = []
## 「跳过对话」按钮：独白播放期间可点，点了立刻进入 56 片躯体重组。
var skip_button: Button
var _mouse_released := false
var _body_pose: SkeletonModifier3D
var _body_pose_active := true
var _head_restored := false
var _controls_locked := false

func _init()->void:
	process_mode=Node.PROCESS_MODE_PAUSABLE

func setup(value: Player)->void:
	player=value

func _ready()->void:
	soundscape=ClimaxAudio.new()
	soundscape.setup(self,player)
	add_child(soundscape)
	var layer:=CanvasLayer.new()
	layer.layer=40
	add_child(layer)
	var subtitle_host:=CenterContainer.new()
	subtitle_host.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	subtitle_host.offset_left=72
	subtitle_host.offset_right=-72
	subtitle_host.offset_top=-152
	subtitle_host.offset_bottom=-48
	subtitle_host.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(subtitle_host)
	_subtitle_panel=PanelContainer.new()
	_subtitle_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var panel_style:=StyleBoxFlat.new()
	panel_style.bg_color=Color(0.05,0.05,0.07,0.76)
	panel_style.border_color=Color(0.84,0.72,0.48,0.34)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)
	panel_style.content_margin_left=32
	panel_style.content_margin_right=32
	panel_style.content_margin_top=14
	panel_style.content_margin_bottom=14
	_subtitle_panel.add_theme_stylebox_override("panel",panel_style)
	_subtitle_panel.hide()
	subtitle_host.add_child(_subtitle_panel)
	_subtitle=Label.new()
	_subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_subtitle.visible_characters_behavior=TextServer.VC_CHARS_AFTER_SHAPING
	_subtitle.add_theme_font_size_override("font_size",28)
	_subtitle.add_theme_color_override("font_color",Color(0.97,0.95,0.91))
	_subtitle.add_theme_color_override("font_outline_color",Color(0.03,0.03,0.04))
	_subtitle.add_theme_constant_override("outline_size",3)
	var font:=SystemFont.new()
	font.font_names=PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC"])
	_subtitle.add_theme_font_override("font",font)
	_subtitle_panel.add_child(_subtitle)
	skip_button=Button.new()
	skip_button.text="跳过对话  ·  SKIP"
	skip_button.custom_minimum_size=Vector2(200,44)
	skip_button.position=Vector2(28,28)
	skip_button.focus_mode=Control.FOCUS_NONE
	EditorialStyle.style_button(skip_button,false,false,16)
	skip_button.pressed.connect(skip_dialogue)
	skip_button.hide()
	layer.add_child(skip_button)

func begin()->bool:
	if phase!=Phase.IDLE or not is_instance_valid(player) or player.health.is_dead():return false
	_old_mode=player.process_mode
	_controls_locked=true
	_head_restored=false
	player.cancel_forced_movement()
	player.process_mode=Node.PROCESS_MODE_DISABLED
	if is_instance_valid(player.weapon):player.weapon.hide()
	if is_instance_valid(player.melee):player.melee.hide()
	_camera_start=player.view_camera.global_transform
	_camera_low=_camera_start
	_camera_low.origin=player.global_position+Vector3(0.45,0.22,1.25)
	_camera_low=_camera_low.looking_at(player.global_position+Vector3(0,0.75,0),Vector3.UP)
	_camera_low.basis=_camera_low.basis*Basis(Vector3.FORWARD,0.23)
	var body:=player.get_node("ShadowBody") as ProtagonistBody
	var fracture:=body.fracture as BodyFracture
	_body_pose=body._skeleton.get_node_or_null("BodyPose") as SkeletonModifier3D if is_instance_valid(body._skeleton) else null
	if is_instance_valid(_body_pose):
		_body_pose_active=_body_pose.active
		_body_pose.active=false
	body.settle_to_idle()
	fracture.set_blade_grip(0.0,fracture._hand_pose)
	if body._tree!=null:
		body._tree.set("parameters/upper/blend_amount",0.0)
		body._tree.advance(0.0)
	if is_instance_valid(body._skeleton):
		body._skeleton.force_update_all_bone_transforms()
	body.set_third_person_visible(true)
	fracture._update_pose()
	for fragment in fracture.fragments:
		var skeleton:=fracture._skeleton
		var delta:=skeleton.get_bone_global_pose(fragment.bone)*skeleton.get_bone_global_rest(fragment.bone).affine_inverse()
		var transform_value:Transform3D=skeleton.global_transform*delta*fragment.rest
		var rigid:=RigidBody3D.new()
		rigid.mass=0.12
		rigid.collision_layer=0
		rigid.collision_mask=CollisionLayers.WORLD
		rigid.linear_damp=0.7
		rigid.angular_damp=1.2
		var mesh:=MeshInstance3D.new()
		mesh.mesh=fragment.original_mesh
		for shape in mesh.get_blend_shape_count():
			mesh.set_blend_shape_value(shape,fragment.node.get_blend_shape_value(shape))
		var material:=KintsugiFlow.make_material(COLORS[pieces.size()%4],0.0)
		mesh.material_override=material
		mesh.scale=transform_value.basis.get_scale()
		rigid.add_child(mesh)
		var collision:=CollisionShape3D.new()
		collision.shape=(fragment.original_mesh as Mesh).create_convex_shape()
		collision.scale=mesh.scale
		rigid.add_child(collision)
		add_child(rigid)
		rigid.global_transform=Transform3D(transform_value.basis.orthonormalized(),transform_value.origin)
		var rest_xf:Transform3D=fragment.rest
		material.set_shader_parameter("rest_from_world",rest_xf*mesh.global_transform.affine_inverse())
		var index:=pieces.size()
		rigid.linear_velocity=Vector3(sin(index*2.4)*2.1,1.8+float(index%4)*0.25,cos(index*2.4)*2.1)
		rigid.angular_velocity=Vector3(cos(index),sin(index*1.7),0.5)*3.5
		pieces.append(rigid)
		piece_meshes.append(mesh)
		piece_rests.append(rest_xf)
		targets.append(rigid.global_transform)
		seam_materials.append(material)
	body.hide()
	var crown:=player.get_node_or_null("CrownVoiceSystem")
	if crown!=null:
		crown.set_cinematic_hidden(true)
		for sound in crown.find_children("*","AudioStreamPlayer",true,false):sound.stop()
	if is_instance_valid(skip_button):skip_button.show()
	if not _mouse_released:
		_mouse_released=true
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	_set_phase(Phase.SHATTER)
	return true

## 点「跳过对话」：停掉当前这句独白，丢弃剩余台词，直接进入重组动画。
func skip_dialogue()->bool:
	if phase!=Phase.SHATTER and phase!=Phase.CRIES:return false
	_line_left=0.0
	_line_elapsed=0.0
	_line_reveal_times=PackedFloat32Array()
	_subtitle.visible_characters=-1
	_subtitle.text=""
	if is_instance_valid(_subtitle_panel):_subtitle_panel.hide()
	if is_instance_valid(soundscape):soundscape.cancel_cry()
	_begin_rebuild()
	return true

func _set_phase(value:Phase)->void:
	phase=value
	elapsed=0.0
	if is_instance_valid(skip_button):
		skip_button.visible=value==Phase.SHATTER or value==Phase.CRIES
	phase_changed.emit(phase)

func _process(delta:float)->void:
	if phase==Phase.IDLE:return
	elapsed+=delta
	visual_time+=delta
	var crown:=player.get_node_or_null("CrownVoiceSystem") as CrownVoiceSystem
	for index in seam_materials.size():
		var material:=seam_materials[index]
		material.set_shader_parameter("visual_time",visual_time)
		material.set_shader_parameter("reduced_motion",is_instance_valid(crown) and crown.reduced_motion)
		if index<piece_meshes.size() and is_instance_valid(piece_meshes[index]):
			material.set_shader_parameter("rest_from_world",piece_rests[index]*piece_meshes[index].global_transform.affine_inverse())
	if phase==Phase.COMPLETE:
		var alpha:=1.0-smoothstep(0.0,2.5,elapsed)
		_subtitle.modulate.a=alpha
		if is_instance_valid(_subtitle_panel):
			_subtitle_panel.modulate.a=alpha
			if elapsed>=2.5:_subtitle_panel.hide()
		if elapsed>=2.5:_subtitle.text=""
		return
	match phase:
		Phase.SHATTER:
			player.view_camera.global_transform=_camera_start.interpolate_with(_camera_low,smoothstep(0.0,0.85,elapsed))
			if elapsed>=1.1:
				_set_phase(Phase.CRIES)
				_next_line()
		Phase.CRIES:
			_line_elapsed+=delta
			_line_left-=delta
			_update_subtitle_reveal()
			if _line_left<=0.0:_next_line()
		Phase.REBUILD:
			var progress:=smoothstep(0.0,3.2,elapsed)
			for index in pieces.size():
				var target:=targets[index]
				var current:=rebuild_origins[index].interpolate_with(target,progress)
				current.origin.y+=sin(progress*PI)*0.3
				pieces[index].global_transform=current
				seam_materials[index].set_shader_parameter("restored",progress)
				if index<piece_meshes.size() and is_instance_valid(piece_meshes[index]):
					seam_materials[index].set_shader_parameter("rest_from_world",piece_rests[index]*piece_meshes[index].global_transform.affine_inverse())
			for index in _lights.size():
				_lights[index].position=player.position+Vector3(sin(elapsed*2+index*PI*0.5)*(1-progress),0.2+progress*1.5,cos(elapsed*2+index*PI*0.5)*(1-progress))
			if elapsed>=3.2:
				apply_kintsugi(player)
				var body:=player.get_node_or_null("ShadowBody") as ProtagonistBody
				if is_instance_valid(body):
					body.set_third_person_visible(true)
					body.show()
				for piece in pieces:piece.hide()
				_set_phase(Phase.STAND)
		Phase.STAND:
			var t:=clampf(elapsed/1.6,0.0,1.0)
			player.view_camera.global_transform=_camera_low.interpolate_with(_camera_start,smoothstep(0.0,1.0,t))
			if t>=0.78 and not _head_restored:
				_head_restored=true
				var body:=player.get_node_or_null("ShadowBody") as ProtagonistBody
				if is_instance_valid(body):
					body.set_third_person_visible(false)
			if elapsed>=1.6:_finish()

func _finish()->void:
	for piece in pieces:
		if is_instance_valid(piece):piece.queue_free()
	pieces.clear()
	piece_meshes.clear()
	piece_rests.clear()
	rebuild_origins.clear()
	seam_materials.clear()
	for light in _lights:
		if is_instance_valid(light):light.queue_free()
	_lights.clear()
	_subtitle.visible_characters=-1
	_subtitle.modulate.a=1.0
	_subtitle.text="不再完美，但终于完整。"
	if is_instance_valid(_subtitle_panel):
		_subtitle_panel.modulate.a=1.0
		_subtitle_panel.show()
	_restore_player_presentation()
	player.set_meta("kintsugi_complete",true)
	if _mouse_released:
		_mouse_released=false
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	_set_phase(Phase.COMPLETE)
	completed.emit()

func _restore_player_presentation()->void:
	if not _controls_locked:return
	_controls_locked=false
	if is_instance_valid(_body_pose):
		_body_pose.active=_body_pose_active
		_body_pose=null
	if not is_instance_valid(player):return
	var body:=player.get_node_or_null("ShadowBody") as ProtagonistBody
	if is_instance_valid(body):
		body.set_third_person_visible(false)
		body.settle_to_idle()
		body.show()
	if is_instance_valid(player.view_camera):
		player.view_camera.transform=Transform3D.IDENTITY
	if player.is_weapon_held() and is_instance_valid(player.weapon):
		player.weapon.show()
	if player.combat_enabled and is_instance_valid(player.melee):
		player.melee.show()
	player.process_mode=_old_mode

func _begin_rebuild()->void:
	if is_instance_valid(player) and is_instance_valid(player.view_camera):
		player.view_camera.global_transform=_camera_low
	for piece in pieces:
		piece.freeze=true
		piece.collision_mask=CollisionLayers.NONE
		rebuild_origins.append(piece.global_transform)
	for color in COLORS:
		var light:=OmniLight3D.new()
		light.light_color=color
		light.omni_range=3.0
		light.light_energy=1.2
		add_child(light)
		_lights.append(light)
	_set_phase(Phase.REBUILD)

func _next_line()->void:
	_line_index+=1
	if _line_index>=LINES.size():
		_line_elapsed=0.0
		_line_reveal_times=PackedFloat32Array()
		_subtitle.visible_characters=-1
		_subtitle.text=""
		if is_instance_valid(_subtitle_panel):_subtitle_panel.hide()
		_begin_rebuild()
		return
	var text:String=LINES[_line_index]
	_line_reveal_times=build_reveal_times(text)
	_line_elapsed=0.0
	_line_left=line_duration(_line_index)
	_subtitle.modulate.a=1.0
	_subtitle.text=text
	_subtitle.visible_characters=-1 if _is_reduced_motion() else 0
	if is_instance_valid(_subtitle_panel):
		_subtitle_panel.modulate.a=1.0
		_subtitle_panel.show()
	spoken.append(_line_index)
	line_started.emit(_line_index,text)

func _is_reduced_motion()->bool:
	if not is_instance_valid(player):return false
	var crown:=player.get_node_or_null("CrownVoiceSystem") as CrownVoiceSystem
	return is_instance_valid(crown) and crown.reduced_motion

func _update_subtitle_reveal()->void:
	if not is_instance_valid(_subtitle):return
	if _is_reduced_motion():
		_subtitle.visible_characters=-1
		return
	var shown:=0
	for threshold in _line_reveal_times:
		if _line_elapsed>=threshold:
			shown+=1
		else:
			break
	_subtitle.visible_characters=shown

static func char_step_seconds(ch:String)->float:
	match ch:
		"…":return CHAR_STEP_ELLIPSIS
		"，","、":return CHAR_STEP_COMMA
		"。","！","？":return CHAR_STEP_TERMINAL
		_:return CHAR_STEP_BASE

static func build_reveal_times(text:String)->PackedFloat32Array:
	var times:=PackedFloat32Array()
	var length:=text.length()
	times.resize(length)
	var acc:=CHAR_LEAD_IN
	for i in length:
		acc+=char_step_seconds(text.substr(i,1))
		times[i]=acc
	return times

static func line_duration(index:int)->float:
	if index<0 or index>=LINES.size():return 0.0
	var times:=build_reveal_times(LINES[index])
	var reveal:=times[times.size()-1] if not times.is_empty() else 0.0
	return reveal+LINE_HOLDS[index]

func _exit_tree()->void:
	_restore_player_presentation()
	if _mouse_released:
		_mouse_released=false
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

static func apply_kintsugi(value: Player)->void:
	var body := value.get_node("ShadowBody") as ProtagonistBody
	KintsugiFlow.attach(body, COLORS, value.get_node_or_null("CrownVoiceSystem") as CrownVoiceSystem)
	value.set_meta("kintsugi_complete",true)
