class_name DraftCard
extends PanelContainer
## Selectable modifier card displayed inside DraftScreen.

signal chosen(def: ModifierDef)

const RARITY_LABELS: Dictionary[int, String] = {
	ModifierDef.Rarity.COMMON: "COMMON",
	ModifierDef.Rarity.RARE: "RARE",
	ModifierDef.Rarity.EPIC: "EPIC",
}

const RARITY_COLORS: Dictionary[int, Color] = {
	ModifierDef.Rarity.COMMON: Color(0.62, 0.66, 0.76, 1.0),
	ModifierDef.Rarity.RARE: Color(0.37, 0.71, 1.0, 1.0),
	ModifierDef.Rarity.EPIC: Color(0.980392, 0.780392, 0.25098, 1.0),
}

var _def: ModifierDef
var _index: int = 0

@onready var _hint_label: Label = $VBox/Header/HintLabel as Label
@onready var _rarity_label: Label = $VBox/Header/RarityLabel as Label
@onready var _icon_rect: TextureRect = $VBox/IconCenter/IconRect as TextureRect
@onready var _name_label: Label = $VBox/NameLabel as Label
@onready var _desc_label: Label = $VBox/DescriptionLabel as Label
@onready var _select_button: Button = $VBox/SelectButton as Button


func _ready() -> void:
	_select_button.pressed.connect(_on_select_pressed)
	if _def != null:
		_apply()


## Populates the card visuals from `p_def` and assigns the 0-based `index` key hint.
func setup(p_def: ModifierDef, index: int) -> void:
	_def = p_def
	_index = index
	if is_node_ready():
		_apply()


func _apply() -> void:
	_hint_label.text = "[%d]" % (_index + 1)
	if _def == null:
		_name_label.text = ""
		_rarity_label.text = ""
		_desc_label.text = ""
		_icon_rect.texture = null
		_select_button.disabled = true
		return
	_select_button.disabled = false
	_icon_rect.texture = _def.icon
	_name_label.text = _def.display_name
	_desc_label.text = _def.description
	var rarity_key: int = int(_def.rarity)
	_rarity_label.text = RARITY_LABELS[rarity_key] if RARITY_LABELS.has(rarity_key) else "COMMON"
	var rarity_color: Color = RARITY_COLORS[rarity_key] if RARITY_COLORS.has(rarity_key) else Color.WHITE
	_rarity_label.add_theme_color_override(&"font_color", rarity_color)


func _on_select_pressed() -> void:
	if _def != null:
		chosen.emit(_def)
