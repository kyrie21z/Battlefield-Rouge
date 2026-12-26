extends Node
## Headless unit & integration test for 3-slot preset saves, independent persistence,
## reset-to-preset, legacy compatibility, --meta-test-profile isolation, and TitleScreen UI.

const BOOT := preload("res://ui/game_start.tscn")

var _checks := 0
var _failures := 0
var _temp_dirs: Array[String] = []
var _temp_files: Array[String] = []
var _temp_stores: Array[MetaProgressionStore] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	tree.create_timer(60.0).timeout.connect(func(): tree.quit(2))

	_test_autoload_isolation()
	_test_three_presets_and_isolation()
	_test_reset_and_corruption_recovery()
	_test_legacy_v1_slot1_compatibility()
	_test_override_path_sibling_isolation()
	await _test_ready_cold_reload_and_transient_reset()
	await _test_title_screen_save_slots_ui()

	_cleanup_temp()
	var ok := _failures == 0
	print("META_SAVE_SLOTS_TEST %s (%d checks, %d failed)" % [
		"ALL PASSED" if ok else "FAIL", _checks, _failures])
	tree.quit(0 if ok else 1)


func _check(label: String, passed: bool, detail := "") -> void:
	_checks += 1
	if not passed:
		_failures += 1
		var suffix := (" -- " + detail) if not detail.is_empty() else ""
		print("[FAIL] %s%s" % [label, suffix])
	else:
		print("[ok] %s" % label)


func _make_root_dir(tag: String) -> String:
	var dir_path := "user://meta_test_slots_%s_%d_%d" % [tag, OS.get_process_id(), _temp_dirs.size()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	_temp_dirs.append(dir_path)
	return dir_path


func _make_store(root_dir: String) -> MetaProgressionStore:
	var store := MetaProgressionStore.new()
	store.slot_root_dir = root_dir
	store.active_slot = store._load_active_slot_index()
	store.load_save()
	_temp_stores.append(store)
	return store


func _test_autoload_isolation() -> void:
	_check("autoload boots isolated from user://meta_progression.json",
		MetaProgression.isolated_profile
		and MetaProgression.save_path() != MetaProgressionStore.SAVE_PATH
		and MetaProgression.slot_index_path() != "user://" + MetaSaveSlots.SLOT_INDEX_FILENAME)


func _test_three_presets_and_isolation() -> void:
	var root := _make_root_dir("presets")
	var store := _make_store(root)

	# Slot 1: Fresh blank slate (read-only on first boot)
	_check("fresh boot defaults to Slot 1 without writing disk",
		store.active_slot == MetaSaveSlots.SLOT_FRESH
		and not FileAccess.file_exists(store.slot_path_for(MetaSaveSlots.SLOT_FRESH))
		and not FileAccess.file_exists(store.slot_path_for(MetaSaveSlots.SLOT_MID))
		and not FileAccess.file_exists(store.slot_path_for(MetaSaveSlots.SLOT_FULL)))
	_check("Slot 1 fresh values match defaults",
		store.will_shards == 0 and store.reality_anchors == 0
		and store.unlocked_weapons == [WeaponCatalog.DEFAULT_WEAPON_ID]
		and store.unlocked_keepsakes == [KeepsakeCatalog.DEFAULT_KEEPSAKE_ID]
		and not store.opening_completed and not store.has_profile())

	# Uninitialized summaries are computed in-memory without writing slot 2/3 to disk
	var initial_summaries := store.all_slot_summaries()
	_check("all_slot_summaries returns 3 slots without dirtying disk",
		initial_summaries.size() == 3
		and not FileAccess.file_exists(store.slot_path_for(MetaSaveSlots.SLOT_MID))
		and not FileAccess.file_exists(store.slot_path_for(MetaSaveSlots.SLOT_FULL))
		and int(initial_summaries[1]["will_shards"]) == MetaSaveSlots.MID_WILL_SHARDS
		and int(initial_summaries[1]["unlocked_weapons_count"]) == WeaponCatalog.IDS.size()
		and int(initial_summaries[2]["will_shards"]) == MetaSaveSlots.FULL_WILL_SHARDS
		and int(initial_summaries[2]["mirror_ranks_sum"]) == int(initial_summaries[2]["mirror_ranks_max"]))

	# Switch to Slot 2: Mid-tier preset
	_check("select_slot(2) initializes mid-tier preset and persists",
		store.select_slot(MetaSaveSlots.SLOT_MID)
		and store.active_slot == MetaSaveSlots.SLOT_MID
		and FileAccess.file_exists(store.slot_path_for(MetaSaveSlots.SLOT_MID)))
	var mid_all_weapons_lv1 := store.unlocked_weapons.size() == WeaponCatalog.IDS.size()
	for wid in WeaponCatalog.IDS:
		if not store.is_weapon_unlocked(wid) or store.get_weapon_level(wid) != WeaponCatalog.MIN_LEVEL:
			mid_all_weapons_lv1 = false
	var mid_mirror_zero := true
	for nid in MetaProgressionStore.MIRROR_NODES:
		if store.raw_mirror_rank(nid) != 0:
			mid_mirror_zero = false
	_check("Slot 2 preset grants 320 will, 6 anchors, all 5 weapons Lv1, 3 keepsakes, 0 mirror ranks",
		store.will_shards == MetaSaveSlots.MID_WILL_SHARDS
		and store.reality_anchors == MetaSaveSlots.MID_REALITY_ANCHORS
		and mid_all_weapons_lv1 and mid_mirror_zero
		and store.unlocked_aspects.size() == WeaponAspectCatalog.default_unlocked_ids().size()
		and store.unlocked_keepsakes.size() == MetaSaveSlots.MID_KEEPSAKES.size()
		and store.opening_completed and not store.reconciled and store.has_profile())

	# Mutate Slot 2 (purchase mirror + upgrade rifle + equip rifle)
	_check("Slot 2 mutations succeed using preset budget",
		store.purchase_mirror("resolve")
		and store.upgrade_weapon("rifle")
		and store.equip_weapon("rifle")
		and store.will_shards == MetaSaveSlots.MID_WILL_SHARDS - 20
		and store.reality_anchors == MetaSaveSlots.MID_REALITY_ANCHORS - 1
		and store.get_weapon_level("rifle") == 2)

	# Switch to Slot 3: Full-unlock preset
	_check("select_slot(3) initializes full-unlock preset cleanly",
		store.select_slot(MetaSaveSlots.SLOT_FULL)
		and store.active_slot == MetaSaveSlots.SLOT_FULL
		and FileAccess.file_exists(store.slot_path_for(MetaSaveSlots.SLOT_FULL)))
	var full_weapons_ok := store.unlocked_weapons.size() == WeaponCatalog.IDS.size()
	for wid in WeaponCatalog.IDS:
		if not store.is_weapon_unlocked(wid) or store.get_weapon_level(wid) != WeaponCatalog.MAX_LEVEL:
			full_weapons_ok = false
	var full_aspects_ok := store.unlocked_aspects.size() == WeaponAspectCatalog.all_ids().size()
	for aid in WeaponAspectCatalog.all_ids():
		var expected_rank := WeaponAspectCatalog.MIN_RANK if WeaponAspectCatalog.is_original(aid) else WeaponAspectCatalog.MAX_RANK
		if not store.is_aspect_unlocked(aid) or store.get_aspect_rank(aid) != expected_rank:
			full_aspects_ok = false
	var full_keepsakes_ok := store.unlocked_keepsakes.size() == KeepsakeCatalog.IDS.size()
	for ks_id in KeepsakeCatalog.IDS:
		if not store.is_keepsake_unlocked(ks_id) or store.keepsake_rank(ks_id) != KeepsakeCatalog.MAX_RANK:
			full_keepsakes_ok = false
	var full_mirror_ok := true
	for nid in MetaProgressionStore.MIRROR_NODES:
		var max_r := int((MetaProgressionStore.MIRROR_NODES[nid] as Dictionary)["max_rank"])
		if store.raw_mirror_rank(nid) != max_r:
			full_mirror_ok = false
	_check("Slot 3 preset maxes currencies, 5 weapons Lv5, 15 aspects, 8 keepsakes 3-star, 16 mirror nodes, edicts & codex",
		store.will_shards == MetaSaveSlots.FULL_WILL_SHARDS
		and store.reality_anchors == MetaSaveSlots.FULL_REALITY_ANCHORS
		and full_weapons_ok and full_aspects_ok and full_keepsakes_ok and full_mirror_ok
		and store.reconciled and store.is_edicts_unlocked() and store.selected_total_heat() == 0
		and store.opening_completed and store.introduced_realms.is_empty()
		and store.discovered_boons.size() == BoonCatalog.all().size())

	# Mutate Slot 3 and verify Slot 1 & Slot 2 isolation + cold reload of remembered active slot
	_check("Slot 3 equip laser persists independently", store.equip_weapon("laser"))
	var cold := _make_store(root)
	_check("cold reload remembers last active slot (Slot 3) and its mutations",
		cold.active_slot == MetaSaveSlots.SLOT_FULL and cold.equipped_weapon == "laser")
	_check("switching back to Slot 2 retains earlier Slot 2 mutations untouched by Slot 3",
		cold.select_slot(MetaSaveSlots.SLOT_MID)
		and cold.equipped_weapon == "rifle"
		and cold.get_weapon_level("rifle") == 2
		and cold.will_shards == MetaSaveSlots.MID_WILL_SHARDS - 20
		and cold.raw_mirror_rank("resolve") == 1)
	_check("switching back to Slot 1 remains completely untouched blank slate",
		cold.select_slot(MetaSaveSlots.SLOT_FRESH)
		and cold.will_shards == 0 and cold.reality_anchors == 0
		and cold.unlocked_weapons == [WeaponCatalog.DEFAULT_WEAPON_ID]
		and not cold.has_profile())


func _test_reset_and_corruption_recovery() -> void:
	var root := _make_root_dir("reset")
	var store := _make_store(root)
	_check("setup Slot 2 & mutate before reset",
		store.select_slot(MetaSaveSlots.SLOT_MID)
		and store.purchase_mirror("resolve")
		and store.upgrade_weapon("shotgun"))
	var slot2_path := store.slot_path_for(MetaSaveSlots.SLOT_MID)
	var before_bytes := FileAccess.get_file_as_bytes(slot2_path)
	_check("reset_slot_to_preset(2) restores exact mid preset and backs up .bak",
		store.reset_slot_to_preset(MetaSaveSlots.SLOT_MID)
		and store.will_shards == MetaSaveSlots.MID_WILL_SHARDS
		and store.reality_anchors == MetaSaveSlots.MID_REALITY_ANCHORS
		and store.raw_mirror_rank("resolve") == 0
		and store.get_weapon_level("shotgun") == WeaponCatalog.MIN_LEVEL
		and FileAccess.get_file_as_bytes(slot2_path + ".bak") == before_bytes)

	# Corrupt inactive Slot 3 (both main and .bak) and verify safe rejection + reset recovery
	var slot3_path := store.slot_path_for(MetaSaveSlots.SLOT_FULL)
	var bad_file := FileAccess.open(slot3_path, FileAccess.WRITE)
	bad_file.store_string("{corrupt")
	bad_file.close()
	var bad_summary := store.slot_summary(MetaSaveSlots.SLOT_FULL)
	_check("corrupt inactive slot reports is_corrupt without crashing",
		bool(bad_summary["is_corrupt"]) and bool(bad_summary["exists_on_disk"]))
	_check("select_slot on corrupt slot fails safely and preserves active Slot 2",
		not store.select_slot(MetaSaveSlots.SLOT_FULL)
		and store.active_slot == MetaSaveSlots.SLOT_MID
		and store.will_shards == MetaSaveSlots.MID_WILL_SHARDS)
	_check("reset_slot_to_preset repairs corrupt inactive slot cleanly",
		store.reset_slot_to_preset(MetaSaveSlots.SLOT_FULL)
		and store.select_slot(MetaSaveSlots.SLOT_FULL)
		and store.will_shards == MetaSaveSlots.FULL_WILL_SHARDS)


func _test_legacy_v1_slot1_compatibility() -> void:
	var root := _make_root_dir("legacy")
	var slot1_path := root.path_join("meta_progression.json")
	var helper := MetaProgressionStore.new()
	_temp_stores.append(helper)
	var legacy_payload := {
		"version": 1,
		"will_shards": 145,
		"reality_anchors": 2,
		"levels": {
			"resolve": 3, "reflex": 1, "defiance": 1,
			"focus": 0, "reroll": 1, "first_edge": 1, "keepsake_slots": 2,
		},
		"settled_runs": ["legacy-run-1"],
		"history": {"run_count": 4, "last_depth": 2, "death_cause": "sloth"},
	}
	var file := FileAccess.open(slot1_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"payload": legacy_payload, "checksum": helper._checksum(legacy_payload)}, "\t", true))
	file.close()

	var store := _make_store(root)
	_check("existing legacy v1 meta_progression.json loads into Slot 1 and migrates cleanly",
		store.active_slot == MetaSaveSlots.SLOT_FRESH
		and store.will_shards == 145
		and store.reality_anchors == 2 + 9
		and store.raw_mirror_rank("resolve") == 3
		and store.history.run_count == 4)
	_check("switching to Slot 2 does not alter migrated legacy Slot 1",
		store.select_slot(MetaSaveSlots.SLOT_MID)
		and store.will_shards == MetaSaveSlots.MID_WILL_SHARDS
		and store.select_slot(MetaSaveSlots.SLOT_FRESH)
		and store.will_shards == 145)


func _test_override_path_sibling_isolation() -> void:
	var base := "user://meta_test_profile_iso_%d.json" % OS.get_process_id()
	_temp_files.append(base)
	_temp_files.append(base.replace(".json", "_slot_2.json"))
	_temp_files.append(base.replace(".json", "_slot_3.json"))
	_temp_files.append(base.replace(".json", "_active_slot.json"))

	var store := MetaProgressionStore.new()
	_temp_stores.append(store)
	store.override_path = base
	store.load_save()
	_check("override_path Slot 1 matches exact override_path and Slot 2/3 stay isolated siblings",
		store.slot_path_for(MetaSaveSlots.SLOT_FRESH) == base
		and store.slot_path_for(MetaSaveSlots.SLOT_MID) == base.replace(".json", "_slot_2.json")
		and store.slot_path_for(MetaSaveSlots.SLOT_FULL) == base.replace(".json", "_slot_3.json")
		and store.slot_index_path() == base.replace(".json", "_active_slot.json"))
	_check("selecting Slot 2 on override_path writes only sibling file",
		store.select_slot(MetaSaveSlots.SLOT_MID)
		and FileAccess.file_exists(base.replace(".json", "_slot_2.json")))


func _test_ready_cold_reload_and_transient_reset() -> void:
	# 1) override_path cold reload through real _ready() remembers active slot
	var base := "user://meta_test_ready_iso_%d.json" % OS.get_process_id()
	_temp_files.append(base)
	_temp_files.append(base.replace(".json", "_slot_2.json"))
	_temp_files.append(base.replace(".json", "_slot_3.json"))
	_temp_files.append(base.replace(".json", "_active_slot.json"))

	var writer := MetaProgressionStore.new()
	writer.override_path = base
	add_child(writer)
	await get_tree().process_frame
	_check("override_path _ready selects Slot 3 and equips laser",
		writer.select_slot(MetaSaveSlots.SLOT_FULL) and writer.equip_weapon("laser"))
	writer.queue_free()
	await get_tree().process_frame

	var reader := MetaProgressionStore.new()
	reader.override_path = base
	add_child(reader)
	await get_tree().process_frame
	_check("override_path cold _ready remembers Slot 3 and equipped laser",
		reader.active_slot == MetaSaveSlots.SLOT_FULL and reader.equipped_weapon == "laser")
	reader.queue_free()
	await get_tree().process_frame

	# 2) slot_root_dir node added to tree does not wipe its directory on _exit_tree()
	var root := _make_root_dir("ready_root")
	var dir_writer := MetaProgressionStore.new()
	dir_writer.slot_root_dir = root
	add_child(dir_writer)
	await get_tree().process_frame
	_check("slot_root_dir _ready persists Slot 2 without setting _cleanup_profile",
		dir_writer.select_slot(MetaSaveSlots.SLOT_MID) and not dir_writer._cleanup_profile)
	dir_writer.queue_free()
	await get_tree().process_frame
	_check("slot_root_dir files survive _exit_tree cleanly",
		FileAccess.file_exists(root.path_join(MetaSaveSlots.SLOT_2_FILENAME))
		and FileAccess.file_exists(root.path_join(MetaSaveSlots.SLOT_INDEX_FILENAME)))

	# 3) Switching to another slot with an active_run clears cross-slot transient mirror/room state
	var ck_store := _make_store(root)
	var checkpoint_b := {
		"run_id": "slot3-active-run", "run_seed": 42, "order": [0, 1, 2, 3],
		"floor_index": 0, "room_index": 0, "room_schema": MetaProgressionStore.ACTIVE_RUN_ROOM_SCHEMA,
		"defeated": [], "deprivations": [], "shards": [], "hp": 100.0, "boon_ids": [],
		"fragment_state": {}, "rerolls": 1, "selections": [], "entry_reward_claimed": false,
		"earned_will": 0, "earned_anchors": 0, "defiance_consumed": false,
	}
	_check("prepare Slot 3 with active_run checkpoint",
		ck_store.select_slot(MetaSaveSlots.SLOT_FULL) and ck_store.save_active_run(checkpoint_b))
	_check("switch to Slot 2 and dirty transient room/mirror fields",
		ck_store.select_slot(MetaSaveSlots.SLOT_MID))
	ck_store.begin_room("0:0:combat")
	ck_store.stubborn_ember_used_in_room = true
	ck_store.codex_save_pending = true
	ck_store.last_pride_reaction = "stale"
	_check("switching back to Slot 3 with non-empty active_run clears cross-slot transient fields",
		ck_store.select_slot(MetaSaveSlots.SLOT_FULL)
		and ck_store.has_active_run()
		and not ck_store.stubborn_ember_used_in_room
		and ck_store._current_room_key.is_empty()
		and not ck_store.codex_save_pending
		and ck_store.last_pride_reaction.is_empty())


func _test_title_screen_save_slots_ui() -> void:
	var tree := get_tree()
	var original_settings := GameSettings.settings_path
	var tmp_settings := "user://meta_slots_ui_settings_%d.cfg" % OS.get_process_id()
	_temp_files.append(tmp_settings)
	GameSettings.settings_path = tmp_settings

	# Ensure MetaProgression starts clean on Slot 1
	MetaProgression.select_slot(MetaSaveSlots.SLOT_FRESH)
	MetaProgression.reset_slot_to_preset(MetaSaveSlots.SLOT_FRESH)

	var boot := BOOT.instantiate()
	tree.root.add_child(boot)
	tree.current_scene = boot
	await tree.process_frame
	await tree.process_frame

	var title: TitleScreen = boot.title_screen
	var slots_btn := title.find_child("SaveSlots", true, false) as Button
	var modal := title.get_node("SaveSlotsModal") as SaveSlotsModal
	_check("TitleScreen exposes SaveSlots button showing Slot 1",
		slots_btn != null and slots_btn.visible and slots_btn.text.contains("I"))
	_check("SaveSlotsModal uses Crystal ornaments with zero textured overlays",
		CrystalModalOrnaments.has_ornaments(modal._panel))

	# Simulate stale RunDirector earnings before switching slot
	RunDirector.run_id = "stale-slot1-run"
	RunDirector.earned_will = 77
	RunDirector.earned_anchors = 2

	slots_btn.pressed.emit()
	await tree.process_frame
	_check("clicking SaveSlots opens Crystal SaveSlotsModal and hides title options",
		modal.is_open() and modal.visible and not title._options.visible)

	# Switch to Slot 2 via modal button
	var select_2 := modal.find_child("SelectSlot_2", true, false) as Button
	select_2.pressed.emit()
	await tree.process_frame
	_check("switching to Slot 2 via UI updates MetaProgression, TitleScreen, and clears stale RunDirector state",
		MetaProgression.active_slot == MetaSaveSlots.SLOT_MID
		and title._primary.text == "继续游戏"
		and slots_btn.text.contains("II")
		and RunDirector.run_count == 3
		and RunDirector.run_id.is_empty()
		and RunDirector.earned_will == 0)

	# Switch to Slot 3 via modal button
	var select_3 := modal.find_child("SelectSlot_3", true, false) as Button
	select_3.pressed.emit()
	await tree.process_frame
	var bust := title.bust_state()
	_check("switching to Slot 3 via UI enables kintsugi reconciled bust and updates button label",
		MetaProgression.active_slot == MetaSaveSlots.SLOT_FULL
		and bust.kintsugi and bust.lit_realms == 4
		and slots_btn.text.contains("III"))

	# Test reset confirmation dialog on Slot 2 (cancel then confirm)
	MetaProgression.select_slot(MetaSaveSlots.SLOT_MID)
	MetaProgression.purchase_mirror("resolve")
	modal.refresh()
	var reset_2 := modal.find_child("ResetSlot_2", true, false) as Button
	reset_2.pressed.emit()
	await tree.process_frame
	_check("resetting slot via UI opens secondary ConfirmationDialog explaining .bak",
		modal._confirm_reset.visible and modal._confirm_reset.dialog_text.contains(".bak"))
	modal._confirm_reset.get_cancel_button().pressed.emit()
	await tree.process_frame
	_check("canceling slot reset preserves Slot 2 edits",
		MetaProgression.raw_mirror_rank("resolve") == 1)

	reset_2.pressed.emit()
	await tree.process_frame
	modal._confirm_reset.get_ok_button().pressed.emit()
	await tree.process_frame
	_check("confirming slot reset restores Slot 2 preset cleanly",
		MetaProgression.raw_mirror_rank("resolve") == 0
		and MetaProgression.will_shards == MetaSaveSlots.MID_WILL_SHARDS)

	modal.close()
	await tree.process_frame
	_check("closing SaveSlotsModal restores title options",
		not modal.is_open() and title._options.visible)

	# Restore clean Slot 1
	MetaProgression.select_slot(MetaSaveSlots.SLOT_FRESH)
	GameSettings.settings_path = original_settings
	tree.current_scene = null
	boot.queue_free()
	await tree.process_frame


func _cleanup_temp() -> void:
	for s in _temp_stores:
		if is_instance_valid(s):
			s.free()
	_temp_stores.clear()
	for f in _temp_files:
		for suffix in ["", ".bak", ".tmp"]:
			var abs_p := ProjectSettings.globalize_path(f + suffix)
			if FileAccess.file_exists(abs_p):
				DirAccess.remove_absolute(abs_p)
	for d in _temp_dirs:
		var abs_d := ProjectSettings.globalize_path(d)
		var da := DirAccess.open(abs_d)
		if da != null:
			da.list_dir_begin()
			var name_entry := da.get_next()
			while not name_entry.is_empty():
				if not da.current_is_dir():
					da.remove(name_entry)
				name_entry = da.get_next()
			da.list_dir_end()
		DirAccess.remove_absolute(abs_d)
