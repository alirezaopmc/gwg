class_name FoodRainEvent
extends GameEvent
## Timed event that spawns extra goal-counting food items around the board.

const SPAWN_COUNT: int = 5


func _on_setup() -> void:
	if services == null or services.world == null or services.world.config == null:
		return
	if services.world.config.food_def == null:
		return
	for _i: int in range(SPAWN_COUNT):
		var cell: Vector2i = services.world.board.random_free_cell(
			services.world.rng,
			services.world.snake
		)
		if cell == BoardState.NO_CELL:
			break
		services.spawn_item(services.world.config.food_def, cell, self)


func _on_teardown() -> void:
	if services != null:
		services.remove_items_from(self)
