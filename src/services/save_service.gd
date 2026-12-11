extends Node
## Атомарный сервис сохранений (Autoload: SaveService).
## Реализует схему v2, защиту от обхода путей, опциональное Zlib-сжатие и откат при ошибке переименования.

const SAVE_DIR: String = "user://saves"
const MAX_SLOTS: int = 3
const ZLIB_MAGIC: String = "DROJZLIB:"

var _override_base_dir: String = ""


func set_base_dir_for_tests(path: String) -> void:
	_override_base_dir = path


func save_slot(slot: int, payload: Dictionary[String, Variant], use_compression: bool = false) -> Error:
	if not _is_valid_slot(slot):
		Log.error(&"SaveService", "Invalid save slot: %d" % slot)
		return ERR_INVALID_PARAMETER

	var validated: Dictionary[String, Variant] = SaveSchema.validate_and_migrate(payload)
	var schema_err: int = int(validated.get("error", ERR_INVALID_DATA))
	if schema_err != OK:
		Log.error(&"SaveService", "Payload failed schema validation: %d" % schema_err)
		return schema_err as Error

	var dir_path: String = _resolve_dir()
	var dir_err: Error = DirAccess.make_dir_recursive_absolute(dir_path)
	if dir_err != OK:
		return dir_err

	var target_path: String = _slot_path(slot)
	var tmp_path: String = target_path + ".tmp"
	var bak_path: String = target_path + ".bak"

	var json_text: String = JSON.stringify(validated, "\t")
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()

	if use_compression:
		var raw_bytes: PackedByteArray = json_text.to_utf8_buffer()
		var compressed: PackedByteArray = raw_bytes.compress(FileAccess.COMPRESSION_DEFLATE)
		var header_bytes: PackedByteArray = ZLIB_MAGIC.to_utf8_buffer()
		var len_buf := PackedByteArray()
		len_buf.resize(4)
		len_buf.encode_u32(0, raw_bytes.size())
		file.store_buffer(header_bytes)
		file.store_buffer(len_buf)
		file.store_buffer(compressed)
	else:
		file.store_string(json_text)

	file.flush()
	file.close()

	return _atomic_replace(tmp_path, target_path, bak_path)


func load_slot(slot: int) -> Dictionary[String, Variant]:
	if not _is_valid_slot(slot):
		return {"error": ERR_INVALID_PARAMETER}
	var target_path: String = _slot_path(slot)
	if not FileAccess.file_exists(target_path):
		return {"error": ERR_FILE_NOT_FOUND}

	var file: FileAccess = FileAccess.open(target_path, FileAccess.READ)
	if file == null:
		return {"error": FileAccess.get_open_error()}
	var raw_bytes: PackedByteArray = file.get_buffer(file.get_length())
	file.close()

	var raw_text: String = ""
	var magic_bytes: PackedByteArray = ZLIB_MAGIC.to_utf8_buffer()
	if raw_bytes.size() > magic_bytes.size() + 4 and raw_bytes.slice(0, magic_bytes.size()) == magic_bytes:
		var uncompressed_size: int = int(raw_bytes.decode_u32(magic_bytes.size()))
		if uncompressed_size <= 0 or uncompressed_size > 16 * 1024 * 1024:
			Log.warn(&"SaveService", "Invalid Zlib size header in slot %d" % slot)
			return {"error": ERR_INVALID_DATA}
		var compressed_payload: PackedByteArray = raw_bytes.slice(magic_bytes.size() + 4)
		var decompressed: PackedByteArray = compressed_payload.decompress(uncompressed_size, FileAccess.COMPRESSION_DEFLATE)
		if decompressed.is_empty():
			Log.warn(&"SaveService", "Failed Zlib decompression in slot %d" % slot)
			return {"error": ERR_FILE_CORRUPT}
		raw_text = decompressed.get_string_from_utf8()
	else:
		raw_text = raw_bytes.get_string_from_utf8()

	var json := JSON.new()
	if json.parse(raw_text) != OK:
		Log.warn(&"SaveService", "Corrupted JSON in slot %d" % slot)
		return {"error": ERR_PARSE_ERROR}
	return SaveSchema.validate_and_migrate(json.data)


## Возвращает краткую сводку по слоту для меню загрузки.
func get_slot_summary(slot: int) -> Dictionary[String, Variant]:
	var data: Dictionary[String, Variant] = load_slot(slot)
	if int(data.get("error", ERR_INVALID_DATA)) != OK:
		return {"exists": false}
	return {
		"exists": true,
		"playtime_sec": float(data["playtime_sec"]),
		"cleared": int(data["targets_cleared"]),
		"total": int(data["total_targets"]),
	}


func has_any_save() -> bool:
	for slot: int in range(MAX_SLOTS):
		if FileAccess.file_exists(_slot_path(slot)):
			return true
	return false


func _atomic_replace(tmp_path: String, target_path: String, bak_path: String) -> Error:
	var had_backup: bool = false
	if FileAccess.file_exists(target_path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(bak_path)
		var bak_err: Error = DirAccess.rename_absolute(target_path, bak_path)
		if bak_err != OK:
			DirAccess.remove_absolute(tmp_path)
			return bak_err
		had_backup = true

	var rename_err: Error = DirAccess.rename_absolute(tmp_path, target_path)
	if rename_err != OK:
		if had_backup and FileAccess.file_exists(bak_path):
			DirAccess.rename_absolute(bak_path, target_path)
		DirAccess.remove_absolute(tmp_path)
		return rename_err
	return OK


func _is_valid_slot(slot: int) -> bool:
	return slot >= 0 and slot < MAX_SLOTS


func _resolve_dir() -> String:
	return _override_base_dir.simplify_path() if _override_base_dir != "" else SAVE_DIR


func _slot_path(slot: int) -> String:
	return _resolve_dir().path_join("slot_%d.json" % slot).simplify_path()
