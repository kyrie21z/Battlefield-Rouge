class_name EnemyHealthBars
extends Control
## Projects room enemies in the HUD without modifying their combat state.

const MAX_RANGE := 32.0
const NEAR_RANGE := 18.0
const AIM_COSINE := 0.9902680687 # cos(8 degrees)
const REVEAL_TIME := 0.10
const BAR_SIZE := Vector2(58, 5)
const ELITE_BAR_SIZE := Vector2(76, 6)
const MINIBOSS_BAR_SIZE := Vector2(132, 9)
const TRACK_COLOR := CrystalStyle.GROOVE_FILL
const CASING_COLOR := CrystalStyle.OBSIDIAN_DEEP
const SLATE_BEVEL_LIGHT := CrystalStyle.COLD_SLATE_RIM
const BEVEL_SHADOW := Color(0.008, 0.010, 0.016, 0.90)
const DEFAULT_FILL := CrystalStyle.WARNING_CRIMSON
const TRAIL_COLOR := Color("e2d9cd")
const SHIELD_COLOR := Color("62a9cc")
const SHIELD_SHEEN := Color("a8dcf0")
const ELITE_CORE_COLOR := CrystalStyle.DUAL_BRONZE_CORE
const ELITE_RIM_COLOR := CrystalStyle.DUAL_BRONZE_RIM
const MINIBOSS_BRONZE_CORE := CrystalStyle.BOSS_BRONZE_CORE
const MINIBOSS_BRONZE_RIM := CrystalStyle.DUAL_BRONZE_RIM
const MINIBOSS_PRISM_CORE := Color("9ac5da")
const MINIBOSS_PRISM_RIM := Color("d7edf7")

const MAX_RAYS_PER_TICK := 6
const LOS_STAGGER_TICKS_LARGE := 4 # 15 Hz staggered polling when many enemies are in view
const LOS_STAGGER_TICKS_SMALL := 2 # 30 Hz when <= 8 candidates (keeps rapid occlusion responsive)

class Entry:
	var enemy: WeakRef
	var trail := HealthTrail.new()
	var hitboxes: Array[WeakRef] = []
	var head_shape: WeakRef
	var cached_shape: Shape3D
	var cached_aabb := AABB()
	var has_cached_aabb := false
	var was_damaged := false
	var unobstructed := false
	var los_checked := false
	var last_los_tick := -1000
	var alpha := 0.0
	var shown_data := {
		"position": Vector2.ZERO,
		"health": 0.0,
		"delayed": 0.0,
		"max_health": 1.0,
		"shield": 0.0,
		"max_shield": 0.0,
		"alpha": 0.0,
		"elite": false,
		"miniboss_elite": false,
	}

var _player: Player
var _room: Node
var _fill := DEFAULT_FILL
var _tracked: Dictionary[int, Entry] = {}
var _shown: Dictionary[int, Dictionary] = {}
var _ray := PhysicsRayQueryParameters3D.new()
var _physics_tick := 0
var _los_cursor := 0
var _stale_ids: Array[int] = []
var _eligible_entries: Array[Entry] = []
var _eligible_anchors: Array[Vector3] = []

# Precomputed local-origin chamfer templates (relative to bar `origin`) to eliminate
# per-bar PackedVector2Array allocations in `_draw()`.
static var _templates_ready := false
static var _tpl_outer_normal: PackedVector2Array
static var _tpl_outer_elite: PackedVector2Array
static var _tpl_outer_miniboss: PackedVector2Array
static var _tpl_shadow_normal: PackedVector2Array
static var _tpl_shadow_elite: PackedVector2Array
static var _tpl_shadow_miniboss: PackedVector2Array
static var _tpl_trough_normal: PackedVector2Array
static var _tpl_trough_elite: PackedVector2Array
static var _tpl_trough_miniboss: PackedVector2Array
static var _tpl_shield_normal: PackedVector2Array
static var _tpl_shield_elite: PackedVector2Array
static var _tpl_shield_miniboss: PackedVector2Array

var _scratch_poly := PackedVector2Array()
var _scratch_bevel := PackedVector2Array()
var _scratch_diamond4 := PackedVector2Array()
var _scratch_tri3 := PackedVector2Array()
var _scratch_loop9 := PackedVector2Array()


func _init() -> void:
	name = "EnemyHealthBars"
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ray.collision_mask = CollisionLayers.WORLD
	_ray.hit_from_inside = true
	_scratch_poly.resize(8)
	_scratch_bevel.resize(4)
	_scratch_diamond4.resize(4)
	_scratch_tri3.resize(3)
	_scratch_loop9.resize(9)
	_ensure_templates()


static func _ensure_templates() -> void:
	if _templates_ready:
		return
	_templates_ready = true
	_tpl_outer_normal = CrystalStyle.chamfer_polygon(Rect2(Vector2(-1.0, -1.0), BAR_SIZE + Vector2(2.0, 2.0)), Vector4(2.0, 2.0, 2.0, 2.0))
	_tpl_outer_elite = CrystalStyle.chamfer_polygon(Rect2(Vector2(-2.0, -2.0), ELITE_BAR_SIZE + Vector2(4.0, 4.0)), Vector4(3.0, 2.0, 3.0, 2.0))
	_tpl_outer_miniboss = CrystalStyle.chamfer_polygon(Rect2(Vector2(-3.5, -3.5), MINIBOSS_BAR_SIZE + Vector2(7.0, 7.0)), Vector4(5.0, 5.0, 3.5, 3.5))
	_tpl_shadow_normal = _offset_poly(_tpl_outer_normal, Vector2(1.0, 1.5))
	_tpl_shadow_elite = _offset_poly(_tpl_outer_elite, Vector2(1.0, 1.5))
	_tpl_shadow_miniboss = _offset_poly(_tpl_outer_miniboss, Vector2(2.0, 3.0))
	_tpl_trough_normal = CrystalStyle.chamfer_polygon(Rect2(Vector2.ZERO, BAR_SIZE), Vector4(1.2, 1.2, 1.2, 1.2))
	_tpl_trough_elite = CrystalStyle.chamfer_polygon(Rect2(Vector2.ZERO, ELITE_BAR_SIZE), Vector4(1.2, 1.2, 1.2, 1.2))
	_tpl_trough_miniboss = CrystalStyle.chamfer_polygon(Rect2(Vector2.ZERO, MINIBOSS_BAR_SIZE), Vector4(2.5, 2.5, 2.0, 2.0))
	_tpl_shield_normal = CrystalStyle.chamfer_polygon(Rect2(Vector2(-1.0, -4.5 - 1.0), Vector2(BAR_SIZE.x + 2.0, 2.5 + 2.0)), Vector4(1.5, 1.5, 1.5, 1.5))
	_tpl_shield_elite = CrystalStyle.chamfer_polygon(Rect2(Vector2(-1.0, -6.5 - 1.0), Vector2(ELITE_BAR_SIZE.x + 2.0, 3.0 + 2.0)), Vector4(1.5, 1.5, 1.5, 1.5))
	_tpl_shield_miniboss = CrystalStyle.chamfer_polygon(Rect2(Vector2(-1.5, -10.5 - 1.5), Vector2(MINIBOSS_BAR_SIZE.x + 3.0, 4.5 + 3.0)), Vector4(3.0, 3.0, 2.0, 2.0))


static func _offset_poly(src: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(src.size())
	for i in src.size():
		out[i] = src[i] + offset
	return out


func setup(player: Player, room: Node, enemies: Array[Enemy] = [], accent := DEFAULT_FILL) -> void:
	_player = player
	_room = room
	_fill = accent
	_player.health.died.connect(_on_player_died)
	Events.enemy_registered.connect(_track)
	if not enemies.is_empty():
		for enemy in enemies:
			_track(enemy)
		return
	if room is RealmStage:
		var stage := room as RealmStage
		for actor in stage.enemies:
			_track(actor)
		for escort in stage.boss_escorts:
			_track(escort)
	if room != null and room.is_inside_tree():
		for node in room.get_tree().get_nodes_in_group("enemy"):
			if room.is_ancestor_of(node):
				_track(node as Node3D)
	elif room != null:
		for child in room.get_children():
			if child is Enemy:
				_track(child)
			elif child.name == &"Enemies":
				for sub in child.get_children():
					_track(sub as Node3D)


func tracked_count() -> int:
	return _tracked.size()


## Snapshot of the bars being drawn, keyed by enemy instance ID.
func visible_entries() -> Dictionary[int, Dictionary]:
	if not _can_show():
		return {}
	return _shown.duplicate(true)


func _track(node: Node3D) -> void:
	var enemy := node as Enemy
	if enemy == null or enemy.is_boss or enemy.health == null or enemy.health.is_dead() \
			or not is_instance_valid(_player) or _player.health.is_dead() \
			or not _room.is_ancestor_of(enemy):
		return
	var id := enemy.get_instance_id()
	if _tracked.has(id):
		return
	var entry := Entry.new()
	entry.enemy = weakref(enemy)
	entry.trail.reset(enemy.health.health)
	_collect_hitboxes(enemy, entry)
	_tracked[id] = entry
	enemy.health.damaged.connect(_on_enemy_damaged.bind(id))
	enemy.health.shield_changed.connect(_on_enemy_shield_changed.bind(id))
	enemy.health.died.connect(_on_enemy_died.bind(id), CONNECT_ONE_SHOT)
	enemy.tree_exiting.connect(_untrack.bind(id), CONNECT_ONE_SHOT)


func _collect_hitboxes(enemy: Enemy, entry: Entry) -> void:
	var found := false
	if not enemy._hitboxes.is_empty():
		for hitbox in enemy._hitboxes:
			if is_instance_valid(hitbox) and hitbox.health == enemy.health:
				_register_hitbox(hitbox, entry)
				found = true
	if not found:
		for child in enemy.get_children():
			var hitbox := child as Hitbox
			if hitbox != null and hitbox.health == enemy.health:
				_register_hitbox(hitbox, entry)
				found = true
	if not found:
		# Fallback for legacy rigged enemies whose hitboxes sit under BoneAttachment3D
		for child in enemy.find_children("*", "Hitbox", true, false):
			var hitbox := child as Hitbox
			if hitbox != null and hitbox.health == enemy.health:
				_register_hitbox(hitbox, entry)


func _register_hitbox(hitbox: Hitbox, entry: Entry) -> void:
	entry.hitboxes.append(weakref(hitbox))
	if hitbox.name == &"HeadHitbox":
		for shape in hitbox.get_children():
			if shape is CollisionShape3D and shape.shape != null:
				entry.head_shape = weakref(shape)
				break


func _on_enemy_damaged(_amount: float, _part: Hitbox.BodyPart, _source: Node, id: int) -> void:
	var entry := _tracked.get(id) as Entry
	if entry == null:
		return
	var enemy := entry.enemy.get_ref() as Enemy
	var health := enemy.health
	if health.is_dead():
		return
	var was_before := entry.was_damaged
	entry.was_damaged = entry.was_damaged or health.health < health.max_health
	if entry.was_damaged and not was_before:
		entry.los_checked = false
	if get_tree().paused:
		return
	entry.trail.advance(health.health, 0.0)
	if _shown.has(id):
		var bar := _shown[id]
		bar.health = entry.trail.current
		bar.delayed = entry.trail.delayed
		bar.max_health = health.max_health
		bar.shield = health.shield_points
		if entry.was_damaged:
			bar.alpha = 1.0
		queue_redraw()


func _on_enemy_died(_source: Node, id: int) -> void:
	_untrack(id)


## A shield-only hit never emits `damaged`, so the reveal and the cyan shield
## strip refresh here instead.
func _on_enemy_shield_changed(points: float, id: int) -> void:
	var entry := _tracked.get(id) as Entry
	if entry == null:
		return
	var enemy := entry.enemy.get_ref() as Enemy
	var health := enemy.health
	if health.is_dead():
		return
	var was_before := entry.was_damaged
	entry.was_damaged = entry.was_damaged or points < health.max_shield
	if entry.was_damaged and not was_before:
		entry.los_checked = false
	if get_tree().paused:
		return
	if _shown.has(id):
		var bar := _shown[id]
		bar.shield = points
		bar.max_shield = health.max_shield
		if entry.was_damaged:
			bar.alpha = 1.0
		queue_redraw()


func _untrack(id: int) -> void:
	_tracked.erase(id)
	if _shown.erase(id):
		queue_redraw()


func _on_player_died(_source: Node) -> void:
	_tracked.clear()
	_shown.clear()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_shown.clear()
		queue_redraw()


func _can_show() -> bool:
	if is_instance_valid(_player) and _player.boons != null and _player.boons.hides_enemy_warnings():
		return false
	return is_inside_tree() and not get_tree().paused and is_visible_in_tree() \
		and is_instance_valid(_player) and not _player.health.is_dead()


func _can_target(enemy: Enemy, entry: Entry) -> bool:
	if enemy.is_boss or (enemy is FearWisp and enemy.dormant):
		return false
	if entry.hitboxes.is_empty():
		return true
	for reference in entry.hitboxes:
		var hitbox := reference.get_ref() as Hitbox
		if is_instance_valid(hitbox) and (hitbox.collision_layer & CollisionLayers.HITBOXES) != 0:
			return true
	return false


func _anchor(enemy: Enemy, entry: Entry) -> Vector3:
	if entry.head_shape != null:
		var collision := entry.head_shape.get_ref() as CollisionShape3D
		if is_instance_valid(collision) and collision.shape != null:
			var shape := collision.shape
			var sphere := shape as SphereShape3D
			if sphere != null:
				var local_up := collision.global_basis.transposed() * Vector3.UP
				return collision.global_position + Vector3.UP * sphere.radius * local_up.length()
			if not entry.has_cached_aabb or entry.cached_shape != shape:
				entry.cached_shape = shape
				entry.cached_aabb = _compute_shape_local_aabb(shape)
				entry.has_cached_aabb = true
			var world_bounds: AABB = collision.global_transform * entry.cached_aabb
			return Vector3(collision.global_position.x, world_bounds.end.y, collision.global_position.z)
	return enemy.global_position + Vector3.UP * (enemy.eye_height + 0.55)


static func _compute_shape_local_aabb(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		var s := (shape as BoxShape3D).size
		return AABB(-s * 0.5, s)
	if shape is CapsuleShape3D:
		var cap := shape as CapsuleShape3D
		var r := cap.radius
		var h := cap.height
		return AABB(Vector3(-r, -h * 0.5, -r), Vector3(r * 2.0, h, r * 2.0))
	if shape is CylinderShape3D:
		var cyl := shape as CylinderShape3D
		var r := cyl.radius
		var h := cyl.height
		return AABB(Vector3(-r, -h * 0.5, -r), Vector3(r * 2.0, h, r * 2.0))
	return shape.get_debug_mesh().get_aabb()


func _physics_process(_delta: float) -> void:
	_physics_tick += 1
	var camera := get_viewport().get_camera_3d()
	if camera == null or not _can_show() or _tracked.is_empty():
		return
	var space := camera.get_world_3d().direct_space_state
	var view := camera.get_camera_transform()
	var cam_origin := view.origin
	var cam_forward := -view.basis.z
	var vp_rect := get_viewport_rect()
	var max_range_sq := MAX_RANGE * MAX_RANGE
	var near_range_sq := NEAR_RANGE * NEAR_RANGE
	_ray.from = cam_origin

	_stale_ids.clear()
	_eligible_entries.clear()
	_eligible_anchors.clear()
	for id in _tracked:
		var entry := _tracked[id]
		var enemy := entry.enemy.get_ref() as Enemy
		if not is_instance_valid(enemy) or enemy.health.is_dead():
			_stale_ids.append(id)
			continue
		if not _can_target(enemy, entry):
			entry.unobstructed = false
			entry.los_checked = false
			continue
		var anchor := _anchor(enemy, entry)
		var offset := anchor - cam_origin
		var dist_sq := offset.length_squared()
		if dist_sq > max_range_sq or camera.is_position_behind(anchor):
			entry.unobstructed = false
			entry.los_checked = false
			continue
		var eligible := enemy.is_miniboss_elite or entry.was_damaged or dist_sq <= near_range_sq
		if not eligible:
			eligible = dist_sq > 0.0001 and cam_forward.dot(offset / sqrt(dist_sq)) >= AIM_COSINE
		if not eligible or not vp_rect.has_point(camera.unproject_position(anchor)):
			entry.unobstructed = false
			entry.los_checked = false
			continue
		_eligible_entries.append(entry)
		_eligible_anchors.append(anchor)

	for id in _stale_ids:
		_untrack(id)

	var count := _eligible_entries.size()
	if count == 0:
		return
	var stagger_ticks := LOS_STAGGER_TICKS_LARGE if count > 8 else LOS_STAGGER_TICKS_SMALL
	var rays_used := 0
	# First pass: prioritize newly-eligible entries so reveal has zero extra lag.
	for i in count:
		if rays_used >= MAX_RAYS_PER_TICK:
			break
		var entry := _eligible_entries[i]
		if not entry.los_checked:
			_ray.to = _eligible_anchors[i]
			entry.unobstructed = space.intersect_ray(_ray).is_empty()
			entry.los_checked = true
			entry.last_los_tick = _physics_tick
			rays_used += 1
	# Second pass: staggered round-robin refresh for already-checked entries.
	if rays_used < MAX_RAYS_PER_TICK:
		var start := _los_cursor % count
		for step in count:
			if rays_used >= MAX_RAYS_PER_TICK:
				break
			var idx := (start + step) % count
			var entry := _eligible_entries[idx]
			if _physics_tick - entry.last_los_tick >= stagger_ticks:
				_ray.to = _eligible_anchors[idx]
				entry.unobstructed = space.intersect_ray(_ray).is_empty()
				entry.last_los_tick = _physics_tick
				rays_used += 1
		_los_cursor = (start + maxi(rays_used, 1)) % count


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var show_bars := camera != null and _can_show()
	if not show_bars and _tracked.is_empty():
		if not _shown.is_empty():
			_shown.clear()
			queue_redraw()
		return
	var dirty := false
	var view := camera.get_camera_transform() if show_bars else Transform3D.IDENTITY
	var cam_origin := view.origin
	var cam_forward := -view.basis.z
	var vp_rect := get_viewport_rect() if show_bars else Rect2()
	var inv_canvas := get_global_transform_with_canvas().affine_inverse() if show_bars else Transform2D.IDENTITY
	_stale_ids.clear()
	for id in _tracked:
		var entry := _tracked[id]
		var enemy := entry.enemy.get_ref() as Enemy
		if not is_instance_valid(enemy) or enemy.health.is_dead():
			_stale_ids.append(id)
			continue
		var health := enemy.health
		entry.trail.advance(health.health, delta)
		if not entry.was_damaged and health.health < health.max_health:
			entry.was_damaged = true
			entry.los_checked = false
		if show_bars and entry.unobstructed and _can_target(enemy, entry):
			if _project(id, entry, enemy, camera, delta, cam_origin, cam_forward, vp_rect, inv_canvas):
				dirty = true
		else:
			entry.alpha = 0.0
			if _shown.erase(id):
				dirty = true
	for id in _stale_ids:
		_untrack(id)
		dirty = true
	if dirty:
		queue_redraw()


func _project(id: int, entry: Entry, enemy: Enemy, camera: Camera3D, delta: float,
		cam_origin: Vector3, cam_forward: Vector3, vp_rect: Rect2, inv_canvas: Transform2D) -> bool:
	var anchor := _anchor(enemy, entry)
	var offset := anchor - cam_origin
	var distance_squared := offset.length_squared()
	var in_aim := distance_squared > 0.0001 and cam_forward.dot(offset / sqrt(distance_squared)) >= AIM_COSINE
	var is_miniboss_el: bool = enemy.is_miniboss_elite
	if distance_squared > MAX_RANGE * MAX_RANGE or camera.is_position_behind(anchor) \
			or (not is_miniboss_el and not entry.was_damaged and distance_squared > NEAR_RANGE * NEAR_RANGE and not in_aim):
		entry.alpha = 0.0
		return _shown.erase(id)
	var point := camera.unproject_position(anchor)
	if not vp_rect.has_point(point):
		entry.alpha = 0.0
		return _shown.erase(id)
	var health := enemy.health
	entry.alpha = 1.0 if (entry.was_damaged or is_miniboss_el) else move_toward(entry.alpha, 1.0, delta / REVEAL_TIME)
	var pos := inv_canvas * point
	var bar := entry.shown_data
	var was_shown := _shown.has(id)
	var changed := not was_shown \
		or pos.distance_squared_to(bar["position"]) > 0.0625 \
		or not is_equal_approx(float(bar["health"]), entry.trail.current) \
		or not is_equal_approx(float(bar["delayed"]), entry.trail.delayed) \
		or not is_equal_approx(float(bar["max_health"]), health.max_health) \
		or not is_equal_approx(float(bar["shield"]), health.shield_points) \
		or not is_equal_approx(float(bar["max_shield"]), health.max_shield) \
		or absf(float(bar["alpha"]) - entry.alpha) > 0.004 \
		or bool(bar["elite"]) != enemy.is_elite \
		or bool(bar["miniboss_elite"]) != is_miniboss_el
	bar["position"] = pos
	bar["health"] = entry.trail.current
	bar["delayed"] = entry.trail.delayed
	bar["max_health"] = health.max_health
	bar["shield"] = health.shield_points
	bar["max_shield"] = health.max_shield
	bar["alpha"] = entry.alpha
	bar["elite"] = enemy.is_elite
	bar["miniboss_elite"] = is_miniboss_el
	if not was_shown:
		_shown[id] = bar
	return changed


func _draw() -> void:
	if not _can_show():
		return
	for bar in _shown.values():
		var alpha: float = bar.alpha
		var elite: bool = bar.get("elite", false)
		var miniboss_el: bool = bar.get("miniboss_elite", false)
		var size: Vector2 = MINIBOSS_BAR_SIZE if miniboss_el else (ELITE_BAR_SIZE if elite else BAR_SIZE)
		var lift := 28.0 if miniboss_el else (14.0 if elite else 4.0)
		var origin: Vector2 = (bar.position - Vector2(size.x * 0.5, size.y + lift)).round()
		_draw_crystal_health_bar(origin, size, bar, alpha, elite, miniboss_el)
		var has_shield: bool = bar.max_shield > 0.0 or bar.shield > 0.0
		var top_y := origin.y - (3.5 if miniboss_el else (2.0 if elite else 1.0))
		if has_shield:
			top_y = _draw_crystal_shield_bar(origin, size, bar, alpha, elite, miniboss_el)
		if miniboss_el:
			_draw_miniboss_emblems(origin, size, top_y, alpha)
		elif elite:
			var mark := origin + Vector2(-8.0, size.y * 0.5)
			_draw_faceted_diamond_alpha(mark, 4.2, 4.2, ELITE_CORE_COLOR, ELITE_RIM_COLOR, alpha)


func _translate_into_scratch(tpl: PackedVector2Array, origin: Vector2) -> void:
	for i in 8:
		_scratch_poly[i] = tpl[i] + origin


func _write_chamfer_into_scratch(rect: Rect2, cuts: Vector4) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var max_cut := minf(rect.size.x, rect.size.y) * 0.45
	var tl := minf(cuts.x, max_cut)
	var tr := minf(cuts.y, max_cut)
	var br := minf(cuts.z, max_cut)
	var bl := minf(cuts.w, max_cut)
	_scratch_poly[0] = Vector2(x0 + tl, y0)
	_scratch_poly[1] = Vector2(x1 - tr, y0)
	_scratch_poly[2] = Vector2(x1, y0 + tr)
	_scratch_poly[3] = Vector2(x1, y1 - br)
	_scratch_poly[4] = Vector2(x1 - br, y1)
	_scratch_poly[5] = Vector2(x0 + bl, y1)
	_scratch_poly[6] = Vector2(x0, y1 - bl)
	_scratch_poly[7] = Vector2(x0, y0 + tl)


func _draw_crystal_health_bar(origin: Vector2, size: Vector2, bar: Dictionary,
		alpha: float, elite: bool, miniboss_el: bool) -> void:
	var shadow_tpl := _tpl_shadow_miniboss if miniboss_el else (_tpl_shadow_elite if elite else _tpl_shadow_normal)
	_translate_into_scratch(shadow_tpl, origin)
	draw_colored_polygon(_scratch_poly, Color(0.006, 0.008, 0.012, (0.58 if miniboss_el else 0.45) * alpha))

	var outer_tpl := _tpl_outer_miniboss if miniboss_el else (_tpl_outer_elite if elite else _tpl_outer_normal)
	_translate_into_scratch(outer_tpl, origin)
	draw_colored_polygon(_scratch_poly, Color(CASING_COLOR, CASING_COLOR.a * alpha))

	var lit_col := MINIBOSS_BRONZE_RIM if miniboss_el else (ELITE_RIM_COLOR if elite else SLATE_BEVEL_LIGHT)
	var lit_alpha := 0.88 if miniboss_el else (0.76 if elite else 0.62)
	var bevel_w := 1.4 if miniboss_el else (1.2 if elite else 1.0)
	_draw_chamfer_bevel(_scratch_poly, Color(lit_col, lit_alpha * alpha), Color(BEVEL_SHADOW, BEVEL_SHADOW.a * alpha), bevel_w)

	var trough_tpl := _tpl_trough_miniboss if miniboss_el else (_tpl_trough_elite if elite else _tpl_trough_normal)
	_translate_into_scratch(trough_tpl, origin)
	draw_colored_polygon(_scratch_poly, Color(TRACK_COLOR, TRACK_COLOR.a * alpha))
	if miniboss_el:
		for i in 8:
			_scratch_loop9[i] = _scratch_poly[i]
		_scratch_loop9[8] = _scratch_poly[0]
		draw_polyline(_scratch_loop9, Color(0.006, 0.008, 0.012, 0.80 * alpha), 1.0, true)

	var inner := origin + Vector2.ONE
	var interior := size - Vector2(2.0, 2.0)
	var current := _fill_width(bar.health, bar.max_health, interior.x)
	var delayed := _fill_width(bar.delayed, bar.max_health, interior.x)
	if delayed > current:
		draw_rect(Rect2(inner + Vector2(current, 0.0), Vector2(delayed - current, interior.y)),
			Color(TRAIL_COLOR, 0.92 * alpha))
	if current > 0.5:
		var fill_rect := Rect2(inner, Vector2(current, interior.y))
		if current >= 3.0 and interior.y >= 3.0:
			_write_chamfer_into_scratch(fill_rect, Vector4(1.0, 0.8, 1.0, 0.8))
			draw_colored_polygon(_scratch_poly, Color(_fill, alpha))
		else:
			draw_rect(fill_rect, Color(_fill, alpha))
		var sheen_h := 1.5 if miniboss_el else 1.0
		draw_rect(Rect2(inner, Vector2(current, minf(sheen_h, interior.y * 0.45))),
			Color(_fill.lightened(0.24), (0.34 if miniboss_el else 0.24) * alpha))


func _draw_crystal_shield_bar(origin: Vector2, size: Vector2, bar: Dictionary,
		alpha: float, elite: bool, miniboss_el: bool) -> float:
	var shield_height := 4.5 if miniboss_el else (3.0 if elite else 2.5)
	var shield_gap := 10.5 if miniboss_el else (6.5 if elite else 4.5)
	var shield_origin := origin - Vector2(0.0, shield_gap)
	var pad := 1.5 if miniboss_el else 1.0
	var shield_tpl := _tpl_shield_miniboss if miniboss_el else (_tpl_shield_elite if elite else _tpl_shield_normal)
	_translate_into_scratch(shield_tpl, origin)
	draw_colored_polygon(_scratch_poly, Color(TRACK_COLOR, TRACK_COLOR.a * alpha))
	var rim_col := MINIBOSS_BRONZE_RIM.lerp(SLATE_BEVEL_LIGHT, 0.45) if miniboss_el else SLATE_BEVEL_LIGHT
	_draw_chamfer_bevel(_scratch_poly, Color(rim_col, (0.78 if miniboss_el else 0.55) * alpha),
		Color(BEVEL_SHADOW, 0.85 * alpha), 1.1 if miniboss_el else 0.9)
	var shield_width := _fill_width(bar.shield, maxf(bar.max_shield, bar.shield), size.x)
	if shield_width > 0.5:
		var fill_rect := Rect2(shield_origin, Vector2(shield_width, shield_height))
		if shield_width >= 3.0 and shield_height >= 3.0:
			_write_chamfer_into_scratch(fill_rect, Vector4(1.2, 1.2, 1.0, 1.0))
			draw_colored_polygon(_scratch_poly, Color(SHIELD_COLOR, alpha))
		else:
			draw_rect(fill_rect, Color(SHIELD_COLOR, alpha))
		draw_rect(Rect2(shield_origin, Vector2(shield_width, minf(1.2, shield_height * 0.40))),
			Color(SHIELD_SHEEN, 0.42 * alpha))
	return shield_origin.y - pad


func _draw_miniboss_emblems(origin: Vector2, size: Vector2, top_y: float, alpha: float) -> void:
	var mid_y := origin.y + size.y * 0.5
	var left_mark := Vector2(origin.x - 11.0, mid_y)
	var right_mark := Vector2(origin.x + size.x + 11.0, mid_y)
	var lip_col := Color(MINIBOSS_BRONZE_RIM, 0.72 * alpha)
	draw_line(Vector2(origin.x - 6.0, mid_y), Vector2(origin.x - 3.5, mid_y), lip_col, 1.2, true)
	draw_line(Vector2(origin.x + size.x + 3.5, mid_y), Vector2(origin.x + size.x + 6.0, mid_y), lip_col, 1.2, true)
	for mark: Vector2 in [left_mark, right_mark]:
		_draw_faceted_diamond_alpha(mark, 5.4, 5.4, MINIBOSS_BRONZE_CORE, MINIBOSS_BRONZE_RIM, alpha)
		_draw_faceted_diamond_alpha(mark, 2.3, 2.3, MINIBOSS_PRISM_CORE, MINIBOSS_PRISM_RIM, alpha)

	var crest_center := Vector2(origin.x + size.x * 0.5, top_y - 7.0)
	var line_y := top_y - 2.4
	draw_line(Vector2(crest_center.x - 24.0, line_y - 0.5), Vector2(crest_center.x + 24.0, line_y - 0.5),
		Color(0.006, 0.008, 0.012, 0.88 * alpha), 1.5, true)
	draw_line(Vector2(crest_center.x - 21.0, line_y + 0.5), Vector2(crest_center.x + 21.0, line_y + 0.5),
		Color(MINIBOSS_BRONZE_RIM, 0.58 * alpha), 1.0, true)
	for side: float in [-1.0, 1.0]:
		var wing := crest_center + Vector2(side * 9.2, 1.6)
		_draw_faceted_diamond_alpha(wing, 3.4, 4.2, ELITE_CORE_COLOR, MINIBOSS_BRONZE_RIM, alpha)
	_draw_faceted_diamond_alpha(crest_center + Vector2(0.0, -1.0), 5.2, 6.6,
		MINIBOSS_BRONZE_CORE, MINIBOSS_BRONZE_RIM, alpha)
	_draw_faceted_diamond_alpha(crest_center + Vector2(0.0, -1.0), 2.3, 3.0,
		MINIBOSS_PRISM_CORE, MINIBOSS_PRISM_RIM, alpha)


func _draw_chamfer_bevel(poly: PackedVector2Array, lit: Color, shadow: Color, width: float) -> void:
	var mid := lit.lerp(shadow, 0.52)
	_scratch_bevel[0] = poly[6]
	_scratch_bevel[1] = poly[7]
	_scratch_bevel[2] = poly[0]
	_scratch_bevel[3] = poly[1]
	draw_polyline(_scratch_bevel, lit, width, true)
	draw_line(poly[1], poly[2], mid, width * 0.85, true)
	draw_line(poly[5], poly[6], mid, width * 0.85, true)
	_scratch_bevel[0] = poly[2]
	_scratch_bevel[1] = poly[3]
	_scratch_bevel[2] = poly[4]
	_scratch_bevel[3] = poly[5]
	draw_polyline(_scratch_bevel, shadow, width, true)


func _draw_faceted_diamond_alpha(center: Vector2, rx: float, ry: float,
		core: Color, rim: Color, alpha: float) -> void:
	var top := center + Vector2(0.0, -ry)
	var right := center + Vector2(rx, 0.0)
	var bot := center + Vector2(0.0, ry)
	var left := center + Vector2(-rx, 0.0)
	_scratch_diamond4[0] = top + Vector2(-0.8, -0.8)
	_scratch_diamond4[1] = right + Vector2(0.8, -0.8)
	_scratch_diamond4[2] = bot + Vector2(0.8, 0.8)
	_scratch_diamond4[3] = left + Vector2(-0.8, 0.8)
	draw_colored_polygon(_scratch_diamond4, Color(0.01, 0.012, 0.018, 0.78 * alpha))
	_scratch_tri3[0] = center
	_scratch_tri3[1] = top
	_scratch_tri3[2] = left
	draw_colored_polygon(_scratch_tri3, Color(rim.lerp(core, 0.35), alpha))
	_scratch_tri3[1] = top
	_scratch_tri3[2] = right
	draw_colored_polygon(_scratch_tri3, Color(core, alpha))
	_scratch_tri3[1] = left
	_scratch_tri3[2] = bot
	draw_colored_polygon(_scratch_tri3, Color(core.darkened(0.32), alpha))
	_scratch_tri3[1] = right
	_scratch_tri3[2] = bot
	draw_colored_polygon(_scratch_tri3, Color(core.darkened(0.56), alpha))


func _fill_width(value: float, maximum: float, width: float) -> float:
	return roundf(width * clampf(value / maxf(maximum, 0.001), 0.0, 1.0))
