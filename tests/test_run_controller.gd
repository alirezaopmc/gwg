extends TestCase


func test_clock_emits_once_per_interval() -> void:
	var clock: TickClock = TickClock.new()
	clock.interval = 0.1
	var ticks: Array[int] = [0]
	clock.ticked.connect(func() -> void: ticks[0] += 1)

	clock.advance(0.05)
	clock.advance(0.05)
	clock.advance(0.05)
	assert_eq(ticks[0], 1, "3 advances of 0.05s at interval 0.1s")

	clock.reset_accumulator()
	ticks[0] = 0
	clock.advance(0.5)
	assert_eq(ticks[0], 1, "single large advance emits at most 1 tick")
	clock.queue_free()


func test_hitstop_delays_ticks() -> void:
	var clock: TickClock = TickClock.new()
	clock.interval = 0.1
	var ticks: Array[int] = [0]
	clock.ticked.connect(func() -> void: ticks[0] += 1)

	clock.hitstop(0.25)
	clock.advance(0.1)
	clock.advance(0.1)
	assert_eq(ticks[0], 0, "hitstop blocks ticks while active")

	clock.advance(0.1)
	clock.advance(0.1)
	assert_eq(ticks[0], 1, "clock ticks once hitstop expires")
	clock.queue_free()


func test_step_emits_died_and_stops_clock() -> void:
	var clock: TickClock = TickClock.new()
	var ctrl: RunController = RunController.new()
	ctrl.config = TestWorlds.make(1).config
	ctrl.clock = clock
	tree.root.add_child(clock)
	tree.root.add_child(ctrl)

	var died_results: Array[TickResult] = []
	ctrl.died.connect(func(res: TickResult) -> void: died_results.append(res))

	ctrl.start_run(1)
	ctrl.world.snake.reset(Vector2i(ctrl.world.board.size.x - 1, 8), 3, Vector2i.RIGHT)
	ctrl.set_running(true)

	var result: TickResult = ctrl.step()
	assert_true(result.died, "wall collision should kill snake")
	assert_eq(died_results.size(), 1, "died signal emitted once")
	assert_false(clock.running, "clock stops on death")

	_teardown_nodes([ctrl, clock])


func test_stage_clear_emits_and_stops_clock() -> void:
	var clock: TickClock = TickClock.new()
	var ctrl: RunController = RunController.new()
	ctrl.config = TestWorlds.make(1).config
	ctrl.clock = clock
	tree.root.add_child(clock)
	tree.root.add_child(ctrl)

	var cleared_stages: Array[int] = []
	ctrl.stage_cleared.connect(func(stage: int) -> void: cleared_stages.append(stage))

	ctrl.start_run(1)
	var goal: int = ctrl.world.config.goal_for(ctrl.world.run.stage)
	ctrl.world.run.food_eaten = goal - 1
	TestWorlds.place_food(ctrl.world, ctrl.world.snake.head() + Vector2i.RIGHT)
	ctrl.set_running(true)

	var result: TickResult = ctrl.step()
	assert_true(result.stage_cleared, "eating goal food clears stage")
	assert_eq(cleared_stages, [1], "stage_cleared emitted with stage 1")
	assert_false(clock.running, "clock stops on stage clear")

	_teardown_nodes([ctrl, clock])


func _teardown_nodes(nodes: Array[Node]) -> void:
	for node: Node in nodes:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()
