class_name Game
extends Node
## Top-level game coordinator wiring RunController, board/snake views, and turn input.

@export var palette: Palette

@onready var run_controller: RunController = $RunController as RunController
@onready var board_view: BoardView = $GameView/BoardView as BoardView
@onready var item_layer: ItemLayer = $GameView/ItemLayer as ItemLayer
@onready var snake_view: SnakeView = $GameView/SnakeView as SnakeView


func _ready() -> void:
	assert(palette != null, "Game: palette must be assigned")
	run_controller.ticked.connect(_on_ticked)
	run_controller.stage_cleared.connect(_on_stage_cleared)
	run_controller.died.connect(_on_died)
	_start_new_run()


func _unhandled_input(event: InputEvent) -> void:
	if run_controller.world == null:
		return
	var dir: Vector2i = _read_turn_direction(event)
	if dir != Vector2i.ZERO:
		run_controller.world.snake.queue_turn(dir)
		get_viewport().set_input_as_handled()


func _start_new_run() -> void:
	run_controller.start_run(randi())
	_bind_views()
	run_controller.set_running(true)


func _bind_views() -> void:
	var world: World = run_controller.world
	board_view.setup(world.board, palette)
	item_layer.setup(world.board)
	snake_view.setup(world.snake, palette)


func _read_turn_direction(event: InputEvent) -> Vector2i:
	if event.is_action_pressed(&"move_up"):
		return Vector2i.UP
	if event.is_action_pressed(&"move_down"):
		return Vector2i.DOWN
	if event.is_action_pressed(&"move_left"):
		return Vector2i.LEFT
	if event.is_action_pressed(&"move_right"):
		return Vector2i.RIGHT
	return Vector2i.ZERO


func _on_ticked(_result: TickResult) -> void:
	snake_view.refresh()


func _on_stage_cleared(_stage: int) -> void:
	run_controller.start_stage()
	snake_view.refresh()
	run_controller.set_running(true)


func _on_died(_result: TickResult) -> void:
	_start_new_run()
