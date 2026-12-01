class_name Game
extends Node
## Top-level game coordinator managing state transitions, simulation, effects, and UI.

enum State { TITLE, PLAYING, PAUSED, DRAFT, GAME_OVER }

const DRAFT_CHOICE_COUNT: int = 3

@export var palette: Palette
@export var modifier_pool: ModifierPool
@export var event_pool: EventPool

var _state: State = State.TITLE
var _state_before_pause: State = State.PLAYING
var _services: GameServices

@onready var run_controller: RunController = $RunController as RunController
@onready var tick_clock: TickClock = $TickClock as TickClock
@onready var effect_host: EffectHost = $EffectHost as EffectHost
@onready var event_director: EventDirector = $EventDirector as EventDirector
@onready var board_view: BoardView = $GameView/BoardView as BoardView
@onready var item_layer: ItemLayer = $GameView/ItemLayer as ItemLayer
@onready var board_overlay: Node2D = $GameView/BoardOverlay as Node2D
@onready var snake_view: SnakeView = $GameView/SnakeView as SnakeView
@onready var snake_fx: Node2D = $GameView/SnakeFx as Node2D
@onready var screen_fx: CanvasLayer = $ScreenFx as CanvasLayer
@onready var hud: Hud = $Ui/Hud as Hud
@onready var title_screen: TitleScreen = $Ui/TitleScreen as TitleScreen
@onready var draft_screen: DraftScreen = $Ui/DraftScreen as DraftScreen
@onready var pause_overlay: PauseOverlay = $Ui/PauseOverlay as PauseOverlay
@onready var game_over_screen: GameOverScreen = $Ui/GameOverScreen as GameOverScreen


func _ready() -> void:
	assert(palette != null, "Game: palette must be assigned")
	assert(modifier_pool != null, "Game: modifier_pool must be assigned")
	assert(event_pool != null, "Game: event_pool must be assigned")
	run_controller.ticked.connect(_on_ticked)
	run_controller.stage_cleared.connect(_on_stage_cleared)
	run_controller.died.connect(_on_died)
	title_screen.start_requested.connect(_on_start_requested)
	draft_screen.picked.connect(_on_draft_picked)
	pause_overlay.resume_requested.connect(_on_resume_requested)
	game_over_screen.return_requested.connect(_on_return_requested)
	_enter_state(State.TITLE)


func _unhandled_input(event: InputEvent) -> void:
	match _state:
		State.TITLE:
			_handle_title_input(event)
		State.PLAYING:
			_handle_playing_input(event)
		State.PAUSED:
			_handle_paused_input(event)
		State.DRAFT:
			_handle_draft_input(event)
		State.GAME_OVER:
			_handle_game_over_input(event)


func _enter_state(new_state: State) -> void:
	_state = new_state
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if focus_owner != null:
		focus_owner.release_focus()

	var show_draft: bool = new_state == State.DRAFT or (
		new_state == State.PAUSED and _state_before_pause == State.DRAFT
	)
	var show_hud: bool = new_state != State.TITLE and new_state != State.GAME_OVER
	title_screen.visible = new_state == State.TITLE
	hud.visible = show_hud
	draft_screen.visible = show_draft
	pause_overlay.visible = new_state == State.PAUSED
	game_over_screen.visible = new_state == State.GAME_OVER

	var is_playing: bool = new_state == State.PLAYING
	run_controller.set_running(is_playing)
	effect_host.paused = not is_playing
	event_director.paused = not is_playing


func _start_new_run() -> void:
	effect_host.clear()
	_disconnect_services()
	run_controller.start_run(randi())
	var world: World = run_controller.world
	_services = _build_services(world)
	effect_host.setup(_services)
	event_director.setup(event_pool, effect_host, world)
	_bind_views(world)
	hud.setup(run_controller, effect_host)
	_enter_state(State.PLAYING)


func _build_services(world: World) -> GameServices:
	var layers: ViewLayers = ViewLayers.new()
	layers.board_overlay = board_overlay
	layers.snake_fx = snake_fx
	layers.screen_fx = screen_fx

	var services: GameServices = GameServices.new()
	services.world = world
	services.view = layers
	services.interval_refresh_requested.connect(run_controller.refresh_interval)
	services.hitstop_requested.connect(_on_hitstop_requested)
	return services


func _disconnect_services() -> void:
	if _services == null:
		return
	if _services.interval_refresh_requested.is_connected(run_controller.refresh_interval):
		_services.interval_refresh_requested.disconnect(run_controller.refresh_interval)
	if _services.hitstop_requested.is_connected(_on_hitstop_requested):
		_services.hitstop_requested.disconnect(_on_hitstop_requested)
	_services = null


func _bind_views(world: World) -> void:
	board_view.setup(world.board, palette)
	item_layer.setup(world.board)
	snake_view.setup(world.snake, palette, tick_clock)


func _advance_to_next_stage() -> void:
	run_controller.start_stage()
	snake_view.snap_to_current()
	event_director.reset_timer()
	_enter_state(State.PLAYING)


func _handle_title_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"confirm"):
		_start_new_run()
		get_viewport().set_input_as_handled()


func _handle_playing_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_state_before_pause = State.PLAYING
		_enter_state(State.PAUSED)
		get_viewport().set_input_as_handled()
		return
	if run_controller.world == null:
		return
	var dir: Vector2i = _read_turn_direction(event)
	if dir != Vector2i.ZERO:
		run_controller.world.snake.queue_turn(dir)
		get_viewport().set_input_as_handled()


func _handle_paused_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_enter_state(_state_before_pause)
		get_viewport().set_input_as_handled()


func _handle_draft_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_state_before_pause = State.DRAFT
		_enter_state(State.PAUSED)
		get_viewport().set_input_as_handled()
		return
	var pick_idx: int = _read_pick_index(event)
	if pick_idx >= 0:
		draft_screen.pick_index(pick_idx)
		get_viewport().set_input_as_handled()


func _handle_game_over_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"confirm"):
		_enter_state(State.TITLE)
		get_viewport().set_input_as_handled()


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


func _read_pick_index(event: InputEvent) -> int:
	if event.is_action_pressed(&"pick_1"):
		return 0
	if event.is_action_pressed(&"pick_2"):
		return 1
	if event.is_action_pressed(&"pick_3"):
		return 2
	return -1


func _on_ticked(result: TickResult) -> void:
	if result.moved and not result.died and not result.stage_cleared:
		snake_view.advance_to_current()
	else:
		snake_view.snap_to_current()


func _on_stage_cleared(_stage: int) -> void:
	effect_host.end_event()
	var choices: Array[ModifierDef] = DraftService.draw(
		modifier_pool,
		effect_host.owned(),
		DRAFT_CHOICE_COUNT,
		run_controller.world
	)
	if choices.is_empty():
		_advance_to_next_stage()
		return
	draft_screen.show_choices(choices)
	_enter_state(State.DRAFT)


func _on_draft_picked(def: ModifierDef) -> void:
	if _state != State.DRAFT:
		return
	effect_host.add_modifier(def)
	_advance_to_next_stage()


func _on_died(_result: TickResult) -> void:
	effect_host.end_event()
	var world: World = run_controller.world
	var taken: Dictionary[StringName, int] = effect_host.owned()
	game_over_screen.show_summary(world.run.score, world.run.stage, taken)
	effect_host.clear()
	_enter_state(State.GAME_OVER)


func _on_hitstop_requested(seconds: float) -> void:
	tick_clock.hitstop(seconds)


func _on_start_requested() -> void:
	if _state == State.TITLE:
		_start_new_run()


func _on_resume_requested() -> void:
	if _state == State.PAUSED:
		_enter_state(_state_before_pause)


func _on_return_requested() -> void:
	if _state == State.GAME_OVER:
		_enter_state(State.TITLE)
