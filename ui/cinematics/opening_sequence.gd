class_name OpeningSequence
extends Node3D
## One production Player and one ViewCamera from blackout to walking through the gate.
signal combat_entry_requested
signal phase_changed(phase: int)
enum Phase { TITLE, FALL, BLINK, BODY, ENCOUNTER, CROWNING, PLAYABLE, COMPLETE }
const BLINK_SHADER := preload("res://ui/cinematics/shaders/eye_blink.gdshader")
const LOGO_TEXTURE: Texture2D = preload("res://assets/ui/title/logo_mindfreak.png")
const LINES := [
	["wake", "醒了吗？感觉好点了吗？别怕，我在这里。"],
	["care", "别去想刚才的意外。那不是你的水平。你比任何人以为的，都要优秀。"],
	["obstacle", "只是那些潜伏在深处的老毛病，又在关键时刻绊了我们一跤。"],
	["better", "听我说，你可以做到更好。你生来就是属于顶峰的。"],
	["invitation", "来，我们一起把那些拖慢脚步的心魔清理干净。下一次，让他们心服口服。"]]
var phase := Phase.TITLE
var phase_time := 0.0
var player: Player
var camera: Camera3D
var crown: CrownModel
var audio: AudioStreamPlayer
var stress_audio: AudioStreamPlayer
var crown_voice_dsp: CrownVoiceDSP
var overlay: ColorRect
var mask: ShaderMaterial
var subtitle: Label
var title_panel: PanelContainer
var skip_button: Button
var motion_button: CheckButton
var doors: Array[StaticBody3D] = []
var clips: Dictionary = {}
var spoken: Array[String] = []
var blink_count := 0
var entry_count := 0
var reduced_motion := false
var control_released := false
var _line_index := -1
var _speech_duration := 0.0
var _voice_bus := ""
var _lowpass: AudioEffectLowPassFilter
var _base_eye_y := 0.0
var _ambient_time := 0.0
var _gate_open_amount := 0.0
var _gate_shards: Array[MeshInstance3D] = []
var _gate_shard_bases: Array[Vector3] = []
var _beacon_mat: ShaderMaterial
var _portal_light: OmniLight3D

func _ready() -> void:
	_make_world()
	player = preload("res://actors/player/player.tscn").instantiate() as Player
	player.combat_enabled = false
	add_child(player)
	player.position = Vector3(0, 0.02, 4)
	camera = player.view_camera
	camera.make_current()
	_base_eye_y = player._head.position.y
	_set_control(false)
	player.set_weapon_held(false)
	player.melee.hide()
	crown = CrownModel.new()
	crown.position = Vector3(0, 1.75, 1.35)
	crown.hide()
	add_child(crown)
	_make_audio()
	_make_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _make_world() -> void:
	var sun_dir := Vector3(-0.58, 0.34, -0.74).normalized()
	var env_cfg := {
		"zenith_color": Color("1e334a"),
		"horizon_color": Color("b8c4cf"),
		"ground_color": Color("3a4754"),
		"sun_color": Color("ffe3ba"),
		"sun_dir": sun_dir,
		"sky_energy": 0.98,
		"sun_halo_strength": 0.44,
		"sun_disk_strength": 2.2,
		"ambient_light_energy": 0.74,
		"tonemap_exposure": 0.98,
		"glow_intensity": 0.42,
		"glow_bloom": 0.08,
		"glow_hdr_threshold": 1.09,
		"ssr_enabled": false,
		"fog_light_color": Color("b0bcc7"),
		"fog_density": 0.0052,
		"fog_aerial_perspective": 0.50,
		"fog_sky_affect": 0.24,
		"fog_height": -3.2,
		"fog_height_density": 0.075,
		"volumetric_fog_enabled": true,
		"volumetric_fog_density": 0.0060,
		"volumetric_fog_albedo": Color("dce0e4"),
		"volumetric_fog_anisotropy": 0.68,
		"volumetric_fog_length": 90.0,
		"adjustment_contrast": 1.09,
		"adjustment_saturation": 1.03,
	}
	var environment := WorldEnvironment.new()
	environment.name = "OpeningEnvironment"
	environment.environment = preload("res://environments/default_env.tres").duplicate() as Environment
	MonumentOptics.configure_environment(environment.environment, env_cfg)
	add_child(environment)

	var sunlight := DirectionalLight3D.new()
	sunlight.name = "OpeningSun"
	MonumentOptics.configure_sun(sunlight, Vector3(-24.0, -38.0, 0.0), Color("ffe3bc"), 1.68, 90.0)
	add_child(sunlight)

	MonumentOptics.add_volumetric_shaft(
		self, Vector3(-4.5, 13.5, -16.5), Vector3(0.0, 1.5, -9.0),
		Color("ffe4bc"), 8.5, 2.8, 38.0, 32.0, false
	)
	MonumentOptics.add_reflection_probe(self, Vector3(32.0, 18.0, 44.0), Vector3(0.0, 5.0, -4.0), 0.95)

	var stone := MonumentOptics.make_stone_material({
		"stone_albedo": Color("cbc5ba"),
		"dark_albedo": Color("171d27"),
		"inlay_metal": Color("b89456"),
		"crystal_glint_color": Color("ffecd2"),
		"sun_direction": sun_dir,
		"crack_density": 0.12,
		"carved_frame_enabled": true,
	}, false)
	var floor_stone := MonumentOptics.make_stone_material({
		"stone_albedo": Color("8f9aa4"),
		"dark_albedo": Color("131822"),
		"inlay_metal": Color("ba9658"),
		"crystal_glint_color": Color("ffe7c6"),
		"sun_direction": sun_dir,
		"crack_density": 0.18,
		"court_inlay_enabled": true,
	}, true)
	var obsidian := MonumentOptics.make_obsidian_material(Color("151b24"))
	obsidian.roughness = 0.24
	obsidian.clearcoat = 0.48
	obsidian.clearcoat_roughness = 0.16
	obsidian.normal_scale = 0.16
	obsidian.uv1_triplanar = true
	obsidian.uv1_world_triplanar = true
	obsidian.uv1_scale = Vector3(0.42, 0.42, 0.42)
	var bronze := MonumentOptics.make_trim_material(Color("b48f52"), 0.36, 0.86)
	bronze.normal_scale = 0.14
	bronze.uv1_triplanar = true
	bronze.uv1_world_triplanar = true
	bronze.uv1_scale = Vector3(0.55, 0.55, 0.55)
	var crystal := MonumentOptics.make_sorrow_prism_material({
		"crystal_albedo": Color("0e1724"),
		"inner_color": Color("2a5c88"),
		"glint_color": Color("dff2ff"),
		"rim_accent": Color("e2be7d"),
		"inner_energy": 0.68,
		"facet_edge_glow": 0.36,
	}, -24.0)
	_beacon_mat = MonumentOptics.make_sorrow_prism_material({
		"crystal_albedo": Color("141922"),
		"inner_color": Color("7d5b24"),
		"glint_color": Color("ffe9be"),
		"rim_accent": Color("e0bc78"),
		"inner_energy": 0.72,
		"facet_edge_glow": 0.34,
	}, -24.0)

	# Carved stone sanctuary deck + obsidian platform trim + restrained axial bronze guides.
	_box(Vector3(0, -0.35, -5), Vector3(26, 0.7, 36), floor_stone)
	for side: float in [-1.0, 1.0]:
		_prop(self, Vector3(side * 13.05, -0.18, -5), Vector3(0.28, 0.38, 36.2), obsidian)
		_prop(self, Vector3(side * 12.75, 0.055, -5), Vector3(0.42, 0.11, 36.0), stone)
		_prop(self, Vector3(side * 2.45, 0.006, -2.5), Vector3(0.055, 0.012, 18.0), bronze)
		_prop(self, Vector3(side * 2.62, 0.004, -2.5), Vector3(0.10, 0.008, 18.0), obsidian)
	_build_wake_medallion(Vector3(0.0, 0.005, 1.35), obsidian, bronze)

	# Sculpted colonnade pillars (stepped plinth, bronze collars, fluted obsidian reveal, capital).
	for side: float in [-1.0, 1.0]:
		for index in 6:
			var h := 8.0 + index * 0.6
			var pz := 7.0 - index * 5.0
			var px := side * (8.0 + index % 2)
			_build_pillar(Vector3(px, 0.0, pz), 1.25, h, 1.75, stone, obsidian, bronze, -side)
			_prop(self, Vector3(side * 6.7, 0.007, 4.0 - index * 4.5), Vector3(0.065, 0.014, 3.0), bronze)

	# Threshold gate architecture (pure crystal/bronze visual beacon, no text signage).
	_build_threshold_gate(stone, obsidian, bronze, crystal)

func _build_wake_medallion(center: Vector3, obsidian: Material, bronze: Material) -> void:
	var outer := MeshInstance3D.new()
	var outer_mesh := CylinderMesh.new()
	outer_mesh.top_radius = 1.62
	outer_mesh.bottom_radius = 1.66
	outer_mesh.height = 0.010
	outer_mesh.radial_segments = 8
	outer.mesh = outer_mesh
	outer.material_override = obsidian
	outer.position = center
	outer.rotation.y = PI / 8.0
	add_child(outer)

	var inner := MeshInstance3D.new()
	var inner_mesh := CylinderMesh.new()
	inner_mesh.top_radius = 1.24
	inner_mesh.bottom_radius = 1.26
	inner_mesh.height = 0.014
	inner_mesh.radial_segments = 8
	inner.mesh = inner_mesh
	inner.material_override = bronze
	inner.position = center + Vector3(0, 0.002, 0)
	inner.rotation.y = PI / 8.0
	add_child(inner)

	var core := MeshInstance3D.new()
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 1.16
	core_mesh.bottom_radius = 1.16
	core_mesh.height = 0.016
	core_mesh.radial_segments = 8
	core.mesh = core_mesh
	core.material_override = obsidian
	core.position = center + Vector3(0, 0.003, 0)
	core.rotation.y = PI / 8.0
	add_child(core)

func _build_pillar(
	base_pos: Vector3,
	width: float,
	height: float,
	depth: float,
	stone: Material,
	obsidian: Material,
	bronze: Material,
	inward_sign: float
) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	body.position = base_pos + Vector3(0.0, height * 0.5, 0.0)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, depth)
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

	var half_h := height * 0.5
	# Stepped obsidian + stone plinth and bronze base collar.
	_prop(body, Vector3(0, -half_h + 0.12, 0), Vector3(width + 0.44, 0.24, depth + 0.44), obsidian)
	_prop(body, Vector3(0, -half_h + 0.45, 0), Vector3(width + 0.26, 0.42, depth + 0.26), stone)
	_prop(body, Vector3(0, -half_h + 0.695, 0), Vector3(width + 0.14, 0.07, depth + 0.14), bronze)

	# Carved stone shaft + vertical obsidian fluted reveal + slender nave-facing bronze line.
	var shaft_h := maxf(height - 1.38, 1.0)
	var shaft_y := -half_h + 0.73 + shaft_h * 0.5
	_prop(body, Vector3(0, shaft_y, 0), Vector3(width, shaft_h, depth), stone)
	var flute_h := maxf(shaft_h - 0.30, 0.6)
	_prop(body, Vector3(0, shaft_y, 0), Vector3(0.16, flute_h, depth + 0.05), obsidian)
	_prop(body, Vector3(0, shaft_y, 0), Vector3(width + 0.05, flute_h, 0.18), obsidian)
	_prop(body, Vector3(inward_sign * (width * 0.5 + 0.025), shaft_y, 0), Vector3(0.032, flute_h, 0.045), bronze)

	# Bronze necking band + stepped stone/obsidian capital.
	_prop(body, Vector3(0, half_h - 0.615, 0), Vector3(width + 0.14, 0.07, depth + 0.14), bronze)
	_prop(body, Vector3(0, half_h - 0.42, 0), Vector3(width + 0.28, 0.32, depth + 0.28), stone)
	_prop(body, Vector3(0, half_h - 0.13, 0), Vector3(width + 0.44, 0.26, depth + 0.44), obsidian)

func _build_threshold_gate(stone: Material, obsidian: Material, bronze: Material, crystal: Material) -> void:
	for side: float in [-1.0, 1.0]:
		_build_pillar(Vector3(side * 4.0, 0.0, -12.0), 1.35, 6.2, 1.65, stone, obsidian, bronze, -side)
		var door := _build_door_leaf(side, stone, obsidian, bronze)
		doors.append(door)

	# Multi-tiered architrave & lintel (replaces legacy white block).
	_box(Vector3(0, 6.18, -12.0), Vector3(9.4, 0.84, 1.56), stone)
	_prop(self, Vector3(0, 5.66, -12.0), Vector3(9.3, 0.24, 1.50), obsidian)
	_prop(self, Vector3(0, 5.815, -12.0), Vector3(9.6, 0.07, 1.62), bronze)
	_prop(self, Vector3(0, 6.72, -12.0), Vector3(9.85, 0.24, 1.74), obsidian)
	_prop(self, Vector3(0, 6.57, -11.18), Vector3(5.6, 0.055, 0.06), bronze)

	# Recessed obsidian threshold sill with bronze inlay borders.
	_prop(self, Vector3(0, 0.012, -12.0), Vector3(7.6, 0.024, 1.66), obsidian)
	_prop(self, Vector3(0, 0.025, -11.18), Vector3(7.6, 0.012, 0.065), bronze)
	_prop(self, Vector3(0, 0.025, -12.82), Vector3(7.6, 0.012, 0.065), bronze)

	# Pure architectural keystone crest (faceted refracting crystal + bronze diamond bezel).
	var crest := Node3D.new()
	crest.name = "ThresholdKeystone"
	crest.position = Vector3(0.0, 6.18, -11.16)
	add_child(crest)
	var plaque := _prop(crest, Vector3(0, 0, -0.02), Vector3(0.86, 0.86, 0.14), obsidian)
	plaque.rotation.z = PI * 0.25
	var bezel := _prop(crest, Vector3(0, 0, 0.02), Vector3(0.68, 0.68, 0.14), bronze)
	bezel.rotation.z = PI * 0.25
	var wing_l := _prop(crest, Vector3(-1.25, 0, 0.02), Vector3(1.55, 0.06, 0.08), bronze)
	var wing_r := _prop(crest, Vector3(1.25, 0, 0.02), Vector3(1.55, 0.06, 0.08), bronze)
	wing_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wing_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var shard_mesh := _make_crystal_obelisk_mesh(0.26, 0.72)
	var keystone_gem := MeshInstance3D.new()
	keystone_gem.mesh = shard_mesh
	keystone_gem.material_override = crystal
	keystone_gem.position = Vector3(0.0, 0.0, 0.14)
	keystone_gem.scale = Vector3(0.95, 1.05, 0.68)
	crest.add_child(keystone_gem)

	# Flanking suspended crystal obelisk beacons guiding the eye to the threshold.
	_gate_shards.clear()
	_gate_shard_bases.clear()
	var beacon_mesh := _make_crystal_obelisk_mesh(0.18, 1.38)
	for side: float in [-1.0, 1.0]:
		var base := Vector3(side * 3.12, 2.55, -10.85)
		var shard := MeshInstance3D.new()
		shard.mesh = beacon_mesh
		shard.material_override = crystal
		shard.position = base
		shard.rotation.y = side * 0.35
		add_child(shard)
		_gate_shards.append(shard)
		_gate_shard_bases.append(base)
		# Subtle obsidian + bronze floor plinth directly beneath each beacon.
		_prop(self, Vector3(base.x, 0.08, base.z), Vector3(0.58, 0.16, 0.58), obsidian)
		_prop(self, Vector3(base.x, 0.175, base.z), Vector3(0.46, 0.03, 0.46), bronze)

	# Warm front accent light + cool-pale threshold glow beyond the doors.
	_portal_light = OmniLight3D.new()
	_portal_light.position = Vector3(0.0, 2.85, -11.25)
	_portal_light.light_color = Color("ffe1ad")
	_portal_light.light_energy = 1.25
	_portal_light.omni_range = 8.5
	_portal_light.omni_attenuation = 1.4
	_portal_light.shadow_enabled = false
	add_child(_portal_light)

	var beyond_light := OmniLight3D.new()
	beyond_light.position = Vector3(0.0, 3.0, -13.5)
	beyond_light.light_color = Color("cfe5ff")
	beyond_light.light_energy = 1.85
	beyond_light.omni_range = 11.5
	beyond_light.omni_attenuation = 1.25
	beyond_light.shadow_enabled = false
	add_child(beyond_light)

func _build_door_leaf(side: float, stone: Material, obsidian: Material, bronze: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	body.position = Vector3(side * 1.65, 2.8, -12.0)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.25, 5.6, 0.38)
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

	# Carved stone leaf + recessed dark obsidian coffer + brushed bronze trim + luminous center seam.
	_prop(body, Vector3.ZERO, Vector3(3.25, 5.6, 0.36), stone)
	_prop(body, Vector3(side * 0.12, 0.0, 0.0), Vector3(2.38, 4.55, 0.40), obsidian)
	var inner_edge := -side * 1.59
	_prop(body, Vector3(inner_edge, 0.0, 0.0), Vector3(0.08, 5.56, 0.42), bronze)
	_prop(body, Vector3(side * 0.12, 2.34, 0.0), Vector3(2.48, 0.06, 0.42), bronze)
	_prop(body, Vector3(side * 0.12, -2.34, 0.0), Vector3(2.48, 0.06, 0.42), bronze)
	_prop(body, Vector3(-side * 1.62, 0.0, 0.0), Vector3(0.045, 4.85, 0.45), _beacon_mat)
	return body

func _make_crystal_obelisk_mesh(radius: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, height * 0.56, 0.0)
	var bottom := Vector3(0.0, -height * 0.44, 0.0)
	var mid_y := height * 0.08
	var sides := 6
	for i in sides:
		var a0 := float(i) / float(sides) * TAU
		var a1 := float(i + 1) / float(sides) * TAU
		var p0 := Vector3(cos(a0) * radius, mid_y, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, mid_y, sin(a1) * radius)
		# Upper facet (Godot clockwise front-face winding)
		var n_up := (p1 - top).cross(p0 - top).normalized()
		st.set_normal(n_up)
		st.add_vertex(top)
		st.set_normal(n_up)
		st.add_vertex(p0)
		st.set_normal(n_up)
		st.add_vertex(p1)
		# Lower facet (Godot clockwise front-face winding)
		var n_dn := (p0 - bottom).cross(p1 - bottom).normalized()
		st.set_normal(n_dn)
		st.add_vertex(bottom)
		st.set_normal(n_dn)
		st.add_vertex(p1)
		st.set_normal(n_dn)
		st.add_vertex(p0)
	return st.commit()

func _prop(parent: Node3D, point: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var slab := CrownModel.slab(size, mat)
	slab.position = point
	parent.add_child(slab)
	return slab

func _box(point: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	body.position = point
	body.add_child(CrownModel.slab(size, mat))
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	return body

func _make_audio() -> void:
	for name in ["interview", "wake", "care", "obstacle", "better", "invitation"]:
		clips[name] = load("res://assets/audio/crown/opening/%s.wav" % name) as AudioStream
	for line in LINES:
		_speech_duration += (clips[line[0]] as AudioStream).get_length() + 0.55
	_voice_bus = "OpeningVoice_%d" % get_instance_id()
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, _voice_bus)
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 16000
	AudioServer.add_bus_effect(index, _lowpass)
	audio = AudioStreamPlayer.new()
	audio.bus = _voice_bus
	audio.volume_db = -4
	add_child(audio)
	stress_audio = AudioStreamPlayer.new()
	stress_audio.volume_db = -15
	stress_audio.stream = _stress_stream()
	add_child(stress_audio)

func _stress_stream() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	samples.resize(22050 * 9 * 2)
	for index in 22050 * 9:
		var t := float(index) / 22050
		var beat := fmod(t, 0.83)
		var pulse := exp(-beat * 23) + 0.45 * exp(-absf(beat - 0.16) * 36)
		var heart := sin(TAU * 53 * t) * pulse * 0.55
		var tinnitus := sin(TAU * 1750 * t) * 0.045 * minf(t, 1.0)
		var envelope := clampf((9 - t) / 2, 0, 1)
		samples.encode_s16(index * 2, int((heart + tinnitus) * envelope * 25000))
	stream.data = samples
	return stream

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask = ShaderMaterial.new()
	mask.shader = BLINK_SHADER
	overlay.material = mask
	layer.add_child(overlay)

	subtitle = CrystalStyle.make_etched_label("", 26, CrystalStyle.TEXT_PRIMARY, 600, false, 1)
	subtitle.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	subtitle.offset_top = -140
	subtitle.offset_bottom = -52
	subtitle.offset_left = 140
	subtitle.offset_right = -140
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.add_child(subtitle)

	skip_button = Button.new()
	skip_button.text = "跳过演出  ·  SKIP"
	skip_button.custom_minimum_size = Vector2(204, 42)
	skip_button.position = Vector2(28, 28)
	CrystalStyle.style_button(skip_button, false, CrystalStyle.DUAL_BRONZE_CORE, 15)
	var skip_normal := CrystalStyle.make_flat_stylebox(
		Color(0.036, 0.042, 0.055, 0.88),
		CrystalStyle.DUAL_BRONZE_CORE.lerp(CrystalStyle.COLD_SLATE_RIM, 0.38),
		1, 16, 8, 2
	)
	skip_normal.border_width_left = 3
	skip_button.add_theme_stylebox_override("normal", skip_normal)
	skip_button.pressed.connect(skip)
	layer.add_child(skip_button)

	motion_button = CheckButton.new()
	motion_button.text = "减少镜头移动 / 无模糊"
	motion_button.set_pressed_no_signal(reduced_motion)
	motion_button.position = Vector2(28, 80)
	motion_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	motion_button.add_theme_font_override("font", CrystalStyle.font_sans(600))
	motion_button.add_theme_font_size_override("font_size", 15)
	motion_button.add_theme_color_override("font_color", CrystalStyle.TEXT_PRIMARY)
	motion_button.add_theme_color_override("font_hover_color", Color("f4f1ea"))
	motion_button.add_theme_color_override("font_focus_color", Color("f4f1ea"))
	motion_button.add_theme_color_override("font_pressed_color", Color("f4f1ea"))
	motion_button.add_theme_color_override("font_hover_pressed_color", Color("f4f1ea"))
	CrystalStyle.apply_text_relief(motion_button, 15)
	var motion_normal := CrystalStyle.make_flat_stylebox(
		Color(0.036, 0.042, 0.055, 0.86), CrystalStyle.MUTED_SLATE_LIP, 1, 14, 7, 2
	)
	var motion_hover := CrystalStyle.make_flat_stylebox(
		Color(0.068, 0.078, 0.098, 0.92), CrystalStyle.COLD_SLATE_RIM, 1, 14, 7, 2
	)
	var motion_pressed := CrystalStyle.make_flat_stylebox(
		Color(0.052, 0.060, 0.076, 0.92), CrystalStyle.DUAL_BRONZE_CORE, 1, 14, 7, 2
	)
	motion_pressed.border_width_left = 3
	motion_button.add_theme_stylebox_override("normal", motion_normal)
	motion_button.add_theme_stylebox_override("hover", motion_hover)
	motion_button.add_theme_stylebox_override("focus", motion_hover)
	motion_button.add_theme_stylebox_override("pressed", motion_pressed)
	motion_button.add_theme_stylebox_override("hover_pressed", motion_pressed)
	motion_button.toggled.connect(func(value: bool): reduced_motion = value)
	layer.add_child(motion_button)

	title_panel = PanelContainer.new()
	title_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	title_panel.offset_left = -310
	title_panel.offset_top = -222
	title_panel.offset_right = 310
	title_panel.offset_bottom = 222
	var title_style := CrystalStyle.make_flat_stylebox(CrystalStyle.OBSIDIAN_CARD, CrystalStyle.COLD_SLATE_RIM, 1, 0, 0, 0)
	title_panel.add_theme_stylebox_override("panel", title_style)

	var title_shell := VBoxContainer.new()
	title_shell.add_theme_constant_override("separation", 0)
	title_panel.add_child(title_shell)

	var crown_bar := ColorRect.new()
	crown_bar.color = CrystalStyle.DUAL_BRONZE_CORE
	crown_bar.custom_minimum_size.y = 5
	crown_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_shell.add_child(crown_bar)

	var title_pad := MarginContainer.new()
	title_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		title_pad.add_theme_constant_override("margin_" + side, 42)
	for side in ["top", "bottom"]:
		title_pad.add_theme_constant_override("margin_" + side, 26)
	title_shell.add_child(title_pad)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 16)
	title_pad.add_child(column)

	var eye_wrap := CenterContainer.new()
	eye_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(eye_wrap)
	eye_wrap.add_child(CrystalStyle.make_eyebrow("THRESHOLD  //  心智之门", CrystalStyle.MUTED_BRONZE, 13))

	var title_logo := TextureRect.new()
	title_logo.name = "TitleLogo"
	title_logo.texture = LOGO_TEXTURE
	title_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_logo.custom_minimum_size = Vector2(360.0, 198.0)
	title_logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(title_logo)

	var tagline := CrystalStyle.make_etched_label("在停摆的那一刻，醒来。", 19, CrystalStyle.TEXT_SECONDARY, 500, false, 2)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tagline)

	var begin := Button.new()
	begin.text = "开始挑战  →"
	begin.custom_minimum_size = Vector2(280, 52)
	begin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	CrystalStyle.style_button(begin, true, CrystalStyle.DUAL_BRONZE_CORE, 20)
	begin.pressed.connect(start)
	column.add_child(begin)
	layer.add_child(title_panel)
	skip_button.hide()

func start() -> void:
	if phase != Phase.TITLE:
		return
	title_panel.hide()
	skip_button.show()
	_enter(Phase.FALL)

func skip() -> void:
	if phase in [Phase.PLAYABLE, Phase.COMPLETE]:
		return
	title_panel.hide()
	audio.stop()
	stress_audio.stop()
	_enter(Phase.CROWNING)
	phase_time = duration(Phase.CROWNING)
	_apply_frame()
	_release_control()

func allow_entry_retry() -> void:
	player.position.z = -12.0
	phase = Phase.PLAYABLE

func duration(value: int) -> float:
	match value:
		Phase.FALL: return maxf(7.0, (clips["interview"] as AudioStream).get_length())
		Phase.BLINK: return 4.0
		Phase.BODY: return 5.0
		Phase.ENCOUNTER: return _speech_duration
		Phase.CROWNING: return 6.0
	return INF

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if get_tree().paused or phase in [Phase.TITLE, Phase.COMPLETE]:
		return
	_update_gate_ambience(delta)
	if phase == Phase.PLAYABLE:
		crown.global_transform = CrownModel.worn_transform(player._head)
		if player.position.z < -13.0:
			phase = Phase.COMPLETE
			entry_count += 1
			combat_entry_requested.emit()
		return
	phase_time += delta
	_apply_frame()
	if phase_time >= duration(phase):
		if phase == Phase.CROWNING:
			_release_control()
		else:
			_enter(phase + 1)

func _update_gate_ambience(delta: float) -> void:
	_ambient_time += delta
	var pulse := 0.5 + 0.5 * sin(_ambient_time * 1.65)
	if _beacon_mat != null:
		_beacon_mat.set_shader_parameter("inner_energy", lerpf(0.62, 0.90, pulse))
	if is_instance_valid(_portal_light):
		_portal_light.light_energy = lerpf(1.10, 1.48, pulse) + _gate_open_amount * 0.45
	for i in _gate_shards.size():
		var shard := _gate_shards[i]
		if not is_instance_valid(shard):
			continue
		var base := _gate_shard_bases[i]
		if reduced_motion:
			shard.position = base
		else:
			var dir := -1.0 if i == 0 else 1.0
			shard.position = base + Vector3(0.0, sin(_ambient_time * 1.15 + float(i) * PI * 0.5) * 0.08, 0.0)
			shard.rotation.y = dir * (0.35 + _ambient_time * 0.22)

func _enter(value: int) -> void:
	phase = value
	phase_time = 0.0
	phase_changed.emit(phase)
	if phase == Phase.FALL:
		audio.stream = clips["interview"]
		audio.play()
		spoken.append("interview")
		stress_audio.play()
		subtitle.text = "请用一分钟解释，为什么我们应该选你？"
	elif phase == Phase.BLINK:
		audio.stop()
		stress_audio.stop()
		subtitle.text = ""
	elif phase == Phase.BODY:
		subtitle.text = ""
	elif phase == Phase.ENCOUNTER:
		if not is_instance_valid(crown_voice_dsp):
			crown_voice_dsp = CrownVoiceDSP.new()
			crown_voice_dsp.setup(audio,0.5)
			add_child(crown_voice_dsp)
		_lowpass.cutoff_hz = 16000
		audio.pitch_scale = 1.0
		audio.volume_db = -4
		crown.show()
	elif phase == Phase.CROWNING:
		audio.stop()
		if is_instance_valid(crown_voice_dsp): crown_voice_dsp.flush_tail()
		subtitle.text = ""
	_apply_frame()

func _apply_frame() -> void:
	var t := phase_time
	var openness := 1.0
	var defocus := 0.0
	var whiteout := 0.0
	var flash := 0.0
	match phase:
		Phase.FALL:
			openness = 0.0
			var sink := smoothstep(1.5, duration(phase), t)
			_lowpass.cutoff_hz = lerpf(16000, 420, sink)
			audio.pitch_scale = lerpf(1.0, 0.78, sink)
			audio.volume_db = lerpf(-4, -24, sink)
			subtitle.modulate.a = 1.0 - smoothstep(2.0, 5.0, t)
		Phase.BLINK:
			openness = smoothstep(0.35, 1.25, t) * (1.0 - smoothstep(1.3, 1.6, t)) + smoothstep(2.0, 3.4, t)
			blink_count = (1 if t > 0.35 else 0) + (1 if t > 2.0 else 0)
			defocus = (1.0 - smoothstep(2.6, 4.0, t)) * 4.0
			whiteout = (1.0 - smoothstep(2.8, 4.0, t)) * 0.75
		Phase.BODY:
			player._pitch = lerpf(0, deg_to_rad(-58 if reduced_motion else -72), smoothstep(0, 2.0, t))
			player._apply_look()
		Phase.ENCOUNTER:
			player._pitch = lerpf(deg_to_rad(-58 if reduced_motion else -72), 0, smoothstep(0, 1.8, t))
			player._apply_look()
			crown.scale = Vector3.ONE
			crown.position = Vector3(0, 1.75 + (0.0 if reduced_motion else sin(t * 1.3) * 0.035), 1.35)
			var end := 0.0
			for index in LINES.size():
				end += (clips[LINES[index][0]] as AudioStream).get_length() + 0.55
				if t < end:
					if _line_index != index:
						_line_index = index
						audio.stream = clips[LINES[index][0]]
						audio.play()
						spoken.append(LINES[index][0])
						subtitle.text = LINES[index][1]
					break
			subtitle.modulate.a = 1.0
		Phase.CROWNING:
			crown.show()
			var p := smoothstep(0, 3.7, t)
			crown.global_position = Vector3(0,1.75,1.35).lerp(CrownModel.worn_transform(player._head).origin,p) + Vector3.UP * sin(p * PI) * 0.55
			if p > 0.92 and not crown.worn:
				crown.set_worn(true)
			crown.scale = Vector3.ONE
			camera.position.y = 0.0 if reduced_motion else -sin(clampf((t - 3.4) / 0.65, 0, 1) * PI) * 0.055
			flash = sin(clampf((t - 3.5) / 0.8, 0, 1) * PI) * 0.35
			_open_doors(smoothstep(4.0, 6.0, t))
	mask.set_shader_parameter("openness", openness)
	mask.set_shader_parameter("defocus", 0.0 if reduced_motion else defocus)
	mask.set_shader_parameter("whiteout", whiteout)
	mask.set_shader_parameter("crown_flash", flash)

func _open_doors(amount: float) -> void:
	_gate_open_amount = amount
	for index in doors.size():
		doors[index].position.x = (-1.0 if index == 0 else 1.0) * lerpf(1.65, 5.3, amount)

func _release_control() -> void:
	phase = Phase.PLAYABLE
	control_released = true
	phase_changed.emit(phase)
	mask.set_shader_parameter("openness", 1.0)
	mask.set_shader_parameter("defocus", 0.0)
	mask.set_shader_parameter("whiteout", 0.0)
	mask.set_shader_parameter("crown_flash", 0.0)
	camera.position = Vector3.ZERO
	player._pitch = 0.0
	player._apply_look()
	player.set_weapon_held(false)
	player.melee.hide()
	crown.set_worn(true)
	crown.global_transform = CrownModel.worn_transform(player._head)
	crown.reparent(player, true)
	_open_doors(1.0)
	skip_button.hide()
	motion_button.hide()
	subtitle.text = "WASD 移动 · 向前穿过心智之门"
	subtitle.modulate.a = 1.0
	_set_control(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _set_control(enabled: bool) -> void:
	player.set_process(enabled)
	player.set_physics_process(enabled)
	player.set_process_unhandled_input(enabled)
	for component in [player.weapon, player.melee, player.dash, player.shield, player.combat_traits]:
		component.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	var voice := player.get_node_or_null("CrownVoiceSystem")
	if voice != null:
		voice.process_mode = Node.PROCESS_MODE_DISABLED
		if voice.has_method("set_cinematic_hidden"):
			voice.call("set_cinematic_hidden", true)
		elif voice is Node3D:
			voice.hide()

func _exit_tree() -> void:
	for source in [audio, stress_audio]:
		if is_instance_valid(source):
			source.stop()
			source.stream = null
	var index := AudioServer.get_bus_index(_voice_bus)
	if index > 0:
		AudioServer.remove_bus(index)
