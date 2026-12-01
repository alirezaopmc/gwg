class_name RunController
extends Node
## Drives simulation ticks via `TickClock` and emits run lifecycle signals.

signal stage_started(stage: int)
signal ticked(result: TickResult)
signal score_changed(score: int)
signal stage_cleared(stage: int)
signal died(result: TickResult)

@export var config: RunConfig
@export var clock: TickClock

var world: World


func _ready() -> void:
	assert(clock != null, "RunController: clock must be assigned")
	if not clock.ticked.is_connected(_on_clock_ticked):
		clock.ticked.connect(_on_clock_ticked)


## Starts a fresh run with `p_seed` and enters stage 1.
func start_run(p_seed: int) -> void:
	assert(config != null, "RunController.start_run: config must be assigned")
	world = World.new(config, p_seed)
	world.start_run()
	score_changed.emit(world.run.score)
	start_stage()


## Advances to the next stage, syncs tick interval, and emits `stage_started`.
func start_stage() -> void:
	assert(world != null, "RunController.start_stage: world is null")
	world.start_stage()
	if clock != null:
		clock.interval = world.tick_interval()
		clock.reset_accumulator()
	stage_started.emit(world.run.stage)


## Updates `clock.interval` from `world.tick_interval()`.
func refresh_interval() -> void:
	if world != null and clock != null:
		clock.interval = world.tick_interval()


## Executes one simulation step via `Rules.step` and emits outcome signals.
func step() -> TickResult:
	assert(world != null, "RunController.step: world is null")
	var result: TickResult = Rules.step(world)
	ticked.emit(result)
	if result.score_delta != 0:
		score_changed.emit(world.run.score)
	if result.died:
		set_running(false)
		died.emit(result)
	elif result.stage_cleared:
		set_running(false)
		stage_cleared.emit(world.run.stage)
	return result


## Enables or pauses the connected `TickClock`.
func set_running(on: bool) -> void:
	if clock != null:
		clock.running = on


func _on_clock_ticked() -> void:
	step()
