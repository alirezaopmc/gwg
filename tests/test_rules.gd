extends TestCase


func test_moves_forward() -> void:
	var world: World = _make_started_world()
	TestWorlds.place_food(world, Vector2i(0, 0))
	var res: TickResult = Rules.step(world)
	assert_true(res.moved)
	assert_false(res.died)
	assert_eq(world.snake.head(), Vector2i(16, 8))
	assert_eq(world.snake.body.size(), 3)


func test_eating_scores_grows_and_respawns() -> void:
	var world: World = _make_started_world()
	var old_food: BoardItem = TestWorlds.place_food(world, Vector2i(16, 8))
	var res: TickResult = Rules.step(world)
	assert_true(res.moved)
	assert_false(res.died)
	assert_eq(world.run.score, 1)
	assert_eq(res.score_delta, 1)
	assert_eq(world.snake.pending_growth, 1)
	assert_eq(world.run.food_eaten, 1)
	assert_eq(res.eaten, [old_food])
	assert_true(world.regular_food != null)
	assert_true(world.regular_food != old_food)
	assert_true(world.regular_food.cell != Vector2i(16, 8))


func test_wall_is_fatal() -> void:
	var world: World = _make_started_world()
	world.snake.reset(Vector2i(29, 8), 3, Vector2i.RIGHT)
	var res: TickResult = Rules.step(world)
	assert_false(res.moved)
	assert_true(res.died)
	assert_eq(res.death_cause, CollisionContext.Kind.WALL)


func test_moving_into_tail_cell_is_legal_when_not_growing() -> void:
	var world: World = _make_started_world()
	TestWorlds.place_food(world, Vector2i(0, 0))
	var loop_body: Array[Vector2i] = [
		Vector2i(5, 5),
		Vector2i(5, 6),
		Vector2i(6, 6),
		Vector2i(6, 5),
	]
	world.snake.body = loop_body
	world.snake.direction = Vector2i.RIGHT
	world.snake.pending_growth = 0
	var res: TickResult = Rules.step(world)
	assert_false(res.died)
	assert_true(res.moved)
	assert_eq(world.snake.head(), Vector2i(6, 5))


func test_moving_into_tail_cell_is_fatal_when_growing() -> void:
	var world: World = _make_started_world()
	TestWorlds.place_food(world, Vector2i(0, 0))
	var loop_body: Array[Vector2i] = [
		Vector2i(5, 5),
		Vector2i(5, 6),
		Vector2i(6, 6),
		Vector2i(6, 5),
	]
	world.snake.body = loop_body
	world.snake.direction = Vector2i.RIGHT
	world.snake.pending_growth = 1
	var res: TickResult = Rules.step(world)
	assert_true(res.died)
	assert_false(res.moved)
	assert_eq(res.death_cause, CollisionContext.Kind.SELF)


func test_cancelled_death_does_not_move() -> void:
	var world: World = _make_started_world()
	world.snake.reset(Vector2i(29, 8), 3, Vector2i.RIGHT)
	var before_body: Array[Vector2i] = world.snake.body.duplicate()
	world.hooks.register(
		Hooks.ON_DEATH,
		func(ctx: HookContext) -> void:
			var death_ctx: DeathContext = ctx as DeathContext
			death_ctx.cancelled = true
	)
	var res: TickResult = Rules.step(world)
	assert_false(res.died)
	assert_true(res.death_cancelled)
	assert_false(res.moved)
	assert_eq(res.death_cause, CollisionContext.Kind.WALL)
	assert_eq(world.snake.body, before_body)


func test_resolve_move_can_redirect() -> void:
	var world: World = _make_started_world()
	TestWorlds.place_food(world, Vector2i(0, 0))
	world.hooks.register(
		Hooks.RESOLVE_MOVE,
		func(ctx: HookContext) -> void:
			var move_ctx: MoveContext = ctx as MoveContext
			move_ctx.to = Vector2i(0, 8)
	)
	var res: TickResult = Rules.step(world)
	assert_true(res.moved)
	assert_false(res.died)
	assert_eq(world.snake.head(), Vector2i(0, 8))


func test_stage_clears_on_goal() -> void:
	var world: World = _make_started_world()
	world.run.food_eaten = 4
	TestWorlds.place_food(world, Vector2i(16, 8))
	var res: TickResult = Rules.step(world)
	assert_true(res.stage_cleared)
	assert_eq(world.run.score, 11)
	assert_eq(res.score_delta, 11)


func test_full_board_skips_respawn() -> void:
	var config: RunConfig = RunConfig.new()
	config.board_size = Vector2i(3, 1)
	config.start_length = 2
	config.food_def = FoodDef.new()
	config.obstacle_def = ObstacleDef.new()
	config.obstacle_def.blocks = true
	var world: World = World.new(config, 1)
	world.start_run()
	world.start_stage()
	world.snake.pending_growth = 1
	TestWorlds.place_food(world, Vector2i(2, 0))
	var res: TickResult = Rules.step(world)
	assert_true(res.moved)
	assert_false(res.died)
	assert_eq(world.snake.body, [Vector2i(2, 0), Vector2i(1, 0), Vector2i(0, 0)])
	assert_eq(world.run.food_eaten, 1)
	assert_eq(world.run.score, 1)
	assert_eq(world.regular_food, null)


func _make_started_world(seed: int = 1) -> World:
	var world: World = TestWorlds.make(seed)
	world.start_run()
	world.start_stage()
	return world
