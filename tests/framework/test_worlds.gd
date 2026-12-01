class_name TestWorlds
extends RefCounted
## Factory helpers for creating deterministic test Worlds and placing board items.


## Creates an in-memory RunConfig with default FoodDef and ObstacleDef and returns a new World.
static func make(p_seed: int = 1) -> World:
	var food: FoodDef = FoodDef.new()
	food.id = &"food"
	var obstacle: ObstacleDef = ObstacleDef.new()
	obstacle.id = &"obstacle"
	obstacle.blocks = true
	var config: RunConfig = RunConfig.new()
	config.food_def = food
	config.obstacle_def = obstacle
	return World.new(config, p_seed)


## Replaces regular_food with a new food BoardItem at `cell`.
static func place_food(world: World, cell: Vector2i) -> BoardItem:
	if world.regular_food != null:
		world.board.remove_item(world.regular_food)
		world.regular_food = null
	var existing: BoardItem = world.board.item_at(cell)
	if existing != null:
		world.board.remove_item(existing)
	var item: BoardItem = BoardItem.new(cell, world.config.food_def)
	if world.board.add_item(item):
		world.regular_food = item
		return item
	return null
