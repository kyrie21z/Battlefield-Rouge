class_name PlayerReviveSequence
extends Node
## In-combat revival presentation (Defiance / Stubborn Ember / Anchor Watch / Rift):
## replays the lethal-hit PlayerDeathShatter pullback + 56-shard crystal shatter,
## then cuts straight into the HubBodyReassembly ritual (no black fade in
## between) and returns to first-person control. Presentation only; Health and
## RealmStage own HP, invulnerability, HUD and input gating.

signal completed

## Invulnerability window kept after control returns (seconds).
const POST_REVIVE_GRACE := 1.0
## Nominal lengths of the reused presentations:
## PlayerDeathShatter: PULLBACK 0.38 + SHATTER 1.05 + AFTERMATH 0.42
## HubBodyReassembly: SCATTERED 0.25 + CONVERGE 1.15 + SOLIDIFY 0.30 + CAMERA_RETURN 0.65
const SHATTER_TOTAL := 0.38 + 1.05 + 0.42
const REASSEMBLY_TOTAL := 0.25 + 1.15 + 0.30 + 0.65
const TOTAL_DURATION := SHATTER_TOTAL + REASSEMBLY_TOTAL

var shatter: PlayerDeathShatter
var reassembly: HubBodyReassembly

var _player: Player
var _completed := false


func _init() -> void:
	name = "PlayerReviveSequence"
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_active() -> bool:
	return is_instance_valid(shatter) or is_instance_valid(reassembly)


func begin(target_player: Player) -> bool:
	if _completed or is_active():
		return false
	if not is_instance_valid(target_player) or not target_player.is_inside_tree():
		return false
	_player = target_player
	shatter = PlayerDeathShatter.new()
	add_child(shatter)
	shatter.completed.connect(_on_shatter_completed, CONNECT_ONE_SHOT)
	if not shatter.begin(_player, &"combat"):
		shatter.queue_free()
		shatter = null
		return false
	# Revival must not pass through the death flow's fade-to-black: the shatter
	# cuts straight into the reassembly. Also keep the speed-driven leg blend
	# alive so dying mid-run settles to the resting stance instead of freezing
	# the run cycle that PlayerDeathShatter would otherwise leave paused.
	if is_instance_valid(shatter._fade_rect):
		shatter._fade_rect.visible = false
	var body := _player.get_node_or_null("ShadowBody") as ProtagonistBody
	if is_instance_valid(body):
		body.set_process(true)
	return true


func cancel() -> void:
	## Remove synchronously so children's _exit_tree restores camera / hitstop /
	## player state before the caller starts another presentation (e.g. real death).
	if is_inside_tree():
		var parent := get_parent()
		if parent != null:
			parent.remove_child(self)
	queue_free()


func _on_shatter_completed() -> void:
	if _completed:
		return
	var framing_start := Vector3.ZERO
	var has_framing := false
	if is_instance_valid(shatter) and is_instance_valid(shatter.camera) and shatter.camera.is_inside_tree():
		framing_start = shatter.camera.global_transform.origin
		has_framing = true
	if is_instance_valid(shatter):
		shatter.queue_free()
		shatter = null
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		_finish()
		return
	reassembly = HubBodyReassembly.new()
	add_child(reassembly)
	reassembly.completed.connect(_on_reassembly_completed, CONNECT_ONE_SHOT)
	if has_framing:
		# Keep the death shatter's final framing and glide in closer from the
		# same side so the cut reads as one continuous shot.
		var focus := _player.global_position + Vector3(0.0, 1.02, 0.0)
		var to_cam := framing_start - focus
		var converge := framing_start
		if to_cam.length() > 2.2:
			converge = focus + to_cam.normalized() * maxf(to_cam.length() - 0.70, 1.9)
		converge.y = maxf(converge.y, focus.y + 0.45)
		reassembly.set_camera_framing(framing_start, converge)
	if not reassembly.begin(_player):
		reassembly.queue_free()
		reassembly = null
		_restore_player_fallback()
		_finish()
		return


func _on_reassembly_completed() -> void:
	if _completed:
		return
	if is_instance_valid(reassembly):
		reassembly.queue_free()
		reassembly = null
	_finish()


func _finish() -> void:
	if _completed:
		return
	_completed = true
	completed.emit()


## Mirrors HubBodyReassembly._restore_player_state when the rebuild cannot start.
func _restore_player_fallback() -> void:
	if not is_instance_valid(_player):
		return
	var body := _player.get_node_or_null("ShadowBody") as ProtagonistBody
	if is_instance_valid(body):
		body.settle_to_idle()
		body.set_third_person_visible(false)
		body.show()
	var crown := _player.get_node_or_null("CrownVoiceSystem")
	if is_instance_valid(crown) and crown.has_method("set_cinematic_hidden"):
		crown.call("set_cinematic_hidden", false)
	if is_instance_valid(_player.view_camera):
		_player.view_camera.fov = _player.base_fov
		_player.view_camera.transform = Transform3D.IDENTITY
		_player.view_camera.make_current()
	if _player.is_weapon_held() and is_instance_valid(_player.weapon):
		_player.weapon.show()
	_player.set_cinematic_locked(false)
