class_name GluttonModifier
extends Modifier
## Adds +1 score and +1 growth per stack whenever food is eaten.


func _on_setup() -> void:
	hook(Hooks.ON_FOOD_EATEN, _on_food_eaten)


func _on_food_eaten(ctx: HookContext) -> void:
	var ectx: EatContext = ctx as EatContext
	if ectx == null:
		return
	ectx.score += stacks
	ectx.growth += stacks
