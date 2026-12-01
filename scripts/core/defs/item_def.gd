class_name ItemDef
extends Resource
## Base definition for items that can be placed on the game board.

@export var id: StringName = &""
@export var view_scene: PackedScene
@export var blocks: bool = false


## Called when the snake enters this item's cell; overridden by subclasses.
func on_contact(_ctx: ContactContext) -> void:
	pass
