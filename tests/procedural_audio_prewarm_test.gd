extends Node
## Verifies the boot-time background synthesis prewarm for weapon/impact audio:
## all arsenal + common + feedback clips (and every stereo gunshot variant set)
## are cached before the first weapon equip, with identical PCM to synchronous
## generation, and repeated lookups become cheap cache hits.

var _checks := 0
var _failures := 0

func _check(label: String, ok: bool, detail: String = "") -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FAIL: %s %s" % [label, detail])
	else:
		print("PASS: " + label)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	await _frames(1)
	var rng_seed := 99124
	seed(rng_seed)
	var expected_rand := randi()
	seed(rng_seed)

	var t0 := Time.get_ticks_usec()
	ProceduralAudio.prewarm_boot()
	ProceduralAudio.prewarm_boot()
	var frames_waited := 0
	while not ProceduralAudio.prewarm_idle() and frames_waited < 900:
		frames_waited += 1
		await get_tree().process_frame
	var prewarm_ms := (Time.get_ticks_usec() - t0) / 1000.0
	_check("prewarm finishes within 15s of boot", ProceduralAudio.prewarm_idle(), "waited %d frames, %.0f ms" % [frames_waited, prewarm_ms])
	_check("prewarm joins all worker threads", ProceduralAudio._prewarm_threads.is_empty())
	_check("prewarm did not touch global RNG", randi() == expected_rand)

	ProceduralAudio.prewarm_boot()
	_check("prewarm_boot is idempotent", ProceduralAudio.prewarm_idle() and ProceduralAudio._prewarm_threads.is_empty())

	var missing_kinds: Array[String] = []
	for kind in ProceduralAudio.ARSENAL_KINDS:
		if not ProceduralAudio._cache.has(kind):
			missing_kinds.append(str(kind))
	for kind in ProceduralAudio.COMMON_KINDS:
		if not ProceduralAudio._cache.has(kind):
			missing_kinds.append(str(kind))
	for kind in ProceduralAudio.FEEDBACK_KINDS:
		if not ProceduralAudio._cache.has(kind):
			missing_kinds.append(str(kind))
	_check("all arsenal/common/feedback clips are cached after prewarm", missing_kinds.is_empty(), str(missing_kinds))

	var variant_kinds := ["gun_pistol", "gun_pistol_fan", "gun_rifle", "gun_shotgun", "gun_gatling"]
	var missing_variants: Array[String] = []
	for kind in variant_kinds:
		var key := "%s#%d" % [kind, ProceduralAudio.SHOT_VARIANT_COUNT]
		var set = ProceduralAudio._variant_cache.get(key)
		if set == null or (set as Array).size() != ProceduralAudio.SHOT_VARIANT_COUNT:
			missing_variants.append(kind)
	_check("all five stereo gunshot variant sets are cached", missing_variants.is_empty(), str(missing_variants))

	var sync_rifle := ProceduralAudio._generate_uncached("gun_rifle")
	_check("prewarmed gun_rifle PCM matches synchronous synthesis",
		ProceduralAudio.generate("gun_rifle").data == sync_rifle.data)
	var cached_variants := ProceduralAudio.generate_variants("gun_shotgun", ProceduralAudio.SHOT_VARIANT_COUNT)
	var expected_variant := ProceduralAudio._layered_gunshot(ProceduralAudio.GUNSHOT_PROFILES["gun_shotgun"], 2)
	_check("prewarmed shotgun variant 2 PCM matches synchronous synthesis",
		cached_variants.size() == ProceduralAudio.SHOT_VARIANT_COUNT and cached_variants[2].data == expected_variant.data)
	_check("prewarmed generate returns the cached instance", ProceduralAudio.generate("gun_rifle") == ProceduralAudio._cache["gun_rifle"])

	var t_lookup := Time.get_ticks_usec()
	for kind in variant_kinds:
		ProceduralAudio.generate_variants(kind, ProceduralAudio.SHOT_VARIANT_COUNT)
	var lookup_ms := (Time.get_ticks_usec() - t_lookup) / 1000.0
	_check("warm gunshot variant lookups are near-instant", lookup_ms < 20.0, "%.2f ms" % lookup_ms)

	# Equipping a weapon must no longer synthesize audio inline.
	var player := preload("res://actors/player/player.tscn").instantiate() as Player
	add_child(player)
	await _frames(1)
	var worst_sync := 0.0
	var worst_id := ""
	for wid in variant_kinds:
		if not WeaponCatalog.is_valid(wid):
			continue
		var spec := WeaponCatalog.get_spec(wid)
		var data := load(spec.data_path) as WeaponData
		if data == null:
			continue
		player.weapon.data = data.duplicate() as WeaponData
		var t1 := Time.get_ticks_usec()
		player.weapon.sync_audio_and_spring_for_data()
		var dt := (Time.get_ticks_usec() - t1) / 1000.0
		if dt > worst_sync:
			worst_sync = dt
			worst_id = wid
	_check("weapon audio sync is warm after prewarm (< 150 ms per gun)",
		worst_sync < 150.0, "worst %s %.1f ms" % [worst_id, worst_sync])
	player.queue_free()
	await _frames(1)

	print("PROCEDURAL AUDIO PREWARM: %d checks, %d failed (prewarm %.0f ms, warm variants %.2f ms, worst gun sync %.1f ms)" % [_checks, _failures, prewarm_ms, lookup_ms, worst_sync])
	get_tree().quit(1 if _failures > 0 else 0)
