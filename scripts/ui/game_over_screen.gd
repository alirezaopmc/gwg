class_name GameOverScreen
extends Control
## End-of-run summary screen showing final score, stage reached, and taken modifiers.

signal return_requested

var _score: int = 0
var _stage: int = 0
var _taken: Dictionary[StringName, int] = {}
var _has_summary: bool = false

@onready var _score_label: Label = $Center/Panel/VBox/ScoreLabel as Label
@onready var _stage_label: Label = $Center/Panel/VBox/StageLabel as Label
@onready var _modifiers_label: Label = $Center/Panel/VBox/ModifiersLabel as Label
@onready var _return_button: Button = $Center/Panel/VBox/ReturnButton as Button


func _ready() -> void:
	_return_button.pressed.connect(_on_return_pressed)
	if _has_summary:
		_apply_summary()


## Populates the summary labels with run `score`, `stage`, and modifier stacks `taken`.
func show_summary(score: int, stage: int, taken: Dictionary[StringName, int]) -> void:
	_score = score
	_stage = stage
	_taken = taken.duplicate()
	_has_summary = true
	if is_node_ready():
		_apply_summary()


func _apply_summary() -> void:
	_score_label.text = "Score: %d" % _score
	_stage_label.text = "Stage Reached: %d" % _stage
	if _taken.is_empty():
		_modifiers_label.text = "None"
		return
	var lines: Array[String] = []
	for mod_id: StringName in _taken:
		lines.append("%s x%d" % [String(mod_id), _taken[mod_id]])
	lines.sort()
	_modifiers_label.text = "\n".join(PackedStringArray(lines))


func _on_return_pressed() -> void:
	return_requested.emit()
