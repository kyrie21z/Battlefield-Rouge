class_name ShowcasePresetStore
extends RefCounted
## Isolated JSON persistence for user-saved showcase presets.
## Strictly writes only to `user://showcase_presets.json` (or test override path)
## and never touches formal 3-slot MetaSaveSlots files.

const DEFAULT_PATH := "user://showcase_presets.json"
const SCHEMA_VERSION := 1

var store_path: String = DEFAULT_PATH


func load_all() -> Array[Dictionary]:
	var data := _read_root()
	var raw_list: Variant = data.get("presets", [])
	var out: Array[Dictionary] = []
	if not (raw_list is Array):
		return out
	for item in raw_list:
		if not (item is Dictionary):
			continue
		var row := item as Dictionary
		var pname := str(row.get("name", "")).strip_edges()
		var raw_cfg: Variant = row.get("config", null)
		if pname.is_empty() or not (raw_cfg is Dictionary):
			continue
		var cfg := ShowcaseConfig.from_dict(raw_cfg)
		out.append({
			"name": pname,
			"config": cfg.to_dict(),
		})
	return out


func get_preset(preset_name: String) -> ShowcaseConfig:
	var target := preset_name.strip_edges()
	if target.is_empty():
		return null
	for row in load_all():
		if str(row.get("name", "")) == target:
			var cfg := ShowcaseConfig.from_dict(row.get("config", {}))
			cfg.active = true
			return cfg
	return null


func save_preset(preset_name: String, config: ShowcaseConfig) -> Dictionary:
	var clean_name := preset_name.strip_edges()
	if clean_name.is_empty():
		return {"ok": false, "error": "请输入方案名称"}
	if clean_name.length() > 48:
		clean_name = clean_name.substr(0, 48)
	var rows := load_all()
	var serialized := config.to_dict()
	var replaced := false
	for i in rows.size():
		if str(rows[i].get("name", "")) == clean_name:
			rows[i] = {"name": clean_name, "config": serialized}
			replaced = true
			break
	if not replaced:
		rows.append({"name": clean_name, "config": serialized})
	if not _write_root({"schema_version": SCHEMA_VERSION, "presets": rows}):
		return {"ok": false, "error": "写入方案文件失败：" + store_path}
	return {"ok": true, "replaced": replaced, "name": clean_name, "error": ""}


func delete_preset(preset_name: String) -> bool:
	var target := preset_name.strip_edges()
	if target.is_empty():
		return false
	var rows := load_all()
	var kept: Array[Dictionary] = []
	var removed := false
	for row in rows:
		if str(row.get("name", "")) == target:
			removed = true
		else:
			kept.append(row)
	if not removed:
		return false
	return _write_root({"schema_version": SCHEMA_VERSION, "presets": kept})


func _read_root() -> Dictionary:
	if not FileAccess.file_exists(store_path):
		return {"schema_version": SCHEMA_VERSION, "presets": []}
	var file := FileAccess.open(store_path, FileAccess.READ)
	if file == null:
		return {"schema_version": SCHEMA_VERSION, "presets": []}
	var text := file.get_as_text()
	file.close()
	var parser := JSON.new()
	if parser.parse(text) != OK or not (parser.data is Dictionary):
		return {"schema_version": SCHEMA_VERSION, "presets": []}
	return parser.data as Dictionary


func _write_root(payload: Dictionary) -> bool:
	var absolute := ProjectSettings.globalize_path(store_path)
	var base_dir := absolute.get_base_dir()
	if not base_dir.is_empty() and DirAccess.make_dir_recursive_absolute(base_dir) != OK:
		return false
	var tmp_path := store_path + ".tmp"
	var tmp_abs := ProjectSettings.globalize_path(tmp_path)
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "  ", true))
	file.flush()
	file.close()
	if DirAccess.rename_absolute(tmp_abs, absolute) != OK:
		# Fallback direct write if cross-filesystem rename fails.
		var direct := FileAccess.open(store_path, FileAccess.WRITE)
		if direct == null:
			return false
		direct.store_string(JSON.stringify(payload, "  ", true))
		direct.flush()
		direct.close()
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(tmp_abs)
	return true
