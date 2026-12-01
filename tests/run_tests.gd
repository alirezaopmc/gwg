extends SceneTree
## Headless test runner for `res://tests/test_*.gd` suites.

const TESTS_DIR: String = "res://tests"
const TEST_FILE_PREFIX: String = "test_"
const TEST_FILE_SUFFIX: String = ".gd"
const TEST_METHOD_PREFIX: String = "test_"
const FILTER_ARG_PREFIX: String = "--filter="


func _initialize() -> void:
	_run_all()


func _run_all() -> void:
	var filter: String = _parse_filter()
	var files: PackedStringArray = _discover_test_files()
	var passed: int = 0
	var failed: int = 0

	for file_name: String in files:
		var counts: Vector2i = await _run_suite(file_name, filter)
		passed += counts.x
		failed += counts.y

	print("%d passed, %d failed" % [passed, failed])
	var exit_code: int = 1 if failed > 0 else 0
	quit(exit_code)


func _parse_filter() -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with(FILTER_ARG_PREFIX):
			return arg.substr(FILTER_ARG_PREFIX.length())
	return ""


func _discover_test_files() -> PackedStringArray:
	var files: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(TESTS_DIR)
	if dir == null:
		push_error("Failed to open test directory: %s" % TESTS_DIR)
		return files

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir() and _is_test_file(entry):
			files.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()

	files.sort()
	return files


func _is_test_file(file_name: String) -> bool:
	return file_name.begins_with(TEST_FILE_PREFIX) and file_name.ends_with(TEST_FILE_SUFFIX)


func _run_suite(file_name: String, filter: String) -> Vector2i:
	var path: String = "%s/%s" % [TESTS_DIR, file_name]
	var loaded: Resource = load(path)
	var gd_script: GDScript = loaded as GDScript
	if gd_script == null:
		print("FAIL %s — could not load GDScript" % file_name)
		return Vector2i(0, 1)

	var raw_instance: Variant = gd_script.new()
	var instance: TestCase = raw_instance as TestCase
	if instance == null:
		print("FAIL %s — script does not extend TestCase" % file_name)
		return Vector2i(0, 1)

	instance.tree = self
	var methods: PackedStringArray = _collect_test_methods(instance, file_name, filter)
	var passed: int = 0
	var failed: int = 0

	for method_name: String in methods:
		var ok: bool = await _run_test_method(instance, file_name, method_name)
		if ok:
			passed += 1
		else:
			failed += 1

	return Vector2i(passed, failed)


func _collect_test_methods(instance: TestCase, file_name: String, filter: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var method_list: Array[Dictionary] = instance.get_method_list()
	for method_info: Dictionary in method_list:
		var raw_name: Variant = method_info.get("name", "")
		var method_name: String = str(raw_name)
		if not method_name.begins_with(TEST_METHOD_PREFIX):
			continue
		if not _matches_filter(file_name, method_name, filter):
			continue
		if not result.has(method_name):
			result.append(method_name)
	return result


func _matches_filter(file_name: String, method_name: String, filter: String) -> bool:
	if filter.is_empty():
		return true
	return file_name.contains(filter) or method_name.contains(filter)


func _run_test_method(instance: TestCase, file_name: String, method_name: String) -> bool:
	instance.failures = PackedStringArray()
	instance.before_each()
	await instance.call(StringName(method_name))

	if instance.failures.is_empty():
		print("PASS %s::%s" % [file_name, method_name])
		return true

	print("FAIL %s::%s — %s" % [file_name, method_name, "; ".join(instance.failures)])
	return false
