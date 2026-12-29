class_name ShowcaseConfig
extends RefCounted
## Pure typed domain model for the in-game ShowcaseConsole loadout, boons,
## enemy/player tuning, stage catalog, built-in showcase presets, and JSON I/O.
## Keeps all validation at serialization boundaries so runtime/UI code trusts typed values.

const SCHEMA_VERSION := 1

const WEAPON_ALIASES := {
	"pistol": "obsidian_pistol",
}

const MELEE_OPTIONS: Array[Dictionary] = [
	{
		"id": "mind_blade",
		"name": "意志短刃",
		"summary": "黑曜晶体短刃近战连斩，可衔接刃系赐福与弹幕偏转",
	},
]

const STAGE_ENTRIES: Array[Dictionary] = [
	{
		"id": "wrath_1_featured",
		"path": "res://maps/realms/wrath_1.tscn",
		"title": "★ 愤怒短关 (wrath_1.tscn)",
		"subtitle": "路演主力 · 紧凑快节奏短关，适合展示加特林熔流清场",
		"group": "featured",
		"sin": 2,
		"is_boss": false,
		"is_pride_boss": false,
	},
	{
		"id": "fear_boss_featured",
		"path": "res://maps/realms/fear_boss.tscn",
		"title": "★ 恐惧 Boss 关 (fear_boss.tscn)",
		"subtitle": "路演主力 · 恐惧之瞳圣殿首领战，适合展示喷子裂核爆发",
		"group": "featured",
		"sin": 1,
		"is_boss": true,
		"is_pride_boss": false,
	},
	{
		"id": "stasis_hub",
		"path": "res://levels/stasis_hub/stasis_hub.tscn",
		"title": "静滞大厅 (StasisHub)",
		"subtitle": "中央圣殿大厅 · 武器库、皇冠锻造台与信物柜",
		"group": "hub",
		"sin": 4,
		"is_boss": false,
		"is_pride_boss": false,
	},
	{
		"id": "tutorial_arena",
		"path": "res://levels/tutorial/tutorial_arena.tscn",
		"title": "5 步教学演练场 (TutorialArena)",
		"subtitle": "无痛新手引导靶场 · 移动、射击、近战、脉冲与选卡演练",
		"group": "hub",
		"sin": 4,
		"is_boss": false,
		"is_pride_boss": false,
	},
	{
		"id": "sloth_1",
		"path": "res://maps/realms/sloth_1.tscn",
		"title": "怠惰境 · 房间 1 (sloth_1)",
		"subtitle": "暗古铜钟塔回廊",
		"group": "realms",
		"sin": 0,
		"is_boss": false,
		"is_pride_boss": false,
	},
	{
		"id": "sloth_2",
		"path": "res://maps/realms/sloth_2.tscn",
		"title": "怠惰境 · 房间 2 (sloth_2)",
		"subtitle": "暗古铜重力配重庭院",
		"group": "realms",
		"sin": 0,
		"is_boss": false,
		"is_pride_boss": false,
	},
	{
		"id": "fear_1",
		"path": "res://maps/realms/fear_1.tscn",
		"title": "恐惧境 · 房间 1 (fear_1)",
		"subtitle": "幽灰紫高耸镜廊",
		"group": "realms",
		"sin": 1,
		"is_boss": false,
		"is_pride_boss": false,
	},
	{
		"id": "fear_2",
		"path": "res://maps/realms/fear_2.tscn",
		"title": "恐惧境 · 房间 2 (fear_2)",
		"subtitle": "幽灰紫狙击侧翼庭院",
		"group": "realms",
		"sin": 1,
		"is_boss": false,
		"is_pride_boss": false,
	},
	{
		"id": "wrath_1",
		"path": "res://maps/realms/wrath_1.tscn",
		"title": "愤怒境 · 房间 1 (wrath_1)",
		"subtitle": "沉铁红熔窑短关",
		"group": "realms",
		"sin": 2,
		"is_boss": false,
		"is_pride_boss": false,
	},
	{
		"id": "wrath_2",
		"path": "res://maps/realms/wrath_2.tscn",
		"title": "愤怒境 · 房间 2 (wrath_2)",
		"subtitle": "沉铁红熔炉阶梯战区",
		"group": "realms",
		"sin": 2,
		"is_boss": false,
		"is_pride_boss": false,
	},
	{
		"id": "sorrow_1",
		"path": "res://maps/realms/sorrow_1.tscn",
		"title": "悲伤境 · 房间 1 (sorrow_1)",
		"subtitle": "冷钢蓝雨蚀暗金挽歌廊",
		"group": "realms",
		"sin": 3,
		"is_boss": false,
		"is_pride_boss": false,
	},
	{
		"id": "sorrow_2",
		"path": "res://maps/realms/sorrow_2.tscn",
		"title": "悲伤境 · 房间 2 (sorrow_2)",
		"subtitle": "冷钢蓝深水潮汐回廊",
		"group": "realms",
		"sin": 3,
		"is_boss": false,
		"is_pride_boss": false,
	},
	{
		"id": "sloth_boss",
		"path": "res://maps/realms/sloth_boss.tscn",
		"title": "怠惰 Boss · 怠惰巨像 (sloth_boss)",
		"subtitle": "重力井 / 护盾晶塔首领战",
		"group": "bosses",
		"sin": 0,
		"is_boss": true,
		"is_pride_boss": false,
	},
	{
		"id": "fear_boss",
		"path": "res://maps/realms/fear_boss.tscn",
		"title": "恐惧 Boss · 恐惧之瞳 (fear_boss)",
		"subtitle": "红线狙击 / 侧翼闪现 / 镜像鬼火",
		"group": "bosses",
		"sin": 1,
		"is_boss": true,
		"is_pride_boss": false,
	},
	{
		"id": "wrath_boss",
		"path": "res://maps/realms/wrath_boss.tscn",
		"title": "愤怒 Boss · 愤怒尖塔 (wrath_boss)",
		"subtitle": "折返连冲 / 熔岩重砸首领战",
		"group": "bosses",
		"sin": 2,
		"is_boss": true,
		"is_pride_boss": false,
	},
	{
		"id": "sorrow_boss",
		"path": "res://maps/realms/sorrow_boss.tscn",
		"title": "悲伤 Boss · 悲伤巨碑 (sorrow_boss)",
		"subtitle": "破水锁定 / 追踪水柱 / 海啸浪墙",
		"group": "bosses",
		"sin": 3,
		"is_boss": true,
		"is_pride_boss": false,
	},
	{
		"id": "pride_boss",
		"path": "res://levels/climax/threshold_corridor.tscn",
		"title": "终局傲慢 Boss · 完美替身 (Pride Boss)",
		"subtitle": "直入白色终局竞技场 · 三阶段全距突进与残影夹击",
		"group": "bosses",
		"sin": 4,
		"is_boss": true,
		"is_pride_boss": true,
	},
]

var active: bool = false
var stage_path: String = "res://maps/realms/wrath_1.tscn"

# Loadout
var weapon_id: String = "obsidian_pistol"
var weapon_level: int = 1
var aspect_id: String = "pistol_original"
var aspect_rank: int = 1
var hammers: Array[String] = []
var unrestricted_hammers: bool = false
var melee_id: String = "mind_blade"
var keepsake_id: String = KeepsakeCatalog.DEFAULT_KEEPSAKE_ID
var keepsake_rank: int = 3

# Boons: each entry = {"id": String, "level": int (1..5), "rarity": int (0..4)}
var boons: Array[Dictionary] = []

# Enemies & battlefield tuning
var enemy_hp_mult: float = 1.0
var enemy_damage_mult: float = 1.0
var enemy_speed_mult: float = 1.0
var enemies_frozen: bool = false

# Player & showcase assists
var god_mode: bool = false
var lock_one_hp: bool = false
var infinite_ammo_zero_heat: bool = false
var zero_cooldowns: bool = false
var hide_hud: bool = false
var player_damage_mult: float = 1.0
var time_scale: float = 1.0


static func normalize_weapon_id(raw: String) -> String:
	var lowered := raw.strip_edges().to_lower()
	if WEAPON_ALIASES.has(lowered):
		return str(WEAPON_ALIASES[lowered])
	if WeaponCatalog.is_valid(lowered):
		return lowered
	return WeaponCatalog.DEFAULT_WEAPON_ID


static func stage_entry_for_path(path: String) -> Dictionary:
	for entry in STAGE_ENTRIES:
		if str(entry.get("path", "")) == path:
			return entry
	return {}


static func is_known_stage_path(path: String) -> bool:
	if path.is_empty():
		return false
	for entry in STAGE_ENTRIES:
		if str(entry.get("path", "")) == path:
			return true
	return false


static func _as_int(val: Variant, fallback: int) -> int:
	if val is int:
		return int(val)
	if val is float and is_finite(float(val)):
		return int(roundf(float(val)))
	return fallback


static func _as_float(val: Variant, fallback: float) -> float:
	if (val is int or val is float) and is_finite(float(val)):
		return float(val)
	return fallback


static func _as_bool(val: Variant, fallback: bool) -> bool:
	return bool(val) if val is bool else fallback


static func _as_str(val: Variant, fallback: String) -> String:
	return str(val) if val is String else fallback


static func boon_by_id(boon_id: String) -> BoonData:
	for card in BoonCatalog.all():
		if card.id == boon_id:
			return card
	return null


static func clamped_rarity_for_card(card: BoonData, desired: int) -> int:
	if card == null:
		return clampi(desired, BoonData.Rarity.COMMON, BoonData.Rarity.LEGENDARY)
	if card.rarity == BoonData.Rarity.DUAL:
		return BoonData.Rarity.DUAL
	if card.sin == BoonData.Sin.PRIDE:
		return clampi(desired, BoonData.Rarity.COMMON, BoonData.Rarity.EPIC)
	return clampi(desired, BoonData.Rarity.COMMON, BoonData.Rarity.LEGENDARY)


static func rarity_label(rarity: int) -> String:
	match rarity:
		BoonData.Rarity.COMMON:
			return "普通"
		BoonData.Rarity.RARE:
			return "稀有"
		BoonData.Rarity.EPIC:
			return "史诗"
		BoonData.Rarity.LEGENDARY:
			return "传说"
		BoonData.Rarity.DUAL:
			return "双重"
		_:
			return "普通"


static func slot_label(card: BoonData) -> String:
	if card == null:
		return "特性"
	if card.rarity == BoonData.Rarity.DUAL:
		return "双重"
	if card.sin == BoonData.Sin.PRIDE:
		return "联律"
	match card.slot:
		BoonData.Slot.GUN:
			return "枪"
		BoonData.Slot.BLADE:
			return "刃"
		BoonData.Slot.DASH:
			return "冲"
		BoonData.Slot.PULSE:
			return "脉"
		_:
			return "特性"


static func faction_key(card: BoonData) -> String:
	if card == null:
		return "sloth"
	if card.rarity == BoonData.Rarity.DUAL:
		return "dual"
	match card.sin:
		BoonData.Sin.SLOTH:
			return "sloth"
		BoonData.Sin.FEAR:
			return "fear"
		BoonData.Sin.WRATH:
			return "wrath"
		BoonData.Sin.SORROW:
			return "sorrow"
		BoonData.Sin.PRIDE:
			return "pride"
		_:
			return "sloth"


const ROADSHOW_STAGE1_PRESET_KEY := "roadshow_wrath_shotgun"
const ROADSHOW_STAGE2_PRESET_KEY := "roadshow_fear_boss_pistol"
const ROADSHOW_STAGE1_PORTAL_LABEL := "穿门进入关 2 · 恐惧首领（残响手枪）"

const ROADSHOW_STAGE_DEFS: Array[Dictionary] = [
	{
		"stage": 1,
		"key": ROADSHOW_STAGE1_PRESET_KEY,
		"title": "关 1 · 愤怒喷子",
		"subtitle": "愤怒境 1 · 霰弹枪（8 赐福 · HP×1.4）",
		"stage_path": "res://maps/realms/wrath_1.tscn",
	},
	{
		"stage": 2,
		"key": ROADSHOW_STAGE2_PRESET_KEY,
		"title": "关 2 · 恐惧Boss手枪",
		"subtitle": "恐惧首领「审判之瞳」 · 裂瞳手枪（9 赐福 · HP×1.0）",
		"stage_path": "res://maps/realms/fear_boss.tscn",
	},
]


static func preset_roadshow_wrath_shotgun() -> ShowcaseConfig:
	var cfg := ShowcaseConfig.new()
	cfg.active = true
	cfg.stage_path = "res://maps/realms/wrath_1.tscn"
	cfg.weapon_id = "shotgun"
	cfg.weapon_level = 1
	cfg.aspect_id = "shotgun_original"
	cfg.aspect_rank = 1
	cfg.melee_id = "mind_blade"
	cfg.hammers = ["shotgun_wide_fan"]
	cfg.unrestricted_hammers = false
	cfg.keepsake_id = "pride_emblem"
	cfg.keepsake_rank = 3
	cfg.boons = [
		{"id": "sorrow_gun_needles", "level": 1, "rarity": 0},
		{"id": "wrath_blade_sweep", "level": 1, "rarity": 0},
		{"id": "sloth_dash_ripple", "level": 1, "rarity": 0},
		{"id": "wrath_pulse_shrapnel", "level": 1, "rarity": 1},
		{"id": "sorrow_flood", "level": 1, "rarity": 2},
		{"id": "sorrow_echo", "level": 1, "rarity": 0},
		{"id": "sorrow_buffer", "level": 1, "rarity": 0},
		{"id": "wrath_desperation", "level": 1, "rarity": 1},
	]
	cfg.enemy_hp_mult = 1.4
	cfg.enemy_damage_mult = 1.0
	cfg.enemy_speed_mult = 1.0
	cfg.enemies_frozen = false
	cfg.player_damage_mult = 1.0
	cfg.time_scale = 1.0
	cfg.god_mode = false
	cfg.infinite_ammo_zero_heat = false
	cfg.zero_cooldowns = false
	cfg.lock_one_hp = false
	cfg.hide_hud = false
	cfg.sanitize()
	return cfg


static func preset_roadshow_fear_boss_pistol() -> ShowcaseConfig:
	var cfg := ShowcaseConfig.new()
	cfg.active = true
	cfg.stage_path = "res://maps/realms/fear_boss.tscn"
	cfg.weapon_id = "obsidian_pistol"
	cfg.weapon_level = 1
	cfg.aspect_id = "pistol_split_eye"
	cfg.aspect_rank = 1
	cfg.melee_id = "mind_blade"
	cfg.hammers = ["pistol_exec_refund"]
	cfg.unrestricted_hammers = false
	cfg.keepsake_id = "pride_emblem"
	cfg.keepsake_rank = 3
	cfg.boons = [
		{"id": "sloth_dash_ripple", "level": 1, "rarity": 0},
		{"id": "wrath_pulse_shrapnel", "level": 1, "rarity": 1},
		{"id": "sorrow_flood", "level": 1, "rarity": 2},
		{"id": "sorrow_echo", "level": 1, "rarity": 0},
		{"id": "wrath_desperation", "level": 1, "rarity": 1},
		{"id": "sorrow_buffer", "level": 1, "rarity": 0},
		{"id": "sorrow_blade_tide", "level": 1, "rarity": 0},
		{"id": "fear_gaze_pierce", "level": 1, "rarity": 0},
		{"id": "pride_gun_blade", "level": 1, "rarity": 0},
	]
	cfg.enemy_hp_mult = 1.0
	cfg.enemy_damage_mult = 1.0
	cfg.enemy_speed_mult = 1.0
	cfg.enemies_frozen = false
	cfg.player_damage_mult = 1.0
	cfg.time_scale = 1.0
	cfg.god_mode = false
	cfg.infinite_ammo_zero_heat = false
	cfg.zero_cooldowns = false
	cfg.lock_one_hp = false
	cfg.hide_hud = false
	cfg.sanitize()
	return cfg


static func roadshow_preset_for_stage(stage_number: int) -> ShowcaseConfig:
	return preset_roadshow_fear_boss_pistol() if stage_number == 2 else preset_roadshow_wrath_shotgun()


static func preset_wrath_gatling() -> ShowcaseConfig:
	var cfg := ShowcaseConfig.new()
	cfg.active = true
	cfg.stage_path = "res://maps/realms/wrath_1.tscn"
	cfg.weapon_id = "gatling"
	cfg.weapon_level = 5
	cfg.aspect_id = "gatling_surge"
	cfg.aspect_rank = 3
	cfg.hammers = ["gatling_maglev_spin", "gatling_critical_melt"]
	cfg.unrestricted_hammers = false
	cfg.melee_id = "mind_blade"
	cfg.keepsake_id = "wrath_newsprint"
	cfg.keepsake_rank = 3
	cfg.boons = [
		{"id": "wrath_gun_cannon", "level": 5, "rarity": BoonData.Rarity.LEGENDARY},
		{"id": "sorrow_blade_tide", "level": 5, "rarity": BoonData.Rarity.LEGENDARY},
		{"id": "wrath_dash_ram", "level": 5, "rarity": BoonData.Rarity.LEGENDARY},
		{"id": "wrath_pulse_shrapnel", "level": 5, "rarity": BoonData.Rarity.LEGENDARY},
		{"id": "dual_spiteful_deluge", "level": 5, "rarity": BoonData.Rarity.DUAL},
		{"id": "pride_gun_pulse", "level": 5, "rarity": BoonData.Rarity.EPIC},
		{"id": "pride_gun_dash", "level": 5, "rarity": BoonData.Rarity.EPIC},
	]
	cfg.sanitize()
	return cfg


static func preset_fear_shotgun() -> ShowcaseConfig:
	var cfg := ShowcaseConfig.new()
	cfg.active = true
	cfg.stage_path = "res://maps/realms/fear_boss.tscn"
	cfg.weapon_id = "shotgun"
	cfg.weapon_level = 5
	cfg.aspect_id = "shotgun_judgment"
	cfg.aspect_rank = 3
	cfg.hammers = ["shotgun_double_barrel", "shotgun_delayed_detonate"]
	cfg.unrestricted_hammers = false
	cfg.melee_id = "mind_blade"
	cfg.keepsake_id = "fear_monocle"
	cfg.keepsake_rank = 3
	cfg.boons = [
		{"id": "fear_gaze_pierce", "level": 5, "rarity": BoonData.Rarity.LEGENDARY},
		{"id": "sorrow_blade_tide", "level": 5, "rarity": BoonData.Rarity.LEGENDARY},
		{"id": "sloth_dash_ripple", "level": 5, "rarity": BoonData.Rarity.LEGENDARY},
		{"id": "fear_pulse_shuttle", "level": 5, "rarity": BoonData.Rarity.LEGENDARY},
		{"id": "dual_frozen_paranoia", "level": 5, "rarity": BoonData.Rarity.DUAL},
		{"id": "pride_gun_pulse", "level": 5, "rarity": BoonData.Rarity.EPIC},
		{"id": "pride_gun_blade", "level": 5, "rarity": BoonData.Rarity.EPIC},
	]
	cfg.sanitize()
	return cfg


func sanitize() -> void:
	if not is_known_stage_path(stage_path):
		stage_path = "res://maps/realms/wrath_1.tscn"
	weapon_id = normalize_weapon_id(weapon_id)
	weapon_level = clampi(weapon_level, WeaponCatalog.MIN_LEVEL, WeaponCatalog.MAX_LEVEL)
	if not WeaponAspectCatalog.belongs_to_weapon(weapon_id, aspect_id):
		aspect_id = WeaponAspectCatalog.default_aspect_for_weapon(weapon_id)
	aspect_rank = 1 if WeaponAspectCatalog.is_original(aspect_id) \
		else clampi(aspect_rank, WeaponAspectCatalog.MIN_RANK, WeaponAspectCatalog.MAX_RANK)

	var clean_hammers: Array[String] = []
	if unrestricted_hammers:
		for hid in hammers:
			if WeaponHammerCatalog.is_valid(hid) \
					and WeaponHammerCatalog.weapon_of(hid) == weapon_id \
					and not clean_hammers.has(hid):
				clean_hammers.append(hid)
	else:
		clean_hammers = WeaponHammerCatalog.sanitize_for_weapon(weapon_id, hammers)
	hammers = clean_hammers

	if melee_id != "mind_blade":
		melee_id = "mind_blade"
	if not KeepsakeCatalog.is_valid(keepsake_id):
		keepsake_id = KeepsakeCatalog.DEFAULT_KEEPSAKE_ID
	keepsake_rank = clampi(keepsake_rank, KeepsakeCatalog.MIN_RANK, KeepsakeCatalog.MAX_RANK)

	var clean_boons: Array[Dictionary] = []
	var seen_ids := {}
	var core_slot_owner := {}
	for raw in boons:
		if not (raw is Dictionary):
			continue
		var entry := raw as Dictionary
		var bid := _as_str(entry.get("id", ""), "").strip_edges()
		if bid.is_empty() or seen_ids.has(bid):
			continue
		var card := boon_by_id(bid)
		if card == null:
			continue
		var lv := clampi(_as_int(entry.get("level", 1), 1), 1, 5)
		var rarity := clamped_rarity_for_card(card, _as_int(entry.get("rarity", int(card.rarity)), int(card.rarity)))
		if card.core and BoonData.CORE_SLOTS.has(card.slot):
			if core_slot_owner.has(card.slot):
				var prev_idx: int = int(core_slot_owner[card.slot])
				clean_boons[prev_idx] = {"id": bid, "level": lv, "rarity": rarity}
				seen_ids[bid] = true
				continue
			core_slot_owner[card.slot] = clean_boons.size()
		seen_ids[bid] = true
		clean_boons.append({"id": bid, "level": lv, "rarity": rarity})
	boons = clean_boons

	enemy_hp_mult = clampf(enemy_hp_mult, 0.1, 5.0)
	enemy_damage_mult = clampf(enemy_damage_mult, 0.0, 3.0)
	enemy_speed_mult = clampf(enemy_speed_mult, 0.25, 2.0)
	player_damage_mult = clampf(player_damage_mult, 0.25, 10.0)
	time_scale = clampf(time_scale, 0.2, 1.5)


func has_boon(boon_id: String) -> bool:
	for entry in boons:
		if str(entry.get("id", "")) == boon_id:
			return true
	return false


func get_boon_entry(boon_id: String) -> Dictionary:
	for entry in boons:
		if str(entry.get("id", "")) == boon_id:
			return entry
	return {}


func set_boon(boon_id: String, level: int = 1, rarity: int = -1) -> bool:
	var card := boon_by_id(boon_id)
	if card == null:
		return false
	var target_lv := clampi(level, 1, 5)
	var target_rarity := clamped_rarity_for_card(
		card, int(card.rarity) if rarity < 0 else rarity
	)
	for i in boons.size():
		if str(boons[i].get("id", "")) == boon_id:
			boons[i] = {"id": boon_id, "level": target_lv, "rarity": target_rarity}
			return true
	# Core slot replacement keeps one core boon per GUN/BLADE/DASH/PULSE slot.
	if card.core and BoonData.CORE_SLOTS.has(card.slot):
		for i in range(boons.size() - 1, -1, -1):
			var existing := boon_by_id(str(boons[i].get("id", "")))
			if existing != null and existing.core and existing.slot == card.slot:
				boons.remove_at(i)
	boons.append({"id": boon_id, "level": target_lv, "rarity": target_rarity})
	return true


func remove_boon(boon_id: String) -> bool:
	for i in range(boons.size() - 1, -1, -1):
		if str(boons[i].get("id", "")) == boon_id:
			boons.remove_at(i)
			return true
	return false


func max_out_equipped_boons() -> void:
	for i in boons.size():
		var bid := str(boons[i].get("id", ""))
		var card := boon_by_id(bid)
		if card == null:
			continue
		boons[i] = {
			"id": bid,
			"level": 5,
			"rarity": clamped_rarity_for_card(card, BoonData.Rarity.LEGENDARY),
		}


func clear_boons() -> void:
	boons.clear()


func duplicate_config() -> ShowcaseConfig:
	var copy := ShowcaseConfig.from_dict(to_dict())
	copy.active = active
	return copy


func to_dict() -> Dictionary:
	sanitize()
	var boon_rows: Array[Dictionary] = []
	for entry in boons:
		boon_rows.append({
			"id": str(entry.get("id", "")),
			"level": int(entry.get("level", 1)),
			"rarity": int(entry.get("rarity", 0)),
		})
	return {
		"schema_version": SCHEMA_VERSION,
		"stage_path": stage_path,
		"weapon_id": weapon_id,
		"weapon_level": weapon_level,
		"aspect_id": aspect_id,
		"aspect_rank": aspect_rank,
		"hammers": hammers.duplicate(),
		"unrestricted_hammers": unrestricted_hammers,
		"melee_id": melee_id,
		"keepsake_id": keepsake_id,
		"keepsake_rank": keepsake_rank,
		"boons": boon_rows,
		"enemy_hp_mult": snappedf(enemy_hp_mult, 0.01),
		"enemy_damage_mult": snappedf(enemy_damage_mult, 0.01),
		"enemy_speed_mult": snappedf(enemy_speed_mult, 0.01),
		"enemies_frozen": enemies_frozen,
		"god_mode": god_mode,
		"lock_one_hp": lock_one_hp,
		"infinite_ammo_zero_heat": infinite_ammo_zero_heat,
		"zero_cooldowns": zero_cooldowns,
		"hide_hud": hide_hud,
		"player_damage_mult": snappedf(player_damage_mult, 0.01),
		"time_scale": snappedf(time_scale, 0.01),
	}


static func from_dict(raw: Variant) -> ShowcaseConfig:
	var cfg := ShowcaseConfig.new()
	if not (raw is Dictionary):
		cfg.sanitize()
		return cfg
	var d := raw as Dictionary
	if d.has("stage_path"):
		cfg.stage_path = _as_str(d.get("stage_path"), cfg.stage_path)
	if d.has("weapon_id"):
		cfg.weapon_id = normalize_weapon_id(_as_str(d.get("weapon_id"), cfg.weapon_id))
	if d.has("weapon_level"):
		cfg.weapon_level = _as_int(d.get("weapon_level"), cfg.weapon_level)
	if d.has("aspect_id"):
		cfg.aspect_id = _as_str(d.get("aspect_id"), cfg.aspect_id)
	if d.has("aspect_rank"):
		cfg.aspect_rank = _as_int(d.get("aspect_rank"), cfg.aspect_rank)
	if d.has("unrestricted_hammers"):
		cfg.unrestricted_hammers = _as_bool(d.get("unrestricted_hammers"), false)
	var raw_hammers: Variant = d.get("hammers", [])
	if raw_hammers is Array:
		var h_list: Array[String] = []
		for item in raw_hammers:
			if item is String:
				h_list.append(str(item))
		cfg.hammers = h_list
	if d.has("melee_id"):
		cfg.melee_id = _as_str(d.get("melee_id"), cfg.melee_id)
	if d.has("keepsake_id"):
		cfg.keepsake_id = _as_str(d.get("keepsake_id"), cfg.keepsake_id)
	if d.has("keepsake_rank"):
		cfg.keepsake_rank = _as_int(d.get("keepsake_rank"), cfg.keepsake_rank)
	var raw_boons: Variant = d.get("boons", [])
	if raw_boons is Array:
		var b_list: Array[Dictionary] = []
		for item in raw_boons:
			if item is Dictionary:
				b_list.append((item as Dictionary).duplicate())
		cfg.boons = b_list
	if d.has("enemy_hp_mult"):
		cfg.enemy_hp_mult = _as_float(d.get("enemy_hp_mult"), 1.0)
	if d.has("enemy_damage_mult"):
		cfg.enemy_damage_mult = _as_float(d.get("enemy_damage_mult"), 1.0)
	if d.has("enemy_speed_mult"):
		cfg.enemy_speed_mult = _as_float(d.get("enemy_speed_mult"), 1.0)
	if d.has("enemies_frozen"):
		cfg.enemies_frozen = _as_bool(d.get("enemies_frozen"), false)
	if d.has("god_mode"):
		cfg.god_mode = _as_bool(d.get("god_mode"), false)
	if d.has("lock_one_hp"):
		cfg.lock_one_hp = _as_bool(d.get("lock_one_hp"), false)
	if d.has("infinite_ammo_zero_heat"):
		cfg.infinite_ammo_zero_heat = _as_bool(d.get("infinite_ammo_zero_heat"), false)
	if d.has("zero_cooldowns"):
		cfg.zero_cooldowns = _as_bool(d.get("zero_cooldowns"), false)
	if d.has("hide_hud"):
		cfg.hide_hud = _as_bool(d.get("hide_hud"), false)
	if d.has("player_damage_mult"):
		cfg.player_damage_mult = _as_float(d.get("player_damage_mult"), 1.0)
	if d.has("time_scale"):
		cfg.time_scale = _as_float(d.get("time_scale"), 1.0)
	cfg.sanitize()
	return cfg


func to_json() -> String:
	return JSON.stringify(to_dict(), "  ", true)


static func from_json(text: String) -> Dictionary:
	var stripped := text.strip_edges()
	if stripped.is_empty():
		return {"ok": false, "config": null, "error": "剪贴板为空，无法导入方案"}
	var parser := JSON.new()
	if parser.parse(stripped) != OK:
		return {"ok": false, "config": null, "error": "JSON 解析失败：" + parser.get_error_message()}
	if not (parser.data is Dictionary):
		return {"ok": false, "config": null, "error": "方案 JSON 必须是对象字典"}
	var raw := parser.data as Dictionary
	if raw.has("config") and raw["config"] is Dictionary:
		raw = raw["config"] as Dictionary
	if not raw.has("weapon_id") and not raw.has("boons") and not raw.has("stage_path"):
		return {"ok": false, "config": null, "error": "缺少有效方案字段（weapon_id / boons / stage_path）"}
	var cfg := from_dict(raw)
	cfg.active = true
	return {"ok": true, "config": cfg, "error": ""}
