extends TestCase

const GAME_SCENE: PackedScene = preload("res://scenes/game/game.tscn")


func test_full_run_draft_events_pause_and_game_over() -> void:
	var game: Game = GAME_SCENE.instantiate() as Game
	tree.root.add_child(game)
	await tree.process_frame

	assert_true(game.title_screen.visible, "Starts on title screen")
	assert_false(game.tick_clock.running, "Clock stopped on title")

	# Start run
	game.title_screen.start_requested.emit()
	await tree.process_frame
	assert_false(game.title_screen.visible)
	assert_true(game.hud.visible)
	assert_true(game.tick_clock.running)
	assert_approx(game.tick_clock.interval, 0.1, 0.0001, "stage 1 runs at 1.5x speed (0.1s)")
	assert_eq(game.run_controller.world.run.stage, 1)

	# Pause and resume
	var pause_ev: InputEventAction = InputEventAction.new()
	pause_ev.action = &"pause"
	pause_ev.pressed = true
	game._unhandled_input(pause_ev)
	assert_true(game.pause_overlay.visible, "pause_overlay visible on pause")
	assert_false(game.tick_clock.running, "clock stopped on pause")
	assert_true(game.effect_host.paused, "host paused on pause")
	assert_true(game.event_director.paused, "director paused on pause")

	game.pause_overlay.resume_requested.emit()
	assert_false(game.pause_overlay.visible, "pause_overlay hidden on resume")
	assert_true(game.tick_clock.running, "clock running on resume")
	assert_false(game.effect_host.paused, "host unpaused on resume")
	assert_false(game.event_director.paused, "director unpaused on resume")

	# HUD pause button also pauses cleanly
	game.hud.pause_requested.emit()
	assert_true(game.pause_overlay.visible, "HUD pause_requested opens pause overlay")
	game.pause_overlay.resume_requested.emit()
	assert_false(game.pause_overlay.visible, "resume returns to playing")

	# Clear stage 1 -> Draft
	var world: World = game.run_controller.world
	world.run.food_eaten = world.config.goal_for(1) - 1
	var ahead: Vector2i = world.snake.head() + world.snake.direction
	TestWorlds.place_food(world, ahead)
	game.run_controller.step()
	assert_true(game.draft_screen.visible, "Draft shown after stage 1 clear")
	assert_false(game.tick_clock.running, "Clock stopped during draft")

	# Pick card 0 -> Stage 2
	game.draft_screen.pick_index(0)
	assert_false(game.draft_screen.visible, "Draft hidden after pick")
	assert_eq(game.run_controller.world.run.stage, 2, "Stage advanced to 2")
	assert_eq(game.effect_host.modifiers().size(), 1, "Modifier added")
	assert_true(game.tick_clock.running, "Clock running in stage 2")

	# Trigger Food Rain in Stage 2, then clear stage 2 -> event must end cleanly
	game.event_director.advance(EventDirector.MAX_DELAY + 1.0)
	assert_true(game.effect_host.active_event() != null, "Event starts at stage 2")
	world.run.food_eaten = world.config.goal_for(2) - 1
	var ahead2: Vector2i = world.snake.head() + world.snake.direction
	if world.board.item_at(ahead2) != null and world.board.item_at(ahead2).def.blocks:
		world.board.remove_item(world.board.item_at(ahead2))
	TestWorlds.place_food(world, ahead2)
	game.run_controller.step()
	assert_true(game.effect_host.active_event() == null, "Active event ends on stage clear")
	assert_true(game.draft_screen.visible, "Draft shown after stage 2")

	# Pick card 0 -> Stage 3, test Blackout starts and cleans up on death
	game.draft_screen.pick_index(0)
	assert_eq(game.run_controller.world.run.stage, 3, "Stage advanced to 3")
	var blackout_def: EventDef = load("res://resources/events/blackout.tres") as EventDef
	var before_fx: int = game.screen_fx.get_child_count()
	game.effect_host.start_event(blackout_def)
	assert_eq(game.screen_fx.get_child_count(), before_fx + 1, "Blackout added ScreenFx overlay")

	# Force a fatal collision (clear Second Wind if drafted so death isn't cancelled)
	if game.effect_host.stacks_of(&"second_wind") > 0:
		game.effect_host.clear()
	world.snake.reset(Vector2i(world.board.size.x - 1, 8), 3, Vector2i.RIGHT)
	if game.effect_host.stacks_of(&"wraparound") == 0:
		game.run_controller.step()
		await tree.process_frame
		assert_true(game.game_over_screen.visible, "Game over shown on death")
		assert_eq(game.effect_host.modifiers().size(), 0, "Modifiers cleared on game over")
		assert_true(game.effect_host.active_event() == null, "Events cleared on game over")
		game.game_over_screen.return_requested.emit()
		assert_true(game.title_screen.visible, "Returns to title")

	game.effect_host.clear()
	tree.root.remove_child(game)
	game.queue_free()
	await tree.process_frame
