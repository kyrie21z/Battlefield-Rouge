class_name MetaSaveSlots
extends RefCounted
## Pure catalog and payload builder for the three independent save-slot presets.
## Slot 1 preserves the canonical user://meta_progression.json path for existing saves.

const SLOT_FRESH := 1
const SLOT_MID := 2
const SLOT_FULL := 3
const DEFAULT_SLOT := SLOT_FRESH
const SLOT_IDS: Array[int] = [SLOT_FRESH, SLOT_MID, SLOT_FULL]

const SLOT_INDEX_FILENAME := "meta_active_slot.json"
const SLOT_2_FILENAME := "meta_progression_slot_2.json"
const SLOT_3_FILENAME := "meta_progression_slot_3.json"

## Mid-tier preset economy (grounded in Mirror/Weapon/Aspect prices):
## - 320 will_shards funds ~5-8 early/mid Mirror ranks (~15% of 2080 single-side total)
## - 6 reality_anchors funds 1-2 Aspects (2-3 each) or early weapon Lv2 upgrades (1 each)
const MID_WILL_SHARDS := 320
const MID_REALITY_ANCHORS := 6
const MID_KEEPSAKES: Array[String] = ["pride_emblem", "sloth_gear", "fear_monocle"]

## Full-unlock preset economy (comfortably above total upgrade cost: 3960 will / 146 anchors):
const FULL_WILL_SHARDS := 99999
const FULL_REALITY_ANCHORS := 999

const REALM_NAMES: Array[String] = ["怠惰", "恐惧", "愤怒", "悲伤"]

const SPECS := {
	SLOT_FRESH: {
		"slot": SLOT_FRESH,
		"key": "fresh",
		"roman": "I",
		"title": "从零开始",
		"short_label": "档案 I · 从零开始",
		"en_tag": "BLANK SLATE",
		"tagline": "标准初始开局，完整体验首次觉醒与逐层成长",
		"accent_hex": "6d7b92",
	},
	SLOT_MID: {
		"slot": SLOT_MID,
		"key": "mid",
		"roman": "II",
		"title": "进阶体验",
		"short_label": "档案 II · 进阶体验",
		"en_tag": "ARSENAL READY",
		"tagline": "全套主武器与锻造资金，保留强化与形态成长",
		"accent_hex": "b89356",
	},
	SLOT_FULL: {
		"slot": SLOT_FULL,
		"key": "full",
		"roman": "III",
		"title": "全解锁体验",
		"short_label": "档案 III · 全解锁体验",
		"en_tag": "SOVEREIGN ARCHIVE",
		"tagline": "满额货币、全武器形态满级与全镜面戒律开放",
		"accent_hex": "d8be82",
	},
}


static func is_valid_slot(slot_index: int) -> bool:
	return SPECS.has(slot_index)


static func spec(slot_index: int) -> Dictionary:
	if SPECS.has(slot_index):
		return (SPECS[slot_index] as Dictionary).duplicate(true)
	return (SPECS[DEFAULT_SLOT] as Dictionary).duplicate(true)


static func total_mirror_max_ranks(mirror_nodes: Dictionary) -> int:
	var total := 0
	for node_id in mirror_nodes:
		total += int((mirror_nodes[node_id] as Dictionary).get("max_rank", 0))
	return total


static func slot_path(slot_index: int, override_path: String, slot_root_dir: String = "") -> String:
	var normalized := slot_index if is_valid_slot(slot_index) else DEFAULT_SLOT
	if not slot_root_dir.is_empty():
		match normalized:
			SLOT_MID:
				return slot_root_dir.path_join(SLOT_2_FILENAME)
			SLOT_FULL:
				return slot_root_dir.path_join(SLOT_3_FILENAME)
			_:
				return slot_root_dir.path_join("meta_progression.json")
	if not override_path.is_empty():
		match normalized:
			SLOT_MID:
				return _derived_override_path(override_path, "_slot_2")
			SLOT_FULL:
				return _derived_override_path(override_path, "_slot_3")
			_:
				return override_path
	match normalized:
		SLOT_MID:
			return "user://" + SLOT_2_FILENAME
		SLOT_FULL:
			return "user://" + SLOT_3_FILENAME
		_:
			return MetaProgressionStore.SAVE_PATH


static func index_path(override_path: String, slot_root_dir: String = "") -> String:
	if not slot_root_dir.is_empty():
		return slot_root_dir.path_join(SLOT_INDEX_FILENAME)
	if not override_path.is_empty():
		return _derived_override_path(override_path, "_active_slot")
	return "user://" + SLOT_INDEX_FILENAME


static func _derived_override_path(base_path: String, suffix: String) -> String:
	if base_path.ends_with(".json"):
		return base_path.substr(0, base_path.length() - 5) + suffix + ".json"
	return base_path + suffix + ".json"


static func default_keepsake_stats() -> Dictionary:
	return {
		"realm_encounters": {"0": 0, "1": 0, "2": 0, "3": 0},
		"rift_entries": 0,
		"flawless_clears": 0,
		"deaths": 0,
		"climax_reached": false,
		"dedup_run_id": "",
		"dedup_clear_rooms": [],
		"dedup_encounter_floors": [],
	}


static func build_preset_payload(
	slot_index: int,
	version: int,
	mirror_row_ids: Array[String],
	mirror_nodes: Dictionary
) -> Dictionary:
	var normalized := slot_index if is_valid_slot(slot_index) else DEFAULT_SLOT
	var mirror_sides := {}
	for row_id in mirror_row_ids:
		mirror_sides[row_id] = "A"
	var mirror_ranks := {}
	for node_id in mirror_nodes:
		mirror_ranks[node_id] = 0

	var unlocked_weapons: Array[String] = [WeaponCatalog.DEFAULT_WEAPON_ID]
	var weapon_levels := {WeaponCatalog.DEFAULT_WEAPON_ID: WeaponCatalog.MIN_LEVEL}
	var unlocked_aspects: Array[String] = WeaponAspectCatalog.default_unlocked_ids()
	var equipped_aspects: Dictionary = WeaponAspectCatalog.default_equipped_map()
	var aspect_ranks := {}
	for aid in unlocked_aspects:
		aspect_ranks[aid] = WeaponAspectCatalog.MIN_RANK

	var unlocked_keepsakes: Array[String] = [KeepsakeCatalog.DEFAULT_KEEPSAKE_ID]
	var keepsake_clears := {}
	for ks_id in KeepsakeCatalog.IDS:
		keepsake_clears[ks_id] = 0
	var keepsake_stats := default_keepsake_stats()

	var will_shards := 0
	var reality_anchors := 0
	var history := {"run_count": 0, "last_depth": 0, "death_cause": ""}
	var discovered_boons: Array[String] = []
	var visited_realms: Array[int] = []
	var defeated_realms: Array[int] = []
	var introduced_realms: Array[int] = []
	var reconciled := false
	var opening_completed := false

	if normalized == SLOT_MID:
		will_shards = MID_WILL_SHARDS
		reality_anchors = MID_REALITY_ANCHORS
		unlocked_weapons = []
		weapon_levels = {}
		for wid in WeaponCatalog.IDS:
			unlocked_weapons.append(wid)
			weapon_levels[wid] = WeaponCatalog.MIN_LEVEL
		unlocked_keepsakes = []
		for ks_id in MID_KEEPSAKES:
			if KeepsakeCatalog.is_valid(ks_id) and not unlocked_keepsakes.has(ks_id):
				unlocked_keepsakes.append(ks_id)
		if not unlocked_keepsakes.has(KeepsakeCatalog.DEFAULT_KEEPSAKE_ID):
			unlocked_keepsakes.insert(0, KeepsakeCatalog.DEFAULT_KEEPSAKE_ID)
		visited_realms = [0, 1]
		defeated_realms = [0]
		history = {"run_count": 3, "last_depth": 2, "death_cause": ""}
		opening_completed = true
	elif normalized == SLOT_FULL:
		will_shards = FULL_WILL_SHARDS
		reality_anchors = FULL_REALITY_ANCHORS
		for node_id in mirror_nodes:
			mirror_ranks[node_id] = int((mirror_nodes[node_id] as Dictionary).get("max_rank", 0))
		unlocked_weapons = []
		weapon_levels = {}
		for wid in WeaponCatalog.IDS:
			unlocked_weapons.append(wid)
			weapon_levels[wid] = WeaponCatalog.MAX_LEVEL
		unlocked_aspects = WeaponAspectCatalog.all_ids()
		aspect_ranks = {}
		for aid in unlocked_aspects:
			aspect_ranks[aid] = WeaponAspectCatalog.MIN_RANK if WeaponAspectCatalog.is_original(aid) else WeaponAspectCatalog.MAX_RANK
		unlocked_keepsakes = []
		for ks_id in KeepsakeCatalog.IDS:
			unlocked_keepsakes.append(ks_id)
			keepsake_clears[ks_id] = KeepsakeCatalog.STAR_3_CLEARS
		keepsake_stats["realm_encounters"] = {"0": 4, "1": 4, "2": 4, "3": 4}
		keepsake_stats["rift_entries"] = 2
		keepsake_stats["flawless_clears"] = 3
		keepsake_stats["deaths"] = 1
		keepsake_stats["climax_reached"] = true
		var seen_boons := {}
		for card in BoonCatalog.all():
			if card != null and not card.id.is_empty() and not seen_boons.has(card.id):
				seen_boons[card.id] = true
				discovered_boons.append(card.id)
		visited_realms = [0, 1, 2, 3]
		defeated_realms = [0, 1, 2, 3]
		reconciled = true
		history = {"run_count": 12, "last_depth": 5, "death_cause": ""}
		opening_completed = true

	return {
		"version": version,
		"will_shards": will_shards,
		"reality_anchors": reality_anchors,
		"mirror_sides": mirror_sides,
		"mirror_ranks": mirror_ranks,
		"pride_mirror_b_seen": [],
		"unlocked_weapons": unlocked_weapons,
		"equipped_weapon": WeaponCatalog.DEFAULT_WEAPON_ID,
		"weapon_levels": weapon_levels,
		"unlocked_aspects": unlocked_aspects,
		"equipped_aspects": equipped_aspects,
		"aspect_ranks": aspect_ranks,
		"unlocked_keepsakes": unlocked_keepsakes,
		"equipped_keepsake": KeepsakeCatalog.DEFAULT_KEEPSAKE_ID,
		"keepsake_clears": keepsake_clears,
		"keepsake_stats": keepsake_stats,
		"selected_heat_ranks": EdictCatalog.default_ranks(),
		"heat_bounties": {},
		"settled_runs": [],
		"history": history,
		"discovered_boons": discovered_boons,
		"archive": {
			"visited_realms": visited_realms,
			"defeated_realms": defeated_realms,
			"introduced_realms": introduced_realms,
			"reconciled": reconciled,
		},
		"opening_completed": opening_completed,
		"active_run": {},
	}


static func summarize_payload(
	slot_index: int,
	payload: Dictionary,
	mirror_nodes: Dictionary,
	exists_on_disk: bool,
	is_active: bool,
	is_corrupt := false
) -> Dictionary:
	var meta := spec(slot_index)
	var mirror_max := total_mirror_max_ranks(mirror_nodes)
	if is_corrupt or payload.is_empty():
		return {
			"slot": int(meta["slot"]),
			"key": str(meta["key"]),
			"roman": str(meta["roman"]),
			"title": str(meta["title"]),
			"short_label": str(meta["short_label"]),
			"en_tag": str(meta["en_tag"]),
			"tagline": str(meta["tagline"]),
			"accent_hex": str(meta["accent_hex"]),
			"is_active": is_active,
			"exists_on_disk": exists_on_disk,
			"is_corrupt": is_corrupt,
			"will_shards": 0,
			"reality_anchors": 0,
			"unlocked_weapons_count": 0,
			"total_weapons_count": WeaponCatalog.IDS.size(),
			"maxed_weapons_count": 0,
			"unlocked_aspects_count": 0,
			"total_aspects_count": WeaponAspectCatalog.all_ids().size(),
			"unlocked_keepsakes_count": 0,
			"total_keepsakes_count": KeepsakeCatalog.IDS.size(),
			"mirror_ranks_sum": 0,
			"mirror_ranks_max": mirror_max,
			"defeated_realms_count": 0,
			"reconciled": false,
			"opening_completed": false,
			"run_count": 0,
			"has_active_run": false,
			"active_run_summary": "",
		}

	var mirror_sum := 0
	var raw_ranks: Variant = payload.get("mirror_ranks", {})
	if raw_ranks is Dictionary:
		for node_id in mirror_nodes:
			var max_r := int((mirror_nodes[node_id] as Dictionary).get("max_rank", 0))
			mirror_sum += clampi(int((raw_ranks as Dictionary).get(node_id, 0)), 0, max_r)

	var raw_weapons: Variant = payload.get("unlocked_weapons", [WeaponCatalog.DEFAULT_WEAPON_ID])
	var unlocked_weapons_count := (raw_weapons as Array).size() if raw_weapons is Array else 1
	var maxed_weapons_count := 0
	var raw_wlevels: Variant = payload.get("weapon_levels", {})
	if raw_wlevels is Dictionary:
		for wid in raw_wlevels:
			if int((raw_wlevels as Dictionary)[wid]) >= WeaponCatalog.MAX_LEVEL:
				maxed_weapons_count += 1

	var raw_aspects: Variant = payload.get("unlocked_aspects", WeaponAspectCatalog.default_unlocked_ids())
	var unlocked_aspects_count := (raw_aspects as Array).size() if raw_aspects is Array else WeaponAspectCatalog.default_unlocked_ids().size()
	var raw_keepsakes: Variant = payload.get("unlocked_keepsakes", [KeepsakeCatalog.DEFAULT_KEEPSAKE_ID])
	var unlocked_keepsakes_count := (raw_keepsakes as Array).size() if raw_keepsakes is Array else 1

	var archive: Variant = payload.get("archive", {})
	var defeated_count := 0
	var reconciled := false
	if archive is Dictionary:
		var defeated: Variant = (archive as Dictionary).get("defeated_realms", [])
		defeated_count = (defeated as Array).size() if defeated is Array else 0
		reconciled = bool((archive as Dictionary).get("reconciled", false))

	var history: Variant = payload.get("history", {})
	var run_count := int((history as Dictionary).get("run_count", 0)) if history is Dictionary else 0
	var opening_done := bool(payload.get("opening_completed", false))
	var checkpoint: Variant = payload.get("active_run", {})
	var has_run := checkpoint is Dictionary and not (checkpoint as Dictionary).is_empty()
	var run_summary := _checkpoint_summary(checkpoint as Dictionary) if has_run else ""

	return {
		"slot": int(meta["slot"]),
		"key": str(meta["key"]),
		"roman": str(meta["roman"]),
		"title": str(meta["title"]),
		"short_label": str(meta["short_label"]),
		"en_tag": str(meta["en_tag"]),
		"tagline": str(meta["tagline"]),
		"accent_hex": str(meta["accent_hex"]),
		"is_active": is_active,
		"exists_on_disk": exists_on_disk,
		"is_corrupt": false,
		"will_shards": int(payload.get("will_shards", 0)),
		"reality_anchors": int(payload.get("reality_anchors", 0)),
		"unlocked_weapons_count": unlocked_weapons_count,
		"total_weapons_count": WeaponCatalog.IDS.size(),
		"maxed_weapons_count": maxed_weapons_count,
		"unlocked_aspects_count": unlocked_aspects_count,
		"total_aspects_count": WeaponAspectCatalog.all_ids().size(),
		"unlocked_keepsakes_count": unlocked_keepsakes_count,
		"total_keepsakes_count": KeepsakeCatalog.IDS.size(),
		"mirror_ranks_sum": mirror_sum,
		"mirror_ranks_max": mirror_max,
		"defeated_realms_count": defeated_count,
		"reconciled": reconciled,
		"opening_completed": opening_done,
		"run_count": run_count,
		"has_active_run": has_run,
		"active_run_summary": run_summary,
	}


static func _checkpoint_summary(checkpoint: Dictionary) -> String:
	var floor_index := int(checkpoint.get("floor_index", 0))
	if floor_index == 4:
		return "终局返程回廊"
	var order: Array = checkpoint.get("order", [])
	var realm_idx := int(order[floor_index]) if floor_index >= 0 and floor_index < order.size() else -1
	var realm_name := REALM_NAMES[realm_idx] if realm_idx >= 0 and realm_idx < REALM_NAMES.size() else "未知"
	var room_value := int(checkpoint.get("room_index", 0))
	var deprivations: Array = checkpoint.get("deprivations", [])
	var has_rest := not deprivations.any(func(value: Variant) -> bool: return int(value) == 0)
	var total := 6 if has_rest else 5
	var room_type := str(checkpoint.get("room_type", "combat"))
	var kind := "房"
	if room_type == "shop":
		kind = "补给站"
	elif bool(checkpoint.get("is_miniboss", false)) or room_type == "miniboss":
		kind = "精英"
	if has_rest:
		var number := clampi(room_value + 1, 1, 6)
		if room_value == 4:
			kind = "休息室"
		elif room_value == 5:
			kind = "首领"
		return "第 %d 层 · %s %s %d/%d" % [floor_index + 1, realm_name, kind, number, total]
	var number := 5 if room_value >= 5 else clampi(room_value + 1, 1, 4)
	if room_value >= 5:
		kind = "首领"
	return "第 %d 层 · %s %s %d/%d" % [floor_index + 1, realm_name, kind, number, total]
