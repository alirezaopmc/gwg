class_name EventDef
extends Resource
## Definition resource for a timed stage event.

@export var id: StringName = &""
@export var display_name: String = ""
@export var icon: Texture2D
@export var duration_s: float = 8.0
@export var min_stage: int = 2
@export var weight: int = 1
@export var scene: PackedScene
