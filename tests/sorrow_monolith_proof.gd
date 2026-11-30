extends Node3D
## Uses the formal Sorrow room and the real combat state for each capture.
const ROOM := preload("res://maps/realms/sorrow_boss.tscn")
const OUTPUT := "res://docs/proof/sorrow-monolith-tidekeeper"

var _boss: SorrowMonolith
var _figure: SorrowMonolithVisual
var _camera: Camera3D
var _failed := false

func _ready() -> void:
	var room := ROOM.instantiate() as RealmStage
	add_child(room)
	_boss = room.enemies[0] as SorrowMonolith
	_figure = _boss.visual as SorrowMonolithVisual
	room.hud.hide()
	room.player.hide()
	room.player.health.invulnerable = true
	room.player.set_physics_process(false)
	room.player.set_process_input(false)
	room.player.position = Vector3(0, 0.05, 9.1)
	_boss.position = Vector3(-2.8, 0.05, -4.6)
	_boss._face(room.player.global_position - _boss.global_position, 1.0)
	_boss.action_left = 60.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_camera = Camera3D.new()
	_camera.fov = 47.0
	add_child(_camera)
	_camera.current = true
	_view(Vector3(4.2, 2.45, -7.0), 2.04)
	await _capture("01-mourner")
	_view(Vector3(0.83, 3.15, -2.38), 3.51)
	await _capture("05-portrait")
	_view(Vector3(4.2, 2.45, -7.0), 2.04)

	_boss.begin_move(SorrowMonolith.Move.VORTEX)
	await _wait_until(func() -> bool: return _figure._charge >= 0.96)
	await _capture("02-draw-water")
	await _wait_until(func() -> bool: return _boss.vortices_released >= 1)

	_boss.start_submerge()
	await _wait_until(func() -> bool: return _figure._form.position.y < -2.4)
	await _capture("03-dive")
	await _wait_until(func() -> bool: return not _boss.submerged and _boss.emergence_depth() > 1.3)
	await _wait_until(func() -> bool: return _boss.emergence_depth() < 1.8)
	_view(Vector3(3.8, 1.85, -6.4), 1.25)
	await _capture("04-emerge")

	room.queue_free()
	for i in 5:
		await RenderingServer.frame_post_draw
	get_tree().quit(1 if _failed else 0)

func _view(offset: Vector3, look_height: float) -> void:
	_camera.global_position = _boss.to_global(offset)
	_camera.look_at(_boss.to_global(Vector3(0.24, look_height, 0.0)))

func _wait_until(condition: Callable) -> void:
	for i in 180:
		if condition.call():
			return
		await get_tree().physics_frame
	_failed = true

func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(folder)
	var result := get_viewport().get_texture().get_image().save_jpg(folder.path_join(label + ".jpg"), 0.90)
	print("SORROW NATIVE %s: image=%d action=%d vortices=%d submerged=%s depth=%.2f" % [
		label, result, _boss.action, _boss.vortices_released, _boss.submerged, -_figure._form.position.y])
	_failed = _failed or result != OK
