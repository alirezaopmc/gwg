class_name World
extends RefCounted
## Pure-logic simulation world owning config, run state, board, snake, hooks, and RNG.

const START_CLEAR_AHEAD: int = 3

var config: RunConfig
var run: RunState
var board: BoardState
var snake: SnakeState
var hooks: HookBus
var rng: RandomNumberGenerator
var regular_food: BoardItem = null


func _init(p_config: RunConfig, p_seed: int) -> void:
	assert(p_config != null, "World._init: config must not be null")
	config = p_config
	rng = RandomNumberGenerator.new()
	rng.seed = p_seed
	run = RunState.new()
	board = BoardState.new(config.board_size)
	snake = SnakeState.new(config.start_cell(), config.start_length, Vector2i.RIGHT)
	hooks = HookBus.new()


## Resets run counters and notifies ON_RUN_START hooks.
func start_run() -> void:
	run.stage = 0
	run.score = 0
	run.food_eaten = 0
	regular_food = null
	hooks.run(Hooks.ON_RUN_START, context(HookContext.new()))


## Advances to the next stage, resets board/snake, places obstacles and food, and notifies ON_STAGE_START.
func start_stage() -> void:
	run.stage += 1
	run.food_eaten = 0
	regular_food = null
	board.clear()
	snake.reset(config.start_cell(), config.start_length, Vector2i.RIGHT)
	_place_obstacles(config.obstacles_for(run.stage))
	spawn_regular_food()
	var ctx: StageContext = StageContext.new()
	ctx.stage = run.stage
	hooks.run(Hooks.ON_STAGE_START, context(ctx))


## Spawns regular food using CHOOSE_FOOD_SPAWN hooks; returns null if no cell or def is available.
func spawn_regular_food() -> BoardItem:
	var ctx: SpawnContext = SpawnContext.new()
	ctx.cell = board.random_free_cell(rng, snake)
	ctx.def = config.food_def
	hooks.run(Hooks.CHOOSE_FOOD_SPAWN, context(ctx))
	if ctx.cell != BoardState.NO_CELL and ctx.def != null:
		var item: BoardItem = BoardItem.new(ctx.cell, ctx.def)
		if board.add_item(item):
			regular_food = item
			return item
	regular_food = null
	return null


## Computes the current tick interval in seconds after running MODIFY_TICK_INTERVAL hooks.
func tick_interval() -> float:
	var ctx: IntervalContext = IntervalContext.new()
	ctx.interval = config.interval_for(run.stage)
	hooks.run(Hooks.MODIFY_TICK_INTERVAL, context(ctx))
	return ctx.interval


## Attaches this world to `ctx` and returns `ctx` for fluent hook dispatch.
func context(ctx: HookContext) -> HookContext:
	ctx.world = self
	return ctx


func _place_obstacles(count: int) -> void:
	if count <= 0 or config.obstacle_def == null:
		return
	var eligible: Array[Vector2i] = _eligible_obstacle_cells()
	for _i: int in range(count):
		if eligible.is_empty():
			break
		var idx: int = rng.randi_range(0, eligible.size() - 1)
		var cell: Vector2i = eligible[idx]
		eligible.remove_at(idx)
		board.add_item(BoardItem.new(cell, config.obstacle_def))


func _eligible_obstacle_cells() -> Array[Vector2i]:
	var ahead_cells: Array[Vector2i] = []
	var head: Vector2i = snake.head()
	for step: int in range(1, START_CLEAR_AHEAD + 1):
		ahead_cells.append(head + snake.direction * step)

	var eligible: Array[Vector2i] = []
	for y: int in range(board.size.y):
		for x: int in range(board.size.x):
			var cell: Vector2i = Vector2i(x, y)
			if _is_obstacle_cell_eligible(cell, ahead_cells):
				eligible.append(cell)
	return eligible


func _is_obstacle_cell_eligible(cell: Vector2i, ahead_cells: Array[Vector2i]) -> bool:
	if board.item_at(cell) != null:
		return false
	if ahead_cells.has(cell):
		return false
	for segment: Vector2i in snake.body:
		var dx: int = absi(cell.x - segment.x)
		var dy: int = absi(cell.y - segment.y)
		if dx <= 1 and dy <= 1:
			return false
	return true
