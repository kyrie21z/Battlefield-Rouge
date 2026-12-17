extends Node
## Gameplay batches codex discovery + the entry checkpoint so a boon choice
## coalesces into a single synchronous disk write instead of two.
var checks := 0
var failures := 0
var profile := ""

func check(title: String, value: bool) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: " + title)

func _ready() -> void:
	profile = "user://meta_test_save_batch_%d.json" % OS.get_process_id()
	var store := MetaProgressionStore.new()
	store.override_path = profile
	add_child(store)
	var cards := BoonCatalog.all()
	store.begin_save_batch()
	check("batched discovery stays pending without writing yet",
		store.record_discoveries([cards[0]]) and store.codex_save_pending and not FileAccess.file_exists(profile))
	check("end_save_batch flushes pending discovery once",
		store.end_save_batch() and not store.codex_save_pending and FileAccess.file_exists(profile))
	var reload := MetaProgressionStore.new()
	reload.override_path = profile
	add_child(reload)
	check("batched discovery is durable after reload",
		reload.discovered_boons.has(cards[0].id))
	# A write failure inside the batch must keep the pending flag so the next flush retries.
	var blocker := profile + ".blocker"
	var file := FileAccess.open(blocker, FileAccess.WRITE)
	file.store_string("file blocks directory")
	file.close()
	store.override_path = blocker + "/save.json"
	store.begin_save_batch()
	check("batched discovery in failing path still returns true until flush",
		store.record_discoveries([cards[1]]) and store.codex_save_pending)
	check("failed batch flush reports false and keeps pending",
		not store.end_save_batch() and store.codex_save_pending)
	store.override_path = profile
	store.begin_save_batch()
	check("next batch flush persists pending discovery",
		store.end_save_batch() and not store.codex_save_pending)
	reload.load_save()
	check("retried batch discovery survives reload", reload.discovered_boons.has(cards[1].id))
	store.queue_free()
	reload.queue_free()
	for suffix in ["", ".bak", ".tmp", ".blocker"]:
		if FileAccess.file_exists(profile + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(profile + suffix))
	print("SAVE BATCH: %d checks, %d failed" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)
