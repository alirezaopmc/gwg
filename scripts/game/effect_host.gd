class_name EffectHost
extends Node
## Hosts active Modifier instances and the active timed GameEvent for a run.

signal modifier_added(def: ModifierDef, stacks: int)
signal event_started(event: GameEvent)
signal event_ended(def: EventDef)

var paused: bool = true

var _services: GameServices
var _modifiers: Array[Modifier] = []
var _active_event: GameEvent = null


func _process(delta: float) -> void:
	advance(delta)


## Binds GameServices required before adding modifiers or starting events.
func setup(p_services: GameServices) -> void:
	assert(p_services != null, "EffectHost.setup: services must not be null")
	_services = p_services


## Adds a modifier from def, or increments stacks on the existing instance.
func add_modifier(def: ModifierDef) -> Modifier:
	if def == null:
		push_error("EffectHost.add_modifier: def must not be null")
		return null
	assert(_services != null, "EffectHost.add_modifier: call setup() first")

	var existing: Modifier = _find_modifier(def.id)
	if existing != null:
		existing.stacks += 1
		existing.on_stacks_changed()
		modifier_added.emit(def, existing.stacks)
		return existing

	var created: Modifier = _instantiate_modifier(def)
	if created == null:
		return null
	_modifiers.append(created)
	add_child(created)
	created.setup(_services)
	modifier_added.emit(def, created.stacks)
	return created


## Starts a timed event from def; returns null if an event is already active.
func start_event(def: EventDef) -> GameEvent:
	if def == null:
		push_error("EffectHost.start_event: def must not be null")
		return null
	assert(_services != null, "EffectHost.start_event: call setup() first")
	if _active_event != null:
		return null

	var created: GameEvent = _instantiate_event(def)
	if created == null:
		return null
	_active_event = created
	add_child(created)
	created.setup(_services)
	event_started.emit(created)
	return created


## Counts down the active event when unpaused and ends it once remaining hits zero.
func advance(delta: float) -> void:
	if paused or _active_event == null:
		return
	_active_event.remaining -= delta
	if _active_event.remaining <= 0.0:
		_active_event.remaining = 0.0
		end_event()


## Tears down the active event if one is running and emits event_ended.
func end_event() -> void:
	if _active_event == null:
		return
	var ended_event: GameEvent = _active_event
	var ended_def: EventDef = ended_event.def
	_active_event = null
	ended_event.teardown()
	event_ended.emit(ended_def)


## Tears down the active event and all owned modifiers.
func clear() -> void:
	end_event()
	var to_clear: Array[Modifier] = _modifiers.duplicate()
	_modifiers.clear()
	for mod: Modifier in to_clear:
		if is_instance_valid(mod):
			mod.teardown()


## Returns the current stack count for modifier id, or 0 if not owned.
func stacks_of(id: StringName) -> int:
	var mod: Modifier = _find_modifier(id)
	if mod == null:
		return 0
	return mod.stacks


## Returns a map of owned modifier ids to their stack counts.
func owned() -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for mod: Modifier in _modifiers:
		if mod.def != null:
			result[mod.def.id] = mod.stacks
	return result


## Returns the currently active GameEvent, or null if none is running.
func active_event() -> GameEvent:
	return _active_event


## Returns a shallow copy of active Modifier instances.
func modifiers() -> Array[Modifier]:
	return _modifiers.duplicate()


func _find_modifier(id: StringName) -> Modifier:
	for mod: Modifier in _modifiers:
		if mod.def != null and mod.def.id == id:
			return mod
	return null


func _instantiate_modifier(def: ModifierDef) -> Modifier:
	if def.scene == null:
		push_error("EffectHost.add_modifier: scene is null for '%s'" % def.id)
		return null
	var instance: Node = def.scene.instantiate()
	var mod: Modifier = instance as Modifier
	if mod == null:
		push_error("EffectHost.add_modifier: scene root must extend Modifier for '%s'" % def.id)
		if instance != null:
			instance.queue_free()
		return null
	mod.def = def
	mod.stacks = 1
	return mod


func _instantiate_event(def: EventDef) -> GameEvent:
	if def.scene == null:
		push_error("EffectHost.start_event: scene is null for '%s'" % def.id)
		return null
	var instance: Node = def.scene.instantiate()
	var event: GameEvent = instance as GameEvent
	if event == null:
		push_error("EffectHost.start_event: scene root must extend GameEvent for '%s'" % def.id)
		if instance != null:
			instance.queue_free()
		return null
	event.def = def
	event.remaining = def.duration_s
	return event
