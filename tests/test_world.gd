extends TestCase


func test_config_curves() -> void:
	var config: RunConfig = RunConfig.new()
	assert_eq(config.goal_for(1), 5)
	assert_eq(config.goal_for(3), 9)
	assert_approx(config.interval_for(1), 0.15)
	assert_approx(config.interval_for(30), 0.06)
	assert_eq(config.obstacles_for(1), 0)
	assert_eq(config.start_cell(), Vector2i(15, 8))


func test_start_stage_resets_snake_and_spawns_food() -> void:
	var world: World = TestWorlds.make(1)
	world.start_run()
	world.start_stage()

	assert_eq(world.run.stage, 1)
	assert_eq(world.snake.body, [Vector2i(15, 8), Vector2i(14, 8), Vector2i(13, 8)])
	assert_eq(world.snake.direction, Vector2i.RIGHT)
	assert_eq(world.board.items.size(), 1)
	assert_true(world.regular_food != null)
	assert_eq(world.board.item_at(world.regular_food.cell), world.regular_food)


func test_obstacles_avoid_start_area() -> void:
	for seed_val: int in range(1, 21):
		var world: World = TestWorlds.make(seed_val)
		world.start_run()
		world.run.stage = 5
		world.start_stage()

		var ahead: Array[Vector2i] = [
			world.snake.head() + Vector2i.RIGHT,
			world.snake.head() + Vector2i.RIGHT * 2,
			world.snake.head() + Vector2i.RIGHT * 3,
		]
		var obstacle_count: int = 0
		for cell: Vector2i in world.board.items:
			var item: BoardItem = world.board.items[cell]
			if item.def == world.config.obstacle_def:
				obstacle_count += 1
				assert_false(ahead.has(cell), "seed %d obstacle ahead %s" % [seed_val, str(cell)])
				for segment: Vector2i in world.snake.body:
					var chebyshev: int = maxi(absi(cell.x - segment.x), absi(cell.y - segment.y))
					assert_true(chebyshev > 1, "seed %d obstacle too close %s" % [seed_val, str(cell)])
		assert_eq(obstacle_count, 5, "seed %d obstacle count" % seed_val)


func test_same_seed_same_layout() -> void:
	var a: World = TestWorlds.make(7)
	var b: World = TestWorlds.make(7)
	a.start_run()
	b.start_run()
	for _s: int in range(4):
		a.start_stage()
		b.start_stage()

	assert_eq(a.board.items.size(), b.board.items.size())
	for cell: Vector2i in a.board.items:
		assert_true(b.board.items.has(cell), "missing cell %s" % str(cell))
		var item_a: BoardItem = a.board.items[cell]
		var item_b: BoardItem = b.board.items[cell]
		assert_eq(item_a.def.id, item_b.def.id)


func test_tick_interval_hook_can_change_it() -> void:
	var world: World = TestWorlds.make(1)
	world.start_run()
	world.start_stage()
	world.hooks.register(
		Hooks.MODIFY_TICK_INTERVAL,
		func(ctx: HookContext) -> void:
			var interval_ctx: IntervalContext = ctx as IntervalContext
			interval_ctx.interval *= 2.0
	)
	assert_approx(world.tick_interval(), 0.30)
