class_name ModSandboxLoader
extends RefCounted
## Изолированный загрузчик пользовательских модов:
## принимает ТОЛЬКО JSON-манифесты и таблицы баланса из user://mods/,
## блокирует обход путей (../), запрещает загрузку .tres/.scn из недоверенных путей
## и валидирует схему перед применением.

const MODS_ROOT: String = "user://mods"
const SUPPORTED_MOD_SCHEMA_VERSION: int = 1


static func is_safe_relative_path(rel_path: String) -> bool:
	if rel_path.is_empty():
		return false
	if rel_path.begins_with("/") or rel_path.begins_with("\\") or rel_path.contains(":"):
		return false
	var cleaned: String = rel_path.replace("\\", "/").simplify_path()
	if cleaned.begins_with("..") or cleaned.contains("/../") or cleaned == ".":
		return false
	if cleaned.ends_with(".tres") or cleaned.ends_with(".res") or cleaned.ends_with(".tscn") or cleaned.ends_with(".gd"):
		return false
	return true


static func parse_and_validate_manifest(raw_json: String) -> Dictionary[String, Variant]:
	var json := JSON.new()
	if json.parse(raw_json) != OK:
		return {"ok": false, "error": "JSON parse failed at line %d" % json.get_error_line()}

	if not (json.data is Dictionary):
		return {"ok": false, "error": "Manifest root must be a JSON object"}

	var data: Dictionary = json.data
	var schema_ver: int = int(data.get("schema_version", 0))
	if schema_ver <= 0 or schema_ver > SUPPORTED_MOD_SCHEMA_VERSION:
		return {"ok": false, "error": "Unsupported mod schema_version: %d" % schema_ver}

	var mod_id: String = str(data.get("mod_id", "")).strip_edges()
	var title: String = str(data.get("title", "")).strip_edges()
	if mod_id.is_empty() or title.is_empty():
		return {"ok": false, "error": "mod_id and title are required"}

	var entries_raw: Variant = data.get("data_files", [])
	if not (entries_raw is Array):
		return {"ok": false, "error": "data_files must be an Array"}

	var validated_files: Array[String] = []
	for item: Variant in (entries_raw as Array):
		var rel: String = str(item)
		if not is_safe_relative_path(rel) or not rel.ends_with(".json"):
			return {"ok": false, "error": "Unsafe or non-JSON mod file path: %s" % rel}
		validated_files.append(rel.simplify_path())

	return {
		"ok": true,
		"mod_id": mod_id,
		"title": title,
		"schema_version": schema_ver,
		"data_files": validated_files,
	}


static func load_manifest_from_disk(mod_folder_name: String, base_dir: String = MODS_ROOT) -> Dictionary[String, Variant]:
	if not is_safe_relative_path(mod_folder_name):
		return {"ok": false, "error": "Invalid mod folder name"}

	var manifest_path: String = base_dir.simplify_path().path_join(mod_folder_name).path_join("manifest.json").simplify_path()
	if not FileAccess.file_exists(manifest_path):
		return {"ok": false, "error": "Manifest not found: %s" % manifest_path}

	var file: FileAccess = FileAccess.open(manifest_path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Cannot open manifest: %d" % FileAccess.get_open_error()}
	var raw_text: String = file.get_as_text()
	file.close()
	return parse_and_validate_manifest(raw_text)
