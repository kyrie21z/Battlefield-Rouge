class_name OnboardingSession
extends RefCounted
## Pure UI-layer onboarding tracker shared across boot choice, StasisHub, and
## early Room 1. Tracks tutorial opt-in/skip, check-off progress for the micro
## controls checklist, and once-per-run Crown mentor hints without touching
## RunState, MetaProgression, gameplay simulation, or RNG.

const PREFS_SECTION := "onboarding"
static var prefs_path := "user://onboarding_prefs.cfg"

static var tutorial_enabled := true
static var _completed_actions: Dictionary = {}
static var _checklist_dismissed := false
static var _checklist_completed := false
static var _crown_hints_shown: Dictionary = {}
static var _run_token := ""
static var _prefs_loaded := false


static func reset() -> void:
	tutorial_enabled = true
	_completed_actions.clear()
	_checklist_dismissed = false
	_checklist_completed = false
	_crown_hints_shown.clear()
	_run_token = ""
	_prefs_loaded = false


static func load_preference() -> void:
	if _prefs_loaded:
		return
	_prefs_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(prefs_path) == OK:
		tutorial_enabled = bool(cfg.get_value(PREFS_SECTION, "tutorial_enabled", true))
		_checklist_completed = bool(cfg.get_value(PREFS_SECTION, "checklist_completed", false))
		_checklist_dismissed = (not tutorial_enabled) or _checklist_completed


static func save_preference() -> void:
	_prefs_loaded = true
	var cfg := ConfigFile.new()
	cfg.set_value(PREFS_SECTION, "tutorial_enabled", tutorial_enabled)
	cfg.set_value(PREFS_SECTION, "checklist_completed", _checklist_completed)
	cfg.save(prefs_path)


static func start_tutorial(persist := true) -> void:
	_prefs_loaded = true
	tutorial_enabled = true
	_completed_actions.clear()
	_checklist_dismissed = false
	_checklist_completed = false
	_crown_hints_shown.clear()
	if persist:
		save_preference()


static func skip_tutorial(persist := true) -> void:
	_prefs_loaded = true
	tutorial_enabled = false
	_checklist_dismissed = true
	if persist:
		save_preference()


static func set_tutorial_enabled(enabled: bool, persist := true) -> void:
	if enabled:
		start_tutorial(persist)
	else:
		skip_tutorial(persist)


static func sync_run(run_token: String) -> void:
	if run_token.is_empty() or run_token == _run_token:
		return
	_run_token = run_token
	_crown_hints_shown.clear()


static func mark_action(action_id: String) -> bool:
	if action_id.is_empty() or _completed_actions.has(action_id):
		return false
	_completed_actions[action_id] = true
	if is_all_done() and not _checklist_completed:
		_checklist_completed = true
		save_preference()
	return true


static func is_action_done(action_id: String) -> bool:
	return bool(_completed_actions.get(action_id, false))


static func completed_count() -> int:
	var done := 0
	for item in OnboardingCatalog.CHECKLIST_ITEMS:
		if is_action_done(str(item["id"])):
			done += 1
	return done


static func total_count() -> int:
	return OnboardingCatalog.CHECKLIST_ITEMS.size()


static func is_all_done() -> bool:
	return _checklist_completed or completed_count() >= total_count()


static func is_dismissed() -> bool:
	return _checklist_dismissed


static func dismiss_checklist() -> void:
	_checklist_dismissed = true


static func is_checklist_active() -> bool:
	return tutorial_enabled and not _checklist_dismissed and not is_all_done()


static func should_show_in_stage(stage: RealmStage) -> bool:
	if stage == null or not is_checklist_active():
		return false
	if stage.boss_room or stage.rest_room or stage.shop_room or stage.rift_room:
		return false
	return stage.depth == 0 and stage.room_index == 0


static func try_claim_crown_hint(hint_id: String) -> bool:
	if not tutorial_enabled or hint_id.is_empty() or _crown_hints_shown.has(hint_id):
		return false
	_crown_hints_shown[hint_id] = true
	return true


static func has_shown_crown_hint(hint_id: String) -> bool:
	return bool(_crown_hints_shown.get(hint_id, false))
