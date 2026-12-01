class_name TitleScreen
extends Control
## Full-rect title screen showing controls legend and a Start Run trigger.

signal start_requested

@onready var _start_button: Button = $Center/Panel/VBox/StartButton as Button


func _ready() -> void:
	_start_button.pressed.connect(_on_start_pressed)


func _on_start_pressed() -> void:
	start_requested.emit()
