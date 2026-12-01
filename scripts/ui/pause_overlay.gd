class_name PauseOverlay
extends Control
## Semi-transparent pause modal with a Resume button.

signal resume_requested

@onready var _resume_button: Button = $Center/Panel/VBox/ResumeButton as Button


func _ready() -> void:
	_resume_button.pressed.connect(_on_resume_pressed)


func _on_resume_pressed() -> void:
	resume_requested.emit()
