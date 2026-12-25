class_name BodyReassembly
extends Node3D
## Physically releases the same authored 56 shards, presents the silent black-screen
## monologue, then fades back to the white corridor before reuniting the shards.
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
const SHATTER_FADE_START := 0.55
const SHATTER_DURATION := 1.10
const BLACKOUT_FADE_OUT := 0.75
const BLACKOUT_FADE_OUT_REDUCED := 0.15
const BLACKOUT_COLOR := Color(0.02, 0.02, 0.028, 1.0)
const MONOLOGUE_TEXT_COLOR := Color(0.95, 0.96, 0.98, 1.0)
const LINE_HOLDS := [1.40, 1.35, 1.25, 1.45, 2.10]
const LINE_FADES := [0.42, 0.42, 0.42, 0.42, 0.55]
const LINE_GAPS := [0.30, 0.30, 0.30, 0.30, 0.35]
const CHAR_LEAD_IN := 0.14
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
var _blackout: ColorRect
var _subtitle: Label
var _camera_start: Transform3D
var _camera_low: Transform3D
var _old_mode: ProcessMode
var _line_index := -1
var _line_left := 0.0
var _line_elapsed := 0.0
var _line_reveal_times := PackedFloat32Array()
var _fading_out_blackout := false
var _blackout_fade_elapsed := 0.0
var _lights: Array[OmniLight3D] = []
## 「跳过对话」按钮：碎裂与黑屏独白期间可点，点了立刻退出黑幕进入 56 片躯体重组。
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
	layer.layer=25
	add_child(layer)
	_blackout=ColorRect.new()
	_blackout.color=Color(BLACKOUT_COLOR.r,BLACKOUT_COLOR.g,BLACKOUT_COLOR.b,0.0)
	_blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blackout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_blackout.hide()
	layer.add_child(_blackout)
	_subtitle=Label.new()
	_subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_subtitle.visible_characters_behavior=TextServer.VC_CHARS_AFTER_SHAPING
	_subtitle.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var sys_font:=SystemFont.new()
	sys_font.font_names=PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC"])
	var spaced_font:=FontVariation.new()
	spaced_font.base_font=sys_font
	spaced_font.spacing_glyph=3
	_subtitle.add_theme_font_override("font",spaced_font)
	_apply_monologue_subtitle_layout()
	layer.add_child(_subtitle)
	skip_button=Button.new()
	skip_button.text="跳过对话  ·  SKIP"
	skip_button.custom_minimum_size=Vector2(200,44)
	skip_button.position=Vector2(28,28)
	skip_button.focus_mode=Control.FOCUS_NONE
	EditorialStyle.style_button(skip_button,false,false,16)
	skip_button.pressed.connect(skip_dialogue)
	skip_button.hide()
	layer.add_child(skip_button)

func _apply_monologue_subtitle_layout()->void:
	if not is_instance_valid(_subtitle):return
	_subtitle.anchor_left=0.0
	_subtitle.anchor_right=1.0
	_subtitle.anchor_top=0.35
	_subtitle.anchor_bottom=0.57
	_subtitle.offset_left=110.0
	_subtitle.offset_right=-110.0
	_subtitle.offset_top=0.0
	_subtitle.offset_bottom=0.0
	_subtitle.add_theme_font_size_override("font_size",34)
	_subtitle.add_theme_color_override("font_color",MONOLOGUE_TEXT_COLOR)
	_subtitle.add_theme_constant_override("outline_size",0)

func _apply_complete_subtitle_layout()->void:
	if not is_instance_valid(_subtitle):return
	_subtitle.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle.offset_left=96.0
	_subtitle.offset_right=-96.0
	_subtitle.offset_top=-145.0
	_subtitle.offset_bottom=-55.0
	_subtitle.add_theme_font_size_override("font_size",30)
	_subtitle.add_theme_color_override("font_color",Color(0.97,0.95,0.92))
	_subtitle.add_theme_color_override("font_outline_color",Color(0.05,0.04,0.03))
	_subtitle.add_theme_constant_override("outline_size",6)

func _set_blackout_alpha(alpha:float)->void:
	if not is_instance_valid(_blackout):return
	var clamped:=clampf(alpha,0.0,1.0)
	_blackout.color=Color(BLACKOUT_COLOR.r,BLACKOUT_COLOR.g,BLACKOUT_COLOR.b,clamped)
	_blackout.visible=clamped>0.001

func blackout_alpha()->float:
	if not is_instance_valid(_blackout) or not _blackout.visible:return 0.0
	return _blackout.color.a

func begin()->bool:
	if phase!=Phase.IDLE or not is_instance_valid(player) or player.health.is_dead():return false
	_old_mode=player.process_mode
	_controls_locked=true
	_head_restored=false
	_fading_out_blackout=false
	_blackout_fade_elapsed=0.0
	_set_blackout_alpha(0.0)
	_apply_monologue_subtitle_layout()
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

## 点「跳过对话」：清空独白、立刻退出黑屏并取消真空静音，直接进入重组动画。
func skip_dialogue()->bool:
	if phase!=Phase.SHATTER and phase!=Phase.CRIES:return false
	_line_left=0.0
	_line_elapsed=0.0
	_line_reveal_times=PackedFloat32Array()
	_fading_out_blackout=false
	_blackout_fade_elapsed=0.0
	_set_blackout_alpha(0.0)
	_subtitle.visible_characters=-1
	_subtitle.modulate.a=1.0
	_subtitle.text=""
	if is_instance_valid(soundscape):soundscape.cancel_cry()
	_begin_rebuild()
	return true

func _set_phase(value:Phase)->void:
	phase=value
	elapsed=0.0
	if is_instance_valid(skip_button):
		skip_button.visible=(value==Phase.SHATTER or (value==Phase.CRIES and not _fading_out_blackout))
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
		if elapsed>=2.5:_subtitle.text=""
		return
	match phase:
		Phase.SHATTER:
			player.view_camera.global_transform=_camera_start.interpolate_with(_camera_low,smoothstep(0.0,0.85,elapsed))
			if _is_reduced_motion():
				_set_blackout_alpha(1.0 if elapsed>=0.85 else 0.0)
			else:
				_set_blackout_alpha(smoothstep(SHATTER_FADE_START,SHATTER_DURATION,elapsed))
			if elapsed>=SHATTER_DURATION:
				_set_blackout_alpha(1.0)
				_set_phase(Phase.CRIES)
				_next_line()
		Phase.CRIES:
			if _fading_out_blackout:
				_blackout_fade_elapsed+=delta
				var fade_dur:=BLACKOUT_FADE_OUT_REDUCED if _is_reduced_motion() else BLACKOUT_FADE_OUT
				var remain:=1.0-smoothstep(0.0,fade_dur,_blackout_fade_elapsed)
				_set_blackout_alpha(remain)
				if _blackout_fade_elapsed>=fade_dur:
					_fading_out_blackout=false
					_set_blackout_alpha(0.0)
					_begin_rebuild()
			else:
				_set_blackout_alpha(1.0)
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
	_set_blackout_alpha(0.0)
	_apply_complete_subtitle_layout()
	_subtitle.visible_characters=-1
	_subtitle.modulate.a=1.0
	_subtitle.text="不再完美，但终于完整。"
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
	_set_blackout_alpha(0.0)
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
		_subtitle.modulate.a=1.0
		_subtitle.text=""
		_fading_out_blackout=true
		_blackout_fade_elapsed=0.0
		if is_instance_valid(skip_button):skip_button.hide()
		return
	var text:String=LINES[_line_index]
	_line_reveal_times=build_reveal_times(text)
	_line_elapsed=0.0
	_line_left=line_duration(_line_index)
	_apply_monologue_subtitle_layout()
	_subtitle.modulate.a=1.0
	_subtitle.text=text
	_subtitle.visible_characters=-1 if _is_reduced_motion() else 0
	spoken.append(_line_index)
	line_started.emit(_line_index,text)

func _is_reduced_motion()->bool:
	if not is_instance_valid(player):return false
	var crown:=player.get_node_or_null("CrownVoiceSystem") as CrownVoiceSystem
	return is_instance_valid(crown) and crown.reduced_motion

func _update_subtitle_reveal()->void:
	if not is_instance_valid(_subtitle) or _line_index<0 or _line_index>=LINES.size():return
	var hold_end:=line_hold_end(_line_index)
	var fade_end:=line_fade_end(_line_index)
	if _is_reduced_motion():
		_subtitle.visible_characters=-1
		_subtitle.modulate.a=1.0 if _line_elapsed<hold_end else 0.0
		return
	var shown:=0
	for threshold in _line_reveal_times:
		if _line_elapsed>=threshold:
			shown+=1
		else:
			break
	_subtitle.visible_characters=shown
	if _line_elapsed<=hold_end:
		_subtitle.modulate.a=1.0
	elif _line_elapsed<fade_end:
		_subtitle.modulate.a=1.0-smoothstep(hold_end,fade_end,_line_elapsed)
	else:
		_subtitle.modulate.a=0.0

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

static func line_reveal_end(index:int)->float:
	if index<0 or index>=LINES.size():return 0.0
	var times:=build_reveal_times(LINES[index])
	return times[times.size()-1] if not times.is_empty() else 0.0

static func line_hold_end(index:int)->float:
	if index<0 or index>=LINES.size():return 0.0
	return line_reveal_end(index)+LINE_HOLDS[index]

static func line_fade_end(index:int)->float:
	if index<0 or index>=LINES.size():return 0.0
	return line_hold_end(index)+LINE_FADES[index]

static func line_duration(index:int)->float:
	if index<0 or index>=LINES.size():return 0.0
	return line_fade_end(index)+LINE_GAPS[index]

func _exit_tree()->void:
	_restore_player_presentation()
	if _mouse_released:
		_mouse_released=false
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

static func apply_kintsugi(value: Player)->void:
	var body := value.get_node("ShadowBody") as ProtagonistBody
	KintsugiFlow.attach(body, COLORS, value.get_node_or_null("CrownVoiceSystem") as CrownVoiceSystem)
	value.set_meta("kintsugi_complete",true)
