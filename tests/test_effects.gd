extends TestCase

const COUNTING_SCRIPT: GDScript = preload("res://tests/fixtures/counting_modifier.gd")


func test_modifier_hooks_apply() -> void:
	var rig: TestRig = _make_rig()
	var def: ModifierDef = _make_counting_def()
	rig.host.add_modifier(def)
	TestWorlds.place_food(rig.world, rig.world.snake.head() + Vector2i.RIGHT)

	Rules.step(rig.world)
	assert_eq(rig.world.run.score, 2, "base food 1 + counting modifier 1")
	_free_rig(rig)


func test_taking_again_stacks_single_instance() -> void:
	var rig: TestRig = _make_rig()
	var def: ModifierDef = _make_counting_def(3)
	var first: Modifier = rig.host.add_modifier(def)
	var second: Modifier = rig.host.add_modifier(def)

	assert_eq(first, second, "taking the same modifier stacks the existing node")
	assert_eq(rig.host.get_child_count(), 1)
	assert_eq(rig.host.modifiers().size(), 1)
	assert_eq(rig.host.stacks_of(&"counting"), 2)

	TestWorlds.place_food(rig.world, rig.world.snake.head() + Vector2i.RIGHT)
	Rules.step(rig.world)
	assert_eq(rig.world.run.score, 3, "base food 1 + 2 modifier stacks")
	_free_rig(rig)


func test_teardown_removes_hooks_and_visuals() -> void:
	var rig: TestRig = _make_rig()
	var def: ModifierDef = _make_counting_def()
	rig.host.add_modifier(def)

	assert_true(rig.world.hooks.has_handlers(Hooks.ON_FOOD_EATEN))
	assert_eq(rig.view.board_overlay.get_child_count(), 1)

	rig.host.clear()
	await tree.process_frame

	assert_false(rig.world.hooks.has_handlers(Hooks.ON_FOOD_EATEN))
	assert_eq(rig.view.board_overlay.get_child_count(), 0)
	assert_eq(rig.host.modifiers().size(), 0)
	_free_rig(rig)


func test_event_expires_after_duration() -> void:
	var rig: TestRig = _make_rig()
	var def: EventDef = _make_event_def(1.0)
	var ended: Array[EventDef] = []
	rig.host.event_ended.connect(func(ended_def: EventDef) -> void: ended.append(ended_def))

	rig.host.paused = false
	var event: GameEvent = rig.host.start_event(def)
	assert_true(event != null)

	rig.host.advance(0.6)
	assert_eq(rig.host.active_event(), event)
	assert_eq(ended.size(), 0)

	rig.host.advance(0.6)
	assert_eq(rig.host.active_event(), null)
	assert_eq(ended, [def])
	_free_rig(rig)


func test_paused_host_freezes_event() -> void:
	var rig: TestRig = _make_rig()
	var def: EventDef = _make_event_def(1.0)
	rig.host.paused = true
	rig.host.start_event(def)

	rig.host.advance(5.0)
	assert_true(rig.host.active_event() != null)
	assert_approx(rig.host.active_event().remaining, 1.0)
	_free_rig(rig)


func test_end_event_tears_down() -> void:
	var rig: TestRig = _make_rig()
	var def: EventDef = _make_event_def(5.0)
	var ended: Array[EventDef] = []
	rig.host.event_ended.connect(func(ended_def: EventDef) -> void: ended.append(ended_def))

	var event: GameEvent = rig.host.start_event(def)
	event.hook(Hooks.ON_TICK_BEGIN, func(_ctx: HookContext) -> void: pass)
	assert_true(rig.world.hooks.has_handlers(Hooks.ON_TICK_BEGIN))

	rig.host.end_event()
	assert_eq(rig.host.active_event(), null)
	assert_eq(ended, [def])
	assert_false(rig.world.hooks.has_handlers(Hooks.ON_TICK_BEGIN))
	_free_rig(rig)


func test_spawned_items_removed_with_source() -> void:
	var rig: TestRig = _make_rig()
	var source: Node = Node.new()
	var extra_def: ItemDef = ItemDef.new()
	extra_def.id = &"spark"
	var cell_a: Vector2i = rig.world.board.random_free_cell(rig.world.rng, rig.world.snake)
	var item_a: BoardItem = rig.services.spawn_item(extra_def, cell_a, source)
	var cell_b: Vector2i = rig.world.board.random_free_cell(rig.world.rng, rig.world.snake)
	var item_b: BoardItem = rig.services.spawn_item(extra_def, cell_b, source)

	assert_true(item_a != null and item_b != null, "both spawned items placed")
	assert_eq(rig.world.board.items.size(), 3, "regular food plus 2 spawned items")

	rig.services.remove_items_from(source)
	assert_eq(rig.world.board.items.size(), 1, "only regular food remains after remove_items_from")

	source.free()
	_free_rig(rig)


func _make_rig() -> TestRig:
	var rig: TestRig = TestRig.new()
	rig.world = TestWorlds.make(1)
	rig.world.start_run()
	rig.world.start_stage()

	rig.root = Node.new()
	rig.view = ViewLayers.new()
	rig.view.board_overlay = Node2D.new()
	rig.view.snake_fx = Node2D.new()
	rig.view.screen_fx = CanvasLayer.new()
	rig.root.add_child(rig.view.board_overlay)
	rig.root.add_child(rig.view.snake_fx)
	rig.root.add_child(rig.view.screen_fx)

	rig.services = GameServices.new()
	rig.services.world = rig.world
	rig.services.view = rig.view

	rig.host = EffectHost.new()
	rig.host.setup(rig.services)
	rig.root.add_child(rig.host)
	tree.root.add_child(rig.root)
	return rig


func _free_rig(rig: TestRig) -> void:
	rig.host.clear()
	if rig.root.get_parent() != null:
		rig.root.get_parent().remove_child(rig.root)
	rig.root.queue_free()


func _make_counting_def(max_stacks: int = 1) -> ModifierDef:
	var proto: Node = COUNTING_SCRIPT.new() as Node
	var packed: PackedScene = PackedScene.new()
	var err: Error = packed.pack(proto)
	assert_eq(err, OK, "pack counting modifier scene")
	proto.free()

	var def: ModifierDef = ModifierDef.new()
	def.id = &"counting"
	def.display_name = "Counting"
	def.max_stacks = max_stacks
	def.scene = packed
	return def


func _make_event_def(duration_s: float) -> EventDef:
	var proto: GameEvent = GameEvent.new()
	var packed: PackedScene = PackedScene.new()
	var err: Error = packed.pack(proto)
	assert_eq(err, OK, "pack game event scene")
	proto.free()

	var def: EventDef = EventDef.new()
	def.id = &"test_event"
	def.display_name = "Test Event"
	def.duration_s = duration_s
	def.scene = packed
	return def


class TestRig extends RefCounted:
	var world: World
	var view: ViewLayers
	var services: GameServices
	var host: EffectHost
	var root: Node
