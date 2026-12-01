class_name EventDirector
extends Node
## Periodically triggers weighted random `GameEvent`s when unpaused and idle.

const MIN_DELAY: float = 15.0
const MAX_DELAY: float = 25.0

var paused: bool = true

var _pool: EventPool = null
var _host: EffectHost = null
var _world: World = null
var _timer: float = 0.0


func _process(delta: float) -> void:
	advance(delta)


## Binds the event pool, effect host, and world, and arms the initial delay timer.
func setup(p_pool: EventPool, p_host: EffectHost, p_world: World) -> void:
	_pool = p_pool
	_host = p_host
	_world = p_world
	reset_timer()


## Schedules the next event attempt after a random delay in `[MIN_DELAY, MAX_DELAY]`.
func reset_timer() -> void:
	if _world != null:
		_timer = _world.rng.randf_range(MIN_DELAY, MAX_DELAY)


## Advances the director by `delta` seconds when unpaused and no event is active.
func advance(delta: float) -> void:
	if paused or delta <= 0.0:
		return
	if _world == null or _host == null or _pool == null:
		return
	if _host.active_event() != null:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	var eligible: Array[EventDef] = _eligible_events()
	if not eligible.is_empty():
		var picked: EventDef = _pick_weighted(eligible)
		if picked != null:
			_host.start_event(picked)
	reset_timer()


func _eligible_events() -> Array[EventDef]:
	var eligible: Array[EventDef] = []
	for def: EventDef in _pool.events:
		if def != null and def.min_stage <= _world.run.stage and def.weight > 0:
			eligible.append(def)
	return eligible


func _pick_weighted(eligible: Array[EventDef]) -> EventDef:
	var total_weight: int = 0
	for def: EventDef in eligible:
		total_weight += def.weight
	if total_weight <= 0:
		return null
	var roll: int = _world.rng.randi_range(0, total_weight - 1)
	var accum: int = 0
	for def: EventDef in eligible:
		accum += def.weight
		if roll < accum:
			return def
	return eligible[eligible.size() - 1]
