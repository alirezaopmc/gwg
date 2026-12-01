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


func test_wraparound_extends_runs_flush_to_board_borders() -> void:
	var board_size: Vector2i = Vector2i(30, 16)
	var rect: Rect2 = BoardLayout.board_rect(board_size)
	var snake: SnakeState = SnakeState.new(Vector2i(29, 8), 3, Vector2i.RIGHT)
	var view: SnakeView = SnakeView.new()
	view.setup(snake, Palette.new(), null, board_size)

	snake.advance(Vector2i(0, 8))
	view.advance_to_current()

	var runs_late: Array[PackedVector2Array] = view.compute_path_runs(0.75)
	assert_eq(runs_late.size(), 2, "wraparound splits into exit and entry runs")
	var exit_run: PackedVector2Array = runs_late[0]
	var entry_run: PackedVector2Array = runs_late[1]
	assert_approx(exit_run[exit_run.size() - 1].x, rect.end.x, 0.01, "exit run reaches right border")
	assert_approx(entry_run[0].x, rect.position.x, 0.01, "entry run starts at left border")
	view.queue_free()


func test_peek_turn_reads_without_consuming() -> void:
	var snake: SnakeState = SnakeState.new(Vector2i(5, 5), 3, Vector2i.RIGHT)
	assert_eq(snake.peek_turn(), Vector2i.ZERO)
	snake.queue_turn(Vector2i.UP)
	snake.queue_turn(Vector2i.LEFT)
	assert_eq(snake.peek_turn(), Vector2i.UP)
	assert_eq(snake.peek_turn(), Vector2i.UP)
	snake.pop_turn()
	assert_eq(snake.peek_turn(), Vector2i.LEFT)


func test_swipe_input_steers_continuously_and_detects_tap() -> void:
	var swipe: SwipeInput = SwipeInput.new()
	tree.root.add_child(swipe)
	var swipes: Array[Vector2i] = []
	var taps: Array[int] = [0]
	swipe.swiped.connect(func(d: Vector2i) -> void: swipes.append(d))
	swipe.tapped.connect(func() -> void: taps[0] += 1)

	var down: InputEventScreenTouch = InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = Vector2(100.0, 100.0)
	swipe._unhandled_input(down)

	var drag1: InputEventScreenDrag = InputEventScreenDrag.new()
	drag1.index = 0
	drag1.position = Vector2(135.0, 102.0)
	swipe._unhandled_input(drag1)

	var drag2: InputEventScreenDrag = InputEventScreenDrag.new()
	drag2.index = 0
	drag2.position = Vector2(136.0, 65.0)
	swipe._unhandled_input(drag2)

	var up: InputEventScreenTouch = InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = Vector2(136.0, 65.0)
	swipe._unhandled_input(up)

	assert_eq(swipes, [Vector2i.RIGHT, Vector2i.UP], "continuous drag triggers consecutive turns")
	assert_eq(taps[0], 0, "dragged touch does not emit tap")

	# Short press/release emits tap
	down.position = Vector2(200.0, 200.0)
	swipe._unhandled_input(down)
	up.position = Vector2(204.0, 202.0)
	swipe._unhandled_input(up)
	assert_eq(taps[0], 1, "short touch emits tap")

	# Resetting mid-touch suppresses stale release tap and clears active touch
	swipe._unhandled_input(down)
	swipe.reset()
	swipe._unhandled_input(up)
	assert_eq(taps[0], 1, "reset mid-touch suppresses stale release tap")

	swipe.get_parent().remove_child(swipe)
	swipe.queue_free()
