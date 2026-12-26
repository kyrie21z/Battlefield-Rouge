class_name TutorialState
extends RefCounted
## Pure domain state machine for the dedicated 5-step 3D Tutorial Arena.
## Encodes step progression, per-step sub-goals, dynamic KeyHint view models,
## and completion gates without holding scene nodes or mutating MetaProgression.

signal step_changed(new_step: int, previous_step: int)
signal state_updated
signal feedback_emitted(text: String, tone: int)
signal exit_unlocked

enum Step {
	STEP_1_MOVE_JUMP = 0,
	STEP_2_SHOOT_RELOAD = 1,
	STEP_3_DODGE_IFRAME = 2,
	STEP_4_MELEE_SKILLS = 3,
	STEP_5_CONCEPTS_EXIT = 4,
	COMPLETED = 5,
}

enum Tone {
	INFO = 0,
	SUCCESS = 1,
	ALERT = 2,
	STEP_CLEAR = 3,
}

const TOTAL_STEPS := 5
const DODGE_REQUIRED := 2

const CONCEPT_SPECS: Array[Dictionary] = [
	{
		"id": "hammer",
		"reward": DoorRewardMarker.Reward.HAMMER,
		"demo_feedback": "认知重铸锤演示：正篇中可彻底改写武器弹道、装填或连击机制。",
	},
	{
		"id": "resonance",
		"reward": DoorRewardMarker.Reward.RESONANCE,
		"demo_feedback": "强化果实演示：正篇中可将已有赐福升阶，放大核心构筑威力。",
	},
	{
		"id": "vitality",
		"reward": DoorRewardMarker.Reward.VITALITY,
		"demo_feedback": "意志扩容演示：正篇中永久提升 +25 最大生命（演练场仅作临时预览）。",
	},
	{
		"id": "rift",
		"reward": DoorRewardMarker.Reward.RIFT,
		"demo_feedback": "潜意识裂隙演示：正篇中以短期代价换取强力增益，高风险高回报。",
	},
]

var current_step: int = Step.STEP_1_MOVE_JUMP
var _goals: Dictionary = {}
var dodge_success_count := 0
var dodge_hits_taken := 0
var interacted_concepts: Dictionary = {}
var _exit_unlocked := false


func _init() -> void:
	reset()


func reset() -> void:
	current_step = Step.STEP_1_MOVE_JUMP
	dodge_success_count = 0
	dodge_hits_taken = 0
	interacted_concepts.clear()
	_exit_unlocked = false
	_goals = {
		"moved": false,
		"jumped": false,
		"beacon_reached": false,
		"shot": false,
		"aimed": false,
		"reloaded": false,
		"step2_enemy_killed": false,
		"melee_killed": false,
		"pulse_cast": false,
		"shield_cast": false,
		"resonance_cast": false,
		"concept_interacted": false,
		"tab_inspected": false,
	}


func is_goal_done(goal_id: String) -> bool:
	return bool(_goals.get(goal_id, false))


func is_exit_unlocked() -> bool:
	return _exit_unlocked


func is_completed() -> bool:
	return current_step == Step.COMPLETED


func jump_to_step(target_step: int) -> void:
	var clamped := clampi(target_step, Step.STEP_1_MOVE_JUMP, Step.COMPLETED)
	var prev := current_step
	current_step = clamped
	if clamped >= Step.STEP_2_SHOOT_RELOAD:
		_goals["moved"] = true
		_goals["jumped"] = true
		_goals["beacon_reached"] = true
	if clamped >= Step.STEP_3_DODGE_IFRAME:
		_goals["shot"] = true
		_goals["aimed"] = true
		_goals["reloaded"] = true
		_goals["step2_enemy_killed"] = true
	if clamped >= Step.STEP_4_MELEE_SKILLS:
		dodge_success_count = maxi(dodge_success_count, DODGE_REQUIRED)
	if clamped >= Step.STEP_5_CONCEPTS_EXIT:
		_goals["melee_killed"] = true
		_goals["pulse_cast"] = true
		_goals["shield_cast"] = true
		_goals["resonance_cast"] = true
	if clamped == Step.COMPLETED:
		_goals["concept_interacted"] = true
		_goals["tab_inspected"] = true
		_exit_unlocked = true
	if prev != current_step:
		step_changed.emit(current_step, prev)
	state_updated.emit()


func record_moved() -> void:
	if current_step != Step.STEP_1_MOVE_JUMP or _goals["moved"]:
		return
	_goals["moved"] = true
	_check_step_completion()


func record_jumped() -> void:
	if current_step != Step.STEP_1_MOVE_JUMP or _goals["jumped"]:
		return
	_goals["jumped"] = true
	feedback_emitted.emit("跳跃完成！继续踏上前方发光晶体地标。", Tone.INFO)
	_check_step_completion()


func record_beacon_reached() -> void:
	if current_step != Step.STEP_1_MOVE_JUMP or _goals["beacon_reached"]:
		return
	_goals["moved"] = true
	_goals["beacon_reached"] = true
	if not _goals["jumped"]:
		feedback_emitted.emit("已抵达晶体地标！再按 [%s] 跳跃一次即可过关。" % KeyHint.of(&"jump"), Tone.INFO)
	_check_step_completion()


func record_shot() -> void:
	if current_step != Step.STEP_2_SHOOT_RELOAD or _goals["shot"]:
		return
	_goals["shot"] = true
	_check_step_completion()


func record_aimed() -> void:
	if current_step != Step.STEP_2_SHOOT_RELOAD or _goals["aimed"]:
		return
	_goals["aimed"] = true
	_check_step_completion()


func record_reloaded() -> void:
	if current_step != Step.STEP_2_SHOOT_RELOAD or _goals["reloaded"]:
		return
	_goals["reloaded"] = true
	feedback_emitted.emit("晶体重组换弹完成！", Tone.SUCCESS)
	_check_step_completion()


func record_step2_enemy_killed() -> void:
	if current_step != Step.STEP_2_SHOOT_RELOAD or _goals["step2_enemy_killed"]:
		return
	_goals["shot"] = true
	_goals["step2_enemy_killed"] = true
	if not _goals["aimed"] or not _goals["reloaded"]:
		var rem: PackedStringArray = []
		if not _goals["aimed"]:
			rem.append("[%s] 瞄准" % KeyHint.of(&"aim"))
		if not _goals["reloaded"]:
			rem.append("[%s] 换弹" % KeyHint.of(&"reload"))
		feedback_emitted.emit("目标已击破！补完 %s 即进入闪避训练。" % " 与 ".join(rem), Tone.INFO)
	_check_step_completion()


func record_dodge_iframe() -> bool:
	if current_step != Step.STEP_3_DODGE_IFRAME:
		return false
	dodge_success_count += 1
	if dodge_success_count >= DODGE_REQUIRED:
		feedback_emitted.emit("闪避成功 · 无敌帧！(%d/%d) · 阶段完成" % [dodge_success_count, DODGE_REQUIRED], Tone.STEP_CLEAR)
	else:
		feedback_emitted.emit("闪避成功 · 无敌帧！(%d/%d) · 再来一次巩固手感！" % [dodge_success_count, DODGE_REQUIRED], Tone.SUCCESS)
	_check_step_completion()
	return true


func record_dodge_hit_taken() -> void:
	if current_step != Step.STEP_3_DODGE_IFRAME:
		return
	dodge_hits_taken += 1
	feedback_emitted.emit(
		"被攻击命中（演练保护不致死）· 下次红光波逼近时按 [%s] 冲刺穿过！" % KeyHint.of(&"dash"),
		Tone.ALERT
	)
	state_updated.emit()


func record_melee_killed() -> void:
	if current_step != Step.STEP_4_MELEE_SKILLS or _goals["melee_killed"]:
		return
	_goals["melee_killed"] = true
	feedback_emitted.emit("意志短刃斩杀完成！顺手体验剩余技能即可过关。", Tone.SUCCESS)
	_check_step_completion()


func record_pulse_cast() -> void:
	if current_step != Step.STEP_4_MELEE_SKILLS or _goals["pulse_cast"]:
		return
	_goals["pulse_cast"] = true
	feedback_emitted.emit("心智脉冲释放成功！（可范围震退并打断敌人）", Tone.SUCCESS)
	_check_step_completion()


func record_shield_cast() -> void:
	if current_step != Step.STEP_4_MELEE_SKILLS or _goals["shield_cast"]:
		return
	_goals["shield_cast"] = true
	feedback_emitted.emit("护盾展开成功！（正篇获得护盾赐福后即可启用）", Tone.SUCCESS)
	_check_step_completion()


func record_resonance_cast() -> void:
	if current_step != Step.STEP_4_MELEE_SKILLS or _goals["resonance_cast"]:
		return
	_goals["resonance_cast"] = true
	feedback_emitted.emit("沉睡共鸣释放成功！（可减速并压制周围敌群）", Tone.SUCCESS)
	_check_step_completion()


func record_concept_interacted(concept_id: String) -> String:
	var feedback := ""
	for spec in CONCEPT_SPECS:
		if str(spec["id"]) == concept_id:
			feedback = str(spec["demo_feedback"])
			break
	if current_step != Step.STEP_5_CONCEPTS_EXIT:
		return feedback
	interacted_concepts[concept_id] = true
	_goals["concept_interacted"] = true
	if not feedback.is_empty():
		feedback_emitted.emit(feedback, Tone.SUCCESS)
	_check_step_completion()
	return feedback


func record_tab_inspected() -> void:
	if current_step != Step.STEP_5_CONCEPTS_EXIT or _goals["tab_inspected"]:
		return
	_goals["tab_inspected"] = true
	feedback_emitted.emit("已查看构筑与键位速查！", Tone.SUCCESS)
	_check_step_completion()


func complete_exit() -> bool:
	if current_step != Step.STEP_5_CONCEPTS_EXIT or not _exit_unlocked:
		return false
	var prev := current_step
	current_step = Step.COMPLETED
	step_changed.emit(current_step, prev)
	state_updated.emit()
	return true


func _check_step_completion() -> void:
	var prev := current_step
	match current_step:
		Step.STEP_1_MOVE_JUMP:
			if _goals["moved"] and _goals["jumped"] and _goals["beacon_reached"]:
				current_step = Step.STEP_2_SHOOT_RELOAD
				feedback_emitted.emit("Step 1 完成！前方已生成单体靶标。", Tone.STEP_CLEAR)
		Step.STEP_2_SHOOT_RELOAD:
			if _goals["shot"] and _goals["aimed"] and _goals["reloaded"] and _goals["step2_enemy_killed"]:
				current_step = Step.STEP_3_DODGE_IFRAME
				feedback_emitted.emit("Step 2 完成！接下来体验核心保命机制：无敌帧闪避。", Tone.STEP_CLEAR)
		Step.STEP_3_DODGE_IFRAME:
			if dodge_success_count >= DODGE_REQUIRED:
				current_step = Step.STEP_4_MELEE_SKILLS
		Step.STEP_4_MELEE_SKILLS:
			if _goals["melee_killed"] and _goals["pulse_cast"] and _goals["shield_cast"] and _goals["resonance_cast"]:
				current_step = Step.STEP_5_CONCEPTS_EXIT
				feedback_emitted.emit("Step 4 完成！前方四座核心概念晶座已点亮。", Tone.STEP_CLEAR)
		Step.STEP_5_CONCEPTS_EXIT:
			if not _exit_unlocked and _goals["concept_interacted"] and _goals["tab_inspected"]:
				_exit_unlocked = true
				feedback_emitted.emit("出口拱门已开启！走入前方发光晶体拱门进入正篇第 1 关。", Tone.STEP_CLEAR)
				exit_unlocked.emit()

	if prev != current_step:
		step_changed.emit(current_step, prev)
	state_updated.emit()


static func concept_display_data(spec: Dictionary) -> Dictionary:
	var reward := int(spec.get("reward", DoorRewardMarker.Reward.HAMMER))
	var info: Dictionary = OnboardingCatalog.REWARD_INFO.get(reward, {})
	return {
		"id": str(spec.get("id", "")),
		"reward": reward,
		"title": str(info.get("name", "核心奖励")),
		"subtitle": str(info.get("subtitle", "")),
		"demo_feedback": str(spec.get("demo_feedback", "")),
		"accent": DoorRewardMarker.color_for(reward),
	}


func step_view_model() -> Dictionary:
	var move_keys := "%s%s%s%s" % [
		KeyHint.of(&"move_forward"), KeyHint.of(&"move_left"),
		KeyHint.of(&"move_back"), KeyHint.of(&"move_right"),
	]
	var jump_key := KeyHint.of(&"jump")
	var fire_key := KeyHint.of(&"fire")
	var aim_key := KeyHint.of(&"aim")
	var reload_key := KeyHint.of(&"reload")
	var dash_key := KeyHint.of(&"dash")
	var melee_key := KeyHint.all_of(&"melee", 2, " / ")
	var pulse_key := KeyHint.of(&"throw_magazine")
	var shield_key := KeyHint.of(&"shield")
	var res_key := KeyHint.of(&"psyche_resonance")
	var interact_key := KeyHint.of(&"interact")
	var tab_key := KeyHint.of(&"inspect_build")

	match current_step:
		Step.STEP_1_MOVE_JUMP:
			return {
				"step_index": 1,
				"eyebrow": "STEP 1 / 5  ·  MOVEMENT",
				"title": "移动与跳跃",
				"summary": "走到前方发光晶体地标，并按 [%s] 跃上低矮石阶。" % jump_key,
				"accent": Color("6fc8d8"),
				"goals": [
					{"key": move_keys, "label": "自由移动", "done": _goals["moved"], "badge": ""},
					{"key": jump_key, "label": "跃上低矮晶体踏板", "done": _goals["jumped"], "badge": ""},
					{"key": "目标", "label": "抵达前方发光晶体地标", "done": _goals["beacon_reached"], "badge": ""},
				],
			}
		Step.STEP_2_SHOOT_RELOAD:
			return {
				"step_index": 2,
				"eyebrow": "STEP 2 / 5  ·  MARKSMANSHIP",
				"title": "射击 · 瞄准 · 换弹",
				"summary": "面前仅 1 个靶标：依次练习开火、右键瞄准/副开火与换弹，将其击破。",
				"accent": Color("e0b66c"),
				"goals": [
					{"key": fire_key, "label": "开火射击单怪", "done": _goals["shot"], "badge": ""},
					{"key": aim_key, "label": "右键瞄准 / 副开火", "done": _goals["aimed"], "badge": ""},
					{"key": reload_key, "label": "晶体重组换弹", "done": _goals["reloaded"], "badge": ""},
					{"key": "击破", "label": "击败面前的单体目标", "done": _goals["step2_enemy_killed"], "badge": ""},
				],
			}
		Step.STEP_3_DODGE_IFRAME:
			return {
				"step_index": 3,
				"eyebrow": "STEP 3 / 5  ·  I-FRAME DODGE",
				"title": "无敌帧闪避（核心）",
				"summary": "按 [%s] 闪避（有无敌帧，可穿过攻击！），看准红光波来袭瞬间穿过。" % dash_key,
				"accent": Color("e68b58"),
				"goals": [
					{
						"key": dash_key,
						"label": "无敌帧穿过敌方攻击",
						"done": dodge_success_count >= DODGE_REQUIRED,
						"badge": "%d / %d" % [mini(dodge_success_count, DODGE_REQUIRED), DODGE_REQUIRED],
					},
				],
			}
		Step.STEP_4_MELEE_SKILLS:
			return {
				"step_index": 4,
				"eyebrow": "STEP 4 / 5  ·  BLADE & SKILLS",
				"title": "近战挥刀与技能",
				"summary": "走近用短刃斩破近身靶标，再逐个释放脉冲、护盾与共鸣技能。",
				"accent": Color("c998e8"),
				"goals": [
					{"key": melee_key, "label": "近战挥刀击破目标", "done": _goals["melee_killed"], "badge": ""},
					{"key": pulse_key, "label": "释放心智脉冲（范围震退）", "done": _goals["pulse_cast"], "badge": ""},
					{"key": shield_key, "label": "展开护盾（演练预解）", "done": _goals["shield_cast"], "badge": ""},
					{"key": res_key, "label": "释放沉睡共鸣（范围减速）", "done": _goals["resonance_cast"], "badge": ""},
				],
			}
		_:
			var exit_summary := "出口拱门已点亮！直接走入前方发光晶体拱门进入正篇第 1 关。" if _exit_unlocked \
				else "上前按 [%s] 体验任意 1 座核心概念晶座，并按 [%s] 扫一眼构筑速查。" % [interact_key, tab_key]
			return {
				"step_index": 5,
				"eyebrow": "STEP 5 / 5  ·  CORE CONCEPTS",
				"title": "核心概念演示与启程",
				"summary": exit_summary,
				"accent": Color("d8be82"),
				"goals": [
					{"key": interact_key, "label": "交互体验任意 1 座演示晶座", "done": _goals["concept_interacted"], "badge": ""},
					{"key": tab_key, "label": "打开构筑与键位速查", "done": _goals["tab_inspected"], "badge": ""},
					{"key": "拱门", "label": "走入前方发光出口进入正篇", "done": current_step == Step.COMPLETED, "badge": "已开启" if _exit_unlocked else "待解锁"},
				],
			}
