class_name FoodDef
extends ItemDef
## Item definition for edible food that awards score and growth.

@export var score: int = 1
@export var growth: int = 1
@export var counts_for_goal: bool = true


## Populates contact outcome fields for edible food.
func on_contact(ctx: ContactContext) -> void:
	ctx.score = score
	ctx.growth = growth
	ctx.is_food = true
