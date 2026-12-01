class_name DraftScreen
extends Control
## Between-stage modal offering up to 3 ModifierDef draft cards.

signal picked(def: ModifierDef)

const DRAFT_CARD_SCENE: PackedScene = preload("res://scenes/ui/draft_card.tscn")

var _choices: Array[ModifierDef] = []

@onready var _cards_container: HBoxContainer = $Center/VBox/CardsContainer as HBoxContainer


## Populates the draft screen with `choices` (up to 3) and clears previous cards.
func show_choices(choices: Array[ModifierDef]) -> void:
	_clear_cards()
	_choices = choices.duplicate()
	for i: int in range(_choices.size()):
		var def: ModifierDef = _choices[i]
		if def == null:
			continue
		var card: DraftCard = DRAFT_CARD_SCENE.instantiate() as DraftCard
		assert(card != null, "DraftScreen: draft_card.tscn root must be DraftCard")
		_cards_container.add_child(card)
		card.setup(def, i)
		card.chosen.connect(_on_card_chosen)


## Picks the modifier at 0-based `index` if it exists in the current choices.
func pick_index(index: int) -> void:
	if index < 0 or index >= _choices.size():
		return
	var def: ModifierDef = _choices[index]
	if def != null:
		picked.emit(def)


func _clear_cards() -> void:
	for child: Node in _cards_container.get_children():
		_cards_container.remove_child(child)
		child.queue_free()


func _on_card_chosen(def: ModifierDef) -> void:
	picked.emit(def)
