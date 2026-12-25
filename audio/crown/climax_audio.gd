class_name ClimaxAudio
extends Node
## Reads actual BodyReassembly phase signals; protagonist cries are silent subtitles.
const NOTES := [293.6648, 440.0, 659.2551, 587.3295]
var sequence: Node
var player: Player
var impact: AudioStreamPlayer
var flow: AudioStreamPlayer
var piano: Array[AudioStreamPlayer] = []
var vacuum: AudioVacuum
var cue_counts: Dictionary = {}
var stopped := false
var _rebuilding := false
var _rebuild_time := 0.0
var _note_index := 0

func setup(value: Node, owner_player: Player) -> void:
	sequence = value
	player = owner_player

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	impact = _voice(-4.0)
	flow = _voice(-13.0)
	for i in 4: piano.append(_voice(-10.0))
	# Prewarm before the 100 ms beat; synthesis cannot stall its release frame.
	ClimaxSoundBank.get_sound(&"shatter")
	ClimaxSoundBank.get_sound(&"gold_flow")
	for note in NOTES: ClimaxSoundBank.get_sound(&"piano", note)
	vacuum = AudioVacuum.new()
	add_child(vacuum)
	vacuum.finished.connect(_shatter)
	sequence.phase_changed.connect(_phase_changed)
	player.health.died.connect(func(_source): stop_all())

func _voice(volume: float) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	sound.volume_db = volume
	add_child(sound)
	return sound

func _phase_changed(value: int) -> void:
	if stopped: return
	match value:
		BodyReassembly.Phase.SHATTER: vacuum.begin(0.1)
		BodyReassembly.Phase.REBUILD:
			_rebuilding = true
			_rebuild_time = 0
			_note_index = 0
			flow.stream = ClimaxSoundBank.get_sound(&"gold_flow")
			flow.play()
			cue_counts[&"gold_flow"] = 1
		BodyReassembly.Phase.COMPLETE: _rebuilding = false

func _shatter() -> void:
	if stopped: return
	impact.stream = ClimaxSoundBank.get_sound(&"shatter")
	impact.play()
	cue_counts[&"shatter"] = int(cue_counts.get(&"shatter", 0)) + 1

func _process(delta: float) -> void:
	if stopped or not _rebuilding: return
	_rebuild_time += delta
	if _note_index < NOTES.size() and _rebuild_time >= _note_index * 0.8:
		var sound := piano[_note_index]
		sound.stream = ClimaxSoundBank.get_sound(&"piano", NOTES[_note_index])
		sound.play()
		_note_index += 1
		cue_counts[&"piano"] = _note_index

func line_duration(index: int) -> float:
	return BodyReassembly.line_duration(index)

func cancel_cry() -> void:
	if stopped: return
	if is_instance_valid(vacuum): vacuum.cancel()

func stop_all() -> void:
	stopped = true
	_rebuilding = false
	if is_instance_valid(vacuum): vacuum.cancel()
	for sound in [impact, flow] + piano:
		if is_instance_valid(sound): sound.stop()

func _exit_tree() -> void:
	stop_all()
