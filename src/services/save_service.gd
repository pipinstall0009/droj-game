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

	var target_path: String = _slot_path(slot)

	var json_text: String = JSON.stringify(validated, "\t")
	if not use_compression:
		return AtomicFileWriter.write_text(target_path, json_text)

	var raw_bytes: PackedByteArray = json_text.to_utf8_buffer()
	var compressed: PackedByteArray = raw_bytes.compress(FileAccess.COMPRESSION_DEFLATE)
	var header_bytes: PackedByteArray = ZLIB_MAGIC.to_utf8_buffer()
	var len_buf := PackedByteArray()
	len_buf.resize(4)
	len_buf.encode_u32(0, raw_bytes.size())
	var out := PackedByteArray()
	out.append_array(header_bytes)
	out.append_array(len_buf)
	out.append_array(compressed)
	return AtomicFileWriter.write_bytes(target_path, out)


func load_slot(slot: int) -> Dictionary[String, Variant]:
	if not _is_valid_slot(slot):
		return {"error": ERR_INVALID_PARAMETER}
	var target_path: String = _slot_path(slot)

	var read_result: Dictionary = AtomicFileWriter.read_bytes_with_fallback(target_path)
	if not bool(read_result.get("ok", false)):
		return {"error": int(read_result.get("error", ERR_FILE_NOT_FOUND))}
	var raw_bytes: PackedByteArray = read_result["bytes"]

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
		if AtomicFileWriter.file_exists_anywhere(_slot_path(slot)):
			return true
	return false


func _is_valid_slot(slot: int) -> bool:
	return slot >= 0 and slot < MAX_SLOTS


func _resolve_dir() -> String:
	return _override_base_dir.simplify_path() if _override_base_dir != "" else SAVE_DIR


func _slot_path(slot: int) -> String:
	return _resolve_dir().path_join("slot_%d.json" % slot).simplify_path()
