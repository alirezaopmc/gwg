class_name GoldenAppleModifier
extends Modifier
## Gives each spawned regular food a chance to become Golden Food.

const GOLDEN_CHANCE: float = 0.15

@export var golden_food: FoodDef


func _on_setup() -> void:
	hook(Hooks.CHOOSE_FOOD_SPAWN, _on_choose_food_spawn)


func _on_choose_food_spawn(ctx: HookContext) -> void:
	var sctx: SpawnContext = ctx as SpawnContext
	if sctx == null or golden_food == null:
		return
	if services.world != null and services.world.rng.randf() < GOLDEN_CHANCE:
		sctx.def = golden_food
