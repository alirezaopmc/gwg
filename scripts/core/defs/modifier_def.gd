class_name ModifierDef
extends Resource
## Definition resource for a draftable run modifier.

enum Rarity { COMMON, RARE, EPIC }

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var icon: Texture2D
@export var rarity: Rarity = Rarity.COMMON
@export var max_stacks: int = 1
@export var incompatible_with: Array[StringName] = []
@export var scene: PackedScene
