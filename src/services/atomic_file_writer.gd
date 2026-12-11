class_name AtomicFileWriter
extends RefCounted
## Единственная точка ответственности за атомарную запись файлов.
## Схема: содержимое пишется в <path>.tmp, старый <path> уезжает в <path>.bak,
## затем tmp переименовывается в <path>. При сбое переименования старый файл
## восстанавливается из .bak, поэтому сохранение не теряется.
## Чтение умеет откатываться на .bak, если основной файл отсутствует или пуст.

const TMP_SUFFIX: String = ".tmp"
const BAK_SUFFIX: String = ".bak"


static func write_text(path: String, content: String) -> Error:
	return _write_raw(path, content.to_utf8_buffer())


static func write_bytes(path: String, content: PackedByteArray) -> Error:
	return _write_raw(path, content)


## Возвращает {"ok": bool, "text": String, "source": String} либо {"ok": false, "error": int}.
static func read_text_with_fallback(path: String) -> Dictionary:
	var raw: Dictionary = read_bytes_with_fallback(path)
	if not bool(raw.get("ok", false)):
		return raw
	var bytes: PackedByteArray = raw["bytes"]
	return {"ok": true, "text": bytes.get_string_from_utf8(), "source": raw["source"]}


## Возвращает {"ok": bool, "bytes": PackedByteArray, "source": String} либо {"ok": false, "error": int}.
static func read_bytes_with_fallback(path: String) -> Dictionary:
	var candidates: Array[String] = [path, path + BAK_SUFFIX]
	for src: String in candidates:
		if not FileAccess.file_exists(src):
			continue
		var file: FileAccess = FileAccess.open(src, FileAccess.READ)
		if file == null:
			continue
		var bytes: PackedByteArray = file.get_buffer(file.get_length())
		file.close()
		if not bytes.is_empty():
			return {"ok": true, "bytes": bytes, "source": src}
	return {"ok": false, "error": ERR_FILE_NOT_FOUND}


static func file_exists_anywhere(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + BAK_SUFFIX)


static func _write_raw(path: String, content: PackedByteArray) -> Error:
	var dir_err: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if dir_err != OK:
		return dir_err

	var tmp_path: String = path + TMP_SUFFIX
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(content)
	file.flush()
	file.close()

	return _finalize_from_tmp(path)


## Переименовывает <path>.tmp в <path>, предварительно убрав устаревший .bak.
static func _finalize_from_tmp(path: String) -> Error:
	var tmp_path: String = path + TMP_SUFFIX
	var bak_path: String = path + BAK_SUFFIX
	var had_backup: bool = false

	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak_path):
			var rm_err: Error = DirAccess.remove_absolute(bak_path)
			if rm_err != OK:
				DirAccess.remove_absolute(tmp_path)
				return rm_err
		var bak_err: Error = DirAccess.rename_absolute(path, bak_path)
		if bak_err != OK:
			DirAccess.remove_absolute(tmp_path)
			return bak_err
		had_backup = true

	var rename_err: Error = DirAccess.rename_absolute(tmp_path, path)
	if rename_err != OK:
		if had_backup and FileAccess.file_exists(bak_path):
			DirAccess.rename_absolute(bak_path, path)
		DirAccess.remove_absolute(tmp_path)
		return rename_err
	return OK
