extends TestCase


func test_reset_lays_body_behind_head() -> void:
	var s: SnakeState = SnakeState.new(Vector2i(15, 8), 3, Vector2i.RIGHT)
	assert_eq(s.body, [Vector2i(15, 8), Vector2i(14, 8), Vector2i(13, 8)])


func test_two_turns_in_one_tick_apply_on_consecutive_ticks() -> void:
	var s: SnakeState = SnakeState.new(Vector2i(5, 5), 3, Vector2i.RIGHT)
	assert_true(s.queue_turn(Vector2i.UP))
	assert_true(s.queue_turn(Vector2i.LEFT))
	s.pop_turn()
	assert_eq(s.direction, Vector2i.UP)
	s.pop_turn()
	assert_eq(s.direction, Vector2i.LEFT)


func test_reversal_and_third_turn_rejected() -> void:
	var s: SnakeState = SnakeState.new(Vector2i(5, 5), 3, Vector2i.RIGHT)
	assert_false(s.queue_turn(Vector2i.LEFT))
	assert_true(s.queue_turn(Vector2i.UP))
	assert_true(s.queue_turn(Vector2i.RIGHT))
	assert_false(s.queue_turn(Vector2i.DOWN))


func test_advance_grows_only_with_pending_growth() -> void:
	var s: SnakeState = SnakeState.new(Vector2i(5, 5), 3, Vector2i.RIGHT)
	s.advance(Vector2i(6, 5))
	assert_eq(s.body.size(), 3)
	s.pending_growth = 1
	s.advance(Vector2i(7, 5))
	assert_eq(s.body.size(), 4)
	assert_eq(s.pending_growth, 0)


func test_occupies_can_ignore_tail() -> void:
	var s: SnakeState = SnakeState.new(Vector2i(5, 5), 3, Vector2i.RIGHT)
	assert_true(s.occupies(Vector2i(3, 5), false))
	assert_false(s.occupies(Vector2i(3, 5), true))
