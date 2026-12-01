extends TestCase
## Unit tests for `EventDirector` scheduling, stage eligibility, overlap, and pause behavior.


class _Harness extends RefCounted:
	var world: World
	var host: EffectHost
	var director: EventDirector
	var pool: EventPool
	var nodes: Array[Node] = []

	func teardown() -> void:
		if is_instance_valid(host):
			host.clear()
		for node: Node in nodes:
			if is_instance_valid(node):
				if node.get_parent() != null:
					node.get_parent().remove_child(node)
				node.queue_free()
		nodes.clear()


func test_no_event_before_delay() -> void:
	var h: _Harness = _make_harness()
	var def: EventDef = _make_event_def(&"early", 1)
	h.pool.events.append(def)
	h.director.setup(h.pool, h.host, h.world)
	h.director.paused = false

	h.director.advance(EventDirector.MIN_DELAY - 0.1)
	assert_true(h.host.active_event() == null, "no event should start before MIN_DELAY")
	h.teardown()


func test_starts_eligible_event_after_delay() -> void:
	var h: _Harness = _make_harness()
	h.world.start_stage()
	var def: EventDef = _make_event_def(&"stage_two", 2)
	h.pool.events.append(def)
	h.director.setup(h.pool, h.host, h.world)
	h.director.paused = false

	h.director.advance(EventDirector.MAX_DELAY + 0.1)
	var active: GameEvent = h.host.active_event()
	assert_true(active != null, "eligible stage 2 event should start after MAX_DELAY")
	if active != null:
		assert_eq(active.def, def, "active event def should match eligible def")
	h.teardown()


func test_skips_ineligible_stage() -> void:
	var h: _Harness = _make_harness()
	var def: EventDef = _make_event_def(&"stage_two_only", 2)
	h.pool.events.append(def)
	h.director.setup(h.pool, h.host, h.world)
	h.director.paused = false

	h.director.advance(EventDirector.MAX_DELAY + 0.1)
	assert_true(h.host.active_event() == null, "stage 2 event should not start on stage 1")
	h.teardown()


func test_does_not_overlap() -> void:
	var h: _Harness = _make_harness()
	var first_def: EventDef = _make_event_def(&"first", 1, 10.0)
	var second_def: EventDef = _make_event_def(&"second", 1, 10.0)
	h.pool.events.append(second_def)
	h.host.start_event(first_def)

	var started_count: Array[int] = [0]
	h.host.event_started.connect(func(_ev: GameEvent) -> void: started_count[0] += 1)
	h.director.setup(h.pool, h.host, h.world)
	h.director.paused = false

	h.director.advance(EventDirector.MAX_DELAY + 0.1)
	assert_eq(started_count[0], 0, "director must not start another event while one is active")
	var active: GameEvent = h.host.active_event()
	assert_true(active != null, "original active event should still be running")
	if active != null:
		assert_eq(active.def, first_def, "active event should remain the first event")
	h.teardown()


func test_paused_director_does_not_fire() -> void:
	var h: _Harness = _make_harness()
	var def: EventDef = _make_event_def(&"paused_event", 1)
	h.pool.events.append(def)
	h.director.setup(h.pool, h.host, h.world)
	h.director.paused = true

	h.director.advance(100.0)
	assert_true(h.host.active_event() == null, "paused director must not start any event")
	h.teardown()


func _make_harness() -> _Harness:
	var h: _Harness = _Harness.new()
	h.world = TestWorlds.make(1)
	h.world.start_run()
	h.world.start_stage()

	var layers: ViewLayers = ViewLayers.new()
	layers.board_overlay = Node2D.new()
	layers.snake_fx = Node2D.new()
	layers.screen_fx = CanvasLayer.new()

	var services: GameServices = GameServices.new()
	services.world = h.world
	services.view = layers

	h.host = EffectHost.new()
	h.host.setup(services)

	h.pool = EventPool.new()
	h.director = EventDirector.new()

	h.nodes.append(layers.board_overlay)
	h.nodes.append(layers.snake_fx)
	h.nodes.append(layers.screen_fx)
	h.nodes.append(h.host)
	h.nodes.append(h.director)
	for node: Node in h.nodes:
		tree.root.add_child(node)

	return h


func _make_event_def(
	p_id: StringName,
	p_min_stage: int,
	p_duration: float = 10.0,
	p_weight: int = 1
) -> EventDef:
	var proto: GameEvent = GameEvent.new()
	var scene: PackedScene = PackedScene.new()
	scene.pack(proto)
	proto.free()

	var def: EventDef = EventDef.new()
	def.id = p_id
	def.display_name = String(p_id)
	def.min_stage = p_min_stage
	def.duration_s = p_duration
	def.weight = p_weight
	def.scene = scene
	return def
