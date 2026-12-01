class_name SwipeInput
extends Node
## Converts continuous one-finger touch drags into cardinal turns and short touches into taps.

signal swiped(direction: Vector2i)
signal tapped

const SWIPE_THRESHOLD_PX: float = 30.0
const NO_TOUCH_INDEX: int = -1

var _active_index: int = NO_TOUCH_INDEX
var _anchor: Vector2 = Vector2.ZERO
var _swiped_this_touch: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)


## Clears any active touch tracking (e.g. across UI/state transitions).
func reset() -> void:
	_active_index = NO_TOUCH_INDEX
	_anchor = Vector2.ZERO
	_swiped_this_touch = false


func _handle_touch(touch: InputEventScreenTouch) -> void:
	if touch.pressed:
		if _active_index == NO_TOUCH_INDEX or touch.index == _active_index:
			_active_index = touch.index
			_anchor = touch.position
			_swiped_this_touch = false
		return
	if touch.index != _active_index:
		return
	if not _swiped_this_touch:
		tapped.emit()
	_active_index = NO_TOUCH_INDEX
	_swiped_this_touch = false


func _handle_drag(drag: InputEventScreenDrag) -> void:
	if drag.index != _active_index:
		return
	var delta: Vector2 = drag.position - _anchor
	if delta.length() < SWIPE_THRESHOLD_PX:
		return
	var dir: Vector2i = _dominant_axis_direction(delta)
	if dir != Vector2i.ZERO:
		_anchor = drag.position
		_swiped_this_touch = true
		swiped.emit(dir)
		get_viewport().set_input_as_handled()


func _dominant_axis_direction(delta: Vector2) -> Vector2i:
	if absf(delta.x) >= absf(delta.y):
		return Vector2i.RIGHT if delta.x > 0.0 else Vector2i.LEFT
	return Vector2i.DOWN if delta.y > 0.0 else Vector2i.UP
