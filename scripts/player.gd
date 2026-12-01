class_name Player
extends CharacterBody2D
## Top-down player moved with the arrow keys (ui_* actions).

@export var speed: float = 300.0


func _physics_process(_delta: float) -> void:
	var direction: Vector2 = Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	velocity = direction * speed
	move_and_slide()

	var bounds: Rect2 = get_viewport_rect()
	position = position.clamp(bounds.position, bounds.end)
