class_name RunConfig
extends Resource
## Tunable parameters and stage progression curves for a snake roguelite run.

@export var board_size: Vector2i = Vector2i(30, 16)
@export var start_length: int = 3
@export var base_goal: int = 5
@export var goal_step: int = 2
@export var base_interval: float = 0.15
@export var interval_decay: float = 0.92
@export var min_interval: float = 0.06
@export var stage_clear_bonus: int = 10
@export var food_def: FoodDef
@export var obstacle_def: ObstacleDef


## Returns the number of goal foods required to clear `stage` (1-indexed).
func goal_for(stage: int) -> int:
	return base_goal + goal_step * maxi(0, stage - 1)


## Returns the base tick interval in seconds for `stage` (1-indexed).
func interval_for(stage: int) -> float:
	var decayed: float = base_interval * pow(interval_decay, float(maxi(0, stage - 1)))
	return maxf(min_interval, decayed)


## Returns the number of obstacles spawned at the start of `stage` (1-indexed).
func obstacles_for(stage: int) -> int:
	return maxi(0, stage - 1)


## Returns the snake's starting head cell (board center).
func start_cell() -> Vector2i:
	return Vector2i(board_size.x >> 1, board_size.y >> 1)
