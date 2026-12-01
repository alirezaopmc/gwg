extends TestCase

const WRAPAROUND_PATH: String = "res://resources/modifiers/wraparound.tres"
const GLUTTON_PATH: String = "res://resources/modifiers/glutton.tres"
const SLOW_TIME_PATH: String = "res://resources/modifiers/slow_time.tres"


func test_wraparound_wraps_right_edge() -> void:
	var rig: TestRig = _make_rig()
	var def: ModifierDef = load(WRAPAROUND_PATH) as ModifierDef
	assert_true(def != null, "wraparound.tres loads as ModifierDef")
	rig.host.add_modifier(def)
	assert_eq(rig.view.board_overlay.get_child_count(), 1, "wraparound border visual attached")

	TestWorlds.place_food(rig.world, Vector2i(0, 0))
	rig.world.snake.reset(Vector2i(29, 8), 3, Vector2i.RIGHT)

	var res: TickResult = Rules.step(rig.world)
	assert_false(res.died, "snake does not die at right edge")
	assert_true(res.moved, "snake moves onto wrapped cell")
	assert_eq(rig.world.snake.head(), Vector2i(0, 8), "head wraps from (29, 8) to (0, 8)")
	_free_rig(rig)


func test_glutton_two_stacks() -> void:
	var rig: TestRig = _make_rig()
	var def: ModifierDef = load(GLUTTON_PATH) as ModifierDef
	assert_true(def != null, "glutton.tres loads as ModifierDef")
	rig.host.add_modifier(def)
	rig.host.add_modifier(def)

	TestWorlds.place_food(rig.world, rig.world.snake.head() + Vector2i.RIGHT)
	var res: TickResult = Rules.step(rig.world)
	assert_false(res.died)
	assert_eq(rig.world.run.score, 3, "base food 1 + 2 glutton stacks")
	assert_eq(rig.world.snake.pending_growth, 3, "base growth 1 + 2 glutton stacks")
	_free_rig(rig)


func test_slow_time_interval_and_refresh() -> void:
	var rig: TestRig = _make_rig()
	var def: ModifierDef = load(SLOW_TIME_PATH) as ModifierDef
	assert_true(def != null, "slow_time.tres loads as ModifierDef")

	var refresh_count: Array[int] = [0]
	rig.services.interval_refresh_requested.connect(func() -> void: refresh_count[0] += 1)

	rig.host.add_modifier(def)
	rig.host.add_modifier(def)

	assert_eq(refresh_count[0], 2, "interval_refresh_requested emitted on setup and stack change")
	assert_approx(rig.world.tick_interval(), 0.15 * 1.3225, 0.0001, "two stacks multiply interval by 1.15^2")
	assert_eq(rig.view.screen_fx.get_child_count(), 1, "slow time tint attached to screen_fx")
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
