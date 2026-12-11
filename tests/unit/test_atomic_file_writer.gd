class_name TestAtomicFileWriter
extends GdUnitTestSuite
## Юнит-тесты атомарной записи (без autoload: AtomicFileWriter — чистый RefCounted).
## Миграция сейвов покрыта отдельно: tests/unit/test_save_and_mod_security.gd.

const BASE_DIR: String = "user://gdunit_atomic/"

var _dir: String = ""


func before_test() -> void:
	_dir = BASE_DIR + "t%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)


func after_test() -> void:
	_remove_tree(_dir)


func test_write_creates_file_and_content() -> void:
	var path: String = _dir + "a.json"
	assert_int(AtomicFileWriter.write_text(path, '{"v":1}')).is_equal(OK)
	assert_bool(FileAccess.file_exists(path)).is_true()
	var read: Dictionary = AtomicFileWriter.read_text_with_fallback(path)
	assert_bool(bool(read["ok"])).is_true()
	assert_str(String(read["text"])).is_equal('{"v":1}')


func test_overwrite_creates_bak_with_previous() -> void:
	var path: String = _dir + "a.json"
	AtomicFileWriter.write_text(path, "v1")
	AtomicFileWriter.write_text(path, "v2")
	assert_bool(FileAccess.file_exists(path + ".bak")).is_true()
	assert_str(FileAccess.get_file_as_string(path + ".bak")).is_equal("v1")
	assert_str(FileAccess.get_file_as_string(path)).is_equal("v2")


func test_fallback_when_main_empty() -> void:
	var path: String = _dir + "a.json"
	AtomicFileWriter.write_text(path, "v1")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("")
	file.close()
	var read: Dictionary = AtomicFileWriter.read_text_with_fallback(path)
	assert_bool(bool(read["ok"])).is_true()
	assert_str(String(read["text"])).is_equal("v1")
	assert_str(String(read["source"])).is_equal(path + ".bak")


func test_fallback_when_main_missing() -> void:
	var path: String = _dir + "a.json"
	AtomicFileWriter.write_text(path, "v1")
	DirAccess.remove_absolute(path)
	var read: Dictionary = AtomicFileWriter.read_text_with_fallback(path)
	assert_bool(bool(read["ok"])).is_true()
	assert_str(String(read["text"])).is_equal("v1")


func test_missing_both_returns_error() -> void:
	var read: Dictionary = AtomicFileWriter.read_text_with_fallback(_dir + "nope.json")
	assert_bool(bool(read["ok"])).is_false()
	assert_int(int(read["error"])).is_equal(ERR_FILE_NOT_FOUND)


func test_invalid_parent_returns_error() -> void:
	var blocker: String = _dir + "blocker"
	AtomicFileWriter.write_text(blocker, "x")
	assert_int(AtomicFileWriter.write_text(blocker + "/child.json", "y")).is_not_equal(OK)


func test_file_exists_anywhere_sees_bak() -> void:
	var path: String = _dir + "a.json"
	AtomicFileWriter.write_text(path, "v1")
	DirAccess.remove_absolute(path)
	assert_bool(AtomicFileWriter.file_exists_anywhere(path)).is_true()


func test_write_bytes_roundtrip() -> void:
	var path: String = _dir + "b.bin"
	var payload: PackedByteArray = PackedByteArray([1, 2, 3, 255])
	assert_int(AtomicFileWriter.write_bytes(path, payload)).is_equal(OK)
	var read: Dictionary = AtomicFileWriter.read_bytes_with_fallback(path)
	assert_bool(bool(read["ok"])).is_true()
	assert_bool((read["bytes"] as PackedByteArray) == payload).is_true()


func _remove_tree(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if dir.current_is_dir():
			_remove_tree(path + entry + "/")
		else:
			DirAccess.remove_absolute(path + entry)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)
