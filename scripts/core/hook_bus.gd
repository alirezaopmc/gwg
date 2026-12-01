class_name HookBus
extends RefCounted
## Priority-ordered hook pipeline for decoupled game rules and effects.

var _handlers: Dictionary = {}
var _next_order: int = 0


## Registers a handler for `hook`, ordered by ascending `priority` then registration order.
func register(
	hook: StringName,
	handler: Callable,
	priority: int = 0,
	owner: Object = null
) -> void:
	if not handler.is_valid():
		push_warning("HookBus.register: ignoring invalid callable for hook '%s'" % hook)
		return
	var entry: HookEntry = HookEntry.new(handler, priority, owner, _next_order)
	_next_order += 1
	var list: HookList = _get_or_create_list(hook)
	_insert_sorted(list.entries, entry)


## Removes all handlers registered with `owner`.
func unregister_owner(owner: Object) -> void:
	if owner == null:
		return
	var empty_hooks: Array[StringName] = []
	for hook_key: Variant in _handlers.keys():
		var hook: StringName = hook_key
		var list: HookList = _handlers[hook]
		if _remove_owner_from_list(list, owner):
			empty_hooks.append(hook)
	for hook: StringName in empty_hooks:
		_handlers.erase(hook)


## Executes valid handlers for `hook` until completion or `ctx.stopped` becomes true.
func run(hook: StringName, ctx: HookContext) -> HookContext:
	if ctx == null:
		push_error("HookBus.run: ctx must not be null")
		return null
	if not _handlers.has(hook):
		return ctx
	var list: HookList = _handlers[hook]
	var snapshot: Array[HookEntry] = list.entries.duplicate()
	for entry: HookEntry in snapshot:
		if ctx.stopped:
			break
		if not entry.handler.is_valid():
			continue
		if not list.entries.has(entry):
			continue
		entry.handler.call(ctx)
	_prune_invalid(hook)
	return ctx


## Prunes invalid callables for `hook` and returns whether any valid handlers remain.
func has_handlers(hook: StringName) -> bool:
	_prune_invalid(hook)
	return _handlers.has(hook)


func _get_or_create_list(hook: StringName) -> HookList:
	if _handlers.has(hook):
		var existing: HookList = _handlers[hook]
		return existing
	var created: HookList = HookList.new()
	_handlers[hook] = created
	return created


func _insert_sorted(entries: Array[HookEntry], entry: HookEntry) -> void:
	var insert_at: int = entries.size()
	for i: int in range(entries.size()):
		var existing: HookEntry = entries[i]
		var earlier_priority: bool = entry.priority < existing.priority
		var earlier_order: bool = entry.priority == existing.priority and entry.order < existing.order
		if earlier_priority or earlier_order:
			insert_at = i
			break
	entries.insert(insert_at, entry)


func _remove_owner_from_list(list: HookList, owner: Object) -> bool:
	var kept: Array[HookEntry] = []
	for entry: HookEntry in list.entries:
		if not entry.handler.is_valid():
			continue
		if is_instance_valid(entry.owner) and entry.owner == owner:
			continue
		kept.append(entry)
	list.entries = kept
	return kept.is_empty()


func _prune_invalid(hook: StringName) -> void:
	if not _handlers.has(hook):
		return
	var list: HookList = _handlers[hook]
	var kept: Array[HookEntry] = []
	for entry: HookEntry in list.entries:
		if entry.handler.is_valid():
			kept.append(entry)
	if kept.is_empty():
		_handlers.erase(hook)
	else:
		list.entries = kept


class HookEntry extends RefCounted:
	var handler: Callable
	var priority: int = 0
	var owner: Object = null
	var order: int = 0

	func _init(
		p_handler: Callable,
		p_priority: int,
		p_owner: Object,
		p_order: int
	) -> void:
		handler = p_handler
		priority = p_priority
		owner = p_owner
		order = p_order


class HookList extends RefCounted:
	var entries: Array[HookEntry] = []
