class_name CrownHintBanner
extends PanelContainer
## Non-blocking Crown (Pride) first-time one-line mentor hint strip.
## Anchored top-center clear of crosshair, bottom interact prompts, and the
## top-right checklist; shifts cleanly below BossBar or WaveNotice when needed.

const HALF_WIDTH := 300.0
const DISPLAY_SECONDS := 4.8

signal hint_displayed(hint_id: String, text: String)

var reduced_motion := false
var chrome_allowed := true
var current_hint_id := ""

var _label: Label
var _time_left := 0.0
var _queue: Array[Dictionary] = []


func _ready() -> void:
	name = "CrownHintBanner"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_left = -HALF_WIDTH
	offset_right = HALF_WIDTH
	offset_top = 24.0
	offset_bottom = 70.0
	CrystalStyle.apply_theme(self)
	CrystalStyle.attach_crystal_slab(self, {
		"cuts": Vector4(10.0, 4.0, 10.0, 4.0),
		"bevel_width": 4.0,
		"shadow_pad": 10.0,
		"accent": CrystalStyle.PRIDE_RIM,
		"use_card_depth": true,
		"accent_inlay_width": 2.5,
		"inner_groove_alpha": 0.26,
		"pad_left": 18.0,
		"pad_right": 18.0,
		"pad_top": 9.0,
		"pad_bottom": 9.0,
	})

	_label = CrystalStyle.make_etched_label("", 15, Color("f4ecd6"), 700, false, 1)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_label)
	hide()


## Attempts to trigger a once-per-run Crown mentor hint. Returns true if claimed.
func trigger_once(hint_id: String, text: String, duration := DISPLAY_SECONDS) -> bool:
	if text.is_empty() or not OnboardingSession.try_claim_crown_hint(hint_id):
		return false
	if _time_left > 0.0:
		_queue.append({"id": hint_id, "text": text, "duration": duration})
	else:
		_show_now(hint_id, text, duration)
	return true


func current_text() -> String:
	return _label.text if is_instance_valid(_label) else ""


func set_vertical_clearance(top_y: float) -> void:
	offset_top = top_y
	offset_bottom = top_y + 48.0


func clear_hint() -> void:
	_queue.clear()
	_time_left = 0.0
	current_hint_id = ""
	if is_instance_valid(_label):
		_label.text = ""
	hide()


func advance(delta: float) -> void:
	if _time_left <= 0.0:
		visible = false
		return
	if get_tree() != null and get_tree().paused:
		visible = false
		return
	_time_left = maxf(0.0, _time_left - delta)
	if _time_left <= 0.0:
		if not _queue.is_empty():
			var next_item: Dictionary = _queue.pop_front()
			_show_now(str(next_item["id"]), str(next_item["text"]), float(next_item["duration"]))
			return
		current_hint_id = ""
		hide()
		modulate.a = 1.0
		return
	visible = chrome_allowed
	if reduced_motion:
		modulate.a = 1.0
	elif _time_left < 0.45:
		modulate.a = clampf(_time_left / 0.45, 0.0, 1.0)
	else:
		modulate.a = 1.0


func _show_now(hint_id: String, text: String, duration: float) -> void:
	current_hint_id = hint_id
	_time_left = maxf(0.5, duration)
	if is_instance_valid(_label):
		_label.text = text
	modulate.a = 1.0
	visible = chrome_allowed
	hint_displayed.emit(hint_id, text)
