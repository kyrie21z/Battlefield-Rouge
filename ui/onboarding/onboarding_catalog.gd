class_name OnboardingCatalog
extends RefCounted
## Single source of truth for onboarding checklist copy, plain-language door/orb
## reward subtitles, Crown one-line mentor hints, and Tab quick-reference legends.
## Pure presentation metadata: holds no gameplay state and consumes no RNG.

enum Highlight {
	NONE = 0,
	SURVIVAL = 1,
	COMBAT = 2,
	SKILL = 3,
}

const CHECKLIST_ITEMS: Array[Dictionary] = [
	{
		"id": "move_jump",
		"key_mode": "move_jump",
		"label": "移动 / 跳跃",
		"detail": "",
		"highlight": Highlight.NONE,
	},
	{
		"id": "fire_aim",
		"key_mode": "fire_aim_reload",
		"label": "射击 / 瞄准 / 换弹",
		"detail": "",
		"highlight": Highlight.NONE,
	},
	{
		"id": "dash",
		"key_mode": "dash",
		"label": "冲刺闪避",
		"detail": "有无敌帧，可穿过敌弹与技能",
		"highlight": Highlight.SURVIVAL,
	},
	{
		"id": "melee",
		"key_mode": "melee",
		"label": "近战挥刀",
		"detail": "快速斩击，可弹反敌弹",
		"highlight": Highlight.COMBAT,
	},
	{
		"id": "pulse",
		"key_mode": "pulse_skills",
		"label": "心智脉冲 / 护盾 / 共鸣",
		"detail": "C 主动震退 · G 护盾 · Q 共鸣",
		"highlight": Highlight.SKILL,
	},
	{
		"id": "interact",
		"key_mode": "interact_reconcile",
		"label": "交互选门 / 检视和解",
		"detail": "",
		"highlight": Highlight.NONE,
	},
	{
		"id": "inspect",
		"key_mode": "inspect_build",
		"label": "构筑与按键速查",
		"detail": "",
		"highlight": Highlight.NONE,
	},
]

## Plain-language 6-12 char descriptions shown BEFORE the player picks a door or orb.
const REWARD_INFO: Dictionary = {
	DoorRewardMarker.Reward.SLOTH: {
		"name": "怠惰赐福",
		"subtitle": "3选1赐福 · 减速与控场核心",
		"orb_action": "领取怠惰赐福",
		"crown_hint": "皇冠 · 怠惰系擅长拖慢敌阵节奏，上前按 [%s] 挑选心智天赋。",
	},
	DoorRewardMarker.Reward.FEAR: {
		"name": "恐惧赐福",
		"subtitle": "3选1赐福 · 残影分身与致盲",
		"orb_action": "领取恐惧赐福",
		"crown_hint": "皇冠 · 恐惧系能制造残影扰乱敌方火力，按 [%s] 择一装配。",
	},
	DoorRewardMarker.Reward.WRATH: {
		"name": "暴怒赐福",
		"subtitle": "3选1赐福 · 高额爆发与连击",
		"orb_action": "领取暴怒赐福",
		"crown_hint": "皇冠 · 暴怒系专注极限压制与爆发，按 [%s] 强化我们的输出。",
	},
	DoorRewardMarker.Reward.SORROW: {
		"name": "悲伤赐福",
		"subtitle": "3选1赐福 · 溶蚀增伤与续航",
		"orb_action": "领取悲伤赐福",
		"crown_hint": "皇冠 · 悲伤系通过叠加溶蚀持续瓦解敌人，按 [%s] 纳入构筑。",
	},
	DoorRewardMarker.Reward.RESONANCE: {
		"name": "强化果实",
		"subtitle": "升级已有赐福等级",
		"orb_action": "开启强化果实",
		"crown_hint": "皇冠 · 强化果实可以升级已有赐福等级，把顺手的核心打磨得更强。",
	},
	DoorRewardMarker.Reward.VITALITY: {
		"name": "意志扩容",
		"subtitle": "永久 +25 最大生命",
		"orb_action": "汲取意志扩容",
		"crown_hint": "皇冠 · 意志扩容会永久提升 25 点最大生命，稳固我们的容错底线。",
	},
	DoorRewardMarker.Reward.SHOP: {
		"name": "心象商店",
		"subtitle": "思绪尘购赐福与补给",
		"orb_action": "进入心象商店",
		"crown_hint": "皇冠 · 心象商店可用思绪尘直接换取赐福、重铸锤或生命补给。",
	},
	DoorRewardMarker.Reward.MIND_DUST: {
		"name": "思绪尘",
		"subtitle": "局内货币 +100 · 商店消费",
		"orb_action": "收取思绪尘 (+100)",
		"crown_hint": "皇冠 · 收取思绪尘，稍后在心象商店里就能直接买到关键强化。",
	},
	DoorRewardMarker.Reward.PRIDE: {
		"name": "皇冠律令",
		"subtitle": "中立强效增幅 · 不占核心槽",
		"orb_action": "领取皇冠律令",
		"crown_hint": "皇冠 · 皇冠律令不占核心槽位，能直接拔高我们的战斗节奏。",
	},
	DoorRewardMarker.Reward.RIFT: {
		"name": "潜意识裂隙",
		"subtitle": "担临时代价换强力增益",
		"orb_action": "触碰潜意识裂隙",
		"crown_hint": "皇冠 · 潜意识裂隙会要求临时代价，熬过几房便能蜕变为极强增益。",
	},
	DoorRewardMarker.Reward.HAMMER: {
		"name": "认知重铸锤",
		"subtitle": "改写武器弹道与技能",
		"orb_action": "领取认知重铸锤",
		"crown_hint": "皇冠 · 认知重铸锤能直接改写武器的弹道或右键招式，单把最多两枚。",
	},
}

const TAB_REWARD_LEGEND: Array[Dictionary] = [
	{
		"reward": DoorRewardMarker.Reward.HAMMER,
		"name": "认知重铸锤",
		"subtitle": "改写武器弹道与技能",
	},
	{
		"reward": DoorRewardMarker.Reward.VITALITY,
		"name": "意志扩容",
		"subtitle": "永久 +25 最大生命",
	},
	{
		"reward": DoorRewardMarker.Reward.RESONANCE,
		"name": "强化果实",
		"subtitle": "升级已有赐福等级",
	},
	{
		"reward": DoorRewardMarker.Reward.RIFT,
		"name": "潜意识裂隙",
		"subtitle": "担代价换强力增益",
	},
]


static func format_move_keys() -> String:
	var f := KeyHint.of("move_forward")
	var l := KeyHint.of("move_left")
	var b := KeyHint.of("move_back")
	var r := KeyHint.of("move_right")
	if f == "W" and l == "A" and b == "S" and r == "D":
		return "WASD"
	return "%s%s%s%s" % [f, l, b, r]


static func format_checklist_key(item: Dictionary) -> String:
	match str(item.get("key_mode", "")):
		"move_jump":
			return "%s / %s" % [format_move_keys(), KeyHint.of("jump")]
		"fire_aim_reload":
			return "%s / %s / %s" % [KeyHint.of("fire"), KeyHint.of("aim"), KeyHint.of("reload")]
		"dash":
			return KeyHint.of("dash")
		"melee":
			return KeyHint.all_of("melee", 2, " / ")
		"pulse_skills":
			return "%s / %s / %s" % [
				KeyHint.of("throw_magazine"),
				KeyHint.of("shield"),
				KeyHint.of("psyche_resonance"),
			]
		"interact_reconcile":
			return "%s / %s" % [KeyHint.of("interact"), KeyHint.of("reconcile")]
		"inspect_build":
			return KeyHint.of("inspect_build")
		_:
			return "?"


static func format_checklist_detail(item: Dictionary) -> String:
	if str(item.get("id", "")) == "pulse":
		return "%s 主动脉冲 · %s 护盾 · %s 共鸣" % [
			KeyHint.of("throw_magazine"),
			KeyHint.of("shield"),
			KeyHint.of("psyche_resonance"),
		]
	return str(item.get("detail", ""))


static func reward_name(reward_val: int) -> String:
	if REWARD_INFO.has(reward_val):
		return str(REWARD_INFO[reward_val]["name"])
	return "心智天赋"


static func reward_subtitle(reward_val: int) -> String:
	if REWARD_INFO.has(reward_val):
		return str(REWARD_INFO[reward_val]["subtitle"])
	return "3选1赐福 · 强化核心动作"


static func reward_orb_action(reward_val: int) -> String:
	if REWARD_INFO.has(reward_val):
		return str(REWARD_INFO[reward_val]["orb_action"])
	return "取回心智天赋"


static func orb_prompt_text(
	reward_val: int,
	awaiting_entry_boon: bool,
	in_range: bool,
	distance: float,
	interact_key: String
) -> String:
	if awaiting_entry_boon:
		if in_range:
			return "[ %s ]  领取初始心智天赋\n3选1确立首枚核心 · 领取后开启战斗" % interact_key
		return "初始心智天赋  ·  前方 %.0f 米\n3选1确立首枚核心 · 上前按 %s 开启战斗" % [distance, interact_key]
	var title := reward_name(reward_val)
	var sub := reward_subtitle(reward_val)
	var action := reward_orb_action(reward_val)
	if in_range:
		return "[ %s ]  %s\n%s" % [interact_key, action, sub]
	return "%s  ·  前方 %.0f 米\n%s" % [title, distance, sub]


static func door_card_title(door_info: Dictionary, is_rest_room: bool) -> String:
	var reward_val := int(door_info.get("reward_type", -1))
	var is_miniboss := bool(door_info.get("is_miniboss", false))
	if reward_val >= 0 and REWARD_INFO.has(reward_val):
		var base_name := reward_name(reward_val)
		return "【中Boss】" + base_name if is_miniboss else base_name
	var raw_title := str(door_info.get("title", ""))
	if not raw_title.is_empty():
		var head := raw_title.split(" · ")[0].strip_edges()
		if not head.is_empty():
			return head
	return "首领门扉" if is_rest_room else "下一关门扉"


static func door_card_subtitle(door_info: Dictionary, is_rest_room: bool) -> String:
	var reward_val := int(door_info.get("reward_type", -1))
	if reward_val >= 0 and REWARD_INFO.has(reward_val):
		return reward_subtitle(reward_val)
	var raw_title := str(door_info.get("title", ""))
	var parts := raw_title.split(" · ", false, 1)
	if parts.size() == 2:
		var suffix := parts[1].strip_edges()
		if suffix.contains("共振升级"):
			return "跳过休息 · 击败首领额外升级赐福"
		if suffix.contains("侧翼入场"):
			return "侧翼入场 · 迎战本层心魔首领"
		if not suffix.is_empty():
			return suffix
	var room_type := str(door_info.get("room_type", ""))
	if room_type == "shop":
		return reward_subtitle(DoorRewardMarker.Reward.SHOP)
	if room_type == "rift":
		return reward_subtitle(DoorRewardMarker.Reward.RIFT)
	if room_type == "rest":
		return "休整回血 · 准备迎战首领"
	if is_rest_room or room_type == "boss":
		return "迎战本层心魔首领"
	return "推进下个房间"


static func door_prompt_text(
	door_info: Dictionary,
	is_rest_room: bool,
	distance: float,
	door_focused: bool,
	within_range: bool,
	can_reroute: bool,
	rerolls_remaining: int,
	interact_key: String
) -> String:
	var title := door_card_title(door_info, is_rest_room)
	var subtitle := door_card_subtitle(door_info, is_rest_room)
	var action_line := ""
	if door_focused:
		if can_reroute:
			action_line = "[ %s ] 进入  ·  [ R ] 改道重掷 (余 %d 枚)" % [interact_key, rerolls_remaining]
		else:
			action_line = "[ %s ] 进入" % interact_key
	elif within_range:
		action_line = "转向门扉按 %s 进入" % interact_key
	elif can_reroute:
		action_line = "靠近按 %s 进入  ·  按 R 改道 (余 %d)" % [interact_key, rerolls_remaining]
	else:
		action_line = "朝标记方向前进"
	return "%s  ·  %.0f 米\n%s\n%s" % [title, distance, subtitle, action_line]


static func crown_combat_dash_line() -> String:
	return "皇冠 · 攻势将至——按 [%s] 冲刺闪避拥有无敌帧，可直接穿过敌弹与技能。" % KeyHint.of("dash")


static func crown_melee_pulse_line() -> String:
	return "皇冠 · 近身按 [%s] 挥刀斩击并弹反敌弹；按 [%s] 释放心智脉冲震退群敌，护盾/共鸣对应 [%s]/[%s]。" % [
		KeyHint.all_of("melee", 2, "/"),
		KeyHint.of("throw_magazine"),
		KeyHint.of("shield"),
		KeyHint.of("psyche_resonance"),
	]


static func crown_reward_line(reward_val: int, is_entry_orb := false) -> String:
	var key := KeyHint.of("interact")
	if is_entry_orb:
		return "皇冠 · 上前按 [%s] 领取初始心智天赋；随时可按 [%s] 打开构筑与按键速查。" % [
			key,
			KeyHint.of("inspect_build"),
		]
	if REWARD_INFO.has(reward_val):
		var tpl := str(REWARD_INFO[reward_val]["crown_hint"])
		return tpl % key if tpl.contains("%s") else tpl
	return "皇冠 · 上前按 [%s] 领取奖励，按 [%s] 可随时检视构筑。" % [key, KeyHint.of("inspect_build")]


static func tab_controls_entries() -> Array[Dictionary]:
	return [
		{"key": format_move_keys(), "label": "移动", "accent": Highlight.NONE},
		{"key": KeyHint.of("jump"), "label": "跳跃", "accent": Highlight.NONE},
		{"key": "%s/%s/%s" % [KeyHint.of("fire"), KeyHint.of("aim"), KeyHint.of("reload")], "label": "射/瞄/重组", "accent": Highlight.NONE},
		{"key": KeyHint.of("dash"), "label": "无敌闪避", "accent": Highlight.SURVIVAL},
		{"key": KeyHint.all_of("melee", 2, "/"), "label": "挥刀弹反", "accent": Highlight.COMBAT},
		{"key": KeyHint.of("throw_magazine"), "label": "心智脉冲", "accent": Highlight.SKILL},
		{"key": KeyHint.of("shield"), "label": "护盾", "accent": Highlight.SKILL},
		{"key": KeyHint.of("psyche_resonance"), "label": "沉睡共鸣", "accent": Highlight.SKILL},
		{"key": KeyHint.of("interact"), "label": "交互选门", "accent": Highlight.NONE},
		{"key": KeyHint.of("reconcile"), "label": "检视/和解", "accent": Highlight.NONE},
	]
