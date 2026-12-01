extends TestCase


func test_interpolates_corners_and_head_tail_smoothly() -> void:
	var snake: SnakeState = SnakeState.new(Vector2i(5, 5), 3, Vector2i.RIGHT)
	var view: SnakeView = SnakeView.new()
	view.setup(snake, Palette.new())

	# Turn up to (5, 4) -> prev = [(5,5),(4,5),(3,5)], curr = [(5,4),(5,5),(4,5)]
	snake.queue_turn(Vector2i.UP)
	snake.pop_turn()
	snake.advance(Vector2i(5, 4))
	view.advance_to_current()

	var runs_half: Array[PackedVector2Array] = view.compute_path_runs(0.5)
	assert_eq(runs_half.size(), 1, "normal turn stays one contiguous ribbon")
	var pts: PackedVector2Array = runs_half[0]
	assert_eq(pts.size(), 4, "tail_mid, corner(4,5), corner(5,5), head_mid")
	assert_true(pts[0].is_equal_approx(BoardLayout.cell_center(Vector2i(3, 5)).lerp(BoardLayout.cell_center(Vector2i(4, 5)), 0.5)))
	assert_true(pts[1].is_equal_approx(BoardLayout.cell_center(Vector2i(4, 5))), "interior bend stays anchored")
	assert_true(pts[2].is_equal_approx(BoardLayout.cell_center(Vector2i(5, 5))), "neck corner stays anchored")
	assert_true(pts[3].is_equal_approx(BoardLayout.cell_center(Vector2i(5, 5)).lerp(BoardLayout.cell_center(Vector2i(5, 4)), 0.5)))
	view.queue_free()


func test_growth_anchors_tail_while_head_advances() -> void:
	var snake: SnakeState = SnakeState.new(Vector2i(5, 5), 3, Vector2i.RIGHT)
	var view: SnakeView = SnakeView.new()
	view.setup(snake, Palette.new())

	snake.pending_growth = 1
	snake.advance(Vector2i(6, 5))
	view.advance_to_current()

	var runs_half: Array[PackedVector2Array] = view.compute_path_runs(0.5)
	assert_eq(runs_half.size(), 1)
	var pts: PackedVector2Array = runs_half[0]
	assert_true(pts[0].is_equal_approx(BoardLayout.cell_center(Vector2i(3, 5))), "tail remains anchored during growth")
	assert_true(pts[pts.size() - 1].is_equal_approx(BoardLayout.cell_center(Vector2i(5, 5)).lerp(BoardLayout.cell_center(Vector2i(6, 5)), 0.5)))
	view.queue_free()


func test_wraparound_splits_ribbon_without_cross_board_line() -> void:
	var snake: SnakeState = SnakeState.new(Vector2i(29, 8), 3, Vector2i.RIGHT)
	var view: SnakeView = SnakeView.new()
	view.setup(snake, Palette.new())

	snake.advance(Vector2i(0, 8))
	view.advance_to_current()

	var runs_late: Array[PackedVector2Array] = view.compute_path_runs(0.75)
	assert_eq(runs_late.size(), 2, "wraparound splits into exit and entry runs")
	for run: PackedVector2Array in runs_late:
		for i: int in range(1, run.size()):
			assert_true(run[i - 1].distance_to(run[i]) <= BoardLayout.CELL_SIZE * 1.5, "no cross-board jump")
	view.queue_free()


func test_clock_progress_reports_normalized_fraction() -> void:
	var clock: TickClock = TickClock.new()
	clock.interval = 0.1
	assert_approx(clock.progress(), 0.0)
	clock.advance(0.05)
	assert_approx(clock.progress(), 0.5)
	clock.advance(0.05)
	assert_approx(clock.progress(), 0.0)
	clock.queue_free()
