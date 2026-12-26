extends Node
## Real GPU Vulkan screenshot proof for the 3-slot preset save system & TitleScreen Crystal UI.
## Saves verification PNGs to /tmp/save_slots_verify/ (never committed to git).

const TITLE_SCENE := preload("res://ui/title_screen/title_screen.tscn")
const HUB_SCENE := preload("res://levels/stasis_hub/stasis_hub.tscn")

var _out_dir := "/tmp/save_slots_verify"
var _failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.trim_prefix("--out=")
	if _out_dir.begins_with("res://") or _out_dir.begins_with("user://"):
		_out_dir = ProjectSettings.globalize_path(_out_dir)
	if DisplayServer.get_name() == "headless":
		push_error("save_slots_proof requires a GPU display")
		get_tree().quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(_out_dir) != OK:
		push_error("Cannot create output directory: " + _out_dir)
		get_tree().quit(1)
		return

	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await _frames(4)

	var prev_settings := GameSettings.settings_path
	var tmp_settings := "user://save_slots_proof_settings_%d.cfg" % OS.get_process_id()
	GameSettings.settings_path = tmp_settings

	var root_dir := "user://save_slots_proof_root_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root_dir))
	var prev_root := MetaProgression.slot_root_dir
	var prev_override := MetaProgression.override_path
	MetaProgression.override_path = ""
	MetaProgression.slot_root_dir = root_dir
	MetaProgression.active_slot = MetaSaveSlots.SLOT_FRESH
	MetaProgression.load_save()

	await _capture_title_and_modal()
	await _capture_hub_armory_slot3()

	MetaProgression.slot_root_dir = prev_root
	MetaProgression.override_path = prev_override
	GameSettings.settings_path = prev_settings
	_cleanup_dir(root_dir)
	var abs_cfg := ProjectSettings.globalize_path(tmp_settings)
	if FileAccess.file_exists(abs_cfg):
		DirAccess.remove_absolute(abs_cfg)

	print("SAVE_SLOTS_PROOF %s" % ("ALL PASSED" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


func _save(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(filename)
	var ok := img != null and img.save_png(path) == OK
	if ok:
		print("  [ok] saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])
	else:
		_failures += 1
		print("  [FAIL] could not save %s" % path)


func _capture_title_and_modal() -> void:
	var title := TITLE_SCENE.instantiate() as TitleScreen
	add_child(title)
	await _frames(6)
	var save_btn := title.find_child("SaveSlots", true, false) as Button
	if save_btn != null:
		save_btn.grab_focus()
	await get_tree().create_timer(0.35).timeout
	await _frames(4)
	await _save("01_title_screen_slot1.png")

	var modal := title.get_node("SaveSlotsModal") as SaveSlotsModal
	modal.open(MetaProgression)
	await get_tree().create_timer(0.42).timeout
	await _frames(4)
	await _save("02_save_slots_modal_open.png")

	var select_2 := modal.find_child("SelectSlot_2", true, false) as Button
	if select_2 != null:
		select_2.pressed.emit()
	await get_tree().create_timer(0.25).timeout
	await _frames(4)
	await _save("03_save_slots_modal_slot2_active.png")

	var select_3 := modal.find_child("SelectSlot_3", true, false) as Button
	if select_3 != null:
		select_3.pressed.emit()
	await get_tree().create_timer(0.25).timeout
	modal.close()
	await get_tree().create_timer(0.35).timeout
	await _frames(4)
	var primary := title.find_child("Primary", true, false) as Button
	if primary != null:
		primary.grab_focus()
	await _frames(3)
	await _save("04_title_screen_slot3_full.png")

	title.queue_free()
	await _frames(4)


func _capture_hub_armory_slot3() -> void:
	var hub := HUB_SCENE.instantiate() as StasisHub
	add_child(hub)
	await _frames(3)
	var armory := hub.open_armory("laser")
	await get_tree().create_timer(0.35).timeout
	await _frames(2)
	await _save("05_hub_armory_slot3_unlocked.png")
	if is_instance_valid(armory) and armory.has_method("close"):
		armory.close()
	hub.queue_free()
	await _frames(2)


func _cleanup_dir(dir_path: String) -> void:
	var abs_d := ProjectSettings.globalize_path(dir_path)
	var da := DirAccess.open(abs_d)
	if da != null:
		da.list_dir_begin()
		var entry := da.get_next()
		while not entry.is_empty():
			if not da.current_is_dir():
				da.remove(entry)
			entry = da.get_next()
		da.list_dir_end()
	DirAccess.remove_absolute(abs_d)
