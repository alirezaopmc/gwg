class_name Game
extends Node
## Top-level game coordinator managing state transitions, simulation, effects, and UI.

enum State { TITLE, PLAYING, PAUSED, DRAFT, GAME_OVER }

const DRAFT_CHOICE_COUNT: int = 3
const SCORE_POPUP_FONT_SIZE: int = 16
const SCORE_POPUP_OFFSET: Vector2 = Vector2(-18.0, -14.0)
const SCORE_POPUP_SIZE: Vector2 = Vector2(36.0, 24.0)
const SCORE_POPUP_RISE_PX: float = 24.0
const SCORE_POPUP_FADE_IN_S: float = 0.04
const SCORE_POPUP_DURATION_S: float = 0.45
const SCORE_POPUP_FADE_OUT_RATIO: float = 0.6
const DEATH_RING_BASE_RADIUS: float = 8.0
const DEATH_RING_RADIUS: float = 26.0
const DEATH_RING_WIDTH: float = 4.0
const DEATH_RING_SEGMENTS: int = 16
const DEATH_RING_DURATION_S: float = 0.32
const SHAKE_OFFSET_PX: float = 6.0
const SHAKE_Y_RATIO: float = 0.5
const SHAKE_BOUNCE_RATIO: float = 0.7
const SHAKE_STEP_S: float = 0.045

@export var palette: Palette
@export var modifier_pool: ModifierPool
@export var event_pool: EventPool

var _state: State = State.TITLE
var _state_before_pause: State = State.PLAYING
var _services: GameServices
var _shake_tween: Tween = null

@onready var run_controller: RunController = $RunController as RunController
@onready var tick_clock: TickClock = $TickClock as TickClock
@onready var effect_host: EffectHost = $EffectHost as EffectHost
@onready var event_director: EventDirector = $EventDirector as EventDirector
@onready var swipe_input: SwipeInput = $SwipeInput as SwipeInput
@onready var game_view: Node2D = $GameView as Node2D
@onready var board_view: BoardView = $GameView/BoardView as BoardView
@onready var item_layer: ItemLayer = $GameView/ItemLayer as ItemLayer
@onready var board_overlay: Node2D = $GameView/BoardOverlay as Node2D
@onready var board_clip: Control = $GameView/BoardClip as Control
@onready var snake_view: SnakeView = $GameView/BoardClip/SnakeView as SnakeView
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
	swipe_input.swiped.connect(_on_swiped)
	swipe_input.tapped.connect(_on_tapped)
	hud.pause_requested.connect(_on_pause_requested)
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
	swipe_input.reset()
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
	_clear_snake_fx()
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
	services.head_position_provider = _get_visual_head_position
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
	var rect: Rect2 = BoardLayout.board_rect(world.board.size)
	board_clip.position = rect.position
	board_clip.size = rect.size
	snake_view.position = -rect.position
	board_view.setup(world.board, palette)
	item_layer.setup(world.board, tick_clock, world.snake, snake_fx, palette)
	snake_view.setup(world.snake, palette, tick_clock, world.board.size)


func _advance_to_next_stage() -> void:
	run_controller.start_stage()
	item_layer.flush_pending()
	snake_view.snap_to_current()
	event_director.reset_timer()
	_enter_state(State.PLAYING)


func _get_visual_head_position() -> Vector2:
	return snake_view.current_head_position()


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
		snake_view.queue_redraw()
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
		if result.score_delta > 0 and run_controller.world != null:
			var delay_s: float = tick_clock.interval * ItemLayer.EAT_ARRIVAL_PROGRESS
			_spawn_score_popup(run_controller.world.snake.head(), result.score_delta, delay_s)
	else:
		item_layer.flush_pending()
		snake_view.snap_to_current()
		if result.died:
			_play_death_feedback()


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


func _on_swiped(direction: Vector2i) -> void:
	if _state != State.PLAYING or run_controller.world == null:
		return
	if run_controller.world.snake.queue_turn(direction):
		snake_view.queue_redraw()


func _on_tapped() -> void:
	if _state == State.TITLE:
		_start_new_run()
	elif _state == State.GAME_OVER:
		_enter_state(State.TITLE)


func _on_pause_requested() -> void:
	if _state == State.PLAYING or _state == State.DRAFT:
		_state_before_pause = _state
		_enter_state(State.PAUSED)


func _on_start_requested() -> void:
	if _state == State.TITLE:
		_start_new_run()


func _on_resume_requested() -> void:
	if _state == State.PAUSED:
		_enter_state(_state_before_pause)


func _on_return_requested() -> void:
	if _state == State.GAME_OVER:
		_enter_state(State.TITLE)


func _spawn_score_popup(cell: Vector2i, score_delta: int, delay_s: float) -> void:
	if not is_inside_tree():
		return
	var label: Label = Label.new()
	label.text = "+%d" % score_delta
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", SCORE_POPUP_FONT_SIZE)
	label.add_theme_color_override(&"font_color", palette.accent)
	label.position = BoardLayout.cell_center(cell) + SCORE_POPUP_OFFSET
	label.size = SCORE_POPUP_SIZE
	label.modulate.a = 0.0
	snake_fx.add_child(label)

	var tween: Tween = label.create_tween()
	if delay_s > 0.0:
		tween.tween_interval(delay_s)
	tween.tween_property(label, ^"modulate:a", 1.0, SCORE_POPUP_FADE_IN_S)
	tween.parallel().tween_property(label, ^"position:y", label.position.y - SCORE_POPUP_RISE_PX, SCORE_POPUP_DURATION_S)
	tween.tween_property(label, ^"modulate:a", 0.0, SCORE_POPUP_DURATION_S * SCORE_POPUP_FADE_OUT_RATIO)
	tween.tween_callback(label.queue_free)


func _play_death_feedback() -> void:
	if not is_inside_tree() or run_controller.world == null:
		return
	var world: World = run_controller.world
	var impact_cell: Vector2i = world.snake.head() + world.snake.direction
	var impact_pos: Vector2 = BoardLayout.cell_center(impact_cell)
	var board_rect: Rect2 = BoardLayout.board_rect(world.board.size)
	impact_pos.x = clampf(impact_pos.x, board_rect.position.x, board_rect.end.x)
	impact_pos.y = clampf(impact_pos.y, board_rect.position.y, board_rect.end.y)

	var ring: Line2D = Line2D.new()
	ring.closed = true
	ring.width = DEATH_RING_WIDTH
	ring.default_color = palette.food
	ring.position = impact_pos
	ring.points = _circle_points(DEATH_RING_BASE_RADIUS, DEATH_RING_SEGMENTS)
	snake_fx.add_child(ring)

	var ring_scale: float = DEATH_RING_RADIUS / DEATH_RING_BASE_RADIUS
	var ring_tween: Tween = ring.create_tween()
	ring_tween.set_parallel(true)
	ring_tween.tween_property(ring, ^"scale", Vector2(ring_scale, ring_scale), DEATH_RING_DURATION_S)
	ring_tween.tween_property(ring, ^"modulate:a", 0.0, DEATH_RING_DURATION_S)
	ring_tween.chain().tween_callback(ring.queue_free)

	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	game_view.position = Vector2.ZERO
	_shake_tween = create_tween()
	_shake_tween.tween_property(game_view, ^"position", Vector2(SHAKE_OFFSET_PX, -SHAKE_OFFSET_PX * SHAKE_Y_RATIO), SHAKE_STEP_S)
	_shake_tween.tween_property(game_view, ^"position", Vector2(-SHAKE_OFFSET_PX * SHAKE_BOUNCE_RATIO, SHAKE_OFFSET_PX * SHAKE_Y_RATIO), SHAKE_STEP_S)
	_shake_tween.tween_property(game_view, ^"position", Vector2.ZERO, SHAKE_STEP_S)


func _circle_points(radius: float, segments: int) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(segments):
		var angle: float = TAU * float(i) / float(segments)
		pts.append(Vector2(cos(angle), sin(angle)) * radius)
	return pts


func _clear_snake_fx() -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
		_shake_tween = null
	if is_instance_valid(game_view):
		game_view.position = Vector2.ZERO
	if not is_instance_valid(snake_fx):
		return
	for child: Node in snake_fx.get_children():
		snake_fx.remove_child(child)
		child.queue_free()
