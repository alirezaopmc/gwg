class_name Hud
extends Control
## Top HUD strip displaying score, stage, goal progress, modifier stacks, and active event timer.

signal pause_requested

const BADGE_ICON_SIZE: Vector2 = Vector2(24.0, 24.0)
const BADGE_SEPARATION: int = 4

var _controller: RunController
var _host: EffectHost
var _last_event: GameEvent
var _last_event_seconds: int = -1

@onready var _score_label: Label = $MarginContainer/Bar/ScoreLabel as Label
@onready var _stage_label: Label = $MarginContainer/Bar/StageLabel as Label
@onready var _goal_label: Label = $MarginContainer/Bar/GoalLabel as Label
@onready var _modifiers_box: HBoxContainer = $MarginContainer/Bar/ModifiersBox as HBoxContainer
@onready var _event_box: HBoxContainer = $MarginContainer/Bar/EventBox as HBoxContainer
@onready var _event_name_label: Label = $MarginContainer/Bar/EventBox/EventNameLabel as Label
@onready var _event_timer_label: Label = $MarginContainer/Bar/EventBox/EventTimerLabel as Label
@onready var _pause_button: Button = $MarginContainer/Bar/PauseButton as Button


func _ready() -> void:
	_pause_button.pressed.connect(_on_pause_pressed)
	if _controller != null or _host != null:
		_refresh_all()


func _exit_tree() -> void:
	_disconnect_signals()


func _process(_delta: float) -> void:
	_refresh_event()


## Binds run and effect sources, safely replacing any previous connections.
func setup(controller: RunController, host: EffectHost) -> void:
	_disconnect_signals()
	_controller = controller
	_host = host
	_last_event = null
	_last_event_seconds = -1
	_connect_signals()
	if is_node_ready():
		_refresh_all()


func _connect_signals() -> void:
	if _controller != null:
		_controller.stage_started.connect(_on_stage_started)
		_controller.ticked.connect(_on_ticked)
		_controller.score_changed.connect(_on_score_changed)
	if _host != null:
		_host.modifier_added.connect(_on_modifier_added)
		_host.event_started.connect(_on_event_started)
		_host.event_ended.connect(_on_event_ended)


func _disconnect_signals() -> void:
	if is_instance_valid(_controller):
		if _controller.stage_started.is_connected(_on_stage_started):
			_controller.stage_started.disconnect(_on_stage_started)
		if _controller.ticked.is_connected(_on_ticked):
			_controller.ticked.disconnect(_on_ticked)
		if _controller.score_changed.is_connected(_on_score_changed):
			_controller.score_changed.disconnect(_on_score_changed)
	if is_instance_valid(_host):
		if _host.modifier_added.is_connected(_on_modifier_added):
			_host.modifier_added.disconnect(_on_modifier_added)
		if _host.event_started.is_connected(_on_event_started):
			_host.event_started.disconnect(_on_event_started)
		if _host.event_ended.is_connected(_on_event_ended):
			_host.event_ended.disconnect(_on_event_ended)


func _refresh_all() -> void:
	if _controller != null and _controller.world != null:
		_refresh_score(_controller.world.run.score)
		_refresh_stage_and_goal()
	else:
		_refresh_score(0)
		_stage_label.text = "Stage 1"
		_goal_label.text = "0 / 0"
	_rebuild_modifiers()
	_refresh_event()


func _refresh_score(score: int) -> void:
	_score_label.text = "Score: %d" % score


func _refresh_stage_and_goal() -> void:
	if _controller == null or _controller.world == null:
		return
	var world: World = _controller.world
	var stage: int = world.run.stage
	var goal: int = world.config.goal_for(stage)
	_stage_label.text = "Stage %d" % stage
	_goal_label.text = "%d / %d" % [world.run.food_eaten, goal]


func _rebuild_modifiers() -> void:
	for child: Node in _modifiers_box.get_children():
		_modifiers_box.remove_child(child)
		child.queue_free()
	if _host == null:
		return
	for mod: Modifier in _host.modifiers():
		if mod == null or mod.def == null:
			continue
		_modifiers_box.add_child(_make_badge(mod.def, mod.stacks))


func _make_badge(def: ModifierDef, stacks: int) -> HBoxContainer:
	var badge: HBoxContainer = HBoxContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.tooltip_text = def.display_name
	badge.add_theme_constant_override(&"separation", BADGE_SEPARATION)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.custom_minimum_size = BADGE_ICON_SIZE
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.texture = def.icon
	badge.add_child(icon_rect)

	var stack_label: Label = Label.new()
	stack_label.text = "×%d" % stacks
	stack_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(stack_label)
	return badge


func _refresh_event() -> void:
	if not is_node_ready():
		return
	if _host == null:
		_hide_event()
		return
	var ev: GameEvent = _host.active_event()
	if ev == null:
		_hide_event()
		return
	_event_box.visible = true
	if ev != _last_event:
		_last_event = ev
		_event_name_label.text = ev.def.display_name if ev.def != null else ""
		_last_event_seconds = -1
	var secs: int = maxi(0, int(ceilf(ev.remaining)))
	if secs != _last_event_seconds:
		_last_event_seconds = secs
		_event_timer_label.text = "%ds" % secs


func _hide_event() -> void:
	if _event_box.visible:
		_event_box.visible = false
	_last_event = null
	_last_event_seconds = -1


func _on_stage_started(_stage: int) -> void:
	_refresh_stage_and_goal()


func _on_ticked(_result: TickResult) -> void:
	_refresh_stage_and_goal()


func _on_score_changed(score: int) -> void:
	_refresh_score(score)


func _on_modifier_added(_def: ModifierDef, _stacks: int) -> void:
	_rebuild_modifiers()


func _on_event_started(_event: GameEvent) -> void:
	_refresh_event()


func _on_event_ended(_def: EventDef) -> void:
	_hide_event()


func _on_pause_pressed() -> void:
	pause_requested.emit()
