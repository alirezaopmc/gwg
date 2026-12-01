extends TestCase

var _log: PackedStringArray = PackedStringArray()


func before_each() -> void:
	_log = PackedStringArray()


func test_runs_by_priority_then_registration_order() -> void:
	var bus: HookBus = HookBus.new()
	bus.register(&"h", func(_c: HookContext) -> void: _log.append("b"), 10)
	bus.register(&"h", func(_c: HookContext) -> void: _log.append("a"), 0)
	bus.register(&"h", func(_c: HookContext) -> void: _log.append("c"), 10)
	bus.run(&"h", HookContext.new())
	assert_eq(_log, PackedStringArray(["a", "b", "c"]))


func test_stopped_ends_chain() -> void:
	var bus: HookBus = HookBus.new()
	bus.register(&"h", func(c: HookContext) -> void: c.stopped = true)
	bus.register(&"h", func(_c: HookContext) -> void: _log.append("x"), 1)
	bus.run(&"h", HookContext.new())
	assert_eq(_log.size(), 0)


func test_unregister_owner_removes_only_its_handlers() -> void:
	var bus: HookBus = HookBus.new()
	var owner: RefCounted = RefCounted.new()
	bus.register(&"h", func(_c: HookContext) -> void: _log.append("owned"), 0, owner)
	bus.register(&"h", func(_c: HookContext) -> void: _log.append("free"))
	bus.unregister_owner(owner)
	bus.run(&"h", HookContext.new())
	assert_eq(_log, PackedStringArray(["free"]))


func test_skips_invalid_callables() -> void:
	var bus: HookBus = HookBus.new()
	var node: Node = Node.new()
	bus.register(&"h", node.queue_free, 0, node)
	node.free()
	bus.run(&"h", HookContext.new())
	assert_false(bus.has_handlers(&"h"))
