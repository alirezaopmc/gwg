extends Modifier
## Test fixture modifier that adds `stacks` to food score and attaches a board visual.


func _on_setup() -> void:
	hook(Hooks.ON_FOOD_EATEN, _on_food_eaten)
	if services.view != null and services.view.board_overlay != null:
		var marker: Node2D = Node2D.new()
		marker.name = &"CountingMarker"
		add_visual(marker, services.view.board_overlay)


func _on_food_eaten(ctx: HookContext) -> void:
	var eat_ctx: EatContext = ctx as EatContext
	if eat_ctx != null:
		eat_ctx.score += stacks
