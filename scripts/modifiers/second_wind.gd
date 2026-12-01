class_name SecondWindModifier
extends Modifier
## Cancels the first fatal collision each stage with a hitstop and head flash.

const HITSTOP_SECONDS: float = 0.4
const FLASH_DURATION_S: float = 0.35
const FLASH_HALF_SIZE: float = BoardLayout.CELL_SIZE * 0.5

var _used_this_stage: bool = false


func _on_setup() -> void:
	hook(Hooks.ON_DEATH, _on_death)
	hook(Hooks.ON_STAGE_START, _on_stage_start)


func _on_stage_start(_ctx: HookContext) -> void:
	_used_this_stage = false


func _on_death(ctx: HookContext) -> void:
	if _used_this_stage:
		return
	var dctx: DeathContext = ctx as DeathContext
	if dctx == null or dctx.cancelled:
		return
	dctx.cancelled = true
	_used_this_stage = true
	services.request_hitstop(HITSTOP_SECONDS)
	_spawn_flash()


func _spawn_flash() -> void:
	if services.view == null or services.view.snake_fx == null:
		return
	if services.world == null or not services.view.snake_fx.is_inside_tree():
		return
	var flash: Polygon2D = Polygon2D.new()
	flash.polygon = PackedVector2Array([
		Vector2(-FLASH_HALF_SIZE, -FLASH_HALF_SIZE),
		Vector2(FLASH_HALF_SIZE, -FLASH_HALF_SIZE),
		Vector2(FLASH_HALF_SIZE, FLASH_HALF_SIZE),
		Vector2(-FLASH_HALF_SIZE, FLASH_HALF_SIZE),
	])
	flash.color = Color.WHITE
	flash.position = BoardLayout.cell_center(services.world.snake.head())
	services.view.snake_fx.add_child(flash)
	var tween: Tween = flash.create_tween()
	tween.tween_property(flash, ^"modulate:a", 0.0, FLASH_DURATION_S)
	tween.tween_callback(flash.queue_free)
