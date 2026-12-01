extends TestCase
## Integration tests for Food Rain and Blackout timed events.

const FOOD_RAIN_DEF: EventDef = preload("res://resources/events/food_rain.tres")
const BLACKOUT_DEF: EventDef = preload("res://resources/events/blackout.tres")


func test_food_rain_spawns_five() -> void:
	var rig: _TestRig = _make_rig()
	var event: GameEvent = rig.host.start_event(FOOD_RAIN_DEF)

	assert_true(event != null, "food rain event should start")
	assert_eq(rig.world.board.items.size(), 6, "1 regular food + 5 rain items")
	_free_rig(rig)


func test_food_rain_cleans_up() -> void:
	var rig: _TestRig = _make_rig()
	var reg: BoardItem = rig.world.regular_food
	assert_true(reg != null, "regular food should exist before event")
	rig.host.start_event(FOOD_RAIN_DEF)
	assert_eq(rig.world.board.items.size(), 6, "food rain should add 5 items")

	rig.host.end_event()
	assert_eq(rig.world.board.items.size(), 1, "only 1 item should remain after event ends")
	if reg != null:
		assert_eq(rig.world.board.item_at(reg.cell), reg, "remaining item should be regular_food")
	_free_rig(rig)


func test_rain_food_counts_for_goal_without_respawn() -> void:
	var rig: _TestRig = _make_rig()
	var reg: BoardItem = rig.world.regular_food
	var event: GameEvent = rig.host.start_event(FOOD_RAIN_DEF)
	var rain_item: BoardItem = _find_rain_item(rig.world, event)
	assert_true(rain_item != null, "expected a rain food item on the board")
	if rain_item == null:
		_free_rig(rig)
		return

	var dir: Vector2i = Vector2i.RIGHT
	if not rig.world.board.is_inside(rain_item.cell - dir):
		dir = Vector2i.LEFT
	rig.world.snake.reset(rain_item.cell - dir, 1, dir)

	Rules.step(rig.world)
	assert_eq(rig.world.run.food_eaten, 1, "eating rain food should increment food_eaten")
	assert_eq(rig.world.regular_food, reg, "regular_food should not respawn when rain food is eaten")
	_free_rig(rig)


func test_blackout_tears_down_overlay() -> void:
	var rig: _TestRig = _make_rig()
	var event: GameEvent = rig.host.start_event(BLACKOUT_DEF)

	assert_true(event != null, "blackout event should start")
	assert_eq(rig.view.screen_fx.get_child_count(), 1, "blackout should attach overlay to screen_fx")

	rig.host.end_event()
	await tree.process_frame
	assert_eq(rig.view.screen_fx.get_child_count(), 0, "blackout teardown should clear screen_fx")
	_free_rig(rig)


func _make_rig() -> _TestRig:
	var rig: _TestRig = _TestRig.new()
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


func _free_rig(rig: _TestRig) -> void:
	rig.host.clear()
	if rig.root.get_parent() != null:
		rig.root.get_parent().remove_child(rig.root)
	rig.root.queue_free()


func _find_rain_item(world: World, source: Object) -> BoardItem:
	for cell: Vector2i in world.board.items:
		var item: BoardItem = world.board.items[cell]
		if item.source == source:
			return item
	return null


class _TestRig extends RefCounted:
	var world: World
	var view: ViewLayers
	var services: GameServices
	var host: EffectHost
	var root: Node
