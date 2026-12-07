class_name CrystalSlumberStatus
extends Node3D
## Enemy-local crystallization and freeze status for Laser Aspect 3 ("残响·沉眠").
## Full-heat beam stacks crystallization to 100%, freezing the target for 1.5s
## and arming a +60% vulnerability multiplier on the next burst hit.

signal crystallized(target: Node3D, freeze_duration: float)
signal vulnerability_consumed(target: Node3D, bonus_damage: float)

const FREEZE_DURATION := 1.5
const NEXT_BURST_VULNERABILITY := 0.60
const PROGRESS_DECAY_DELAY := 1.2
const PROGRESS_DECAY_RATE := 0.18
const VULNERABILITY_GRACE_TIME := 0.08

var actor: Node3D
var health: Health
var progress := 0.0
var frozen_remaining := 0.0
var vulnerability_armed := false
var vulnerability_multiplier := 1.0 + NEXT_BURST_VULNERABILITY
var freeze_count := 0
var _since_stack := 0.0
var _vuln_grace := 0.0
var _previous_time_scale := 1.0
var _applied_stun := false
var _shell_visual: Node3D


func _ready() -> void:
	name = "CrystalSlumberStatus"
	if actor == null:
		actor = get_parent() as Node3D
	if health == null and actor != null:
		health = actor.get_node_or_null("Health") as Health
	if health != null:
		if not health.before_damage.is_connected(_on_before_damage):
			health.before_damage.connect(_on_before_damage)
		if not health.died.is_connected(_on_died):
			health.died.connect(_on_died)


func add_crystallization(amount: float, boons: BoonManager = null) -> bool:
	if health == null or health.is_dead() or amount <= 0.0:
		return false
	_since_stack = 0.0
	if frozen_remaining > 0.0:
		return false
	progress = minf(progress + amount, 1.0)
	if progress >= 1.0 - 0.0001:
		progress = 0.0
		_trigger_freeze(boons)
		return true
	return false


func is_frozen() -> bool:
	return frozen_remaining > 0.0


func has_vulnerability() -> bool:
	return vulnerability_armed


func _trigger_freeze(boons: BoonManager) -> void:
	freeze_count += 1
	var duration := FREEZE_DURATION
	if boons != null and boons.has_method("apply_hard_cc") and actor != null and "is_boss" in actor and bool(actor.is_boss):
		duration = maxf(float(boons.call("apply_hard_cc", actor, FREEZE_DURATION)), 0.0)
	if duration > 0.0:
		if not _applied_stun and actor != null and "boon_stunned" in actor and "boon_time_scale" in actor:
			_previous_time_scale = float(actor.boon_time_scale)
			actor.boon_stunned = true
			actor.boon_time_scale = 0.0
			_applied_stun = true
		frozen_remaining = maxf(frozen_remaining, duration)
		_spawn_crystal_shell()
	vulnerability_armed = true
	vulnerability_multiplier = 1.0 + NEXT_BURST_VULNERABILITY
	_vuln_grace = VULNERABILITY_GRACE_TIME
	crystallized.emit(actor, duration)


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if health == null or health.is_dead() or not is_instance_valid(actor):
		_clear_freeze()
		queue_free()
		return
	if _vuln_grace > 0.0:
		_vuln_grace = maxf(_vuln_grace - delta, 0.0)
	if frozen_remaining > 0.0:
		frozen_remaining = maxf(frozen_remaining - delta, 0.0)
		if is_instance_valid(_shell_visual):
			_shell_visual.rotate_y(delta * 0.45)
		if frozen_remaining <= 0.0:
			_clear_freeze()
	elif progress > 0.0:
		_since_stack += delta
		if _since_stack >= PROGRESS_DECAY_DELAY:
			progress = maxf(progress - PROGRESS_DECAY_RATE * delta, 0.0)


func _on_before_damage(ctx: Dictionary) -> void:
	if not vulnerability_armed or ctx.get("cancelled", false):
		return
	if bool(ctx.get("slumber_freeze_tick", false)):
		return
	if bool(ctx.get("beam", false)) and _vuln_grace > 0.0:
		return
	var base := maxf(float(ctx.get("damage", 0.0)), 0.0)
	if base <= 0.0:
		return
	var boosted := base * vulnerability_multiplier
	ctx["damage"] = boosted
	ctx["slumber_vulnerability_triggered"] = true
	vulnerability_armed = false
	vulnerability_consumed.emit(actor, boosted - base)


func _clear_freeze() -> void:
	frozen_remaining = 0.0
	if _applied_stun and is_instance_valid(actor) and "boon_stunned" in actor and "boon_time_scale" in actor:
		actor.boon_stunned = false
		actor.boon_time_scale = maxf(_previous_time_scale, 0.01) if _previous_time_scale > 0.0 else 1.0
	_applied_stun = false
	if is_instance_valid(_shell_visual):
		_shell_visual.queue_free()
	_shell_visual = null


func _spawn_crystal_shell() -> void:
	if is_instance_valid(_shell_visual) or actor == null:
		return
	var root := Node3D.new()
	root.name = "CrystalFreezeShell"
	root.position = Vector3(0.0, 0.95, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.68, 0.72, 0.36)
	mat.emission_enabled = true
	mat.emission = Color(0.32, 0.82, 0.80)
	mat.emission_energy_multiplier = 1.4
	mat.metallic = 0.25
	mat.roughness = 0.18
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Faceted hexagonal crystal cage prisms (zero plastic spheres)
	for i in 6:
		var shard := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.26, 1.35 if i % 2 == 0 else 1.05, 0.14)
		shard.mesh = prism
		shard.material_override = mat
		var angle := float(i) * TAU / 6.0
		shard.position = Vector3(cos(angle) * 0.56, -0.08 if i % 2 == 0 else 0.06, sin(angle) * 0.56)
		shard.rotation = Vector3(0.14 if i % 2 == 0 else -0.12, -angle + PI * 0.5, 0.18 if i % 2 == 0 else -0.18)
		root.add_child(shard)

	actor.add_child(root)
	_shell_visual = root


func _on_died(_source: Node) -> void:
	_clear_freeze()
	queue_free()


func _exit_tree() -> void:
	_clear_freeze()
