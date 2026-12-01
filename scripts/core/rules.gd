class_name Rules
extends RefCounted
## Pure-logic tick simulation pipeline advancing a World by one step.


## Executes a single simulation tick on `world` in the canonical hook order.
static func step(world: World) -> TickResult:
	assert(world != null, "Rules.step: world must not be null")
	var result: TickResult = TickResult.new()

	_run_tick_begin(world)
	_resolve_direction(world)
	var target: Vector2i = _resolve_move(world)

	var kind: CollisionContext.Kind = _classify_collision(world, target)
	if kind != CollisionContext.Kind.NONE:
		_handle_collision(world, target, kind, result)
		if not result.died:
			_finish_tick(world)
		return result

	world.snake.advance(target)
	result.moved = true

	_resolve_item_contact(world, target, result)
	_check_stage_clear(world, result)
	_finish_tick(world)
	return result


static func _run_tick_begin(world: World) -> void:
	world.hooks.run(Hooks.ON_TICK_BEGIN, world.context(TickContext.new()))


static func _resolve_direction(world: World) -> void:
	world.snake.pop_turn()
	var dir_ctx: DirectionContext = DirectionContext.new()
	dir_ctx.direction = world.snake.direction
	world.hooks.run(Hooks.MODIFY_DIRECTION, world.context(dir_ctx))
	world.snake.direction = dir_ctx.direction


static func _resolve_move(world: World) -> Vector2i:
	var move_ctx: MoveContext = MoveContext.new()
	move_ctx.from = world.snake.head()
	move_ctx.to = move_ctx.from + world.snake.direction
	world.hooks.run(Hooks.RESOLVE_MOVE, world.context(move_ctx))
	return move_ctx.to


static func _classify_collision(world: World, to: Vector2i) -> CollisionContext.Kind:
	if not world.board.is_inside(to):
		return CollisionContext.Kind.WALL
	var item: BoardItem = world.board.item_at(to)
	if item != null and item.def != null and item.def.blocks:
		return CollisionContext.Kind.OBSTACLE
	var ignore_tail: bool = world.snake.pending_growth == 0
	if world.snake.occupies(to, ignore_tail):
		return CollisionContext.Kind.SELF
	return CollisionContext.Kind.NONE


static func _handle_collision(
	world: World,
	to: Vector2i,
	kind: CollisionContext.Kind,
	result: TickResult
) -> void:
	var col_ctx: CollisionContext = CollisionContext.new()
	col_ctx.kind = kind
	col_ctx.cell = to
	col_ctx.fatal = true
	world.hooks.run(Hooks.RESOLVE_COLLISION, world.context(col_ctx))
	if not col_ctx.fatal:
		return

	var death_ctx: DeathContext = DeathContext.new()
	death_ctx.cause = col_ctx.kind
	world.hooks.run(Hooks.ON_DEATH, world.context(death_ctx))
	result.death_cause = col_ctx.kind
	if death_ctx.cancelled:
		result.death_cancelled = true
	else:
		result.died = true


static func _resolve_item_contact(world: World, to: Vector2i, result: TickResult) -> void:
	var hit_item: BoardItem = world.board.item_at(to)
	if hit_item == null:
		return

	var contact_ctx: ContactContext = ContactContext.new()
	contact_ctx.item = hit_item
	world.context(contact_ctx)
	if hit_item.def != null:
		hit_item.def.on_contact(contact_ctx)
	world.hooks.run(Hooks.ON_ITEM_CONTACT, contact_ctx)

	if contact_ctx.is_food:
		_apply_food_eaten(world, hit_item, contact_ctx, result)

	if contact_ctx.consume:
		world.board.remove_item(hit_item)
		result.eaten.append(hit_item)

	if hit_item == world.regular_food:
		world.regular_food = null
		world.spawn_regular_food()


static func _apply_food_eaten(
	world: World,
	hit_item: BoardItem,
	contact_ctx: ContactContext,
	result: TickResult
) -> void:
	var eat_ctx: EatContext = EatContext.new()
	eat_ctx.food = hit_item.def as FoodDef
	eat_ctx.item = hit_item
	eat_ctx.score = contact_ctx.score
	eat_ctx.growth = contact_ctx.growth
	world.hooks.run(Hooks.ON_FOOD_EATEN, world.context(eat_ctx))

	world.run.score += eat_ctx.score
	result.score_delta += eat_ctx.score
	world.snake.pending_growth += eat_ctx.growth
	if eat_ctx.food != null and eat_ctx.food.counts_for_goal:
		world.run.food_eaten += 1


static func _check_stage_clear(world: World, result: TickResult) -> void:
	if world.run.food_eaten < world.config.goal_for(world.run.stage):
		return
	result.stage_cleared = true
	var bonus: int = world.config.stage_clear_bonus * world.run.stage
	world.run.score += bonus
	result.score_delta += bonus
	var stage_ctx: StageContext = StageContext.new()
	stage_ctx.stage = world.run.stage
	world.hooks.run(Hooks.ON_STAGE_CLEAR, world.context(stage_ctx))


static func _finish_tick(world: World) -> void:
	_expire_items(world)
	world.hooks.run(Hooks.ON_TICK_END, world.context(TickContext.new()))


static func _expire_items(world: World) -> void:
	var to_remove: Array[BoardItem] = []
	for cell: Vector2i in world.board.items:
		var item: BoardItem = world.board.items[cell]
		if item.ttl_ticks <= 0:
			continue
		item.ttl_ticks -= 1
		if item.ttl_ticks == 0:
			to_remove.append(item)
	for item: BoardItem in to_remove:
		world.board.remove_item(item)
