class_name Effect
extends Node
## Base node for active modifiers and timed events managed by EffectHost.

var services: GameServices
var stacks: int = 1

var _visuals: Array[Node] = []
var _torn_down: bool = false


## Initializes this effect with services and invokes _on_setup.
func setup(p_services: GameServices) -> void:
	assert(p_services != null, "Effect.setup: services must not be null")
	services = p_services
	_on_setup()


## Unregisters all owned hooks, runs _on_teardown, frees visuals, and queues node deletion.
func teardown() -> void:
	if _torn_down:
		return
	_torn_down = true
	if services != null and services.world != null:
		services.world.hooks.unregister_owner(self)
	_on_teardown()
	_free_visuals()
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()


## Registers a hook handler owned by this effect so teardown removes it automatically.
func hook(hook_name: StringName, handler: Callable, priority: int = 0) -> void:
	if services == null or services.world == null:
		push_error("Effect.hook: services.world must be set")
		return
	services.world.hooks.register(hook_name, handler, priority, self)


## Attaches node to layer and tracks it for automatic removal on teardown.
func add_visual(node: Node, layer: Node) -> void:
	if node == null:
		push_warning("Effect.add_visual: node is null")
		return
	if layer == null:
		push_warning("Effect.add_visual: layer is null")
		node.queue_free()
		return
	layer.add_child(node)
	_visuals.append(node)


## Virtual lifecycle hook invoked once when the effect is set up.
func _on_setup() -> void:
	pass


## Virtual lifecycle hook invoked once during teardown before visuals are freed.
func _on_teardown() -> void:
	pass


## Virtual callback invoked when an existing modifier receives another stack.
func on_stacks_changed() -> void:
	pass


func _free_visuals() -> void:
	for visual: Node in _visuals:
		if not is_instance_valid(visual):
			continue
		if visual.get_parent() != null:
			visual.get_parent().remove_child(visual)
		visual.queue_free()
	_visuals.clear()
