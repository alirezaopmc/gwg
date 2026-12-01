class_name TestCase
extends RefCounted
## Base class for headless GDScript unit and integration tests.

var tree: SceneTree = null
var failures: PackedStringArray = PackedStringArray()


## Lifecycle hook called before each test method.
func before_each() -> void:
	pass


## Asserts that `actual` equals `expected`, comparing arrays element-wise recursively.
func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if not _values_equal(actual, expected):
		_record_failure("expected %s, got %s" % [str(expected), str(actual)], msg)


## Asserts that `cond` is true.
func assert_true(cond: bool, msg: String = "") -> void:
	if not cond:
		_record_failure("expected true, got false", msg)


## Asserts that `cond` is false.
func assert_false(cond: bool, msg: String = "") -> void:
	if cond:
		_record_failure("expected false, got true", msg)


## Asserts that `actual` is within `eps` of `expected`.
func assert_approx(actual: float, expected: float, eps: float = 0.0001, msg: String = "") -> void:
	if is_nan(actual) or is_nan(expected) or absf(actual - expected) > eps:
		_record_failure("expected %s (±%s), got %s" % [str(expected), str(eps), str(actual)], msg)


func _record_failure(detail: String, msg: String) -> void:
	if msg.is_empty():
		failures.append(detail)
	else:
		failures.append("%s: %s" % [msg, detail])


func _values_equal(actual: Variant, expected: Variant) -> bool:
	if _is_array_like(actual) and _is_array_like(expected):
		var a: Array = _to_untyped_array(actual)
		var b: Array = _to_untyped_array(expected)
		if a.size() != b.size():
			return false
		for i: int in range(a.size()):
			var elem_a: Variant = a[i]
			var elem_b: Variant = b[i]
			if not _values_equal(elem_a, elem_b):
				return false
		return true
	if _is_array_like(actual) or _is_array_like(expected):
		return false
	return actual == expected


func _is_array_like(value: Variant) -> bool:
	var t: int = typeof(value)
	return (
		t == TYPE_ARRAY
		or t == TYPE_PACKED_BYTE_ARRAY
		or t == TYPE_PACKED_INT32_ARRAY
		or t == TYPE_PACKED_INT64_ARRAY
		or t == TYPE_PACKED_FLOAT32_ARRAY
		or t == TYPE_PACKED_FLOAT64_ARRAY
		or t == TYPE_PACKED_STRING_ARRAY
		or t == TYPE_PACKED_VECTOR2_ARRAY
		or t == TYPE_PACKED_VECTOR3_ARRAY
		or t == TYPE_PACKED_COLOR_ARRAY
		or t == TYPE_PACKED_VECTOR4_ARRAY
	)


func _to_untyped_array(value: Variant) -> Array:
	match typeof(value):
		TYPE_ARRAY:
			return value as Array
		TYPE_PACKED_BYTE_ARRAY:
			return Array(value as PackedByteArray)
		TYPE_PACKED_INT32_ARRAY:
			return Array(value as PackedInt32Array)
		TYPE_PACKED_INT64_ARRAY:
			return Array(value as PackedInt64Array)
		TYPE_PACKED_FLOAT32_ARRAY:
			return Array(value as PackedFloat32Array)
		TYPE_PACKED_FLOAT64_ARRAY:
			return Array(value as PackedFloat64Array)
		TYPE_PACKED_STRING_ARRAY:
			return Array(value as PackedStringArray)
		TYPE_PACKED_VECTOR2_ARRAY:
			return Array(value as PackedVector2Array)
		TYPE_PACKED_VECTOR3_ARRAY:
			return Array(value as PackedVector3Array)
		TYPE_PACKED_COLOR_ARRAY:
			return Array(value as PackedColorArray)
		TYPE_PACKED_VECTOR4_ARRAY:
			return Array(value as PackedVector4Array)
	return []
