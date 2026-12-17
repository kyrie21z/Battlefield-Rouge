class_name ClimaxSoundBank
extends RefCounted
## Original stereo shatter, molten-gold resonance and struck-string piano.
## Synthesis is heavy GDScript sample math (hundreds of ms per clip), so the
## boot path prewarms the revive clips on worker threads (prewarm_boot) and
## get_sound falls back to synchronous synthesis if one is requested before its
## worker finishes (headless tests, editor runs).
const RATE := 22050
const REVIVE_PIANO_NOTE := 587.3295
static var _cache: Dictionary = {}
static var _data_cache: Dictionary = {}
static var _pending: Dictionary = {}
static var _mutex := Mutex.new()


static func get_sound(kind: StringName, note := 293.6648) -> AudioStreamWAV:
	var key := "%s:%.4f" % [kind, note]
	if _cache.has(key):
		return _cache[key] as AudioStreamWAV
	_reap_threads()
	_mutex.lock()
	var ready_data: Variant = _data_cache.get(key)
	_mutex.unlock()
	var data: PackedByteArray
	if ready_data != null:
		data = ready_data
	else:
		data = _synth_data(kind, note)
	var result := AudioStreamWAV.new()
	result.format = AudioStreamWAV.FORMAT_16_BITS
	result.mix_rate = RATE
	result.stereo = true
	result.data = data
	_cache[key] = result
	return result


## Queue a background synthesis for a clip used by death/revive cinematics.
static func prewarm_async(kind: StringName, note := 293.6648) -> void:
	var key := "%s:%.4f" % [kind, note]
	if _cache.has(key):
		return
	_reap_threads()
	var thread: Thread = null
	_mutex.lock()
	if not _cache.has(key) and not _data_cache.has(key) and not _pending.has(key):
		thread = Thread.new()
		_pending[key] = thread
	_mutex.unlock()
	if thread != null:
		var err := thread.start(_thread_synth.bind(key, kind, note))
		if err != OK:
			_mutex.lock()
			_pending.erase(key)
			_mutex.unlock()


## Wait-free boot warmup of every clip the revive/death cinematics need, so
## the first shatter/reassembly never stalls on GDScript sample synthesis.
static func prewarm_boot() -> void:
	prewarm_async(&"shatter")
	prewarm_async(&"gold_flow")
	prewarm_async(&"piano", REVIVE_PIANO_NOTE)


static func _thread_synth(key: String, kind: StringName, note: float) -> void:
	var data := _synth_data(kind, note)
	_mutex.lock()
	_data_cache[key] = data
	_mutex.unlock()


static func _reap_threads() -> void:
	var finished: Array[Thread] = []
	_mutex.lock()
	for key in _pending.keys():
		var thread: Thread = _pending[key]
		if thread != null and not thread.is_alive():
			finished.append(thread)
			_pending.erase(key)
	_mutex.unlock()
	for thread in finished:
		thread.wait_to_finish()


static func _synth_data(kind: StringName, note: float) -> PackedByteArray:
	var duration := 1.8 if kind == &"shatter" else 3.2
	var count := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(count * 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 180
	var lows := [0.0, 0.0]
	for i in count:
		var t := float(i) / RATE
		for channel in 2:
			var noise := rng.randf_range(-1, 1)
			lows[channel] += (noise - lows[channel]) * 0.045
			var value := 0.0
			match kind:
				&"shatter":
					value = sin(TAU * (75 * t - 12 * t * t)) * exp(-t * 5) * 0.42
					value += noise * exp(-t * 12) * 0.24 + lows[channel] * exp(-t * 3) * 0.5
					for shard in 9:
						var age := t - 0.012 * shard - channel * 0.006
						if age >= 0:
							value += sin(TAU * (1560 + shard * 739 + channel * 23) * age) * exp(-age * 16) * 0.036
				&"gold_flow":
					value = lows[channel] * 0.25
					for ratio in [1.0, 1.5, 2.0, 3.0]:
						value += sin(TAU * 146.8324 * ratio * t + sin(t * 6 + channel) * 0.1) * 0.11 / ratio
					value *= sin(PI * t / duration)
				_:
					# Hammer transient + slightly inharmonic, independently decaying strings.
					value = noise * exp(-t * 180) * 0.06
					for partial in range(1, 9):
						var frequency := note * partial * sqrt(1 + 0.00025 * partial * partial)
						var detune := 1.0 + (0.0008 if channel == 1 else -0.0008)
						value += sin(TAU * frequency * detune * t) * exp(-t * (1.15 + partial * 0.48)) * 0.42 / pow(partial, 1.6)
			var envelope := minf(t / 0.003, 1) * minf((duration - t) / 0.12, 1)
			data.encode_s16(i * 4 + channel * 2, int(clampf(value * envelope, -0.92, 0.92) * 32767))
	return data
