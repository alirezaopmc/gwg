extends TestCase

const SECOND_WIND_PATH: String = "res://resources/modifiers/second_wind.tres"
const GOLDEN_APPLE_PATH: String = "res://resources/modifiers/golden_apple.tres"
const GOLDEN_FOOD_PATH: String = "res://resources/items/golden_food.tres"


func test_second_wind_saves_once_per_stage() -> void:
	var rig: TestRig = _make_rig()
	var def: ModifierDef = load(SECOND_WIND_PATH) as ModifierDef
	assert_true(def != null, "second_wind.tres loads as ModifierDef")
	rig.host.add_modifier(def)

	rig.world.snake.reset(Vector2i(rig.world.board.size.x - 1, 8), 3, Vector2i.RIGHT)
	var first: TickResult = Rules.step(rig.world)
	assert_true(first.death_cancelled, "first fatal collision is cancelled")
	assert_false(first.died, "snake survives first fatal collision")
	assert_eq(rig.view.snake_fx.get_child_count(), 1, "head flash spawned in snake_fx")

	var second: TickResult = Rules.step(rig.world)
	assert_false(second.death_cancelled, "second fatal collision in same stage is not cancelled")
	assert_true(second.died, "second fatal collision kills snake")

	rig.world.start_stage()
	rig.world.snake.reset(Vector2i(rig.world.board.size.x - 1, 8), 3, Vector2i.RIGHT)
	var next_stage: TickResult = Rules.step(rig.world)
	assert_true(next_stage.death_cancelled, "second wind resets on start_stage")
	assert_false(next_stage.died, "snake survives first fatal collision in new stage")
	_free_rig(rig)


func test_second_wind_requests_hitstop() -> void:
	var rig: TestRig = _make_rig()
	var def: ModifierDef = load(SECOND_WIND_PATH) as ModifierDef
	assert_true(def != null, "second_wind.tres loads as ModifierDef")

	var requested: Array[float] = []
	rig.services.hitstop_requested.connect(func(seconds: float) -> void: requested.append(seconds))

	rig.host.add_modifier(def)
	rig.world.snake.reset(Vector2i(rig.world.board.size.x - 1, 8), 3, Vector2i.RIGHT)
	Rules.step(rig.world)

	assert_eq(requested.size(), 1, "hitstop requested once")
	assert_approx(requested[0], 0.4, 0.0001, "hitstop requested for 0.4s")
	_free_rig(rig)


func test_golden_apple_rate() -> void:
	var rig: TestRig = _make_rig()
	var def: ModifierDef = load(GOLDEN_APPLE_PATH) as ModifierDef
	assert_true(def != null, "golden_apple.tres loads as ModifierDef")
	rig.host.add_modifier(def)

	var golden_count: int = 0
	for _i: int in range(1000):
		rig.world.board.clear()
		var spawned: BoardItem = rig.world.spawn_regular_food()
		if spawned != null and spawned.def != null and spawned.def.id == &"golden_food":
			golden_count += 1

	assert_true(
		golden_count >= 100 and golden_count <= 200,
		"expected 100..200 golden spawns out of 1000, got %d" % golden_count
	)
	_free_rig(rig)


func test_golden_food_scores_five() -> void:
	var rig: TestRig = _make_rig()
	var golden_def: FoodDef = load(GOLDEN_FOOD_PATH) as FoodDef
	assert_true(golden_def != null, "golden_food.tres loads as FoodDef")
	assert_true(golden_def.view_scene != null, "golden_food.tres has view_scene")

	var view: Node2D = golden_def.view_scene.instantiate() as Node2D
	assert_true(view != null, "golden_food_view.tscn instantiates as Node2D")
	if view != null:
		view.free()

	var ahead: Vector2i = rig.world.snake.head() + Vector2i.RIGHT
	var existing: BoardItem = rig.world.board.item_at(ahead)
	if existing != null:
		rig.world.board.remove_item(existing)

	var item: BoardItem = BoardItem.new(ahead, golden_def)
	assert_true(rig.world.board.add_item(item), "golden food placed ahead of snake")

	var res: TickResult = Rules.step(rig.world)
	assert_false(res.died)
	assert_eq(rig.world.run.score, 5, "golden food awards 5 points")
	assert_eq(rig.world.snake.pending_growth, 1, "golden food grants 1 growth")
	assert_eq(rig.world.run.food_eaten, 1, "golden food counts for stage goal")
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


class TestRig extends RefCounted:
	var world: World
	var view: ViewLayers
	var services: GameServices
	var host: EffectHost
	var root: Node
