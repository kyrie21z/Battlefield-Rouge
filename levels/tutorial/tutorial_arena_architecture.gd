class_name TutorialArenaArchitecture
extends RefCounted
## Builds the dedicated Ultra-1 anti-plastic Crystal Obsidian + Honed Stone +
## Bronze 3D Tutorial Courtyard.
## Rules enforced:
## - Every procedural StaticBody3D sets position/transform BEFORE add_child().
## - Zero raw unshaded materials (SHADING_MODE_UNSHADED forbidden).
## - Zero big white text signboards over the North Exit Arch.

const DEFAULT_ENV := preload("res://environments/default_env.tres")

const CONCEPT_ORB_MODELS := {
	"hammer": "res://assets/models/orbs/orb_hammer.glb",
	"resonance": "res://assets/models/orbs/orb_resonance_fruit.glb",
	"vitality": "res://assets/models/orbs/orb_vitality.glb",
}
const RELIC_TARGET_EXTENT := 0.84
const RIFT_DISPLAY_SCALE := 0.42

const COURT_HALF_X := 11.0
const COURT_Z_MIN := -16.5
const COURT_Z_MAX := 14.5
const EXIT_ARCH_Z := -15.2
const JUMP_STEP_POS := Vector3(0.0, 0.32, 5.4)
const JUMP_STEP_SIZE := Vector3(6.4, 0.64, 3.0)
const STEP1_BEACON_POS := Vector3(0.0, 0.64, 5.2)
const COMBAT_ALTAR_POS := Vector3(0.0, 0.0, -5.5)


static func build(root: Node3D) -> Dictionary:
	var result: Dictionary = {}

	var base_preset := MonumentOptics.realm_preset("stasis_hub")
	var floor_cfg: Dictionary = (base_preset["floor"] as Dictionary).duplicate(true)
	floor_cfg["albedo"] = Color("343946")
	floor_cfg["vein"] = Color("1f2430")
	floor_cfg["roughness_min"] = 0.44
	floor_cfg["roughness_max"] = 0.72
	floor_cfg["micro_scale"] = 2.4

	var wall_cfg: Dictionary = (base_preset["wall"] as Dictionary).duplicate(true)
	wall_cfg["albedo"] = Color("9a978f")
	wall_cfg["vein"] = Color("626670")
	wall_cfg["roughness_min"] = 0.56
	wall_cfg["roughness_max"] = 0.84

	var env_cfg: Dictionary = (base_preset["env"] as Dictionary).duplicate(true)
	env_cfg["fog_color"] = Color("1e2536")
	env_cfg["fog_density"] = 0.0085
	env_cfg["ambient_color"] = Color("6c7994")
	env_cfg["ambient_energy"] = 0.58

	var floor_mat := MonumentOptics.make_stone_material(floor_cfg, true)
	var wall_mat := MonumentOptics.make_stone_material(wall_cfg, false)
	var obsidian_mat := MonumentOptics.make_obsidian_material(Color("171c28"))
	var bronze_mat := MonumentOptics.make_trim_material(Color("c6a265"), 0.34, 0.86)
	var slate_trim_mat := MonumentOptics.make_trim_material(Color("455066"), 0.46, 0.65)

	# WorldEnvironment + Sun + Volumetric Shafts + ReflectionProbe
	var world_env := WorldEnvironment.new()
	world_env.name = "TutorialEnvironment"
	var env := DEFAULT_ENV.duplicate() as Environment
	MonumentOptics.configure_environment(env, env_cfg)
	world_env.environment = env
	root.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "TutorialSun"
	MonumentOptics.configure_sun(sun, Vector3(-42.0, 28.0, 0.0), Color("ffe4be"), 1.38, 95.0)
	root.add_child(sun)

	var arch_root := Node3D.new()
	arch_root.name = "Architecture"
	root.add_child(arch_root)

	# Warm & cool contrasting directional accent shafts across the courtyard.
	MonumentOptics.add_volumetric_shaft(
		arch_root, Vector3(-6.5, 13.0, -10.5), Vector3(0.0, 0.6, -5.5),
		Color("ffdca8"), 8.5, 2.8, 36.0, 36.0, false
	)
	MonumentOptics.add_volumetric_shaft(
		arch_root, Vector3(7.5, 12.0, 6.0), Vector3(0.0, 0.6, 5.2),
		Color("8fc6e8"), 6.2, 2.2, 30.0, 34.0, false
	)
	MonumentOptics.add_reflection_probe(arch_root, Vector3(32.0, 18.0, 42.0), Vector3(0.0, 5.5, -1.0), 1.0)

	# Main honed-slate courtyard floor deck + recessed obsidian sub-plinth
	_solid_box(arch_root, "MainDeck", Vector3(0.0, -0.45, -1.0), Vector3(22.0, 0.9, 31.0), floor_mat, true)
	_solid_box(arch_root, "UnderPlinth", Vector3(0.0, -1.55, -1.0), Vector3(23.2, 1.3, 32.2), obsidian_mat, false)

	# Central ceremonial obsidian runway inlaid with bronze strips
	_decor_box(arch_root, "CentralRunway", Vector3(0.0, 0.012, -1.0), Vector3(5.6, 0.024, 29.0), obsidian_mat)
	for side: float in [-1.0, 1.0]:
		_decor_box(arch_root, "RunwayBronze_%d" % int(side), Vector3(side * 2.86, 0.018, -1.0), Vector3(0.11, 0.032, 29.0), bronze_mat)
		_decor_box(arch_root, "OuterGutter_%d" % int(side), Vector3(side * 8.4, 0.016, -1.0), Vector3(0.08, 0.024, 28.0), slate_trim_mat)

	# South player spawn octagonal dais
	_facet_prism(arch_root, "SpawnDaisOuter", Vector3(0.0, 0.04, 10.8), 2.55, 2.75, 0.08, 8, obsidian_mat)
	_facet_prism(arch_root, "SpawnDaisTrim", Vector3(0.0, 0.055, 10.8), 2.38, 2.42, 0.04, 8, bronze_mat)

	# Central combat & dodge focal altar (z = -5.5)
	_facet_prism(arch_root, "CombatAltarOuter", Vector3(0.0, 0.025, COMBAT_ALTAR_POS.z), 3.4, 3.65, 0.05, 8, obsidian_mat)
	_facet_prism(arch_root, "CombatAltarTrim", Vector3(0.0, 0.045, COMBAT_ALTAR_POS.z), 3.15, 3.22, 0.03, 8, bronze_mat)
	_facet_prism(arch_root, "CombatAltarInner", Vector3(0.0, 0.055, COMBAT_ALTAR_POS.z), 1.55, 1.62, 0.025, 8, bronze_mat)

	# Perimeter low balustrades, faceted obsidian/stone colonnade & high BOUNDARY barriers
	_solid_box(arch_root, "SouthParapet", Vector3(0.0, 0.55, 14.3), Vector3(22.0, 1.1, 0.45), wall_mat, true)
	_decor_box(arch_root, "SouthParapetCap", Vector3(0.0, 1.13, 14.3), Vector3(22.2, 0.08, 0.56), bronze_mat)
	_boundary_wall(arch_root, "SouthBoundary", Vector3(0.0, 12.0, 14.5), Vector3(22.6, 24.0, 0.4))

	for side: float in [-1.0, 1.0]:
		_solid_box(arch_root, "SideParapet_%d" % int(side), Vector3(side * 10.78, 0.52, -1.0), Vector3(0.45, 1.04, 31.0), wall_mat, true)
		_decor_box(arch_root, "SideParapetCap_%d" % int(side), Vector3(side * 10.78, 1.06, -1.0), Vector3(0.54, 0.08, 31.1), bronze_mat)
		_boundary_wall(arch_root, "SideBoundary_%d" % int(side), Vector3(side * 11.0, 12.0, -1.0), Vector3(0.4, 24.0, 31.4))
		# Open colonnade beam
		_decor_box(arch_root, "ColonnadeBeam_%d" % int(side), Vector3(side * 9.85, 6.45, -1.0), Vector3(1.5, 0.55, 30.6), wall_mat)
		_decor_box(arch_root, "ColonnadeBeamTrim_%d" % int(side), Vector3(side * 9.15, 6.18, -1.0), Vector3(0.12, 0.1, 30.4), bronze_mat)
		for idx in 6:
			var pz := 11.5 - float(idx) * 5.0
			_facet_prism(arch_root, "PillarBase_%d_%d" % [int(side), idx], Vector3(side * 9.85, 0.22, pz), 0.88, 0.96, 0.44, 6, obsidian_mat)
			_facet_prism(arch_root, "PillarShaft_%d_%d" % [int(side), idx], Vector3(side * 9.85, 3.25, pz), 0.56, 0.64, 5.65, 6, wall_mat)
			_facet_prism(arch_root, "PillarCollar_%d_%d" % [int(side), idx], Vector3(side * 9.85, 5.96, pz), 0.72, 0.62, 0.22, 6, bronze_mat)
			_solid_collider(arch_root, "PillarCol_%d_%d" % [int(side), idx], Vector3(side * 9.85, 3.1, pz), Vector3(1.2, 6.2, 1.2))
			# Subtle warm crystal sconce tucked on inner face of every second pillar
			if idx % 2 == 1:
				var sconce_mat := _make_crystal_glow_material(Color("f0c47a"), 1.6)
				_facet_prism(arch_root, "Sconce_%d_%d" % [int(side), idx], Vector3(side * 9.22, 2.75, pz), 0.08, 0.14, 0.52, 6, sconce_mat)
				var sconce_light := OmniLight3D.new()
				sconce_light.position = Vector3(side * 8.6, 2.8, pz)
				sconce_light.light_color = Color("ffd79c")
				sconce_light.light_energy = 0.75
				sconce_light.omni_range = 8.5
				arch_root.add_child(sconce_light)

	# Distant floating obsidian monolith silhouettes in the mist sea (scenic only)
	var monolith_coords: Array[Vector4] = [
		Vector4(-22.0, -4.0, -24.0, 26.0),
		Vector4(23.0, -3.0, -26.0, 28.0),
		Vector4(-19.5, -5.0, 4.0, 20.0),
		Vector4(20.5, -5.0, 6.0, 22.0),
		Vector4(-14.0, -6.0, -34.0, 32.0),
		Vector4(15.0, -6.0, -35.0, 30.0),
		Vector4(0.0, -10.0, -44.0, 38.0),
	]
	for i in monolith_coords.size():
		var m := monolith_coords[i]
		_facet_prism(arch_root, "DistantMonolith_%d" % i, Vector3(m.x, m.y, m.z), 2.1, 3.4, m.w, 6, obsidian_mat)

	# Step 1 Low Tiered Jump Platform & Glowing Faceted Crystal Waypoint Beacon
	var step1_root := Node3D.new()
	step1_root.name = "Step1JumpZone"
	root.add_child(step1_root)
	_solid_box(step1_root, "JumpDaisBody", JUMP_STEP_POS, JUMP_STEP_SIZE, obsidian_mat, true)
	_decor_box(step1_root, "JumpDaisTop", Vector3(0.0, JUMP_STEP_POS.y + JUMP_STEP_SIZE.y * 0.5 + 0.015, JUMP_STEP_POS.z), Vector3(JUMP_STEP_SIZE.x - 0.18, 0.03, JUMP_STEP_SIZE.z - 0.18), floor_mat)
	_decor_box(step1_root, "JumpDaisFrontLip", Vector3(0.0, JUMP_STEP_POS.y + JUMP_STEP_SIZE.y * 0.5 - 0.03, JUMP_STEP_POS.z + JUMP_STEP_SIZE.z * 0.5 + 0.02), Vector3(JUMP_STEP_SIZE.x + 0.06, 0.08, 0.08), bronze_mat)
	_decor_box(step1_root, "JumpDaisBackLip", Vector3(0.0, JUMP_STEP_POS.y + JUMP_STEP_SIZE.y * 0.5 - 0.03, JUMP_STEP_POS.z - JUMP_STEP_SIZE.z * 0.5 - 0.02), Vector3(JUMP_STEP_SIZE.x + 0.06, 0.08, 0.08), bronze_mat)

	var beacon_root := Node3D.new()
	beacon_root.name = "Step1Beacon"
	beacon_root.position = STEP1_BEACON_POS
	step1_root.add_child(beacon_root)
	var beacon_mat := _make_crystal_glow_material(Color("66d4e6"), 2.4)
	var beacon_ring_mat := _make_crystal_glow_material(Color("e6c078"), 1.6)
	var beacon_crystal := _facet_prism(beacon_root, "BeaconCrystal", Vector3(0.0, 1.15, 0.0), 0.04, 0.32, 0.95, 6, beacon_mat)
	_facet_prism(beacon_root, "BeaconCrystalLower", Vector3(0.0, 0.45, 0.0), 0.32, 0.04, 0.45, 6, beacon_mat)
	_facet_ring(beacon_root, "BeaconRing", Vector3(0.0, 0.06, 0.0), 1.35, 0.055, beacon_ring_mat)
	var beacon_light := OmniLight3D.new()
	beacon_light.name = "BeaconLight"
	beacon_light.position = Vector3(0.0, 1.3, 0.0)
	beacon_light.light_color = Color("7be0f0")
	beacon_light.light_energy = 2.6
	beacon_light.omni_range = 7.5
	beacon_root.add_child(beacon_light)

	result["step1_beacon"] = beacon_root
	result["step1_crystal"] = beacon_crystal
	result["step1_light"] = beacon_light

	# Step 5 Four Core Concept Demonstration Pedestals (North Gallery)
	var gallery_root := Node3D.new()
	gallery_root.name = "ConceptGallery"
	root.add_child(gallery_root)
	var pedestals: Array[Dictionary] = []
	var ped_positions: Array[Vector3] = [
		Vector3(-4.65, 0.0, -9.5),
		Vector3(-1.62, 0.0, -10.35),
		Vector3(1.62, 0.0, -10.35),
		Vector3(4.65, 0.0, -9.5),
	]
	for idx in TutorialState.CONCEPT_SPECS.size():
		var spec := TutorialState.CONCEPT_SPECS[idx]
		var info := TutorialState.concept_display_data(spec)
		var pos := ped_positions[idx]
		var ped := _build_concept_pedestal(gallery_root, info, pos, obsidian_mat, wall_mat, bronze_mat)
		pedestals.append(ped)
	result["gallery_root"] = gallery_root
	result["pedestals"] = pedestals

	# North Ceremonial Exit Arch — STRICTLY NO big white signboard on top!
	var gate_root := Node3D.new()
	gate_root.name = "ExitArch"
	gate_root.position = Vector3(0.0, 0.0, EXIT_ARCH_Z)
	root.add_child(gate_root)

	for side: float in [-1.0, 1.0]:
		_solid_box(gate_root, "ArchWall_%d" % int(side), Vector3(side * 7.1, 3.0, 0.0), Vector3(7.6, 6.0, 0.52), wall_mat, true)
		_boundary_wall(gate_root, "ArchWallHigh_%d" % int(side), Vector3(side * 7.1, 12.0, 0.0), Vector3(7.6, 24.0, 0.52))
		_facet_prism(gate_root, "ArchPylon_%d" % int(side), Vector3(side * 3.15, 3.05, 0.16), 0.72, 0.84, 6.1, 6, obsidian_mat)
		_facet_prism(gate_root, "ArchPylonTrim_%d" % int(side), Vector3(side * 3.15, 5.75, 0.16), 0.88, 0.76, 0.28, 6, bronze_mat)
		_solid_collider(gate_root, "ArchPylonCol_%d" % int(side), Vector3(side * 3.15, 3.05, 0.16), Vector3(1.3, 6.1, 1.3))
	# Clean faceted obsidian + bronze crystal lintel (NO text panel above!)
	_decor_box(gate_root, "ArchLintelCore", Vector3(0.0, 5.95, 0.14), Vector3(7.5, 0.62, 0.92), obsidian_mat)
	_decor_box(gate_root, "ArchLintelBronze", Vector3(0.0, 5.62, 0.18), Vector3(7.2, 0.1, 0.98), bronze_mat)
	_facet_prism(gate_root, "ArchCrest", Vector3(0.0, 6.55, 0.14), 0.18, 0.75, 0.68, 6, bronze_mat)
	_decor_box(gate_root, "ArchThreshold", Vector3(0.0, 0.02, 0.12), Vector3(5.6, 0.04, 0.55), bronze_mat)

	var portal := ObsidianAstrolabePortal.new()
	portal.name = "ExitAstrolabePortal"
	portal.position = Vector3(0.0, 0.0, -0.25)
	portal.configure(
		ObsidianAstrolabePortal.Preset.HUB_THRESHOLD,
		"stasis_hub",
		Color("d8be82"),
		ObsidianAstrolabePortal.PortalState.LOCKED,
		0.0
	)
	gate_root.add_child(portal)

	var exit_light := OmniLight3D.new()
	exit_light.name = "ExitArchLight"
	exit_light.position = Vector3(0.0, 2.7, 0.85)
	exit_light.light_color = Color("f2cf84")
	exit_light.light_energy = 0.45
	exit_light.omni_range = 10.0
	gate_root.add_child(exit_light)

	# Backstop behind portal so player walking through doesn't fall out of world before transition
	_solid_box(gate_root, "PortalBackDeck", Vector3(0.0, -0.45, -2.0), Vector3(8.0, 0.9, 4.0), obsidian_mat, true)
	_boundary_wall(gate_root, "PortalBackWall", Vector3(0.0, 4.0, -3.4), Vector3(8.0, 12.0, 0.4))

	result["exit_portal"] = portal
	result["exit_light"] = exit_light
	result["exit_arch_z"] = EXIT_ARCH_Z
	return result


static func _build_concept_pedestal(
	parent: Node3D,
	info: Dictionary,
	pos: Vector3,
	obsidian_mat: Material,
	wall_mat: Material,
	bronze_mat: Material
) -> Dictionary:
	var id := str(info["id"])
	var accent: Color = info["accent"]
	var ped_root := Node3D.new()
	ped_root.name = "Pedestal_%s" % id
	ped_root.position = pos
	parent.add_child(ped_root)

	# Multi-tier faceted hexagonal obsidian & stone plinth
	_facet_prism(ped_root, "Base", Vector3(0.0, 0.12, 0.0), 0.92, 1.05, 0.24, 6, obsidian_mat)
	_facet_prism(ped_root, "Column", Vector3(0.0, 0.68, 0.0), 0.56, 0.68, 0.92, 6, wall_mat)
	_facet_prism(ped_root, "Collar", Vector3(0.0, 1.18, 0.0), 0.72, 0.60, 0.14, 6, bronze_mat)
	_solid_collider(ped_root, "PedCol", Vector3(0.0, 0.62, 0.0), Vector3(1.15, 1.24, 1.15))

	# Canonical 3D concept relic: real .glb crystal orbs for Hammer / Fruit / Vitality,
	# and a scaled procedural RiftPortal shrine for Subconscious Rift.
	var relic_pivot := Node3D.new()
	relic_pivot.name = "RelicPivot"
	var relic_base_y := 1.92
	var relic_bob_amp := 0.065
	var relic_spin_speed := 0.65
	var model_type := "glb"
	var model_path := ""
	var rift_portal: RiftPortal = null

	if id == "rift":
		model_type = "rift_portal"
		relic_base_y = 1.25
		relic_bob_amp = 0.0
		relic_spin_speed = 0.0
		relic_pivot.position = Vector3(0.0, relic_base_y, 0.0)
		ped_root.add_child(relic_pivot)

		rift_portal = RiftPortal.new()
		rift_portal.name = "TutorialRiftPortal"
		rift_portal.altar_mode = false
		rift_portal.free_entry = true
		rift_portal.combat_locked = false
		rift_portal.scale = Vector3.ONE * RIFT_DISPLAY_SCALE
		relic_pivot.add_child(rift_portal)
		if rift_portal.is_inside_tree():
			_configure_rift_display(rift_portal)
		else:
			rift_portal.ready.connect(_configure_rift_display.bind(rift_portal), Object.CONNECT_ONE_SHOT)
	else:
		relic_pivot.position = Vector3(0.0, relic_base_y, 0.0)
		ped_root.add_child(relic_pivot)
		model_path = str(CONCEPT_ORB_MODELS.get(id, ""))
		if not model_path.is_empty():
			var packed := load(model_path) as PackedScene
			if packed != null:
				var relic_inst := packed.instantiate() as Node3D
				if relic_inst != null:
					relic_inst.name = "CrystalRelicModel"
					relic_pivot.add_child(relic_inst)
					_prepare_relic_instance(relic_inst, RELIC_TARGET_EXTENT)

	var relic_mat := _make_crystal_glow_material(accent, 2.2)

	var light := OmniLight3D.new()
	light.name = "RelicLight"
	light.position = Vector3(0.0, 1.95, 0.45)
	light.light_color = accent.lerp(Color("fff0d4"), 0.25)
	light.light_energy = 1.65
	light.omni_range = 5.4
	ped_root.add_child(light)

	# Grounded angled obsidian lectern plaque on the front face (clean etched Crystal look)
	var plaque := Node3D.new()
	plaque.name = "Plaque"
	plaque.position = Vector3(0.0, 0.76, 0.68)
	plaque.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
	ped_root.add_child(plaque)
	_decor_box(plaque, "PlaqueSlab", Vector3(0.0, 0.0, -0.03), Vector3(1.94, 0.66, 0.06), obsidian_mat)
	_decor_box(plaque, "PlaqueAccentBar", Vector3(0.0, 0.30, 0.0), Vector3(1.86, 0.04, 0.032), relic_mat)

	var title_lbl := Label3D.new()
	title_lbl.name = "TitleLabel"
	title_lbl.text = str(info["title"])
	title_lbl.position = Vector3(0.0, 0.11, 0.018)
	title_lbl.pixel_size = 0.0054
	title_lbl.font_size = 50
	title_lbl.modulate = Color("faf5ea")
	title_lbl.outline_size = 8
	title_lbl.outline_modulate = Color("0c0f16")
	title_lbl.shaded = true
	title_lbl.no_depth_test = false
	plaque.add_child(title_lbl)

	var sub_lbl := Label3D.new()
	sub_lbl.name = "SubtitleLabel"
	sub_lbl.text = str(info["subtitle"])
	sub_lbl.position = Vector3(0.0, -0.12, 0.018)
	sub_lbl.pixel_size = 0.0044
	sub_lbl.font_size = 32
	sub_lbl.modulate = accent.lerp(Color("f7efe0"), 0.55)
	sub_lbl.outline_size = 6
	sub_lbl.outline_modulate = Color("0b0e14")
	sub_lbl.shaded = true
	sub_lbl.no_depth_test = false
	plaque.add_child(sub_lbl)

	var desc := info.duplicate()
	desc["root"] = ped_root
	desc["relic"] = relic_pivot
	desc["light"] = light
	desc["position"] = pos
	desc["interacted"] = false
	desc["model_type"] = model_type
	desc["model_path"] = model_path
	desc["rift_portal"] = rift_portal
	desc["relic_base_y"] = relic_base_y
	desc["relic_bob_amp"] = relic_bob_amp
	desc["relic_spin_speed"] = relic_spin_speed
	return desc


static func _configure_rift_display(rift_portal: RiftPortal) -> void:
	for hide_name in ["RiftTitle", "RiftStatus", "RiftCrystalLight"]:
		var node := rift_portal.get_node_or_null(hide_name) as Node3D
		if node != null:
			node.visible = false
	_configure_relic_meshes(rift_portal)


static func _prepare_relic_instance(root: Node3D, target_extent: float) -> void:
	var bounds := _collect_mesh_bounds(root, Transform3D.IDENTITY)
	var max_dim := maxf(maxf(bounds.size.x, bounds.size.y), bounds.size.z)
	if max_dim > 0.001:
		var scale_factor := target_extent / max_dim
		root.scale = Vector3.ONE * scale_factor
		root.position = -bounds.get_center() * scale_factor
	_configure_relic_meshes(root)


static func _collect_mesh_bounds(node: Node, parent_xform: Transform3D) -> AABB:
	var xform := parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform
	var merged := AABB()
	var has_any := false
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			merged = _transform_aabb(mi.mesh.get_aabb(), xform)
			has_any = true
	for child in node.get_children():
		var child_aabb := _collect_mesh_bounds(child, xform)
		if child_aabb.size.length_squared() > 0.0:
			if has_any:
				merged = merged.merge(child_aabb)
			else:
				merged = child_aabb
				has_any = true
	return merged


static func _transform_aabb(aabb: AABB, xform: Transform3D) -> AABB:
	var corners: Array[Vector3] = [
		Vector3(aabb.position.x, aabb.position.y, aabb.position.z),
		Vector3(aabb.end.x, aabb.position.y, aabb.position.z),
		Vector3(aabb.position.x, aabb.end.y, aabb.position.z),
		Vector3(aabb.position.x, aabb.position.y, aabb.end.z),
		Vector3(aabb.end.x, aabb.end.y, aabb.position.z),
		Vector3(aabb.end.x, aabb.position.y, aabb.end.z),
		Vector3(aabb.position.x, aabb.end.y, aabb.end.z),
		Vector3(aabb.end.x, aabb.end.y, aabb.end.z),
	]
	var out := AABB(xform * corners[0], Vector3.ZERO)
	for i in range(1, corners.size()):
		out = out.expand(xform * corners[i])
	return out


static func _configure_relic_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_configure_relic_meshes(child)


static func _make_crystal_glow_material(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.22
	mat.roughness = 0.24
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


static func _solid_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material, cast_shadow: bool) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.WORLD
	body.position = pos

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)

	parent.add_child(body)
	return body


static func _decor_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _solid_collider(parent: Node3D, node_name: String, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.WORLD
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func _boundary_wall(parent: Node3D, node_name: String, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.BOUNDARY
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func _facet_prism(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	top_r: float,
	bottom_r: float,
	height: float,
	sides: int,
	mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _facet_ring(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	thickness: float,
	mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var mesh := TorusMesh.new()
	mesh.inner_radius = maxf(0.05, radius - thickness)
	mesh.outer_radius = radius + thickness
	mesh.rings = 24
	mesh.ring_segments = 6
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi
