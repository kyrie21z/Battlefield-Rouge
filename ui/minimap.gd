class_name Minimap
extends Control
## Circular player-centred radar minimap. "Up" is where the player faces; the
## map turns with the player instead of the player icon. Supports ZoneDirector
## (top-right legacy HUD), RealmStage (top-left RealmHUD), and ClimaxCombatHUD.
## Reads room/zone state and actors (ui -> zone -> actors) and never writes them.
##
## Level geometry is read once on setup: every StaticBody3D under the map's
## Geometry node with a BoxShape3D becomes a world XZ quad. Floors and overhead
## ceilings are skipped. Each frame only transforms and clips those cached quads.

## Map radius in metres. Enemies farther than this are not drawn in Zone mode
## and appear as inner-rim directional pips in Realm/Climax mode.
const RANGE_METERS := 28.0
const DEFAULT_STAGE_RANGE_METERS := 38.0
const DISC_COLOR := Color(0.020, 0.024, 0.034, 0.66)
const RIM_COLOR := Color(0.76, 0.65, 0.46, 0.78)
const RIM_WIDTH := 1.6
const GEOMETRY_COLOR := Color(0.56, 0.60, 0.68, 0.56)
const PLAYER_COLOR := Color("f4f1e8")
const ENEMY_RADIUS := 4.2
const ELITE_RADIUS := 5.0
const MINIBOSS_RADIUS := 6.2
const ENEMY_COLOR := Color("ff4752")
const STRAGGLER_THRESHOLD := 3
const STRAGGLER_RING_COLOR := Color("ffcf6b")
const ELITE_RING_COLOR := Color("ffd75e")
const MINIBOSS_RING_COLOR := Color("f5be4f")
## Retreating minions stay on the map, just fainter.
const ENEMY_FLEE_ALPHA := 0.4
const BOSS_RADIUS := 9.2
const BOSS_COLOR := Color("ff3b48")
const MARKER_RADIUS := 5.0
const PEDESTAL_RADIUS := 4.5
const ORB_COLOR := Color("d6b26f")
const EXIT_COLOR := Color("54c8a2")
const RIFT_RADIUS := 4.8
const RIFT_COLOR := Color("b48cf6")
const RIFT_OUTLINE_COLOR := Color("e8cf90")
const PULSE_TIME := 1.2
const PULSE_COLOR := Color("c4474b")
const VIEW_CONE_RADIUS := 0.55
const VIEW_CONE_ALPHA := 0.10
## A box this large on both XZ sides is floor, not cover.
const MAX_FOOTPRINT := 60.0
const MIN_OBSTACLE_TOP_Y := 0.25
const MAX_OBSTACLE_MIN_Y := 3.2
const CIRCLE_SEGMENTS := 32
const OUTLINE_WIDTH := 1.2

var _director: ZoneDirector
var _stage: RealmStage
var _room: Node
var _boss_override: Enemy
var _player: Player
var _range_meters := RANGE_METERS
var _show_out_of_range_enemies := false
var _accent_rim := Color.TRANSPARENT
var _tracked: Dictionary[int, WeakRef] = {}
var _geometry: Array[PackedVector2Array] = []
var _pulses: Array[Dictionary] = []
var _beacon_phase := 0.0

var _geom_node: MeshInstance2D
var _geom_material: ShaderMaterial
var _geom_mesh: ArrayMesh
var _overlay: _MinimapOverlay
var _cached_enemies: Array[Enemy] = []

var _last_bg_size := Vector2(-1.0, -1.0)
var _last_xform_size := Vector2(-1.0, -1.0)
var _last_range := -1.0
var _last_player_xz := Vector2(INF, INF)
var _last_right := Vector2.ZERO
var _last_forward := Vector2.ZERO
var _last_fov := -1.0
var _last_enemy_sig := 0
var _last_obj_sig := 0
var _last_beacon_phase := -10.0
var _had_pulses := false
var _force_overlay_redraw := true

const _GEOM_CLIP_SHADER_CODE := """shader_type canvas_item;
uniform vec2 u_x_axis = vec2(1.0, 0.0);
uniform vec2 u_y_axis = vec2(0.0, 1.0);
uniform vec2 u_origin = vec2(0.0, 0.0);
uniform vec2 u_centre = vec2(70.0, 70.0);
uniform float u_clip_radius = 66.0;
varying vec2 v_offset;
void vertex() {
	v_offset = u_x_axis * VERTEX.x + u_y_axis * VERTEX.y + u_origin - u_centre;
}
void fragment() {
	float dist = length(v_offset);
	if (dist > u_clip_radius + 0.75) {
		discard;
	}
	float edge = 1.0 - smoothstep(u_clip_radius - 0.75, u_clip_radius + 0.75, dist);
	COLOR.a *= edge;
}
"""
static var _geom_clip_shader: Shader


class _MinimapOverlay extends Control:
	var owner_map: Minimap

	func _init(owner: Minimap) -> void:
		owner_map = owner
		name = "Overlay"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if is_instance_valid(owner_map):
			owner_map._draw_overlay(self)


func _exit_tree() -> void:
	if Events.enemy_registered.is_connected(_on_enemy_registered):
		Events.enemy_registered.disconnect(_on_enemy_registered)


## The legacy Zone HUD calls this once. Geometry is read here, not every frame.
func setup(director: ZoneDirector, player: Player) -> void:
	_director = director
	_stage = null
	_room = director.get_parent() if director != null else null
	_boss_override = null
	_player = player
	_range_meters = RANGE_METERS
	_show_out_of_range_enemies = false
	_accent_rim = Color.TRANSPARENT
	_tracked.clear()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_read_geometry_from(_room, false)
	_ensure_layers()
	if director != null and not director.reinforcement_spawned.is_connected(add_reinforcement):
		director.reinforcement_spawned.connect(add_reinforcement)
	_invalidate_all()


## RealmHUD calls this once to track RealmStage enemies, boss, orbs, and exits.
func setup_stage(stage: RealmStage, player: Player, range_m: float = DEFAULT_STAGE_RANGE_METERS, accent: Color = Color.TRANSPARENT) -> void:
	_director = null
	_stage = stage
	_room = stage
	_boss_override = stage.boss if stage != null else null
	_player = player
	_range_meters = maxf(range_m, 10.0)
	_show_out_of_range_enemies = true
	_accent_rim = accent
	_tracked.clear()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_read_geometry_from(stage, true)
	_ensure_layers()
	if stage != null:
		for actor in stage.enemies:
			_register_tracked_actor(actor)
		for escort in stage.boss_escorts:
			_register_tracked_actor(escort)
		if is_instance_valid(stage.boss):
			_register_tracked_actor(stage.boss)
	if not Events.enemy_registered.is_connected(_on_enemy_registered):
		Events.enemy_registered.connect(_on_enemy_registered)
	_invalidate_all()


## ClimaxCombatHUD calls this once to track enemies/boss inside an arbitrary room node.
func setup_room(room: Node, player: Player, boss_node: Enemy = null, range_m: float = 34.0, accent: Color = Color.TRANSPARENT) -> void:
	_director = null
	_stage = null
	_room = room
	_boss_override = boss_node
	_player = player
	_range_meters = maxf(range_m, 10.0)
	_show_out_of_range_enemies = true
	_accent_rim = accent
	_tracked.clear()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_read_geometry_from(room, true)
	_ensure_layers()
	if is_instance_valid(room):
		if room.is_inside_tree():
			for node in room.get_tree().get_nodes_in_group("enemy"):
				if room.is_ancestor_of(node):
					_register_tracked_actor(node)
		else:
			for node in room.find_children("*", "CharacterBody3D", true, false):
				_register_tracked_actor(node)
	_register_tracked_actor(boss_node)
	if not Events.enemy_registered.is_connected(_on_enemy_registered):
		Events.enemy_registered.connect(_on_enemy_registered)
	_invalidate_all()


func _ensure_layers() -> void:
	if _geom_clip_shader == null:
		_geom_clip_shader = Shader.new()
		_geom_clip_shader.code = _GEOM_CLIP_SHADER_CODE
	if _geom_node == null or not is_instance_valid(_geom_node):
		_geom_node = MeshInstance2D.new()
		_geom_node.name = "GeometryMesh"
		_geom_node.modulate = GEOMETRY_COLOR
		_geom_material = ShaderMaterial.new()
		_geom_material.shader = _geom_clip_shader
		_geom_node.material = _geom_material
		add_child(_geom_node)
	if _overlay == null or not is_instance_valid(_overlay):
		_overlay = _MinimapOverlay.new(self)
		add_child(_overlay)
	_geom_node.mesh = _geom_mesh


func _invalidate_all() -> void:
	_last_bg_size = Vector2(-1.0, -1.0)
	_last_xform_size = Vector2(-1.0, -1.0)
	_last_player_xz = Vector2(INF, INF)
	_force_overlay_redraw = true
	queue_redraw()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _process(delta: float) -> void:
	_beacon_phase = fmod(_beacon_phase + delta * 3.4, TAU)
	for i in range(_pulses.size() - 1, -1, -1):
		_pulses[i]["age"] = float(_pulses[i]["age"]) + delta
		if float(_pulses[i]["age"]) >= PULSE_TIME:
			_pulses.remove_at(i)
	if not is_visible_in_tree() or (_director == null and _stage == null and _room == null) \
			or _player == null or not is_instance_valid(_player) or size.x <= 0.0 or size.y <= 0.0:
		return
	_ensure_layers()
	if not size.is_equal_approx(_last_bg_size):
		_last_bg_size = size
		queue_redraw()

	var overlay_dirty := _force_overlay_redraw
	_force_overlay_redraw = false

	var px := _player.global_position.x
	var pz := _player.global_position.z
	var player_xz := Vector2(px, pz)
	var right := Vector2(_player.global_basis.x.x, _player.global_basis.x.z).normalized()
	var forward := Vector2(-_player.global_basis.z.x, -_player.global_basis.z.z).normalized()
	var xform_dirty := not size.is_equal_approx(_last_xform_size) \
		or not is_equal_approx(_range_meters, _last_range) \
		or player_xz.distance_squared_to(_last_player_xz) > 0.0025 \
		or right.distance_squared_to(_last_right) > 0.000016 \
		or forward.distance_squared_to(_last_forward) > 0.000016
	if xform_dirty:
		_last_xform_size = size
		_last_range = _range_meters
		_last_player_xz = player_xz
		_last_right = right
		_last_forward = forward
		_sync_geometry_transform(px, pz, right, forward)
		overlay_dirty = true

	var fov := _player.view_camera.fov if is_instance_valid(_player.view_camera) else 75.0
	if absf(fov - _last_fov) > 0.05:
		_last_fov = fov
		overlay_dirty = true

	var has_pulses := not _pulses.is_empty()
	if has_pulses or _had_pulses:
		_had_pulses = has_pulses
		overlay_dirty = true

	_cached_enemies = _living_enemies()
	var non_boss_count := 0
	var enemy_sig := _cached_enemies.size() * 73856093
	for enemy in _cached_enemies:
		if not enemy.is_boss:
			non_boss_count += 1
		var ex := int(roundf(enemy.global_position.x * 20.0))
		var ez := int(roundf(enemy.global_position.z * 20.0))
		var flags := (1 if enemy.state == Enemy.State.FLEE else 0) \
			| (2 if enemy.is_elite else 0) | (4 if enemy.is_miniboss_elite else 0) | (8 if enemy.is_boss else 0)
		enemy_sig = (enemy_sig * 31 + ex * 19349663 + ez * 83492791 + flags) & 0x7fffffff
	if enemy_sig != _last_enemy_sig:
		_last_enemy_sig = enemy_sig
		overlay_dirty = true

	var obj_sig := _compute_objective_signature()
	if obj_sig != _last_obj_sig:
		_last_obj_sig = obj_sig
		overlay_dirty = true

	var needs_beacon := (non_boss_count > 0 and non_boss_count <= STRAGGLER_THRESHOLD) or is_showing_rift_portal()
	if needs_beacon and absf(_beacon_phase - _last_beacon_phase) >= 0.08:
		_last_beacon_phase = _beacon_phase
		overlay_dirty = true

	if overlay_dirty:
		_overlay.queue_redraw()


func _compute_objective_signature() -> int:
	var sig := 17
	if _director != null:
		var point := _director.capture_point
		if point != null and not point.is_captured():
			sig = (sig * 31 + (1 if point.locked else 2)) & 0x7fffffff
		var pedestal := _director.buff_pedestal
		if is_instance_valid(pedestal):
			sig = (sig * 31 + 7) & 0x7fffffff
		var boss := _director.boss
		if is_instance_valid(boss) and not boss.health.is_dead():
			sig = (sig * 31 + int(roundf(boss.global_position.x * 10.0)) * 73 + int(roundf(boss.global_position.z * 10.0))) & 0x7fffffff
		return sig
	if _stage != null:
		if is_instance_valid(_stage.boss) and _stage.boss.health != null and not _stage.boss.health.is_dead():
			sig = (sig * 31 + int(roundf(_stage.boss.global_position.x * 10.0)) * 73 + int(roundf(_stage.boss.global_position.z * 10.0))) & 0x7fffffff
		if is_instance_valid(_stage.talent_orb) and _stage.orb_pending():
			sig = (sig * 31 + 11) & 0x7fffffff
		if _stage.exit_ready:
			sig = (sig * 31 + 23 + _stage.exit_door_nodes.size()) & 0x7fffffff
		if is_showing_rift_portal():
			sig = (sig * 31 + 41) & 0x7fffffff
		return sig
	if is_instance_valid(_boss_override) and _boss_override.health != null and not _boss_override.health.is_dead():
		sig = (sig * 31 + int(roundf(_boss_override.global_position.x * 10.0)) * 73 + int(roundf(_boss_override.global_position.z * 10.0))) & 0x7fffffff
	return sig


func _sync_geometry_transform(px: float, pz: float, right: Vector2, forward: Vector2) -> void:
	if not is_instance_valid(_geom_node):
		return
	var valid := _geom_mesh != null and size.x > 0.0 and size.y > 0.0
	_geom_node.visible = valid
	if not valid:
		return
	var centre := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	var map_scale := _map_scale()
	var x_axis := Vector2(right.x, -forward.x) * map_scale
	var y_axis := Vector2(right.y, -forward.y) * map_scale
	var origin := centre - (x_axis * px + y_axis * pz)
	_geom_node.transform = Transform2D(x_axis, y_axis, origin)
	_geom_material.set_shader_parameter("u_x_axis", x_axis)
	_geom_material.set_shader_parameter("u_y_axis", y_axis)
	_geom_material.set_shader_parameter("u_origin", origin)
	_geom_material.set_shader_parameter("u_centre", centre)
	_geom_material.set_shader_parameter("u_clip_radius", maxf(radius - 2.0 - RIM_WIDTH, 0.0))


## Screen position of a world point on this control. The player is the centre
## and their forward is up.
func to_map(world: Vector3) -> Vector2:
	var centre := size * 0.5
	if _player == null:
		return centre
	var to := Vector2(world.x - _player.global_position.x, world.z - _player.global_position.z)
	var right := Vector2(_player.global_basis.x.x, _player.global_basis.x.z).normalized()
	var forward := Vector2(-_player.global_basis.z.x, -_player.global_basis.z.z).normalized()
	return centre + Vector2(to.dot(right), -to.dot(forward)) * _map_scale()


## Where an out-of-range objective's arrow sits: just inside the rim.
func rim_position(world: Vector3) -> Vector2:
	var centre := size * 0.5
	var at := to_map(world)
	var offset := at - centre
	var limit := _map_scale() * _range_meters - MARKER_RADIUS - 2.0
	if offset.length() <= limit:
		return at
	return centre + offset.normalized() * limit


## Living enemies within map range. For tests and proofs.
func visible_enemy_count() -> int:
	var count := 0
	for enemy in _living_enemies():
		if _flat_distance(enemy.global_position) <= _range_meters:
			count += 1
	return count


func geometry_count() -> int:
	return _geometry.size()


func pulse_count() -> int:
	return _pulses.size()


## A reinforcement appeared: pulse at its spot, or on the rim if it is far.
func add_reinforcement(position: Vector3) -> void:
	_pulses.append({"position": position, "age": 0.0})


func _register_tracked_actor(node: Node) -> void:
	var enemy := node as Enemy
	if enemy == null or not is_instance_valid(enemy):
		return
	if enemy.health != null and enemy.health.is_dead():
		return
	_tracked[enemy.get_instance_id()] = weakref(enemy)


func _on_enemy_registered(node: Node3D) -> void:
	if _room == null or not is_instance_valid(_room) or not is_instance_valid(node):
		return
	if not _room.is_ancestor_of(node):
		return
	_register_tracked_actor(node)
	if _stage != null and _stage.current_wave() > 1 and node is Enemy and not (node as Enemy).is_boss:
		add_reinforcement(node.global_position)


func _living_enemies() -> Array[Enemy]:
	if _director != null:
		return _director.living_enemies()
	var result: Array[Enemy] = []
	var seen: Dictionary[int, bool] = {}
	var stale: Array[int] = []
	for id in _tracked:
		var wr: WeakRef = _tracked[id]
		var enemy := wr.get_ref() as Enemy if wr != null else null
		if enemy == null or not is_instance_valid(enemy) or (enemy.health != null and enemy.health.is_dead()):
			stale.append(id)
			continue
		seen[id] = true
		result.append(enemy)
	for id in stale:
		_tracked.erase(id)
	if _stage != null:
		for actor in _stage.enemies:
			_append_unique_living(actor, seen, result)
		for escort in _stage.boss_escorts:
			_append_unique_living(escort, seen, result)
		_append_unique_living(_stage.boss, seen, result)
	elif is_instance_valid(_boss_override):
		_append_unique_living(_boss_override, seen, result)
	return result


func _append_unique_living(enemy: Enemy, seen: Dictionary[int, bool], out: Array[Enemy]) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	if enemy.health != null and enemy.health.is_dead():
		return
	var id := enemy.get_instance_id()
	if seen.has(id):
		return
	seen[id] = true
	_tracked[id] = weakref(enemy)
	out.append(enemy)


func _read_geometry_from(root: Node, filter_stage_planes: bool) -> void:
	_geometry.clear()
	_geom_mesh = null
	if root == null or not is_instance_valid(root):
		return
	var geometry := root.get_node_or_null("Geometry")
	if geometry == null:
		return
	_read_geometry_branch(geometry, filter_stage_planes)
	_rebuild_geometry_mesh()


func _rebuild_geometry_mesh() -> void:
	_geom_mesh = null
	if _geometry.is_empty():
		if is_instance_valid(_geom_node):
			_geom_node.mesh = null
		return
	var verts := PackedVector2Array()
	verts.resize(_geometry.size() * 6)
	var write_idx := 0
	for quad in _geometry:
		if quad.size() < 4:
			continue
		var p0 := quad[0]
		var p1 := quad[1]
		var p2 := quad[2]
		var p3 := quad[3]
		var area2 := absf((p1 - p0).cross(p2 - p0)) + absf((p2 - p0).cross(p3 - p0))
		if area2 < 0.0005:
			continue
		verts[write_idx] = p0
		verts[write_idx + 1] = p1
		verts[write_idx + 2] = p2
		verts[write_idx + 3] = p0
		verts[write_idx + 4] = p2
		verts[write_idx + 5] = p3
		write_idx += 6
	if write_idx == 0:
		if is_instance_valid(_geom_node):
			_geom_node.mesh = null
		return
	if write_idx < verts.size():
		verts.resize(write_idx)
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_geom_mesh = mesh
	if is_instance_valid(_geom_node):
		_geom_node.mesh = _geom_mesh


func _read_geometry_branch(node: Node, filter_stage_planes: bool) -> void:
	# Integrated architecture nests StaticBody nodes under its mesh modules.
	# Only physical obstacles belong on the minimap, never floors or safety walls.
	var body := node as StaticBody3D
	if body != null and (body.collision_layer & CollisionLayers.WORLD) != 0 \
			and String(body.name) != "Floor" and not body.is_in_group("sloth_walkable") \
			and not bool(body.get_meta("walkable_surface", false)):
		for child in body.get_children():
			var shape_node := child as CollisionShape3D
			if shape_node == null or not (shape_node.shape is BoxShape3D):
				continue
			var box_size := (shape_node.shape as BoxShape3D).size
			if box_size.x > MAX_FOOTPRINT and box_size.z > MAX_FOOTPRINT:
				break
			var xform := shape_node.global_transform
			if filter_stage_planes:
				var half_y := (absf(xform.basis.x.y) * box_size.x + absf(xform.basis.y.y) * box_size.y + absf(xform.basis.z.y) * box_size.z) * 0.5
				var max_y := xform.origin.y + half_y
				var min_y := xform.origin.y - half_y
				if max_y <= MIN_OBSTACLE_TOP_Y or min_y >= MAX_OBSTACLE_MIN_Y:
					break
			var quad := PackedVector2Array()
			for corner in [Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.0, -0.5),
					Vector3(0.5, 0.0, 0.5), Vector3(-0.5, 0.0, 0.5)]:
				var world := xform * Vector3(corner.x * box_size.x, 0.0, corner.z * box_size.z)
				quad.append(Vector2(world.x, world.z))
			_geometry.append(quad)
			break
	for child in node.get_children():
		_read_geometry_branch(child, filter_stage_planes)


func _map_scale() -> float:
	return (minf(size.x, size.y) * 0.5 - RIM_WIDTH) / _range_meters


func _flat_distance(world: Vector3) -> float:
	if _player == null:
		return INF
	return Vector2(world.x - _player.global_position.x, world.z - _player.global_position.z).length()


func _draw() -> void:
	if (_director == null and _stage == null and _room == null) or _player == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var centre := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	# Minimal frameless translucent obsidian disc + subtle range ring (static background).
	draw_circle(centre + Vector2(0.0, 2.0), radius, Color(0.0, 0.0, 0.0, 0.34))
	draw_circle(centre, radius - 1.0, DISC_COLOR)
	draw_arc(centre, (radius - 2.0) * 0.52, 0.0, TAU, 48, Color(0.52, 0.48, 0.40, 0.18), 1.0, true)
	# Ensure external queue_redraw() callers also refresh geometry & foreground overlay.
	if is_instance_valid(_player):
		var right := Vector2(_player.global_basis.x.x, _player.global_basis.x.z).normalized()
		var forward := Vector2(-_player.global_basis.z.x, -_player.global_basis.z.z).normalized()
		_sync_geometry_transform(_player.global_position.x, _player.global_position.z, right, forward)
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _draw_overlay(canvas: Control) -> void:
	if (_director == null and _stage == null and _room == null) or _player == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var centre := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	var map_scale := _map_scale()
	var px := _player.global_position.x
	var pz := _player.global_position.z
	var right := Vector2(_player.global_basis.x.x, _player.global_basis.x.z).normalized()
	var forward := Vector2(-_player.global_basis.z.x, -_player.global_basis.z.z).normalized()
	# Thin outer obsidian shadow + refined gold hairline bezel
	canvas.draw_arc(centre, radius - 0.8, 0.0, TAU, 64, Color(0.010, 0.012, 0.018, 0.88), 2.4, true)
	var ring_col := RIM_COLOR.lerp(_accent_rim, 0.30) if _accent_rim.a > 0.0 else RIM_COLOR
	canvas.draw_arc(centre, radius - 1.0, 0.0, TAU, 64, ring_col, RIM_WIDTH, true)
	_draw_view_cone(canvas, centre, radius - 2.0)
	# Enemies first: the boss and the objectives always stay on top of a crowd.
	_draw_enemies(canvas, centre, px, pz, right, forward, map_scale)
	_draw_objectives(canvas, centre, px, pz, right, forward, map_scale)
	_draw_pulses(canvas, centre, radius, px, pz, right, forward, map_scale)
	_draw_player(canvas, centre)


func _to_map_fast(world: Vector3, centre: Vector2, px: float, pz: float,
		right: Vector2, forward: Vector2, map_scale: float) -> Vector2:
	var dx := world.x - px
	var dz := world.z - pz
	return centre + Vector2(dx * right.x + dz * right.y, -(dx * forward.x + dz * forward.y)) * map_scale


func _draw_view_cone(canvas: Control, centre: Vector2, radius: float) -> void:
	var fov := deg_to_rad(_player.view_camera.fov)
	var reach := radius * VIEW_CONE_RADIUS
	var points := PackedVector2Array([centre])
	for i in 9:
		var angle := -fov * 0.5 + fov * float(i) / 8.0
		points.append(centre + Vector2(sin(angle), -cos(angle)) * reach)
	points.append(centre)
	canvas.draw_colored_polygon(points, Color(PLAYER_COLOR, VIEW_CONE_ALPHA))


func _draw_objectives(canvas: Control, centre: Vector2, px: float, pz: float,
		right: Vector2, forward: Vector2, map_scale: float) -> void:
	if _director != null:
		var point := _director.capture_point
		if point != null and not point.is_captured():
			var color := CapturePoint.COLOR_LOCKED if point.locked else CapturePoint.COLOR_OPEN
			_draw_objective(canvas, point.global_position, color, point.locked, MARKER_RADIUS, centre, px, pz, right, forward, map_scale)
		var pedestal := _director.buff_pedestal
		if is_instance_valid(pedestal):
			_draw_objective(canvas, pedestal.global_position, CapturePoint.COLOR_CAPTURED, false, PEDESTAL_RADIUS, centre, px, pz, right, forward, map_scale)
		var boss := _director.boss
		if is_instance_valid(boss) and not boss.health.is_dead():
			_draw_boss(canvas, boss.global_position, centre, px, pz, right, forward, map_scale)
		return

	if _stage != null:
		if is_instance_valid(_stage.boss) and _stage.boss.health != null and not _stage.boss.health.is_dead():
			_draw_boss(canvas, _stage.boss.global_position, centre, px, pz, right, forward, map_scale)
		if is_instance_valid(_stage.talent_orb) and _stage.orb_pending():
			_draw_objective(canvas, _stage.talent_orb.global_position, ORB_COLOR, false, PEDESTAL_RADIUS, centre, px, pz, right, forward, map_scale)
		if _stage.exit_ready:
			for door in _stage.exit_door_nodes:
				if is_instance_valid(door):
					_draw_objective(canvas, door.global_position, EXIT_COLOR, false, PEDESTAL_RADIUS, centre, px, pz, right, forward, map_scale)
		if is_showing_rift_portal():
			_draw_rift_portal(canvas, _stage.rift_portal.global_position, centre, px, pz, right, forward, map_scale)
		return

	if is_instance_valid(_boss_override) and _boss_override.health != null and not _boss_override.health.is_dead():
		_draw_boss(canvas, _boss_override.global_position, centre, px, pz, right, forward, map_scale)


## In range: filled dot, or a hollow ring while the building is locked.
## Out of range: a small triangle on the rim pointing that way.
func _draw_objective(canvas: Control, world: Vector3, color: Color, hollow: bool, radius: float,
		centre: Vector2, px: float, pz: float, right: Vector2, forward: Vector2, map_scale: float) -> void:
	var dx := world.x - px
	var dz := world.z - pz
	if dx * dx + dz * dz > _range_meters * _range_meters:
		_draw_rim_arrow(canvas, world, color, centre, px, pz, right, forward, map_scale)
		return
	var at := _to_map_fast(world, centre, px, pz, right, forward, map_scale)
	if hollow:
		canvas.draw_arc(at, radius, 0.0, TAU, 20, color, OUTLINE_WIDTH + 0.6, true)
	else:
		canvas.draw_circle(at, radius + 1.0, Color(0.0, 0.0, 0.0, 0.5))
		canvas.draw_circle(at, radius, color)


func is_showing_rift_portal() -> bool:
	if _stage == null or not is_instance_valid(_stage.rift_portal):
		return false
	if _stage.rift_portal.consumed:
		return false
	if _stage.has_method("is_rift_portal_combat_locked") and bool(_stage.call("is_rift_portal_combat_locked")):
		return false
	return true


func _draw_rift_portal(canvas: Control, world: Vector3, centre: Vector2, px: float, pz: float,
		right: Vector2, forward: Vector2, map_scale: float) -> void:
	var dx := world.x - px
	var dz := world.z - pz
	if dx * dx + dz * dz > _range_meters * _range_meters:
		_draw_rim_rift_arrow(canvas, world, centre, px, pz, right, forward, map_scale)
		return
	var at := _to_map_fast(world, centre, px, pz, right, forward, map_scale)
	var shadow_r := RIFT_RADIUS + 1.3
	var shadow_diamond := PackedVector2Array([
		at + Vector2(0.0, -shadow_r),
		at + Vector2(shadow_r, 0.0),
		at + Vector2(0.0, shadow_r),
		at + Vector2(-shadow_r, 0.0),
	])
	canvas.draw_colored_polygon(shadow_diamond, Color(0.0, 0.0, 0.0, 0.62))
	var pulse_r := RIFT_RADIUS + 2.0 + 1.0 * (0.5 + 0.5 * sin(_beacon_phase * 1.4))
	canvas.draw_arc(at, pulse_r, 0.0, TAU, 16, Color(RIFT_COLOR, 0.36), 1.0, true)
	var diamond := PackedVector2Array([
		at + Vector2(0.0, -RIFT_RADIUS),
		at + Vector2(RIFT_RADIUS, 0.0),
		at + Vector2(0.0, RIFT_RADIUS),
		at + Vector2(-RIFT_RADIUS, 0.0),
	])
	canvas.draw_colored_polygon(diamond, RIFT_COLOR)
	var outline := diamond.duplicate()
	outline.append(diamond[0])
	canvas.draw_polyline(outline, Color(RIFT_OUTLINE_COLOR, 0.94), 1.2, true)


func _draw_rim_rift_arrow(canvas: Control, world: Vector3, centre: Vector2, px: float, pz: float,
		right: Vector2, forward: Vector2, map_scale: float) -> void:
	var at := _to_map_fast(world, centre, px, pz, right, forward, map_scale)
	var direction := (at - centre).normalized()
	if direction.is_zero_approx():
		direction = Vector2.UP
	var base := centre + direction * (minf(size.x, size.y) * 0.5 - RIM_WIDTH - 11.0)
	var tip := base + direction * 8.5
	var side := direction.orthogonal() * 4.2
	var tri := PackedVector2Array([tip, base + side, base - side])
	canvas.draw_colored_polygon(tri, RIFT_COLOR)
	var outline := PackedVector2Array([tip, base + side, base - side, tip])
	canvas.draw_polyline(outline, Color(RIFT_OUTLINE_COLOR, 0.92), 1.1, true)


func _draw_boss(canvas: Control, world: Vector3, centre: Vector2, px: float, pz: float,
		right: Vector2, forward: Vector2, map_scale: float) -> void:
	var dx := world.x - px
	var dz := world.z - pz
	if dx * dx + dz * dz > _range_meters * _range_meters:
		_draw_rim_arrow(canvas, world, BOSS_COLOR, centre, px, pz, right, forward, map_scale)
		return
	var at := _to_map_fast(world, centre, px, pz, right, forward, map_scale)
	var diamond := PackedVector2Array([at + Vector2(0.0, -BOSS_RADIUS), at + Vector2(BOSS_RADIUS, 0.0),
		at + Vector2(0.0, BOSS_RADIUS), at + Vector2(-BOSS_RADIUS, 0.0)])
	canvas.draw_colored_polygon(diamond, BOSS_COLOR)
	var outline := diamond.duplicate()
	outline.append(diamond[0])
	canvas.draw_polyline(outline, Color(1.0, 0.44, 0.28, 0.9), 1.6, true)


func _draw_rim_arrow(canvas: Control, world: Vector3, color: Color, centre: Vector2, px: float, pz: float,
		right: Vector2, forward: Vector2, map_scale: float) -> void:
	var at := _to_map_fast(world, centre, px, pz, right, forward, map_scale)
	var direction := (at - centre).normalized()
	if direction.is_zero_approx():
		direction = Vector2.UP
	var base := centre + direction * (minf(size.x, size.y) * 0.5 - RIM_WIDTH - 12.0)
	var tip := base + direction * 9.0
	var side := direction.orthogonal() * 4.5
	canvas.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), color)


func _draw_rim_enemy_pip(canvas: Control, world: Vector3, enemy: Enemy, alpha: float, straggler: bool,
		centre: Vector2, px: float, pz: float, right: Vector2, forward: Vector2, map_scale: float) -> void:
	var direction := (_to_map_fast(world, centre, px, pz, right, forward, map_scale) - centre).normalized()
	if direction.is_zero_approx():
		direction = Vector2.UP
	var rim := centre + direction * (minf(size.x, size.y) * 0.5 - RIM_WIDTH - 6.0)
	if straggler:
		var tip := rim + direction * 5.0
		var base := rim - direction * 3.0
		var side := direction.orthogonal() * 4.2
		canvas.draw_colored_polygon(PackedVector2Array([tip + direction * 1.2, base + side * 1.2, base - side * 1.2]),
			Color(0.0, 0.0, 0.0, 0.72 * alpha))
		canvas.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]),
			Color(ENEMY_COLOR, 0.96 * alpha))
		canvas.draw_arc(rim, 6.2 + 2.0 * (0.5 + 0.5 * sin(_beacon_phase)), 0.0, TAU, 20,
			Color(STRAGGLER_RING_COLOR, 0.78 * alpha), 1.2, true)
		return
	var pip_radius := 3.5 if enemy.is_miniboss_elite else 2.8
	canvas.draw_circle(rim, pip_radius + 1.2, Color(0.0, 0.0, 0.0, 0.68 * alpha))
	canvas.draw_circle(rim, pip_radius, Color(ENEMY_COLOR, 0.94 * alpha))
	if enemy.is_miniboss_elite or enemy.is_elite:
		canvas.draw_arc(rim, pip_radius + 0.7, 0.0, TAU, 16, Color(ELITE_RING_COLOR, 0.92 * alpha), 1.2, true)


func _draw_enemies(canvas: Control, centre: Vector2, px: float, pz: float,
		right: Vector2, forward: Vector2, map_scale: float) -> void:
	var limit_sq := (map_scale * _range_meters) * (map_scale * _range_meters)
	var range_sq := _range_meters * _range_meters
	var non_boss: Array[Enemy] = []
	var enemies := _cached_enemies if not _cached_enemies.is_empty() else _living_enemies()
	for enemy in enemies:
		if is_instance_valid(enemy) and not enemy.is_boss and (enemy.health == null or not enemy.health.is_dead()):
			non_boss.append(enemy)
	var straggler_mode := non_boss.size() > 0 and non_boss.size() <= STRAGGLER_THRESHOLD
	var beacon_t := 0.5 + 0.5 * sin(_beacon_phase)
	for enemy in non_boss:
		var alpha := ENEMY_FLEE_ALPHA if enemy.state == Enemy.State.FLEE else 1.0
		var pos := enemy.global_position
		var dx := pos.x - px
		var dz := pos.z - pz
		if dx * dx + dz * dz > range_sq:
			if _show_out_of_range_enemies or straggler_mode:
				_draw_rim_enemy_pip(canvas, pos, enemy, alpha, straggler_mode, centre, px, pz, right, forward, map_scale)
			continue
		var at := _to_map_fast(pos, centre, px, pz, right, forward, map_scale)
		if at.distance_squared_to(centre) > limit_sq:
			if _show_out_of_range_enemies or straggler_mode:
				_draw_rim_enemy_pip(canvas, pos, enemy, alpha, straggler_mode, centre, px, pz, right, forward, map_scale)
			continue
		var r := MINIBOSS_RADIUS if enemy.is_miniboss_elite else (ELITE_RADIUS if enemy.is_elite else ENEMY_RADIUS)
		if straggler_mode:
			r += 0.8
			canvas.draw_arc(at, r + 2.4 + 3.2 * beacon_t, 0.0, TAU, 24,
				Color(STRAGGLER_RING_COLOR, (0.85 - 0.35 * beacon_t) * alpha), 1.4, true)
		canvas.draw_circle(at, r + 1.5, Color(0.0, 0.0, 0.0, 0.78 * alpha))
		canvas.draw_circle(at, r, Color(ENEMY_COLOR, alpha))
		if enemy.is_miniboss_elite:
			canvas.draw_arc(at, r + 0.7, 0.0, TAU, 20, Color(MINIBOSS_RING_COLOR, 0.95 * alpha), 1.5, true)
		elif enemy.is_elite:
			canvas.draw_arc(at, r + 0.6, 0.0, TAU, 16, Color(ELITE_RING_COLOR, 0.92 * alpha), 1.2, true)


func _draw_pulses(canvas: Control, centre: Vector2, radius: float, px: float, pz: float,
		right: Vector2, forward: Vector2, map_scale: float) -> void:
	var range_sq := _range_meters * _range_meters
	for pulse in _pulses:
		var t := float(pulse.age) / PULSE_TIME
		var color := Color(PULSE_COLOR, (1.0 - t) * 0.85)
		var world: Vector3 = pulse.position
		var dx := world.x - px
		var dz := world.z - pz
		if dx * dx + dz * dz <= range_sq:
			canvas.draw_arc(_to_map_fast(world, centre, px, pz, right, forward, map_scale), 4.0 + 12.0 * t, 0.0, TAU, 24, color, 2.0, true)
		else:
			var direction := (_to_map_fast(world, centre, px, pz, right, forward, map_scale) - centre).normalized()
			if direction.is_zero_approx():
				direction = Vector2.UP
			var rim := centre + direction * (radius - RIM_WIDTH - 6.0)
			canvas.draw_circle(rim, 3.0 + 3.0 * (1.0 - t), color)


func _draw_player(canvas: Control, centre: Vector2) -> void:
	var chevron := PackedVector2Array([centre + Vector2(0.0, -9.0), centre + Vector2(6.0, 6.0),
		centre + Vector2(0.0, 3.0), centre + Vector2(-6.0, 6.0)])
	var outline := chevron.duplicate()
	outline.append(chevron[0])
	canvas.draw_polyline(outline, Color(0.0, 0.0, 0.0, 0.8), 2.0, true)
	canvas.draw_colored_polygon(chevron, PLAYER_COLOR)
