extends TestCase
## Self-tests for the headless test framework.


func test_assert_eq_records_mismatch() -> void:
	var probe: TestCase = TestCase.new()
	probe.assert_eq(1, 2, "probe")
	assert_eq(probe.failures.size(), 1)


func test_assert_true_passes() -> void:
	var probe: TestCase = TestCase.new()
	probe.assert_true(true)
	assert_eq(probe.failures.size(), 0)
