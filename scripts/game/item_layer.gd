class_name ItemLayer
extends Node2D
## Instantiates and frees item view scenes in sync with BoardState signals and tick timing.

const SPAWN_START_SCALE: float = 0.35
const SPAWN_DURATION_S: float = 0.14
const EAT_ARRIVAL_PROGRESS: float = 0.72
const EAT_POP_DURATION_S: float = 0.08
const BURST_PARTICLES: int = 8
const BURST_SPREAD_DEG: float = 180.0
const BURST_SPEED_MIN: float = 35.0
const BURST_SPEED_MAX: float = 95.0
const BURST_SCALE_MIN: float = 3.0
const BURST_SCALE_MAX: float = 5.0
const BURST_LIFETIME_S: float = 0.28
const BURST_CLEANUP_MARGIN_S: float = 0.1
const FALLBACK_FOOD_COLOR: Color = Color(0.95, 0.35, 0.35, 1.0)

var _board: BoardState
var _clock: TickClock
var _snake: SnakeState
var _fx_layer: Node2D
var _palette: Palette
var _views: Dictionary[BoardItem, Node2D] = {}
var _spawn_tweens: Dictionary[Node2D, Tween] = {}
var _pending_eaten: Array[Dictionary] = []


func _exit_tree() -> void:
	_disconnect_board()
	_clear_pending_eaten()


func _process(delta: float) -> void:
	if _pending_eaten.is_empty():
		return
	if _clock != null and not _clock.running:
		return
	var remaining: Array[Dictionary] = []
	for entry: Dictionary in _pending_eaten:
		var view: Node2D = entry["view"] as Node2D
		if not is_instance_valid(view):
			continue
		var elapsed: float = float(entry["elapsed"]) + delta
		var delay: float = float(entry["delay"])
		entry["elapsed"] = elapsed
		if elapsed >= delay:
			_consume_view(view, entry["cell"] as Vector2i, entry["color"] as Color)
		else:
			remaining.append(entry)
	_pending_eaten = remaining


## Binds to `board`, clears prior views, and spawns views for all current items.
func setup(
	board: BoardState,
	clock: TickClock = null,
	snake: SnakeState = null,
	fx_layer: Node2D = null,
	palette: Palette = null
) -> void:
	_disconnect_board()
	_clear_views()
	_board = board
	_clock = clock
	_snake = snake
	_fx_layer = fx_layer
	_palette = palette
	if _board == null:
		return
	_board.item_added.connect(_on_item_added)
	_board.item_removed.connect(_on_item_removed)
	for cell: Vector2i in _board.items:
		_on_item_added(_board.items[cell])


## Immediately finishes any deferred eaten-item animations (used on snap/stage reset).
func flush_pending() -> void:
	_clear_pending_eaten()


func _on_item_added(item: BoardItem) -> void:
	if item == null or item.def == null or item.def.view_scene == null:
		return
	if _views.has(item):
		return
	var view: Node2D = item.def.view_scene.instantiate() as Node2D
	if view == null:
		push_warning("ItemLayer: view_scene root is not a Node2D for item %s" % item.def.id)
		return
	view.position = BoardLayout.cell_center(item.cell)
	add_child(view)
	_views[item] = view
	if is_inside_tree():
		view.scale = Vector2(SPAWN_START_SCALE, SPAWN_START_SCALE)
		var tween: Tween = view.create_tween()
		tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(view, ^"scale", Vector2.ONE, SPAWN_DURATION_S)
		_spawn_tweens[view] = tween
		tween.finished.connect(func() -> void: _spawn_tweens.erase(view))


func _on_item_removed(item: BoardItem) -> void:
	if item == null or not _views.has(item):
		return
	var view: Node2D = _views[item]
	_views.erase(item)
	if not is_instance_valid(view):
		return
	if _should_defer_eat(item):
		_pending_eaten.append({
			"view": view,
			"cell": item.cell,
			"color": _item_color(item),
			"elapsed": 0.0,
			"delay": _clock.interval * EAT_ARRIVAL_PROGRESS,
		})
		return
	view.queue_free()


func _should_defer_eat(item: BoardItem) -> bool:
	if _clock == null or not _clock.running or _clock.interval <= 0.0:
		return false
	if _snake == null or _snake.body.is_empty():
		return false
	if not (item.def is FoodDef):
		return false
	return item.cell == _snake.head()


func _item_color(item: BoardItem) -> Color:
	if _palette != null:
		if item.def != null and item.def.id == &"golden_food":
			return _palette.accent
		return _palette.food
	return FALLBACK_FOOD_COLOR


func _consume_view(view: Node2D, cell: Vector2i, color: Color) -> void:
	_spawn_eat_burst(BoardLayout.cell_center(cell), color)
	if _spawn_tweens.has(view):
		var spawn_tween: Tween = _spawn_tweens[view]
		_spawn_tweens.erase(view)
		if is_instance_valid(spawn_tween):
			spawn_tween.kill()
	if not view.is_inside_tree():
		view.queue_free()
		return
	var tween: Tween = view.create_tween()
	tween.set_parallel(true)
	tween.tween_property(view, ^"scale", Vector2.ZERO, EAT_POP_DURATION_S)
	tween.tween_property(view, ^"modulate:a", 0.0, EAT_POP_DURATION_S)
	tween.chain().tween_callback(view.queue_free)


func _spawn_eat_burst(pos: Vector2, color: Color) -> void:
	if _fx_layer == null or not _fx_layer.is_inside_tree():
		return
	var particles: CPUParticles2D = CPUParticles2D.new()
	particles.position = pos
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = BURST_PARTICLES
	particles.lifetime = BURST_LIFETIME_S
	particles.spread = BURST_SPREAD_DEG
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = BURST_SPEED_MIN
	particles.initial_velocity_max = BURST_SPEED_MAX
	particles.scale_amount_min = BURST_SCALE_MIN
	particles.scale_amount_max = BURST_SCALE_MAX
	particles.color = color
	_fx_layer.add_child(particles)
	particles.emitting = true
	var timer: SceneTreeTimer = _fx_layer.get_tree().create_timer(BURST_LIFETIME_S + BURST_CLEANUP_MARGIN_S)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(particles):
			particles.queue_free()
	)


func _clear_views() -> void:
	_clear_pending_eaten()
	_spawn_tweens.clear()
	for item: BoardItem in _views:
		var view: Node2D = _views[item]
		if is_instance_valid(view):
			view.queue_free()
	_views.clear()


func _clear_pending_eaten() -> void:
	for entry: Dictionary in _pending_eaten:
		var view: Node2D = entry["view"] as Node2D
		if is_instance_valid(view):
			view.queue_free()
	_pending_eaten.clear()


func _disconnect_board() -> void:
	if _board == null:
		return
	if _board.item_added.is_connected(_on_item_added):
		_board.item_added.disconnect(_on_item_added)
	if _board.item_removed.is_connected(_on_item_removed):
		_board.item_removed.disconnect(_on_item_removed)
